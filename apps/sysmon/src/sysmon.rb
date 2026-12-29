// Sysmon self-contained rb entry point.
//
// Generated from src/modules/sysmon_core.rb with `rb bundle` and no bare
// module import, so an earlier module search path cannot shadow the core and
// execute arbitrary code. Edit src/modules/sysmon_core.rb, then regenerate.
// Sysmon entry point. The implementation lives in src/modules/sysmon_core.rb.
module sysmon_core
// Sysmon core: /proc collectors, pure parsers, and the terminal renderer.
//
// The live collectors read the Linux /proc filesystem. The parsers and view
// helpers are pure so the test suite can feed them fixed snapshots.
//
// Slice 2 adds crash-safe history checkpoints, a single-instance lock,
// degraded-mode collection, resumable CPU baselines, a wider CLI, and
// deterministic recovery tests. Redblue has no threads, file locks, fsync, or
// process-exit API, so those gaps are recorded in the findings ledger.
constant SYSMON_NAME to "sysmon"
constant SYSMON_VERSION to "0.2.0"
constant HISTORY_VERSION to 1
constant DEFAULT_HISTORY_CAPACITY to 60
constant DEFAULT_PAGE_SIZE to 15
constant DEFAULT_HISTORY_PATH to ".sysmon.ckpt"
constant DEFAULT_LOCK_SUFFIX to ".lock"
constant BACKUP_SUFFIX to ".bak"
constant MAX_HISTORY_CAPACITY to 10000
constant MAX_PAGE_SIZE to 500
constant MAX_INTERVAL to 3600
constant MAX_CHECKPOINT_BYTES to 5000000
constant MAX_PROCESS_LIMIT to 100000
constant MAX_LOCK_STALE_AGE to 604800
constant QUARANTINE_KEEP to 5
constant MAX_DISPLAY_WIDTH to 200
constant MAX_DISPLAY_INPUT to 10000
constant MAX_DECIMAL_PLACES to 6
constant MAX_PATH_LENGTH to 4096
constant MAX_PROC_FILE_BYTES to 1048576
constant MAX_SNAPSHOT_COMMAND to 160
constant MAX_SNAPSHOT_NAME to 80
constant MAX_SNAPSHOT_ERRORS to 100
constant MAX_ZERO_WIDTH_RUN to 4
constant PRIVATE_FILE_MODE to 384
constant MAX_NUMBER_TOKEN to 32
constant MAX_PROC_ENTRIES to 4096
constant MAX_PID_TEXT to 10
constant MAX_QUARANTINE_SUFFIX to 1000
constant MAX_ENVIRON_BYTES to 1048576
constant MAX_ENVIRON_ENTRIES to 4096
constant CHECKPOINT_FRAME_PREFIX to "sysmon-ckpt-v2"
constant CHECKPOINT_DOMAIN to "sysmon-checkpoint-v2"
constant MAX_LOCK_TEXT to 4096
constant MAX_SNAPSHOT_BYTES to 16777216
constant MAX_SNAPSHOT_ENTRIES to 65536
constant MAX_PROC_LINE_BYTES to 131072
constant MAX_CMDLINE_BYTES to 16384
constant MAX_SAFE_INTEGER to 9007199254740991
constant MAX_UID_VALUE to 4294967295
constant REPLAY_SUFFIX to ".replay"
constant MAX_LOCK_GUARD_AGE to 60
constant CHECKPOINT_KEY_FILE to ".sysmon_checkpoint_key"
constant CHECKPOINT_STATE_VERSION to 1
constant CHECKPOINT_STATE_DOMAIN to "sysmon-replay-state-v1"
constant MAX_QUARANTINE_SCAN to 4096
constant MAX_SELF_FDS to 1024
constant MAX_PROC_DIR_BYTES to 16777216
constant MAX_LOCK_JSON_DEPTH to 16
constant MAX_REPLAY_LOCK_AGE to 60
constant MAX_CLI_ARGS to 1024
constant MAX_SPLIT_TOKENS to 4096
constant SPLIT_CHUNK_CHARS to 8192
constant MAX_CLI_ARG_CHARS to 65536
constant MAX_ERROR_MESSAGE_BYTES to 4096
set checkpoint_state_override_path to ""
set checkpoint_key_override_path to ""
to is_finite_number(value)
    if is_number(value) is no then
        give back no
    end
    if value is not value then
        give back no
    end
    if value - value is not 0 then
        give back no
    end
    give back yes
end
to is_not_empty(value)
    if not is_text(value) then
        give back no
    end
    give back value is not ""
end
to text_byte_length_safe(value)
    if not is_text(value) then
        give back -1
    end
    set tbls_bytes to []
    try
        set tbls_bytes to bytes.from_text(value)
    catch error
        give back -1
    end
    give back length(tbls_bytes)
end
to text_within_byte_limit(value, max_bytes)
    if not is_text(value) or is_finite_number(max_bytes) is no or max_bytes < 0 then
        give back no
    end
    // UTF-8 never uses fewer bytes than characters, so reject oversized text
    // before allocating a byte copy of attacker-controlled input.
    if length(value) > max_bytes then
        give back no
    end
    set twbl_length to text_byte_length_safe(value)
    if twbl_length < 0 then
        give back no
    end
    give back twbl_length <= max_bytes
end
to bounded_text_prefix(value, max_chars, max_bytes)
    if not is_text(value) or is_finite_number(max_bytes) is no or max_bytes < 0 then
        give back ""
    end
    set btp_chars to MAX_PROC_FILE_BYTES
    if is_finite_number(max_chars) and max_chars >= 0 then
        set btp_chars to math.floor(max_chars)
    end
    if btp_chars > MAX_PROC_FILE_BYTES then
        set btp_chars to MAX_PROC_FILE_BYTES
    end
    if btp_chars > max_bytes then
        set btp_chars to math.floor(max_bytes)
    end
    set btp_text to value
    if length(btp_text) > btp_chars then
        set btp_text to text.slice(btp_text, 0, btp_chars)
    end
    if text_within_byte_limit(btp_text, max_bytes) is yes then
        give back btp_text
    end
    // Binary search the largest character prefix that fits in max_bytes.
    set btp_low to 0
    set btp_high to length(btp_text)
    while btp_low < btp_high
        set btp_mid to math.floor((btp_low + btp_high + 1) / 2)
        if text_within_byte_limit(text.slice(btp_text, 0, btp_mid), max_bytes) is yes then
            set btp_low to btp_mid
        else
            set btp_high to btp_mid - 1
        end
    end
    give back text.slice(btp_text, 0, btp_low)
end
to is_digits(value)
    if not is_text(value) then
        give back no
    end
    if length(value) is 0 then
        give back no
    end
    if length(value) > MAX_PID_TEXT then
        give back no
    end
    set idg_bytes to []
    try
        set idg_bytes to bytes.from_text(value)
    catch error
        give back no
    end
    if length(idg_bytes) != length(value) then
        give back no
    end
    for each idg_byte in idg_bytes
        if idg_byte < 48 or idg_byte > 57 then
            give back no
        end
    end
    give back yes
end
to is_lower_hex_64(value)
    if not is_text(value) then
        give back no
    end
    if length(value) is not 64 then
        give back no
    end
    set ilh_bytes to []
    try
        set ilh_bytes to bytes.from_text(value)
    catch error
        give back no
    end
    if length(ilh_bytes) is not 64 then
        give back no
    end
    for each ilh_byte in ilh_bytes
        if ilh_byte >= 48 and ilh_byte <= 57 then
        else if ilh_byte >= 97 and ilh_byte <= 102 then
        else
            give back no
        end
    end
    give back yes
end
to parser_text_bounded(value, max_chars)
    give back bounded_text_prefix(value, max_chars, MAX_PROC_FILE_BYTES)
end
// Bounded token splitting: scan a bounded input in fixed-size chunks so a
// hostile delimiter flood cannot force one giant text.split allocation. The
// scanner keeps a carry token across chunk boundaries so multi-character
// separators that straddle an 8192-character boundary are still recognized,
// stops at MAX_SPLIT_TOKENS tokens, and rejects tokens longer than max_chars.
to split_delimited_bounded(value, sep, max_tokens, max_chars, drop_empty)
    if not is_text(value) or not is_text(sep) or sep is "" then
        give back []
    end
    if is_finite_number(max_tokens) is no or is_finite_number(max_chars) is no then
        give back []
    end
    if max_tokens < 1 or max_chars < 0 then
        give back []
    end
    if math.floor(max_tokens) is not max_tokens or math.floor(max_chars) is not max_chars then
        give back []
    end
    if drop_empty is not yes and drop_empty is not no then
        give back []
    end
    if text_within_byte_limit(sep, 256) is no then
        give back []
    end
    set sdb_max_tokens to max_tokens
    if sdb_max_tokens > MAX_SPLIT_TOKENS then
        set sdb_max_tokens to MAX_SPLIT_TOKENS
    end
    set sdb_max_chars to max_chars
    if sdb_max_chars > MAX_PROC_LINE_BYTES then
        set sdb_max_chars to MAX_PROC_LINE_BYTES
    end
    if length(value) is 0 then
        give back []
    end
    set sdb_len to length(value)
    if sdb_len > MAX_CHECKPOINT_BYTES then
        set sdb_len to MAX_CHECKPOINT_BYTES
    end
    set sdb_sep_len to length(sep)
    set sdb_offset to 0
    set sdb_carry to ""
    set sdb_out to []
    set sdb_aborted to no
    while sdb_offset < sdb_len and sdb_aborted is no
        set sdb_take to sdb_len - sdb_offset
        if sdb_take > SPLIT_CHUNK_CHARS then
            set sdb_take to SPLIT_CHUNK_CHARS
        end
        set sdb_piece to text.slice(value, sdb_offset, sdb_take)
        set sdb_combined to sdb_carry + sdb_piece
        set sdb_parts to text.split(sdb_combined, sep)
        set sdb_count to length(sdb_parts)
        if sdb_count is 1 then
            if length(sdb_combined) > sdb_max_chars + sdb_sep_len then
                set sdb_aborted to yes
            else
                set sdb_carry to sdb_combined
            end
        else
            set sdb_index to 0
            while sdb_index < sdb_count - 1 and sdb_aborted is no
                set sdb_token to sdb_parts[sdb_index]
                if length(sdb_token) > sdb_max_chars then
                    set sdb_aborted to yes
                else if drop_empty is no or sdb_token is not "" then
                    if length(sdb_out) >= sdb_max_tokens then
                        set sdb_aborted to yes
                    else
                        set sdb_out to push(sdb_out, sdb_token)
                    end
                end
                set sdb_index to sdb_index + 1
            end
            if sdb_aborted is no then
                set sdb_carry to sdb_parts[sdb_count - 1]
                if length(sdb_carry) > sdb_max_chars + sdb_sep_len then
                    set sdb_aborted to yes
                end
            end
        end
        set sdb_offset to sdb_offset + sdb_take
    end
    if sdb_aborted is no then
        if length(sdb_carry) > sdb_max_chars then
            set sdb_aborted to yes
        else if drop_empty is no or sdb_carry is not "" then
            if length(sdb_out) >= sdb_max_tokens then
                set sdb_aborted to yes
            else
                set sdb_out to push(sdb_out, sdb_carry)
            end
        end
    end
    if sdb_aborted is yes then
        give back []
    end
    give back sdb_out
end
to split_whitespace_bounded(value, max_tokens, max_chars)
    if not is_text(value) then
        give back []
    end
    if length(value) is 0 then
        give back []
    end
    set swb_len to length(value)
    if swb_len > MAX_CHECKPOINT_BYTES then
        set swb_len to MAX_CHECKPOINT_BYTES
    end
    set swb_offset to 0
    set swb_carry to ""
    set swb_out to []
    set swb_aborted to no
    while swb_offset < swb_len and swb_aborted is no
        set swb_take to swb_len - swb_offset
        if swb_take > SPLIT_CHUNK_CHARS then
            set swb_take to SPLIT_CHUNK_CHARS
        end
        set swb_piece to text.slice(value, swb_offset, swb_take)
        set swb_piece to regex.replace(swb_piece, "[ \t\r\n]+", " ")
        set swb_is_last to no
        if swb_offset + swb_take >= swb_len then
            set swb_is_last to yes
        end
        set swb_parts to text.split(swb_piece, " ")
        set swb_count to length(swb_parts)
        if swb_count is 1 then
            set swb_combined to swb_carry + swb_parts[0]
            if length(swb_combined) > max_chars then
                set swb_aborted to yes
            else if swb_is_last is yes then
                if swb_combined is not "" then
                    if length(swb_out) < max_tokens then
                        set swb_out to push(swb_out, swb_combined)
                    else
                        set swb_aborted to yes
                    end
                end
            else
                set swb_carry to swb_combined
            end
        else
            set swb_combined to swb_carry + swb_parts[0]
            if length(swb_combined) > max_chars then
                set swb_aborted to yes
            else
                if swb_combined is not "" then
                    if length(swb_out) < max_tokens then
                        set swb_out to push(swb_out, swb_combined)
                    else
                        set swb_aborted to yes
                    end
                end
                set swb_index to 1
                set swb_middle_end to swb_count - 1
                if swb_is_last is yes then
                    set swb_middle_end to swb_count
                end
                while swb_index < swb_middle_end and swb_aborted is no
                    set swb_token to swb_parts[swb_index]
                    if length(swb_token) > max_chars then
                        set swb_aborted to yes
                    else if swb_token is not "" then
                        if length(swb_out) < max_tokens then
                            set swb_out to push(swb_out, swb_token)
                        else
                            set swb_aborted to yes
                        end
                    end
                    set swb_index to swb_index + 1
                end
                if swb_is_last is no and swb_aborted is no then
                    set swb_carry to swb_parts[swb_count - 1]
                    if length(swb_carry) > max_chars then
                        set swb_aborted to yes
                    end
                end
            end
        end
        set swb_offset to swb_offset + swb_take
    end
    if swb_aborted is yes then
        give back []
    end
    give back swb_out
end
to split_lines(value)
    if not is_text(value) then
        give back []
    end
    set sl_value to bounded_text_prefix(value, MAX_CHECKPOINT_BYTES, MAX_CHECKPOINT_BYTES)
    give back split_delimited_bounded(sl_value, "\n", MAX_SPLIT_TOKENS, MAX_PROC_LINE_BYTES, no)
end
to split_words(value)
    if not is_text(value) then
        give back []
    end
    set sw_value to bounded_text_prefix(value, MAX_CHECKPOINT_BYTES, MAX_CHECKPOINT_BYTES)
    give back split_whitespace_bounded(sw_value, MAX_SPLIT_TOKENS, MAX_PROC_LINE_BYTES)
end
to split_key_value(line)
    if not is_text(line) then
        give back {key: "", value: ""}
    end
    // Split at the first colon only. Materializing every colon-delimited
    // segment makes a hostile single line with tens of thousands of colons
    // allocate quadratic temporaries, so locate the separator and slice once.
    set skv_sep to text.index_of(line, ":")
    if skv_sep is nothing then
        give back {key: "", value: ""}
    end
    set skv_key to text.trim(text.slice(line, 0, skv_sep))
    set skv_value to text.trim(text.slice(line, skv_sep + 1, length(line) - skv_sep - 1))
    give back {key: skv_key, value: skv_value}
end
to number_or(value, fallback)
    if is_finite_number(value) then
        if value > MAX_SAFE_INTEGER or value < 0 - MAX_SAFE_INTEGER then
            give back fallback
        end
        give back value
    end
    if not is_text(value) then
        give back fallback
    end
    set cleaned to text.trim(value)
    if length(cleaned) > MAX_NUMBER_TOKEN then
        give back fallback
    end
    if not regex.is_match(cleaned, "^[+-]?[0-9]+(\\.[0-9]+)?$") then
        give back fallback
    end
    set parsed to nothing
    try
        set parsed to to_number(cleaned)
    catch error
        set parsed to nothing
    end
    if parsed is nothing then
        give back fallback
    end
    if is_finite_number(parsed) is no then
        give back fallback
    end
    if parsed > MAX_SAFE_INTEGER or parsed < 0 - MAX_SAFE_INTEGER then
        give back fallback
    end
    give back parsed
end
to integer_or(value, fallback)
    if is_finite_number(value) then
        if math.floor(value) is not value then
            give back fallback
        end
        if value > MAX_SAFE_INTEGER or value < 0 - MAX_SAFE_INTEGER then
            give back fallback
        end
        give back value
    end
    if not is_text(value) then
        give back fallback
    end
    set io_cleaned to text.trim(value)
    if length(io_cleaned) > MAX_NUMBER_TOKEN then
        give back fallback
    end
    if not regex.is_match(io_cleaned, "^[+-]?[0-9]+$") then
        give back fallback
    end
    set io_parsed to nothing
    try
        set io_parsed to to_number(io_cleaned)
    catch error
        set io_parsed to nothing
    end
    if io_parsed is nothing then
        give back fallback
    end
    if is_finite_number(io_parsed) is no then
        give back fallback
    end
    if math.floor(io_parsed) is not io_parsed then
        give back fallback
    end
    if io_parsed > MAX_SAFE_INTEGER or io_parsed < 0 - MAX_SAFE_INTEGER then
        give back fallback
    end
    give back io_parsed
end
to byte_value_or(value, fallback)
    // Strict byte validator: reject strings and fractional numbers so UTF-8
    // validators agree with the runtime's raw byte lists.
    if is_finite_number(value) is no then
        give back fallback
    end
    if math.floor(value) is not value then
        give back fallback
    end
    if value < 0 or value > 255 then
        give back fallback
    end
    give back value
end
to proc_counter_or(value)
    set pco_value to integer_or(value, 0)
    if pco_value < 0 then
        give back 0
    end
    if pco_value > MAX_SAFE_INTEGER then
        give back 0
    end
    give back pco_value
end
to signed_integer_or(value, fallback, low, high)
    set sio_value to integer_or(value, fallback)
    if sio_value < low then
        give back fallback
    end
    if sio_value > high then
        give back fallback
    end
    give back sio_value
end
to proc_counter_at(words, index)
    if index < length(words) then
        give back proc_counter_or(words[index])
    end
    give back 0
end
to nonnegative(value)
    if is_finite_number(value) is no then
        give back 0
    end
    if value < 0 then
        give back 0
    end
    if value > MAX_SAFE_INTEGER then
        give back MAX_SAFE_INTEGER
    end
    give back value
end
to record_get(record, name, fallback)
    if not is_record(record) then
        give back fallback
    end
    for each key in keys(record)
        if key is name then
            set found to collections.field(record, key)
            if found is not nothing then
                give back found
            end
            give back fallback
        end
    end
    give back fallback
end
to number_at(words, index)
    if index < length(words) then
        give back number_or(words[index], 0)
    end
    give back 0
end
to text_at(words, index, fallback)
    if index < length(words) then
        give back words[index]
    end
    give back fallback
end
to clamp(value, low, high)
    if is_finite_number(value) is no then
        give back low
    end
    if value < low then
        give back low
    end
    if value > high then
        give back high
    end
    give back value
end
to smaller(left, right)
    if is_finite_number(left) is no then
        give back right
    end
    if is_finite_number(right) is no then
        give back left
    end
    if left < right then
        give back left
    end
    give back right
end
to larger(left, right)
    if is_finite_number(left) is no then
        give back right
    end
    if is_finite_number(right) is no then
        give back left
    end
    if left > right then
        give back left
    end
    give back right
end
// ---- Bounded display sanitization ---------------------------------------
to utf8_sequence_codepoint(raw_bytes)
    if not is_list(raw_bytes) then
        give back -1
    end
    set usc_count to length(raw_bytes)
    if usc_count < 1 or usc_count > 4 then
        give back -1
    end
    set usc_b0 to byte_value_or(raw_bytes[0], -1)
    if usc_b0 < 0 then
        give back -1
    end
    if usc_count is 1 then
        if usc_b0 <= 127 then
            give back usc_b0
        end
        give back -1
    end
    set usc_b1 to byte_value_or(raw_bytes[1], -1)
    if usc_b1 < 128 or usc_b1 > 191 then
        give back -1
    end
    if usc_count is 2 then
        if usc_b0 < 194 or usc_b0 > 223 then
            give back -1
        end
        give back (usc_b0 - 192) * 64 + (usc_b1 - 128)
    end
    set usc_b2 to byte_value_or(raw_bytes[2], -1)
    if usc_b2 < 128 or usc_b2 > 191 then
        give back -1
    end
    if usc_count is 3 then
        if usc_b0 < 224 or usc_b0 > 239 then
            give back -1
        end
        if usc_b0 is 224 and usc_b1 < 160 then
            give back -1
        end
        if usc_b0 is 237 and usc_b1 > 159 then
            give back -1
        end
        give back (usc_b0 - 224) * 4096 + (usc_b1 - 128) * 64 + (usc_b2 - 128)
    end
    set usc_b3 to byte_value_or(raw_bytes[3], -1)
    if usc_b3 < 128 or usc_b3 > 191 then
        give back -1
    end
    if usc_b0 < 240 or usc_b0 > 244 then
        give back -1
    end
    if usc_b0 is 240 and usc_b1 < 144 then
        give back -1
    end
    if usc_b0 is 244 and usc_b1 > 143 then
        give back -1
    end
    set usc_code to (usc_b0 - 240) * 262144 + (usc_b1 - 128) * 4096 + (usc_b2 - 128) * 64 + (usc_b3 - 128)
    if usc_code > 1114111 then
        give back -1
    end
    give back usc_code
end
to utf8_codepoint_char(value)
    if not is_text(value) then
        give back -1
    end
    if length(value) is not 1 then
        give back -1
    end
    set ucc_bytes to []
    try
        set ucc_bytes to bytes.from_text(value)
    catch error
        give back -1
    end
    give back utf8_sequence_codepoint(ucc_bytes)
end
// Unicode General_Category Cc/Cf/Cs/Cn/Zl/Zp denial table (Unicode 16.0),
// merged with default-ignorable invisible non-format characters (CGJ, Hangul
// and Khmer fillers, variation selectors). Combining marks (Mn/Mc/Me) are
// intentionally allowed as documented exceptions and render at zero width
// through UNICODE_ZERO_WIDTH_RANGES below.
constant UNICODE_DISPLAY_DENY_RANGES to [
    [0, 31], [127, 159], [173, 173], [847, 847], [888, 889], [896, 899],
    [907, 907], [909, 909], [930, 930], [1328, 1328], [1367, 1368], [1419, 1420],
    [1424, 1424], [1480, 1487], [1515, 1518], [1525, 1541], [1564, 1564], [1757, 1757],
    [1806, 1807], [1867, 1868], [1970, 1983], [2043, 2044], [2094, 2095], [2111, 2111],
    [2140, 2141], [2143, 2143], [2155, 2159], [2191, 2198], [2274, 2274], [2436, 2436],
    [2445, 2446], [2449, 2450], [2473, 2473], [2481, 2481], [2483, 2485], [2490, 2491],
    [2501, 2502], [2505, 2506], [2511, 2518], [2520, 2523], [2526, 2526], [2532, 2533],
    [2559, 2560], [2564, 2564], [2571, 2574], [2577, 2578], [2601, 2601], [2609, 2609],
    [2612, 2612], [2615, 2615], [2618, 2619], [2621, 2621], [2627, 2630], [2633, 2634],
    [2638, 2640], [2642, 2648], [2653, 2653], [2655, 2661], [2679, 2688], [2692, 2692],
    [2702, 2702], [2706, 2706], [2729, 2729], [2737, 2737], [2740, 2740], [2746, 2747],
    [2758, 2758], [2762, 2762], [2766, 2767], [2769, 2783], [2788, 2789], [2802, 2808],
    [2816, 2816], [2820, 2820], [2829, 2830], [2833, 2834], [2857, 2857], [2865, 2865],
    [2868, 2868], [2874, 2875], [2885, 2886], [2889, 2890], [2894, 2900], [2904, 2907],
    [2910, 2910], [2916, 2917], [2936, 2945], [2948, 2948], [2955, 2957], [2961, 2961],
    [2966, 2968], [2971, 2971], [2973, 2973], [2976, 2978], [2981, 2983], [2987, 2989],
    [3002, 3005], [3011, 3013], [3017, 3017], [3022, 3023], [3025, 3030], [3032, 3045],
    [3067, 3071], [3085, 3085], [3089, 3089], [3113, 3113], [3130, 3131], [3141, 3141],
    [3145, 3145], [3150, 3156], [3159, 3159], [3163, 3164], [3166, 3167], [3172, 3173],
    [3184, 3190], [3213, 3213], [3217, 3217], [3241, 3241], [3252, 3252], [3258, 3259],
    [3269, 3269], [3273, 3273], [3278, 3284], [3287, 3292], [3295, 3295], [3300, 3301],
    [3312, 3312], [3316, 3327], [3341, 3341], [3345, 3345], [3397, 3397], [3401, 3401],
    [3408, 3411], [3428, 3429], [3456, 3456], [3460, 3460], [3479, 3481], [3506, 3506],
    [3516, 3516], [3518, 3519], [3527, 3529], [3531, 3534], [3541, 3541], [3543, 3543],
    [3552, 3557], [3568, 3569], [3573, 3584], [3643, 3646], [3676, 3712], [3715, 3715],
    [3717, 3717], [3723, 3723], [3748, 3748], [3750, 3750], [3774, 3775], [3781, 3781],
    [3783, 3783], [3791, 3791], [3802, 3803], [3808, 3839], [3912, 3912], [3949, 3952],
    [3992, 3992], [4029, 4029], [4045, 4045], [4059, 4095], [4294, 4294], [4296, 4300],
    [4302, 4303], [4447, 4448], [4681, 4681], [4686, 4687], [4695, 4695], [4697, 4697],
    [4702, 4703], [4745, 4745], [4750, 4751], [4785, 4785], [4790, 4791], [4799, 4799],
    [4801, 4801], [4806, 4807], [4823, 4823], [4881, 4881], [4886, 4887], [4955, 4956],
    [4989, 4991], [5018, 5023], [5110, 5111], [5118, 5119], [5789, 5791], [5881, 5887],
    [5910, 5918], [5943, 5951], [5972, 5983], [5997, 5997], [6001, 6001], [6004, 6015],
    [6068, 6069], [6110, 6111], [6122, 6127], [6138, 6143], [6155, 6159], [6170, 6175],
    [6265, 6271], [6315, 6319], [6390, 6399], [6431, 6431], [6444, 6447], [6460, 6463],
    [6465, 6467], [6510, 6511], [6517, 6527], [6572, 6575], [6602, 6607], [6619, 6621],
    [6684, 6685], [6751, 6751], [6781, 6782], [6794, 6799], [6810, 6815], [6830, 6831],
    [6863, 6911], [6989, 6989], [7156, 7163], [7224, 7226], [7242, 7244], [7307, 7311],
    [7355, 7356], [7368, 7375], [7419, 7423], [7958, 7959], [7966, 7967], [8006, 8007],
    [8014, 8015], [8024, 8024], [8026, 8026], [8028, 8028], [8030, 8030], [8062, 8063],
    [8117, 8117], [8133, 8133], [8148, 8149], [8156, 8156], [8176, 8177], [8181, 8181],
    [8191, 8191], [8203, 8207], [8232, 8238], [8288, 8303], [8306, 8307], [8335, 8335],
    [8349, 8351], [8385, 8399], [8433, 8447], [8588, 8591], [9258, 9279], [9291, 9311],
    [11124, 11125], [11158, 11158], [11508, 11512], [11558, 11558], [11560, 11564], [11566, 11567],
    [11624, 11630], [11633, 11646], [11671, 11679], [11687, 11687], [11695, 11695], [11703, 11703],
    [11711, 11711], [11719, 11719], [11727, 11727], [11735, 11735], [11743, 11743], [11870, 11903],
    [11930, 11930], [12020, 12031], [12246, 12271], [12352, 12352], [12439, 12440], [12544, 12548],
    [12592, 12592], [12644, 12644], [12687, 12687], [12774, 12782], [12831, 12831], [42125, 42127],
    [42183, 42191], [42540, 42559], [42744, 42751], [42958, 42959], [42962, 42962], [42964, 42964],
    [42973, 42993], [43053, 43055], [43066, 43071], [43128, 43135], [43206, 43213], [43226, 43231],
    [43348, 43358], [43389, 43391], [43470, 43470], [43482, 43485], [43519, 43519], [43575, 43583],
    [43598, 43599], [43610, 43611], [43715, 43738], [43767, 43776], [43783, 43784], [43791, 43792],
    [43799, 43807], [43815, 43815], [43823, 43823], [43884, 43887], [44014, 44015], [44026, 44031],
    [55204, 55215], [55239, 55242], [55292, 57343], [64110, 64111], [64218, 64255], [64263, 64274],
    [64280, 64284], [64311, 64311], [64317, 64317], [64319, 64319], [64322, 64322], [64325, 64325],
    [64451, 64466], [64912, 64913], [64968, 64974], [64976, 65007], [65024, 65039], [65050, 65055],
    [65107, 65107], [65127, 65127], [65132, 65135], [65141, 65141], [65277, 65280], [65440, 65440],
    [65471, 65473], [65480, 65481], [65488, 65489], [65496, 65497], [65501, 65503], [65511, 65511],
    [65519, 65531], [65534, 65535], [65548, 65548], [65575, 65575], [65595, 65595], [65598, 65598],
    [65614, 65615], [65630, 65663], [65787, 65791], [65795, 65798], [65844, 65846], [65935, 65935],
    [65949, 65951], [65953, 65999], [66046, 66175], [66205, 66207], [66257, 66271], [66300, 66303],
    [66340, 66348], [66379, 66383], [66427, 66431], [66462, 66462], [66500, 66503], [66518, 66559],
    [66718, 66719], [66730, 66735], [66772, 66775], [66812, 66815], [66856, 66863], [66916, 66926],
    [66939, 66939], [66955, 66955], [66963, 66963], [66966, 66966], [66978, 66978], [66994, 66994],
    [67002, 67002], [67005, 67007], [67060, 67071], [67383, 67391], [67414, 67423], [67432, 67455],
    [67462, 67462], [67505, 67505], [67515, 67583], [67590, 67591], [67593, 67593], [67638, 67638],
    [67641, 67643], [67645, 67646], [67670, 67670], [67743, 67750], [67760, 67807], [67827, 67827],
    [67830, 67834], [67868, 67870], [67898, 67902], [67904, 67967], [68024, 68027], [68048, 68049],
    [68100, 68100], [68103, 68107], [68116, 68116], [68120, 68120], [68150, 68151], [68155, 68158],
    [68169, 68175], [68185, 68191], [68256, 68287], [68327, 68330], [68343, 68351], [68406, 68408],
    [68438, 68439], [68467, 68471], [68498, 68504], [68509, 68520], [68528, 68607], [68681, 68735],
    [68787, 68799], [68851, 68857], [68904, 68911], [68922, 68927], [68966, 68968], [68998, 69005],
    [69008, 69215], [69247, 69247], [69290, 69290], [69294, 69295], [69298, 69313], [69317, 69371],
    [69416, 69423], [69466, 69487], [69514, 69551], [69580, 69599], [69623, 69631], [69710, 69713],
    [69750, 69758], [69821, 69821], [69827, 69839], [69865, 69871], [69882, 69887], [69941, 69941],
    [69960, 69967], [70007, 70015], [70112, 70112], [70133, 70143], [70162, 70162], [70210, 70271],
    [70279, 70279], [70281, 70281], [70286, 70286], [70302, 70302], [70314, 70319], [70379, 70383],
    [70394, 70399], [70404, 70404], [70413, 70414], [70417, 70418], [70441, 70441], [70449, 70449],
    [70452, 70452], [70458, 70458], [70469, 70470], [70473, 70474], [70478, 70479], [70481, 70486],
    [70488, 70492], [70500, 70501], [70509, 70511], [70517, 70527], [70538, 70538], [70540, 70541],
    [70543, 70543], [70582, 70582], [70593, 70593], [70595, 70596], [70598, 70598], [70603, 70603],
    [70614, 70614], [70617, 70624], [70627, 70655], [70748, 70748], [70754, 70783], [70856, 70863],
    [70874, 71039], [71094, 71095], [71134, 71167], [71237, 71247], [71258, 71263], [71277, 71295],
    [71354, 71359], [71370, 71375], [71396, 71423], [71451, 71452], [71468, 71471], [71495, 71679],
    [71740, 71839], [71923, 71934], [71943, 71944], [71946, 71947], [71956, 71956], [71959, 71959],
    [71990, 71990], [71993, 71994], [72007, 72015], [72026, 72095], [72104, 72105], [72152, 72153],
    [72165, 72191], [72264, 72271], [72355, 72367], [72441, 72447], [72458, 72639], [72674, 72687],
    [72698, 72703], [72713, 72713], [72759, 72759], [72774, 72783], [72813, 72815], [72848, 72849],
    [72872, 72872], [72887, 72959], [72967, 72967], [72970, 72970], [73015, 73017], [73019, 73019],
    [73022, 73022], [73032, 73039], [73050, 73055], [73062, 73062], [73065, 73065], [73103, 73103],
    [73106, 73106], [73113, 73119], [73130, 73439], [73465, 73471], [73489, 73489], [73531, 73533],
    [73563, 73647], [73649, 73663], [73714, 73726], [74650, 74751], [74863, 74863], [74869, 74879],
    [75076, 77711], [77811, 77823], [78896, 78911], [78934, 78943], [82939, 82943], [83527, 90367],
    [90426, 92159], [92729, 92735], [92767, 92767], [92778, 92781], [92863, 92863], [92874, 92879],
    [92910, 92911], [92918, 92927], [92998, 93007], [93018, 93018], [93026, 93026], [93048, 93052],
    [93072, 93503], [93562, 93759], [93851, 93951], [94027, 94030], [94088, 94094], [94112, 94175],
    [94181, 94191], [94194, 94207], [100344, 100351], [101590, 101630], [101641, 110575], [110580, 110580],
    [110588, 110588], [110591, 110591], [110883, 110897], [110899, 110927], [110931, 110932], [110934, 110947],
    [110952, 110959], [111356, 113663], [113771, 113775], [113789, 113791], [113801, 113807], [113818, 113819],
    [113824, 117759], [118010, 118015], [118452, 118527], [118574, 118575], [118599, 118607], [118724, 118783],
    [119030, 119039], [119079, 119080], [119155, 119162], [119275, 119295], [119366, 119487], [119508, 119519],
    [119540, 119551], [119639, 119647], [119673, 119807], [119893, 119893], [119965, 119965], [119968, 119969],
    [119971, 119972], [119975, 119976], [119981, 119981], [119994, 119994], [119996, 119996], [120004, 120004],
    [120070, 120070], [120075, 120076], [120085, 120085], [120093, 120093], [120122, 120122], [120127, 120127],
    [120133, 120133], [120135, 120137], [120145, 120145], [120486, 120487], [120780, 120781], [121484, 121498],
    [121504, 121504], [121520, 122623], [122655, 122660], [122667, 122879], [122887, 122887], [122905, 122906],
    [122914, 122914], [122917, 122917], [122923, 122927], [122990, 123022], [123024, 123135], [123181, 123183],
    [123198, 123199], [123210, 123213], [123216, 123535], [123567, 123583], [123642, 123646], [123648, 124111],
    [124154, 124367], [124411, 124414], [124416, 124895], [124903, 124903], [124908, 124908], [124911, 124911],
    [124927, 124927], [125125, 125126], [125143, 125183], [125260, 125263], [125274, 125277], [125280, 126064],
    [126133, 126208], [126270, 126463], [126468, 126468], [126496, 126496], [126499, 126499], [126501, 126502],
    [126504, 126504], [126515, 126515], [126520, 126520], [126522, 126522], [126524, 126529], [126531, 126534],
    [126536, 126536], [126538, 126538], [126540, 126540], [126544, 126544], [126547, 126547], [126549, 126550],
    [126552, 126552], [126554, 126554], [126556, 126556], [126558, 126558], [126560, 126560], [126563, 126563],
    [126565, 126566], [126571, 126571], [126579, 126579], [126584, 126584], [126589, 126589], [126591, 126591],
    [126602, 126602], [126620, 126624], [126628, 126628], [126634, 126634], [126652, 126703], [126706, 126975],
    [127020, 127023], [127124, 127135], [127151, 127152], [127168, 127168], [127184, 127184], [127222, 127231],
    [127406, 127461], [127491, 127503], [127548, 127551], [127561, 127567], [127570, 127583], [127590, 127743],
    [128728, 128731], [128749, 128751], [128765, 128767], [128887, 128890], [128986, 128991], [129004, 129007],
    [129009, 129023], [129036, 129039], [129096, 129103], [129114, 129119], [129160, 129167], [129198, 129199],
    [129212, 129215], [129218, 129279], [129620, 129631], [129646, 129647], [129661, 129663], [129674, 129678],
    [129735, 129741], [129757, 129758], [129770, 129775], [129785, 129791], [129939, 129939], [130042, 131071],
    [173792, 173823], [177978, 177983], [178206, 178207], [183970, 183983], [191457, 191471], [192094, 194559],
    [195102, 196607], [201547, 201551], [205744, 983039], [1048574, 1048575], [1114110, 1114111]
]
// Combining marks Mn/Me are zero-width in terminal cells.
constant UNICODE_ZERO_WIDTH_RANGES to [
    [768, 879], [1155, 1161], [1425, 1469], [1471, 1471], [1473, 1474], [1476, 1477],
    [1479, 1479], [1552, 1562], [1611, 1631], [1648, 1648], [1750, 1756], [1759, 1764],
    [1767, 1768], [1770, 1773], [1809, 1809], [1840, 1866], [1958, 1968], [2027, 2035],
    [2045, 2045], [2070, 2073], [2075, 2083], [2085, 2087], [2089, 2093], [2137, 2139],
    [2199, 2207], [2250, 2273], [2275, 2306], [2362, 2362], [2364, 2364], [2369, 2376],
    [2381, 2381], [2385, 2391], [2402, 2403], [2433, 2433], [2492, 2492], [2497, 2500],
    [2509, 2509], [2530, 2531], [2558, 2558], [2561, 2562], [2620, 2620], [2625, 2626],
    [2631, 2632], [2635, 2637], [2641, 2641], [2672, 2673], [2677, 2677], [2689, 2690],
    [2748, 2748], [2753, 2757], [2759, 2760], [2765, 2765], [2786, 2787], [2810, 2815],
    [2817, 2817], [2876, 2876], [2879, 2879], [2881, 2884], [2893, 2893], [2901, 2902],
    [2914, 2915], [2946, 2946], [3008, 3008], [3021, 3021], [3072, 3072], [3076, 3076],
    [3132, 3132], [3134, 3136], [3142, 3144], [3146, 3149], [3157, 3158], [3170, 3171],
    [3201, 3201], [3260, 3260], [3263, 3263], [3270, 3270], [3276, 3277], [3298, 3299],
    [3328, 3329], [3387, 3388], [3393, 3396], [3405, 3405], [3426, 3427], [3457, 3457],
    [3530, 3530], [3538, 3540], [3542, 3542], [3633, 3633], [3636, 3642], [3655, 3662],
    [3761, 3761], [3764, 3772], [3784, 3790], [3864, 3865], [3893, 3893], [3895, 3895],
    [3897, 3897], [3953, 3966], [3968, 3972], [3974, 3975], [3981, 3991], [3993, 4028],
    [4038, 4038], [4141, 4144], [4146, 4151], [4153, 4154], [4157, 4158], [4184, 4185],
    [4190, 4192], [4209, 4212], [4226, 4226], [4229, 4230], [4237, 4237], [4253, 4253],
    [4957, 4959], [5906, 5908], [5938, 5939], [5970, 5971], [6002, 6003], [6068, 6069],
    [6071, 6077], [6086, 6086], [6089, 6099], [6109, 6109], [6155, 6157], [6159, 6159],
    [6277, 6278], [6313, 6313], [6432, 6434], [6439, 6440], [6450, 6450], [6457, 6459],
    [6679, 6680], [6683, 6683], [6742, 6742], [6744, 6750], [6752, 6752], [6754, 6754],
    [6757, 6764], [6771, 6780], [6783, 6783], [6832, 6862], [6912, 6915], [6964, 6964],
    [6966, 6970], [6972, 6972], [6978, 6978], [7019, 7027], [7040, 7041], [7074, 7077],
    [7080, 7081], [7083, 7085], [7142, 7142], [7144, 7145], [7149, 7149], [7151, 7153],
    [7212, 7219], [7222, 7223], [7376, 7378], [7380, 7392], [7394, 7400], [7405, 7405],
    [7412, 7412], [7416, 7417], [7616, 7679], [8400, 8432], [11503, 11505], [11647, 11647],
    [11744, 11775], [12330, 12333], [12441, 12442], [42607, 42610], [42612, 42621], [42654, 42655],
    [42736, 42737], [43010, 43010], [43014, 43014], [43019, 43019], [43045, 43046], [43052, 43052],
    [43204, 43205], [43232, 43249], [43263, 43263], [43302, 43309], [43335, 43345], [43392, 43394],
    [43443, 43443], [43446, 43449], [43452, 43453], [43493, 43493], [43561, 43566], [43569, 43570],
    [43573, 43574], [43587, 43587], [43596, 43596], [43644, 43644], [43696, 43696], [43698, 43700],
    [43703, 43704], [43710, 43711], [43713, 43713], [43756, 43757], [43766, 43766], [44005, 44005],
    [44008, 44008], [44013, 44013], [64286, 64286], [65024, 65039], [65056, 65071], [66045, 66045],
    [66272, 66272], [66422, 66426], [68097, 68099], [68101, 68102], [68108, 68111], [68152, 68154],
    [68159, 68159], [68325, 68326], [68900, 68903], [68969, 68973], [69291, 69292], [69372, 69375],
    [69446, 69456], [69506, 69509], [69633, 69633], [69688, 69702], [69744, 69744], [69747, 69748],
    [69759, 69761], [69811, 69814], [69817, 69818], [69826, 69826], [69888, 69890], [69927, 69931],
    [69933, 69940], [70003, 70003], [70016, 70017], [70070, 70078], [70089, 70092], [70095, 70095],
    [70191, 70193], [70196, 70196], [70198, 70199], [70206, 70206], [70209, 70209], [70367, 70367],
    [70371, 70378], [70400, 70401], [70459, 70460], [70464, 70464], [70502, 70508], [70512, 70516],
    [70587, 70592], [70606, 70606], [70608, 70608], [70610, 70610], [70625, 70626], [70712, 70719],
    [70722, 70724], [70726, 70726], [70750, 70750], [70835, 70840], [70842, 70842], [70847, 70848],
    [70850, 70851], [71090, 71093], [71100, 71101], [71103, 71104], [71132, 71133], [71219, 71226],
    [71229, 71229], [71231, 71232], [71339, 71339], [71341, 71341], [71344, 71349], [71351, 71351],
    [71453, 71453], [71455, 71455], [71458, 71461], [71463, 71467], [71727, 71735], [71737, 71738],
    [71995, 71996], [71998, 71998], [72003, 72003], [72148, 72151], [72154, 72155], [72160, 72160],
    [72193, 72202], [72243, 72248], [72251, 72254], [72263, 72263], [72273, 72278], [72281, 72283],
    [72330, 72342], [72344, 72345], [72752, 72758], [72760, 72765], [72767, 72767], [72850, 72871],
    [72874, 72880], [72882, 72883], [72885, 72886], [73009, 73014], [73018, 73018], [73020, 73021],
    [73023, 73029], [73031, 73031], [73104, 73105], [73109, 73109], [73111, 73111], [73459, 73460],
    [73472, 73473], [73526, 73530], [73536, 73536], [73538, 73538], [73562, 73562], [78912, 78912],
    [78919, 78933], [90398, 90409], [90413, 90415], [92912, 92916], [92976, 92982], [94031, 94031],
    [94095, 94098], [94180, 94180], [113821, 113822], [118528, 118573], [118576, 118598], [119143, 119145],
    [119163, 119170], [119173, 119179], [119210, 119213], [119362, 119364], [121344, 121398], [121403, 121452],
    [121461, 121461], [121476, 121476], [121499, 121503], [121505, 121519], [122880, 122886], [122888, 122904],
    [122907, 122913], [122915, 122916], [122918, 122922], [123023, 123023], [123184, 123190], [123566, 123566],
    [123628, 123631], [124140, 124143], [124398, 124399], [125136, 125142], [125252, 125258], [917760, 917999]
]
to codepoint_in_ranges(code, ranges)
    if is_finite_number(code) is no then
        give back no
    end
    if not is_list(ranges) then
        give back no
    end
    set cir_low to 0
    set cir_high to length(ranges) - 1
    while cir_low <= cir_high
        set cir_mid to math.floor((cir_low + cir_high) / 2)
        set cir_pair to ranges[cir_mid]
        if not is_list(cir_pair) or length(cir_pair) < 2 then
            give back no
        end
        if code < cir_pair[0] then
            set cir_high to cir_mid - 1
        else if code > cir_pair[1] then
            set cir_low to cir_mid + 1
        else
            give back yes
        end
    end
    give back no
end
to display_codepoint_safe(value)
    if is_finite_number(value) is no then
        give back no
    end
    if math.floor(value) is not value then
        give back no
    end
    set dcs_code to math.floor(value)
    if dcs_code < 0 or dcs_code > 1114111 then
        give back no
    end
    if codepoint_in_ranges(dcs_code, UNICODE_DISPLAY_DENY_RANGES) is yes then
        give back no
    end
    give back yes
end
to is_regional_indicator_code(code)
    if is_finite_number(code) is no then
        give back no
    end
    give back code >= 127462 and code <= 127487
end
to is_emoji_modifier_code(code)
    if is_finite_number(code) is no then
        give back no
    end
    give back code >= 127995 and code <= 127999
end
// Grapheme-aware width step: a regional-indicator pair forms one flag
// grapheme (two cells total, not four), and emoji skin-tone modifiers attach
// to their base as zero-width. This keeps text width, sanitization, and
// slicing consistent with terminal grapheme rendering.
to display_width_step(value, previous_regional)
    if not is_text(value) or length(value) is not 1 then
        give back {width: 0, regional: no}
    end
    set dws_code to utf8_codepoint_char(value)
    if dws_code < 0 then
        give back {width: 0, regional: no}
    end
    if is_regional_indicator_code(dws_code) is yes then
        if previous_regional is yes then
            give back {width: 0, regional: no}
        end
        give back {width: 2, regional: yes}
    end
    if is_emoji_modifier_code(dws_code) is yes then
        give back {width: 0, regional: no}
    end
    give back {width: char_display_width(value), regional: no}
end
to char_display_width(value)
    set cdw_code to utf8_codepoint_char(value)
    if cdw_code < 0 then
        give back 0
    end
    if cdw_code > 1114111 then
        give back 0
    end
    if is_emoji_modifier_code(cdw_code) is yes then
        give back 0
    end
    if codepoint_in_ranges(cdw_code, UNICODE_ZERO_WIDTH_RANGES) is yes then
        give back 0
    end
    if cdw_code >= 4352 and cdw_code <= 4447 then
        give back 2
    end
    if cdw_code >= 8984 and cdw_code <= 8987 then
        give back 2
    end
    if cdw_code >= 9001 and cdw_code <= 9002 then
        give back 2
    end
    if cdw_code >= 11904 and cdw_code <= 42175 then
        give back 2
    end
    if cdw_code >= 44032 and cdw_code <= 55203 then
        give back 2
    end
    if cdw_code >= 63744 and cdw_code <= 64255 then
        give back 2
    end
    if cdw_code >= 65040 and cdw_code <= 65049 then
        give back 2
    end
    if cdw_code >= 65072 and cdw_code <= 65103 then
        give back 2
    end
    if cdw_code >= 65280 and cdw_code <= 65376 then
        give back 2
    end
    if cdw_code >= 65504 and cdw_code <= 65510 then
        give back 2
    end
    if cdw_code >= 126976 and cdw_code <= 129791 then
        give back 2
    end
    if cdw_code >= 131072 and cdw_code <= 262141 then
        give back 2
    end
    give back 1
end
to text_display_width(value)
    if not is_text(value) then
        give back 0
    end
    set tdw_total to 0
    set tdw_index to 0
    set tdw_prev_regional to no
    set tdw_len to length(value)
    if tdw_len > MAX_DISPLAY_INPUT then
        set tdw_len to MAX_DISPLAY_INPUT
    end
    while tdw_index < tdw_len
        set tdw_step to display_width_step(text.slice(value, tdw_index, 1), tdw_prev_regional)
        set tdw_total to tdw_total + tdw_step.width
        set tdw_prev_regional to tdw_step.regional
        set tdw_index to tdw_index + 1
    end
    give back tdw_total
end
to sanitize_display(value, max)
    set sd_value to ""
    if is_text(value) then
        set sd_value to value
    else if is_number(value) then
        set sd_value to to_text(value)
    end
    // Records, lists and other non-scalars are rejected before serialization:
    // an exported helper must not recursively expand hostile/cyclic structures.
    // Width 0 remains the caller-friendly "as wide as allowed" sentinel but is
    // bounded by MAX_DISPLAY_INPUT so an untrusted value cannot force an
    // unbounded scan or allocation. Any other invalid width (negative,
    // fractional/NaN/Inf, or non-number) fails closed to an empty string.
    if is_finite_number(max) is no then
        give back ""
    end
    if max < 0 then
        give back ""
    end
    set sd_max to MAX_DISPLAY_INPUT
    if max > 0 then
        set sd_max to math.floor(max)
        if sd_max > MAX_DISPLAY_INPUT then
            set sd_max to MAX_DISPLAY_INPUT
        end
    end
    set sd_scan_limit to length(sd_value)
    if sd_scan_limit > MAX_DISPLAY_INPUT then
        set sd_scan_limit to MAX_DISPLAY_INPUT
    end
    set sd_parts to []
    set sd_used to 0
    set sd_emitted to 0
    set sd_zero_run to 0
    set sd_prev_regional to no
    set sd_index to 0
    while sd_index < sd_scan_limit
        set sd_char to text.slice(sd_value, sd_index, 1)
        set sd_safe to display_codepoint_safe(utf8_codepoint_char(sd_char))
        set sd_piece to sd_char
        set sd_piece_width to 1
        if sd_safe is no then
            set sd_piece to "?"
            set sd_piece_width to 1
            set sd_zero_run to 0
            set sd_prev_regional to no
        else
            set sd_step to display_width_step(sd_char, sd_prev_regional)
            set sd_piece_width to sd_step.width
            set sd_prev_regional to sd_step.regional
            if sd_piece_width is 0 then
                set sd_zero_run to sd_zero_run + 1
                if sd_zero_run > MAX_ZERO_WIDTH_RUN then
                    set sd_piece to "?"
                    set sd_piece_width to 1
                    set sd_zero_run to 0
                    set sd_prev_regional to no
                end
            else
                set sd_zero_run to 0
            end
        end
        // Bound emitted codepoints as well as display cells so zero-width
        // combining marks cannot bypass the cap and expand one display column
        // into thousands of hostile codepoints.
        if sd_used + sd_piece_width > sd_max then
            break
        end
        if sd_emitted >= sd_max then
            break
        end
        set sd_parts to push(sd_parts, sd_piece)
        set sd_used to sd_used + sd_piece_width
        set sd_emitted to sd_emitted + 1
        set sd_index to sd_index + 1
    end
    give back text.join(sd_parts, "")
end
to slice_display_width(value, width)
    if not is_text(value) then
        give back ""
    end
    if not is_finite_number(width) then
        give back ""
    end
    set sdw_limit to math.floor(width)
    if sdw_limit <= 0 then
        give back ""
    end
    if sdw_limit > MAX_DISPLAY_INPUT then
        set sdw_limit to MAX_DISPLAY_INPUT
    end
    set sdw_parts to []
    set sdw_used to 0
    set sdw_emitted to 0
    set sdw_zero_run to 0
    set sdw_prev_regional to no
    set sdw_index to 0
    set sdw_len to length(value)
    if sdw_len > MAX_DISPLAY_INPUT then
        set sdw_len to MAX_DISPLAY_INPUT
    end
    while sdw_index < sdw_len
        set sdw_char to text.slice(value, sdw_index, 1)
        set sdw_safe to display_codepoint_safe(utf8_codepoint_char(sdw_char))
        set sdw_piece to sdw_char
        set sdw_char_width to 1
        if sdw_safe is no then
            // Never expose raw control, bidi or other unsafe code points to
            // direct callers, even though fit helpers sanitize beforehand.
            set sdw_piece to "?"
            set sdw_char_width to 1
            set sdw_zero_run to 0
            set sdw_prev_regional to no
        else
            set sdw_step to display_width_step(sdw_char, sdw_prev_regional)
            set sdw_char_width to sdw_step.width
            set sdw_prev_regional to sdw_step.regional
            if sdw_char_width is 0 then
                set sdw_zero_run to sdw_zero_run + 1
                if sdw_zero_run > MAX_ZERO_WIDTH_RUN then
                    break
                end
            else
                set sdw_zero_run to 0
            end
        end
        if sdw_used + sdw_char_width > sdw_limit then
            break
        end
        if sdw_emitted >= sdw_limit then
            break
        end
        set sdw_parts to push(sdw_parts, sdw_piece)
        set sdw_used to sdw_used + sdw_char_width
        set sdw_emitted to sdw_emitted + 1
        set sdw_index to sdw_index + 1
    end
    give back text.join(sdw_parts, "")
end
to repeat_space(count)
    set rs_parts to []
    set rs_left to 0
    if is_finite_number(count) then
        set rs_left to larger(0, math.floor(count))
    end
    if rs_left > MAX_DISPLAY_WIDTH * 4 then
        set rs_left to MAX_DISPLAY_WIDTH * 4
    end
    set rs_index to 0
    while rs_index < rs_left
        set rs_parts to push(rs_parts, " ")
        set rs_index to rs_index + 1
    end
    give back text.join(rs_parts, "")
end
// ---- Path and bounded IO helpers -----------------------------------------
to path_raw_bytes_valid(raw_bytes, label)
    set prbv_label to "path"
    if is_text(label) then
        if label is not "" then
            set prbv_label to label
        end
    end
    if not is_list(raw_bytes) then
        give back {ok: no, path: "", message: prbv_label + " path is not valid UTF-8 text"}
    end
    if length(raw_bytes) > MAX_PATH_LENGTH then
        give back {ok: no, path: "", message: prbv_label + " path is too long"}
    end
    // Validate UTF-8 and controls through the shared utf8_sequence_codepoint
    // decoder so path validation cannot drift from the display decoder.
    // ASCII path bytes are single-byte sequences by definition; only
    // multibyte sequences need to build a slice and call the decoder.
    set prbv_scan to 0
    set prbv_len to length(raw_bytes)
    while prbv_scan < prbv_len
        set prbv_b0 to byte_value_or(raw_bytes[prbv_scan], -1)
        if prbv_b0 < 0 then
            give back {ok: no, path: "", message: prbv_label + " path is not valid UTF-8 text"}
        end
        if prbv_b0 < 128 then
            if prbv_b0 < 32 or prbv_b0 is 127 then
                give back {ok: no, path: "", message: prbv_label + " path contains control characters"}
            end
            set prbv_scan to prbv_scan + 1
        else
            set prbv_seq_len to 0
            if prbv_b0 >= 194 and prbv_b0 <= 223 then
                set prbv_seq_len to 2
            else if prbv_b0 >= 224 and prbv_b0 <= 239 then
                set prbv_seq_len to 3
            else if prbv_b0 >= 240 and prbv_b0 <= 244 then
                set prbv_seq_len to 4
            else
                give back {ok: no, path: "", message: prbv_label + " path is not valid UTF-8 text"}
            end
            if prbv_scan + prbv_seq_len > prbv_len then
                give back {ok: no, path: "", message: prbv_label + " path is not valid UTF-8 text"}
            end
            set prbv_seq to []
            set prbv_i to 0
            while prbv_i < prbv_seq_len
                set prbv_seq_byte to byte_value_or(raw_bytes[prbv_scan + prbv_i], -1)
                if prbv_seq_byte < 0 then
                    give back {ok: no, path: "", message: prbv_label + " path is not valid UTF-8 text"}
                end
                set prbv_seq to push(prbv_seq, prbv_seq_byte)
                set prbv_i to prbv_i + 1
            end
            set prbv_code to utf8_sequence_codepoint(prbv_seq)
            if prbv_code < 0 then
                give back {ok: no, path: "", message: prbv_label + " path is not valid UTF-8 text"}
            end
            if prbv_code < 32 or prbv_code is 127 then
                give back {ok: no, path: "", message: prbv_label + " path contains control characters"}
            end
            if prbv_code >= 128 and prbv_code <= 159 then
                give back {ok: no, path: "", message: prbv_label + " path contains control characters"}
            end
            set prbv_scan to prbv_scan + prbv_seq_len
        end
    end
    give back {ok: yes, path: "", message: ""}
end
to path_text_valid(raw_path, label)
    set ptv_label to "path"
    if is_text(label) then
        if label is not "" then
            set ptv_label to label
        end
    end
    if not is_text(raw_path) then
        give back {ok: no, path: "", message: "no " + ptv_label + " path given"}
    end
    if length(raw_path) > MAX_PATH_LENGTH then
        give back {ok: no, path: "", message: ptv_label + " path is too long"}
    end
    set ptv_text to ""
    set ptv_raw_bytes to []
    set ptv_bytes to []
    try
        set ptv_raw_bytes to bytes.from_text(raw_path)
    catch error
        give back {ok: no, path: "", message: ptv_label + " path is not valid UTF-8 text"}
    end
    set ptv_raw_check to path_raw_bytes_valid(ptv_raw_bytes, ptv_label)
    if ptv_raw_check.ok is no then
        give back {ok: no, path: "", message: ptv_raw_check.message}
    end
    try
        set ptv_text to text.trim(raw_path)
    catch error
        give back {ok: no, path: "", message: ptv_label + " path is not valid UTF-8 text"}
    end
    if ptv_text is "" then
        give back {ok: no, path: "", message: "no " + ptv_label + " path given"}
    end
    if ptv_text is not raw_path then
        give back {ok: no, path: "", message: ptv_label + " path must not have leading or trailing whitespace"}
    end
    give back {ok: yes, path: raw_path, message: ""}
end
to path_has_parent_traversal(raw_path)
    if not is_text(raw_path) then
        give back no
    end
    for each pht_part in text.split(raw_path, "/")
        if pht_part is ".." then
            give back yes
        end
    end
    give back no
end
to is_missing_io_error(problem)
    if not is_record(problem) then
        give back no
    end
    set imie_kind to record_get(problem, "kind", "")
    if to_text(imie_kind) is not "Io" then
        give back no
    end
    // Prefer a structured errno/code when the runtime provides one; the
    // current Error record only carries kind/message, so fall back to a
    // tighter ENOENT phrase match instead of matching any "(os error 2)".
    set imie_had_code to no
    for each imie_field in ["os_error", "errno", "code", "error_code"]
        set imie_code to record_get(problem, imie_field, nothing)
        if imie_code is not nothing then
            set imie_had_code to yes
            if is_finite_number(imie_code) then
                if imie_code is 2 then
                    give back yes
                end
                give back no
            end
            if is_text(imie_code) then
                if length(imie_code) > 256 then
                    give back no
                end
                if text_within_byte_limit(imie_code, 256) is no then
                    give back no
                end
                set imie_code_text to text.lowercase(text.trim(imie_code))
                if imie_code_text is "2" or imie_code_text is "enoent" or imie_code_text is "notfound" or imie_code_text is "no_such_file" then
                    give back yes
                end
                give back no
            end
            give back no
        end
    end
    set imie_message to record_get(problem, "message", "")
    if not is_text(imie_message) then
        give back no
    end
    // Bound untrusted runtime error text before trimming/case-folding/regex so
    // a huge message cannot force full copies or regex work.
    if length(imie_message) > MAX_ERROR_MESSAGE_BYTES then
        give back no
    end
    if text_within_byte_limit(imie_message, MAX_ERROR_MESSAGE_BYTES) is no then
        give back no
    end
    set imie_lower to text.lowercase(imie_message)
    if imie_lower is "no such file or directory" then
        give back yes
    end
    // Require the runtime's quoted path shape with "(os error 2)" so an
    // attacker-controlled path suffix cannot spoof an ENOENT classification.
    if regex.is_match(imie_lower, "^.*': no such file or directory \\(os error 2\\)$") then
        give back yes
    end
    give back no
end
to path_lstat_record(raw_path)
    set plr_path_check to path_text_valid(raw_path, "path")
    if plr_path_check.ok is no then
        give back {ok: no, exists: no, stat: nothing, symlink: no, message: plr_path_check.message}
    end
    set plr_path to plr_path_check.path
    if path_has_parent_traversal(plr_path) is yes then
        give back {ok: no, exists: no, stat: nothing, symlink: no, message: "refusing path with parent traversal: " + plr_path}
    end
    try
        set plr_stat to path.lstat(plr_path)
        if is_record(plr_stat) then
            set plr_symlink to no
            if record_get(plr_stat, "is_symlink", no) is yes then
                set plr_symlink to yes
            end
            if record_get(plr_stat, "kind", "") is "symlink" then
                set plr_symlink to yes
            end
            give back {ok: yes, exists: yes, stat: plr_stat, symlink: plr_symlink, message: ""}
        end
        give back {ok: no, exists: no, stat: nothing, symlink: no, message: "cannot inspect path metadata"}
    catch error of Error problem
        if is_missing_io_error(problem) is yes then
            give back {ok: yes, exists: no, stat: nothing, symlink: no, message: ""}
        end
        give back {ok: no, exists: no, stat: nothing, symlink: no, message: problem.message}
    end
end
to path_lstat_record_prechecked(text_path)
    // Internal fast path for paths already validated and traversal-checked by
    // the caller (parent-chain walk, descriptor-anchored child inspection).
    try
        set plrp_stat to path.lstat(text_path)
        if is_record(plrp_stat) then
            set plrp_symlink to no
            if record_get(plrp_stat, "is_symlink", no) is yes then
                set plrp_symlink to yes
            end
            if record_get(plrp_stat, "kind", "") is "symlink" then
                set plrp_symlink to yes
            end
            give back {ok: yes, exists: yes, stat: plrp_stat, symlink: plrp_symlink, message: ""}
        end
        give back {ok: no, exists: no, stat: nothing, symlink: no, message: "cannot inspect path metadata"}
    catch error of Error problem
        if is_missing_io_error(problem) is yes then
            give back {ok: yes, exists: no, stat: nothing, symlink: no, message: ""}
        end
        give back {ok: no, exists: no, stat: nothing, symlink: no, message: problem.message}
    end
end
to path_parent_chain_check_with(raw_path, allow_proc_self)
    set ppc_text_check to path_text_valid(raw_path, "path")
    if ppc_text_check.ok is no then
        give back {ok: no, message: ppc_text_check.message}
    end
    set ppc_text to ppc_text_check.path
    if text.starts_with(ppc_text, "/") then
        set ppc_absolute to yes
    else
        set ppc_absolute to no
    end
    set ppc_parts to text.split(ppc_text, "/")
    for each ppc_check_part in ppc_parts
        if ppc_check_part is ".." then
            give back {ok: no, message: "refusing path with parent traversal: " + ppc_text}
        end
    end
    set ppc_current to ""
    set ppc_limit to length(ppc_parts) - 1
    set ppc_index to 0
    while ppc_index < ppc_limit
        set ppc_part to ppc_parts[ppc_index]
        if ppc_part is not "" and ppc_part is not "." then
            if ppc_current is "" then
                if ppc_absolute then
                    set ppc_current to "/" + ppc_part
                else
                    set ppc_current to ppc_part
                end
            else if ppc_current is "/" then
                set ppc_current to "/" + ppc_part
            else
                set ppc_current to ppc_current + "/" + ppc_part
            end
            set ppc_info to path_lstat_record_prechecked(ppc_current)
            if ppc_info.ok is no then
                give back {ok: no, message: "cannot inspect parent path: " + ppc_info.message}
            end
            if ppc_info.exists is yes then
                if ppc_info.symlink is yes then
                    set ppc_allowed to no
                    if allow_proc_self is yes then
                        if ppc_current is "/proc/self" then
                            set ppc_allowed to yes
                        end
                    end
                    if ppc_allowed is no then
                        give back {ok: no, message: "refusing symbolic link parent path: " + ppc_current}
                    end
                else
                    set ppc_kind to record_get(ppc_info.stat, "kind", "")
                    if ppc_kind is "" then
                        give back {ok: no, message: "cannot verify parent path kind: " + ppc_current}
                    end
                    if ppc_kind is not "directory" then
                        give back {ok: no, message: "refusing non-directory parent path: " + ppc_current}
                    end
                end
            end
        end
        set ppc_index to ppc_index + 1
    end
    give back {ok: yes, message: ""}
end
to path_parent_chain_check(raw_path)
    give back path_parent_chain_check_with(raw_path, no)
end
to proc_path_parent_chain_check(raw_path)
    give back path_parent_chain_check_with(raw_path, yes)
end
to path_parent_and_base(raw_path)
    set ppb_check to path_text_valid(raw_path, "path")
    if ppb_check.ok is no then
        give back {ok: no, parent: "", base: "", message: ppb_check.message}
    end
    set ppb_path to ppb_check.path
    if path_has_parent_traversal(ppb_path) is yes then
        give back {ok: no, parent: "", base: "", message: "path refuses parent traversal: " + ppb_path}
    end
    set ppb_parts to text.split(ppb_path, "/")
    if length(ppb_parts) < 2 then
        give back {ok: yes, parent: "", base: ppb_path, message: ""}
    end
    set ppb_last to length(ppb_parts) - 1
    set ppb_base to ppb_parts[ppb_last]
    set ppb_parent to ""
    set ppb_index to 0
    while ppb_index < ppb_last
        set ppb_part to ppb_parts[ppb_index]
        if ppb_index is 0 then
            set ppb_parent to ppb_part
        else
            set ppb_parent to ppb_parent + "/" + ppb_part
        end
        set ppb_index to ppb_index + 1
    end
    if ppb_parent is "" and text.starts_with(ppb_path, "/") then
        set ppb_parent to "/"
    end
    give back {ok: yes, parent: ppb_parent, base: ppb_base, message: ""}
end
to anchor_close_quiet(handle)
    if handle is nothing then
        give back nothing
    end
    try
        files.close(handle)
    catch error
        give back nothing
    end
    give back nothing
end
to fd_names_snapshot_quiet()
    set fns_out to []
    try
        set fns_entries to path.list("/proc/self/fd")
        if is_list(fns_entries) is no then
            give back fns_out
        end
        set fns_seen to 0
        for each fns_entry in fns_entries
            if fns_seen >= MAX_SELF_FDS then
                break
            end
            set fns_name to to_text(fns_entry)
            if is_digits(fns_name) then
                set fns_seen to fns_seen + 1
                set fns_link to ""
                try
                    set fns_link to to_text(path.readlink("/proc/self/fd/" + fns_name))
                catch error
                    set fns_link to ""
                end
                if fns_link is not "" then
                    set fns_out to push(fns_out, fns_name)
                end
            end
        end
    catch error
        give back fns_out
    end
    give back fns_out
end
to open_pinned_dir_anchor_prevalidated(raw_dir, allow_proc_self)
    // Caller already validated path text, traversal, parent chain and that the
    // directory exists and is not a symlink. Pin the directory through
    // files.open_lines + /proc/self/fd/N and verify the pinned inode still
    // matches the requested path before returning its descriptor path.
    set opda_dir to raw_dir
    set opda_real to ""
    try
        set opda_real to to_text(path.realpath(opda_dir))
    catch error
        set opda_real to ""
    end
    if opda_real is "" then
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: opda_dir, message: "cannot resolve directory path: " + opda_dir}
    end
    set opda_before to fd_names_snapshot_quiet()
    set opda_handle to nothing
    try
        set opda_handle to files.open_lines(opda_real)
    catch error
        set opda_handle to nothing
    end
    if opda_handle is nothing then
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: opda_dir, message: "cannot open directory anchor: " + opda_dir}
    end
    set opda_after to fd_names_snapshot_quiet()
    set opda_fd to ""
    for each opda_after_name in opda_after
        set opda_name to to_text(opda_after_name)
        set opda_was_before to no
        for each opda_before_name in opda_before
            if to_text(opda_before_name) is opda_name then
                set opda_was_before to yes
            end
        end
        if opda_was_before is no then
            set opda_link to ""
            try
                set opda_link to to_text(path.readlink("/proc/self/fd/" + opda_name))
            catch error
                set opda_link to ""
            end
            if opda_link is opda_real then
                if opda_fd is not "" then
                    anchor_close_quiet(opda_handle)
                    give back {ok: no, handle: nothing, fd_path: "", real: "", dir: opda_dir, message: "ambiguous directory descriptor: " + opda_dir}
                end
                set opda_fd to opda_name
            end
        end
    end
    if opda_fd is "" then
        anchor_close_quiet(opda_handle)
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: opda_dir, message: "cannot pin directory descriptor: " + opda_dir}
    end
    set opda_fd_path to "/proc/self/fd/" + opda_fd
    set opda_fd_real to ""
    try
        set opda_fd_real to to_text(path.realpath(opda_fd_path))
    catch error
        set opda_fd_real to ""
    end
    if opda_fd_real is not opda_real then
        anchor_close_quiet(opda_handle)
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: opda_dir, message: "pinned directory changed identity: " + opda_dir}
    end
    try
        if path.same_file(opda_dir, opda_fd_path) is no then
            anchor_close_quiet(opda_handle)
            give back {ok: no, handle: nothing, fd_path: "", real: "", dir: opda_dir, message: "directory anchor mismatch: " + opda_dir}
        end
    catch error
        anchor_close_quiet(opda_handle)
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: opda_dir, message: "cannot verify directory anchor: " + opda_dir}
    end
    give back {ok: yes, handle: opda_handle, fd_path: opda_fd_path, real: opda_real, dir: opda_dir, message: ""}
end
to open_pinned_dir_anchor(raw_dir, allow_proc_self)
    // Runtime lacks openat/O_NOFOLLOW/fstat (SYS-010), so pin the validated
    // directory through files.open_lines + /proc/self/fd/N and resolve child
    // checks through that descriptor path. This closes ancestor/parent swap
    // races after validation while leaving only the core open-time residual.
    set opda_check to path_text_valid(raw_dir, "directory")
    if opda_check.ok is no then
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: opda_check.message}
    end
    set opda_dir to opda_check.path
    if path_has_parent_traversal(opda_dir) is yes then
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: "refusing path with parent traversal: " + opda_dir}
    end
    if allow_proc_self is yes then
        set opda_parent_check to proc_path_parent_chain_check(opda_dir)
    else
        set opda_parent_check to path_parent_chain_check(opda_dir)
    end
    if opda_parent_check.ok is no then
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: opda_parent_check.message}
    end
    set opda_allow_self_link to no
    if allow_proc_self is yes and opda_dir is "/proc/self" then
        set opda_allow_self_link to yes
    end
    set opda_info to path_lstat_record(opda_dir)
    if opda_info.ok is no then
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: opda_info.message}
    end
    if opda_info.exists is no then
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: "directory not found: " + opda_dir}
    end
    if opda_info.symlink is yes and opda_allow_self_link is no then
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: "refusing symbolic link directory: " + opda_dir}
    end
    if opda_info.symlink is no and record_get(opda_info.stat, "kind", "") is not "directory" then
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: "refusing non-directory path: " + opda_dir}
    end
    set opda_real to ""
    try
        set opda_real to to_text(path.realpath(opda_dir))
    catch error
        set opda_real to ""
    end
    if opda_real is "" then
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: "cannot resolve directory path: " + opda_dir}
    end
    set opda_before to fd_names_snapshot_quiet()
    set opda_handle to nothing
    try
        set opda_handle to files.open_lines(opda_real)
    catch error
        set opda_handle to nothing
    end
    if opda_handle is nothing then
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: "cannot open directory anchor: " + opda_dir}
    end
    set opda_after to fd_names_snapshot_quiet()
    set opda_matches to []
    for each opda_after_name in opda_after
        set opda_name to to_text(opda_after_name)
        set opda_was_before to no
        for each opda_before_name in opda_before
            if to_text(opda_before_name) is opda_name then
                set opda_was_before to yes
            end
        end
        if opda_was_before is no then
            set opda_link to ""
            try
                set opda_link to to_text(path.readlink("/proc/self/fd/" + opda_name))
            catch error
                set opda_link to ""
            end
            if opda_link is opda_real then
                set opda_matches to push(opda_matches, opda_name)
            end
        end
    end
    if length(opda_matches) is not 1 then
        anchor_close_quiet(opda_handle)
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: "cannot pin directory descriptor: " + opda_dir}
    end
    set opda_fd_path to "/proc/self/fd/" + opda_matches[0]
    set opda_fd_real to ""
    try
        set opda_fd_real to to_text(path.realpath(opda_fd_path))
    catch error
        set opda_fd_real to ""
    end
    if opda_fd_real is not opda_real then
        anchor_close_quiet(opda_handle)
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: "pinned directory changed identity: " + opda_dir}
    end
    set opda_recheck to path_lstat_record(opda_dir)
    if opda_recheck.ok is no or opda_recheck.exists is no then
        anchor_close_quiet(opda_handle)
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: "directory changed during anchor: " + opda_dir}
    end
    if opda_recheck.symlink is yes and opda_allow_self_link is no then
        anchor_close_quiet(opda_handle)
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: "directory changed during anchor: " + opda_dir}
    end
    if opda_recheck.symlink is no and record_get(opda_recheck.stat, "kind", "") is not "directory" then
        anchor_close_quiet(opda_handle)
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: "directory changed during anchor: " + opda_dir}
    end
    set opda_recheck_real to ""
    try
        set opda_recheck_real to to_text(path.realpath(opda_dir))
    catch error
        set opda_recheck_real to ""
    end
    if opda_recheck_real is not opda_real then
        anchor_close_quiet(opda_handle)
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: "directory identity changed: " + opda_dir}
    end
    try
        if path.same_file(opda_dir, opda_fd_path) is no then
            anchor_close_quiet(opda_handle)
            give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: "directory anchor mismatch: " + opda_dir}
        end
    catch error
        anchor_close_quiet(opda_handle)
        give back {ok: no, handle: nothing, fd_path: "", real: "", dir: "", message: "cannot verify directory anchor: " + opda_dir}
    end
    give back {ok: yes, handle: opda_handle, fd_path: opda_fd_path, real: opda_real, dir: opda_dir, message: ""}
end
to path_race_capabilities()
    give back {ok: yes, openat: no, o_nofollow: no, o_nonblock: no, fstat_handle: no, descriptor_anchor: yes, descriptor_anchored_validation: yes, descriptor_anchored_listing: yes, descriptor_anchored_read: yes, final_component_open_gate: yes, path_based_mutation: yes, path_based_open: yes, swapped_fifo_can_block: yes, fifo_swap_gated: yes, fifo_swap_availability_risk: yes, fifo_swap_gate_mode: "pre-open regular-file identity gate; blocking final open residual documented", race_free: no, blocked_by_core: yes, blocker: "SYS-010", message: "core lacks openat/O_NOFOLLOW/O_NONBLOCK/fstat/renameat, so path-based mutation and the final open keep a documented residual; validation and listing pin parent descriptors via /proc/self/fd/N and reject any observable swap, and a pre-open identity gate rechecks the final component immediately before open, but a FIFO swapped into the final component before core's blocking open can still block the collector (availability risk, formally gated and reported as fifo_swap_gated/fifo_swap_availability_risk/SYS-010)"}
end
to path_final_component_open_gate(open_path, expected_real, expected_size)
    if not is_text(open_path) or open_path is "" then
        give back {ok: no, message: "cannot read: path changed during open"}
    end
    set pfcog_info to path_lstat_record_prechecked(open_path)
    if pfcog_info.ok is no or pfcog_info.exists is no then
        give back {ok: no, message: "cannot read: path changed during open"}
    end
    if pfcog_info.symlink is yes then
        give back {ok: no, message: "cannot read: path changed during open"}
    end
    if record_get(pfcog_info.stat, "kind", "") is not "file" then
        give back {ok: no, message: "cannot read: path changed during open"}
    end
    set pfcog_size to record_get(pfcog_info.stat, "size", nothing)
    if is_finite_number(pfcog_size) is no or pfcog_size < 0 then
        give back {ok: no, message: "cannot read: path changed during open"}
    end
    if expected_size is not nothing then
        if pfcog_size is not expected_size then
            give back {ok: no, message: "cannot read: path changed during open"}
        end
    end
    if is_text(expected_real) and expected_real is not "" then
        set pfcog_real to realpath_text_safe(open_path)
        if pfcog_real is "" or pfcog_real is not expected_real then
            give back {ok: no, message: "cannot read: path changed during open"}
        end
    end
    give back {ok: yes, message: ""}
end
to path_refuses_symlink_with(raw_path, allow_proc_self)
    set prs_path_check to path_text_valid(raw_path, "path")
    if prs_path_check.ok is no then
        give back {ok: no, exists: no, stat: nothing, symlink: no, message: prs_path_check.message}
    end
    set prs_path to prs_path_check.path
    if allow_proc_self is yes then
        set prs_parent to path_parent_chain_check_with(prs_path, yes)
    else
        set prs_parent to path_parent_chain_check_with(prs_path, no)
    end
    if prs_parent.ok is no then
        give back {ok: no, exists: no, stat: nothing, symlink: no, message: prs_parent.message}
    end
    set prs_split to path_parent_and_base(prs_path)
    if prs_split.ok is no then
        give back {ok: no, exists: no, stat: nothing, symlink: no, message: prs_split.message}
    end
    set prs_info to {ok: yes, exists: no, stat: nothing, symlink: no, message: ""}
    if prs_split.parent is not "" and prs_split.base is not "" and prs_split.base is not "." and prs_split.base is not ".." then
        set prs_anchor to open_pinned_dir_anchor_prevalidated(prs_split.parent, allow_proc_self)
        if prs_anchor.ok is no then
            set prs_parent_info to path_lstat_record(prs_split.parent)
            if prs_parent_info.ok is yes and prs_parent_info.exists is no then
                // A missing parent means the target does not exist yet;
                // preserve the previous not-found result so callers can
                // report their own create/write failure, while still refusing
                // any symlinked parent.
                set prs_info to path_lstat_record(prs_path)
                if prs_info.ok is no then
                    give back {ok: no, exists: no, stat: nothing, symlink: no, message: prs_info.message}
                end
            else
                give back {ok: no, exists: no, stat: nothing, symlink: no, message: prs_anchor.message}
            end
        else
            set prs_anchored_path to prs_anchor.fd_path + "/" + prs_split.base
            set prs_info to path_lstat_record_prechecked(prs_anchored_path)
            anchor_close_quiet(prs_anchor.handle)
            if prs_info.ok is no then
                give back {ok: no, exists: no, stat: nothing, symlink: no, message: "cannot inspect path metadata: " + prs_path}
            end
        end
    else
        set prs_info to path_lstat_record(prs_path)
        if prs_info.ok is no then
            give back prs_info
        end
    end
    if prs_info.symlink is yes then
        give back {ok: no, exists: yes, stat: prs_info.stat, symlink: yes, message: "refusing symbolic link path: " + prs_path}
    end
    if prs_info.exists is yes then
        set prs_kind to record_get(prs_info.stat, "kind", "")
        if prs_kind is "" then
            give back {ok: no, exists: yes, stat: prs_info.stat, symlink: no, message: "cannot verify file kind for path: " + prs_path}
        end
        if prs_kind is not "file" then
            give back {ok: no, exists: yes, stat: prs_info.stat, symlink: no, message: "refusing non-regular file path: " + prs_path}
        end
    end
    give back prs_info
end
to path_refuses_symlink(raw_path)
    give back path_refuses_symlink_with(raw_path, no)
end
to proc_path_refuses_symlink(raw_path)
    give back path_refuses_symlink_with(raw_path, yes)
end
to close_handle_quiet(handle)
    if handle is nothing then
        give back nothing
    end
    try
        files.close(handle)
    catch error
        give back nothing
    end
    give back nothing
end
to realpath_text_safe(raw_path)
    set rts_path_check to path_text_valid(raw_path, "path")
    if rts_path_check.ok is no then
        give back ""
    end
    set rts_path to rts_path_check.path
    if path_has_parent_traversal(rts_path) is yes then
        give back ""
    end
    try
        set rts_out to to_text(path.realpath(rts_path))
        if is_text(rts_out) then
            give back rts_out
        end
    catch error
        give back ""
    end
    give back ""
end
to same_file_safe(left_path, right_path)
    set sfs_left_check to path_text_valid(left_path, "path")
    set sfs_right_check to path_text_valid(right_path, "path")
    if sfs_left_check.ok is no or sfs_right_check.ok is no then
        give back no
    end
    set sfs_left to sfs_left_check.path
    set sfs_right to sfs_right_check.path
    if path_has_parent_traversal(sfs_left) is yes or path_has_parent_traversal(sfs_right) is yes then
        give back no
    end
    try
        if path.same_file(sfs_left, sfs_right) is yes then
            give back yes
        end
    catch error
        give back no
    end
    give back no
end
to canonical_path_key(raw_path)
    set cpk_check to path_text_valid(raw_path, "path")
    if cpk_check.ok is no then
        give back ""
    end
    set cpk_text to cpk_check.path
    if path_has_parent_traversal(cpk_text) is yes then
        give back ""
    end
    set cpk_existing to realpath_text_safe(cpk_text)
    if cpk_existing is not "" then
        give back cpk_existing
    end
    set cpk_resolved to ""
    try
        set cpk_resolved to to_text(path.resolve(cpk_text))
    catch error
        set cpk_resolved to cpk_text
    end
    if cpk_resolved is "" then
        give back ""
    end
    set cpk_parts to text.split(cpk_resolved, "/")
    if length(cpk_parts) < 2 then
        give back cpk_resolved
    end
    set cpk_last to length(cpk_parts) - 1
    set cpk_base to cpk_parts[cpk_last]
    set cpk_parent to ""
    set cpk_index to 0
    while cpk_index < cpk_last
        set cpk_part to cpk_parts[cpk_index]
        if cpk_index is 0 then
            set cpk_parent to cpk_part
        else
            set cpk_parent to cpk_parent + "/" + cpk_part
        end
        set cpk_index to cpk_index + 1
    end
    if cpk_parent is "" and text.starts_with(cpk_resolved, "/") then
        set cpk_parent to "/"
    end
    if cpk_base is "" then
        set cpk_parent_real0 to realpath_text_safe(cpk_parent)
        if cpk_parent_real0 is not "" then
            give back cpk_parent_real0
        end
        give back cpk_resolved
    end
    set cpk_parent_real to realpath_text_safe(cpk_parent)
    if cpk_parent_real is "" then
        give back cpk_resolved
    end
    if cpk_parent_real is "/" then
        give back "/" + cpk_base
    end
    give back cpk_parent_real + "/" + cpk_base
end
to path_identity_equal(left_path, right_path)
    set pie_left_check to path_text_valid(left_path, "path")
    set pie_right_check to path_text_valid(right_path, "path")
    if pie_left_check.ok is no or pie_right_check.ok is no then
        give back no
    end
    set pie_left to pie_left_check.path
    set pie_right to pie_right_check.path
    if pie_left is pie_right then
        give back yes
    end
    if path_has_parent_traversal(pie_left) is yes or path_has_parent_traversal(pie_right) is yes then
        give back no
    end
    set pie_left_resolved to pie_left
    set pie_right_resolved to pie_right
    try
        set pie_left_resolved to to_text(path.resolve(pie_left))
    catch error
        set pie_left_resolved to pie_left
    end
    try
        set pie_right_resolved to to_text(path.resolve(pie_right))
    catch error
        set pie_right_resolved to pie_right
    end
    if pie_left_resolved is not "" and pie_left_resolved is pie_right_resolved then
        give back yes
    end
    if same_file_safe(pie_left, pie_right) is yes then
        give back yes
    end
    set pie_left_canonical to canonical_path_key(pie_left)
    set pie_right_canonical to canonical_path_key(pie_right)
    if pie_left_canonical is not "" and pie_left_canonical is pie_right_canonical then
        give back yes
    end
    give back no
end
to list_directory_bounded_with(raw_dir, max_entries, allow_proc_self)
    set ldb_max to 0
    if is_finite_number(max_entries) is yes then
        if math.floor(max_entries) is max_entries and max_entries >= 1 then
            set ldb_max to max_entries
        end
    end
    if ldb_max > MAX_PROC_ENTRIES * 4 then
        set ldb_max to MAX_PROC_ENTRIES * 4
    end
    if ldb_max < 1 then
        give back {ok: no, names: [], truncated: no, count: 0, message: "invalid directory entry limit"}
    end
    set ldb_check to path_text_valid(raw_dir, "directory")
    if ldb_check.ok is no then
        give back {ok: no, names: [], truncated: no, count: 0, message: ldb_check.message}
    end
    set ldb_dir to ldb_check.path
    if allow_proc_self is yes then
        set ldb_parent to proc_path_parent_chain_check(ldb_dir)
    else
        set ldb_parent to path_parent_chain_check(ldb_dir)
    end
    if ldb_parent.ok is no then
        give back {ok: no, names: [], truncated: no, count: 0, message: ldb_parent.message}
    end
    set ldb_info to path_lstat_record(ldb_dir)
    if ldb_info.ok is no then
        give back {ok: no, names: [], truncated: no, count: 0, message: ldb_info.message}
    end
    if ldb_info.exists is no then
        give back {ok: no, names: [], truncated: no, count: 0, message: "directory not found: " + ldb_dir}
    end
    if ldb_info.symlink is yes then
        give back {ok: no, names: [], truncated: no, count: 0, message: "refusing symbolic link directory: " + ldb_dir}
    end
    if record_get(ldb_info.stat, "kind", "") is not "directory" then
        give back {ok: no, names: [], truncated: no, count: 0, message: "refusing non-directory path: " + ldb_dir}
    end
    set ldb_dir_size to record_get(ldb_info.stat, "size", 0)
    if is_finite_number(ldb_dir_size) and ldb_dir_size > MAX_PROC_DIR_BYTES then
        give back {ok: no, names: [], truncated: no, count: 0, message: "directory is too large: " + ldb_dir}
    end
    set ldb_anchor to open_pinned_dir_anchor_prevalidated(ldb_dir, allow_proc_self)
    if ldb_anchor.ok is no then
        give back {ok: no, names: [], truncated: no, count: 0, message: ldb_anchor.message}
    end
    set ldb_entries to []
    try
        set ldb_entries to path.list(ldb_anchor.fd_path)
    catch error of Error problem
        anchor_close_quiet(ldb_anchor.handle)
        give back {ok: no, names: [], truncated: no, count: 0, message: "cannot list " + ldb_dir + ": " + problem.message}
    end
    set ldb_post_info to path_lstat_record_prechecked(ldb_dir)
    set ldb_post_real to ""
    try
        set ldb_post_real to to_text(path.realpath(ldb_dir))
    catch error
        set ldb_post_real to ""
    end
    set ldb_anchor_ok to yes
    if ldb_post_info.ok is no or ldb_post_info.exists is no or ldb_post_info.symlink is yes then
        set ldb_anchor_ok to no
    end
    if ldb_post_info.ok is yes and record_get(ldb_post_info.stat, "kind", "") is not "directory" then
        set ldb_anchor_ok to no
    end
    if ldb_post_real is not ldb_anchor.real then
        set ldb_anchor_ok to no
    end
    try
        if path.same_file(ldb_dir, ldb_anchor.fd_path) is no then
            set ldb_anchor_ok to no
        end
    catch error
        set ldb_anchor_ok to no
    end
    anchor_close_quiet(ldb_anchor.handle)
    if ldb_anchor_ok is no then
        give back {ok: no, names: [], truncated: no, count: 0, message: "directory changed during listing: " + ldb_dir}
    end
    if is_list(ldb_entries) is no then
        give back {ok: no, names: [], truncated: no, count: 0, message: "cannot list " + ldb_dir}
    end
    set ldb_count to length(ldb_entries)
    if ldb_count > ldb_max then
        set ldb_kept to []
        set ldb_index to 0
        while ldb_index < ldb_max and ldb_index < ldb_count
            set ldb_kept to push(ldb_kept, ldb_entries[ldb_index])
            set ldb_index to ldb_index + 1
        end
        give back {ok: yes, names: ldb_kept, truncated: yes, count: ldb_count, message: "directory entry limit reached (" + to_text(ldb_max) + " entries)"}
    end
    give back {ok: yes, names: ldb_entries, truncated: no, count: ldb_count, message: ""}
end
to list_directory_bounded(raw_dir, max_entries)
    give back list_directory_bounded_with(raw_dir, max_entries, no)
end
to proc_list_directory_bounded(raw_dir, max_entries)
    give back list_directory_bounded_with(raw_dir, max_entries, yes)
end
to fd_identity_quiet(fd_path)
    if not is_text(fd_path) or text.starts_with(fd_path, "/proc/self/fd/") is no then
        give back ""
    end
    set fdi_leaf to text.slice(fd_path, 14, length(fd_path) - 14)
    if is_digits(fdi_leaf) is no then
        give back ""
    end
    set fdi_raw to ""
    try
        set fdi_raw to files.read("/proc/self/fdinfo/" + fdi_leaf)
    catch error
        give back ""
    end
    set fdi_ino to ""
    set fdi_mnt to ""
    for each fdi_line in text.split(fdi_raw, "\n")
        if text.starts_with(fdi_line, "ino:") then
            set fdi_ino to text.trim(text.slice(fdi_line, 4, length(fdi_line) - 4))
        else if text.starts_with(fdi_line, "mnt_id:") then
            set fdi_mnt to text.trim(text.slice(fdi_line, 7, length(fdi_line) - 7))
        end
    end
    if fdi_ino is "" or fdi_mnt is "" then
        give back ""
    end
    give back fdi_mnt + ":" + fdi_ino
end
to live_fd_names_quiet()
    set lfn_out to []
    set lfn_listed to proc_list_directory_bounded("/proc/self/fd", MAX_SELF_FDS * 2)
    if lfn_listed.ok is no or lfn_listed.truncated is yes then
        give back lfn_out
    end
    set lfn_entries to lfn_listed.names
    set lfn_seen to 0
    for each lfn_entry in lfn_entries
        if lfn_seen >= MAX_SELF_FDS then
            break
        end
        set lfn_name to to_text(lfn_entry)
        if is_digits(lfn_name) then
            set lfn_seen to lfn_seen + 1
            try
                set lfn_link to to_text(path.readlink("/proc/self/fd/" + lfn_name))
                if lfn_link is not "" then
                    set lfn_out to push(lfn_out, lfn_name)
                end
            catch error
            end
        end
    end
    give back lfn_out
end
to new_fd_for_target(before_names, after_names, target_real)
    if not is_list(before_names) or not is_list(after_names) or not is_text(target_real) or target_real is "" then
        give back ""
    end
    set nft_before_counts to collections.counter(before_names)
    set nft_matches to []
    set nft_checked to 0
    for each nft_entry in after_names
        if nft_checked >= MAX_SELF_FDS then
            break
        end
        set nft_checked to nft_checked + 1
        set nft_name to to_text(nft_entry)
        if collections.count(nft_before_counts, nft_name) is 0 then
            try
                set nft_link to to_text(path.readlink("/proc/self/fd/" + nft_name))
                if nft_link is target_real then
                    set nft_matches to push(nft_matches, nft_name)
                end
            catch error
            end
        end
    end
    if length(nft_matches) is not 1 then
        give back ""
    end
    give back nft_matches[0]
end
to budget_after_consumption(base_budget, start_bytes, start_entries, remaining_bytes, remaining_entries)
    if base_budget is nothing then
        give back nothing
    end
    if is_record(base_budget) is no then
        give back base_budget
    end
    set bac_used_bytes to record_get(base_budget, "used_bytes", 0)
    if is_nonnegative_integer(bac_used_bytes) is no then
        set bac_used_bytes to 0
    end
    set bac_used_entries to record_get(base_budget, "used_entries", 0)
    if is_nonnegative_integer(bac_used_entries) is no then
        set bac_used_entries to 0
    end
    set bac_delta_bytes to start_bytes - remaining_bytes
    if is_finite_number(bac_delta_bytes) is no or bac_delta_bytes < 0 then
        set bac_delta_bytes to 0
    end
    set bac_delta_entries to start_entries - remaining_entries
    if is_finite_number(bac_delta_entries) is no or bac_delta_entries < 0 then
        set bac_delta_entries to 0
    end
    give back {remaining_bytes: remaining_bytes, remaining_entries: remaining_entries, used_bytes: bac_used_bytes + bac_delta_bytes, used_entries: bac_used_entries + bac_delta_entries}
end
to budget_charge_attempt_line(remaining_bytes, remaining_entries, attempt_bytes)
    set bcal_bytes to 0
    if is_nonnegative_integer(remaining_bytes) then
        set bcal_bytes to remaining_bytes
    end
    set bcal_entries to 0
    if is_nonnegative_integer(remaining_entries) then
        set bcal_entries to remaining_entries
    end
    set bcal_cost to 1
    if is_finite_number(attempt_bytes) and attempt_bytes > 1 then
        set bcal_cost to math.floor(attempt_bytes)
    end
    if bcal_cost > bcal_bytes then
        set bcal_cost to bcal_bytes
    end
    if bcal_bytes > 0 and bcal_cost < 1 then
        set bcal_cost to 1
    end
    set bcal_bytes to bcal_bytes - bcal_cost
    if bcal_entries > 0 then
        set bcal_entries to bcal_entries - 1
    end
    give back {remaining_bytes: bcal_bytes, remaining_entries: bcal_entries}
end
to read_text_limited_with(raw_path, max_bytes, label, allow_proc_self, budget, line_limit)
    set rtl_attempt_budget to budget
    set rtl_path_check to path_text_valid(raw_path, label)
    if rtl_path_check.ok is no then
        give back {ok: no, lines: [], text: "", message: rtl_path_check.message, budget: budget, attempt_budget: rtl_attempt_budget}
    end
    set rtl_path to rtl_path_check.path
    if is_finite_number(max_bytes) is no then
        give back {ok: no, lines: [], text: "", message: "invalid " + label + " byte limit", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if max_bytes < 1 then
        give back {ok: no, lines: [], text: "", message: "invalid " + label + " byte limit", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if math.floor(max_bytes) is not max_bytes then
        give back {ok: no, lines: [], text: "", message: "invalid " + label + " byte limit", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if is_finite_number(line_limit) is no then
        give back {ok: no, lines: [], text: "", message: "invalid " + label + " line limit", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if line_limit < 0 then
        give back {ok: no, lines: [], text: "", message: "invalid " + label + " line limit", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if math.floor(line_limit) is not line_limit then
        give back {ok: no, lines: [], text: "", message: "invalid " + label + " line limit", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    set rtl_budget_start_bytes to 0
    set rtl_budget_start_entries to 0
    set rtl_budget_remaining_bytes to 0
    set rtl_budget_remaining_entries to 0
    if budget is not nothing then
        if is_record(budget) is no then
            give back {ok: no, lines: [], text: "", message: "invalid snapshot read budget: " + label, attempt_budget: budget}
        end
        set rtl_budget_bytes to record_get(budget, "remaining_bytes", 0)
        if is_positive_integer(rtl_budget_bytes) is no then
            give back {ok: no, lines: [], text: "", message: "snapshot read budget exceeded: " + label, attempt_budget: budget}
        end
        set rtl_budget_entries to record_get(budget, "remaining_entries", 0)
        if is_positive_integer(rtl_budget_entries) is no then
            give back {ok: no, lines: [], text: "", message: "snapshot entry budget exceeded: " + label, attempt_budget: budget}
        end
        set rtl_budget_start_bytes to rtl_budget_bytes
        set rtl_budget_start_entries to rtl_budget_entries
        set rtl_budget_remaining_bytes to rtl_budget_bytes
        set rtl_budget_remaining_entries to rtl_budget_entries
        set rtl_attempt_budget to budget
    end
    if allow_proc_self is yes then
        set rtl_check to proc_path_refuses_symlink(rtl_path)
    else
        set rtl_check to path_refuses_symlink(rtl_path)
    end
    if rtl_check.ok is no then
        give back {ok: no, lines: [], text: "", message: rtl_check.message, budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if rtl_check.exists is no then
        give back {ok: no, lines: [], text: "", message: label + " not found: " + rtl_path, budget: budget, attempt_budget: rtl_attempt_budget}
    end
    set rtl_size to record_get(rtl_check.stat, "size", nothing)
    if is_finite_number(rtl_size) is no then
        give back {ok: no, lines: [], text: "", message: "cannot verify " + label + " size: " + rtl_path, budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if rtl_size < 0 then
        give back {ok: no, lines: [], text: "", message: "cannot verify " + label + " size: " + rtl_path, budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if rtl_size > max_bytes then
        give back {ok: no, lines: [], text: "", message: label + " is too large: " + rtl_path, budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if record_get(rtl_check.stat, "kind", "") is not "file" then
        give back {ok: no, lines: [], text: "", message: "refusing non-regular file path: " + rtl_path, budget: budget, attempt_budget: rtl_attempt_budget}
    end
    set rtl_real_before to realpath_text_safe(rtl_path)
    if rtl_real_before is "" then
        give back {ok: no, lines: [], text: "", message: "cannot resolve " + label + " path: " + rtl_path, budget: budget, attempt_budget: rtl_attempt_budget}
    end
    // Pin the validated parent directory and open the child through its
    // /proc/self/fd/N anchor. This closes parent/ancestor swap races. Final
    // component open is still path-based because core has no O_NOFOLLOW or
    // O_NONBLOCK open primitive (SYS-010); post-open descriptor identity
    // checks reject any successful swap, while a FIFO swap can still block.
    set rtl_parent_handle to nothing
    set rtl_open_path to rtl_real_before
    set rtl_split to path_parent_and_base(rtl_path)
    if rtl_split.ok is yes then
        if rtl_split.base is not "" and rtl_split.base is not "." and rtl_split.base is not ".." then
            set rtl_parent_dir to rtl_split.parent
            if rtl_parent_dir is "" then
                set rtl_parent_dir to "."
            end
            set rtl_anchor to open_pinned_dir_anchor(rtl_parent_dir, allow_proc_self)
            if rtl_anchor.ok is no then
                give back {ok: no, lines: [], text: "", message: rtl_anchor.message, budget: budget, attempt_budget: rtl_attempt_budget}
            end
            set rtl_parent_handle to rtl_anchor.handle
            set rtl_open_path to rtl_anchor.fd_path + "/" + rtl_split.base
            set rtl_anchor_info to path_lstat_record_prechecked(rtl_open_path)
            if rtl_anchor_info.ok is no or rtl_anchor_info.exists is no then
                anchor_close_quiet(rtl_parent_handle)
                give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path changed during open", budget: budget, attempt_budget: rtl_attempt_budget}
            end
            if rtl_anchor_info.symlink is yes or record_get(rtl_anchor_info.stat, "kind", "") is not "file" then
                anchor_close_quiet(rtl_parent_handle)
                give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path changed during open", budget: budget, attempt_budget: rtl_attempt_budget}
            end
            set rtl_anchor_size to record_get(rtl_anchor_info.stat, "size", nothing)
            if is_finite_number(rtl_anchor_size) is no or rtl_anchor_size < 0 or rtl_anchor_size is not rtl_size then
                anchor_close_quiet(rtl_parent_handle)
                give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path changed during open", budget: budget, attempt_budget: rtl_attempt_budget}
            end
            set rtl_anchor_real to realpath_text_safe(rtl_open_path)
            if rtl_anchor_real is "" or rtl_anchor_real is not rtl_real_before then
                anchor_close_quiet(rtl_parent_handle)
                give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path changed during open", budget: budget, attempt_budget: rtl_attempt_budget}
            end
        end
    end
    // Revalidate the final component as regular immediately before the
    // path-based open. This narrows the swap window but cannot eliminate it:
    // without O_NONBLOCK/O_NOFOLLOW a FIFO swapped in before this open can
    // still block inside core's open call (SYS-010).
    set rtl_open_check to path_lstat_record_prechecked(rtl_open_path)
    if rtl_open_check.ok is no or rtl_open_check.exists is no or rtl_open_check.symlink is yes or record_get(rtl_open_check.stat, "kind", "") is not "file" then
        anchor_close_quiet(rtl_parent_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path changed during open", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    set rtl_open_size to record_get(rtl_open_check.stat, "size", nothing)
    if is_finite_number(rtl_open_size) is no or rtl_open_size < 0 or rtl_open_size is not rtl_size then
        anchor_close_quiet(rtl_parent_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path changed during open", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    set rtl_open_gate to path_final_component_open_gate(rtl_open_path, rtl_real_before, rtl_size)
    if rtl_open_gate.ok is no then
        anchor_close_quiet(rtl_parent_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path changed during open", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    set rtl_before_fds to live_fd_names_quiet()
    set rtl_handle to nothing
    try
        set rtl_handle to files.open_lines(rtl_open_path)
    catch error of Error problem
        anchor_close_quiet(rtl_parent_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": " + problem.message, budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if rtl_handle is nothing then
        anchor_close_quiet(rtl_parent_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": " + rtl_path, budget: budget, attempt_budget: rtl_attempt_budget}
    end
    set rtl_after_fds to live_fd_names_quiet()
    set rtl_fd to new_fd_for_target(rtl_before_fds, rtl_after_fds, rtl_real_before)
    if rtl_fd is "" then
        close_handle_quiet(rtl_handle)
        anchor_close_quiet(rtl_parent_handle)
        give back {ok: no, lines: [], text: "", message: "cannot pin " + label + " descriptor: " + rtl_path, budget: budget, attempt_budget: rtl_attempt_budget}
    end
    set rtl_fd_path to "/proc/self/fd/" + rtl_fd
    set rtl_fd_id to fd_identity_quiet(rtl_fd_path)
    if rtl_fd_id is "" then
        close_handle_quiet(rtl_handle)
        anchor_close_quiet(rtl_parent_handle)
        give back {ok: no, lines: [], text: "", message: "cannot verify " + label + " descriptor identity: " + rtl_path, budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if realpath_text_safe(rtl_fd_path) is not rtl_real_before or same_file_safe(rtl_fd_path, rtl_real_before) is no or same_file_safe(rtl_fd_path, rtl_path) is no then
        close_handle_quiet(rtl_handle)
        anchor_close_quiet(rtl_parent_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path changed during open", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    anchor_close_quiet(rtl_parent_handle)
    // Bind pre-open identity (regular file, exact size, canonical path) to the
    // pinned descriptor before any bytes are read, then require the descriptor
    // identity and path metadata to still agree at the moment of reading.
    if allow_proc_self is yes then
        set rtl_pre_read to proc_path_refuses_symlink(rtl_path)
    else
        set rtl_pre_read to path_refuses_symlink(rtl_path)
    end
    if rtl_pre_read.ok is no or rtl_pre_read.exists is no or rtl_pre_read.symlink is yes then
        close_handle_quiet(rtl_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path changed during open", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if record_get(rtl_pre_read.stat, "kind", "") is not "file" then
        close_handle_quiet(rtl_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path changed during open", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    set rtl_pre_read_size to record_get(rtl_pre_read.stat, "size", nothing)
    if is_finite_number(rtl_pre_read_size) is no or rtl_pre_read_size < 0 or rtl_pre_read_size is not rtl_size then
        close_handle_quiet(rtl_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path changed during open", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if realpath_text_safe(rtl_path) is not rtl_real_before or fd_identity_quiet(rtl_fd_path) is not rtl_fd_id then
        close_handle_quiet(rtl_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": descriptor identity changed", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    set rtl_stream to nothing
    try
        set rtl_stream to files.open_lines(rtl_fd_path)
    catch error of Error problem
        close_handle_quiet(rtl_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": " + problem.message, budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if rtl_stream is nothing then
        close_handle_quiet(rtl_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": " + rtl_path, budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if realpath_text_safe(rtl_fd_path) is not rtl_real_before or fd_identity_quiet(rtl_fd_path) is not rtl_fd_id then
        close_handle_quiet(rtl_stream)
        close_handle_quiet(rtl_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": descriptor identity changed", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    set rtl_lines to []
    set rtl_bytes to 0
    set rtl_line_count to 0
    set rtl_error to ""
    set rtl_consumed_bytes to 0
    set rtl_effective_line_limit to max_bytes
    if line_limit > 0 and line_limit < max_bytes then
        set rtl_effective_line_limit to line_limit
    end
    while yes
        set rtl_line to nothing
        try
            set rtl_line to files.next_line(rtl_stream)
        catch error of Error problem
            set rtl_error to "cannot read " + label + ": " + problem.message
            break
        end
        if rtl_line is nothing then
            break
        end
        if not is_text(rtl_line) then
            if budget is not nothing then
                set rtl_charged to budget_charge_attempt_line(rtl_budget_remaining_bytes, rtl_budget_remaining_entries, 1)
                set rtl_budget_remaining_bytes to rtl_charged.remaining_bytes
                set rtl_budget_remaining_entries to rtl_charged.remaining_entries
            end
            set rtl_error to "cannot read " + label + ": line is not text"
            break
        end
        set rtl_line_chars to length(rtl_line)
        set rtl_line_content_bytes to 0
        try
            set rtl_line_content_bytes to length(bytes.from_text(rtl_line))
        catch error
            if budget is not nothing then
                set rtl_charged to budget_charge_attempt_line(rtl_budget_remaining_bytes, rtl_budget_remaining_entries, rtl_line_chars + 1)
                set rtl_budget_remaining_bytes to rtl_charged.remaining_bytes
                set rtl_budget_remaining_entries to rtl_charged.remaining_entries
            end
            set rtl_error to "cannot read " + label + ": line is not valid UTF-8"
            break
        end
        // files.next_line strips the terminator. Count a separator byte only
        // when the declared file size proves another byte follows this line,
        // so an unterminated final line at exactly max_bytes is accepted.
        set rtl_line_separator_bytes to 0
        if rtl_consumed_bytes + rtl_line_content_bytes < rtl_size then
            set rtl_line_separator_bytes to 1
        end
        set rtl_line_bytes to rtl_line_content_bytes + rtl_line_separator_bytes
        if rtl_line_bytes > rtl_effective_line_limit then
            if budget is not nothing then
                set rtl_charged to budget_charge_attempt_line(rtl_budget_remaining_bytes, rtl_budget_remaining_entries, rtl_line_bytes)
                set rtl_budget_remaining_bytes to rtl_charged.remaining_bytes
                set rtl_budget_remaining_entries to rtl_charged.remaining_entries
            end
            set rtl_error to label + " line is too large: " + rtl_path
            break
        end
        if rtl_bytes + rtl_line_bytes > max_bytes then
            if budget is not nothing then
                set rtl_charged to budget_charge_attempt_line(rtl_budget_remaining_bytes, rtl_budget_remaining_entries, rtl_line_bytes)
                set rtl_budget_remaining_bytes to rtl_charged.remaining_bytes
                set rtl_budget_remaining_entries to rtl_charged.remaining_entries
            end
            set rtl_error to label + " is too large: " + rtl_path
            break
        end
        if rtl_line_count >= MAX_PROC_ENTRIES * 16 then
            if budget is not nothing then
                set rtl_charged to budget_charge_attempt_line(rtl_budget_remaining_bytes, rtl_budget_remaining_entries, rtl_line_bytes)
                set rtl_budget_remaining_bytes to rtl_charged.remaining_bytes
                set rtl_budget_remaining_entries to rtl_charged.remaining_entries
            end
            set rtl_error to label + " has too many lines: " + rtl_path
            break
        end
        if budget is not nothing then
            if is_positive_integer(rtl_budget_remaining_entries) is no then
                set rtl_charged to budget_charge_attempt_line(rtl_budget_remaining_bytes, rtl_budget_remaining_entries, rtl_line_bytes)
                set rtl_budget_remaining_bytes to rtl_charged.remaining_bytes
                set rtl_budget_remaining_entries to rtl_charged.remaining_entries
                set rtl_error to "snapshot entry budget exceeded: " + label
                break
            end
            if is_nonnegative_integer(rtl_budget_remaining_bytes) is no then
                set rtl_charged to budget_charge_attempt_line(rtl_budget_remaining_bytes, rtl_budget_remaining_entries, rtl_line_bytes)
                set rtl_budget_remaining_bytes to rtl_charged.remaining_bytes
                set rtl_budget_remaining_entries to rtl_charged.remaining_entries
                set rtl_error to "snapshot read budget exceeded: " + label
                break
            end
            if rtl_line_bytes > rtl_budget_remaining_bytes then
                set rtl_charged to budget_charge_attempt_line(rtl_budget_remaining_bytes, rtl_budget_remaining_entries, rtl_line_bytes)
                set rtl_budget_remaining_bytes to rtl_charged.remaining_bytes
                set rtl_budget_remaining_entries to rtl_charged.remaining_entries
                set rtl_error to "snapshot read budget exceeded: " + label
                break
            end
            set rtl_budget_remaining_bytes to rtl_budget_remaining_bytes - rtl_line_bytes
            set rtl_budget_remaining_entries to rtl_budget_remaining_entries - 1
        end
        set rtl_lines to push(rtl_lines, rtl_line)
        set rtl_bytes to rtl_bytes + rtl_line_bytes
        set rtl_consumed_bytes to rtl_consumed_bytes + rtl_line_bytes
        set rtl_line_count to rtl_line_count + 1
    end
    set rtl_attempt_budget to budget_after_consumption(budget, rtl_budget_start_bytes, rtl_budget_start_entries, rtl_budget_remaining_bytes, rtl_budget_remaining_entries)
    close_handle_quiet(rtl_stream)
    if rtl_error is not "" then
        close_handle_quiet(rtl_handle)
        give back {ok: no, lines: [], text: "", message: rtl_error, budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if realpath_text_safe(rtl_path) is not rtl_real_before then
        close_handle_quiet(rtl_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path identity changed", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if same_file_safe(rtl_path, rtl_fd_path) is no or same_file_safe(rtl_real_before, rtl_fd_path) is no then
        close_handle_quiet(rtl_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path changed during read", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if fd_identity_quiet(rtl_fd_path) is not rtl_fd_id then
        close_handle_quiet(rtl_handle)
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": descriptor identity changed", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if allow_proc_self is yes then
        set rtl_post_read to proc_path_refuses_symlink(rtl_path)
    else
        set rtl_post_read to path_refuses_symlink(rtl_path)
    end
    close_handle_quiet(rtl_handle)
    if rtl_post_read.ok is no or rtl_post_read.exists is no or rtl_post_read.symlink is yes then
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path changed during read", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    if record_get(rtl_post_read.stat, "kind", "") is not "file" then
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path changed during read", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    set rtl_post_read_size to record_get(rtl_post_read.stat, "size", nothing)
    if is_finite_number(rtl_post_read_size) is no or rtl_post_read_size < 0 or rtl_post_read_size is not rtl_size then
        give back {ok: no, lines: [], text: "", message: "cannot read " + label + ": path changed during read", budget: budget, attempt_budget: rtl_attempt_budget}
    end
    set rtl_final_budget to nothing
    if budget is not nothing then
        set rtl_used_bytes_before to record_get(budget, "used_bytes", 0)
        if is_nonnegative_integer(rtl_used_bytes_before) is no then
            set rtl_used_bytes_before to 0
        end
        set rtl_used_entries_before to record_get(budget, "used_entries", 0)
        if is_nonnegative_integer(rtl_used_entries_before) is no then
            set rtl_used_entries_before to 0
        end
        // Redblue values are copied, so the caller threads the committed
        // budget from this result instead of relying on argument mutation.
        set rtl_final_budget to {remaining_bytes: rtl_budget_remaining_bytes, remaining_entries: rtl_budget_remaining_entries, used_bytes: rtl_used_bytes_before + (rtl_budget_start_bytes - rtl_budget_remaining_bytes), used_entries: rtl_used_entries_before + (rtl_budget_start_entries - rtl_budget_remaining_entries)}
        set rtl_attempt_budget to rtl_final_budget
    end
    give back {ok: yes, lines: rtl_lines, text: text.join(rtl_lines, "\n"), message: "", budget: rtl_final_budget, attempt_budget: rtl_attempt_budget}
end
to read_text_limited(raw_path, max_bytes, label)
    give back read_text_limited_with(raw_path, max_bytes, label, no, nothing, 0)
end
to read_proc_text_limited(path_value, max_bytes, label, budget, line_limit)
    give back read_text_limited_with(path_value, max_bytes, label, yes, budget, line_limit)
end
to new_snapshot_budget()
    give back {remaining_bytes: MAX_SNAPSHOT_BYTES, remaining_entries: MAX_SNAPSHOT_ENTRIES, used_bytes: 0, used_entries: 0}
end
to path_within_root(raw_path, root)
    set pwr_path_check to path_text_valid(raw_path, "path")
    if pwr_path_check.ok is no then
        give back no
    end
    set pwr_root_check to path_text_valid(root, "root")
    if pwr_root_check.ok is no then
        give back no
    end
    set pwr_raw_path to pwr_path_check.path
    set pwr_raw_root to pwr_root_check.path
    if path_has_parent_traversal(pwr_raw_path) is yes or path_has_parent_traversal(pwr_raw_root) is yes then
        give back no
    end
    set pwr_path to ""
    set pwr_root to ""
    try
        set pwr_path to to_text(path.realpath(pwr_raw_path))
    catch error
        give back no
    end
    try
        set pwr_root to to_text(path.realpath(pwr_raw_root))
    catch error
        give back no
    end
    while length(pwr_root) > 1 and text.ends_with(pwr_root, "/")
        set pwr_root to text.slice(pwr_root, 0, length(pwr_root) - 1)
    end
    if pwr_root is "/" then
        give back text.starts_with(pwr_path, "/")
    end
    if pwr_path is pwr_root then
        give back yes
    end
    give back text.starts_with(pwr_path, pwr_root + "/")
end
to pid_text_valid(pid)
    set ptv_pid to to_text(pid)
    if not is_digits(ptv_pid) then
        give back no
    end
    if length(ptv_pid) > MAX_PID_TEXT then
        give back no
    end
    if length(ptv_pid) > 1 and text.starts_with(ptv_pid, "0") then
        give back no
    end
    set ptv_num to integer_or(ptv_pid, 0)
    if ptv_num <= 0 then
        give back no
    end
    if ptv_num > MAX_UID_VALUE then
        give back no
    end
    give back yes
end
// ---- /proc/stat and CPU usage -------------------------------------------
to parse_cpu_line(line)
    set words to split_words(parser_text_bounded(line, MAX_PROC_LINE_BYTES))
    set cpu to {name: text_at(words, 0, ""), user: proc_counter_at(words, 1), nice: proc_counter_at(words, 2), system: proc_counter_at(words, 3), idle: proc_counter_at(words, 4), iowait: proc_counter_at(words, 5), irq: proc_counter_at(words, 6), softirq: proc_counter_at(words, 7), steal: proc_counter_at(words, 8), guest: proc_counter_at(words, 9), guest_nice: proc_counter_at(words, 10), total: 0, busy: 0}
    set cpu.total to clamp(cpu.user + cpu.nice + cpu.system + cpu.idle + cpu.iowait + cpu.irq + cpu.softirq + cpu.steal, 0, MAX_SAFE_INTEGER)
    set cpu.busy to clamp(cpu.user + cpu.nice + cpu.system + cpu.irq + cpu.softirq + cpu.steal, 0, MAX_SAFE_INTEGER)
    give back cpu
end
to zero_cpu()
    give back {name: "cpu", user: 0, nice: 0, system: 0, idle: 0, iowait: 0, irq: 0, softirq: 0, steal: 0, guest: 0, guest_nice: 0, total: 0, busy: 0}
end
to cpu_usage(previous, current)
    set total_delta to current.total - previous.total
    if total_delta <= 0 then
        give back 0
    end
    set idle_before to previous.idle + previous.iowait
    set idle_after to current.idle + current.iowait
    set idle_delta to idle_after - idle_before
    if idle_delta < 0 then
        set idle_delta to 0
    end
    give back clamp((total_delta - idle_delta) / total_delta * 100, 0, 100)
end
to is_core_cpu_name(name)
    give back regex.is_match(name, "^cpu[0-9]+$")
end
to count_cpus(lines)
    set ccp_total to 0
    if not is_list(lines) then
        give back 0
    end
    set ccp_seen to 0
    for each ccp_line in lines
        if ccp_seen >= MAX_PROC_ENTRIES then
            break
        end
        set ccp_seen to ccp_seen + 1
        set ccp_words to split_words(ccp_line)
        if length(ccp_words) > 0 then
            if is_core_cpu_name(ccp_words[0]) then
                set ccp_total to ccp_total + 1
            end
        end
    end
    give back ccp_total
end
to select_cpu_line(lines)
    set scl_fallback to nothing
    if not is_list(lines) then
        give back ""
    end
    set scl_seen to 0
    for each scl_line in lines
        if scl_seen >= MAX_PROC_ENTRIES then
            break
        end
        set scl_seen to scl_seen + 1
        set scl_words to split_words(scl_line)
        if length(scl_words) > 0 then
            if scl_words[0] is "cpu" then
                give back scl_line
            end
            if scl_fallback is nothing then
                if is_core_cpu_name(scl_words[0]) then
                    set scl_fallback to scl_line
                end
            end
        end
    end
    if scl_fallback is nothing then
        give back ""
    end
    give back scl_fallback
end
to parse_cpu_lines(lines)
    if not is_list(lines) then
        set lines to []
    end
    set pcl_line to select_cpu_line(lines)
    set pcl_cpu to zero_cpu()
    if is_text(pcl_line) and pcl_line is not "" then
        set pcl_cpu to parse_cpu_line(pcl_line)
    end
    give back {cpu: pcl_cpu, cpu_count: larger(1, count_cpus(lines))}
end
// ---- /proc/meminfo -------------------------------------------------------
to parse_meminfo(value)
    set pmi_value to parser_text_bounded(value, MAX_PROC_FILE_BYTES)
    set pmi_memory to {total: 0, free: 0, available: 0, buffers: 0, cached: 0, sreclaimable: 0, shmem: 0, swap_total: 0, swap_free: 0, used: 0, used_percent: 0, available_percent: 0, cache: 0, swap_used: 0, swap_percent: 0}
    set pmi_has_available to no
    for each pmi_line in split_lines(pmi_value)
        set pmi_pair to split_key_value(pmi_line)
        set pmi_key to pmi_pair.key
        set pmi_words to split_words(pmi_pair.value)
        if pmi_key is "MemAvailable" then
            if length(pmi_words) > 0 then
                set pmi_available_candidate to integer_or(pmi_words[0], nothing)
                if pmi_available_candidate is not nothing then
                    if pmi_available_candidate >= 0 then
                        set pmi_memory.available to clamp(pmi_available_candidate, 0, MAX_SAFE_INTEGER)
                        set pmi_has_available to yes
                    end
                end
            end
        end
        if length(pmi_words) > 0 then
            set pmi_amount to proc_counter_or(pmi_words[0])
            if pmi_key is "MemTotal" then
                set pmi_memory.total to pmi_amount
            else if pmi_key is "MemFree" then
                set pmi_memory.free to pmi_amount
            else if pmi_key is "MemAvailable" then
            else if pmi_key is "Buffers" then
                set pmi_memory.buffers to pmi_amount
            else if pmi_key is "Cached" then
                set pmi_memory.cached to pmi_amount
            else if pmi_key is "SReclaimable" then
                set pmi_memory.sreclaimable to pmi_amount
            else if pmi_key is "Shmem" then
                set pmi_memory.shmem to pmi_amount
            else if pmi_key is "SwapTotal" then
                set pmi_memory.swap_total to pmi_amount
            else if pmi_key is "SwapFree" then
                set pmi_memory.swap_free to pmi_amount
            end
        end
    end
    if pmi_has_available is no then
        set pmi_memory.available to pmi_memory.free
    end
    set pmi_memory.used to clamp(pmi_memory.total - pmi_memory.available, 0, MAX_SAFE_INTEGER)
    set pmi_memory.cache to clamp(pmi_memory.buffers + pmi_memory.cached + pmi_memory.sreclaimable - pmi_memory.shmem, 0, MAX_SAFE_INTEGER)
    set pmi_memory.swap_used to clamp(pmi_memory.swap_total - pmi_memory.swap_free, 0, MAX_SAFE_INTEGER)
    if pmi_memory.total > 0 then
        set pmi_memory.used_percent to clamp(pmi_memory.used / pmi_memory.total * 100, 0, 100)
        set pmi_memory.available_percent to clamp(pmi_memory.available / pmi_memory.total * 100, 0, 100)
    end
    if pmi_memory.swap_total > 0 then
        set pmi_memory.swap_percent to clamp(pmi_memory.swap_used / pmi_memory.swap_total * 100, 0, 100)
    end
    give back pmi_memory
end
// ---- /proc/<pid> ---------------------------------------------------------
to parse_process_stat(pid, line)
    if not is_text(line) then
        give back nothing
    end
    // Enforce the byte cap before any trim/index/slice so a hostile oversized
    // line cannot amplify scanning or allocations.
    if length(line) > MAX_PROC_LINE_BYTES or text_within_byte_limit(line, MAX_PROC_LINE_BYTES) is no then
        give back nothing
    end
    if text.trim(line) is "" then
        give back nothing
    end
    set pps_opening to text.index_of(line, "(")
    set pps_closing to text.last_index_of(line, ")")
    if pps_opening is nothing or pps_closing is nothing then
        give back nothing
    end
    if pps_closing <= pps_opening then
        give back nothing
    end
    set pps_name to text.slice(line, pps_opening + 1, pps_closing - pps_opening - 1)
    set pps_pid_token to text.trim(text.slice(line, 0, pps_opening))
    if pid_text_valid(pps_pid_token) is no then
        give back nothing
    end
    if pid_text_valid(to_text(pid)) is no then
        give back nothing
    end
    set pps_line_pid to integer_or(pps_pid_token, nothing)
    set pps_arg_pid to integer_or(to_text(pid), nothing)
    if pps_line_pid is nothing or pps_arg_pid is nothing then
        give back nothing
    end
    if pps_line_pid <= 0 or pps_line_pid > MAX_UID_VALUE or pps_arg_pid is not pps_line_pid then
        give back nothing
    end
    set pps_rest to text.slice(line, pps_closing + 1, length(line) - pps_closing - 1)
    set pps_fields to split_words(pps_rest)
    if length(pps_fields) < 22 then
        give back nothing
    end
    set pps_state to pps_fields[0]
    if length(pps_state) is not 1 or not regex.is_match(pps_state, "^[A-Za-z]$") then
        give back nothing
    end
    set pps_field_index to 1
    while pps_field_index < 22
        if integer_or(pps_fields[pps_field_index], nothing) is nothing then
            give back nothing
        end
        set pps_field_index to pps_field_index + 1
    end
    set pps_utime to proc_counter_at(pps_fields, 11)
    set pps_stime to proc_counter_at(pps_fields, 12)
    set pps_rss_pages to proc_counter_at(pps_fields, 21)
    set pps_priority to signed_integer_or(text_at(pps_fields, 15, "0"), 0, -MAX_SAFE_INTEGER, MAX_SAFE_INTEGER)
    set pps_nice_value to signed_integer_or(text_at(pps_fields, 16, "0"), 0, -MAX_SAFE_INTEGER, MAX_SAFE_INTEGER)
    set pps_process to {pid: pps_line_pid, name: pps_name, command: pps_name, state: pps_state, ppid: proc_counter_at(pps_fields, 1), utime: pps_utime, stime: pps_stime, cpu_ticks: clamp(pps_utime + pps_stime, 0, MAX_SAFE_INTEGER), priority: pps_priority, nice: pps_nice_value, threads: proc_counter_at(pps_fields, 17), starttime: proc_counter_at(pps_fields, 19), rss_pages: pps_rss_pages, rss_kb: clamp(pps_rss_pages * 4, 0, MAX_SAFE_INTEGER), uid: -1, cpu: 0, mem_percent: 0}
    give back pps_process
end

to parse_process_status(value)
    set pps_status_value to parser_text_bounded(value, MAX_PROC_FILE_BYTES)
    set status to {uid: -1, rss_kb: 0, vm_size_kb: 0, threads: 0, name: ""}
    for each line in split_lines(pps_status_value)
        set pair to split_key_value(line)
        set key to pair.key
        set words to split_words(pair.value)
        if key is "Uid" then
            if length(words) > 0 then
                set status.uid to signed_integer_or(words[0], -1, -1, MAX_UID_VALUE)
            end
        else if key is "VmRSS" then
            if length(words) > 0 then
                set status.rss_kb to proc_counter_or(words[0])
            end
        else if key is "VmSize" then
            if length(words) > 0 then
                set status.vm_size_kb to proc_counter_or(words[0])
            end
        else if key is "Threads" then
            if length(words) > 0 then
                set status.threads to proc_counter_or(words[0])
            end
        else if key is "Name" then
            set status.name to pair.value
        end
    end
    give back status
end
to parse_cmdline_limited(value, max_chars)
    if not is_text(value) then
        give back ""
    end
    if is_finite_number(max_chars) is no then
        give back ""
    end
    if max_chars < 1 or math.floor(max_chars) is not max_chars then
        give back ""
    end
    set pcl_limit to math.floor(max_chars)
    if pcl_limit > MAX_CMDLINE_BYTES then
        set pcl_limit to MAX_CMDLINE_BYTES
    end
    set pcl_value to value
    if length(pcl_value) > pcl_limit then
        set pcl_value to text.slice(pcl_value, 0, pcl_limit)
    end
    set pcl_parts to text.split(pcl_value, bytes.text([0]))
    set pcl_cleaned to []
    set pcl_bytes to 0
    set pcl_budget to pcl_limit * 4
    if pcl_budget > MAX_CMDLINE_BYTES then
        set pcl_budget to MAX_CMDLINE_BYTES
    end
    for each pcl_part in pcl_parts
        if pcl_part is not "" then
            set pcl_sep to 0
            if length(pcl_cleaned) > 0 then
                set pcl_sep to 1
            end
            if pcl_sep >= pcl_budget or pcl_bytes + pcl_sep >= pcl_budget then
                break
            end
            set pcl_part_bytes to -1
            try
                set pcl_part_bytes to length(bytes.from_text(pcl_part))
            catch error
                give back ""
            end
            if pcl_part_bytes < 0 then
                give back ""
            end
            set pcl_remaining to pcl_budget - pcl_bytes - pcl_sep
            if pcl_part_bytes <= pcl_remaining then
                set pcl_cleaned to push(pcl_cleaned, pcl_part)
                set pcl_bytes to pcl_bytes + pcl_sep + pcl_part_bytes
            else
                set pcl_fit to ""
                set pcl_fit_bytes to 0
                set pcl_char_i to 0
                while pcl_char_i < length(pcl_part)
                    set pcl_char to text.slice(pcl_part, pcl_char_i, 1)
                    set pcl_char_bytes to -1
                    try
                        set pcl_char_bytes to length(bytes.from_text(pcl_char))
                    catch error
                        set pcl_char_bytes to -1
                    end
                    if pcl_char_bytes < 1 then
                        break
                    end
                    if pcl_fit_bytes + pcl_char_bytes > pcl_remaining then
                        break
                    end
                    set pcl_fit to pcl_fit + pcl_char
                    set pcl_fit_bytes to pcl_fit_bytes + pcl_char_bytes
                    set pcl_char_i to pcl_char_i + 1
                end
                if pcl_fit is not "" then
                    set pcl_cleaned to push(pcl_cleaned, pcl_fit)
                    set pcl_bytes to pcl_bytes + pcl_sep + pcl_fit_bytes
                end
                break
            end
        end
    end
    set pcl_output to text.join(pcl_cleaned, " ")
    set pcl_output_bytes to -1
    try
        set pcl_output_bytes to length(bytes.from_text(pcl_output))
    catch error
        give back ""
    end
    if pcl_output_bytes < 0 or pcl_output_bytes > pcl_budget or pcl_output_bytes > MAX_CMDLINE_BYTES then
        give back ""
    end
    give back pcl_output
end
to parse_cmdline(value)
    give back parse_cmdline_limited(value, MAX_SNAPSHOT_COMMAND)
end
to read_text_status(path)
    // Lock payloads are tiny; bound the read to the lock limit before any
    // bytes are materialized instead of reading up to a megabyte first.
    set rts_read to read_text_limited(path, MAX_LOCK_TEXT, "file")
    if rts_read.ok is no then
        give back {ok: no, text: "", message: rts_read.message}
    end
    give back {ok: yes, text: rts_read.text, message: ""}
end
to read_proc_status_budgeted(path_value, max_bytes, budget, line_limit)
    set rpsb_read to read_proc_text_limited(path_value, max_bytes, "file", budget, line_limit)
    set rpsb_attempt to record_get(rpsb_read, "attempt_budget", budget)
    if rpsb_read.ok is no then
        give back {ok: no, text: "", message: rpsb_read.message, budget: budget, attempt_budget: rpsb_attempt}
    end
    give back {ok: yes, text: rpsb_read.text, message: "", budget: record_get(rpsb_read, "budget", budget), attempt_budget: rpsb_attempt}
end
to proc_root_path(root)
    set clean to "/proc"
    if is_text(root) then
        set clean to text.trim(root)
        if clean is "" then
            set clean to "/proc"
        end
    end
    while length(clean) > 1 and text.ends_with(clean, "/")
        set clean to text.slice(clean, 0, length(clean) - 1)
    end
    give back clean
end
to proc_file(root, name)
    set pf_base to proc_root_path(root)
    if pf_base is "/" then
        give back "/" + name
    end
    give back pf_base + "/" + name
end
to read_process_from_budget_result(root, pid, budget)
    set rpf_budget_start to budget
    set rpf_work_budget to budget
    set rpf_pid to to_text(pid)
    if pid_text_valid(rpf_pid) is no then
        give back {ok: no, process: nothing, budget: rpf_budget_start, attempt_budget: rpf_work_budget}
    end
    set rpf_root to proc_root_path(root)
    set rpf_root_check to path_text_valid(rpf_root, "proc root")
    if rpf_root_check.ok is no then
        give back {ok: no, process: nothing, budget: rpf_budget_start, attempt_budget: rpf_work_budget}
    end
    set rpf_stat_path to proc_file(rpf_root, rpf_pid + "/stat")
    if path_within_root(rpf_stat_path, rpf_root) is no then
        give back {ok: no, process: nothing, budget: rpf_budget_start, attempt_budget: rpf_work_budget}
    end
    set rpf_stat_read to read_proc_status_budgeted(rpf_stat_path, MAX_PROC_FILE_BYTES, rpf_work_budget, MAX_PROC_LINE_BYTES)
    set rpf_work_budget to record_get(rpf_stat_read, "attempt_budget", rpf_work_budget)
    if rpf_stat_read.ok is no then
        give back {ok: no, process: nothing, budget: rpf_budget_start, attempt_budget: rpf_work_budget}
    end
    set rpf_work_budget to record_get(rpf_stat_read, "budget", rpf_work_budget)
    set process to parse_process_stat(rpf_pid, rpf_stat_read.text)
    if process is nothing then
        give back {ok: no, process: nothing, budget: rpf_budget_start, attempt_budget: rpf_work_budget}
    end
    set rpf_identity_starttime to process.starttime
    set rpf_status_path to proc_file(rpf_root, rpf_pid + "/status")
    set rpf_status_text to nothing
    if path_within_root(rpf_status_path, rpf_root) is yes then
        set rpf_status_read to read_proc_status_budgeted(rpf_status_path, MAX_PROC_FILE_BYTES, rpf_work_budget, MAX_PROC_LINE_BYTES)
        set rpf_work_budget to record_get(rpf_status_read, "attempt_budget", rpf_work_budget)
        if rpf_status_read.ok is yes then
            set rpf_status_text to rpf_status_read.text
            set rpf_work_budget to record_get(rpf_status_read, "budget", rpf_work_budget)
        end
    end
    if rpf_status_text is not nothing then
        set status to parse_process_status(rpf_status_text)
        if status.rss_kb > 0 then
            set process.rss_kb to status.rss_kb
        end
        if status.uid >= 0 then
            set process.uid to status.uid
        end
        if status.threads > 0 then
            set process.threads to status.threads
        end
        if status.name is not "" then
            set process.name to status.name
        end
    end
    set rpf_cmdline_path to proc_file(rpf_root, rpf_pid + "/cmdline")
    set rpf_cmdline_text to nothing
    if path_within_root(rpf_cmdline_path, rpf_root) is yes then
        set rpf_cmdline_read to read_proc_status_budgeted(rpf_cmdline_path, MAX_CMDLINE_BYTES, rpf_work_budget, MAX_CMDLINE_BYTES)
        set rpf_work_budget to record_get(rpf_cmdline_read, "attempt_budget", rpf_work_budget)
        if rpf_cmdline_read.ok is yes then
            set rpf_cmdline_text to rpf_cmdline_read.text
            set rpf_work_budget to record_get(rpf_cmdline_read, "budget", rpf_work_budget)
        end
    end
    if rpf_cmdline_text is not nothing and length(rpf_cmdline_text) > 0 then
        set command to parse_cmdline_limited(rpf_cmdline_text, MAX_SNAPSHOT_COMMAND * 4)
        if command is not "" then
            set process.command to command
        end
    end
    set rpf_recheck_read to read_proc_status_budgeted(rpf_stat_path, MAX_PROC_FILE_BYTES, rpf_work_budget, MAX_PROC_LINE_BYTES)
    set rpf_work_budget to record_get(rpf_recheck_read, "attempt_budget", rpf_work_budget)
    if rpf_recheck_read.ok is no then
        give back {ok: no, process: nothing, budget: rpf_budget_start, attempt_budget: rpf_work_budget}
    end
    set rpf_work_budget to record_get(rpf_recheck_read, "budget", rpf_work_budget)
    set rpf_recheck to parse_process_stat(rpf_pid, rpf_recheck_read.text)
    if rpf_recheck is nothing then
        give back {ok: no, process: nothing, budget: rpf_budget_start, attempt_budget: rpf_work_budget}
    end
    if rpf_recheck.starttime is not rpf_identity_starttime then
        give back {ok: no, process: nothing, budget: rpf_budget_start, attempt_budget: rpf_work_budget}
    end
    if rpf_recheck.pid is not process.pid then
        give back {ok: no, process: nothing, budget: rpf_budget_start, attempt_budget: rpf_work_budget}
    end
    if process.command is "" then
        set process.command to process.name
    end
    give back {ok: yes, process: process, budget: rpf_work_budget, attempt_budget: rpf_work_budget}
end
to read_process_from_budget(root, pid, budget)
    set rpfb_result to read_process_from_budget_result(root, pid, budget)
    if rpfb_result.ok is yes then
        give back rpfb_result.process
    end
    give back nothing
end
to read_process_from(root, pid)
    give back read_process_from_budget(root, pid, new_snapshot_budget())
end
to read_process(pid)
    give back read_process_from("/proc", pid)
end
to current_pid(root)
    set cp_read to read_proc_status_budgeted(proc_file(root, "self/stat"), MAX_PROC_FILE_BYTES, nothing, MAX_PROC_LINE_BYTES)
    if cp_read.ok is yes then
        set cp_words to split_words(cp_read.text)
        set cp_pid to signed_integer_or(text_at(cp_words, 0, "0"), 0, 1, MAX_UID_VALUE)
        if cp_pid > 0 then
            give back cp_pid
        end
    end
    give back 0
end
to list_processes_checked_budget(root, budget)
    set processes to []
    set lpc_errors to []
    set lpc_budget_hit to no
    set lpc_truncated to no
    set lpc_degraded to no
    set lpc_process_error_count to 0
    set lpc_attempted to 0
    set lpc_base to proc_root_path(root)
    set lpc_root_check to path_text_valid(lpc_base, "proc root")
    if lpc_root_check.ok is no then
        give back {ok: no, processes: processes, errors: [lpc_root_check.message], degraded: yes, truncated: no, limit_hit: no, budget_hit: no, process_errors: 0, attempted: 0, budget: budget}
    end
    set lpc_base to lpc_root_check.path
    set lpc_chain_check to proc_path_parent_chain_check(lpc_base)
    if lpc_chain_check.ok is no then
        give back {ok: no, processes: processes, errors: [lpc_chain_check.message], degraded: yes, truncated: no, limit_hit: no, budget_hit: no, process_errors: 0, attempted: 0, budget: budget}
    end
    set lpc_root_info to path_lstat_record(lpc_base)
    if lpc_root_info.ok is no or lpc_root_info.exists is no then
        give back {ok: no, processes: processes, errors: ["cannot inspect proc root: " + lpc_base], degraded: yes, truncated: no, limit_hit: no, budget_hit: no, process_errors: 0, attempted: 0, budget: budget}
    end
    if lpc_root_info.symlink is yes then
        give back {ok: no, processes: processes, errors: ["refusing symbolic link proc root: " + lpc_base], degraded: yes, truncated: no, limit_hit: no, budget_hit: no, process_errors: 0, attempted: 0, budget: budget}
    end
    if record_get(lpc_root_info.stat, "kind", "") is not "directory" then
        give back {ok: no, processes: processes, errors: ["proc root is not a directory: " + lpc_base], degraded: yes, truncated: no, limit_hit: no, budget_hit: no, process_errors: 0, attempted: 0, budget: budget}
    end
    set lpc_root_size to record_get(lpc_root_info.stat, "size", 0)
    if is_finite_number(lpc_root_size) and lpc_root_size > MAX_PROC_DIR_BYTES then
        give back {ok: no, processes: processes, errors: ["proc root is too large: " + lpc_base], degraded: yes, truncated: no, limit_hit: no, budget_hit: no, process_errors: 0, attempted: 0, budget: budget}
    end
    set lpc_listing to proc_list_directory_bounded(lpc_base, MAX_PROC_ENTRIES)
    if lpc_listing.ok is no then
        give back {ok: no, processes: processes, errors: [lpc_listing.message], degraded: yes, truncated: no, limit_hit: no, budget_hit: no, process_errors: 0, attempted: 0, budget: budget}
    end
    set lpc_names to lpc_listing.names
    if lpc_listing.truncated is yes then
        set lpc_errors to push(lpc_errors, "process directory limit reached (" + to_text(MAX_PROC_ENTRIES) + " entries)")
        set lpc_truncated to yes
        set lpc_degraded to yes
    end
    set lpc_len to length(lpc_names)
    set lpc_hit_limit to no
    set lpc_index to 0
    while lpc_index < lpc_len
        set lpc_name to lpc_names[lpc_index]
        if pid_text_valid(lpc_name) is yes then
            if length(processes) >= MAX_PROC_ENTRIES then
                set lpc_hit_limit to yes
                break
            end
            set lpc_attempted to lpc_attempted + 1
            if budget is not nothing then
                set lpc_rem_bytes to record_get(budget, "remaining_bytes", 0)
                set lpc_rem_entries to record_get(budget, "remaining_entries", 0)
                if is_finite_number(lpc_rem_bytes) is no then
                    set lpc_budget_hit to yes
                    break
                end
                if lpc_rem_bytes < 16 then
                    set lpc_budget_hit to yes
                    break
                end
                if is_finite_number(lpc_rem_entries) is no then
                    set lpc_budget_hit to yes
                    break
                end
                if lpc_rem_entries < 1 then
                    set lpc_budget_hit to yes
                    break
                end
            end
            // Each process attempt reads against a private copy of the shared
            // budget. A fully validated process commits its exact charges; a
            // failed or incomplete attempt still charges every byte/entry it
            // consumed so repeated collector errors cannot bypass the budget.
            set lpc_attempt_budget to nothing
            if budget is not nothing then
                set lpc_attempt_budget to {remaining_bytes: record_get(budget, "remaining_bytes", 0), remaining_entries: record_get(budget, "remaining_entries", 0), used_bytes: record_get(budget, "used_bytes", 0), used_entries: record_get(budget, "used_entries", 0)}
            end
            set lpc_attempt_result to nothing
            try
                set lpc_attempt_result to read_process_from_budget_result(lpc_base, lpc_name, lpc_attempt_budget)
            catch error
                set lpc_attempt_result to nothing
            end
            if lpc_attempt_result is not nothing and lpc_attempt_result.ok is yes then
                set processes to push(processes, lpc_attempt_result.process)
                if budget is not nothing then
                    set lpc_attempt_budget to record_get(lpc_attempt_result, "budget", lpc_attempt_budget)
                    set lpc_attempt_entries_after to record_get(lpc_attempt_budget, "remaining_entries", 0)
                    if is_finite_number(lpc_attempt_entries_after) and lpc_attempt_entries_after > 0 then
                        set lpc_attempt_budget.remaining_entries to lpc_attempt_entries_after - 1
                        set lpc_attempt_used_entries to record_get(lpc_attempt_budget, "used_entries", 0)
                        if is_nonnegative_integer(lpc_attempt_used_entries) then
                            set lpc_attempt_budget.used_entries to lpc_attempt_used_entries + 1
                        end
                    end
                    set budget to lpc_attempt_budget
                end
            else
                if budget is not nothing then
                    if lpc_attempt_result is not nothing then
                        set lpc_failed_budget to record_get(lpc_attempt_result, "attempt_budget", lpc_attempt_budget)
                        if is_record(lpc_failed_budget) is yes then
                            set budget to lpc_failed_budget
                        end
                    else
                        set lpc_fail_rem_bytes to record_get(budget, "remaining_bytes", 0)
                        set lpc_fail_rem_entries to record_get(budget, "remaining_entries", 0)
                        if is_finite_number(lpc_fail_rem_bytes) is yes and is_finite_number(lpc_fail_rem_entries) is yes then
                            set lpc_fail_next_bytes to larger(0, lpc_fail_rem_bytes - 16)
                            set lpc_fail_next_entries to larger(0, lpc_fail_rem_entries - 1)
                            set budget to budget_after_consumption(budget, lpc_fail_rem_bytes, lpc_fail_rem_entries, lpc_fail_next_bytes, lpc_fail_next_entries)
                        end
                    end
                end
                set lpc_process_error_count to lpc_process_error_count + 1
                if length(lpc_errors) < MAX_SNAPSHOT_ERRORS then
                    set lpc_errors to push(lpc_errors, "cannot read process " + lpc_name)
                end
            end
        end
        set lpc_index to lpc_index + 1
    end
    if lpc_budget_hit is yes then
        set lpc_degraded to yes
        if length(lpc_errors) < MAX_SNAPSHOT_ERRORS then
            set lpc_errors to push(lpc_errors, "snapshot read budget exceeded while listing processes")
        end
    end
    if lpc_hit_limit is yes then
        set lpc_degraded to yes
        if length(lpc_errors) < MAX_SNAPSHOT_ERRORS then
            set lpc_errors to push(lpc_errors, "process limit reached (" + to_text(MAX_PROC_ENTRIES) + ")")
        end
    end
    if lpc_process_error_count > 0 then
        set lpc_degraded to yes
    end
    give back {ok: yes, processes: processes, errors: lpc_errors, degraded: lpc_degraded, truncated: lpc_truncated, limit_hit: lpc_hit_limit, budget_hit: lpc_budget_hit, process_errors: lpc_process_error_count, attempted: lpc_attempted, budget: budget}
end
to list_processes_checked(root)
    give back list_processes_checked_budget(root, new_snapshot_budget())
end
to list_processes_from(root)
    give back list_processes_checked(root).processes
end
to list_processes()
    give back list_processes_from("/proc")
end
// ---- /proc/loadavg and /proc/uptime -------------------------------------
to parse_loadavg(value)
    set pla_words to split_words(parser_text_bounded(value, MAX_PROC_LINE_BYTES))
    set pla_load to {one: nonnegative(number_at(pla_words, 0)), five: nonnegative(number_at(pla_words, 1)), fifteen: nonnegative(number_at(pla_words, 2)), running: 0, total_tasks: 0, last_pid: signed_integer_or(text_at(pla_words, 4, "0"), 0, 0, MAX_SAFE_INTEGER)}
    if length(pla_words) > 3 then
        set pla_counts to split_delimited_bounded(pla_words[3], "/", 2, MAX_NUMBER_TOKEN, no)
        if length(pla_counts) > 0 then
            if is_digits(pla_counts[0]) then
                set pla_load.running to clamp(integer_or(pla_counts[0], 0), 0, 1000000000)
            end
        end
        if length(pla_counts) > 1 then
            if is_digits(pla_counts[1]) then
                set pla_load.total_tasks to clamp(integer_or(pla_counts[1], 0), 0, 1000000000)
            end
        end
    end
    give back pla_load
end
to format_duration(seconds)
    set fdu_seconds to 0
    if is_finite_number(seconds) then
        set fdu_seconds to clamp(seconds, 0, MAX_SAFE_INTEGER)
    else
        set fdu_seconds to clamp(number_or(seconds, 0), 0, MAX_SAFE_INTEGER)
    end
    set fdu_total to math.floor(fdu_seconds)
    set fdu_days to math.floor(fdu_total / 86400)
    set fdu_hours to math.floor(fdu_total % 86400 / 3600)
    set fdu_minutes to math.floor(fdu_total % 3600 / 60)
    set fdu_secs to fdu_total % 60
    if fdu_days > 0 then
        give back to_text(fdu_days) + "d " + to_text(fdu_hours) + "h " + to_text(fdu_minutes) + "m"
    end
    if fdu_hours > 0 then
        give back to_text(fdu_hours) + "h " + to_text(fdu_minutes) + "m"
    end
    if fdu_minutes > 0 then
        give back to_text(fdu_minutes) + "m " + to_text(fdu_secs) + "s"
    end
    give back to_text(fdu_secs) + "s"
end
to parse_uptime(value)
    set pup_words to split_words(parser_text_bounded(value, MAX_PROC_LINE_BYTES))
    set pup_seconds to nonnegative(number_at(pup_words, 0))
    set pup_total to math.floor(pup_seconds)
    give back {seconds: pup_seconds, days: math.floor(pup_total / 86400), hours: math.floor(pup_total % 86400 / 3600), minutes: math.floor(pup_total % 3600 / 60), text: format_duration(pup_seconds)}
end
// ---- Snapshots and views -------------------------------------------------
to collect_snapshot_from(root)
    set base to proc_root_path(root)
    set snapshot_budget to new_snapshot_budget()
    set stat_read to read_proc_text_limited(proc_file(base, "stat"), MAX_PROC_FILE_BYTES, "stat", snapshot_budget, MAX_PROC_LINE_BYTES)
    set snapshot_budget to record_get(stat_read, "budget", snapshot_budget)
    set mem_read to read_proc_text_limited(proc_file(base, "meminfo"), MAX_PROC_FILE_BYTES, "meminfo", snapshot_budget, MAX_PROC_LINE_BYTES)
    set snapshot_budget to record_get(mem_read, "budget", snapshot_budget)
    set errors to []
    set degraded to no
    if stat_read.ok is no then
        set errors to push(errors, "stat unavailable: " + stat_read.message)
        set degraded to yes
    end
    if mem_read.ok is no then
        set errors to push(errors, "meminfo unavailable: " + mem_read.message)
        set degraded to yes
    end
    set stat_lines to split_lines(stat_read.text)
    set parsed_cpu to {cpu: zero_cpu(), cpu_count: 1}
    try
        set parsed_cpu to parse_cpu_lines(stat_lines)
    catch error
        set degraded to yes
        set errors to push(errors, "stat could not be parsed")
    end
    set cpu to parsed_cpu.cpu
    if stat_read.ok is yes and text.trim(stat_read.text) is "" then
        set degraded to yes
        set errors to push(errors, "stat is empty")
    end
    if cpu.total <= 0 then
        if stat_read.ok is yes then
            set degraded to yes
            set errors to push(errors, "stat has no usable CPU counters")
        end
    end
    set memory to {total: 0, free: 0, available: 0, buffers: 0, cached: 0, sreclaimable: 0, shmem: 0, swap_total: 0, swap_free: 0, used: 0, used_percent: 0, available_percent: 0, cache: 0, swap_used: 0, swap_percent: 0}
    try
        set memory to parse_meminfo(mem_read.text)
    catch error
        set degraded to yes
        set errors to push(errors, "meminfo could not be parsed")
    end
    if mem_read.ok is yes and text.trim(mem_read.text) is "" then
        set degraded to yes
        set errors to push(errors, "meminfo is empty")
    end
    if mem_read.ok is yes and memory.total <= 0 then
        set degraded to yes
        set errors to push(errors, "meminfo has no MemTotal")
    end
    set process_read to list_processes_checked_budget(base, snapshot_budget)
    set snapshot_budget to record_get(process_read, "budget", snapshot_budget)
    if process_read.ok is no then
        set degraded to yes
    end
    if record_get(process_read, "degraded", no) is yes then
        set degraded to yes
    end
    for each process_error in process_read.errors
        set errors to push(errors, process_error)
        if text.contains(process_error, "budget") then
            set degraded to yes
        end
    end
    set load_read to read_proc_text_limited(proc_file(base, "loadavg"), MAX_PROC_FILE_BYTES, "loadavg", snapshot_budget, MAX_PROC_LINE_BYTES)
    set snapshot_budget to record_get(load_read, "budget", snapshot_budget)
    set load to {one: 0, five: 0, fifteen: 0, running: 0, total_tasks: 0, last_pid: 0}
    if load_read.ok is yes then
        try
            set load to parse_loadavg(load_read.text)
        catch error
            set degraded to yes
            set errors to push(errors, "loadavg could not be parsed")
        end
        if length(split_words(load_read.text)) < 4 then
            set degraded to yes
            set errors to push(errors, "loadavg is incomplete")
        end
    else
        set degraded to yes
        set errors to push(errors, "loadavg unavailable: " + load_read.message)
    end
    set uptime_read to read_proc_text_limited(proc_file(base, "uptime"), MAX_PROC_FILE_BYTES, "uptime", snapshot_budget, MAX_PROC_LINE_BYTES)
    set snapshot_budget to record_get(uptime_read, "budget", snapshot_budget)
    set uptime to {seconds: 0, days: 0, hours: 0, minutes: 0, text: "0s"}
    if uptime_read.ok is yes then
        try
            set uptime to parse_uptime(uptime_read.text)
        catch error
            set degraded to yes
            set errors to push(errors, "uptime could not be parsed")
        end
        if length(split_words(uptime_read.text)) < 2 then
            set degraded to yes
            set errors to push(errors, "uptime is incomplete")
        end
    else
        set degraded to yes
        set errors to push(errors, "uptime unavailable: " + uptime_read.message)
    end
    if length(errors) > MAX_SNAPSHOT_ERRORS then
        set cse_errors to []
        set cse_index to 0
        while cse_index < MAX_SNAPSHOT_ERRORS
            set cse_errors to push(cse_errors, errors[cse_index])
            set cse_index to cse_index + 1
        end
        set errors to cse_errors
    end
    set now to time.now()
    give back {cpu: cpu, cpu_count: parsed_cpu.cpu_count, memory: memory, load: load, uptime: uptime, processes: process_read.processes, time_text: time.format(now.seconds, "%H:%M:%S"), epoch: math.floor(now.seconds), proc_root: base, degraded: degraded, errors: errors}
end
to collect_snapshot()
    give back collect_snapshot_from("/proc")
end
to find_process(processes, pid)
    for each process in processes
        if process.pid is pid then
            give back process
        end
    end
    give back nothing
end
// PID reuse guard: a baseline entry with a different starttime belongs to an
// earlier process that happened to share the same pid, so its tick counters
// must not be charged to the new process. starttime is a kernel tick count;
// zero is a valid nonnegative value. A missing, negative, fractional, or
// otherwise malformed starttime leaves identity unverifiable and fails closed.
to same_process_identity(process, prior)
    if prior is nothing then
        give back no
    end
    if not is_record(process) or not is_record(prior) then
        give back no
    end
    set spi_current to record_get(process, "starttime", nothing)
    set spi_prior to record_get(prior, "starttime", nothing)
    if is_nonnegative_integer(spi_current) is no then
        give back no
    end
    if is_nonnegative_integer(spi_prior) is no then
        give back no
    end
    if spi_current is not spi_prior then
        give back no
    end
    give back yes
end
to decorate_process(process, previous_processes, elapsed_ticks, total_memory, cpu_count)
    set prior to find_process(previous_processes, process.pid)
    set tick_delta to 0
    if same_process_identity(process, prior) is yes then
        set tick_delta to process.cpu_ticks - prior.cpu_ticks
        if tick_delta < 0 then
            set tick_delta to 0
        end
    end
    set cpu to 0
    if elapsed_ticks > 0 then
        set cpu to tick_delta / elapsed_ticks * 100 * cpu_count
    end
    set memory_percent to 0
    if total_memory > 0 then
        set memory_percent to process.rss_kb / total_memory * 100
    end
    give back {pid: process.pid, name: process.name, command: process.command, state: process.state, ppid: process.ppid, uid: process.uid, threads: process.threads, rss_kb: process.rss_kb, cpu_ticks: process.cpu_ticks, starttime: record_get(process, "starttime", 0), cpu: clamp(cpu, 0, 100 * cpu_count), mem_percent: clamp(memory_percent, 0, 100)}
end
to build_view(previous, current)
    set elapsed_ticks to current.cpu.total - previous.cpu.total
    if elapsed_ticks < 0 then
        set elapsed_ticks to 0
    end
    set processes to []
    for each process in current.processes
        set decorated to decorate_process(process, previous.processes, elapsed_ticks, current.memory.total, current.cpu_count)
        set processes to push(processes, decorated)
    end
    set degraded to no
    if record_get(current, "degraded", no) is yes then
        set degraded to yes
    end
    give back {cpu_usage: cpu_usage(previous.cpu, current.cpu), cpu_count: current.cpu_count, memory: current.memory, load: record_get(current, "load", {one: 0, five: 0, fifteen: 0, running: 0, total_tasks: 0, last_pid: 0}), uptime: record_get(current, "uptime", {seconds: 0, days: 0, hours: 0, minutes: 0, text: "0s"}), processes: processes, total_processes: length(processes), time_text: current.time_text, elapsed_ticks: elapsed_ticks, epoch: record_get(current, "epoch", 0), proc_root: record_get(current, "proc_root", "/proc"), degraded: degraded, errors: record_get(current, "errors", [])}
end
// ---- Rolling history and persistence ------------------------------------
to drop_first(values)
    set df_out to []
    set df_index to 0
    for each value in values
        if df_index >= 1 then
            set df_out to push(df_out, value)
        end
        set df_index to df_index + 1
    end
    give back df_out
end
to initial_history(capacity)
    set cap to number_or(capacity, DEFAULT_HISTORY_CAPACITY)
    set cap to clamp(math.floor(cap), 1, MAX_HISTORY_CAPACITY)
    give back {capacity: cap, samples: [], baseline: nothing, saves: 0, errors: 0, loads: 0, corruptions: 0, session: "", started_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S")}
end
to append_sample(values, value, capacity)
    set as_cap to clamp(math.floor(number_or(capacity, DEFAULT_HISTORY_CAPACITY)), 1, MAX_HISTORY_CAPACITY)
    set as_out to []
    if is_list(values) then
        for each as_item in values
            set as_out to push(as_out, as_item)
        end
    end
    set as_out to push(as_out, value)
    if length(as_out) > as_cap then
        set as_start to length(as_out) - as_cap
        set as_trimmed to []
        set as_index to as_start
        while as_index < length(as_out)
            set as_trimmed to push(as_trimmed, as_out[as_index])
            set as_index to as_index + 1
        end
        give back as_trimmed
    end
    give back as_out
end
to bounded_nonneg_int(value)
    set bni_value to integer_or(value, 0)
    if bni_value < 0 then
        give back 0
    end
    if bni_value > MAX_SAFE_INTEGER then
        give back MAX_SAFE_INTEGER
    end
    give back bni_value
end
to bounded_fraction(value, low, high)
    if is_finite_number(value) is no then
        give back low
    end
    if value < low then
        give back low
    end
    if value > high then
        give back high
    end
    give back value
end
to sanitize_cpu_record(cpu)
    set sc_cpu to zero_cpu()
    if not is_record(cpu) then
        give back sc_cpu
    end
    set sc_cpu.name to sanitize_display(record_get(cpu, "name", "cpu"), 32)
    set sc_cpu.user to bounded_nonneg_int(record_get(cpu, "user", 0))
    set sc_cpu.nice to bounded_nonneg_int(record_get(cpu, "nice", 0))
    set sc_cpu.system to bounded_nonneg_int(record_get(cpu, "system", 0))
    set sc_cpu.idle to bounded_nonneg_int(record_get(cpu, "idle", 0))
    set sc_cpu.iowait to bounded_nonneg_int(record_get(cpu, "iowait", 0))
    set sc_cpu.irq to bounded_nonneg_int(record_get(cpu, "irq", 0))
    set sc_cpu.softirq to bounded_nonneg_int(record_get(cpu, "softirq", 0))
    set sc_cpu.steal to bounded_nonneg_int(record_get(cpu, "steal", 0))
    set sc_cpu.guest to bounded_nonneg_int(record_get(cpu, "guest", 0))
    set sc_cpu.guest_nice to bounded_nonneg_int(record_get(cpu, "guest_nice", 0))
    set sc_cpu.total to bounded_nonneg_int(record_get(cpu, "total", 0))
    set sc_cpu.busy to bounded_nonneg_int(record_get(cpu, "busy", 0))
    give back sc_cpu
end
to sanitize_memory_record(memory)
    set sm_memory to {total: 0, free: 0, available: 0, buffers: 0, cached: 0, sreclaimable: 0, shmem: 0, swap_total: 0, swap_free: 0, used: 0, used_percent: 0, available_percent: 0, cache: 0, swap_used: 0, swap_percent: 0}
    if not is_record(memory) then
        give back sm_memory
    end
    set sm_memory.total to bounded_nonneg_int(record_get(memory, "total", 0))
    set sm_memory.free to bounded_nonneg_int(record_get(memory, "free", 0))
    set sm_memory.available to bounded_nonneg_int(record_get(memory, "available", 0))
    set sm_memory.buffers to bounded_nonneg_int(record_get(memory, "buffers", 0))
    set sm_memory.cached to bounded_nonneg_int(record_get(memory, "cached", 0))
    set sm_memory.sreclaimable to bounded_nonneg_int(record_get(memory, "sreclaimable", 0))
    set sm_memory.shmem to bounded_nonneg_int(record_get(memory, "shmem", 0))
    set sm_memory.swap_total to bounded_nonneg_int(record_get(memory, "swap_total", 0))
    set sm_memory.swap_free to bounded_nonneg_int(record_get(memory, "swap_free", 0))
    set sm_memory.used to bounded_nonneg_int(record_get(memory, "used", 0))
    set sm_memory.cache to bounded_nonneg_int(record_get(memory, "cache", 0))
    set sm_memory.swap_used to bounded_nonneg_int(record_get(memory, "swap_used", 0))
    set sm_memory.used_percent to bounded_fraction(record_get(memory, "used_percent", 0), 0, 100)
    set sm_memory.available_percent to bounded_fraction(record_get(memory, "available_percent", 0), 0, 100)
    set sm_memory.swap_percent to bounded_fraction(record_get(memory, "swap_percent", 0), 0, 100)
    give back sm_memory
end
to sanitize_load_record(load)
    set sl_load to {one: 0, five: 0, fifteen: 0, running: 0, total_tasks: 0, last_pid: 0}
    if not is_record(load) then
        give back sl_load
    end
    set sl_load.one to bounded_fraction(record_get(load, "one", 0), 0, MAX_SAFE_INTEGER)
    set sl_load.five to bounded_fraction(record_get(load, "five", 0), 0, MAX_SAFE_INTEGER)
    set sl_load.fifteen to bounded_fraction(record_get(load, "fifteen", 0), 0, MAX_SAFE_INTEGER)
    set sl_load.running to bounded_nonneg_int(record_get(load, "running", 0))
    set sl_load.total_tasks to bounded_nonneg_int(record_get(load, "total_tasks", 0))
    set sl_load.last_pid to bounded_nonneg_int(record_get(load, "last_pid", 0))
    give back sl_load
end
to sanitize_uptime_record(uptime)
    set su_uptime to {seconds: 0, days: 0, hours: 0, minutes: 0, text: "0s"}
    if not is_record(uptime) then
        give back su_uptime
    end
    set su_uptime.seconds to bounded_fraction(record_get(uptime, "seconds", 0), 0, MAX_SAFE_INTEGER)
    set su_uptime.days to bounded_nonneg_int(record_get(uptime, "days", 0))
    set su_uptime.hours to bounded_nonneg_int(record_get(uptime, "hours", 0))
    set su_uptime.minutes to bounded_nonneg_int(record_get(uptime, "minutes", 0))
    set su_uptime.text to sanitize_display(record_get(uptime, "text", "0s"), 64)
    give back su_uptime
end
to history_sample(view)
    set hs_memory to sanitize_memory_record(record_get(view, "memory", {}))
    set hs_load to sanitize_load_record(record_get(view, "load", {}))
    set hs_uptime to sanitize_uptime_record(record_get(view, "uptime", {}))
    set hs_used to record_get(hs_memory, "used", 0)
    set hs_total to record_get(hs_memory, "total", 0)
    if hs_total > 0 and hs_used > hs_total then
        set hs_used to hs_total
    end
    set hs_degraded to no
    if record_get(view, "degraded", no) is yes then
        set hs_degraded to yes
    end
    give back {epoch: bounded_nonneg_int(record_get(view, "epoch", 0)), time_text: sanitize_display(record_get(view, "time_text", ""), 32), cpu_usage: bounded_fraction(number_or(record_get(view, "cpu_usage", 0), 0), 0, 100), mem_percent: bounded_fraction(record_get(hs_memory, "used_percent", 0), 0, 100), swap_percent: bounded_fraction(record_get(hs_memory, "swap_percent", 0), 0, 100), used: hs_used, total: hs_total, load_one: bounded_fraction(record_get(hs_load, "one", 0), 0, MAX_SAFE_INTEGER), uptime_seconds: record_get(hs_uptime, "seconds", 0), processes: bounded_nonneg_int(record_get(view, "total_processes", 0)), degraded: hs_degraded}
end
to history_summary(history)
    set summary to {samples: 0, cpu_min: 0, cpu_max: 0, cpu_avg: 0, mem_min: 0, mem_max: 0, mem_avg: 0}
    if not is_record(history) then
        give back summary
    end
    set samples to record_get(history, "samples", [])
    if not is_list(samples) then
        give back summary
    end
    set count to length(samples)
    if count is 0 then
        give back summary
    end
    set cpu_min to 0
    set cpu_max to 0
    set cpu_sum to 0
    set mem_min to 0
    set mem_max to 0
    set mem_sum to 0
    set index to 0
    for each sample in samples
        set cpu to number_or(record_get(sample, "cpu_usage", 0), 0)
        set mem to number_or(record_get(sample, "mem_percent", 0), 0)
        if index is 0 then
            set cpu_min to cpu
            set cpu_max to cpu
            set mem_min to mem
            set mem_max to mem
        else
            set cpu_min to smaller(cpu_min, cpu)
            set cpu_max to larger(cpu_max, cpu)
            set mem_min to smaller(mem_min, mem)
            set mem_max to larger(mem_max, mem)
        end
        set cpu_sum to cpu_sum + cpu
        set mem_sum to mem_sum + mem
        set index to index + 1
    end
    give back {samples: count, cpu_min: cpu_min, cpu_max: cpu_max, cpu_avg: cpu_sum / count, mem_min: mem_min, mem_max: mem_max, mem_avg: mem_sum / count}
end
to snapshot_payload(snapshot)
    if not is_record(snapshot) then
        give back {cpu: zero_cpu(), cpu_count: 1, memory: {total: 0, free: 0, available: 0, buffers: 0, cached: 0, sreclaimable: 0, shmem: 0, swap_total: 0, swap_free: 0, used: 0, used_percent: 0, available_percent: 0, cache: 0, swap_used: 0, swap_percent: 0}, load: {one: 0, five: 0, fifteen: 0, running: 0, total_tasks: 0, last_pid: 0}, uptime: {seconds: 0, days: 0, hours: 0, minutes: 0, text: "0s"}, processes: [], time_text: "", epoch: 0, proc_root: "/proc", degraded: yes, errors: ["snapshot is not a record"]}
    end
    set processes to []
    set sp_input to record_get(snapshot, "processes", [])
    if is_list(sp_input) then
        for each process in sp_input
            if length(processes) >= MAX_PROCESS_LIMIT then
                break
            end
            if is_record(process) then
                set sp_pid to signed_integer_or(record_get(process, "pid", 0), 0, 1, MAX_UID_VALUE)
                if sp_pid > 0 then
                    set sp_uid to signed_integer_or(record_get(process, "uid", -1), -1, -1, MAX_UID_VALUE)
                    set processes to push(processes, {pid: sp_pid, name: sanitize_display(record_get(process, "name", ""), MAX_SNAPSHOT_NAME), command: sanitize_display(record_get(process, "command", ""), MAX_SNAPSHOT_COMMAND), state: sanitize_display(record_get(process, "state", "?"), 8), ppid: bounded_nonneg_int(record_get(process, "ppid", 0)), uid: sp_uid, threads: bounded_nonneg_int(record_get(process, "threads", 0)), rss_kb: bounded_nonneg_int(record_get(process, "rss_kb", 0)), cpu_ticks: bounded_nonneg_int(record_get(process, "cpu_ticks", 0)), starttime: bounded_nonneg_int(record_get(process, "starttime", 0))})
                end
            end
        end
    end
    set sp_errors to []
    set sp_error_input to record_get(snapshot, "errors", [])
    if is_list(sp_error_input) then
        for each sp_error in sp_error_input
            if length(sp_errors) >= MAX_SNAPSHOT_ERRORS then
                break
            end
            set sp_errors to push(sp_errors, sanitize_display(sp_error, 240))
        end
    end
    set sp_degraded to no
    if record_get(snapshot, "degraded", no) is yes then
        set sp_degraded to yes
    end
    give back {cpu: sanitize_cpu_record(record_get(snapshot, "cpu", zero_cpu())), cpu_count: larger(1, bounded_nonneg_int(record_get(snapshot, "cpu_count", 1))), memory: sanitize_memory_record(record_get(snapshot, "memory", {})), load: sanitize_load_record(record_get(snapshot, "load", {one: 0, five: 0, fifteen: 0, running: 0, total_tasks: 0, last_pid: 0})), uptime: sanitize_uptime_record(record_get(snapshot, "uptime", {seconds: 0, days: 0, hours: 0, minutes: 0, text: "0s"})), processes: processes, time_text: sanitize_display(record_get(snapshot, "time_text", ""), 32), epoch: bounded_nonneg_int(record_get(snapshot, "epoch", 0)), proc_root: sanitize_display(record_get(snapshot, "proc_root", "/proc"), 240), degraded: sp_degraded, errors: sp_errors}
end
// Clamp a new sample's epoch to the newest sample already retained. A system
// clock step backwards must not make the rolling window non-chronological,
// because the checkpoint loader rejects out-of-order samples and would
// quarantine an otherwise healthy file on the next start.
to copy_record(record)
    if not is_record(record) then
        give back record
    end
    // Deep-copy via the JSON boundary so nested records/lists cannot alias
    // caller-owned checkpoint or sample state. Fail closed instead of returning
    // the original mutable record when serialization or parsing fails.
    set cr_text to ""
    try
        set cr_text to json.stringify(record)
    catch error
        give back nothing
    end
    if not is_text(cr_text) or cr_text is "" then
        give back nothing
    end
    set cr_copy to nothing
    try
        set cr_copy to json.parse(cr_text)
    catch error
        give back nothing
    end
    if not is_record(cr_copy) then
        give back nothing
    end
    give back cr_copy
end
to copy_checkpoint_state(state)
    set ccs_copy to copy_record(state)
    if is_record(ccs_copy) then
        give back ccs_copy
    end
    give back {ok: no, missing: no, next_generation: 1, paths: [], message: "invalid checkpoint replay state"}
end
to monotonic_sample(samples, sample)
    if not is_record(sample) then
        give back sample
    end
    set ms_sample to copy_record(sample)
    if not is_record(ms_sample) then
        // Never mutate or alias an uncloneable caller record.
        give back nothing
    end
    if is_list(samples) and length(samples) > 0 then
        set ms_last to samples[length(samples) - 1]
        if is_record(ms_last) then
            set ms_last_epoch to record_get(ms_last, "epoch", nothing)
            if is_finite_number(ms_last_epoch) then
                set ms_epoch to number_or(record_get(ms_sample, "epoch", 0), 0)
                if ms_epoch < ms_last_epoch then
                    set ms_sample.epoch to ms_last_epoch
                end
            end
        end
    end
    give back ms_sample
end
to update_history(history, view, snapshot)
    set cap to number_or(record_get(history, "capacity", DEFAULT_HISTORY_CAPACITY), DEFAULT_HISTORY_CAPACITY)
    set cap to clamp(math.floor(cap), 1, MAX_HISTORY_CAPACITY)
    set uh_samples to record_get(history, "samples", [])
    set uh_sample to monotonic_sample(uh_samples, history_sample(view))
    set samples to append_sample(uh_samples, uh_sample, cap)
    give back {capacity: cap, samples: samples, baseline: snapshot_payload(snapshot), saves: record_get(history, "saves", 0), errors: record_get(history, "errors", 0), loads: record_get(history, "loads", 0), corruptions: record_get(history, "corruptions", 0), session: record_get(history, "session", ""), started_at: record_get(history, "started_at", time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"))}
end
to previous_snapshot_for(history, root)
    if is_record(history) then
        if is_record(history.baseline) then
            give back history.baseline
        end
    end
    give back collect_snapshot_from(root)
end
to collect_view_from(history, interval, root)
    set cvf_previous to previous_snapshot_for(history, root)
    if interval > 0 then
        time.sleep(interval)
    end
    set cvf_current to collect_snapshot_from(root)
    set cvf_view to build_view(cvf_previous, cvf_current)
    set cvf_view.snapshot to cvf_current
    set cvf_view.history to update_history(history, cvf_view, cvf_current)
    give back cvf_view
end
to collect_view(interval)
    set history to initial_history(DEFAULT_HISTORY_CAPACITY)
    set view to collect_view_from(history, interval, "/proc")
    give back view
end
to history_payload(history)
    give back {capacity: record_get(history, "capacity", DEFAULT_HISTORY_CAPACITY), samples: record_get(history, "samples", []), baseline: record_get(history, "baseline", nothing), session: record_get(history, "session", ""), started_at: record_get(history, "started_at", ""), stats: {saves: record_get(history, "saves", 0), errors: record_get(history, "errors", 0), loads: record_get(history, "loads", 0), corruptions: record_get(history, "corruptions", 0)}}
end
to sysmon_trusted_home_text(raw)
    if not is_text(raw) then
        give back ""
    end
    if length(raw) > MAX_PATH_LENGTH then
        give back ""
    end
    if text.trim(raw) is not raw then
        give back ""
    end
    if raw is "" or raw is "/" then
        give back ""
    end
    if text.starts_with(raw, "/") is no then
        // Never place replay state or keys in an untrusted relative CWD.
        give back ""
    end
    if text_within_byte_limit(raw, 4096) is no then
        give back ""
    end
    set stht_path_check to path_text_valid(raw, "home")
    if stht_path_check.ok is no then
        give back ""
    end
    if path_has_parent_traversal(raw) is yes then
        give back ""
    end
    if regex.is_match(raw, "[\u0000-\u001f\u007f-\u009f\u200b-\u200f\u202a-\u202e\u2060-\u206f\ufeff]") is yes then
        give back ""
    end
    if text.ends_with(raw, "/") is yes then
        give back ""
    end
    set stht_parts to text.split(raw, "/")
    set stht_index to 1
    while stht_index < length(stht_parts)
        set stht_segment to stht_parts[stht_index]
        if stht_segment is "" or stht_segment is "." or stht_segment is ".." then
            give back ""
        end
        set stht_index to stht_index + 1
    end
    give back raw
end
to sysmon_home_dir()
    give back sysmon_trusted_home_text(proc_environ_value("HOME"))
end
to secure_random_uuid()
    set sru_read to read_proc_status_budgeted("/proc/sys/kernel/random/uuid", 128, nothing, 128)
    if sru_read.ok is no then
        give back ""
    end
    set sru_text to text.lowercase(text.trim(sru_read.text))
    if length(sru_text) is not 36 then
        give back ""
    end
    if not regex.is_match(sru_text, "^[0-9a-f]+-[0-9a-f]+-4[0-9a-f]+-[89ab][0-9a-f]+-[0-9a-f]+$") then
        give back ""
    end
    set sru_parts to text.split(sru_text, "-")
    if length(sru_parts) is not 5 then
        give back ""
    end
    if length(sru_parts[0]) is not 8 or length(sru_parts[1]) is not 4 or length(sru_parts[2]) is not 4 or length(sru_parts[3]) is not 4 or length(sru_parts[4]) is not 12 then
        give back ""
    end
    give back sru_text
end
to secure_random_hex(label)
    set srh_material to ""
    set srh_index to 0
    while srh_index < 4
        set srh_uuid to secure_random_uuid()
        if srh_uuid is "" then
            give back ""
        end
        set srh_material to srh_material + srh_uuid + "|"
        set srh_index to srh_index + 1
    end
    give back hash_sha256("sysmon-random-v1|" + to_text(label) + "|" + srh_material)
end
to proc_environ_value_from_text(pev_raw, pev_key)
    if not is_text(pev_raw) or not is_text(pev_key) or pev_key is "" then
        give back ""
    end
    if text_within_byte_limit(pev_key, 256) is no then
        give back ""
    end
    if text_within_byte_limit(pev_raw, MAX_ENVIRON_BYTES) is no then
        give back ""
    end
    set pev_prefix to pev_key + "="
    set pev_prefix_len to length(pev_prefix)
    set pev_nul to bytes.text([0])
    set pev_len to length(pev_raw)
    set pev_offset to 0
    set pev_carry to ""
    set pev_discard to no
    set pev_entries to 0
    set pev_result to ""
    set pev_done to no
    while pev_offset < pev_len and pev_done is no
        set pev_take to pev_len - pev_offset
        if pev_take > SPLIT_CHUNK_CHARS then
            set pev_take to SPLIT_CHUNK_CHARS
        end
        set pev_piece to text.slice(pev_raw, pev_offset, pev_take)
        set pev_piece_len to length(pev_piece)
        set pev_pos to 0
        while pev_pos <= pev_piece_len and pev_done is no
            set pev_rest to ""
            if pev_pos < pev_piece_len then
                set pev_rest to text.slice(pev_piece, pev_pos, pev_piece_len - pev_pos)
            end
            set pev_nul_pos to nothing
            if pev_rest is not "" then
                set pev_nul_pos to text.index_of(pev_rest, pev_nul)
            end
            if pev_nul_pos is nothing then
                if pev_discard is no then
                    if length(pev_carry) + length(pev_rest) <= 5120 then
                        set pev_carry to pev_carry + pev_rest
                    else
                        set pev_discard to yes
                        set pev_carry to ""
                    end
                end
                set pev_pos to pev_piece_len + 1
            else
                set pev_segment to text.slice(pev_rest, 0, pev_nul_pos)
                set pev_entries to pev_entries + 1
                if pev_discard is no then
                    if length(pev_carry) + length(pev_segment) <= 5120 then
                        set pev_entry to pev_carry + pev_segment
                        if text.starts_with(pev_entry, pev_prefix) then
                            set pev_value to text.slice(pev_entry, pev_prefix_len, length(pev_entry) - pev_prefix_len)
                            if text_within_byte_limit(pev_value, 4096) is yes then
                                set pev_result to pev_value
                            end
                            set pev_done to yes
                        end
                    end
                end
                set pev_carry to ""
                set pev_discard to no
                if pev_entries >= MAX_ENVIRON_ENTRIES then
                    set pev_done to yes
                end
                set pev_pos to pev_pos + pev_nul_pos + 1
            end
        end
        set pev_offset to pev_offset + pev_take
    end
    if pev_done is no and pev_discard is no and pev_carry is not "" then
        if pev_entries < MAX_ENVIRON_ENTRIES and text.starts_with(pev_carry, pev_prefix) then
            set pev_value to text.slice(pev_carry, pev_prefix_len, length(pev_carry) - pev_prefix_len)
            if text_within_byte_limit(pev_value, 4096) is yes then
                set pev_result to pev_value
            end
        end
    end
    give back pev_result
end
to proc_environ_value(pev_key)
    if not is_text(pev_key) then
        give back ""
    end
    if pev_key is "" then
        give back ""
    end
    set pev_read to read_proc_status_budgeted("/proc/self/environ", MAX_ENVIRON_BYTES, nothing, MAX_ENVIRON_BYTES)
    if pev_read.ok is no then
        give back ""
    end
    set pev_raw to pev_read.text
    if not is_text(pev_raw) then
        give back ""
    end
    if text_within_byte_limit(pev_raw, MAX_ENVIRON_BYTES) is no then
        give back ""
    end
    give back proc_environ_value_from_text(pev_raw, pev_key)
end
to checkpoint_key_text_valid(value)
    if not is_text(value) then
        give back no
    end
    set ckt_trimmed to text.trim(value)
    if is_lower_hex_64(ckt_trimmed) is no then
        give back no
    end
    set ckt_bytes to []
    try
        set ckt_bytes to bytes.from_text(ckt_trimmed)
    catch error
        give back no
    end
    if length(ckt_bytes) is not 64 then
        give back no
    end
    // Reject trivially low-entropy hex strings such as "0000...".
    set ckt_seen to []
    for each ckt_byte in ckt_bytes
        set ckt_found to no
        for each ckt_known in ckt_seen
            if ckt_known is ckt_byte then
                set ckt_found to yes
                break
            end
        end
        if ckt_found is no then
            if length(ckt_seen) < 8 then
                set ckt_seen to push(ckt_seen, ckt_byte)
            end
        end
    end
    if length(ckt_seen) < 8 then
        give back no
    end
    give back yes
end
to current_effective_uid()
    set ceu_read to read_proc_status_budgeted("/proc/self/status", 65536, nothing, 4096)
    if ceu_read.ok is no then
        give back -1
    end
    set ceu_lines to split_lines(ceu_read.text)
    for each ceu_line in ceu_lines
        if text.starts_with(ceu_line, "Uid:") then
            set ceu_parts to split_whitespace_bounded(text.slice(ceu_line, 4, length(ceu_line) - 4), 8, 32)
            if length(ceu_parts) >= 2 then
                give back signed_integer_or(ceu_parts[1], -1, 0, MAX_UID_VALUE)
            end
        end
    end
    give back -1
end
to checkpoint_key_file_info_valid(info)
    if not is_record(info) then
        give back no
    end
    if not is_record(info.stat) then
        give back no
    end
    if info.ok is no or info.exists is no or info.symlink is yes then
        give back no
    end
    if record_get(info.stat, "kind", "") is not "file" then
        give back no
    end
    set ckfiv_size to record_get(info.stat, "size", nothing)
    if is_finite_number(ckfiv_size) is no or ckfiv_size < 1 or ckfiv_size > 256 then
        give back no
    end
    // Runtime path.lstat currently exposes only kind/size/is_symlink, but if a
    // runtime adds owner or mode metadata, fail closed on foreign owners or
    // group/other/special permission bits before the key is trusted.
    set ckfiv_uid to record_get(info.stat, "uid", nothing)
    if ckfiv_uid is not nothing then
        set ckfiv_euid to current_effective_uid()
        if ckfiv_euid < 0 or is_nonnegative_integer(ckfiv_uid) is no or ckfiv_uid is not ckfiv_euid then
            give back no
        end
    end
    set ckfiv_mode to record_get(info.stat, "mode", nothing)
    if ckfiv_mode is not nothing then
        if is_nonnegative_integer(ckfiv_mode) is no then
            give back no
        end
        set ckfiv_perm to ckfiv_mode % 4096
        if ckfiv_perm >= 512 or ckfiv_perm % 64 is not 0 then
            give back no
        end
    end
    give back yes
end
to checkpoint_key_trust_status()
    give back {ok: yes, owner_metadata_available: no, mode_metadata_available: no, owner_check_enforced_when_present: yes, mode_check_enforced_when_present: yes, weak_metadata_fails_closed: yes, private_metadata_required: yes, blocked_by_core: yes, blocker: "SYS-012", message: "runtime path.lstat exposes only kind/size/is_symlink; sysmon validates uid/mode when present and rejects foreign or weak metadata, but cannot enforce owner-only key permissions without metadata/chmod and relies on a private HOME and umask 077 contract"}
end
to checkpoint_integrity_key_from(key_path)
    set cikf_path_check to path_text_valid(key_path, "checkpoint key")
    if cikf_path_check.ok is no then
        give back ""
    end
    set cikf_path to cikf_path_check.path
    if path_has_parent_traversal(cikf_path) is yes then
        give back ""
    end
    set cikf_check to path_refuses_symlink(cikf_path)
    if cikf_check.ok is no then
        give back ""
    end
    if cikf_check.exists is yes then
        if checkpoint_key_file_info_valid(cikf_check) is no then
            give back ""
        end
        set cikf_read to read_text_limited(cikf_path, 256, "checkpoint key")
        if cikf_read.ok is no then
            give back ""
        end
        set cikf_post to path_refuses_symlink(cikf_path)
        if checkpoint_key_file_info_valid(cikf_post) is no then
            give back ""
        end
        if record_get(cikf_post.stat, "size", nothing) is not record_get(cikf_check.stat, "size", nothing) then
            give back ""
        end
        set cikf_existing to text.trim(cikf_read.text)
        if checkpoint_key_text_valid(cikf_existing) is no then
            give back ""
        end
        give back cikf_existing
    end
    set cikf_generated to secure_random_hex("checkpoint-key")
    if checkpoint_key_text_valid(cikf_generated) is no then
        give back ""
    end
    set cikf_created to no
    try
        if files.create_exclusive(cikf_path, cikf_generated + "\n", PRIVATE_FILE_MODE) is yes then
            set cikf_created to yes
        end
    catch error
        set cikf_created to no
    end
    if cikf_created is yes then
        set cikf_verify_info to path_refuses_symlink(cikf_path)
        if checkpoint_key_file_info_valid(cikf_verify_info) is no then
            give back ""
        end
        set cikf_verify to read_text_limited(cikf_path, 256, "checkpoint key")
        if cikf_verify.ok is yes and checkpoint_key_text_valid(text.trim(cikf_verify.text)) is yes and text.trim(cikf_verify.text) is cikf_generated then
            set cikf_verify_post to path_refuses_symlink(cikf_path)
            if checkpoint_key_file_info_valid(cikf_verify_post) is no then
                give back ""
            end
            if record_get(cikf_verify_post.stat, "size", nothing) is not record_get(cikf_verify_info.stat, "size", nothing) then
                give back ""
            end
            give back cikf_generated
        end
        give back ""
    end
    set cikf_reread_info to path_refuses_symlink(cikf_path)
    if checkpoint_key_file_info_valid(cikf_reread_info) is no then
        give back ""
    end
    set cikf_reread to read_text_limited(cikf_path, 256, "checkpoint key")
    if cikf_reread.ok is no then
        give back ""
    end
    set cikf_reread_post to path_refuses_symlink(cikf_path)
    if checkpoint_key_file_info_valid(cikf_reread_post) is no then
        give back ""
    end
    if record_get(cikf_reread_post.stat, "size", nothing) is not record_get(cikf_reread_info.stat, "size", nothing) then
        give back ""
    end
    set cikf_other to text.trim(cikf_reread.text)
    if checkpoint_key_text_valid(cikf_other) is no then
        give back ""
    end
    give back cikf_other
end
to checkpoint_integrity_key()
    if checkpoint_key_override_path is not "" then
        give back checkpoint_integrity_key_from(checkpoint_key_override_path)
    end
    set cik_env to proc_environ_value("SYSMON_HISTORY_KEY")
    if is_text(cik_env) then
        set cik_trimmed to text.trim(cik_env)
        if cik_trimmed is not "" then
            // Environment keys must use the same strong 256-bit lowercase-hex
            // format as key files; reject weak values instead of falling back.
            if checkpoint_key_text_valid(cik_trimmed) is yes then
                give back cik_trimmed
            end
            give back ""
        end
    end
    give back checkpoint_integrity_key_from(checkpoint_key_path())
end
to hmac_xor_byte(left, right)
    set hxb_left to number_or(left, 0)
    set hxb_right to number_or(right, 0)
    set hxb_a to math.floor(hxb_left) % 256
    if hxb_a < 0 then
        set hxb_a to hxb_a + 256
    end
    set hxb_b to math.floor(hxb_right) % 256
    if hxb_b < 0 then
        set hxb_b to hxb_b + 256
    end
    set hxb_result to 0
    set hxb_place to 1
    set hxb_bit to 0
    // Fixed eight-bit arithmetic XOR: no data-dependent branch or loop count.
    while hxb_bit < 8
        set hxb_a_bit to hxb_a % 2
        set hxb_b_bit to hxb_b % 2
        set hxb_result to hxb_result + (hxb_a_bit + hxb_b_bit - 2 * hxb_a_bit * hxb_b_bit) * hxb_place
        set hxb_a to math.floor(hxb_a / 2)
        set hxb_b to math.floor(hxb_b / 2)
        set hxb_place to hxb_place * 2
        set hxb_bit to hxb_bit + 1
    end
    give back hxb_result
end
to hmac_sha256_bytes(key_bytes, message_bytes)
    if not is_list(key_bytes) or not is_list(message_bytes) then
        give back ""
    end
    if length(key_bytes) < 1 or length(key_bytes) > 4096 then
        give back ""
    end
    if length(message_bytes) > MAX_CHECKPOINT_BYTES then
        give back ""
    end
    set hsb_key to []
    for each hsb_byte in key_bytes
        if is_finite_number(hsb_byte) is no then
            give back ""
        end
        if hsb_byte < 0 or hsb_byte > 255 then
            give back ""
        end
        if math.floor(hsb_byte) is not hsb_byte then
            give back ""
        end
        set hsb_key to push(hsb_key, hsb_byte)
    end
    try
        if length(hsb_key) > 64 then
            set hsb_key to hex.decode(hash.sha256(hsb_key))
        end
    catch error
        give back ""
    end
    while length(hsb_key) < 64
        set hsb_key to push(hsb_key, 0)
    end
    set hsb_ipad to []
    set hsb_opad to []
    set hsb_index to 0
    while hsb_index < 64
        set hsb_ipad to push(hsb_ipad, hmac_xor_byte(hsb_key[hsb_index], 54))
        set hsb_opad to push(hsb_opad, hmac_xor_byte(hsb_key[hsb_index], 92))
        set hsb_index to hsb_index + 1
    end
    try
        set hsb_inner_hex to hash.sha256(chain(hsb_ipad, message_bytes))
        set hsb_inner to hex.decode(hsb_inner_hex)
        give back hash.sha256(chain(hsb_opad, hsb_inner))
    catch error
        give back ""
    end
end
to hmac_sha256_text(key_text, message_text)
    if not is_text(key_text) or key_text is "" or not is_text(message_text) then
        give back ""
    end
    set hst_key to []
    set hst_message to []
    try
        set hst_key to bytes.from_text(key_text)
        set hst_message to bytes.from_text(message_text)
    catch error
        give back ""
    end
    give back hmac_sha256_bytes(hst_key, hst_message)
end
to secure_text_equal(left, right)
    if not is_text(left) or not is_text(right) then
        give back no
    end
    set ste_left to []
    set ste_right to []
    try
        set ste_left to bytes.from_text(left)
        set ste_right to bytes.from_text(right)
    catch error
        give back no
    end
    if length(ste_left) is not length(ste_right) then
        give back no
    end
    set ste_diff to 0
    set ste_index to 0
    while ste_index < length(ste_left)
        set ste_diff to ste_diff + hmac_xor_byte(ste_left[ste_index], ste_right[ste_index])
        set ste_index to ste_index + 1
    end
    give back ste_diff is 0
end
to checkpoint_state_path_for_home(raw_home)
    set csph_home to sysmon_trusted_home_text(raw_home)
    if csph_home is "" then
        give back ""
    end
    give back csph_home + "/.sysmon_checkpoint_state"
end
to checkpoint_key_path_for_home(raw_home)
    set ckph_home to sysmon_trusted_home_text(raw_home)
    if ckph_home is "" then
        give back ""
    end
    give back ckph_home + "/" + CHECKPOINT_KEY_FILE
end
to checkpoint_state_path()
    if checkpoint_state_override_path is not "" then
        give back checkpoint_state_override_path
    end
    give back checkpoint_state_path_for_home(sysmon_home_dir())
end
to checkpoint_key_path()
    if checkpoint_key_override_path is not "" then
        give back checkpoint_key_override_path
    end
    set ckp_env to proc_environ_value("SYSMON_HISTORY_KEY_FILE")
    if is_text(ckp_env) then
        set ckp_valid to sysmon_trusted_home_text(ckp_env)
        if ckp_valid is not "" then
            give back ckp_valid
        end
    end
    give back checkpoint_key_path_for_home(sysmon_home_dir())
end
to checkpoint_state_lock_path_for_state(state_path)
    set csls_state to state_path
    if not is_text(csls_state) or csls_state is "" then
        give back ""
    end
    give back csls_state + ".lock"
end
to checkpoint_state_lock_path()
    give back checkpoint_state_lock_path_for_state(checkpoint_state_path())
end
to checkpoint_path_is_reserved(raw_path)
    if not is_text(raw_path) or text.trim(raw_path) is "" then
        give back no
    end
    set cpr_state to checkpoint_state_path()
    set cpr_key to checkpoint_key_path()
    set cpr_default_key to sysmon_home_dir() + "/" + CHECKPOINT_KEY_FILE
    if path_identity_equal(raw_path, cpr_state) is yes then
        give back yes
    end
    if path_identity_equal(raw_path, cpr_key) is yes then
        give back yes
    end
    if path_identity_equal(raw_path, cpr_default_key) is yes then
        give back yes
    end
    if path_identity_equal(raw_path, checkpoint_state_lock_path()) is yes then
        give back yes
    end
    give back no
end
to checkpoint_state_new()
    give back {ok: yes, missing: no, next_generation: 1, paths: [], message: ""}
end
to checkpoint_key_material_present()
    set ckmp_env to proc_environ_value("SYSMON_HISTORY_KEY")
    if is_text(ckmp_env) and text.trim(ckmp_env) is not "" then
        give back yes
    end
    set ckmp_path to checkpoint_key_path()
    set ckmp_info to path_refuses_symlink(ckmp_path)
    if ckmp_info.ok is no then
        give back yes
    end
    if ckmp_info.exists is yes then
        give back yes
    end
    give back no
end
to checkpoint_state_missing()
    give back {ok: no, missing: yes, next_generation: 1, paths: [], message: "checkpoint replay state is missing"}
end
to checkpoint_state_unavailable(message)
    give back {ok: no, missing: no, next_generation: 1, paths: [], message: "checkpoint replay state is unavailable: " + to_text(message)}
end
to checkpoint_state_path_valid(raw_path)
    if not is_text(raw_path) then
        give back no
    end
    if raw_path is "" then
        give back no
    end
    if length(raw_path) > MAX_PATH_LENGTH then
        give back no
    end
    if text_within_byte_limit(raw_path, MAX_PATH_LENGTH) is no then
        give back no
    end
    if text.trim(raw_path) is not raw_path then
        give back no
    end
    if regex.is_match(raw_path, "[\u0000-\u001f\u007f]") is yes then
        give back no
    end
    if path_has_parent_traversal(raw_path) is yes then
        give back no
    end
    give back yes
end
to checkpoint_set_path_overrides(state_path, key_path)
    set cspro_state to ""
    set cspro_key to ""
    if is_text(state_path) and state_path is not "" then
        if checkpoint_state_path_valid(state_path) is no or text.starts_with(state_path, "/") is no then
            give back {ok: no, message: "invalid checkpoint state override path"}
        end
        set cspro_state to state_path
    else if state_path is not nothing and state_path is not "" then
        give back {ok: no, message: "invalid checkpoint state override path"}
    end
    if is_text(key_path) and key_path is not "" then
        if path_text_valid(key_path, "checkpoint key").ok is no or path_has_parent_traversal(key_path) is yes or text.starts_with(key_path, "/") is no then
            give back {ok: no, message: "invalid checkpoint key override path"}
        end
        set cspro_key to key_path
    else if key_path is not nothing and key_path is not "" then
        give back {ok: no, message: "invalid checkpoint key override path"}
    end
    set checkpoint_state_override_path to cspro_state
    set checkpoint_key_override_path to cspro_key
    give back {ok: yes, message: ""}
end
to checkpoint_clear_path_overrides()
    set checkpoint_state_override_path to ""
    set checkpoint_key_override_path to ""
    give back yes
end
to checkpoint_path_overrides_status()
    give back {active: checkpoint_state_override_path is not "" or checkpoint_key_override_path is not "", state_path: checkpoint_state_override_path, key_path: checkpoint_key_override_path}
end
to checkpoint_state_valid_generation(value, minimum)
    if is_finite_number(value) is no then
        give back no
    end
    if math.floor(value) is not value then
        give back no
    end
    if value < minimum or value > MAX_SAFE_INTEGER then
        give back no
    end
    give back yes
end
to checkpoint_state_read()
    give back checkpoint_state_read_at(checkpoint_state_path())
end
to checkpoint_state_read_at(state_path)
    set csr_path to state_path
    if not is_text(csr_path) or text.trim(csr_path) is "" then
        give back checkpoint_state_unavailable("checkpoint replay state path is unavailable")
    end
    if path_text_valid(csr_path, "checkpoint replay state").ok is no then
        give back checkpoint_state_unavailable("invalid checkpoint replay state path")
    end
    set csr_info to path_refuses_symlink(csr_path)
    if csr_info.ok is no then
        give back checkpoint_state_unavailable(csr_info.message)
    end
    if csr_info.exists is no then
        give back checkpoint_state_missing()
    end
    set csr_read to read_text_limited(csr_path, 1048576, "checkpoint replay state")
    if csr_read.ok is no then
        give back checkpoint_state_unavailable(csr_read.message)
    end
    if json_nesting_bounded(csr_read.text, MAX_LOCK_JSON_DEPTH) is no then
        give back checkpoint_state_unavailable("state is too deeply nested")
    end
    set csr_wrapper to nothing
    try
        set csr_wrapper to json.parse(csr_read.text)
    catch error
        set csr_wrapper to nothing
    end
    if not is_record(csr_wrapper) then
        give back checkpoint_state_unavailable("state is not valid JSON")
    end
    if record_get(csr_wrapper, "version", 0) is not CHECKPOINT_STATE_VERSION then
        give back checkpoint_state_unavailable("unsupported state version")
    end
    set csr_body to record_get(csr_wrapper, "body", nothing)
    set csr_mac to record_get(csr_wrapper, "mac", nothing)
    if not is_text(csr_body) or not is_text(csr_mac) then
        give back checkpoint_state_unavailable("state authentication fields are missing")
    end
    set csr_key to checkpoint_integrity_key()
    if csr_key is "" then
        give back checkpoint_state_unavailable("integrity key unavailable")
    end
    set csr_expected to hmac_sha256_text(csr_key, CHECKPOINT_STATE_DOMAIN + "\n" + csr_body)
    if csr_expected is "" or secure_text_equal(csr_expected, csr_mac) is no then
        give back checkpoint_state_unavailable("authentication failed")
    end
    if json_nesting_bounded(csr_body, MAX_LOCK_JSON_DEPTH) is no then
        give back checkpoint_state_unavailable("state body is too deeply nested")
    end
    set csr_parsed to nothing
    try
        set csr_parsed to json.parse(csr_body)
    catch error
        set csr_parsed to nothing
    end
    if not is_record(csr_parsed) then
        give back checkpoint_state_unavailable("state body is not an object")
    end
    set csr_next_raw to record_get(csr_parsed, "next_generation", nothing)
    if checkpoint_state_valid_generation(csr_next_raw, 1) is no then
        give back checkpoint_state_unavailable("invalid next generation")
    end
    set csr_paths_raw to record_get(csr_parsed, "paths", nothing)
    if is_list(csr_paths_raw) is no then
        give back checkpoint_state_unavailable("invalid path table")
    end
    if length(csr_paths_raw) > 4096 then
        give back checkpoint_state_unavailable("path table is too large")
    end
    set csr_paths to []
    for each csr_entry in csr_paths_raw
        if length(csr_paths) >= 4096 then
            give back checkpoint_state_unavailable("path table is too large")
        end
        if not is_record(csr_entry) then
            give back checkpoint_state_unavailable("invalid path entry")
        end
        set csr_entry_path to record_get(csr_entry, "path", nothing)
        if is_text(csr_entry_path) is no then
            give back checkpoint_state_unavailable("invalid path entry")
        end
        if checkpoint_state_path_valid(csr_entry_path) is no then
            give back checkpoint_state_unavailable("invalid path entry")
        end
        set csr_entry_gen to record_get(csr_entry, "generation", nothing)
        if checkpoint_state_valid_generation(csr_entry_gen, 0) is no then
            give back checkpoint_state_unavailable("invalid generation entry")
        end
        set csr_paths to push(csr_paths, {path: csr_entry_path, generation: csr_entry_gen})
    end
    give back {ok: yes, missing: no, next_generation: csr_next_raw, paths: csr_paths, message: ""}
end
to checkpoint_state_serialize(state)
    if not is_record(state) then
        give back ""
    end
    set css_next to record_get(state, "next_generation", nothing)
    if checkpoint_state_valid_generation(css_next, 1) is no then
        give back ""
    end
    set css_paths_raw to record_get(state, "paths", [])
    if is_list(css_paths_raw) is no then
        give back ""
    end
    if length(css_paths_raw) > 4096 then
        give back ""
    end
    set css_paths to []
    for each css_entry in css_paths_raw
        if not is_record(css_entry) then
            give back ""
        end
        if length(css_paths) >= 4096 then
            give back ""
        end
        set css_path_text to record_get(css_entry, "path", nothing)
        if is_text(css_path_text) is no then
            give back ""
        end
        if checkpoint_state_path_valid(css_path_text) is no then
            give back ""
        end
        set css_path_gen to record_get(css_entry, "generation", nothing)
        if checkpoint_state_valid_generation(css_path_gen, 0) is no then
            give back ""
        end
        set css_paths to push(css_paths, {path: css_path_text, generation: css_path_gen})
    end
    set css_body_obj to {next_generation: css_next, paths: css_paths}
    set css_body to ""
    try
        set css_body to json.stringify(css_body_obj)
    catch error
        give back ""
    end
    set css_key to checkpoint_integrity_key()
    if css_key is "" then
        give back ""
    end
    set css_mac to hmac_sha256_text(css_key, CHECKPOINT_STATE_DOMAIN + "\n" + css_body)
    if css_mac is "" then
        give back ""
    end
    set css_wrapper to {version: CHECKPOINT_STATE_VERSION, body: css_body, mac: css_mac}
    try
        give back json.stringify(css_wrapper) + "\n"
    catch error
        give back ""
    end
end
to checkpoint_state_write_raw(state)
    give back checkpoint_state_write_raw_at(checkpoint_state_path(), state)
end
to checkpoint_state_write_raw_at(state_path, state)
    set csw_path to state_path
    if not is_text(csw_path) or path_text_valid(csw_path, "checkpoint replay state").ok is no then
        give back no
    end
    set csw_info to path_refuses_symlink(csw_path)
    if csw_info.ok is no then
        give back no
    end
    set csw_text to checkpoint_state_serialize(state)
    if csw_text is "" then
        give back no
    end
    if text_within_byte_limit(csw_text, 1048576) is no then
        give back no
    end
    set csw_token to secure_random_hex("checkpoint-state-write")
    if csw_token is "" then
        // Fail closed when the kernel CSPRNG is unavailable; never derive a
        // state-write temp name from predictable wall-clock/PRNG values.
        give back no
    end
    set csw_candidate to csw_path + ".tmp." + text.slice(csw_token, 0, 24)
    set csw_created to no
    try
        if files.create_exclusive(csw_candidate, csw_text, PRIVATE_FILE_MODE) is yes then
            set csw_created to yes
        end
    catch error
        set csw_created to no
    end
    if csw_created is no then
        give back no
    end
    set csw_check to path_refuses_symlink(csw_candidate)
    if csw_check.ok is no or csw_check.exists is no or csw_check.symlink is yes then
        remove_file_quiet(csw_candidate)
        give back no
    end
    try
        files.rename(csw_candidate, csw_path)
    catch error
        remove_file_quiet(csw_candidate)
        give back no
    end
    give back yes
end
to checkpoint_state_lock_session()
    set csls_pid to current_pid("/proc")
    if csls_pid <= 0 then
        give back ""
    end
    set csls_start to process_starttime_for("/proc", csls_pid)
    if csls_start is nothing then
        give back "replay-" + to_text(csls_pid)
    end
    give back "replay-" + to_text(csls_pid) + "-" + to_text(csls_start)
end
to checkpoint_state_lock_acquire()
    give back checkpoint_state_lock_acquire_at(checkpoint_state_lock_path())
end
to checkpoint_state_lock_acquire_at(state_lock_path)
    set csla_path to state_lock_path
    if not is_text(csla_path) or path_text_valid(csla_path, "checkpoint replay lock").ok is no then
        give back {ok: no, path: "", message: "invalid checkpoint replay lock path"}
    end
    set csla_info to path_refuses_symlink(csla_path)
    if csla_info.ok is no then
        give back {ok: no, path: "", message: csla_info.message}
    end
    set csla_pid to current_pid("/proc")
    if csla_pid <= 0 then
        give back {ok: no, path: "", message: "cannot identify current process for replay lock"}
    end
    set csla_session to checkpoint_state_lock_session()
    if csla_session is "" then
        give back {ok: no, path: "", message: "cannot create replay lock session"}
    end
    set csla_acquired to acquire_lock_aged(csla_path, csla_pid, csla_session, "/proc", MAX_REPLAY_LOCK_AGE)
    if csla_acquired.ok is no then
        set csla_message to "checkpoint replay state is busy"
        if csla_acquired.message is not "" then
            set csla_message to csla_acquired.message
        end
        give back {ok: no, path: "", message: csla_message}
    end
    give back {ok: yes, path: csla_path, message: ""}
end
to checkpoint_state_lock_release(raw_path)
    if not is_text(raw_path) or raw_path is "" then
        give back nothing
    end
    if path_text_valid(raw_path, "checkpoint replay lock").ok is no then
        give back nothing
    end
    set cslr_pid to current_pid("/proc")
    if cslr_pid <= 0 then
        give back nothing
    end
    set cslr_session to checkpoint_state_lock_session()
    if cslr_session is "" then
        give back nothing
    end
    // Route through the same guarded tombstone release as ordinary locks so
    // the owner/session/starttime are revalidated under the reclaim guard and
    // the lock only disappears if it is still ours.
    release_lock_owned(raw_path, cslr_pid, cslr_session, yes)
    give back nothing
end
to checkpoint_state_write(state)
    set csw_lock to checkpoint_state_lock_acquire()
    if csw_lock.ok is no then
        give back no
    end
    set csw_result to checkpoint_state_write_raw(state)
    checkpoint_state_lock_release(csw_lock.path)
    give back csw_result
end
to checkpoint_state_find(state, path)
    if not is_record(state) or not is_list(record_get(state, "paths", [])) then
        give back nothing
    end
    if not is_text(path) or text.trim(path) is "" then
        give back nothing
    end
    set csf_target to text.trim(path)
    set csf_canonical to canonical_path_key(csf_target)
    // Stored replay paths are canonical keys written by set_generation, so a
    // direct text match is sufficient and avoids canonicalizing/probing every
    // historical entry on each checkpoint operation.
    for each csf_entry in state.paths
        if is_record(csf_entry) then
            set csf_entry_path to record_get(csf_entry, "path", "")
            if is_text(csf_entry_path) and csf_entry_path is not "" then
                if csf_entry_path is csf_target or (csf_canonical is not "" and csf_entry_path is csf_canonical) then
                    give back csf_entry
                end
            end
        end
    end
    give back nothing
end
to checkpoint_state_set_generation(state, path, generation, allow_rewind)
    if not is_record(state) then
        give back state
    end
    if not is_list(record_get(state, "paths", [])) then
        set cssg_bad to copy_checkpoint_state(state)
        set cssg_bad.ok to no
        set cssg_bad.paths to []
        set cssg_bad.message to "invalid checkpoint replay state"
        give back cssg_bad
    end
    set cssg_key to canonical_path_key(path)
    if cssg_key is "" then
        give back copy_checkpoint_state(state)
    end
    set cssg_target to text.trim(path)
    set cssg_value to signed_integer_or(generation, 0, 0, MAX_SAFE_INTEGER)
    set cssg_paths to []
    set cssg_found to no
    set cssg_seen_new to no
    for each cssg_entry in state.paths
        if not is_record(cssg_entry) then
            set cssg_bad to copy_checkpoint_state(state)
            set cssg_bad.ok to no
            set cssg_bad.paths to []
            set cssg_bad.message to "invalid checkpoint replay state"
            give back cssg_bad
        end
        set cssg_entry_path to record_get(cssg_entry, "path", nothing)
        set cssg_entry_gen to record_get(cssg_entry, "generation", nothing)
        if checkpoint_state_path_valid(cssg_entry_path) is no then
            set cssg_bad to copy_checkpoint_state(state)
            set cssg_bad.ok to no
            set cssg_bad.paths to []
            set cssg_bad.message to "invalid checkpoint replay state"
            give back cssg_bad
        end
        if checkpoint_state_valid_generation(cssg_entry_gen, 0) is no then
            set cssg_bad to copy_checkpoint_state(state)
            set cssg_bad.ok to no
            set cssg_bad.paths to []
            set cssg_bad.message to "invalid checkpoint replay state"
            give back cssg_bad
        end
        set cssg_matches to no
        if cssg_entry_path is cssg_key or cssg_entry_path is cssg_target then
            set cssg_matches to yes
        end
        if cssg_matches is yes and cssg_found is no then
            set cssg_found to yes
            set cssg_old to cssg_entry_gen
            set cssg_next to cssg_old
            if allow_rewind is yes then
                set cssg_next to cssg_value
            else if cssg_value > cssg_old then
                set cssg_next to cssg_value
            end
            set cssg_paths to push(cssg_paths, {path: cssg_key, generation: cssg_next})
        else if length(cssg_paths) < 4096 then
            set cssg_paths to push(cssg_paths, {path: cssg_entry_path, generation: cssg_entry_gen})
        end
    end
    if cssg_found is no and length(cssg_paths) < 4096 then
        set cssg_paths to push(cssg_paths, {path: cssg_key, generation: cssg_value})
    end
    set cssg_result to copy_checkpoint_state(state)
    set cssg_result.paths to cssg_paths
    set cssg_floor to cssg_value + 1
    if cssg_floor > MAX_SAFE_INTEGER then
        set cssg_floor to MAX_SAFE_INTEGER
    end
    set cssg_current_next to signed_integer_or(record_get(state, "next_generation", 1), 1, 1, MAX_SAFE_INTEGER)
    if cssg_floor > cssg_current_next then
        set cssg_result.next_generation to cssg_floor
    end
    give back cssg_result
end
to checkpoint_next_generation()
    set cng_lock to checkpoint_state_lock_acquire()
    if cng_lock.ok is no then
        give back 0
    end
    set cng_state to checkpoint_state_read()
    if cng_state.ok is no then
        if cng_state.missing is yes then
            if checkpoint_key_material_present() is yes then
                checkpoint_state_lock_release(cng_lock.path)
                give back 0
            end
            set cng_state to checkpoint_state_new()
        else
            checkpoint_state_lock_release(cng_lock.path)
            give back 0
        end
    end
    set cng_value to signed_integer_or(record_get(cng_state, "next_generation", 1), 1, 1, MAX_SAFE_INTEGER)
    set cng_next to cng_value + 1
    if cng_next > MAX_SAFE_INTEGER then
        set cng_next to MAX_SAFE_INTEGER
    end
    set cng_state.next_generation to cng_next
    set cng_written to checkpoint_state_write_raw(cng_state)
    checkpoint_state_lock_release(cng_lock.path)
    if cng_written is no then
        give back 0
    end
    give back cng_value
end
to checkpoint_generation_verify_state(state, path, generation, allow_rewind)
    if not is_record(state) or record_get(state, "ok", no) is not yes then
        set cgvs_reason to ""
        if is_record(state) then
            set cgvs_reason to record_get(state, "message", "")
        end
        give back {ok: no, message: "checkpoint replay state is unavailable: " + to_text(cgvs_reason)}
    end
    set cgvs_gen to signed_integer_or(generation, 0, 0, MAX_SAFE_INTEGER)
    if cgvs_gen < 1 then
        give back {ok: no, message: "checkpoint generation is missing"}
    end
    set cgvs_entry to checkpoint_state_find(state, path)
    if cgvs_entry is nothing then
        // Bind replay tracking to the exact checkpoint path: copying a valid
        // checkpoint onto an untracked path must not bypass generation checks.
        give back {ok: no, message: "checkpoint generation is not recorded in replay state for " + to_text(path)}
    end
    set cgvs_current to signed_integer_or(record_get(cgvs_entry, "generation", 0), 0, 0, MAX_SAFE_INTEGER)
    if cgvs_gen < cgvs_current and allow_rewind is not yes then
        give back {ok: no, message: "checkpoint generation is stale: " + to_text(cgvs_gen) + " < " + to_text(cgvs_current)}
    end
    give back {ok: yes, message: ""}
end
to checkpoint_generation_verify(path, generation, allow_rewind)
    set cgv_state to checkpoint_state_read()
    give back checkpoint_generation_verify_state(cgv_state, path, generation, allow_rewind)
end
to checkpoint_generation_record(path, generation, allow_rewind)
    set cgr_lock to checkpoint_state_lock_acquire()
    if cgr_lock.ok is no then
        give back {ok: no, message: cgr_lock.message}
    end
    set cgr_state to checkpoint_state_read()
    if cgr_state.ok is no then
        checkpoint_state_lock_release(cgr_lock.path)
        if cgr_state.missing is yes then
            give back {ok: no, message: "checkpoint replay state is missing"}
        end
        give back {ok: no, message: cgr_state.message}
    end
    set cgr_key to canonical_path_key(path)
    if cgr_key is "" then
        checkpoint_state_lock_release(cgr_lock.path)
        give back {ok: no, message: "invalid checkpoint path for replay state"}
    end
    set cgr_gen to signed_integer_or(generation, 0, 0, MAX_SAFE_INTEGER)
    set cgr_state to checkpoint_state_set_generation(cgr_state, path, cgr_gen, allow_rewind)
    if checkpoint_state_find(cgr_state, path) is nothing then
        checkpoint_state_lock_release(cgr_lock.path)
        give back {ok: no, message: "checkpoint replay state is full"}
    end
    set cgr_written to checkpoint_state_write_raw(cgr_state)
    checkpoint_state_lock_release(cgr_lock.path)
    if cgr_written is no then
        give back {ok: no, message: "cannot persist checkpoint replay state"}
    end
    give back {ok: yes, message: ""}
end
to checkpoint_generation_check(path, generation, allow_rewind)
    set cgc_lock to checkpoint_state_lock_acquire()
    if cgc_lock.ok is no then
        give back {ok: no, message: cgc_lock.message}
    end
    set cgc_state to checkpoint_state_read()
    if cgc_state.ok is no then
        checkpoint_state_lock_release(cgc_lock.path)
        if cgc_state.missing is yes then
            give back {ok: no, message: "checkpoint replay state is missing"}
        end
        give back {ok: no, message: cgc_state.message}
    end
    set cgc_verify to checkpoint_generation_verify_state(cgc_state, path, generation, allow_rewind)
    if cgc_verify.ok is no then
        checkpoint_state_lock_release(cgc_lock.path)
        give back cgc_verify
    end
    set cgc_key to canonical_path_key(path)
    if cgc_key is "" then
        checkpoint_state_lock_release(cgc_lock.path)
        give back {ok: no, message: "invalid checkpoint path for replay state"}
    end
    set cgc_gen to signed_integer_or(generation, 0, 0, MAX_SAFE_INTEGER)
    set cgc_state to checkpoint_state_set_generation(cgc_state, path, cgc_gen, allow_rewind)
    if checkpoint_state_find(cgc_state, path) is nothing then
        checkpoint_state_lock_release(cgc_lock.path)
        give back {ok: no, message: "checkpoint replay state is full"}
    end
    set cgc_written to checkpoint_state_write_raw(cgc_state)
    checkpoint_state_lock_release(cgc_lock.path)
    if cgc_written is no then
        give back {ok: no, message: "cannot persist checkpoint replay state"}
    end
    give back {ok: yes, message: ""}
end
to checkpoint_replay_message(message)
    if not is_text(message) then
        give back no
    end
    if text.contains(message, "replay state") then
        give back yes
    end
    if text.contains(message, "generation is stale") then
        give back yes
    end
    if text.contains(message, "generation is missing") then
        give back yes
    end
    if text.contains(message, "generation is not recorded") then
        give back yes
    end
    give back no
end
to checkpoint_generation_verify_for_write(path, generation)
    set cgvw_state to checkpoint_state_read()
    set cgvw_state_missing to no
    if cgvw_state.ok is no then
        if cgvw_state.missing is yes then
            set cgvw_state_missing to yes
        else
            set cgvw_reason to record_get(cgvw_state, "message", "unavailable")
            give back {ok: no, message: "checkpoint replay state is unavailable: " + to_text(cgvw_reason)}
        end
    end
    set cgvw_gen to signed_integer_or(generation, 0, 0, MAX_SAFE_INTEGER)
    if cgvw_gen < 1 then
        give back {ok: no, message: "checkpoint generation is missing"}
    end
    if cgvw_state_missing is no then
        set cgvw_entry to checkpoint_state_find(cgvw_state, path)
        if cgvw_entry is not nothing then
            give back checkpoint_generation_verify_state(cgvw_state, path, cgvw_gen, no)
        end
        // Fail closed before writing when the replay path table is full: a
        // newly written checkpoint could not be tracked and would be rejected
        // on the next read, leaking an untrackable durable file.
        set cgvw_paths to record_get(cgvw_state, "paths", [])
        if is_list(cgvw_paths) is no or length(cgvw_paths) >= 4096 then
            give back {ok: no, message: "checkpoint replay state is full"}
        end
    end
    set cgvw_info to path_refuses_symlink(path)
    if cgvw_info.ok is no then
        give back {ok: no, message: cgvw_info.message}
    end
    if cgvw_info.exists is yes then
        if cgvw_state_missing is yes then
            give back {ok: no, message: "checkpoint replay state is unavailable: checkpoint replay state is missing"}
        end
        give back {ok: no, message: "checkpoint generation is not recorded in replay state"}
    end
    if cgvw_state_missing is yes then
        give back {ok: no, message: "checkpoint replay state is unavailable: checkpoint replay state is missing"}
    end
    give back {ok: yes, message: ""}
end
to checkpoint_payload(history, options)
    set cp_generation to checkpoint_next_generation()
    set cp_nonce to secure_random_hex("checkpoint-payload")
    if cp_nonce is "" then
        // Fail closed when the kernel CSPRNG is unavailable; building a
        // checkpoint with a predictable nonce weakens authentication.
        give back {ok: no, message: "checkpoint nonce entropy unavailable"}
    end
    give back {version: HISTORY_VERSION, app: SYSMON_NAME, app_version: SYSMON_VERSION, saved_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"), epoch: time.now().seconds, generation: cp_generation, nonce: cp_nonce, interval: record_get(options, "interval", 1), payload: history_payload(history), config: {sort_field: record_get(options, "sort_field", "cpu"), sort_desc: record_get(options, "sort_desc", yes), page_size: record_get(options, "page_size", DEFAULT_PAGE_SIZE)}}
end
to format_checkpoint_body_with_key(body, key)
    if not is_text(body) then
        give back ""
    end
    if not is_text(key) or key is "" then
        give back ""
    end
    set fcbk_tag to hmac_sha256_text(key, CHECKPOINT_DOMAIN + "\n" + body)
    if fcbk_tag is "" then
        give back ""
    end
    give back CHECKPOINT_FRAME_PREFIX + " " + fcbk_tag + " " + body + "\n"
end
to format_checkpoint_body(body)
    set fcb_key to checkpoint_integrity_key()
    if fcb_key is "" then
        give back ""
    end
    give back format_checkpoint_body_with_key(body, fcb_key)
end
to format_checkpoint(payload)
    set fcp_body to ""
    try
        set fcp_body to json.stringify(payload)
    catch error
        give back ""
    end
    give back format_checkpoint_body(fcp_body)
end
to strip_encoding_noise(value)
    if not is_text(value) then
        give back value
    end
    if length(value) > MAX_CHECKPOINT_BYTES + 8 then
        give back ""
    end
    set sen_bytes to text_byte_length_safe(value)
    if sen_bytes < 0 or sen_bytes > MAX_CHECKPOINT_BYTES + 8 then
        give back ""
    end
    set sen_text to value
    // U+FEFF is the single-character UTF-8 BOM after decoding. Compare as text
    // so malformed scalar input never reaches an unguarded bytes conversion.
    if length(sen_text) >= 1 and text.starts_with(sen_text, "\ufeff") then
        set sen_text to text.slice(sen_text, 1, length(sen_text) - 1)
    end
    if sen_text is "" then
        give back ""
    end
    // Strip the trailing CR/LF run with one linear regex pass instead of
    // copying a shrinking string per character (which was quadratic).
    give back regex.replace(sen_text, "[\r\n]+$", "")
end
to decode_checkpoint_line_with_key(line, require_v2, key_override)
    if not is_text(line) then
        give back {ok: no, payload: nothing, message: "checkpoint is empty"}
    end
    // Enforce raw size and character bounds before BOM stripping, trimming or
    // regex work so huge untrusted lines fail fast without full copies.
    if length(line) > MAX_CHECKPOINT_BYTES + 8 then
        give back {ok: no, payload: nothing, message: "checkpoint is too large"}
    end
    set lp_raw_bytes to text_byte_length_safe(line)
    if lp_raw_bytes < 0 then
        give back {ok: no, payload: nothing, message: "checkpoint is not valid UTF-8"}
    end
    if lp_raw_bytes > MAX_CHECKPOINT_BYTES + 8 then
        give back {ok: no, payload: nothing, message: "checkpoint is too large"}
    end
    set lp_line to strip_encoding_noise(line)
    if text.trim(lp_line) is "" then
        give back {ok: no, payload: nothing, message: "checkpoint is empty"}
    end
    if not text_within_byte_limit(lp_line, MAX_CHECKPOINT_BYTES) then
        give back {ok: no, payload: nothing, message: "checkpoint is too large"}
    end
    set separator to text.index_of(lp_line, " ")
    if separator is nothing or separator is 0 then
        give back {ok: no, payload: nothing, message: "checkpoint has no checksum"}
    end
    set lp_prefix to text.slice(lp_line, 0, separator)
    set body to ""
    set checksum to ""
    if lp_prefix is not CHECKPOINT_FRAME_PREFIX then
        give back {ok: no, payload: nothing, message: "checkpoint checksum mismatch (unkeyed legacy frames are not accepted)"}
    end
    set lp_rest to text.slice(lp_line, separator + 1, length(lp_line) - separator - 1)
    set lp_separator to text.index_of(lp_rest, " ")
    if lp_separator is nothing or lp_separator is 0 then
        give back {ok: no, payload: nothing, message: "checkpoint has no checksum"}
    end
    set checksum to text.slice(lp_rest, 0, lp_separator)
    set body to text.slice(lp_rest, lp_separator + 1, length(lp_rest) - lp_separator - 1)
    if is_lower_hex_64(checksum) is no then
        give back {ok: no, payload: nothing, message: "checkpoint checksum mismatch"}
    end
    set lp_key to ""
    if key_override is nothing then
        set lp_key to checkpoint_integrity_key()
    else if is_text(key_override) then
        set lp_key to key_override
    end
    if lp_key is "" then
        give back {ok: no, payload: nothing, message: "checkpoint key unavailable"}
    end
    set expected to hmac_sha256_text(lp_key, CHECKPOINT_DOMAIN + "\n" + body)
    if expected is "" or secure_text_equal(expected, checksum) is no then
        give back {ok: no, payload: nothing, message: "checkpoint checksum mismatch"}
    end
    set payload to nothing
    try
        set payload to json.parse(body)
    catch error
        give back {ok: no, payload: nothing, message: "checkpoint is not valid JSON"}
    end
    if not is_record(payload) then
        give back {ok: no, payload: nothing, message: "checkpoint payload is not an object"}
    end
    give back {ok: yes, payload: payload, message: ""}
end
to decode_checkpoint_line(line, require_v2)
    give back decode_checkpoint_line_with_key(line, yes, nothing)
end
to load_payload(line)
    give back decode_checkpoint_line(line, yes)
end
to load_payload_authenticated(line)
    give back decode_checkpoint_line(line, yes)
end
to normalize_sort_field(field)
    set nsf_value to text.lowercase(text.trim(to_text(field)))
    if nsf_value is "cpu" then
        give back "cpu"
    end
    if nsf_value is "mem" or nsf_value is "memory" or nsf_value is "rss" then
        give back "mem"
    end
    if nsf_value is "pid" then
        give back "pid"
    end
    if nsf_value is "name" or nsf_value is "command" then
        give back "name"
    end
    if nsf_value is "threads" or nsf_value is "thread" or nsf_value is "thr" then
        give back "threads"
    end
    if nsf_value is "state" then
        give back "state"
    end
    if nsf_value is "ppid" or nsf_value is "parent" then
        give back "ppid"
    end
    if nsf_value is "uid" or nsf_value is "user" then
        give back "uid"
    end
    give back ""
end
to is_nonnegative_integer(value)
    if is_finite_number(value) is no then
        give back no
    end
    if value < 0 then
        give back no
    end
    if value > MAX_SAFE_INTEGER then
        give back no
    end
    give back math.floor(value) is value
end
to is_positive_integer(value)
    if is_finite_number(value) is no then
        give back no
    end
    if value <= 0 then
        give back no
    end
    if value > MAX_SAFE_INTEGER then
        give back no
    end
    give back math.floor(value) is value
end
to baseline_valid(baseline)
    if not is_record(baseline) then
        give back no
    end
    set cpu to record_get(baseline, "cpu", nothing)
    if not is_record(cpu) then
        give back no
    end
    for each field in ["total", "idle", "iowait"]
        set bv_cpu_value to record_get(cpu, field, nothing)
        if is_nonnegative_integer(bv_cpu_value) is no then
            give back no
        end
    end
    set processes to record_get(baseline, "processes", nothing)
    if not is_list(processes) then
        give back no
    end
    if length(processes) > MAX_PROCESS_LIMIT then
        give back no
    end
    for each process in processes
        if not is_record(process) then
            give back no
        end
        if is_positive_integer(record_get(process, "pid", nothing)) is no then
            give back no
        end
        if is_nonnegative_integer(record_get(process, "cpu_ticks", nothing)) is no then
            give back no
        end
        set bv_starttime to record_get(process, "starttime", nothing)
        if is_nonnegative_integer(bv_starttime) is no then
            give back no
        end
        for each bv_num_field in ["ppid", "threads", "rss_kb"]
            set bv_num_value to record_get(process, bv_num_field, nothing)
            if bv_num_value is not nothing and is_nonnegative_integer(bv_num_value) is no then
                give back no
            end
        end
        set bv_uid_value to record_get(process, "uid", nothing)
        if bv_uid_value is not nothing then
            if is_finite_number(bv_uid_value) is no then
                give back no
            end
            if math.floor(bv_uid_value) is not bv_uid_value then
                give back no
            end
            if bv_uid_value < -1 or bv_uid_value > MAX_UID_VALUE then
                give back no
            end
        end
        for each bv_field in ["name", "command", "state"]
            set bv_value to record_get(process, bv_field, nothing)
            if bv_value is not nothing then
                if not is_text(bv_value) then
                    give back no
                end
                if text_within_byte_limit(bv_value, 4096) is no then
                    give back no
                end
            end
        end
    end
    give back yes
end
to sample_valid(sample)
    if not is_record(sample) then
        give back no
    end
    if is_nonnegative_integer(record_get(sample, "epoch", nothing)) is no then
        give back no
    end
    for each sv_field in ["cpu_usage", "mem_percent"]
        set sv_pct to record_get(sample, sv_field, nothing)
        if is_finite_number(sv_pct) is no then
            give back no
        end
        if sv_pct < 0 or sv_pct > 100 then
            give back no
        end
    end
    for each sv_count_field in ["used", "total", "processes"]
        if is_nonnegative_integer(record_get(sample, sv_count_field, nothing)) is no then
            give back no
        end
    end
    set sv_total to record_get(sample, "total", 0)
    set sv_used to record_get(sample, "used", 0)
    if sv_used > sv_total then
        give back no
    end
    set sv_time_text to record_get(sample, "time_text", "")
    if not is_text(sv_time_text) then
        give back no
    end
    if text_within_byte_limit(sv_time_text, 4096) is no then
        give back no
    end
    set sv_degraded to record_get(sample, "degraded", no)
    if sv_degraded is not yes and sv_degraded is not no then
        give back no
    end
    set sv_swap to record_get(sample, "swap_percent", nothing)
    if sv_swap is not nothing then
        if is_finite_number(sv_swap) is no then
            give back no
        end
        if sv_swap < 0 then
            give back no
        end
        if sv_swap > 100 then
            give back no
        end
    end
    set sv_load to record_get(sample, "load_one", nothing)
    if sv_load is not nothing then
        if is_finite_number(sv_load) is no then
            give back no
        end
        if sv_load < 0 or sv_load > MAX_SAFE_INTEGER then
            give back no
        end
    end
    set sv_uptime to record_get(sample, "uptime_seconds", nothing)
    if sv_uptime is not nothing then
        if is_finite_number(sv_uptime) is no then
            give back no
        end
        if sv_uptime < 0 or sv_uptime > MAX_SAFE_INTEGER then
            give back no
        end
    end
    give back yes
end
to history_chronological(samples)
    if not is_list(samples) then
        give back no
    end
    set previous_epoch to nothing
    for each sample in samples
        if not is_record(sample) then
            give back no
        end
        set epoch to record_get(sample, "epoch", nothing)
        if is_nonnegative_integer(epoch) is no then
            give back no
        end
        if previous_epoch is not nothing then
            if epoch < previous_epoch then
                give back no
            end
        end
        set previous_epoch to epoch
    end
    give back yes
end
to checkpoint_valid(payload)
    if not is_record(payload) then
        give back no
    end
    set cv_version to record_get(payload, "version", nothing)
    if is_finite_number(cv_version) is no then
        give back no
    end
    if math.floor(cv_version) is not cv_version then
        give back no
    end
    if cv_version is not HISTORY_VERSION then
        give back no
    end
    if record_get(payload, "app", "") is not SYSMON_NAME then
        give back no
    end
    set cv_app_version to record_get(payload, "app_version", nothing)
    if not is_text(cv_app_version) then
        give back no
    end
    if text_within_byte_limit(cv_app_version, 128) is no then
        give back no
    end
    set cv_saved_at to record_get(payload, "saved_at", nothing)
    if not is_text(cv_saved_at) then
        give back no
    end
    if text_within_byte_limit(cv_saved_at, 128) is no then
        give back no
    end
    if is_nonnegative_integer(record_get(payload, "epoch", nothing)) is no then
        give back no
    end
    set interval to record_get(payload, "interval", nothing)
    if is_finite_number(interval) is no then
        give back no
    end
    if interval < 0 or interval > MAX_INTERVAL then
        give back no
    end
    set inner to record_get(payload, "payload", nothing)
    if not is_record(inner) then
        give back no
    end
    set samples to record_get(inner, "samples", nothing)
    if not is_list(samples) then
        give back no
    end
    if length(samples) > MAX_HISTORY_CAPACITY then
        give back no
    end
    for each sample in samples
        if sample_valid(sample) is no then
            give back no
        end
    end
    if history_chronological(samples) is no then
        give back no
    end
    set baseline to record_get(inner, "baseline", nothing)
    if baseline is not nothing then
        if baseline_valid(baseline) is no then
            give back no
        end
    end
    set capacity to record_get(inner, "capacity", nothing)
    if is_finite_number(capacity) is no then
        give back no
    end
    if capacity < 1 or capacity > MAX_HISTORY_CAPACITY then
        give back no
    end
    if math.floor(capacity) is not capacity then
        give back no
    end
    if length(samples) > capacity then
        give back no
    end
    set inner_session to record_get(inner, "session", nothing)
    if inner_session is not nothing then
        if not is_text(inner_session) then
            give back no
        end
        if text_within_byte_limit(inner_session, 512) is no then
            give back no
        end
    end
    set inner_started_at to record_get(inner, "started_at", nothing)
    if inner_started_at is not nothing then
        if not is_text(inner_started_at) then
            give back no
        end
        if text_within_byte_limit(inner_started_at, 128) is no then
            give back no
        end
    end
    set stats to record_get(inner, "stats", nothing)
    if stats is not nothing then
        if not is_record(stats) then
            give back no
        end
        for each stat_name in ["saves", "errors", "loads", "corruptions"]
            set stat_value to record_get(stats, stat_name, nothing)
            if stat_value is not nothing then
                if is_nonnegative_integer(stat_value) is no then
                    give back no
                end
            end
        end
    end
    set config to record_get(payload, "config", nothing)
    if config is not nothing then
        if not is_record(config) then
            give back no
        end
        set config_sort_field to record_get(config, "sort_field", nothing)
        if not is_text(config_sort_field) then
            give back no
        end
        if normalize_sort_field(config_sort_field) is "" then
            give back no
        end
        set config_page_size to record_get(config, "page_size", nothing)
        if is_finite_number(config_page_size) is no then
            give back no
        end
        if config_page_size < 1 or config_page_size > MAX_PAGE_SIZE then
            give back no
        end
        if math.floor(config_page_size) is not config_page_size then
            give back no
        end
        set config_sort_desc to record_get(config, "sort_desc", yes)
        if config_sort_desc is not yes and config_sort_desc is not no then
            give back no
        end
    end
    set cv_generation to record_get(payload, "generation", nothing)
    if is_nonnegative_integer(cv_generation) is no then
        give back no
    end
    if cv_generation < 1 then
        give back no
    end
    set cv_nonce to record_get(payload, "nonce", nothing)
    if not is_text(cv_nonce) then
        give back no
    end
    if is_lower_hex_64(cv_nonce) is no then
        give back no
    end
    give back yes
end
to history_from_payload(payload)
    if checkpoint_valid(payload) is no then
        give back nothing
    end
    set inner to record_get(payload, "payload", {})
    set history to initial_history(record_get(inner, "capacity", DEFAULT_HISTORY_CAPACITY))
    set history.samples to record_get(inner, "samples", [])
    set history.baseline to record_get(inner, "baseline", nothing)
    set history.session to record_get(inner, "session", "")
    set history.started_at to record_get(inner, "started_at", history.started_at)
    set stats to record_get(inner, "stats", {})
    set history.saves to number_or(record_get(stats, "saves", 0), 0)
    set history.errors to number_or(record_get(stats, "errors", 0), 0)
    set history.loads to number_or(record_get(stats, "loads", 0), 0)
    set history.corruptions to number_or(record_get(stats, "corruptions", 0), 0)
    set history.loads to history.loads + 1
    give back history
end
to remove_file_quiet(path)
    if not is_text(path) then
        give back nothing
    end
    if text.trim(path) is "" then
        give back nothing
    end
    if files.exists(path) is no then
        give back nothing
    end
    try
        files.delete(path)
    catch error
        give back nothing
    end
    give back nothing
end
to unique_temp_path(base, tag)
    set utp_base to base
    if not is_text(utp_base) then
        give back ""
    end
    set utp_base_check to path_text_valid(utp_base, "temporary path base")
    if utp_base_check.ok is no then
        give back ""
    end
    set utp_base to utp_base_check.path
    if path_has_parent_traversal(utp_base) is yes then
        give back ""
    end
    set utp_now to time.now()
    set utp_pid to current_pid("/proc")
    set utp_counter to 0
    set utp_seed to hash_sha256(utp_base + "|" + to_text(tag) + "|" + to_text(utp_pid) + "|" + to_text(utp_now.seconds) + "|" + to_text(utp_now.nanoseconds))
    set utp_token to text.slice(utp_seed, 0, 16)
    set utp_candidate to utp_base + "." + to_text(tag) + "." + to_text(utp_pid) + "." + to_text(utp_now.seconds) + "." + to_text(utp_now.nanoseconds) + "." + utp_token
    while (files.exists(utp_candidate) or path_refuses_symlink(utp_candidate).exists is yes) and utp_counter < 100
        set utp_counter to utp_counter + 1
        set utp_candidate to utp_base + "." + to_text(tag) + "." + to_text(utp_pid) + "." + to_text(utp_now.seconds) + "." + to_text(utp_now.nanoseconds) + "." + utp_token + "." + to_text(utp_counter)
    end
    if files.exists(utp_candidate) or path_refuses_symlink(utp_candidate).exists is yes then
        give back ""
    end
    give back utp_candidate
end
to stage_exclusive_candidate(candidate, content)
    set sec_candidate to candidate
    if not is_text(sec_candidate) then
        give back {ok: no, path: "", message: "no temporary path given"}
    end
    set sec_check_before to path_refuses_symlink(sec_candidate)
    if sec_check_before.ok is no then
        give back {ok: no, path: "", message: sec_check_before.message}
    end
    if sec_check_before.exists is yes then
        give back {ok: no, path: "", message: "temporary path already exists: " + sec_candidate}
    end
    set sec_created to no
    try
        if files.create_exclusive(sec_candidate, content, PRIVATE_FILE_MODE) is yes then
            set sec_created to yes
        end
    catch error
        set sec_created to no
    end
    if sec_created is no then
        give back {ok: no, path: "", message: "cannot create temporary path: " + sec_candidate}
    end
    set sec_check_after to path_refuses_symlink(sec_candidate)
    if sec_check_after.ok is yes and sec_check_after.exists is yes and sec_check_after.symlink is no then
        set sec_kind to record_get(sec_check_after.stat, "kind", "")
        if sec_kind is "file" then
            give back {ok: yes, path: sec_candidate, message: ""}
        end
    end
    remove_file_quiet(sec_candidate)
    give back {ok: no, path: "", message: "temporary file verification failed for " + sec_candidate}
end
to stage_exclusive_file(base, content, tag)
    if not is_text(base) then
        give back {ok: no, path: "", message: "no path given"}
    end
    set sef_base_check to path_text_valid(base, "temporary path base")
    if sef_base_check.ok is no then
        give back {ok: no, path: "", message: sef_base_check.message}
    end
    set base to sef_base_check.path
    if path_has_parent_traversal(base) is yes then
        give back {ok: no, path: "", message: "refusing path with parent traversal: " + base}
    end
    set sef_base_info to path_refuses_symlink(base)
    if sef_base_info.ok is no then
        give back {ok: no, path: "", message: sef_base_info.message}
    end
    if not is_text(content) then
        set content to to_text(content)
    end
    set sef_now to time.now()
    set sef_pid to current_pid("/proc")
    set sef_seed to hash_sha256(base + "|" + to_text(tag) + "|" + to_text(sef_pid) + "|" + to_text(sef_now.seconds) + "|" + to_text(sef_now.nanoseconds) + "|" + content)
    set sef_token to text.slice(sef_seed, 0, 20)
    set sef_attempt to 0
    while sef_attempt < 128
        set sef_suffix to sef_token
        if sef_attempt > 0 then
            set sef_suffix to sef_token + "." + to_text(sef_attempt)
        end
        set sef_candidate to base + "." + to_text(tag) + "." + to_text(sef_pid) + "." + to_text(sef_now.seconds) + "." + to_text(sef_now.nanoseconds) + "." + sef_suffix
        set sef_staged to stage_exclusive_candidate(sef_candidate, content)
        if sef_staged.ok is yes then
            give back sef_staged
        end
        if text.contains(sef_staged.message, "already exists") or text.contains(sef_staged.message, "symbolic link") or text.contains(sef_staged.message, "non-regular") then
            set sef_attempt to sef_attempt + 1
        else if text.contains(sef_staged.message, "cannot create temporary path") then
            set sef_attempt to sef_attempt + 1
        else
            give back {ok: no, path: "", message: sef_staged.message}
        end
    end
    give back {ok: no, path: "", message: "cannot choose a temporary path for " + base}
end
// Publish a staged file and its replay-state generation together while holding
// the replay-state lock. State is durably recorded before the rename so a
// failed state write never leaves an untracked published checkpoint, and a
// failed rename restores the exact prior replay state before returning.
to publish_staged_file_with_generation(staged_path, target_path, generation, allow_rewind)
    if not is_text(staged_path) or staged_path is "" or not is_text(target_path) or target_path is "" then
        give back {ok: no, message: "invalid checkpoint publication paths"}
    end
    set pgr_lock to checkpoint_state_lock_acquire()
    if pgr_lock.ok is no then
        remove_file_quiet(staged_path)
        give back {ok: no, message: pgr_lock.message}
    end
    set pgr_state to checkpoint_state_read()
    if pgr_state.ok is no then
        checkpoint_state_lock_release(pgr_lock.path)
        remove_file_quiet(staged_path)
        if pgr_state.missing is yes then
            give back {ok: no, message: "checkpoint replay state is missing"}
        end
        give back {ok: no, message: pgr_state.message}
    end
    set pgr_key to canonical_path_key(target_path)
    if pgr_key is "" then
        checkpoint_state_lock_release(pgr_lock.path)
        remove_file_quiet(staged_path)
        give back {ok: no, message: "invalid checkpoint path for replay state"}
    end
    set pgr_gen to signed_integer_or(generation, 0, 0, MAX_SAFE_INTEGER)
    if pgr_gen < 1 then
        checkpoint_state_lock_release(pgr_lock.path)
        remove_file_quiet(staged_path)
        give back {ok: no, message: "checkpoint generation is missing"}
    end
    if allow_rewind is not yes then
        set pgr_existing to checkpoint_state_find(pgr_state, target_path)
        if pgr_existing is not nothing then
            set pgr_existing_gen to signed_integer_or(record_get(pgr_existing, "generation", 0), 0, 0, MAX_SAFE_INTEGER)
            if pgr_gen < pgr_existing_gen then
                checkpoint_state_lock_release(pgr_lock.path)
                remove_file_quiet(staged_path)
                give back {ok: no, message: "checkpoint generation is stale: " + to_text(pgr_gen) + " < " + to_text(pgr_existing_gen)}
            end
        end
    end
    set pgr_new_state to checkpoint_state_set_generation(pgr_state, target_path, pgr_gen, allow_rewind)
    if checkpoint_state_find(pgr_new_state, target_path) is nothing then
        checkpoint_state_lock_release(pgr_lock.path)
        remove_file_quiet(staged_path)
        give back {ok: no, message: "checkpoint replay state is full"}
    end
    set pgr_written to checkpoint_state_write_raw(pgr_new_state)
    if pgr_written is no then
        checkpoint_state_lock_release(pgr_lock.path)
        remove_file_quiet(staged_path)
        give back {ok: no, message: "cannot persist checkpoint replay state"}
    end
    set pgr_rename_failed to no
    set pgr_rename_message to ""
    try
        files.rename(staged_path, target_path)
    catch error of Error problem
        set pgr_rename_failed to yes
        set pgr_rename_message to problem.message
    end
    if pgr_rename_failed is yes then
        // Roll back outside the catch block: nested module helpers are not
        // reliably callable while a Redblue catch frame is active.
        set pgr_rollback to checkpoint_state_write_raw(pgr_state)
        remove_file_quiet(staged_path)
        checkpoint_state_lock_release(pgr_lock.path)
        if pgr_rollback is no then
            give back {ok: no, message: "cannot publish " + target_path + ": " + pgr_rename_message + "; replay state rollback failed"}
        end
        give back {ok: no, message: "cannot publish " + target_path + ": " + pgr_rename_message}
    end
    checkpoint_state_lock_release(pgr_lock.path)
    give back {ok: yes, message: ""}
end
to backup_checkpoint(path)
    set bc_path_check to path_text_valid(path, "checkpoint")
    if bc_path_check.ok is no then
        give back {ok: no, message: bc_path_check.message}
    end
    set path to bc_path_check.path
    set bc_path_info to path_refuses_symlink(path)
    if bc_path_info.ok is no then
        give back {ok: no, message: bc_path_info.message}
    end
    if checkpoint_path_is_reserved(path) is yes then
        give back {ok: no, message: "refusing reserved checkpoint path: " + path}
    end
    if bc_path_info.exists is no then
        give back {ok: no, message: "checkpoint not found: " + path}
    end
    if record_get(bc_path_info.stat, "kind", "") is not "file" then
        give back {ok: no, message: "refusing non-regular checkpoint path: " + path}
    end
    set bc_read to read_text_limited(path, MAX_CHECKPOINT_BYTES, "checkpoint")
    if bc_read.ok is no then
        give back {ok: no, message: "cannot read checkpoint for backup: " + bc_read.message}
    end
    set bc_lines to bc_read.lines
    if length(bc_lines) is 0 then
        give back {ok: no, message: "existing checkpoint is empty; backup skipped"}
    end
    set bc_loaded to load_payload_authenticated(bc_lines[0])
    if bc_loaded.ok is no then
        give back {ok: no, message: "existing checkpoint is not valid; backup skipped"}
    end
    if checkpoint_valid(bc_loaded.payload) is no then
        give back {ok: no, message: "existing checkpoint is not valid; backup skipped"}
    end
    set bc_index to 1
    while bc_index < length(bc_lines)
        if text.trim(bc_lines[bc_index]) is not "" then
            give back {ok: no, message: "existing checkpoint has trailing data; backup skipped"}
        end
        set bc_index to bc_index + 1
    end
    set bc_backup to path + BACKUP_SUFFIX
    if checkpoint_path_is_reserved(bc_backup) is yes then
        give back {ok: no, message: "refusing reserved checkpoint backup path: " + bc_backup}
    end
    set bc_backup_check to path_refuses_symlink(bc_backup)
    if bc_backup_check.ok is no then
        give back {ok: no, message: "refusing checkpoint backup path: " + bc_backup_check.message}
    end
    set bc_generation to signed_integer_or(record_get(bc_loaded.payload, "generation", 0), 0, 0, MAX_SAFE_INTEGER)
    if bc_backup_check.exists is yes then
        set bc_gen_verify to checkpoint_generation_verify(bc_backup, bc_generation, no)
        if bc_gen_verify.ok is no then
            give back {ok: no, message: bc_gen_verify.message}
        end
    end
    set bc_stage to stage_exclusive_file(bc_backup, bc_read.text, "tmp")
    if bc_stage.ok is no then
        give back {ok: no, message: "cannot choose a checkpoint backup temporary path for " + bc_backup + ": " + bc_stage.message}
    end
    set bc_publish to publish_staged_file_with_generation(bc_stage.path, bc_backup, bc_generation, no)
    if bc_publish.ok is no then
        remove_file_quiet(bc_stage.path)
        give back {ok: no, message: "cannot write checkpoint backup " + bc_backup + ": " + bc_publish.message}
    end
    give back {ok: yes, message: ""}
end
to write_checkpoint(path, payload)
    set wcp_path_check to path_text_valid(path, "checkpoint")
    if wcp_path_check.ok is no then
        give back {ok: no, message: wcp_path_check.message}
    end
    set path to wcp_path_check.path
    set wcp_target_check to path_refuses_symlink(path)
    if wcp_target_check.ok is no then
        give back {ok: no, message: wcp_target_check.message}
    end
    if checkpoint_path_is_reserved(path) is yes then
        give back {ok: no, message: "refusing reserved checkpoint path: " + path}
    end
    set wcp_text to format_checkpoint(payload)
    if not is_text(wcp_text) or wcp_text is "" then
        give back {ok: no, message: "cannot authenticate checkpoint: integrity key unavailable"}
    end
    if text_within_byte_limit(wcp_text, MAX_CHECKPOINT_BYTES) is no then
        give back {ok: no, message: "checkpoint is too large to write"}
    end
    set wcp_generation to signed_integer_or(record_get(payload, "generation", 0), 0, 0, MAX_SAFE_INTEGER)
    if wcp_generation < 1 then
        give back {ok: no, message: "checkpoint has no generation metadata"}
    end
    set wcp_gen_verify to checkpoint_generation_verify_for_write(path, wcp_generation)
    if wcp_gen_verify.ok is no then
        give back {ok: no, message: wcp_gen_verify.message}
    end
    // Preserve a valid primary if its rollback copy cannot be refreshed. A
    // corrupt or missing primary is still replaced, and a failed write leaves
    // the existing checkpoint untouched through the temp-file rename.
    set wcp_backup to backup_checkpoint(path)
    if wcp_backup.ok is no and wcp_target_check.exists is yes then
        set wcp_existing_valid to no
        set wcp_read to read_text_limited(path, MAX_CHECKPOINT_BYTES, "checkpoint")
        if wcp_read.ok is yes then
            set wcp_lines to wcp_read.lines
            if length(wcp_lines) > 0 then
                set wcp_loaded to load_payload_authenticated(wcp_lines[0])
                if wcp_loaded.ok is yes then
                    if checkpoint_valid(wcp_loaded.payload) is yes then
                        set wcp_existing_valid to yes
                    end
                end
            end
        end
        if wcp_existing_valid is yes then
            give back {ok: no, message: "refusing to replace a valid checkpoint without a backup: " + wcp_backup.message}
        end
    end
    set wcp_stage to stage_exclusive_file(path, wcp_text, "tmp")
    if wcp_stage.ok is no then
        give back {ok: no, message: "cannot write checkpoint " + path + ": " + wcp_stage.message}
    end
    set wcp_recheck to path_refuses_symlink(path)
    if wcp_recheck.ok is no then
        remove_file_quiet(wcp_stage.path)
        give back {ok: no, message: wcp_recheck.message}
    end
    set wcp_publish to publish_staged_file_with_generation(wcp_stage.path, path, wcp_generation, no)
    if wcp_publish.ok is no then
        remove_file_quiet(wcp_stage.path)
        give back {ok: no, message: "cannot write checkpoint " + path + ": " + wcp_publish.message}
    end
    give back {ok: yes, message: ""}
end
to copy_history_for_save(history, saves_value, errors_value)
    give back {capacity: number_or(record_get(history, "capacity", DEFAULT_HISTORY_CAPACITY), DEFAULT_HISTORY_CAPACITY), samples: record_get(history, "samples", []), baseline: record_get(history, "baseline", nothing), saves: saves_value, errors: errors_value, loads: number_or(record_get(history, "loads", 0), 0), corruptions: number_or(record_get(history, "corruptions", 0), 0), session: record_get(history, "session", ""), started_at: record_get(history, "started_at", "")}
end
to save_checkpoint(path, history, options)
    set sc_old_saves to number_or(record_get(history, "saves", 0), 0)
    set sc_old_errors to number_or(record_get(history, "errors", 0), 0)
    if not is_text(path) then
        give back {ok: no, history: copy_history_for_save(history, sc_old_saves, sc_old_errors), message: "no checkpoint path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, history: copy_history_for_save(history, sc_old_saves, sc_old_errors), message: "no checkpoint path given"}
    end
    set sc_path_check to path_text_valid(path, "checkpoint")
    if sc_path_check.ok is no then
        give back {ok: no, history: copy_history_for_save(history, sc_old_saves, sc_old_errors + 1), message: sc_path_check.message}
    end
    set path to sc_path_check.path
    set sc_path_info to path_refuses_symlink(path)
    if sc_path_info.ok is no then
        give back {ok: no, history: copy_history_for_save(history, sc_old_saves, sc_old_errors + 1), message: sc_path_info.message}
    end
    if checkpoint_path_is_reserved(path) is yes then
        give back {ok: no, history: copy_history_for_save(history, sc_old_saves, sc_old_errors + 1), message: "refusing reserved checkpoint path: " + path}
    end
    set payload to checkpoint_payload(history, options)
    if signed_integer_or(record_get(payload, "generation", 0), 0, 0, MAX_SAFE_INTEGER) < 1 then
        give back {ok: no, history: copy_history_for_save(history, sc_old_saves, sc_old_errors + 1), message: "checkpoint replay state is unavailable"}
    end
    if checkpoint_valid(payload) is no then
        give back {ok: no, history: copy_history_for_save(history, sc_old_saves, sc_old_errors + 1), message: "refusing to write an invalid checkpoint"}
    end
    set saved to write_checkpoint(path, payload)
    if saved.ok is no then
        give back {ok: no, history: copy_history_for_save(history, sc_old_saves, sc_old_errors + 1), message: saved.message}
    end
    give back {ok: yes, history: copy_history_for_save(history, sc_old_saves + 1, sc_old_errors), message: ""}
end
to read_checkpoint(path)
    if not is_text(path) then
        give back {ok: no, payload: nothing, history: nothing, message: "no checkpoint path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, payload: nothing, history: nothing, message: "no checkpoint path given"}
    end
    set rc_path_check to path_text_valid(path, "checkpoint")
    if rc_path_check.ok is no then
        give back {ok: no, payload: nothing, history: nothing, message: rc_path_check.message}
    end
    set path to rc_path_check.path
    set rc_path_info to path_refuses_symlink(path)
    if rc_path_info.ok is no then
        give back {ok: no, payload: nothing, history: nothing, message: rc_path_info.message}
    end
    if checkpoint_path_is_reserved(path) is yes then
        give back {ok: no, payload: nothing, history: nothing, message: "refusing reserved checkpoint path: " + path}
    end
    if rc_path_info.exists is no then
        give back {ok: no, payload: nothing, history: nothing, message: "checkpoint not found: " + path}
    end
    set rc_read to read_text_limited(path, MAX_CHECKPOINT_BYTES, "checkpoint")
    if rc_read.ok is no then
        if text.starts_with(rc_read.message, "checkpoint not found:") then
            give back {ok: no, payload: nothing, history: nothing, message: "checkpoint not found: " + path}
        end
        give back {ok: no, payload: nothing, history: nothing, message: "cannot read checkpoint: " + rc_read.message}
    end
    set lines to rc_read.lines
    if length(lines) is 0 then
        give back {ok: no, payload: nothing, history: nothing, message: "checkpoint is empty"}
    end
    set rc_index to 1
    while rc_index < length(lines)
        if text.trim(lines[rc_index]) is not "" then
            give back {ok: no, payload: nothing, history: nothing, message: "checkpoint has trailing data"}
        end
        set rc_index to rc_index + 1
    end
    set loaded to load_payload_authenticated(lines[0])
    if loaded.ok is no then
        give back {ok: no, payload: nothing, history: nothing, message: loaded.message}
    end
    if checkpoint_valid(loaded.payload) is no then
        give back {ok: no, payload: nothing, history: nothing, message: "checkpoint is not a valid sysmon state"}
    end
    set rc_generation to signed_integer_or(record_get(loaded.payload, "generation", 0), 0, 0, MAX_SAFE_INTEGER)
    set rc_gen_verify to checkpoint_generation_verify(path, rc_generation, no)
    if rc_gen_verify.ok is no then
        give back {ok: no, payload: nothing, history: nothing, message: rc_gen_verify.message}
    end
    give back {ok: yes, payload: loaded.payload, history: history_from_payload(loaded.payload), message: ""}
end
to load_checkpoint(path)
    give back read_checkpoint(path)
end
to base_name(value)
    set trimmed_name to to_text(value)
    while length(trimmed_name) > 1 and text.ends_with(trimmed_name, "/")
        set trimmed_name to text.slice(trimmed_name, 0, length(trimmed_name) - 1)
    end
    set slash to text.last_index_of(trimmed_name, "/")
    if slash is nothing then
        give back trimmed_name
    end
    give back text.slice(trimmed_name, slash + 1, length(trimmed_name) - slash - 1)
end
to parent_dir(value)
    set trimmed_dir to to_text(value)
    while length(trimmed_dir) > 1 and text.ends_with(trimmed_dir, "/")
        set trimmed_dir to text.slice(trimmed_dir, 0, length(trimmed_dir) - 1)
    end
    set slash to text.last_index_of(trimmed_dir, "/")
    if slash is nothing then
        give back "."
    end
    if slash is 0 then
        give back "/"
    end
    give back text.slice(trimmed_dir, 0, slash)
end
to quarantine_target(path)
    set base to path + ".corrupt." + to_text(time.now().seconds)
    set candidate to base
    set suffix to 0
    while files.exists(candidate) is yes or path_refuses_symlink(candidate).exists is yes
        set suffix to suffix + 1
        if suffix > MAX_QUARANTINE_SUFFIX then
            give back ""
        end
        set candidate to base + "." + to_text(suffix)
    end
    give back candidate
end
to quarantine_checkpoint(path)
    if not is_text(path) then
        give back ""
    end
    if text.trim(path) is "" then
        give back ""
    end
    set qc_path_check to path_text_valid(path, "checkpoint")
    if qc_path_check.ok is no then
        give back ""
    end
    set path to qc_path_check.path
    if checkpoint_path_is_reserved(path) is yes then
        give back ""
    end
    set qc_check to path_refuses_symlink(path)
    if qc_check.ok is no then
        give back ""
    end
    if qc_check.exists is no then
        give back ""
    end
    if record_get(qc_check.stat, "kind", "") is not "file" then
        give back ""
    end
    set backup to quarantine_target(path)
    if backup is "" then
        give back ""
    end
    set qc_target_check to path_refuses_symlink(backup)
    if qc_target_check.ok is no or qc_target_check.exists is yes then
        give back ""
    end
    try
        files.rename(path, backup)
    catch error
        give back ""
    end
    give back backup
end
to quarantine_epoch(name, prefix)
    if not text.starts_with(name, prefix) then
        give back 0
    end
    set rest to text.slice(name, length(prefix), length(name) - length(prefix))
    set dot to text.index_of(rest, ".")
    set digits to rest
    if dot is not nothing then
        set digits to text.slice(rest, 0, dot)
    end
    give back number_or(digits, 0)
end
to prune_quarantine(path, keep)
    if not is_text(path) then
        give back {ok: no, removed: 0, message: "no checkpoint path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, removed: 0, message: "no checkpoint path given"}
    end
    set pq_path_check to path_text_valid(path, "checkpoint")
    if pq_path_check.ok is no then
        give back {ok: no, removed: 0, message: pq_path_check.message}
    end
    set path to pq_path_check.path
    if path_has_parent_traversal(path) is yes then
        give back {ok: no, removed: 0, message: "refusing path with parent traversal: " + path}
    end
    set pq_path_info to path_refuses_symlink(path)
    if pq_path_info.ok is no then
        give back {ok: no, removed: 0, message: pq_path_info.message}
    end
    if checkpoint_path_is_reserved(path) is yes then
        give back {ok: no, removed: 0, message: "refusing reserved checkpoint path: " + path}
    end
    set keep_count to larger(0, math.floor(number_or(keep, 0)))
    set directory to parent_dir(path)
    set pq_dir_check to path_parent_chain_check(directory)
    if pq_dir_check.ok is no then
        give back {ok: no, removed: 0, message: pq_dir_check.message}
    end
    set pq_dir_info to path_lstat_record(directory)
    if pq_dir_info.ok is no then
        give back {ok: no, removed: 0, message: pq_dir_info.message}
    end
    if pq_dir_info.exists is no then
        give back {ok: no, removed: 0, message: "directory not found: " + directory}
    end
    if pq_dir_info.symlink is yes or record_get(pq_dir_info.stat, "kind", "") is not "directory" then
        give back {ok: no, removed: 0, message: "refusing non-directory quarantine root: " + directory}
    end
    set pq_dir_real to realpath_text_safe(directory)
    if pq_dir_real is "" then
        give back {ok: no, removed: 0, message: "cannot resolve quarantine root: " + directory}
    end
    set pq_listing to list_directory_bounded(directory, MAX_QUARANTINE_SCAN)
    if pq_listing.ok is no then
        give back {ok: no, removed: 0, message: pq_listing.message}
    end
    if pq_listing.truncated is yes then
        give back {ok: no, removed: 0, message: "quarantine directory exceeds safe entry limit: " + pq_listing.message}
    end
    set prefix to base_name(path) + ".corrupt."
    set matches to []
    for each pq_name in pq_listing.names
        set name to to_text(pq_name)
        if text.starts_with(name, prefix) and text.contains(name, "/") is no and path_has_parent_traversal(name) is no then
            set full to directory + "/" + name
            set pq_full_check to path_refuses_symlink(full)
            if pq_full_check.ok is yes and pq_full_check.exists is yes and pq_full_check.symlink is no and record_get(pq_full_check.stat, "kind", "") is "file" then
                set pq_expected to pq_dir_real + "/" + name
                if pq_dir_real is "/" then
                    set pq_expected to "/" + name
                end
                if canonical_path_key(full) is pq_expected then
                    set matches to push(matches, {name: name, epoch: quarantine_epoch(name, prefix), full: full})
                end
            end
        end
    end
    set ordered to sort(matches, "epoch")
    set removed to 0
    set index to 0
    set limit to length(ordered) - keep_count
    while index < limit
        set pq_delete_check to path_refuses_symlink(ordered[index].full)
        if pq_delete_check.ok is yes and pq_delete_check.exists is yes and pq_delete_check.symlink is no and record_get(pq_delete_check.stat, "kind", "") is "file" then
            try
                files.delete(ordered[index].full)
                set removed to removed + 1
            catch error
                set removed to removed
            end
        end
        set index to index + 1
    end
    give back {ok: yes, removed: removed, message: ""}
end
to restore_backup(path)
    if not is_text(path) then
        give back {ok: no, restored: no, quarantined: "", message: "no checkpoint path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, restored: no, quarantined: "", message: "no checkpoint path given"}
    end
    set rb_path_check to path_text_valid(path, "checkpoint")
    if rb_path_check.ok is no then
        give back {ok: no, restored: no, quarantined: "", message: rb_path_check.message}
    end
    set path to rb_path_check.path
    set rb_path_info to path_refuses_symlink(path)
    if rb_path_info.ok is no then
        give back {ok: no, restored: no, quarantined: "", message: rb_path_info.message}
    end
    if checkpoint_path_is_reserved(path) is yes then
        give back {ok: no, restored: no, quarantined: "", message: "refusing reserved checkpoint path: " + path}
    end
    set backup_path to path + BACKUP_SUFFIX
    if checkpoint_path_is_reserved(backup_path) is yes then
        give back {ok: no, restored: no, quarantined: "", message: "refusing reserved checkpoint backup path: " + backup_path}
    end
    set rb_backup_info to path_refuses_symlink(backup_path)
    if rb_backup_info.ok is no then
        give back {ok: no, restored: no, quarantined: "", message: rb_backup_info.message}
    end
    if rb_backup_info.exists is no then
        give back {ok: no, restored: no, quarantined: "", message: "backup not found: " + backup_path}
    end
    set primary to read_checkpoint(path)
    if primary.ok is yes then
        give back {ok: yes, restored: no, quarantined: "", message: "primary checkpoint is valid"}
    end
    if checkpoint_replay_message(primary.message) is yes then
        give back {ok: no, restored: no, quarantined: "", message: primary.message}
    end
    set backup to read_checkpoint(backup_path)
    if backup.ok is no then
        if checkpoint_replay_message(backup.message) is yes then
            give back {ok: no, restored: no, quarantined: "", message: backup.message}
        end
        give back {ok: no, restored: no, quarantined: "", message: "backup is not valid: " + backup.message}
    end
    set rb_new_gen to checkpoint_next_generation()
    if rb_new_gen < 1 then
        give back {ok: no, restored: no, quarantined: "", message: "checkpoint replay state is unavailable"}
    end
    set rb_payload to backup.payload
    set rb_payload.generation to rb_new_gen
    set rb_encoded to format_checkpoint(rb_payload)
    if not is_text(rb_encoded) or rb_encoded is "" then
        give back {ok: no, restored: no, quarantined: "", message: "cannot authenticate restored checkpoint"}
    end
    if text_within_byte_limit(rb_encoded, MAX_CHECKPOINT_BYTES) is no then
        give back {ok: no, restored: no, quarantined: "", message: "restored checkpoint is too large"}
    end
    set restore_stage to stage_exclusive_file(path, rb_encoded, "restore")
    if restore_stage.ok is no then
        give back {ok: no, restored: no, quarantined: "", message: "cannot choose a checkpoint restore temporary path for " + path + ": " + restore_stage.message}
    end
    set temporary to restore_stage.path
    set quarantined to quarantine_checkpoint(path)
    set restore_target_check to path_refuses_symlink(path)
    if restore_target_check.ok is no then
        remove_file_quiet(temporary)
        give back {ok: no, restored: no, quarantined: quarantined, message: restore_target_check.message}
    end
    set rb_publish to publish_staged_file_with_generation(temporary, path, rb_new_gen, no)
    if rb_publish.ok is no then
        remove_file_quiet(temporary)
        give back {ok: no, restored: no, quarantined: quarantined, message: "cannot repair checkpoint: " + rb_publish.message}
    end
    prune_quarantine(path, QUARANTINE_KEEP)
    give back {ok: yes, restored: yes, quarantined: quarantined, message: ""}
end
to recover_missing_primary(target, backup_path, payload)
    set rmp_gen to checkpoint_next_generation()
    if rmp_gen < 1 then
        give back no
    end
    set rmp_payload to payload
    set rmp_payload.generation to rmp_gen
    set rmp_text to format_checkpoint(rmp_payload)
    if not is_text(rmp_text) or rmp_text is "" then
        give back no
    end
    if text_within_byte_limit(rmp_text, MAX_CHECKPOINT_BYTES) is no then
        give back no
    end
    set recover_stage to stage_exclusive_file(target, rmp_text, "restore")
    if recover_stage.ok is no then
        give back no
    end
    set recover_check to path_refuses_symlink(target)
    if recover_check.ok is no then
        remove_file_quiet(recover_stage.path)
        give back no
    end
    set rmp_publish to publish_staged_file_with_generation(recover_stage.path, target, rmp_gen, no)
    if rmp_publish.ok is no then
        remove_file_quiet(recover_stage.path)
        give back no
    end
    give back yes
end
to load_or_recover_checkpoint(path, capacity)
    set lrc_initial to initial_history(capacity)
    if not is_text(path) then
        give back {ok: no, history: lrc_initial, recovered: no, fresh: yes, backup: "", backup_used: no, message: "no checkpoint path given"}
    end
    if text.trim(path) is "" then
        give back {ok: no, history: lrc_initial, recovered: no, fresh: yes, backup: "", backup_used: no, message: "no checkpoint path given"}
    end
    set lrc_path_check to path_text_valid(path, "checkpoint")
    if lrc_path_check.ok is no then
        give back {ok: no, history: lrc_initial, recovered: no, fresh: yes, backup: "", backup_used: no, message: lrc_path_check.message}
    end
    set path to lrc_path_check.path
    set lrc_path_info to path_refuses_symlink(path)
    if lrc_path_info.ok is no then
        give back {ok: no, history: lrc_initial, recovered: no, fresh: yes, backup: "", backup_used: no, message: lrc_path_info.message}
    end
    if checkpoint_path_is_reserved(path) is yes then
        give back {ok: no, history: lrc_initial, recovered: no, fresh: yes, backup: "", backup_used: no, message: "refusing reserved checkpoint path: " + path}
    end
    set lrc_backup_path to path + BACKUP_SUFFIX
    if checkpoint_path_is_reserved(lrc_backup_path) is yes then
        give back {ok: no, history: lrc_initial, recovered: no, fresh: yes, backup: "", backup_used: no, message: "refusing reserved checkpoint backup path: " + lrc_backup_path}
    end
    set lrc_backup_info to path_refuses_symlink(lrc_backup_path)
    if lrc_backup_info.ok is no then
        give back {ok: no, history: lrc_initial, recovered: no, fresh: yes, backup: "", backup_used: no, message: lrc_backup_info.message}
    end
    if lrc_path_info.exists is no then
        set missing_backup_path to lrc_backup_path
        set missing_backup to nothing
        if lrc_backup_info.exists is yes then
            set missing_backup to read_checkpoint(missing_backup_path)
        end
        if missing_backup is not nothing then
            if missing_backup.ok is yes then
                if recover_missing_primary(path, missing_backup_path, missing_backup.payload) is yes then
                    give back {ok: yes, history: missing_backup.history, recovered: no, fresh: no, backup: "", backup_used: yes, message: ""}
                end
                give back {ok: no, history: lrc_initial, recovered: no, fresh: yes, backup: "", backup_used: no, message: "cannot restore checkpoint from backup"}
            end
            if checkpoint_replay_message(missing_backup.message) is yes then
                give back {ok: no, history: lrc_initial, recovered: no, fresh: yes, backup: "", backup_used: no, message: missing_backup.message}
            end
            set missing_quarantine to quarantine_checkpoint(missing_backup_path)
            prune_quarantine(missing_backup_path, QUARANTINE_KEEP)
            set missing_recovered to initial_history(capacity)
            set missing_recovered.corruptions to record_get(missing_recovered, "corruptions", 0) + 1
            give back {ok: yes, history: missing_recovered, recovered: yes, fresh: yes, backup: missing_quarantine, backup_used: no, message: missing_backup.message}
        end
        give back {ok: yes, history: initial_history(capacity), recovered: no, fresh: yes, backup: "", backup_used: no, message: ""}
    end
    set loaded to read_checkpoint(path)
    if loaded.ok is yes then
        give back {ok: yes, history: loaded.history, recovered: no, fresh: no, backup: "", backup_used: no, message: ""}
    end
    if checkpoint_replay_message(loaded.message) is yes then
        give back {ok: no, history: lrc_initial, recovered: no, fresh: yes, backup: "", backup_used: no, message: loaded.message}
    end
    set backup_path to lrc_backup_path
    set backup_loaded to read_checkpoint(backup_path)
    if checkpoint_replay_message(backup_loaded.message) is yes then
        give back {ok: no, history: lrc_initial, recovered: no, fresh: yes, backup: "", backup_used: no, message: backup_loaded.message}
    end
    set backup to quarantine_checkpoint(path)
    prune_quarantine(path, QUARANTINE_KEEP)
    if backup_loaded.ok is yes then
        set restored to backup_loaded.history
        set restored.corruptions to record_get(restored, "corruptions", 0) + 1
        give back {ok: yes, history: restored, recovered: yes, fresh: no, backup: backup, backup_used: yes, message: loaded.message}
    end
    set backup_quarantine to quarantine_checkpoint(backup_path)
    if backup_quarantine is not "" then
        set backup to backup_quarantine
    end
    prune_quarantine(backup_path, QUARANTINE_KEEP)
    set recovered to initial_history(capacity)
    set recovered.corruptions to record_get(recovered, "corruptions", 0) + 1
    give back {ok: yes, history: recovered, recovered: yes, fresh: yes, backup: backup, backup_used: no, message: loaded.message}
end
// ---- Single-instance lock -----------------------------------------------
to monotonic_uptime_seconds()
    set mus_read to read_proc_status_budgeted("/proc/uptime", 256, nothing, 256)
    if mus_read.ok is no then
        give back nothing
    end
    set mus_words to split_words(mus_read.text)
    if length(mus_words) < 1 then
        give back nothing
    end
    set mus_value to number_or(mus_words[0], -1)
    if mus_value < 0 then
        give back nothing
    end
    if is_finite_number(mus_value) is no then
        give back nothing
    end
    give back mus_value
end
to lock_payload(pid, session)
    set now to time.now().seconds
    set lp_uptime to monotonic_uptime_seconds()
    set lp_payload to {pid: pid, session: session, started_at: time.format(now, "%Y-%m-%d %H:%M:%S"), started_epoch: now, heartbeat: now, heartbeat_uptime: 0, beats: 0, app: SYSMON_NAME, version: SYSMON_VERSION}
    if is_finite_number(lp_uptime) then
        set lp_payload.heartbeat_uptime to lp_uptime
    end
    give back lp_payload
end
to process_starttime_for(root, pid)
    set psf_process to read_process_from(root, pid)
    if psf_process is nothing then
        give back nothing
    end
    set psf_start to record_get(psf_process, "starttime", nothing)
    if is_nonnegative_integer(psf_start) is no then
        give back nothing
    end
    give back psf_start
end
to lock_valid(owner)
    if not is_record(owner) then
        give back no
    end
    set owner_pid to record_get(owner, "pid", nothing)
    if is_nonnegative_integer(owner_pid) is no then
        give back no
    end
    if owner_pid <= 0 or owner_pid > 4294967295 then
        give back no
    end
    set owner_session to record_get(owner, "session", nothing)
    if not is_text(owner_session) then
        give back no
    end
    if text.trim(owner_session) is "" then
        give back no
    end
    if text_within_byte_limit(owner_session, 512) is no then
        give back no
    end
    set owner_app to record_get(owner, "app", SYSMON_NAME)
    if not is_text(owner_app) then
        give back no
    end
    if owner_app is not "" and owner_app is not SYSMON_NAME then
        give back no
    end
    set owner_version to record_get(owner, "version", "")
    if not is_text(owner_version) then
        give back no
    end
    set owner_beats to record_get(owner, "beats", 0)
    if is_nonnegative_integer(owner_beats) is no then
        give back no
    end
    set owner_heartbeat to record_get(owner, "heartbeat", 0)
    if is_finite_number(owner_heartbeat) is no then
        give back no
    end
    if owner_heartbeat < 0 then
        give back no
    end
    set owner_heartbeat_uptime to record_get(owner, "heartbeat_uptime", nothing)
    if owner_heartbeat_uptime is not nothing then
        if is_finite_number(owner_heartbeat_uptime) is no then
            give back no
        end
    end
    set owner_proc_root to record_get(owner, "proc_root", nothing)
    if owner_proc_root is not nothing then
        if not is_text(owner_proc_root) then
            give back no
        end
        if text.trim(owner_proc_root) is "" or text_within_byte_limit(owner_proc_root, MAX_PATH_LENGTH) is no then
            give back no
        end
    end
    set owner_started to record_get(owner, "started_epoch", nothing)
    if owner_started is not nothing then
        if is_nonnegative_integer(owner_started) is no then
            give back no
        end
    end
    set owner_starttime to record_get(owner, "starttime", nothing)
    if owner_starttime is not nothing then
        if is_nonnegative_integer(owner_starttime) is no then
            give back no
        end
    end
    give back yes
end
to json_nesting_bounded(value, max_depth)
    if not is_text(value) then
        give back no
    end
    if is_finite_number(max_depth) is no then
        give back no
    end
    set jnb_limit to math.floor(max_depth)
    if jnb_limit < 0 then
        give back no
    end
    set jnb_bytes to []
    try
        set jnb_bytes to bytes.from_text(value)
    catch error
        give back no
    end
    if length(jnb_bytes) > 900000 then
        // Keep the linear pre-parse scan below the interpreter's per-loop
        // iteration ceiling; authenticated state bodies are separately size
        // bounded and untrusted lock payloads are capped at MAX_LOCK_TEXT.
        give back no
    end
    set jnb_depth to 0
    set jnb_in_string to no
    set jnb_escaped to no
    for each jnb_byte in jnb_bytes
        if jnb_in_string is yes then
            if jnb_escaped is yes then
                set jnb_escaped to no
            else if jnb_byte is 92 then
                set jnb_escaped to yes
            else if jnb_byte is 34 then
                set jnb_in_string to no
            end
        else
            if jnb_byte is 34 then
                set jnb_in_string to yes
            else if jnb_byte is 123 or jnb_byte is 91 then
                set jnb_depth to jnb_depth + 1
                if jnb_depth > jnb_limit then
                    give back no
                end
            else if jnb_byte is 125 or jnb_byte is 93 then
                set jnb_depth to jnb_depth - 1
                if jnb_depth < 0 then
                    give back no
                end
            end
        end
    end
    if jnb_in_string is yes then
        give back no
    end
    if jnb_depth is not 0 then
        give back no
    end
    give back yes
end
to read_lock(path)
    set read to read_text_status(path)
    if read.ok is no then
        give back {ok: no, owner: nothing, message: read.message}
    end
    set rl_text to text.trim(read.text)
    if text_within_byte_limit(rl_text, MAX_LOCK_TEXT) is no then
        give back {ok: no, owner: nothing, message: "lock payload is too large"}
    end
    if json_nesting_bounded(rl_text, MAX_LOCK_JSON_DEPTH) is no then
        give back {ok: no, owner: nothing, message: "lock payload is too deeply nested"}
    end
    set owner to nothing
    try
        set owner to json.parse(rl_text)
    catch error
        give back {ok: no, owner: nothing, message: "lock is not valid JSON"}
    end
    if not is_record(owner) then
        give back {ok: no, owner: nothing, message: "lock payload is not an object"}
    end
    if lock_valid(owner) is no then
        give back {ok: no, owner: nothing, message: "lock payload is invalid"}
    end
    give back {ok: yes, owner: owner, message: ""}
end
to pid_alive(pid, root)
    set number to number_or(pid, 0)
    if number <= 0 then
        give back no
    end
    if pid_text_valid(number) is no then
        give back no
    end
    give back files.exists(proc_file(root, to_text(number)))
end
to lock_owner_alive(owner, root)
    set loa_pid to number_or(record_get(owner, "pid", 0), 0)
    if loa_pid <= 0 then
        give back no
    end
    if pid_alive(loa_pid, root) is no then
        give back no
    end
    set loa_starttime to record_get(owner, "starttime", nothing)
    if loa_starttime is nothing then
        // Legacy/identity-less lock records cannot prove they still belong to
        // the live PID. Treat them as stale/reclaimable rather than letting a
        // crafted live PID block startup forever.
        give back no
    end
    set loa_live_start to process_starttime_for(root, loa_pid)
    if loa_live_start is nothing then
        give back no
    end
    give back loa_live_start is loa_starttime
end
to lock_owner_stale(owner, root, max_age)
    if lock_owner_alive(owner, root) is no then
        give back yes
    end
    set age_limit to number_or(max_age, 0)
    if age_limit <= 0 then
        give back no
    end
    // Prefer monotonic uptime for modern locks that carry a verified process
    // identity (starttime + proc_root) so an NTP/manual wall-clock jump cannot
    // make every live lock look stale. Legacy/lock_payload-only records fall
    // back to the wall-clock heartbeat for compatibility.
    set heartbeat_uptime to record_get(owner, "heartbeat_uptime", nothing)
    set stale_has_identity to no
    if record_get(owner, "starttime", nothing) is not nothing then
        set stale_owner_root to record_get(owner, "proc_root", nothing)
        if is_text(stale_owner_root) and text.trim(stale_owner_root) is not "" then
            set stale_has_identity to yes
        end
    end
    if stale_has_identity is yes and is_finite_number(heartbeat_uptime) then
        if heartbeat_uptime >= 0 then
            set now_uptime to monotonic_uptime_seconds()
            if is_finite_number(now_uptime) then
                set mono_age to now_uptime - heartbeat_uptime
                if mono_age < 0 then
                    give back no
                end
                give back mono_age > age_limit
            end
        end
    end
    set heartbeat to record_get(owner, "heartbeat", nothing)
    if is_finite_number(heartbeat) is no then
        give back no
    end
    if heartbeat < 0 then
        give back no
    end
    set age to time.now().seconds - heartbeat
    if age < 0 then
        give back no
    end
    give back age > age_limit
end
to lock_stale(path, root)
    set current to read_lock(path)
    if current.ok is no then
        give back yes
    end
    give back lock_owner_stale(current.owner, root, 0)
end
to lock_stale_aged(path, root, max_age)
    set current to read_lock(path)
    if current.ok is no then
        give back yes
    end
    give back lock_owner_stale(current.owner, root, max_age)
end
to lock_owner_same(left, right)
    if not is_record(left) or not is_record(right) then
        give back no
    end
    for each los_field in ["pid", "session", "starttime", "started_epoch", "heartbeat", "heartbeat_uptime", "beats", "proc_root"]
        if record_get(left, los_field, nothing) is not record_get(right, los_field, nothing) then
            give back no
        end
    end
    give back yes
end
to lock_guard_stale(guard_path)
    set lgs_info to path_refuses_symlink(guard_path)
    if lgs_info.ok is no or lgs_info.exists is no or lgs_info.symlink is yes then
        give back no
    end
    set lgs_read to read_text_limited(guard_path, 256, "lock guard")
    if lgs_read.ok is no then
        give back no
    end
    set lgs_text to text.trim(lgs_read.text)
    if text.starts_with(lgs_text, "{") is no then
        // Legacy marker-only guards are honored (fail closed) because they
        // carry no age metadata.
        give back no
    end
    if json_nesting_bounded(lgs_text, MAX_LOCK_JSON_DEPTH) is no then
        give back no
    end
    set lgs_obj to nothing
    try
        set lgs_obj to json.parse(lgs_text)
    catch error
        set lgs_obj to nothing
    end
    if not is_record(lgs_obj) then
        give back no
    end
    if record_get(lgs_obj, "guard", "") is not "sysmon-lock-guard" then
        give back no
    end
    set lgs_epoch to record_get(lgs_obj, "epoch", nothing)
    if is_finite_number(lgs_epoch) is no then
        give back no
    end
    set lgs_age to time.now().seconds - lgs_epoch
    if lgs_age < 0 then
        give back no
    end
    give back lgs_age > MAX_LOCK_GUARD_AGE
end
to lock_guard_create(path)
    set lgc_guard to path + ".reclaim"
    set lgc_check to path_refuses_symlink(lgc_guard)
    if lgc_check.ok is no then
        give back {ok: no, guard: lgc_guard, message: lgc_check.message}
    end
    if lgc_check.exists is yes and lock_guard_stale(lgc_guard) is yes then
        remove_file_quiet(lgc_guard)
    end
    set lgc_content to json.stringify({guard: "sysmon-lock-guard", epoch: time.now().seconds}) + "\n"
    set lgc_created to no
    try
        if files.create_exclusive(lgc_guard, lgc_content, PRIVATE_FILE_MODE) is yes then
            set lgc_created to yes
        end
    catch error
        set lgc_created to no
    end
    if lgc_created is no then
        give back {ok: no, guard: lgc_guard, message: "lock is being reclaimed or released"}
    end
    give back {ok: yes, guard: lgc_guard, message: ""}
end
to lock_guard_present(path)
    set lgp_guard to path + ".reclaim"
    set lgp_check to path_refuses_symlink(lgp_guard)
    if lgp_check.ok is no then
        give back yes
    end
    if lgp_check.exists is no then
        give back no
    end
    if lock_guard_stale(lgp_guard) is yes then
        remove_file_quiet(lgp_guard)
        set lgp_recheck to path_refuses_symlink(lgp_guard)
        if lgp_recheck.ok is no then
            give back yes
        end
        give back lgp_recheck.exists
    end
    give back yes
end
to reclaim_lock_to_quarantine(path, root, max_age)
    set rlq_guard to lock_guard_create(path)
    if rlq_guard.ok is no then
        give back {ok: no, path: "", message: rlq_guard.message}
    end
    set rlq_current to read_lock(path)
    if rlq_current.ok is yes then
        if lock_owner_stale(rlq_current.owner, root, max_age) is no then
            remove_file_quiet(rlq_guard.guard)
            give back {ok: no, path: "", message: "lock changed during stale reclamation"}
        end
    end
    set rlq_target to unique_temp_path(path, "reclaim")
    if rlq_target is "" then
        remove_file_quiet(rlq_guard.guard)
        give back {ok: no, path: "", message: "cannot choose a lock reclaim path for " + path}
    end
    try
        files.rename(path, rlq_target)
    catch error of Error problem
        remove_file_quiet(rlq_guard.guard)
        give back {ok: no, path: "", message: "cannot replace stale lock " + path + ": " + problem.message}
    end
    remove_file_quiet(rlq_guard.guard)
    give back {ok: yes, path: rlq_target, message: ""}
end
to acquire_lock_internal(path, pid, session, root, max_age)
    set ali_path_check to path_text_valid(path, "lock")
    if ali_path_check.ok is no then
        give back {ok: no, acquired: no, stale: no, owner: nothing, message: ali_path_check.message}
    end
    if not is_text(session) or text.trim(session) is "" or text_within_byte_limit(session, 512) is no then
        give back {ok: no, acquired: no, stale: no, owner: nothing, message: "lock session token is missing or invalid"}
    end
    set path to ali_path_check.path
    set ali_path_info to path_refuses_symlink(path)
    if ali_path_info.ok is no then
        give back {ok: no, acquired: no, stale: no, owner: nothing, message: ali_path_info.message}
    end
    if lock_guard_present(path) is yes then
        give back {ok: no, acquired: no, stale: no, owner: nothing, message: "lock is being reclaimed or released"}
    end
    set ali_starttime to process_starttime_for(root, pid)
    set ali_stale to no
    if files.exists(path) is yes then
        set ali_current to read_lock(path)
        if ali_current.ok is yes then
            set ali_owner_pid to number_or(record_get(ali_current.owner, "pid", 0), 0)
            set ali_owner_starttime to record_get(ali_current.owner, "starttime", nothing)
            if ali_owner_pid > 0 and ali_owner_pid is not pid then
                set ali_reclaim to no
                if lock_owner_alive(ali_current.owner, root) is no then
                    set ali_reclaim to yes
                else if number_or(max_age, 0) > 0 then
                    set ali_reclaim to lock_owner_stale(ali_current.owner, root, max_age)
                end
                if ali_reclaim is no then
                    give back {ok: no, acquired: no, stale: no, owner: ali_current.owner, message: "another sysmon is already running (pid " + to_text(ali_owner_pid) + ")"}
                end
                set ali_stale to yes
            else if ali_owner_pid is not pid then
                set ali_stale to yes
            else
                // Same-PID lock: only block when it records the exact same
                // process starttime. Legacy locks without a starttime, or a
                // reused PID with a different starttime, are reclaimable.
                if ali_owner_starttime is nothing then
                    set ali_stale to yes
                else if ali_starttime is nothing then
                    set ali_stale to yes
                else if ali_owner_starttime is not ali_starttime then
                    set ali_stale to yes
                end
            end
        else
            set ali_stale to yes
        end
    end
    set ali_payload to lock_payload(pid, session)
    set ali_payload.proc_root to proc_root_path(root)
    if ali_starttime is not nothing then
        set ali_payload.starttime to ali_starttime
    end
    set ali_payload_text to json.stringify(ali_payload) + "\n"
    set ali_quarantine to ""
    if files.exists(path) is yes then
        if ali_stale is no then
            give back {ok: no, acquired: no, stale: no, owner: ali_payload, message: "lock path already exists: " + path}
        end
        set ali_reclaimed to reclaim_lock_to_quarantine(path, root, max_age)
        if ali_reclaimed.ok is no then
            give back {ok: no, acquired: no, stale: yes, owner: ali_payload, message: ali_reclaimed.message}
        end
        set ali_quarantine to ali_reclaimed.path
    end
    set ali_created to no
    try
        if files.create_exclusive(path, ali_payload_text, PRIVATE_FILE_MODE) is yes then
            set ali_created to yes
        end
    catch error
        set ali_created to no
    end
    if ali_created is no then
        if ali_quarantine is not "" then
            if files.exists(path) is no then
                try
                    files.rename(ali_quarantine, path)
                    set ali_quarantine to ""
                catch error
                    set ali_quarantine to ali_quarantine
                end
            end
            remove_file_quiet(ali_quarantine)
        end
        set ali_reread to read_lock(path)
        if ali_reread.ok is yes then
            set ali_reread_pid to number_or(record_get(ali_reread.owner, "pid", 0), 0)
            if ali_reread_pid > 0 then
                give back {ok: no, acquired: no, stale: ali_stale, owner: ali_reread.owner, message: "another sysmon is already running (pid " + to_text(ali_reread_pid) + ")"}
            end
        end
        if files.exists(path) is yes then
            give back {ok: no, acquired: no, stale: ali_stale, owner: ali_payload, message: "lock already exists: " + path}
        end
        give back {ok: no, acquired: no, stale: ali_stale, owner: ali_payload, message: "cannot write lock " + path}
    end
    if ali_quarantine is not "" then
        remove_file_quiet(ali_quarantine)
    end
    set ali_verify to read_lock(path)
    if ali_verify.ok is no then
        set ali_verify_info to path_refuses_symlink(path)
        if ali_verify_info.ok is yes and ali_verify_info.exists is yes and ali_verify_info.symlink is no then
            remove_file_quiet(path)
        end
        give back {ok: no, acquired: no, stale: ali_stale, owner: ali_payload, message: "cannot verify lock " + path + ": " + ali_verify.message}
    end
    set ali_verify_pid to number_or(record_get(ali_verify.owner, "pid", 0), 0)
    set ali_verify_session to to_text(record_get(ali_verify.owner, "session", ""))
    if ali_verify_pid is not pid or ali_verify_session is not session then
        give back {ok: no, acquired: no, stale: ali_stale, owner: ali_verify.owner, message: "lock ownership verification failed for " + path}
    end
    give back {ok: yes, acquired: yes, stale: ali_stale, owner: ali_verify.owner, message: ""}
end
to acquire_lock(path, pid, session, root)
    give back acquire_lock_internal(path, pid, session, root, 0)
end
to acquire_lock_aged(path, pid, session, root, max_age)
    give back acquire_lock_internal(path, pid, session, root, max_age)
end
to release_lock_owned(path, pid, session, require_session)
    set rlo_path_check to path_text_valid(path, "lock")
    if rlo_path_check.ok is no then
        give back {ok: no, released: no, message: rlo_path_check.message}
    end
    set path to rlo_path_check.path
    set rlo_path_info to path_refuses_symlink(path)
    if rlo_path_info.ok is no then
        give back {ok: no, released: no, message: rlo_path_info.message}
    end
    if files.exists(path) is no then
        give back {ok: yes, released: no, message: ""}
    end
    set rlo_guard to lock_guard_create(path)
    if rlo_guard.ok is no then
        give back {ok: no, released: no, message: rlo_guard.message}
    end
    set rlo_current to read_lock(path)
    if rlo_current.ok is no then
        remove_file_quiet(rlo_guard.guard)
        give back {ok: no, released: no, message: "lock is not valid: " + rlo_current.message}
    end
    set rlo_owner_pid to number_or(record_get(rlo_current.owner, "pid", 0), 0)
    set rlo_owner_session to to_text(record_get(rlo_current.owner, "session", ""))
    if rlo_owner_pid is not pid then
        remove_file_quiet(rlo_guard.guard)
        give back {ok: no, released: no, message: "lock is owned by pid " + to_text(rlo_owner_pid)}
    end
    // Always require session verification, even for the legacy wrapper: a
    // bare numeric PID is not proof of ownership after PID reuse.
    if not is_text(session) or text.trim(session) is "" then
        remove_file_quiet(rlo_guard.guard)
        give back {ok: no, released: no, message: "lock release requires session verification"}
    end
    if rlo_owner_session is not session then
        remove_file_quiet(rlo_guard.guard)
        give back {ok: no, released: no, message: "lock is owned by another session"}
    end
    set rlo_owner_starttime to record_get(rlo_current.owner, "starttime", nothing)
    if rlo_owner_starttime is not nothing then
        set rlo_owner_root to record_get(rlo_current.owner, "proc_root", "/proc")
        if not is_text(rlo_owner_root) or text.trim(rlo_owner_root) is "" then
            remove_file_quiet(rlo_guard.guard)
            give back {ok: no, released: no, message: "lock owner starttime cannot be verified"}
        end
        set rlo_live_starttime to process_starttime_for(rlo_owner_root, rlo_owner_pid)
        if rlo_live_starttime is nothing or rlo_live_starttime is not rlo_owner_starttime then
            remove_file_quiet(rlo_guard.guard)
            give back {ok: no, released: no, message: "lock owner starttime does not match"}
        end
    end
    set rlo_tomb to unique_temp_path(path, "release")
    if rlo_tomb is "" then
        remove_file_quiet(rlo_guard.guard)
        give back {ok: no, released: no, message: "cannot choose a lock release path for " + path}
    end
    try
        files.rename(path, rlo_tomb)
    catch error of Error problem
        remove_file_quiet(rlo_guard.guard)
        give back {ok: no, released: no, message: "cannot remove lock " + path + ": " + problem.message}
    end
    set rlo_moved to read_lock(rlo_tomb)
    if rlo_moved.ok is no or lock_owner_same(rlo_current.owner, rlo_moved.owner) is no then
        if files.exists(path) is no then
            try
                files.rename(rlo_tomb, path)
            catch error
                remove_file_quiet(rlo_tomb)
            end
        else
            remove_file_quiet(rlo_tomb)
        end
        remove_file_quiet(rlo_guard.guard)
        give back {ok: no, released: no, message: "lock changed during release"}
    end
    try
        files.delete(rlo_tomb)
    catch error of Error problem
        remove_file_quiet(rlo_guard.guard)
        give back {ok: no, released: no, message: "cannot remove lock " + path + ": " + problem.message}
    end
    remove_file_quiet(rlo_guard.guard)
    give back {ok: yes, released: yes, message: ""}
end
to release_lock(path, pid, session)
    // Compatibility wrapper: never extract the session from the lock file.
    // Callers must present the owning session so a bare PID cannot release a
    // live lock after PID reuse or lock-file disclosure.
    set rl_result to release_lock_owned(path, pid, session, yes)
    give back {ok: rl_result.ok, message: rl_result.message}
end
to release_lock_session(path, pid, session)
    give back release_lock_owned(path, pid, session, yes)
end
to heartbeat_lock(path, pid, session)
    set hb_path_check to path_text_valid(path, "lock")
    if hb_path_check.ok is no then
        give back {ok: no, updated: no, owner: nothing, beats: 0, message: hb_path_check.message}
    end
    set path to hb_path_check.path
    set hb_path_info to path_refuses_symlink(path)
    if hb_path_info.ok is no then
        give back {ok: no, updated: no, owner: nothing, beats: 0, message: hb_path_info.message}
    end
    // Hold the reclaim/release guard across the recheck and rename so a
    // concurrent reclaim cannot replace the lock between verification and
    // atomic rename.
    set hb_guard to lock_guard_create(path)
    if hb_guard.ok is no then
        give back {ok: no, updated: no, owner: nothing, beats: 0, message: "lock is being reclaimed or released"}
    end
    if files.exists(path) is no then
        remove_file_quiet(hb_guard.guard)
        give back {ok: no, updated: no, owner: nothing, beats: 0, message: "lock not found: " + path}
    end
    set current to read_lock(path)
    if current.ok is no then
        remove_file_quiet(hb_guard.guard)
        give back {ok: no, updated: no, owner: nothing, beats: 0, message: "lock is not valid: " + current.message}
    end
    set owner_pid to number_or(record_get(current.owner, "pid", 0), 0)
    set owner_session to to_text(record_get(current.owner, "session", ""))
    if owner_pid is not pid or owner_session is not session then
        remove_file_quiet(hb_guard.guard)
        give back {ok: no, updated: no, owner: current.owner, beats: 0, message: "lock is owned by another session"}
    end
    set beats to number_or(record_get(current.owner, "beats", 0), 0) + 1
    set updated to current.owner
    set hb_now to time.now().seconds
    set hb_previous to number_or(record_get(current.owner, "heartbeat", 0), 0)
    if hb_now < hb_previous then
        set hb_now to hb_previous
    end
    set updated.heartbeat to hb_now
    set hb_uptime_now to monotonic_uptime_seconds()
    set hb_uptime_prev to number_or(record_get(current.owner, "heartbeat_uptime", 0), 0)
    if is_finite_number(hb_uptime_now) then
        if hb_uptime_now < hb_uptime_prev then
            set hb_uptime_now to hb_uptime_prev
        end
        set updated.heartbeat_uptime to hb_uptime_now
    else if hb_uptime_prev > 0 then
        set updated.heartbeat_uptime to hb_uptime_prev
    end
    set updated.updated_at to time.format(hb_now, "%Y-%m-%d %H:%M:%S")
    set updated.beats to beats
    set hb_stage to stage_exclusive_file(path, json.stringify(updated) + "\n", "lock")
    if hb_stage.ok is no then
        remove_file_quiet(hb_guard.guard)
        give back {ok: no, updated: no, owner: current.owner, beats: number_or(record_get(current.owner, "beats", 0), 0), message: "cannot choose a lock temporary path for " + path + ": " + hb_stage.message}
    end
    set hb_recheck to read_lock(path)
    set hb_recheck_ok to hb_recheck.ok
    set hb_recheck_pid to number_or(record_get(hb_recheck.owner, "pid", 0), 0)
    set hb_recheck_session to to_text(record_get(hb_recheck.owner, "session", ""))
    if hb_recheck_ok is no then
        remove_file_quiet(hb_stage.path)
        remove_file_quiet(hb_guard.guard)
        give back {ok: no, updated: no, owner: current.owner, beats: number_or(record_get(current.owner, "beats", 0), 0), message: "lock is owned by another session"}
    end
    if hb_recheck_pid is not pid then
        remove_file_quiet(hb_stage.path)
        remove_file_quiet(hb_guard.guard)
        give back {ok: no, updated: no, owner: current.owner, beats: number_or(record_get(current.owner, "beats", 0), 0), message: "lock is owned by another session"}
    end
    if hb_recheck_session is not session then
        remove_file_quiet(hb_stage.path)
        remove_file_quiet(hb_guard.guard)
        give back {ok: no, updated: no, owner: current.owner, beats: number_or(record_get(current.owner, "beats", 0), 0), message: "lock is owned by another session"}
    end
    set hb_target_check to path_refuses_symlink(path)
    if hb_target_check.ok is no then
        remove_file_quiet(hb_stage.path)
        remove_file_quiet(hb_guard.guard)
        give back {ok: no, updated: no, owner: current.owner, beats: number_or(record_get(current.owner, "beats", 0), 0), message: hb_target_check.message}
    end
    try
        files.rename(hb_stage.path, path)
    catch error of Error problem
        remove_file_quiet(hb_stage.path)
        remove_file_quiet(hb_guard.guard)
        give back {ok: no, updated: no, owner: current.owner, beats: number_or(record_get(current.owner, "beats", 0), 0), message: "cannot update lock " + path + ": " + problem.message}
    end
    set hb_verify to read_lock(path)
    set hb_verify_ok to hb_verify.ok
    set hb_verify_pid to number_or(record_get(hb_verify.owner, "pid", 0), 0)
    set hb_verify_session to to_text(record_get(hb_verify.owner, "session", ""))
    remove_file_quiet(hb_guard.guard)
    if hb_verify_ok is no then
        give back {ok: no, updated: no, owner: current.owner, beats: number_or(record_get(current.owner, "beats", 0), 0), message: "lock ownership changed during update"}
    end
    if hb_verify_pid is not pid then
        give back {ok: no, updated: no, owner: current.owner, beats: number_or(record_get(current.owner, "beats", 0), 0), message: "lock ownership changed during update"}
    end
    if hb_verify_session is not session then
        give back {ok: no, updated: no, owner: current.owner, beats: number_or(record_get(current.owner, "beats", 0), 0), message: "lock ownership changed during update"}
    end
    give back {ok: yes, updated: yes, owner: updated, beats: beats, message: ""}
end
to default_lock_path(history_path)
    if not is_text(history_path) then
        give back ""
    end
    if text.trim(history_path) is "" then
        give back ""
    end
    give back history_path + DEFAULT_LOCK_SUFFIX
end
to new_session(pid)
    set ns_token to secure_random_hex("session")
    if ns_token is "" then
        // Fail closed when the kernel CSPRNG is unavailable; callers treat a
        // blank session as an acquisition failure instead of using a
        // predictable pid/timestamp token.
        give back ""
    end
    give back to_text(pid) + "-" + ns_token
end
// ---- Formatting ----------------------------------------------------------
to format_decimal(value, places)
    set fd_value to number_or(value, 0)
    set fd_places to clamp(math.floor(number_or(places, 0)), 0, MAX_DECIMAL_PLACES)
    set factor to 1
    set fd_index to 0
    while fd_index < fd_places
        set factor to factor * 10
        set fd_index to fd_index + 1
    end
    give back to_text(math.round(fd_value * factor) / factor)
end
to format_size(kilobytes)
    set fs_kb to number_or(kilobytes, 0)
    if fs_kb < 0 then
        set fs_kb to 0
    end
    if fs_kb >= 1048576 then
        give back format_decimal(fs_kb / 1048576, 1) + " GB"
    end
    if fs_kb >= 1024 then
        give back format_decimal(fs_kb / 1024, 1) + " MB"
    end
    give back to_text(fs_kb) + " kB"
end
to bar(percent, width)
    set bar_width to clamp(math.floor(number_or(width, 0)), 0, MAX_DISPLAY_WIDTH)
    if bar_width <= 0 then
        give back ""
    end
    set bar_percent to clamp(number_or(percent, 0), 0, 100)
    set filled to math.floor(bar_percent / 100 * bar_width)
    set result to ""
    set bar_column to 1
    while bar_column <= bar_width
        if bar_column <= filled then
            set result to result + "="
        else
            set result to result + "-"
        end
        set bar_column to bar_column + 1
    end
    give back result
end
to clavp_fit_width(width)
    set cfw_width to math.floor(width)
    if cfw_width > MAX_DISPLAY_WIDTH * 4 then
        set cfw_width to MAX_DISPLAY_WIDTH * 4
    end
    give back cfw_width
end
to fit(value, width)
    if is_finite_number(width) is no then
        give back ""
    end
    set fit_width to clavp_fit_width(width)
    if fit_width <= 0 then
        give back ""
    end
    set fit_text to sanitize_display(value, 0)
    set fit_short to slice_display_width(fit_text, fit_width)
    set fit_used to text_display_width(fit_short)
    if fit_used < fit_width then
        give back fit_short + repeat_space(fit_width - fit_used)
    end
    give back fit_short
end
to fit_right(value, width)
    if is_finite_number(width) is no then
        give back ""
    end
    set fr_width to clavp_fit_width(width)
    if fr_width <= 0 then
        give back ""
    end
    set fr_text to sanitize_display(value, 0)
    set fr_short to slice_display_width(fr_text, fr_width)
    set fr_used to text_display_width(fr_short)
    if fr_used < fr_width then
        give back repeat_space(fr_width - fr_used) + fr_short
    end
    give back fr_short
end
// ---- Navigation state ----------------------------------------------------
to initial_state(page_size)
    give back {selected: 0, offset: 0, page_size: page_size, sort_field: "cpu", sort_desc: yes, show_help: no, message: "", running: yes}
end
to keep_visible(state, count)
    if not is_record(state) then
        give back state
    end
    set kv_count to clamp(math.floor(number_or(count, 0)), 0, MAX_PROCESS_LIMIT)
    set kv_page to clamp(math.floor(number_or(record_get(state, "page_size", DEFAULT_PAGE_SIZE), DEFAULT_PAGE_SIZE)), 1, MAX_PAGE_SIZE)
    set state.page_size to kv_page
    if kv_count <= 0 then
        set state.selected to 0
        set state.offset to 0
        give back state
    end
    set kv_selected to math.floor(number_or(record_get(state, "selected", 0), 0))
    set state.selected to clamp(kv_selected, 0, kv_count - 1)
    set kv_offset to math.floor(number_or(record_get(state, "offset", 0), 0))
    set state.offset to kv_offset
    if state.selected < state.offset then
        set state.offset to state.selected
    end
    if state.selected >= state.offset + state.page_size then
        set state.offset to state.selected - state.page_size + 1
    end
    set state.offset to clamp(state.offset, 0, larger(0, kv_count - state.page_size))
    give back state
end
to cycle_sort(field)
    if field is "cpu" then
        give back {field: "mem", desc: yes}
    else if field is "mem" then
        give back {field: "pid", desc: no}
    else if field is "pid" then
        give back {field: "name", desc: no}
    end
    give back {field: "cpu", desc: yes}
end
to apply_key(state, key, count)
    set aky_command to text.lowercase(text.trim(key))
    if aky_command is "q" or aky_command is "quit" or aky_command is "exit" or aky_command is "" then
        set state.running to no
        give back state
    end
    if aky_command is "j" or aky_command is "down" then
        set state.selected to state.selected + 1
        set state.message to ""
    else if aky_command is "k" or aky_command is "up" then
        set state.selected to state.selected - 1
        set state.message to ""
    else if aky_command is "home" or aky_command is "g" then
        set state.selected to 0
        set state.message to ""
    else if aky_command is "end" then
        set state.selected to count - 1
        set state.message to ""
    else if aky_command is "next" or aky_command is "pagedown" or aky_command is "pgdn" then
        set state.selected to state.selected + state.page_size
        set state.message to ""
    else if aky_command is "prev" or aky_command is "pageup" or aky_command is "pgup" then
        set state.selected to state.selected - state.page_size
        set state.message to ""
    else if aky_command is "s" or aky_command is "sort" then
        set aky_order to cycle_sort(state.sort_field)
        set state.sort_field to aky_order.field
        set state.sort_desc to aky_order.desc
        set state.selected to 0
        set state.offset to 0
        set state.message to "Sorted by " + aky_order.field
    else if aky_command is "h" or aky_command is "?" then
        if state.show_help is yes then
            set state.show_help to no
        else
            set state.show_help to yes
        end
        set state.message to ""
    else if aky_command is "c" or aky_command is "clear" then
        set state.message to ""
    else if aky_command is "r" or aky_command is "refresh" then
        set state.message to "Refreshed"
    else
        set state.message to "Unknown key: " + aky_command
    end
    give back keep_visible(state, count)
end
to sort_key_for(field)
    set skf_value to text.lowercase(text.trim(to_text(field)))
    if skf_value is "mem" or skf_value is "memory" or skf_value is "rss" then
        give back "mem_percent"
    end
    if skf_value is "command" then
        give back "name"
    end
    give back skf_value
end
to sort_processes(processes, field, descending)
    if not is_list(processes) then
        give back []
    end
    set ordered to processes
    try
        set ordered to sort(processes, sort_key_for(field))
    catch error
        try
            set ordered to sort(processes)
        catch inner_error
            set ordered to processes
        end
    end
    if descending then
        set ordered to reverse(ordered)
    end
    give back ordered
end
to process_matches_filter(process, pattern)
    set pmf_name to text.lowercase(to_text(record_get(process, "name", "")))
    set pmf_command to text.lowercase(to_text(record_get(process, "command", "")))
    set pmf_pid to to_text(number_or(record_get(process, "pid", 0), 0))
    if text.contains(pmf_name, pattern) then
        give back yes
    end
    if text.contains(pmf_command, pattern) then
        give back yes
    end
    give back pmf_pid is pattern
end
to filter_processes(processes, pattern)
    if not is_list(processes) then
        give back []
    end
    set fp_pattern to text.lowercase(text.trim(to_text(pattern)))
    if fp_pattern is "" then
        give back processes
    end
    set fp_out to []
    for each fp_process in processes
        if process_matches_filter(fp_process, fp_pattern) is yes then
            set fp_out to push(fp_out, fp_process)
        end
    end
    give back fp_out
end
to state_matches(state_value, spec)
    set wanted to text.uppercase(text.trim(to_text(spec)))
    if wanted is "" then
        give back yes
    end
    set state_text to text.uppercase(text.trim(to_text(state_value)))
    if state_text is "" then
        set state_text to "?"
    end
    for each part in text.split(wanted, ",")
        set token to text.trim(part)
        if token is not "" then
            if state_text is token then
                give back yes
            end
        end
    end
    give back no
end
to uid_matches(process, uid_filter)
    set wanted to number_or(uid_filter, -1)
    if wanted < 0 then
        give back yes
    end
    set actual to number_or(record_get(process, "uid", -1), -1)
    give back actual is math.floor(wanted)
end
to filter_processes_advanced(processes, pattern, state_filter, uid_filter)
    if not is_list(processes) then
        give back []
    end
    set advanced_pattern to text.lowercase(text.trim(to_text(pattern)))
    set advanced_state to text.trim(to_text(state_filter))
    set advanced_uid to number_or(uid_filter, -1)
    if advanced_uid < 0 then
        set advanced_uid to -1
    else
        set advanced_uid to math.floor(advanced_uid)
    end
    if advanced_pattern is "" and advanced_state is "" and advanced_uid < 0 then
        give back processes
    end
    set advanced_out to []
    for each candidate in processes
        set pattern_ok to yes
        if advanced_pattern is not "" then
            set pattern_ok to process_matches_filter(candidate, advanced_pattern)
        end
        if pattern_ok is yes and state_matches(record_get(candidate, "state", ""), advanced_state) is yes then
            if uid_matches(candidate, advanced_uid) is yes then
                set advanced_out to push(advanced_out, candidate)
            end
        end
    end
    give back advanced_out
end
to exclude_processes(processes, pattern)
    if not is_list(processes) then
        give back []
    end
    set ex_pattern to text.lowercase(text.trim(to_text(pattern)))
    if ex_pattern is "" then
        give back processes
    end
    set ex_out to []
    for each ex_process in processes
        if process_matches_filter(ex_process, ex_pattern) is no then
            set ex_out to push(ex_out, ex_process)
        end
    end
    give back ex_out
end
to limit_processes(processes, limit)
    if not is_list(processes) then
        give back []
    end
    set lp_limit to larger(0, math.floor(number_or(limit, 0)))
    if lp_limit is 0 then
        give back processes
    end
    set lp_out to []
    set lp_index to 0
    while lp_index < length(processes) and lp_index < lp_limit
        set lp_out to push(lp_out, processes[lp_index])
        set lp_index to lp_index + 1
    end
    give back lp_out
end
to apply_process_options(view, options)
    set apo_filter_value to record_get(options, "filter", "")
    set apo_filter to ""
    if is_text(apo_filter_value) then
        set apo_filter to text.trim(apo_filter_value)
    end
    set apo_state_value to record_get(options, "state_filter", "")
    set apo_state to ""
    if is_text(apo_state_value) then
        set apo_state to text.trim(apo_state_value)
    end
    set apo_uid to number_or(record_get(options, "uid_filter", -1), -1)
    if apo_uid < 0 then
        set apo_uid to -1
    else
        set apo_uid to math.floor(apo_uid)
    end
    set apo_exclude_value to record_get(options, "exclude", "")
    set apo_exclude to ""
    if is_text(apo_exclude_value) then
        set apo_exclude to text.trim(apo_exclude_value)
    end
    set apo_limit to larger(0, math.floor(number_or(record_get(options, "limit", 0), 0)))
    set apo_has_sort to no
    if record_get(options, "sort_field", nothing) is not nothing or record_get(options, "sort_desc", nothing) is not nothing then
        set apo_has_sort to yes
    end
    if apo_filter is "" and apo_state is "" and apo_uid < 0 and apo_limit is 0 and apo_exclude is "" and apo_has_sort is no then
        give back view
    end
    set apo_processes to record_get(view, "processes", [])
    set apo_filtered to filter_processes_advanced(apo_processes, apo_filter, apo_state, apo_uid)
    set apo_excluded to exclude_processes(apo_filtered, apo_exclude)
    set apo_sorted to sort_processes(apo_excluded, record_get(options, "sort_field", "cpu"), record_get(options, "sort_desc", yes))
    set apo_limited to limit_processes(apo_sorted, apo_limit)
    set view.processes to apo_limited
    set view.filter to apo_filter
    set view.exclude to apo_exclude
    set view.state_filter to apo_state
    set view.uid_filter to apo_uid
    set view.limit to apo_limit
    set view.matched_processes to length(apo_excluded)
    set view.excluded_processes to length(apo_filtered) - length(apo_excluded)
    set view.visible_processes to length(apo_limited)
    give back view
end
// ---- Rendering -----------------------------------------------------------
to process_row(process, selected)
    set marker to " "
    if selected then
        set marker to ">"
    end
    set pr_command to sanitize_display(record_get(process, "command", ""), 40)
    if pr_command is "" then
        set pr_command to sanitize_display(record_get(process, "name", ""), 40)
    end
    set pr_state to sanitize_display(record_get(process, "state", "?"), 2)
    give back marker + " " + fit_right(to_text(number_or(record_get(process, "pid", 0), 0)), 7) + " " + fit_right(format_decimal(number_or(record_get(process, "cpu", 0), 0), 1), 6) + " " + fit_right(format_decimal(number_or(record_get(process, "mem_percent", 0), 0), 1), 6) + " " + fit_right(format_size(number_or(record_get(process, "rss_kb", 0), 0)), 10) + " " + fit(pr_state, 2) + " " + fit(pr_command, 40)
end
to ansi_clear()
    set escape to bytes.text([27])
    give back escape + "[2J" + escape + "[H"
end
to spark_level(value)
    set spark_levels to [".", ":", "-", "=", "+", "*", "#", "@"]
    set spark_level_index to math.floor(clamp(value, 0, 100) / 100 * length(spark_levels))
    give back spark_levels[clamp(spark_level_index, 0, length(spark_levels) - 1)]
end
to sparkline_values(values, width)
    set sp_width to clamp(math.floor(number_or(width, 0)), 0, MAX_DISPLAY_WIDTH)
    if sp_width <= 0 then
        give back ""
    end
    set sp_values to values
    if not is_list(sp_values) then
        set sp_values to []
    end
    set spark_start to larger(0, length(sp_values) - sp_width)
    set spark_out to ""
    set spark_index to spark_start
    while spark_index < length(sp_values)
        set spark_sample to sp_values[spark_index]
        set spark_value to 0
        if is_record(spark_sample) then
            set spark_value to record_get(spark_sample, "value", 0)
        else if is_number(spark_sample) then
            set spark_value to spark_sample
        end
        set spark_out to spark_out + spark_level(number_or(spark_value, 0))
        set spark_index to spark_index + 1
    end
    while length(spark_out) < sp_width
        set spark_out to " " + spark_out
    end
    give back spark_out
end
to history_values(samples, field)
    set hv_values to []
    if not is_list(samples) then
        give back hv_values
    end
    set hv_count to length(samples)
    set hv_start to 0
    if hv_count > MAX_HISTORY_CAPACITY then
        set hv_start to hv_count - MAX_HISTORY_CAPACITY
    end
    set hv_index to hv_start
    while hv_index < hv_count
        set hv_sample to samples[hv_index]
        set hv_values to push(hv_values, {value: record_get(hv_sample, field, 0)})
        set hv_index to hv_index + 1
    end
    give back hv_values
end
to render_screen(view, state)
    set lines to []
    if record_get(state, "color", yes) is yes then
        set lines to push(lines, ansi_clear())
    end
    set rs_time to record_get(view, "time_text", "")
    set rs_total to number_or(record_get(view, "total_processes", 0), 0)
    set rs_cpus to number_or(record_get(view, "cpu_count", 1), 1)
    set rs_cpu_usage to number_or(record_get(view, "cpu_usage", 0), 0)
    set header to "SYSMON  " + sanitize_display(rs_time, 32) + "  " + to_text(rs_total) + " processes  " + to_text(rs_cpus) + " CPUs"
    if record_get(view, "degraded", no) is yes then
        set header to header + "  DEGRADED"
    end
    set lines to push(lines, header)
    set lines to push(lines, "CPU    " + fit_right(format_decimal(rs_cpu_usage, 1) + "%", 6) + "  [" + bar(rs_cpu_usage, 24) + "]")
    set rs_memory to record_get(view, "memory", {})
    set rs_mem_pct to number_or(record_get(rs_memory, "used_percent", 0), 0)
    set rs_mem_used to number_or(record_get(rs_memory, "used", 0), 0)
    set rs_mem_total to number_or(record_get(rs_memory, "total", 0), 0)
    set lines to push(lines, "MEM    " + fit_right(format_decimal(rs_mem_pct, 1) + "%", 6) + "  [" + bar(rs_mem_pct, 24) + "]  " + format_size(rs_mem_used) + " / " + format_size(rs_mem_total))
    set rs_load to record_get(view, "load", {})
    set rs_uptime to record_get(view, "uptime", {})
    set lines to push(lines, "LOAD   " + format_decimal(number_or(record_get(rs_load, "one", 0), 0), 2) + " " + format_decimal(number_or(record_get(rs_load, "five", 0), 0), 2) + " " + format_decimal(number_or(record_get(rs_load, "fifteen", 0), 0), 2) + "   UP " + sanitize_display(record_get(rs_uptime, "text", "0s"), 32))
    set rs_swap_total to number_or(record_get(rs_memory, "swap_total", 0), 0)
    if rs_swap_total > 0 then
        set rs_swap_pct to number_or(record_get(rs_memory, "swap_percent", 0), 0)
        set rs_swap_used to number_or(record_get(rs_memory, "swap_used", 0), 0)
        set lines to push(lines, "SWAP   " + fit_right(format_decimal(rs_swap_pct, 1) + "%", 6) + "  [" + bar(rs_swap_pct, 24) + "]  " + format_size(rs_swap_used) + " / " + format_size(rs_swap_total))
    end
    set history to record_get(view, "history", nothing)
    if is_record(history) then
        set samples to record_get(history, "samples", [])
        if is_list(samples) and length(samples) > 0 then
            set lines to push(lines, "TREND  CPU [" + sparkline_values(history_values(samples, "cpu_usage"), 24) + "]  MEM [" + sparkline_values(history_values(samples, "mem_percent"), 24) + "]")
        end
        set stats to history_summary(history)
        if stats.samples > 0 then
            set lines to push(lines, "STATS  n=" + to_text(stats.samples) + "  CPU " + format_decimal(stats.cpu_min, 1) + "/" + format_decimal(stats.cpu_avg, 1) + "/" + format_decimal(stats.cpu_max, 1) + "  MEM " + format_decimal(stats.mem_min, 1) + "/" + format_decimal(stats.mem_avg, 1) + "/" + format_decimal(stats.mem_max, 1))
        end
    end
    set rs_sort_field to sanitize_display(record_get(state, "sort_field", "cpu"), 24)
    set lines to push(lines, "SORT   " + rs_sort_field + "  (s cycles)")
    set rs_filter to record_get(view, "filter", "")
    if is_text(rs_filter) and rs_filter is not "" then
        set lines to push(lines, "FILTER " + sanitize_display(rs_filter, 40) + "  matched " + to_text(number_or(record_get(view, "matched_processes", 0), 0)) + " of " + to_text(rs_total))
    end
    set rs_exclude to record_get(view, "exclude", "")
    if is_text(rs_exclude) and rs_exclude is not "" then
        set lines to push(lines, "EXCLUDE " + sanitize_display(rs_exclude, 40) + "  hidden " + to_text(number_or(record_get(view, "excluded_processes", 0), 0)))
    end
    set rs_state_filter to record_get(view, "state_filter", "")
    if is_text(rs_state_filter) and rs_state_filter is not "" then
        set lines to push(lines, "STATE  " + sanitize_display(rs_state_filter, 20))
    end
    set rs_uid_filter to number_or(record_get(view, "uid_filter", -1), -1)
    if rs_uid_filter >= 0 then
        set lines to push(lines, "UID    " + to_text(math.floor(rs_uid_filter)))
    end
    set rs_limit to number_or(record_get(view, "limit", 0), 0)
    if rs_limit > 0 then
        set lines to push(lines, "LIMIT  " + to_text(rs_limit) + " rows")
    end
    set errors to record_get(view, "errors", [])
    if is_list(errors) and length(errors) > 0 then
        set lines to push(lines, "WARN   " + to_text(length(errors)) + " collector issue(s): " + sanitize_display(text_at(errors, 0, ""), 120))
    end
    set lines to push(lines, "")
    set lines to push(lines, "  " + fit_right("PID", 7) + " " + fit_right("CPU%", 6) + " " + fit_right("MEM%", 6) + " " + fit_right("RSS", 10) + " " + fit("S", 2) + " COMMAND")
    set rs_processes to record_get(view, "processes", [])
    set ordered to sort_processes(rs_processes, rs_sort_field, record_get(state, "sort_desc", yes))
    set rs_count to length(ordered)
    set rs_display_selected to clamp(math.floor(number_or(record_get(state, "selected", 0), 0)), 0, larger(0, rs_count - 1))
    if rs_count is 0 then
        set lines to push(lines, "  (no processes visible)")
    else
        set rs_page_size to clamp(math.floor(number_or(record_get(state, "page_size", DEFAULT_PAGE_SIZE), DEFAULT_PAGE_SIZE)), 1, MAX_PAGE_SIZE)
        set rs_offset to clamp(larger(0, math.floor(number_or(record_get(state, "offset", 0), 0))), 0, rs_count - 1)
        if rs_display_selected < rs_offset then
            set rs_offset to rs_display_selected
        end
        if rs_display_selected >= rs_offset + rs_page_size then
            set rs_offset to rs_display_selected - rs_page_size + 1
        end
        set rs_offset to clamp(rs_offset, 0, larger(0, rs_count - rs_page_size))
        set last to smaller(rs_offset + rs_page_size - 1, rs_count - 1)
        for each index from rs_offset to last
            set lines to push(lines, process_row(ordered[index], index is rs_display_selected))
        end
    end
    set lines to push(lines, "")
    if record_get(state, "show_help", no) is yes then
        set lines to push(lines, "Keys: j/down next, k/up previous, g/home first, end last")
        set lines to push(lines, "      next/pgdn page down, prev/pgup page up, s sort")
        set lines to push(lines, "      h/? help, c clear message, r refresh, q/blank quit")
    else
        set lines to push(lines, "Keys: j/k move  next/prev page  g/end ends  s sort  h help  q quit")
    end
    set lines to push(lines, "Selected " + to_text(rs_display_selected + 1) + " of " + to_text(rs_count) + "  " + sanitize_display(record_get(state, "message", ""), 120))
    give back text.join(lines, "\n")
end
to csv_numeric_token(value)
    if not is_text(value) then
        give back no
    end
    set cnt_text to text.trim(value)
    if cnt_text is "" then
        give back no
    end
    if regex.is_match(cnt_text, "^-?[0-9]+(\\.[0-9]+)?$") then
        give back yes
    end
    give back no
end
to csv_field(value)
    set base to sanitize_display(value, 0)
    set csv_trimmed to text.trim(base)
    set csv_safe to base
    if length(csv_trimmed) > 0 then
        if csv_numeric_token(csv_trimmed) is no then
            set csv_first to text.slice(csv_trimmed, 0, 1)
            if csv_first is "=" or csv_first is "+" or csv_first is "-" or csv_first is "@" then
                set csv_safe to "'" + base
            end
        end
    end
    set escaped to text.replace(csv_safe, "\"", "\"\"")
    if text.contains(csv_safe, ",") or text.contains(csv_safe, "\"") or text.contains(csv_safe, "\n") or text.contains(csv_safe, "\r") then
        give back "\"" + escaped + "\""
    end
    give back escaped
end
to csv_number_field(value)
    if is_finite_number(value) then
        give back to_text(value)
    end
    if is_text(value) then
        set cnf_text to text.trim(value)
        if csv_numeric_token(cnf_text) is yes then
            give back cnf_text
        end
    end
    give back "0"
end
to render_csv(view, options)
    set csv_lines to ["pid,name,command,state,uid,threads,cpu_percent,mem_percent,rss_kb"]
    set csv_processes to record_get(view, "processes", [])
    set csv_ordered to sort_processes(csv_processes, record_get(options, "sort_field", "cpu"), record_get(options, "sort_desc", yes))
    set csv_emitted to 0
    for each process in csv_ordered
        if csv_emitted >= MAX_PROCESS_LIMIT then
            break
        end
        set csv_emitted to csv_emitted + 1
        set csv_line to csv_number_field(record_get(process, "pid", 0)) + "," + csv_field(record_get(process, "name", "")) + "," + csv_field(record_get(process, "command", "")) + "," + csv_field(record_get(process, "state", "")) + "," + csv_number_field(record_get(process, "uid", -1)) + "," + csv_number_field(record_get(process, "threads", 0)) + "," + csv_number_field(format_decimal(number_or(record_get(process, "cpu", 0), 0), 1)) + "," + csv_number_field(format_decimal(number_or(record_get(process, "mem_percent", 0), 0), 1)) + "," + csv_number_field(record_get(process, "rss_kb", 0))
        set csv_lines to push(csv_lines, csv_line)
    end
    give back text.join(csv_lines, "\n")
end
to dump_config(options)
    give back json.stringify({format: record_get(options, "format", "text"), once: record_get(options, "once", no), interval: record_get(options, "interval", 1), page_size: record_get(options, "page_size", DEFAULT_PAGE_SIZE), capacity: record_get(options, "capacity", DEFAULT_HISTORY_CAPACITY), sort_field: record_get(options, "sort_field", "cpu"), sort_desc: record_get(options, "sort_desc", yes), history: record_get(options, "history", nothing), no_history: record_get(options, "no_history", no), reset_history: record_get(options, "reset_history", no), repair: record_get(options, "repair", no), use_lock: record_get(options, "use_lock", yes), lock_path: record_get(options, "lock_path", nothing), lock_stale_age: record_get(options, "lock_stale_age", 0), proc_root: record_get(options, "proc_root", "/proc"), color: not record_get(options, "no_color", no), max_refreshes: record_get(options, "max_refreshes", 0), filter: record_get(options, "filter", ""), exclude: record_get(options, "exclude", ""), limit: record_get(options, "limit", 0), state_filter: record_get(options, "state_filter", ""), uid_filter: record_get(options, "uid_filter", -1)})
end
to repair_history(options)
    if record_get(options, "repair", no) is no then
        give back {ok: yes, restored: no, quarantined: "", message: ""}
    end
    set repair_path to record_get(options, "history", nothing)
    give back restore_backup(repair_path)
end
to pulse_lock(options, pid)
    if record_get(options, "use_lock", yes) is no then
        give back nothing
    end
    set pulse_path to record_get(options, "lock_path", nothing)
    if not is_text(pulse_path) then
        give back nothing
    end
    if text.trim(pulse_path) is "" then
        give back nothing
    end
    set pulse_session to record_get(options, "session", "")
    if not is_text(pulse_session) then
        give back nothing
    end
    if pulse_session is "" then
        give back nothing
    end
    heartbeat_lock(pulse_path, pid, pulse_session)
    give back nothing
end
// ---- CLI -----------------------------------------------------------------
to cli_after(argument, prefix)
    give back text.slice(argument, length(prefix), length(argument) - length(prefix))
end
to sort_field_valid(field)
    give back normalize_sort_field(field) is not ""
end
to normalized_path(path_value)
    set np_result to to_text(path_value)
    try
        set np_result to to_text(path.resolve(path_value))
    catch error
        set np_result to to_text(path_value)
    end
    give back np_result
end
to paths_collide(left, right)
    if not is_text(left) or not is_text(right) then
        give back no
    end
    set pc_left_text to text.trim(left)
    set pc_right_text to text.trim(right)
    if pc_left_text is pc_right_text then
        give back yes
    end
    if normalized_path(pc_left_text) is normalized_path(pc_right_text) then
        give back yes
    end
    if path_identity_equal(pc_left_text, pc_right_text) is yes then
        give back yes
    end
    give back no
end
to note_format(options, name)
    set nf_name to text.lowercase(text.trim(to_text(name)))
    if nf_name is "" then
        give back options
    end
    set nf_choice to record_get(options, "format_choice", "")
    if not is_text(nf_choice) then
        set nf_choice to ""
    end
    if nf_choice is "" then
        set options.format_choice to nf_name
    else if nf_choice is not nf_name then
        set options.format_conflict to yes
    end
    give back options
end
to parse_number_option(options, name, value)
    set parsed to number_or(value, nothing)
    if parsed is nothing then
        set options.errors to push(options.errors, "invalid value for --" + name + ": " + to_text(value))
        give back options
    end
    set requires_integer to name is not "interval"
    if requires_integer is yes then
        if math.floor(parsed) is not parsed then
            set options.errors to push(options.errors, "invalid --" + name + ": must be an integer")
            give back options
        end
    end
    if name is "interval" then
        set options.interval to parsed
    else if name is "page-size" then
        set options.page_size to parsed
    else if name is "capacity" then
        set options.capacity to parsed
        set options.capacity_explicit to yes
    else if name is "max-refreshes" then
        set options.max_refreshes to parsed
    else if name is "limit" then
        set options.limit to parsed
    else if name is "uid" then
        set options.uid_filter to parsed
    else if name is "lock-stale-age" then
        set options.lock_stale_age to parsed
    end
    give back options
end
to parse_args(arguments)
    set options to {once: no, json: no, help: no, version: no, interval: 1, page_size: DEFAULT_PAGE_SIZE, capacity: DEFAULT_HISTORY_CAPACITY, capacity_explicit: no, sort_field: "cpu", sort_desc: yes, history: nothing, no_history: no, reset_history: no, use_lock: yes, lock_path: nothing, lock_stale_age: 0, proc_root: "/proc", no_color: no, max_refreshes: 0, filter: "", exclude: "", limit: 0, state_filter: "", uid_filter: -1, format: "text", format_explicit: no, format_choice: "", format_conflict: no, dump_config: no, repair: no, errors: []}
    if not is_list(arguments) then
        set options.errors to push(options.errors, "invalid argument list")
        give back options
    end
    set index to 0
    set argument_count to length(arguments)
    if argument_count > MAX_CLI_ARGS then
        set options.errors to push(options.errors, "too many arguments")
        set argument_count to MAX_CLI_ARGS
    end
    while index < argument_count
        set argument to arguments[index]
        set argument_valid to yes
        if is_text(argument) is no then
            set options.errors to push(options.errors, "invalid non-text argument")
            set argument_valid to no
        else if length(argument) > MAX_CLI_ARG_CHARS then
            set options.errors to push(options.errors, "argument is too long")
            set argument_valid to no
        end
        if argument_valid is yes then
        set next_value to ""
        set has_next to index + 1 < argument_count
        if has_next then
            set next_value to arguments[index + 1]
            if text.starts_with(next_value, "-") then
                if number_or(next_value, nothing) is nothing then
                    set has_next to no
                end
            end
        end
        if argument is "--once" or argument is "-1" then
            set options.once to yes
        else if argument is "--json" then
            set options.json to yes
            set options.format to "json"
            set options.once to yes
            set options to note_format(options, "json")
        else if argument is "--csv" then
            set options.format to "csv"
            set options.once to yes
            set options.format_explicit to yes
            set options to note_format(options, "csv")
        else if argument is "--dump-config" then
            set options.dump_config to yes
        else if argument is "--repair" then
            set options.repair to yes
        else if text.starts_with(argument, "--format=") then
            set options.format to text.lowercase(cli_after(argument, "--format="))
            set options.format_explicit to yes
            set options to note_format(options, options.format)
        else if argument is "--format" or argument is "-f" then
            if has_next then
                set options.format to text.lowercase(next_value)
                set options.format_explicit to yes
                set options to note_format(options, options.format)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if argument is "--help" or argument is "-h" or argument is "help" then
            set options.help to yes
        else if argument is "--version" or argument is "-v" then
            set options.version to yes
        else if argument is "--no-color" or argument is "--mono" then
            set options.no_color to yes
        else if argument is "--no-history" then
            set options.no_history to yes
            set options.history to nothing
        else if argument is "--reset-history" then
            set options.reset_history to yes
        else if argument is "--no-lock" then
            set options.use_lock to no
        else if argument is "--asc" then
            set options.sort_desc to no
        else if argument is "--desc" then
            set options.sort_desc to yes
        else if text.starts_with(argument, "--interval=") then
            set options to parse_number_option(options, "interval", cli_after(argument, "--interval="))
        else if argument is "--interval" or argument is "-i" then
            if has_next then
                set options to parse_number_option(options, "interval", next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--page-size=") then
            set options to parse_number_option(options, "page-size", cli_after(argument, "--page-size="))
        else if argument is "--page-size" or argument is "-p" then
            if has_next then
                set options to parse_number_option(options, "page-size", next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--capacity=") then
            set options to parse_number_option(options, "capacity", cli_after(argument, "--capacity="))
        else if argument is "--capacity" then
            if has_next then
                set options to parse_number_option(options, "capacity", next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--max-refreshes=") then
            set options to parse_number_option(options, "max-refreshes", cli_after(argument, "--max-refreshes="))
        else if argument is "--max-refreshes" then
            if has_next then
                set options to parse_number_option(options, "max-refreshes", next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--filter=") then
            set options.filter to cli_after(argument, "--filter=")
        else if argument is "--filter" or argument is "-F" then
            if has_next then
                set options.filter to next_value
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--exclude=") then
            set options.exclude to cli_after(argument, "--exclude=")
        else if argument is "--exclude" or argument is "-x" then
            if has_next then
                set options.exclude to next_value
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--state=") then
            set options.state_filter to cli_after(argument, "--state=")
        else if argument is "--state" or argument is "-S" then
            if has_next then
                set options.state_filter to next_value
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--uid=") then
            set options to parse_number_option(options, "uid", cli_after(argument, "--uid="))
        else if argument is "--uid" or argument is "-u" then
            if has_next then
                set options to parse_number_option(options, "uid", next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--limit=") then
            set options to parse_number_option(options, "limit", cli_after(argument, "--limit="))
        else if text.starts_with(argument, "--top=") then
            set options to parse_number_option(options, "limit", cli_after(argument, "--top="))
        else if argument is "--limit" or argument is "-n" or argument is "--top" or argument is "-t" then
            if has_next then
                set options to parse_number_option(options, "limit", next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--sort=") then
            set options.sort_field to text.lowercase(cli_after(argument, "--sort="))
        else if argument is "--sort" or argument is "-s" then
            if has_next then
                set options.sort_field to text.lowercase(next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--history=") then
            set options.history to cli_after(argument, "--history=")
        else if text.starts_with(argument, "--checkpoint=") then
            set options.history to cli_after(argument, "--checkpoint=")
        else if argument is "--history" or argument is "--checkpoint" or argument is "-H" then
            if has_next then
                set options.history to next_value
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if argument is "--persist" then
            set options.history to DEFAULT_HISTORY_PATH
        else if text.starts_with(argument, "--lock=") then
            set options.lock_path to cli_after(argument, "--lock=")
        else if argument is "--lock" or argument is "-L" then
            if has_next then
                set options.lock_path to next_value
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--lock-stale-age=") then
            set options to parse_number_option(options, "lock-stale-age", cli_after(argument, "--lock-stale-age="))
        else if argument is "--lock-stale-age" then
            if has_next then
                set options to parse_number_option(options, "lock-stale-age", next_value)
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else if text.starts_with(argument, "--proc-root=") then
            set options.proc_root to cli_after(argument, "--proc-root=")
        else if argument is "--proc-root" or argument is "-P" then
            if has_next then
                set options.proc_root to next_value
                set index to index + 1
            else
                set options.errors to push(options.errors, "missing value for " + argument)
            end
        else
            set options.errors to push(options.errors, "unknown option: " + argument)
        end
        end
        set index to index + 1
    end
    if options.no_history is yes then
        set options.history to nothing
    end
    if is_text(options.history) then
        set options.history to text.trim(options.history)
        if options.history is "" then
            set options.errors to push(options.errors, "--history must not be empty")
            set options.history to nothing
        else
            set hist_path_check to path_text_valid(options.history, "history")
            if hist_path_check.ok is no then
                set options.errors to push(options.errors, "--history " + hist_path_check.message)
                set options.history to nothing
            else if path_has_parent_traversal(hist_path_check.path) is yes then
                set options.errors to push(options.errors, "--history refuses path with parent traversal: " + hist_path_check.path)
                set options.history to nothing
            else if checkpoint_path_is_reserved(hist_path_check.path) is yes then
                set options.errors to push(options.errors, "--history must differ from sysmon replay state or key files")
                set options.history to nothing
            else
                set options.history to hist_path_check.path
            end
        end
    end
    set normalized_sort to normalize_sort_field(options.sort_field)
    if normalized_sort is "" then
        set options.errors to push(options.errors, "invalid --sort: " + options.sort_field + " (expected cpu, mem, pid, name, threads, state, ppid, or uid)")
        set options.sort_field to "cpu"
    else
        set options.sort_field to normalized_sort
    end
    set options.state_filter to text.uppercase(text.trim(to_text(options.state_filter)))
    if options.state_filter is not "" then
        set state_filter_valid to yes
        for each state_part in text.split(options.state_filter, ",")
            set state_token to text.trim(state_part)
            if not regex.is_match(state_token, "^[A-Z]$") then
                set state_filter_valid to no
            end
        end
        if state_filter_valid is no then
            set options.errors to push(options.errors, "invalid --state: " + options.state_filter + " (expected comma-separated single letters)")
            set options.state_filter to ""
        end
    end
    set options.uid_filter to number_or(options.uid_filter, -1)
    if options.uid_filter < 0 then
        set options.uid_filter to -1
    else
        if math.floor(options.uid_filter) is not options.uid_filter then
            set options.errors to push(options.errors, "invalid --uid: must be an integer")
            set options.uid_filter to -1
        else
            set options.uid_filter to math.floor(options.uid_filter)
        end
    end
    set options.lock_stale_age to number_or(options.lock_stale_age, 0)
    if options.lock_stale_age < 0 then
        set options.lock_stale_age to 0
    else
        if math.floor(options.lock_stale_age) is not options.lock_stale_age then
            set options.errors to push(options.errors, "invalid --lock-stale-age: must be an integer")
            set options.lock_stale_age to 0
        else
            set options.lock_stale_age to clamp(math.floor(options.lock_stale_age), 0, MAX_LOCK_STALE_AGE)
        end
    end
    set options.format to text.lowercase(text.trim(to_text(options.format)))
    if options.format_conflict is yes then
        set options.errors to push(options.errors, "conflicting output formats requested; choose one of text, json, or csv")
    end
    if options.format is "json" then
        set options.json to yes
        set options.once to yes
    else if options.format is "csv" then
        set options.once to yes
    else if options.format is not "text" then
        set options.errors to push(options.errors, "invalid --format: " + options.format + " (expected text, json, or csv)")
        set options.format to "text"
    else if options.format_explicit is yes then
        set options.once to yes
    end
    set options.interval to clamp(number_or(options.interval, 1), 0, MAX_INTERVAL)
    set options.page_size to clamp(math.floor(number_or(options.page_size, DEFAULT_PAGE_SIZE)), 1, MAX_PAGE_SIZE)
    set options.capacity to clamp(math.floor(number_or(options.capacity, DEFAULT_HISTORY_CAPACITY)), 1, MAX_HISTORY_CAPACITY)
    set options.max_refreshes to larger(0, math.floor(number_or(options.max_refreshes, 0)))
    set options.filter to text.trim(to_text(options.filter))
    set options.exclude to text.trim(to_text(options.exclude))
    set options.limit to clamp(math.floor(number_or(options.limit, 0)), 0, MAX_PROCESS_LIMIT)
    set options.proc_root to proc_root_path(options.proc_root)
    set proc_root_check to path_text_valid(options.proc_root, "proc root")
    if proc_root_check.ok is no then
        set options.errors to push(options.errors, "invalid --proc-root: " + proc_root_check.message)
        set options.proc_root to "/proc"
    else if path_has_parent_traversal(proc_root_check.path) is yes then
        set options.errors to push(options.errors, "--proc-root refuses path with parent traversal: " + proc_root_check.path)
        set options.proc_root to "/proc"
    else
        set options.proc_root to proc_root_check.path
    end
    if options.use_lock is yes and options.history is not nothing then
        if options.lock_path is nothing then
            set options.lock_path to default_lock_path(options.history)
        end
    end
    if is_text(options.lock_path) then
        set options.lock_path to text.trim(options.lock_path)
        if options.lock_path is "" then
            set options.errors to push(options.errors, "--lock must not be empty")
            set options.lock_path to nothing
        else
            set lock_path_check to path_text_valid(options.lock_path, "lock")
            if lock_path_check.ok is no then
                set options.errors to push(options.errors, "--lock " + lock_path_check.message)
                set options.lock_path to nothing
            else if path_has_parent_traversal(lock_path_check.path) is yes then
                set options.errors to push(options.errors, "--lock refuses path with parent traversal: " + lock_path_check.path)
                set options.lock_path to nothing
            else
                set options.lock_path to lock_path_check.path
            end
        end
    end
    if options.use_lock is yes and is_text(options.lock_path) then
        if checkpoint_path_is_reserved(options.lock_path) is yes then
            set options.errors to push(options.errors, "--lock must differ from sysmon replay state or key files")
        end
        if is_text(options.history) then
            if paths_collide(options.history, options.lock_path) is yes then
                set options.errors to push(options.errors, "--lock must differ from --history")
            end
            if paths_collide(options.history + BACKUP_SUFFIX, options.lock_path) is yes then
                set options.errors to push(options.errors, "--lock must differ from the checkpoint backup")
            end
        end
    end
    give back options
end
to version_text()
    give back SYSMON_NAME + " " + SYSMON_VERSION
end
to help_text()
    give back "sysmon - a Redblue system monitor\n\nUsage:\n  rb run src/sysmon.rb                    interactive monitor\n  rb run src/sysmon.rb --once             print one snapshot\n  rb run src/sysmon.rb --json             print one snapshot as JSON\n  rb run src/sysmon.rb --format=json      alias for --json\n  rb run src/sysmon.rb --format=text      force one-shot text output\n  rb run src/sysmon.rb --format=csv       one-shot CSV process table\n  rb run src/sysmon.rb --csv              alias for --format=csv\n  rb run src/sysmon.rb --interval=2       seconds between samples\n  rb run src/sysmon.rb --history FILE     persist samples across runs\n  rb run src/sysmon.rb --persist          use .sysmon.ckpt\n  rb run src/sysmon.rb --reset-history    discard a saved history\n  rb run src/sysmon.rb --repair           restore a corrupt checkpoint from backup\n  rb run src/sysmon.rb --no-history       disable persistence\n  rb run src/sysmon.rb --sort=mem         sort: cpu, mem, pid, name, threads, state, ppid, uid\n  rb run src/sysmon.rb --filter=python    show only matching name, command or pid\n  rb run src/sysmon.rb --exclude=python   hide matching name, command or pid\n  rb run src/sysmon.rb --state=S          keep processes in the listed states\n  rb run src/sysmon.rb --uid=0            keep processes owned by a uid\n  rb run src/sysmon.rb --limit=20         show at most N process rows\n  rb run src/sysmon.rb --top=20           alias for --limit\n  rb run src/sysmon.rb --page-size=20     rows per page\n  rb run src/sysmon.rb --capacity=60      history window\n  rb run src/sysmon.rb --proc-root=/proc  alternate proc mount\n  rb run src/sysmon.rb --lock FILE        single-instance lock path\n  rb run src/sysmon.rb --lock-stale-age=N reclaim a live lock older than N seconds\n  rb run src/sysmon.rb --no-lock          bypass the instance lock\n  rb run src/sysmon.rb --no-color         disable ANSI clearing\n  rb run src/sysmon.rb --dump-config      print the effective configuration\n  rb run src/sysmon.rb --version          print the version\n\nOptions accept both --flag=value and --flag value forms.\n\nKeys:\n  j/down, k/up    move the process selection\n  next/prev       page down or up\n  g/home, end     first or last process\n  s               cycle sort: cpu, mem, pid, name\n  h/?             toggle help\n  c               clear the status message\n  r               refresh\n  q / blank line  quit (a blank line is also end-of-input)\n\nCheckpoints are HMAC-framed and written through an exclusive temp-file rename;\nthe previous good checkpoint is kept as FILE.bak, and a corrupt primary is\nquarantined and replaced from the backup (or a fresh history). Redblue has no\nfsync, descriptor-bound atomic compare-and-unlink, thread, or process-exit API,\nso residual gaps are recorded in docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md."
end
to state_from_options(options)
    set state to initial_state(options.page_size)
    set state.sort_field to options.sort_field
    set state.sort_desc to options.sort_desc
    if options.no_color then
        set state.color to no
    else
        set state.color to yes
    end
    give back state
end
to open_history(options)
    set history to initial_history(options.capacity)
    set loaded to load_or_recover_checkpoint(options.history, options.capacity)
    if loaded.history is not nothing then
        set history to loaded.history
    end
    if record_get(options, "capacity_explicit", no) is yes then
        set oh_capacity to clamp(math.floor(number_or(options.capacity, DEFAULT_HISTORY_CAPACITY)), 1, MAX_HISTORY_CAPACITY)
        set history.capacity to oh_capacity
        if is_list(history.samples) then
            set oh_len to length(history.samples)
            if oh_len > oh_capacity then
                set oh_trimmed to []
                set oh_index to oh_len - oh_capacity
                while oh_index < oh_len
                    set oh_trimmed to push(oh_trimmed, history.samples[oh_index])
                    set oh_index to oh_index + 1
                end
                set history.samples to oh_trimmed
            end
        else
            set history.samples to []
        end
    end
    set history.session to new_session(current_pid(options.proc_root))
    give back {history: history, loaded: loaded}
end
to persist_view(options, view)
    if options.history is nothing then
        set view.save_ok to yes
        set view.save_message to ""
        give back view
    end
    set saved to save_checkpoint(options.history, view.history, options)
    set view.history to saved.history
    if saved.ok is no then
        set view.degraded to yes
        set pv_errors to record_get(view, "errors", [])
        if not is_list(pv_errors) then
            set pv_errors to []
        end
        set view.errors to push(pv_errors, saved.message)
        set view.save_ok to no
        set view.save_message to saved.message
    else
        set view.save_ok to yes
        set view.save_message to ""
    end
    give back view
end
to persist_warning(view)
    if record_get(view, "save_ok", yes) is no then
        set pw_message to record_get(view, "save_message", "")
        if pw_message is "" then
            give back "Warning: history was not saved."
        end
        give back "Warning: " + pw_message
    end
    give back ""
end
to tui_next(state, key, count, refreshes, max_refreshes)
    set tui_command to text.lowercase(text.trim(key))
    set tui_wants_refresh to no
    if tui_command is "r" or tui_command is "refresh" then
        set tui_wants_refresh to yes
    end
    set tui_state to apply_key(state, key, count)
    set tui_decision to {state: tui_state, refresh: no}
    if tui_state.running is no then
        give back tui_decision
    end
    if tui_wants_refresh is no then
        give back tui_decision
    end
    if max_refreshes > 0 and refreshes >= max_refreshes then
        set tui_state.running to no
        set tui_state.message to "Reached refresh limit"
        set tui_decision.state to tui_state
        give back tui_decision
    end
    set tui_decision.refresh to yes
    give back tui_decision
end
to run_tui(options)
    set tui_opened to open_history(options)
    set tui_view to collect_view_from(tui_opened.history, options.interval, options.proc_root)
    set tui_view to apply_process_options(tui_view, options)
    if tui_opened.loaded.recovered is yes then
        set tui_view.degraded to yes
        if record_get(tui_opened.loaded, "backup_used", no) is yes then
            set tui_view.errors to push(tui_view.errors, "restored checkpoint backup after: " + tui_opened.loaded.message)
        else
            set tui_view.errors to push(tui_view.errors, "recovered corrupt checkpoint: " + tui_opened.loaded.message)
        end
    end
    set tui_state to state_from_options(options)
    set tui_refreshes to 0
    while tui_state.running is yes
        say render_screen(tui_view, tui_state)
        print "> "
        set tui_key to ""
        try
            set tui_key to input()
        catch error
            set tui_key to "q"
        end
        set tui_decision to tui_next(tui_state, tui_key, length(tui_view.processes), tui_refreshes, options.max_refreshes)
        set tui_state to tui_decision.state
        if tui_state.running is yes and tui_decision.refresh is yes then
            set tui_view to collect_view_from(tui_view.history, options.interval, options.proc_root)
            set tui_view to apply_process_options(tui_view, options)
            set tui_state to keep_visible(tui_state, length(tui_view.processes))
            set tui_refreshes to tui_refreshes + 1
            set tui_pid to number_or(record_get(options, "pid", 0), 0)
            if tui_pid > 0 then
                pulse_lock(options, tui_pid)
            end
        end
    end
    set tui_view to persist_view(options, tui_view)
    set tui_warning to persist_warning(tui_view)
    if tui_warning is not "" then
        console.error(tui_warning)
    end
    say "Goodbye."
    give back {ok: yes, history: tui_view.history, refreshes: tui_refreshes}
end
to render_once_text(view, options)
    set rot_state to state_from_options(options)
    set rot_state.color to no
    give back render_screen(view, rot_state)
end
to run_once(options)
    set opened to open_history(options)
    set history to opened.history
    set view to collect_view_from(history, options.interval, options.proc_root)
    set view to apply_process_options(view, options)
    if opened.loaded.recovered is yes then
        set view.degraded to yes
        if record_get(opened.loaded, "backup_used", no) is yes then
            set view.errors to push(view.errors, "restored checkpoint backup after: " + opened.loaded.message)
        else
            set view.errors to push(view.errors, "recovered corrupt checkpoint: " + opened.loaded.message)
        end
    end
    set view to persist_view(options, view)
    set ro_output to ""
    if options.json or record_get(options, "format", "text") is "json" then
        set ro_output to json.stringify(view)
    else if record_get(options, "format", "text") is "csv" then
        set ro_output to render_csv(view, options)
    else
        set ro_output to render_once_text(view, options)
    end
    say ro_output
    give back {ok: yes, view: view, output: ro_output, output_count: 1}
end
to maybe_reset_history(options, acquired)
    if record_get(options, "reset_history", no) is no then
        give back {ok: yes, deleted: no, message: ""}
    end
    if acquired is nothing or record_get(acquired, "acquired", no) is not yes then
        give back {ok: no, deleted: no, message: "cannot reset history without the instance lock"}
    end
    set mrh_path to record_get(options, "history", nothing)
    if not is_text(mrh_path) then
        give back {ok: yes, deleted: no, message: ""}
    end
    if text.trim(mrh_path) is "" then
        give back {ok: yes, deleted: no, message: ""}
    end
    set mrh_check to path_refuses_symlink(mrh_path)
    if mrh_check.ok is no then
        give back {ok: no, deleted: no, message: "cannot reset history " + mrh_path + ": " + mrh_check.message}
    end
    if mrh_check.exists is no then
        give back {ok: yes, deleted: no, message: ""}
    end
    set backup_path to mrh_path + BACKUP_SUFFIX
    set mrh_backup_check to path_refuses_symlink(backup_path)
    if mrh_backup_check.ok is no then
        give back {ok: no, deleted: no, message: "cannot reset history backup " + backup_path + ": " + mrh_backup_check.message}
    end
    if files.exists(backup_path) is yes then
        try
            files.delete(backup_path)
        catch error of Error problem
            give back {ok: no, deleted: no, message: "cannot reset history backup " + backup_path + ": " + problem.message}
        end
    end
    try
        files.delete(mrh_path)
    catch error of Error problem
        give back {ok: no, deleted: no, message: "cannot reset history " + mrh_path + ": " + problem.message}
    end
    give back {ok: yes, deleted: yes, message: ""}
end
to main()
    set options to parse_args(sys.argv())
    if options.help then
        say help_text()
        give back nothing
    end
    if options.version then
        say version_text()
        give back nothing
    end
    if length(options.errors) > 0 then
        say "Error: " + text.join(options.errors, "; ")
        say "Run with --help for usage."
        give back nothing
    end
    if options.dump_config then
        say dump_config(options)
        give back nothing
    end
    set pid to current_pid(options.proc_root)
    set session to new_session(pid)
    if session is "" then
        say "Error: cannot create a cryptographic lock session"
        give back nothing
    end
    set options.pid to pid
    set options.session to session
    set acquired to nothing
    if options.use_lock is yes and is_text(options.lock_path) then
        if text.trim(options.lock_path) is not "" then
            if options.lock_stale_age > 0 then
                set acquired to acquire_lock_aged(options.lock_path, pid, session, options.proc_root, options.lock_stale_age)
            else
                set acquired to acquire_lock(options.lock_path, pid, session, options.proc_root)
            end
            if acquired.ok is no then
                say "Error: " + acquired.message
                give back nothing
            end
        end
    end
    set reset to maybe_reset_history(options, acquired)
    if reset.ok is no then
        say "Error: " + reset.message
        if acquired is not nothing then
            if acquired.acquired is yes then
                release_lock_session(options.lock_path, pid, session)
            end
        end
        give back nothing
    end
    set repair to repair_history(options)
    if repair.ok is no then
        say "Error: " + repair.message
        if acquired is not nothing then
            if acquired.acquired is yes then
                release_lock_session(options.lock_path, pid, session)
            end
        end
        give back nothing
    end
    if repair.restored is yes then
        console.error("Recovered checkpoint from backup.")
    end
    try
        if options.once then
            run_once(options)
        else
            run_tui(options)
        end
    catch error of Error problem
        say "Error: " + problem.message
    end
    if acquired is not nothing then
        if acquired.acquired is yes then
            release_lock_session(options.lock_path, pid, session)
        end
    end
end
    export all
end

sysmon_core.main()
