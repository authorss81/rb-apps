// Btop-rb core: /proc collectors, sparkline history, and a multi-panel TUI.
//
// Everything here is a pure function over either a fixture string or a plain
// record, so the renderer and history logic can be tested without sleeping or
// depending on live machine values.
//
// Redblue functions share one global variable scope, so every function prefixes
// its locals with a short name to avoid clobbering a caller across a call.
import BtopState
constant APP_NAME to "btop-rb"
constant APP_VERSION to "0.2.0"
constant MAX_FINITE_NUMBER to 1.7976931348623157e308
constant MAX_SANE_PROC_NUMBER to 9007199254740991
constant CORE_MAX_CORES to 1024
constant CORE_MAX_PROC_BYTES to 1000000
constant CORE_MAX_HISTORY_CAPACITY to 10000
constant CORE_MAX_HISTORY_SAMPLES to 200000
constant RENDER_MIN_WIDTH to 20
constant RENDER_MAX_WIDTH to 400
constant RENDER_MAX_PAGE to 500
constant MAX_KEY_TEXT_LENGTH to 128
constant MAX_KEY_TEXT_BYTES to 512
constant MAX_NUMBER_TEXT_LENGTH to 32
constant MAX_MESSAGE_TEXT_LENGTH to 256
constant MAX_CORE_NAME_LENGTH to 32
constant MAX_PATH_TEXT_LENGTH to 4096
constant CORE_MAX_ERRORS to 128
constant CORE_ERROR_OVERFLOW_MESSAGE to "additional errors omitted due to limit"
constant CORE_MAX_REFRESHES to 1000000
constant CORE_MAX_ERROR_LENGTH to 512
constant CORE_MAX_ERROR_BYTES to 512
constant CORE_MAX_ERROR_SCAN to 512
constant CORE_MAX_ARGS to 512
constant CORE_MAX_ARG_BYTES to 65536
constant CORE_MAX_LIST_SCAN to 4096
constant CORE_MIN_INTERVAL to 0.01
constant CORE_MAX_PROC_LINES to 8192
constant CORE_MAX_WORD_TOKENS to 1024
constant CORE_MAX_WORD_LENGTH to 256
constant CORE_MAX_WORD_SCAN_CHARS to 65536
constant CORE_MAX_GRAPHEME_EXTENDS to 8
constant CORE_MAX_DISPLAY_SANITIZE_BYTES to 65536
constant SPARK_LEVELS to ["▁", "▂", "▃", "▄", "▅", "▆", "▇", "█"]
constant ASCII_LEVELS to [".", ":", "-", "=", "+", "*", "#", "@"]
// ---- Shared helpers ------------------------------------------------------
to clone_record(rec_value)
    import BtopState
    give back BtopState.clone_state(rec_value)
end
to bounded_error_text(bet_value)
    import BtopState
    if is_text(bet_value) is no then
        give back ""
    end
    // Bound the raw input by characters before sanitizing so an
    // attacker-controlled huge string cannot force per-byte allocation across
    // the full input, then enforce the real limit in UTF-8 bytes so astral
    // input cannot return up to 4x the documented budget.
    set bet_raw to bet_value
    if length(bet_raw) > CORE_MAX_ERROR_LENGTH then
        set bet_raw to text.slice(bet_raw, 0, CORE_MAX_ERROR_LENGTH)
    end
    set bet_clean to BtopState.sanitize_state_text(bet_raw)
    set bet_clean to BtopState.truncate_text_bytes(bet_clean, CORE_MAX_ERROR_BYTES)
    give back bet_clean
end
to bounded_errors_list(bel_errors)
    set bel_out to []
    if is_list(bel_errors) is no then
        give back bel_out
    end
    set bel_scanned to 0
    set bel_truncated to no
    for each bel_error in bel_errors
        if bel_scanned >= CORE_MAX_ERROR_SCAN then
            set bel_truncated to yes
            break
        end
        if is_text(bel_error) is yes then
            if length(bel_out) >= CORE_MAX_ERRORS then
                set bel_truncated to yes
                break
            end
            set bel_out to push(bel_out, bounded_error_text(bel_error))
        end
        set bel_scanned to bel_scanned + 1
    end
    // Emit the overflow marker whenever truncation occurred, even if every
    // scanned entry was rejected as non-text. Otherwise a hostile list of
    // non-text errors would return [] and silently hide the overflow. The
    // budget is CORE_MAX_ERRORS real errors; only an actual overflow replaces
    // the final slot with the marker so an exact-cap list keeps every entry.
    if bel_truncated is yes then
        if length(bel_out) >= CORE_MAX_ERRORS then
            set bel_out to take(bel_out, CORE_MAX_ERRORS - 1)
        end
        if length(bel_out) is 0 then
            set bel_out to push(bel_out, CORE_ERROR_OVERFLOW_MESSAGE)
        else if bel_out[length(bel_out) - 1] is not CORE_ERROR_OVERFLOW_MESSAGE then
            set bel_out to push(bel_out, CORE_ERROR_OVERFLOW_MESSAGE)
        end
    end
    give back bel_out
end
to safe_option_scalar(sos_record, sos_name, sos_fallback)
    import BtopState
    // Preserve only detached scalar/text/nothing option values. Nested
    // records/lists are deliberately not copied here: the clone budget has
    // already failed, so aliasing them into a fallback would bypass the
    // bounded clone contract.
    set sos_value to BtopState.field(sos_record, sos_name, sos_fallback)
    if sos_value is nothing then
        give back nothing
    end
    if is_text(sos_value) is yes then
        // Bound text options by characters first (so multi-megabyte input
        // never reaches byte materialization), then by real UTF-8 bytes so
        // multibyte values cannot make json.stringify/json.parse in
        // options_from_schema or add_option_error_fallback unbounded.
        if BtopState.text_chars(sos_value) > MAX_PATH_TEXT_LENGTH then
            give back sos_fallback
        end
        if BtopState.text_bytes(sos_value) > MAX_PATH_TEXT_LENGTH then
            give back sos_fallback
        end
        give back sos_value
    end
    if is_number(sos_value) is yes then
        if sos_value is not sos_value then
            give back sos_fallback
        end
        if sos_value > MAX_FINITE_NUMBER or sos_value < -MAX_FINITE_NUMBER then
            give back sos_fallback
        end
        give back sos_value
    end
    if sos_value is yes or sos_value is no then
        give back sos_value
    end
    give back sos_fallback
end
to option_json_scalar_text(ojst_value)
    // Serialize one scalar through a one-element JSON array so escaping
    // matches json.parse exactly, then strip the brackets. text.slice takes a
    // start offset plus a character count (not an inclusive end index), so
    // start at 1 and take length(ojst_text) - 2 characters.
    set ojst_text to json.stringify([ojst_value])
    give back text.slice(ojst_text, 1, length(ojst_text) - 2)
end
to option_schema()
    // Canonical ordered option schema: the single source of truth for
    // default_options, and for the bounded clone-exhaustion fallback. Adding
    // an option requires adding one entry here only; every derived record
    // picks it up automatically.
    give back [{name: "once", default: no}, {name: "json", default: no}, {name: "help", default: no}, {name: "version", default: no}, {name: "interval", default: 1}, {name: "width", default: 52}, {name: "page_size", default: 8}, {name: "capacity", default: 60}, {name: "capacity_explicit", default: no}, {name: "ascii", default: no}, {name: "proc_root", default: "/proc"}, {name: "history", default: nothing}, {name: "no_history", default: no}, {name: "reset_history", default: no}, {name: "force", default: no}, {name: "use_lock", default: yes}, {name: "lock_path", default: nothing}, {name: "lock_explicit", default: no}, {name: "lock_stale_age", default: 0}, {name: "max_refreshes", default: 0}, {name: "format", default: "text"}, {name: "format_explicit", default: no}, {name: "format_choice", default: ""}, {name: "format_conflict", default: no}, {name: "summary", default: no}, {name: "dump_config", default: no}, {name: "repair", default: no}, {name: "check_state", default: no}, {name: "clean_temps", default: no}, {name: "errors", default: []}]
end
to options_from_schema(ofs_source, ofs_use_source)
    // Build the complete public options record strictly from the canonical
    // schema list. When ofs_use_source is yes, preserve only detached finite
    // scalar values from the caller; nested records/lists and unknown fields
    // are dropped so the clone-budget fallback cannot alias hostile state.
    set ofs_parts to []
    for each ofs_entry in option_schema()
        set ofs_value to ofs_entry.default
        if ofs_use_source is yes then
            set ofs_value to safe_option_scalar(ofs_source, ofs_entry.name, ofs_entry.default)
        end
        set ofs_parts to push(ofs_parts, "\"" + ofs_entry.name + "\": " + option_json_scalar_text(ofs_value))
    end
    set ofs_json to "{" + text.join(ofs_parts, ", ") + "}"
    set ofs_built to nothing
    try
        set ofs_built to json.parse(ofs_json)
    catch error of Error ofs_schema_problem
        set ofs_built to nothing
    end
    give back ofs_built
end
to add_option_error_fallback(aoe_options, aoe_message)
    // Fail-closed fallback when the bounded state clone is exhausted. The
    // complete public schema is derived from option_schema() so a new option
    // can never be silently missing here; the caller's safe scalar policy is
    // preserved and only the new bounded error is reported.
    set aoe_fallback to options_from_schema(aoe_options, yes)
    if is_record(aoe_fallback) is no then
        set aoe_fallback to options_from_schema(nothing, no)
    end
    if is_record(aoe_fallback) is no then
        set aoe_fallback to {errors: []}
    end
    set aoe_fallback.errors to [bounded_error_text(aoe_message)]
    give back aoe_fallback
end
to add_option_error(aoe_options, aoe_message)
    if is_record(aoe_options) is no then
        give back aoe_options
    end
    // Return a detached copy: callers sharing an options record must not see
    // errors alias-mutated through another parse path.
    set aoe_original to aoe_options
    set aoe_options to clone_record(aoe_options)
    if is_record(aoe_options) is no then
        give back add_option_error_fallback(aoe_original, aoe_message)
    end
    if is_list(aoe_options.errors) is no then
        set aoe_options.errors to []
    else
        // Normalize and truncate any pre-existing list first so an already
        // over-cap list can never bypass the error budget or silently drop new
        // errors without an explicit overflow marker.
        set aoe_options.errors to bounded_errors_list(aoe_options.errors)
    end
    if length(aoe_options.errors) >= CORE_MAX_ERRORS then
        // True overflow: keep the bounded real-error prefix and surface the
        // explicit marker in the final slot instead of silently dropping the
        // caller's new error without a signal. Never duplicate an existing
        // marker retained at the tail.
        set aoe_options.errors to take(aoe_options.errors, CORE_MAX_ERRORS - 1)
        if length(aoe_options.errors) is 0 then
            set aoe_options.errors to push(aoe_options.errors, CORE_ERROR_OVERFLOW_MESSAGE)
        else if aoe_options.errors[length(aoe_options.errors) - 1] is not CORE_ERROR_OVERFLOW_MESSAGE then
            set aoe_options.errors to push(aoe_options.errors, CORE_ERROR_OVERFLOW_MESSAGE)
        end
    else
        set aoe_options.errors to push(aoe_options.errors, bounded_error_text(aoe_message))
    end
    give back aoe_options
end
to finite_or(fin_value, fin_fallback)
    if is_number(fin_value) is no then
        give back fin_fallback
    end
    if fin_value is not fin_value then
        give back fin_fallback
    end
    if fin_value > MAX_FINITE_NUMBER then
        give back fin_fallback
    end
    if fin_value < -MAX_FINITE_NUMBER then
        give back fin_fallback
    end
    give back fin_value
end
to safe_cpu_number(scn_value)
    // CPU counters must be finite, non-negative integers within the same
    // bounds the checkpoint validator enforces, so view data cannot poison a
    // history baseline into permanently failing saves.
    set scn_number to finite_or(scn_value, 0)
    if scn_number < 0 then
        give back 0
    end
    set scn_number to math.floor(scn_number)
    if scn_number > MAX_SANE_PROC_NUMBER then
        give back MAX_SANE_PROC_NUMBER
    end
    give back scn_number
end
to saturated_add(sad_left, sad_right)
    import BtopState
    // Single shared implementation lives in BtopState to prevent parser drift.
    give back BtopState.saturated_add(sad_left, sad_right)
end
to sane_proc_sum(sps_left, sps_right)
    import BtopState
    // Single shared implementation lives in BtopState to prevent parser drift.
    give back BtopState.sane_proc_sum(sps_left, sps_right)
end
to saturated_multiply(smu_left, smu_right)
    import BtopState
    // Single shared implementation lives in BtopState to prevent parser drift.
    give back BtopState.saturated_multiply(smu_left, smu_right)
end
to is_core_name(icn_value)
    if is_text(icn_value) is no then
        give back no
    end
    if length(icn_value) > MAX_CORE_NAME_LENGTH then
        give back no
    end
    give back regex.is_match(icn_value, "\\Acpu[0-9]{1,4}\\z")
end
to is_unicode_whitespace_at(uwa_bytes, uwa_index)
    import BtopState
    // Decode only at valid UTF-8 boundaries so scanning never treats raw
    // continuation bytes as standalone whitespace. Invalid/truncated byte
    // sequences are never whitespace and callers advance by one byte.
    set uwa_decoded to BtopState.decode_utf8_at_unchecked(uwa_bytes, uwa_index)
    if uwa_decoded.ok is no then
        give back no
    end
    set uwa_cp to uwa_decoded.codepoint
    if uwa_cp is 32 or (uwa_cp >= 9 and uwa_cp <= 13) then
        give back yes
    end
    // U+0085, U+00A0, U+1680, U+2000..U+200A, U+2028, U+2029,
    // U+202F, U+205F, U+3000. Note U+00A0 NBSP is trimmed as leading CSV
    // padding/formula-scan whitespace but still occupies one terminal cell in
    // codepoint_cell_width/display_text_width; the two policies are distinct.
    if uwa_cp is 133 or uwa_cp is 160 or uwa_cp is 5760 then
        give back yes
    end
    if uwa_cp >= 8192 and uwa_cp <= 8202 then
        give back yes
    end
    if uwa_cp is 8232 or uwa_cp is 8233 or uwa_cp is 8239 or uwa_cp is 8287 or uwa_cp is 12288 then
        give back yes
    end
    give back no
end
to codepoint_cell_width(ccw_cp)
    import BtopState
    if ccw_cp < 0 then
        give back 0
    end
    // All C0/C1 controls, DEL, and complete Unicode Cf format controls occupy
    // no terminal cells and are replaced by the sanitizer before rendering.
    if BtopState.is_control_codepoint(ccw_cp) is yes then
        give back 0
    end
    // Combining marks, variation selectors, and zero-width joiners.
    if ccw_cp >= 768 and ccw_cp <= 879 then
        give back 0
    end
    if ccw_cp >= 1155 and ccw_cp <= 1161 then
        give back 0
    end
    if ccw_cp >= 4448 and ccw_cp <= 4607 then
        give back 0
    end
    if ccw_cp >= 1425 and ccw_cp <= 1479 then
        give back 0
    end
    if ccw_cp >= 1552 and ccw_cp <= 1648 then
        give back 0
    end
    if ccw_cp >= 1750 and ccw_cp <= 1809 then
        give back 0
    end
    if ccw_cp >= 1840 and ccw_cp <= 1866 then
        give back 0
    end
    if ccw_cp >= 1958 and ccw_cp <= 1968 then
        give back 0
    end
    if ccw_cp >= 2027 and ccw_cp <= 2037 then
        give back 0
    end
    if ccw_cp >= 2070 and ccw_cp <= 2093 then
        give back 0
    end
    if ccw_cp >= 2137 and ccw_cp <= 2139 then
        give back 0
    end
    if ccw_cp >= 2259 and ccw_cp <= 2306 then
        give back 0
    end
    if ccw_cp >= 2362 and ccw_cp <= 2403 then
        give back 0
    end
    if ccw_cp >= 2433 and ccw_cp <= 2509 then
        give back 0
    end
    if ccw_cp >= 2530 and ccw_cp <= 2565 then
        give back 0
    end
    if ccw_cp >= 2620 and ccw_cp <= 2637 then
        give back 0
    end
    if ccw_cp >= 2672 and ccw_cp <= 2678 then
        give back 0
    end
    if ccw_cp >= 2689 and ccw_cp <= 2691 then
        give back 0
    end
    if ccw_cp >= 2748 and ccw_cp <= 2765 then
        give back 0
    end
    if ccw_cp >= 2786 and ccw_cp <= 2787 then
        give back 0
    end
    if ccw_cp >= 2810 and ccw_cp <= 2815 then
        give back 0
    end
    if ccw_cp >= 2876 and ccw_cp <= 2883 then
        give back 0
    end
    if ccw_cp >= 2901 and ccw_cp <= 2903 then
        give back 0
    end
    if ccw_cp >= 2911 and ccw_cp <= 2915 then
        give back 0
    end
    if ccw_cp >= 2946 and ccw_cp <= 2947 then
        give back 0
    end
    if ccw_cp >= 3006 and ccw_cp <= 3029 then
        give back 0
    end
    if ccw_cp >= 3072 and ccw_cp <= 3084 then
        give back 0
    end
    if ccw_cp >= 3134 and ccw_cp <= 3149 then
        give back 0
    end
    if ccw_cp >= 3157 and ccw_cp <= 3158 then
        give back 0
    end
    if ccw_cp >= 3170 and ccw_cp <= 3171 then
        give back 0
    end
    if ccw_cp >= 3201 and ccw_cp <= 3203 then
        give back 0
    end
    if ccw_cp >= 3260 and ccw_cp <= 3268 then
        give back 0
    end
    if ccw_cp >= 3276 and ccw_cp <= 3277 then
        give back 0
    end
    if ccw_cp >= 3298 and ccw_cp <= 3299 then
        give back 0
    end
    if ccw_cp >= 3328 and ccw_cp <= 3340 then
        give back 0
    end
    if ccw_cp >= 3390 and ccw_cp <= 3405 then
        give back 0
    end
    if ccw_cp >= 3457 and ccw_cp <= 3459 then
        give back 0
    end
    if ccw_cp >= 3535 and ccw_cp <= 3551 then
        give back 0
    end
    if ccw_cp >= 3570 and ccw_cp <= 3571 then
        give back 0
    end
    if ccw_cp >= 3633 and ccw_cp <= 3662 then
        give back 0
    end
    if ccw_cp >= 3761 and ccw_cp <= 3772 then
        give back 0
    end
    if ccw_cp >= 3784 and ccw_cp <= 3790 then
        give back 0
    end
    if ccw_cp >= 3864 and ccw_cp <= 3865 then
        give back 0
    end
    if ccw_cp >= 3893 and ccw_cp <= 3898 then
        give back 0
    end
    if ccw_cp >= 3953 and ccw_cp <= 3975 then
        give back 0
    end
    if ccw_cp >= 3981 and ccw_cp <= 4028 then
        give back 0
    end
    if ccw_cp >= 4141 and ccw_cp <= 4158 then
        give back 0
    end
    if ccw_cp >= 4182 and ccw_cp <= 4209 then
        give back 0
    end
    if ccw_cp >= 4226 and ccw_cp <= 4253 then
        give back 0
    end
    if ccw_cp >= 6832 and ccw_cp <= 6911 then
        give back 0
    end
    if ccw_cp >= 7616 and ccw_cp <= 7679 then
        give back 0
    end
    if ccw_cp >= 8400 and ccw_cp <= 8432 then
        give back 0
    end
    if ccw_cp >= 12330 and ccw_cp <= 12335 then
        give back 0
    end
    // Combining voiced/semi-voiced sound marks U+3099..U+309A must be zero
    // width before the broad CJK East Asian wide range below.
    if ccw_cp >= 12441 and ccw_cp <= 12442 then
        give back 0
    end
    // Musical symbol combining marks (U+1D165..U+1D169, U+1D16D..U+1D172,
    // U+1D17B..U+1D182, U+1D185..U+1D18B, U+1D1AA..U+1D1AD, U+1D242..U+1D244)
    // must be classified zero-width before any wide/CJK/emoji range can claim
    // them, otherwise terminal cell counts drift after combining sequences.
    if ccw_cp >= 119141 and ccw_cp <= 119145 then
        give back 0
    end
    if ccw_cp >= 119149 and ccw_cp <= 119154 then
        give back 0
    end
    if ccw_cp >= 119163 and ccw_cp <= 119170 then
        give back 0
    end
    if ccw_cp >= 119173 and ccw_cp <= 119179 then
        give back 0
    end
    if ccw_cp >= 119210 and ccw_cp <= 119213 then
        give back 0
    end
    if ccw_cp >= 119362 and ccw_cp <= 119364 then
        give back 0
    end
    if ccw_cp >= 65024 and ccw_cp <= 65039 then
        give back 0
    end
    if ccw_cp >= 65056 and ccw_cp <= 65071 then
        give back 0
    end
    // Halfwidth voiced/semi-voiced sound marks U+FF9E..U+FF9F are combining
    // marks (zero width), not fullwidth double-cell glyphs.
    if ccw_cp >= 65438 and ccw_cp <= 65439 then
        give back 0
    end
    if ccw_cp >= 917760 and ccw_cp <= 917999 then
        give back 0
    end
    // East Asian wide/fullwidth and emoji ranges occupy two terminal cells.
    if ccw_cp >= 4352 and ccw_cp <= 4447 then
        give back 2
    end
    if ccw_cp >= 8986 and ccw_cp <= 8987 then
        give back 2
    end
    if ccw_cp >= 9001 and ccw_cp <= 9002 then
        give back 2
    end
    if ccw_cp >= 9193 and ccw_cp <= 9196 then
        give back 2
    end
    if ccw_cp is 9200 or ccw_cp is 9203 then
        give back 2
    end
    // U+23F8..U+23FA (pause/stop/record buttons) are East Asian Wide but
    // sit outside the U+23E9..U+23EC and U+23F0/U+23F3 ranges above.
    if ccw_cp >= 9208 and ccw_cp <= 9210 then
        give back 2
    end
    // Unassigned holes inside the broad U+2E80..U+A4CF CJK/ideograph span
    // are not wide glyphs; classify them as narrow instead of over-reserving
    // a second cell for codepoints no terminal renders.
    if ccw_cp >= 12256 and ccw_cp <= 12271 then
        give back 1
    end
    if ccw_cp is 12352 or ccw_cp is 12687 or ccw_cp is 13311 then
        give back 1
    end
    if ccw_cp >= 42125 and ccw_cp <= 42127 then
        give back 1
    end
    if ccw_cp >= 42183 and ccw_cp <= 42191 then
        give back 1
    end
    if ccw_cp >= 11904 and ccw_cp <= 42191 then
        give back 2
    end
    if ccw_cp >= 43360 and ccw_cp <= 43391 then
        give back 2
    end
    if ccw_cp >= 44032 and ccw_cp <= 55203 then
        give back 2
    end
    if ccw_cp >= 55216 and ccw_cp <= 55295 then
        give back 2
    end
    if ccw_cp >= 63744 and ccw_cp <= 64255 then
        give back 2
    end
    if ccw_cp >= 65040 and ccw_cp <= 65135 then
        give back 2
    end
    if ccw_cp >= 65280 and ccw_cp <= 65519 then
        give back 2
    end
    if ccw_cp >= 94176 and ccw_cp <= 94207 then
        give back 2
    end
    if ccw_cp >= 94208 and ccw_cp <= 100343 then
        give back 2
    end
    if ccw_cp >= 100352 and ccw_cp <= 101652 then
        give back 2
    end
    if ccw_cp >= 110592 and ccw_cp <= 111359 then
        give back 2
    end
    // BMP emoji/symbol ranges that occupy two cells in modern terminals
    // (East Asian Width W plus emoji-presentation symbols missing from the
    // broad CJK/emoji blocks above): watch/hourglass, zodiac, warning,
    // weather, food, transport, check/celebration marks, stars.
    if ccw_cp >= 9725 and ccw_cp <= 9726 then
        give back 2
    end
    if ccw_cp >= 9748 and ccw_cp <= 9749 then
        give back 2
    end
    if ccw_cp >= 9800 and ccw_cp <= 9811 then
        give back 2
    end
    if ccw_cp is 9855 or ccw_cp is 9875 or ccw_cp is 9889 then
        give back 2
    end
    if ccw_cp >= 9898 and ccw_cp <= 9899 then
        give back 2
    end
    if ccw_cp >= 9917 and ccw_cp <= 9918 then
        give back 2
    end
    if ccw_cp >= 9924 and ccw_cp <= 9925 then
        give back 2
    end
    if ccw_cp is 9934 or ccw_cp is 9940 or ccw_cp is 9962 then
        give back 2
    end
    if ccw_cp >= 9970 and ccw_cp <= 9971 then
        give back 2
    end
    if ccw_cp is 9973 or ccw_cp is 9978 or ccw_cp is 9981 or ccw_cp is 9989 then
        give back 2
    end
    if ccw_cp >= 9994 and ccw_cp <= 9995 then
        give back 2
    end
    if ccw_cp is 10024 or ccw_cp is 10060 or ccw_cp is 10062 or ccw_cp is 10071 then
        give back 2
    end
    if ccw_cp >= 10067 and ccw_cp <= 10069 then
        give back 2
    end
    if ccw_cp >= 10133 and ccw_cp <= 10135 then
        give back 2
    end
    if ccw_cp is 10160 or ccw_cp is 10175 then
        give back 2
    end
    if ccw_cp >= 11035 and ccw_cp <= 11036 then
        give back 2
    end
    if ccw_cp is 11088 or ccw_cp is 11093 then
        give back 2
    end
    // U+1F000..U+1F2FF (Mahjong, Domino, Playing Cards) and U+1F300..U+1FAFF
    // emoji/pictographs.
    if ccw_cp >= 126976 and ccw_cp <= 129791 then
        give back 2
    end
    if ccw_cp >= 131072 and ccw_cp <= 196605 then
        give back 2
    end
    if ccw_cp >= 196608 and ccw_cp <= 262141 then
        give back 2
    end
    give back 1
end
to is_regional_indicator(iri_cp)
    if iri_cp >= 127462 and iri_cp <= 127487 then
        give back yes
    end
    give back no
end
to is_emoji_modifier(iem_cp)
    // Fitzpatrick skin-tone modifiers U+1F3FB..U+1F3FF are Grapheme_Extend
    // when following an emoji base and must not add a second cell cluster.
    if iem_cp >= 127995 and iem_cp <= 127999 then
        give back yes
    end
    give back no
end
to is_keycap_base(ikb_cp)
    if ikb_cp >= 48 and ikb_cp <= 57 then
        give back yes
    end
    if ikb_cp is 35 or ikb_cp is 42 then
        give back yes
    end
    give back no
end
to is_emoji_pictographic(iep_cp)
    // Broad Extended_Pictographic approximation used only for ZWJ cluster
    // joining and VS16 emoji-presentation width promotion.
    if iep_cp >= 126976 and iep_cp <= 129791 then
        give back yes
    end
    if iep_cp >= 9728 and iep_cp <= 10175 then
        give back yes
    end
    if iep_cp >= 8960 and iep_cp <= 9215 then
        give back yes
    end
    if iep_cp >= 11008 and iep_cp <= 11263 then
        give back yes
    end
    if iep_cp is 169 or iep_cp is 174 then
        give back yes
    end
    give back no
end
to grapheme_cluster_at(gca_bytes, gca_index)
    import BtopState
    // Decode one bounded grapheme cluster: regional-indicator pairs form one
    // flag, ZWJ joins emoji pictographs without adding extra cell widths, and
    // combining/variation marks attach to their base up to a bounded run.
    set gca_result to {ok: no, length: 1, width: 1, codepoints: 1, zeros: 0}
    if is_list(gca_bytes) is no or gca_index < 0 or gca_index >= length(gca_bytes) then
        give back gca_result
    end
    set gca_first to BtopState.decode_utf8_at_unchecked(gca_bytes, gca_index)
    if gca_first.ok is no then
        give back gca_result
    end
    set gca_first_cp to gca_first.codepoint
    if is_regional_indicator(gca_first_cp) is yes then
        set gca_next_index to gca_index + gca_first.length
        if gca_next_index < length(gca_bytes) then
            set gca_next to BtopState.decode_utf8_at_unchecked(gca_bytes, gca_next_index)
            if gca_next.ok is yes and is_regional_indicator(gca_next.codepoint) is yes then
                set gca_result.ok to yes
                set gca_result.length to gca_first.length + gca_next.length
                set gca_result.width to 2
                set gca_result.codepoints to 2
                give back gca_result
            end
        end
        set gca_result.ok to yes
        set gca_result.length to gca_first.length
        set gca_result.width to codepoint_cell_width(gca_first_cp)
        give back gca_result
    end
    set gca_width to codepoint_cell_width(gca_first_cp)
    set gca_scan to gca_index + gca_first.length
    set gca_codepoints to 1
    set gca_zeros to 0
    set gca_saw_vs16 to no
    set gca_saw_modifier to no
    set gca_saw_keycap to no
    set gca_join_pending to no
    set gca_prev_emoji to is_emoji_pictographic(gca_first_cp)
    while gca_scan < length(gca_bytes) and gca_zeros < CORE_MAX_GRAPHEME_EXTENDS
        set gca_decoded to BtopState.decode_utf8_at_unchecked(gca_bytes, gca_scan)
        if gca_decoded.ok is no then
            break
        end
        set gca_cp to gca_decoded.codepoint
        if gca_cp is 65039 then
            set gca_saw_vs16 to yes
            set gca_zeros to gca_zeros + 1
            set gca_codepoints to gca_codepoints + 1
            set gca_scan to gca_scan + gca_decoded.length
        else if gca_cp is 8205 then
            set gca_join_pending to yes
            set gca_zeros to gca_zeros + 1
            set gca_codepoints to gca_codepoints + 1
            set gca_scan to gca_scan + gca_decoded.length
        else if is_emoji_modifier(gca_cp) is yes then
            set gca_saw_modifier to yes
            set gca_zeros to gca_zeros + 1
            set gca_codepoints to gca_codepoints + 1
            set gca_scan to gca_scan + gca_decoded.length
        else if gca_cp is 8419 then
            set gca_saw_keycap to yes
            set gca_zeros to gca_zeros + 1
            set gca_codepoints to gca_codepoints + 1
            set gca_scan to gca_scan + gca_decoded.length
        else if codepoint_cell_width(gca_cp) is 0 then
            set gca_zeros to gca_zeros + 1
            set gca_codepoints to gca_codepoints + 1
            set gca_scan to gca_scan + gca_decoded.length
        else if gca_join_pending is yes and gca_prev_emoji is yes and is_emoji_pictographic(gca_cp) is yes then
            set gca_join_pending to no
            set gca_prev_emoji to yes
            set gca_zeros to gca_zeros + 1
            set gca_codepoints to gca_codepoints + 1
            set gca_scan to gca_scan + gca_decoded.length
        else
            break
        end
    end
    if gca_width is 0 and is_regional_indicator(gca_first_cp) is yes then
        set gca_width to 2
    end
    if gca_saw_vs16 is yes and gca_width is 1 and is_emoji_pictographic(gca_first_cp) is yes then
        set gca_width to 2
    end
    if gca_saw_modifier is yes and gca_width is 1 and is_emoji_pictographic(gca_first_cp) is yes then
        set gca_width to 2
    end
    if gca_saw_keycap is yes and is_keycap_base(gca_first_cp) is yes and gca_width < 2 then
        set gca_width to 2
    end
    set gca_result.ok to yes
    set gca_result.length to gca_scan - gca_index
    set gca_result.width to gca_width
    set gca_result.codepoints to gca_codepoints
    set gca_result.zeros to gca_zeros
    give back gca_result
end
to text_is_printable_ascii(tpa_value)
    import BtopState
    // Fast path for the overwhelmingly common plain-ASCII case: avoids the
    // per-codepoint Unicode table walk while preserving exact semantics.
    if is_text(tpa_value) is no then
        give back no
    end
    // Pre-cap by characters, then by real UTF-8 bytes BEFORE materializing
    // bytes so a hostile caller-supplied string cannot allocate an unbounded
    // byte list (or take an unbounded scan). Inputs beyond the display
    // sanitizer budget cannot be certified printable and fail closed.
    set tpa_bounded to tpa_value
    if length(tpa_bounded) > CORE_MAX_DISPLAY_SANITIZE_BYTES then
        give back no
    end
    set tpa_bounded to BtopState.truncate_text_bytes(tpa_bounded, CORE_MAX_DISPLAY_SANITIZE_BYTES)
    if length(tpa_bounded) is not length(tpa_value) then
        give back no
    end
    set tpa_bytes to bytes.from_text(tpa_bounded)
    for each tpa_byte in tpa_bytes
        if tpa_byte < 32 or tpa_byte > 126 then
            give back no
        end
    end
    give back yes
end
to text_is_printable_ascii_whitespace(tpaw_value)
    import BtopState
    // Single-pass ASCII check that also permits tokenizer whitespace
    // (space, tab, CR, LF) without building normalized copies of the input.
    if is_text(tpaw_value) is no then
        give back no
    end
    // Pre-cap before byte materialization; oversized input cannot be fully
    // verified and fails closed just like the strict printable-ASCII helper.
    if length(tpaw_value) > CORE_MAX_DISPLAY_SANITIZE_BYTES then
        give back no
    end
    set tpaw_bounded to BtopState.truncate_text_bytes(tpaw_value, CORE_MAX_DISPLAY_SANITIZE_BYTES)
    if length(tpaw_bounded) is not length(tpaw_value) then
        give back no
    end
    set tpaw_bytes to bytes.from_text(tpaw_bounded)
    for each tpaw_byte in tpaw_bytes
        if tpaw_byte is 9 or tpaw_byte is 10 or tpaw_byte is 13 then
            // allowed token separators
        else if tpaw_byte < 32 or tpaw_byte > 126 then
            give back no
        end
    end
    give back yes
end
to digits_to_number(dtn_text, dtn_max)
    // Fail closed on an invalid bound before any range comparison: NaN makes
    // `<`/`>` both false, and negative/non-number/non-integer maxima could
    // otherwise admit out-of-range values.
    if is_number(dtn_max) is no then
        give back nothing
    end
    if dtn_max is not dtn_max then
        give back nothing
    end
    if dtn_max > MAX_FINITE_NUMBER or dtn_max < 0 then
        give back nothing
    end
    if math.floor(dtn_max) is not dtn_max then
        give back nothing
    end
    if is_text(dtn_text) is no then
        give back nothing
    end
    if length(dtn_text) > 16 then
        give back nothing
    end
    if not regex.is_match(dtn_text, "\\A[0-9]+\\z") then
        give back nothing
    end
    // Compare the exact decimal token before to_number so values above
    // MAX_SAFE_INTEGER cannot be rounded back into range by binary floats.
    set dtn_strip to 0
    while dtn_strip < length(dtn_text) - 1 and text.slice(dtn_text, dtn_strip, 1) is "0"
        set dtn_strip to dtn_strip + 1
    end
    set dtn_digits to text.slice(dtn_text, dtn_strip, length(dtn_text) - dtn_strip)
    set dtn_limit to "9007199254740991"
    if length(dtn_digits) > length(dtn_limit) then
        give back nothing
    end
    if length(dtn_digits) is length(dtn_limit) then
        set dtn_bytes to bytes.from_text(dtn_digits)
        set dtn_limit_bytes to bytes.from_text(dtn_limit)
        set dtn_exceeds to no
        set dtn_j to 0
        while dtn_j < length(dtn_limit_bytes) and dtn_exceeds is no
            if dtn_bytes[dtn_j] > dtn_limit_bytes[dtn_j] then
                set dtn_exceeds to yes
            else if dtn_bytes[dtn_j] < dtn_limit_bytes[dtn_j] then
                set dtn_j to length(dtn_limit_bytes)
            end
            set dtn_j to dtn_j + 1
        end
        if dtn_exceeds is yes then
            give back nothing
        end
    end
    set dtn_number to nothing
    try
        set dtn_number to to_number(dtn_text)
    catch dtn_error
        set dtn_number to nothing
    end
    if dtn_number is nothing then
        give back nothing
    end
    if dtn_number is not dtn_number then
        give back nothing
    end
    if dtn_number < 0 or dtn_number > dtn_max then
        give back nothing
    end
    if math.floor(dtn_number) is not dtn_number then
        give back nothing
    end
    give back dtn_number
end
to canonical_core_name(ccn_value)
    // Single core-identity gate shared by /proc parsing, history dedupe, and
    // core lookup. Only cpu[0-9]{1,4} is an accepted identity; any leading-zero
    // padded ID (cpu00) stays distinct from cpu0 because /proc/stat reports
    // them as separate rows and core_name_slot assigns each a collision-free
    // key, so collapsing them would merge distinct rows. Invalid/non-text
    // input maps to "" so callers can reject it uniformly.
    if is_text(ccn_value) is no then
        give back ""
    end
    if is_core_name(ccn_value) is no then
        give back ""
    end
    give back ccn_value
end
to zwj_next_is_emoji(zne_bytes, zne_index)
    import BtopState
    // A ZWJ is only display-safe when it actually joins two emoji
    // pictographs (allowing an optional VS16 before the second pictograph).
    if zne_index < 0 or zne_index >= length(zne_bytes) then
        give back no
    end
    set zne_decoded to BtopState.decode_utf8_at_unchecked(zne_bytes, zne_index)
    set zne_guard to 0
    while zne_decoded.ok is yes and zne_decoded.codepoint is 65039 and zne_guard < 4
        set zne_index to zne_index + zne_decoded.length
        set zne_guard to zne_guard + 1
        if zne_index >= length(zne_bytes) then
            give back no
        end
        set zne_decoded to BtopState.decode_utf8_at_unchecked(zne_bytes, zne_index)
    end
    if zne_decoded.ok is no then
        give back no
    end
    give back is_emoji_pictographic(zne_decoded.codepoint)
end
to is_display_control_codepoint(idcc_bytes, idcc_index, idcc_decoded, idcc_prev_emoji)
    import BtopState
    // Display-safe control predicate: C0/C1, separators and all Cf codepoints
    // are controls except U+200D when it joins emoji pictographs. A lone or
    // non-emoji ZWJ remains a control and must be replaced.
    if idcc_decoded.ok is no then
        give back yes
    end
    if idcc_decoded.codepoint is 8205 then
        if idcc_prev_emoji is yes and zwj_next_is_emoji(idcc_bytes, idcc_index + idcc_decoded.length) is yes then
            give back no
        end
        give back yes
    end
    give back BtopState.is_control_codepoint(idcc_decoded.codepoint)
end
to display_text_has_control_chars(dthc_value)
    import BtopState
    if is_text(dthc_value) is no then
        give back no
    end
    // Pre-cap by characters and UTF-8 bytes before bytes.from_text so a
    // hostile oversized string cannot force unbounded byte materialization
    // or scans. Truncated input fails closed because the suffix cannot be
    // proven control-free.
    if length(dthc_value) > CORE_MAX_DISPLAY_SANITIZE_BYTES then
        give back yes
    end
    set dthc_bounded to BtopState.truncate_text_bytes(dthc_value, CORE_MAX_DISPLAY_SANITIZE_BYTES)
    if length(dthc_bounded) is not length(dthc_value) then
        give back yes
    end
    if text_is_printable_ascii(dthc_bounded) is yes then
        give back no
    end
    set dthc_bytes to bytes.from_text(dthc_bounded)
    set dthc_index to 0
    set dthc_prev_emoji to no
    while dthc_index < length(dthc_bytes)
        set dthc_decoded to BtopState.decode_utf8_at_unchecked(dthc_bytes, dthc_index)
        if dthc_decoded.ok is no then
            give back yes
        end
        if is_display_control_codepoint(dthc_bytes, dthc_index, dthc_decoded, dthc_prev_emoji) is yes then
            give back yes
        end
        set dthc_cp to dthc_decoded.codepoint
        if is_emoji_pictographic(dthc_cp) is yes then
            set dthc_prev_emoji to yes
        else if dthc_cp is 65039 or is_emoji_modifier(dthc_cp) is yes or dthc_cp is 8419 or codepoint_cell_width(dthc_cp) is 0 then
            // Attach marks keep the preceding emoji base eligible for a ZWJ.
        else
            set dthc_prev_emoji to no
        end
        set dthc_index to dthc_index + dthc_decoded.length
    end
    give back no
end
to display_has_control_chars(hcc_value)
    import BtopState
    // Display-policy predicate: fail closed on wrong types, then allow ZWJ
    // only inside well-formed emoji clusters. Strict input gates must call
    // BtopState.state_has_control_chars explicitly instead of relying on this.
    if is_text(hcc_value) is no then
        give back yes
    end
    give back display_text_has_control_chars(hcc_value)
end
to sanitize_display_text_preserving_zwj(sdpz_value)
    import BtopState
    if is_text(sdpz_value) is no then
        give back ""
    end
    if length(sdpz_value) <= CORE_MAX_DISPLAY_SANITIZE_BYTES and text_is_printable_ascii(sdpz_value) is yes then
        give back sdpz_value
    end
    // Display truncation keeps U+200D ZERO WIDTH JOINER so emoji grapheme
    // clusters survive; every other control/format codepoint still becomes ?.
    set sdpz_raw to sdpz_value
    if length(sdpz_raw) > CORE_MAX_DISPLAY_SANITIZE_BYTES then
        set sdpz_raw to text.slice(sdpz_raw, 0, CORE_MAX_DISPLAY_SANITIZE_BYTES)
    end
    // Cap by real UTF-8 bytes before bytes.from_text so astral input cannot
    // allocate ~4x the documented byte boundary transiently.
    set sdpz_raw to BtopState.truncate_text_bytes(sdpz_raw, CORE_MAX_DISPLAY_SANITIZE_BYTES)
    // Decode once and scan with explicit byte accounting. Output is built in
    // bounded batches and joined once so a hostile astral stream cannot make
    // per-byte list appends quadratic.
    set sdpz_bytes to bytes.from_text(sdpz_raw)
    set sdpz_chunks to []
    set sdpz_batch to []
    set sdpz_out_count to 0
    set sdpz_index to 0
    set sdpz_prev_emoji to no
    while sdpz_index < length(sdpz_bytes) and sdpz_out_count < CORE_MAX_DISPLAY_SANITIZE_BYTES
        set sdpz_decoded to BtopState.decode_utf8_at_unchecked(sdpz_bytes, sdpz_index)
        if sdpz_decoded.ok is no then
            set sdpz_batch to push(sdpz_batch, 63)
            set sdpz_out_count to sdpz_out_count + 1
            set sdpz_prev_emoji to no
            set sdpz_index to sdpz_index + 1
        else if is_display_control_codepoint(sdpz_bytes, sdpz_index, sdpz_decoded, sdpz_prev_emoji) is yes then
            set sdpz_batch to push(sdpz_batch, 63)
            set sdpz_out_count to sdpz_out_count + 1
            set sdpz_prev_emoji to no
            set sdpz_index to sdpz_index + sdpz_decoded.length
        else
            if sdpz_out_count + sdpz_decoded.length > CORE_MAX_DISPLAY_SANITIZE_BYTES then
                break
            end
            set sdpz_seq to 0
            while sdpz_seq < sdpz_decoded.length
                set sdpz_batch to push(sdpz_batch, sdpz_bytes[sdpz_index + sdpz_seq])
                set sdpz_seq to sdpz_seq + 1
            end
            set sdpz_out_count to sdpz_out_count + sdpz_decoded.length
            set sdpz_cp to sdpz_decoded.codepoint
            if is_emoji_pictographic(sdpz_cp) is yes then
                set sdpz_prev_emoji to yes
            else if sdpz_cp is 65039 or is_emoji_modifier(sdpz_cp) is yes or sdpz_cp is 8419 or codepoint_cell_width(sdpz_cp) is 0 then
                // keep prior emoji base eligibility across attached marks
            else
                set sdpz_prev_emoji to no
            end
            set sdpz_index to sdpz_index + sdpz_decoded.length
        end
        if length(sdpz_batch) >= 256 then
            set sdpz_chunks to push(sdpz_chunks, bytes.text(sdpz_batch))
            set sdpz_batch to []
        end
    end
    if length(sdpz_batch) > 0 then
        set sdpz_chunks to push(sdpz_chunks, bytes.text(sdpz_batch))
    end
    give back text.join(sdpz_chunks, "")
end
to sanitize_display_text(sdt_value)
    import BtopState
    // Display sanitization shares the exact grapheme/ZWJ rules used by
    // display_text_width and display_has_control_chars: well-formed emoji ZWJ clusters
    // survive, while lone/non-emoji ZWJ and every other Cf/C0/C1 control become
    // '?'. State-only sanitization (checkpoint text) stays strict in
    // BtopState.sanitize_state_text.
    give back sanitize_display_text_preserving_zwj(sdt_value)
end
to display_text_width(dtw_value)
    import BtopState
    if is_text(dtw_value) is no then
        give back 0
    end
    // Inputs beyond the display sanitizer byte budget cannot be measured
    // accurately within bounded work. Fail closed with an overflow sentinel
    // greater than every renderable width (instead of silently reporting a
    // truncated prefix width that could appear to fit layout bounds), matching
    // display_text_has_control_chars which also fails closed on oversized text.
    if length(dtw_value) > CORE_MAX_DISPLAY_SANITIZE_BYTES then
        give back CORE_MAX_DISPLAY_SANITIZE_BYTES + 1
    end
    set dtw_bounded to BtopState.truncate_text_bytes(dtw_value, CORE_MAX_DISPLAY_SANITIZE_BYTES)
    if length(dtw_bounded) is not length(dtw_value) then
        give back CORE_MAX_DISPLAY_SANITIZE_BYTES + 1
    end
    if text_is_printable_ascii(dtw_bounded) is yes then
        give back length(dtw_bounded)
    end
    // Share the display sanitizer predicate with rendering and truncation:
    // every rejected control (C0/C1/Cf) and every lone, trailing, or
    // non-joining ZWJ becomes a one-cell `?`. Measuring the sanitized text
    // guarantees display_text_width(raw) equals the width of the rendered
    // sanitized output instead of reporting zero cells for replaced controls.
    set dtw_safe to sanitize_display_text_preserving_zwj(dtw_bounded)
    if length(dtw_safe) is 0 then
        give back 0
    end
    if text_is_printable_ascii(dtw_safe) is yes then
        give back length(dtw_safe)
    end
    set dtw_bytes to bytes.from_text(dtw_safe)
    set dtw_index to 0
    set dtw_width to 0
    while dtw_index < length(dtw_bytes)
        set dtw_cluster to grapheme_cluster_at(dtw_bytes, dtw_index)
        if dtw_cluster.ok is no then
            // Invalid continuation bytes display as one replacement cell each
            // and must never consume the following valid character.
            set dtw_width to dtw_width + 1
            set dtw_index to dtw_index + 1
        else
            set dtw_width to dtw_width + dtw_cluster.width
            set dtw_index to dtw_index + dtw_cluster.length
        end
    end
    give back dtw_width
end
to is_csv_leading_blank_at(clb_bytes, clb_index)
    import BtopState
    // Single shared leading-padding predicate for CSV trimming and
    // formula-trigger scanning: Unicode whitespace separators (including
    // U+00A0 NBSP) and Unicode format controls are removable padding before a
    // cell or formula trigger. This is intentionally broader than terminal
    // cell width, where NBSP counts as one visible cell; both CSV scans below
    // call this helper so trimming and trigger detection cannot diverge.
    if BtopState.is_format_control_at(clb_bytes, clb_index) is yes then
        give back yes
    end
    // Zero-width non-Cf characters (combining marks, variation selectors,
    // Hangul fillers) can also hide a leading formula trigger, so treat them
    // as removable leading padding alongside Cf controls and whitespace.
    if BtopState.utf8_valid_at(clb_bytes, clb_index) is yes then
        set clb_cp to BtopState.utf8_codepoint_at(clb_bytes, clb_index)
        if clb_cp >= 768 and codepoint_cell_width(clb_cp) is 0 then
            give back yes
        end
    end
    give back is_unicode_whitespace_at(clb_bytes, clb_index)
end
to sanitize_csv_text_status(sct_value)
    import BtopState
    if is_text(sct_value) is no then
        give back {text: "", truncated: no}
    end
    // Bound characters before byte materialization, then bound real UTF-8
    // bytes so hostile input never scans an unbounded string. Output bytes
    // are never larger than sanitized input bytes by construction. Truncation
    // is surfaced through the returned status record so callers are never
    // silently handed a shortened cell.
    set sct_truncated to no
    set sct_raw to sct_value
    if length(sct_raw) > CORE_MAX_DISPLAY_SANITIZE_BYTES then
        set sct_raw to text.slice(sct_raw, 0, CORE_MAX_DISPLAY_SANITIZE_BYTES)
        set sct_truncated to yes
    end
    set sct_bounded to BtopState.truncate_text_bytes(sct_raw, CORE_MAX_DISPLAY_SANITIZE_BYTES)
    if sct_bounded is not sct_raw then
        set sct_truncated to yes
    end
    set sct_raw to sct_bounded
    // Single CSV sanitizer: trim leading Unicode whitespace and format
    // controls (BOM, bidi, zero-width) before control sanitization and
    // formula neutralization so callers cannot bypass the guard with padding.
    set sct_trim_bytes to bytes.from_text(sct_raw)
    set sct_trim_pos to 0
    set sct_trim_start to 0
    set sct_trim_leading to yes
    while sct_trim_pos < length(sct_trim_bytes) and sct_trim_leading is yes
        set sct_trim_byte to sct_trim_bytes[sct_trim_pos]
        if is_csv_leading_blank_at(sct_trim_bytes, sct_trim_pos) is yes then
            set sct_trim_len to BtopState.utf8_sequence_length(sct_trim_byte)
            if sct_trim_len < 1 then
                set sct_trim_len to 1
            end
            set sct_trim_pos to sct_trim_pos + sct_trim_len
            set sct_trim_start to sct_trim_pos
        else
            set sct_trim_leading to no
        end
    end
    if sct_trim_start > 0 then
        set sct_trimmed to []
        set sct_trim_index to sct_trim_start
        while sct_trim_index < length(sct_trim_bytes)
            set sct_trimmed to push(sct_trimmed, sct_trim_bytes[sct_trim_index])
            set sct_trim_index to sct_trim_index + 1
        end
        set sct_raw to bytes.text(sct_trimmed)
    end
    set sct_bytes to bytes.from_text(sct_raw)
    set sct_out to []
    set sct_index to 0
    while sct_index < length(sct_bytes)
        set sct_byte to sct_bytes[sct_index]
        if BtopState.is_format_control_at(sct_bytes, sct_index) is yes then
            set sct_out to push(sct_out, 63)
            set sct_len to BtopState.utf8_sequence_length(sct_byte)
            if sct_len < 1 then
                set sct_len to 1
            end
            set sct_index to sct_index + sct_len
        else if sct_byte < 32 or sct_byte is 127 then
            // CR/LF/TAB (and every other C0/DEL) are neutralized rather than
            // emitted raw into CSV cells, preventing row/formula injection.
            set sct_out to push(sct_out, 63)
            set sct_index to sct_index + 1
        else if sct_byte is 194 then
            set sct_next to 0
            if sct_index + 1 < length(sct_bytes) then
                set sct_next to sct_bytes[sct_index + 1]
            end
            if sct_index + 1 < length(sct_bytes) and sct_next >= 128 and sct_next <= 159 then
                // C1 controls, including U+0085 NEL (C2 85), are row breaks
                // in some CSV/spreadsheet parsers and must be neutralized.
                set sct_out to push(sct_out, 63)
                set sct_index to sct_index + 2
            else if BtopState.utf8_valid_at(sct_bytes, sct_index) is yes then
                set sct_length to BtopState.utf8_sequence_length(sct_byte)
                set sct_seq to 0
                while sct_seq < sct_length
                    set sct_out to push(sct_out, sct_bytes[sct_index + sct_seq])
                    set sct_seq to sct_seq + 1
                end
                set sct_index to sct_index + sct_length
            else
                set sct_out to push(sct_out, 63)
                set sct_index to sct_index + 1
            end
        else if sct_byte is 226 and sct_index + 2 < length(sct_bytes) then
            set sct_b2 to sct_bytes[sct_index + 1]
            set sct_b3 to sct_bytes[sct_index + 2]
            set sct_bidi to no
            if sct_b2 is 128 then
                // U+2028 LINE SEPARATOR (E2 80 A8), U+2029 PARAGRAPH SEPARATOR
                // (E2 80 A9) and the U+202A..U+202E bidi overrides.
                if sct_b3 >= 168 and sct_b3 <= 174 then
                    set sct_bidi to yes
                end
            end
            if sct_b2 is 129 then
                if sct_b3 >= 166 and sct_b3 <= 169 then
                    set sct_bidi to yes
                end
            end
            if sct_bidi is yes then
                set sct_out to push(sct_out, 63)
                set sct_index to sct_index + 3
            else if BtopState.utf8_valid_at(sct_bytes, sct_index) is yes then
                set sct_length to BtopState.utf8_sequence_length(sct_byte)
                set sct_seq to 0
                while sct_seq < sct_length
                    set sct_out to push(sct_out, sct_bytes[sct_index + sct_seq])
                    set sct_seq to sct_seq + 1
                end
                set sct_index to sct_index + sct_length
            else
                set sct_out to push(sct_out, 63)
                set sct_index to sct_index + 1
            end
        else if sct_byte >= 128 then
            if BtopState.utf8_valid_at(sct_bytes, sct_index) is yes then
                set sct_length to BtopState.utf8_sequence_length(sct_byte)
                set sct_seq to 0
                while sct_seq < sct_length
                    set sct_out to push(sct_out, sct_bytes[sct_index + sct_seq])
                    set sct_seq to sct_seq + 1
                end
                set sct_index to sct_index + sct_length
            else
                set sct_out to push(sct_out, 63)
                set sct_index to sct_index + 1
            end
        else
            set sct_out to push(sct_out, sct_byte)
            set sct_index to sct_index + 1
        end
    end
    set sct_text to bytes.text(sct_out)
    // Neutralize spreadsheet formula triggers after skipping leading
    // whitespace/format controls, then quote/escape the cell so commas and
    // quotes cannot break out into another column/row. This makes direct
    // sanitize_csv_text callers safe, not just csv_escape.
    set sct_text_bytes to bytes.from_text(sct_text)
    set sct_trigger_index to nothing
    set sct_scan to 0
    while sct_scan < length(sct_text_bytes)
        if is_csv_leading_blank_at(sct_text_bytes, sct_scan) is yes then
            set sct_len to BtopState.utf8_sequence_length(sct_text_bytes[sct_scan])
            if sct_len < 1 then
                set sct_len to 1
            end
            set sct_scan to sct_scan + sct_len
        else
            set sct_trigger_index to sct_scan
            set sct_scan to length(sct_text_bytes)
        end
    end
    if sct_trigger_index is not nothing then
        set sct_trigger to BtopState.utf8_codepoint_at(sct_text_bytes, sct_trigger_index)
        // Spreadsheet formula triggers and their fullwidth/sign variants:
        // = + - @ | U+2212 minus, U+FF0B/FF0D/FF1D/FF20/FF5C.
        if sct_trigger is 61 or sct_trigger is 43 or sct_trigger is 45 or sct_trigger is 64 or sct_trigger is 124 or sct_trigger is 8722 or sct_trigger is 65291 or sct_trigger is 65293 or sct_trigger is 65309 or sct_trigger is 65312 or sct_trigger is 65372 then
            set sct_text to "'" + sct_text
        end
    end
    set sct_text to text.replace(sct_text, "\"", "\"\"")
    // Quote every cell that contains a comma, semicolon, quote, or line break.
    // Semicolon is a spreadsheet delimiter in many locales; leaving it raw
    // would let a cell split into a second field that starts with a formula
    // trigger (for example ";=cmd"). Quoting keeps the delimiter inside one
    // field, so delimiter and formula neutralization compose.
    if text.contains(sct_text, ",") or text.contains(sct_text, ";") or text.contains(sct_text, "\"") or text.contains(sct_text, "\n") or text.contains(sct_text, "\r") then
        give back {text: "\"" + sct_text + "\"", truncated: sct_truncated}
    end
    give back {text: sct_text, truncated: sct_truncated}
end
to sanitize_csv_text(sct_value)
    give back sanitize_csv_text_status(sct_value).text
end
to number_or(nor_value, nor_fallback)
    import BtopState
    if is_number(nor_value) then
        if nor_value is not nor_value then
            give back nor_fallback
        end
        if nor_value > MAX_FINITE_NUMBER or nor_value < -MAX_FINITE_NUMBER then
            give back nor_fallback
        end
        if nor_value > MAX_SANE_PROC_NUMBER or nor_value < -MAX_SANE_PROC_NUMBER then
            give back nor_fallback
        end
        give back nor_value
    end
    if is_text(nor_value) is no then
        give back nor_fallback
    end
    if length(nor_value) > MAX_NUMBER_TEXT_LENGTH then
        give back nor_fallback
    end
    if BtopState.state_has_control_chars(nor_value) is yes then
        give back nor_fallback
    end
    set nor_text to text.trim(nor_value)
    if length(nor_text) > MAX_NUMBER_TEXT_LENGTH then
        give back nor_fallback
    end
    if regex.is_match(nor_text, "\\A-?[0-9]+(\\.[0-9]+)?\\z") then
        set nor_number to nothing
        try
            set nor_number to to_number(nor_text)
        catch nor_error
            set nor_number to nothing
        end
        if nor_number is nothing then
            give back nor_fallback
        end
        if nor_number is not nor_number then
            give back nor_fallback
        end
        if BtopState.decimal_token_exceeds_safe(nor_text) is yes then
            give back nor_fallback
        end
        if BtopState.decimal_token_precision_exceeds(nor_text) is yes then
            give back nor_fallback
        end
        if nor_number > MAX_FINITE_NUMBER or nor_number < -MAX_FINITE_NUMBER then
            give back nor_fallback
        end
        if nor_number > MAX_SANE_PROC_NUMBER or nor_number < -MAX_SANE_PROC_NUMBER then
            give back nor_fallback
        end
        give back nor_number
    end
    give back nor_fallback
end
to nonnegative(nng_value)
    // Fail closed for non-numeric, NaN, and +/-Infinity inputs: comparisons
    // with NaN are false, so the old `< 0` guard would have returned NaN and
    // poisoned downstream render/history arithmetic.
    if is_number(nng_value) is no then
        give back 0
    end
    if nng_value is not nng_value then
        give back 0
    end
    if nng_value > MAX_FINITE_NUMBER or nng_value < -MAX_FINITE_NUMBER then
        give back 0
    end
    if nng_value < 0 then
        give back 0
    end
    give back nng_value
end
to is_task_counts(itc_value)
    if is_text(itc_value) is no then
        give back no
    end
    if length(itc_value) > MAX_NUMBER_TEXT_LENGTH * 2 + 1 then
        give back no
    end
    give back regex.is_match(itc_value, "\\A[0-9]+/[0-9]+\\z")
end
to bytes_to_text_safe_status(btst_bytes)
    import BtopState
    // Convert a byte slice to text without ever raising on malformed UTF-8:
    // each invalid byte advances exactly one byte and becomes '?', matching
    // the display sanitizer's one-byte fail-closed policy. The input is capped
    // before any scanning/copying; valid UTF-8 uses the native fast path and
    // malformed input emits fixed-size chunks to avoid quadratic allocation.
    // A cut at CORE_MAX_PROC_BYTES is surfaced as truncated: yes and decoded
    // through the rejecting byte-wise path so a split multibyte tail cannot
    // be silently accepted (callers such as split_lines_status fail closed).
    set btst_status to {text: "", truncated: no}
    if is_list(btst_bytes) is no then
        give back btst_status
    end
    set btst_limit to length(btst_bytes)
    if btst_limit > CORE_MAX_PROC_BYTES then
        set btst_limit to CORE_MAX_PROC_BYTES
        set btst_status.truncated to yes
    end
    set btst_prefix to btst_bytes
    if btst_limit < length(btst_bytes) then
        set btst_prefix to take(btst_bytes, btst_limit)
    end
    // Validate every byte element up front (bounded by the scan prefix) so
    // malformed lists such as [["x"]] fail closed instead of raising runtime
    // errors in comparison/index operations below.
    if BtopState.byte_list_prefix_valid(btst_prefix, btst_limit) is no then
        set btst_status.truncated to yes
        give back btst_status
    end
    // An incomplete multibyte sequence at the end of the prefix means the
    // input/tail was cut mid-codepoint (even when within the byte cap).
    // Mark truncation so callers fail closed instead of accepting a '?' tail.
    set btst_tail_len to length(btst_prefix)
    if btst_tail_len > 0 then
        set btst_tail_i to btst_tail_len - 1
        set btst_tail_checked to 0
        set btst_tail_lead to -1
        while btst_tail_i >= 0 and btst_tail_checked < 4
            set btst_tail_byte to btst_prefix[btst_tail_i]
            if btst_tail_byte >= 128 and btst_tail_byte <= 191 then
                set btst_tail_i to btst_tail_i - 1
                set btst_tail_checked to btst_tail_checked + 1
            else
                if btst_tail_byte >= 194 and btst_tail_byte <= 244 then
                    set btst_tail_lead to btst_tail_i
                end
                set btst_tail_i to -1
            end
        end
        if btst_tail_lead >= 0 then
            set btst_tail_need to BtopState.utf8_sequence_length(btst_prefix[btst_tail_lead])
            if btst_tail_need < 1 then
                set btst_tail_need to 1
            end
            if btst_tail_lead + btst_tail_need > btst_tail_len then
                set btst_status.truncated to yes
            end
        end
    end
    try
        set btst_status.text to bytes.text(btst_prefix)
        give back btst_status
    catch btst_valid_problem
        // An incomplete/malformed tail falls through to the byte-wise
        // replacement decoder below; truncation remains marked when a cut
        // occurred or the trailing sequence was incomplete.
    end
    set btst_chunks to []
    set btst_batch to []
    set btst_index to 0
    // Chunk the byte-wise fallback scan below the interpreter per-loop
    // iteration ceiling so a full 1 MB malformed proc input is decoded
    // instead of raising a runtime loop-cap error.
    while btst_index < btst_limit
        set btst_chunk_end to btst_index + 500000
        if btst_chunk_end > btst_limit then
            set btst_chunk_end to btst_limit
        end
        while btst_index < btst_chunk_end
            // Fast inline handling for ASCII and invalid lead bytes avoids a
            // per-byte function call on hostile malformed megabyte payloads.
            set btst_byte to btst_prefix[btst_index]
            if btst_byte < 128 then
                set btst_batch to push(btst_batch, btst_byte)
                set btst_index to btst_index + 1
            else if btst_byte < 194 or btst_byte > 244 then
                set btst_batch to push(btst_batch, 63)
                set btst_index to btst_index + 1
            else
                set btst_decoded to BtopState.decode_utf8_at_unchecked(btst_prefix, btst_index)
                if btst_decoded.ok is yes and btst_index + btst_decoded.length <= btst_limit then
                    set btst_seq to 0
                    while btst_seq < btst_decoded.length
                        set btst_batch to push(btst_batch, btst_prefix[btst_index + btst_seq])
                        set btst_seq to btst_seq + 1
                    end
                    set btst_index to btst_index + btst_decoded.length
                else
                    set btst_batch to push(btst_batch, 63)
                    set btst_index to btst_index + 1
                end
            end
            if length(btst_batch) >= 64 then
                set btst_chunks to push(btst_chunks, bytes.text(btst_batch))
                set btst_batch to []
            end
        end
    end
    if length(btst_batch) > 0 then
        set btst_chunks to push(btst_chunks, bytes.text(btst_batch))
    end
    set btst_status.text to text.join(btst_chunks, "")
    give back btst_status
end
to bytes_to_text_safe(btst_bytes)
    give back bytes_to_text_safe_status(btst_bytes).text
end
// Recursively split a bounded byte prefix into at most slsb_budget lines.
// Each split is made near the byte midpoint, so the take()/skip() slices copy
// each input byte O(log lines) times instead of re-copying the whole unread
// suffix for every line (the previous O(lines x bytes) behavior). A segment
// with no newline is returned directly without copying. slsb_hard_end marks a
// segment whose trailing (possibly empty) segment is terminated by an external
// newline, so an exhausted budget still reports it as unconsumed input.
to split_line_segments_bounded(slsb_seg, slsb_budget, slsb_hard_end)
    import BtopState
    // Single shared midpoint LF splitter lives in BtopState so core /proc and
    // state checkpoint parsers cannot drift on loop caps or hard-end semantics.
    give back BtopState.split_line_segments_bounded(slsb_seg, slsb_budget, slsb_hard_end)
end
to split_lines_bytes(slnb_value)
    import BtopState
    // Split directly on LF bytes so line boundaries never depend on a
    // character offset derived from UTF-8 lead-byte guesses. Malformed input
    // is preserved byte-for-byte in the returned byte lines. Both the byte
    // window and the line list are bounded during scanning: no text.split or
    // whole-input list materialization happens before the caps are applied.
    set slnb_result to {lines: [], truncated: no}
    if is_list(slnb_value) is no then
        give back slnb_result
    end
    if length(slnb_value) is 0 then
        set slnb_result.lines to [[]]
        give back slnb_result
    end
    set slnb_total to length(slnb_value)
    set slnb_scan_limit to slnb_total
    if slnb_scan_limit > CORE_MAX_PROC_BYTES then
        set slnb_scan_limit to CORE_MAX_PROC_BYTES
        set slnb_result.truncated to yes
    end
    set slnb_prefix to slnb_value
    if slnb_scan_limit < slnb_total then
        set slnb_prefix to take(slnb_value, slnb_scan_limit)
    end
    // Validate every byte element within the scan prefix before any byte
    // comparison so heterogeneous/out-of-range lists fail closed cleanly.
    if BtopState.byte_list_prefix_valid(slnb_prefix, slnb_scan_limit) is no then
        set slnb_result.truncated to yes
        give back slnb_result
    end
    // Bounded LF split via midpoint recursion: each input byte is copied
    // O(log lines) times instead of O(lines x bytes) suffix copies.
    set slnb_seg_result to split_line_segments_bounded(slnb_prefix, CORE_MAX_PROC_LINES, no)
    set slnb_out to slnb_seg_result.lines
    if slnb_seg_result.remaining is yes then
        set slnb_result.truncated to yes
    end
    set slnb_result.lines to slnb_out
    give back slnb_result
end
to split_lines_status(sls_value)
    import BtopState
    set sls_result to {lines: [], truncated: no}
    if is_list(sls_value) is yes then
        set sls_byte_result to split_lines_bytes(sls_value)
        set sls_out to []
        for each sls_line_bytes in sls_byte_result.lines
            set sls_line_status to bytes_to_text_safe_status(sls_line_bytes)
            set sls_out to push(sls_out, sls_line_status.text)
            if sls_line_status.truncated is yes then
                set sls_byte_result.truncated to yes
            end
        end
        set sls_result.lines to sls_out
        set sls_result.truncated to sls_byte_result.truncated
        give back sls_result
    end
    if is_text(sls_value) is no then
        give back sls_result
    end
    if length(sls_value) is 0 then
        set sls_result.lines to [""]
        give back sls_result
    end
    // Bound the input before any split/byte materialization so an unbounded
    // attacker string cannot force full-copy splitting ahead of line limits.
    set sls_input to sls_value
    set sls_input_truncated to no
    if length(sls_input) > CORE_MAX_PROC_BYTES then
        set sls_input to text.slice(sls_input, 0, CORE_MAX_PROC_BYTES)
        set sls_input_truncated to yes
    end
    // Apply the UTF-8 byte cap in bounded character windows BEFORE calling
    // bytes.from_text on the whole input (astral text can be 4x character
    // count; materializing first would allocate ~4 MB for a 1M-char flood).
    set sls_bounded to BtopState.truncate_text_bytes(sls_input, CORE_MAX_PROC_BYTES)
    if length(sls_bounded) is not length(sls_input) then
        set sls_input to sls_bounded
        set sls_input_truncated to yes
    end
    set sls_input_bytes to bytes.from_text(sls_input)
    if length(sls_input_bytes) > CORE_MAX_PROC_BYTES then
        set sls_input to BtopState.truncate_text_bytes(sls_input, CORE_MAX_PROC_BYTES)
        set sls_input_truncated to yes
        set sls_input_bytes to bytes.from_text(sls_input)
    end
    // Route the text path through the same bounded LF splitter as the byte
    // path. A native text.split() would materialize one string element per
    // newline (up to ~1,000,001 for a 1 MB flood) before the line cap trims
    // the list, so the split itself must be budgeted. The capped bytes are
    // valid UTF-8, so decoding each emitted line is lossless and preserves the
    // exact-at-cap semantics: 8192 terminated lines are kept untruncated and
    // anything beyond reports truncated.
    set sls_byte_split to split_lines_bytes(sls_input_bytes)
    set sls_out to []
    for each sls_line_bytes in sls_byte_split.lines
        set sls_line_status to bytes_to_text_safe_status(sls_line_bytes)
        set sls_out to push(sls_out, sls_line_status.text)
        if sls_line_status.truncated is yes then
            set sls_byte_split.truncated to yes
        end
    end
    set sls_result.lines to sls_out
    set sls_result.truncated to sls_byte_split.truncated
    if sls_input_truncated is yes then
        set sls_result.truncated to yes
    end
    give back sls_result
end
to split_lines_text(sln_value)
    give back split_lines_status(sln_value).lines
end
to split_words_status(sws_value)
    set sws_result to {words: [], truncated: no}
    if is_text(sws_value) is no then
        give back sws_result
    end
    // Bounded single-pass byte scanner: no whole-buffer regex split and
    // explicit caps on scanned bytes, token count, and token bytes so hostile
    // multibyte whitespace-separated payloads cannot amplify memory or mix
    // character offsets with byte caps. Pre-cap characters before byte
    // materialization and text normalization so an unbounded caller string
    // cannot allocate multiple full-size copies first. Truncation is reported
    // to the caller instead of silently accepting a partial token stream:
    // /proc parsers must fail closed when a token or scan window was cut.
    set sws_source to sws_value
    if length(sws_source) > CORE_MAX_WORD_SCAN_CHARS then
        set sws_source to text.slice(sws_source, 0, CORE_MAX_WORD_SCAN_CHARS)
        set sws_result.truncated to yes
    end
    set sws_bytes to bytes.from_text(sws_source)
    set sws_ascii to text_is_printable_ascii_whitespace(sws_source)
    set sws_scan_len to length(sws_bytes)
    if sws_scan_len > CORE_MAX_WORD_SCAN_CHARS then
        set sws_scan_len to CORE_MAX_WORD_SCAN_CHARS
        set sws_result.truncated to yes
    end
    set sws_out to []
    set sws_index to 0
    set sws_token_start to 0
    set sws_in_token to no
    while sws_index < sws_scan_len and length(sws_out) < CORE_MAX_WORD_TOKENS
        set sws_byte to sws_bytes[sws_index]
        set sws_is_space to sws_byte is 32 or sws_byte is 9 or sws_byte is 13 or sws_byte is 10
        if sws_is_space is yes then
            if sws_in_token is yes then
                set sws_token_len to sws_index - sws_token_start
                if sws_token_len > CORE_MAX_WORD_LENGTH then
                    set sws_token_len to CORE_MAX_WORD_LENGTH
                    set sws_result.truncated to yes
                end
                if sws_ascii is yes then
                    set sws_out to push(sws_out, text.slice(sws_source, sws_token_start, sws_token_len))
                else
                    set sws_token_bytes to []
                    set sws_token_i to 0
                    while sws_token_i < sws_token_len
                        set sws_token_bytes to push(sws_token_bytes, sws_bytes[sws_token_start + sws_token_i])
                        set sws_token_i to sws_token_i + 1
                    end
                    set sws_token_status to bytes_to_text_safe_status(sws_token_bytes)
                    set sws_out to push(sws_out, sws_token_status.text)
                    if sws_token_status.truncated is yes then
                        set sws_result.truncated to yes
                    end
                end
                set sws_in_token to no
            end
        else if sws_in_token is no then
            set sws_token_start to sws_index
            set sws_in_token to yes
        end
        set sws_index to sws_index + 1
    end
    if sws_in_token is yes and length(sws_out) < CORE_MAX_WORD_TOKENS then
        set sws_token_len to sws_scan_len - sws_token_start
        if sws_token_len > CORE_MAX_WORD_LENGTH then
            set sws_token_len to CORE_MAX_WORD_LENGTH
            set sws_result.truncated to yes
        end
        if sws_ascii is yes then
            set sws_out to push(sws_out, text.slice(sws_source, sws_token_start, sws_token_len))
        else
            set sws_token_bytes to []
            set sws_token_i to 0
            while sws_token_i < sws_token_len
                set sws_token_bytes to push(sws_token_bytes, sws_bytes[sws_token_start + sws_token_i])
                set sws_token_i to sws_token_i + 1
            end
            set sws_token_status to bytes_to_text_safe_status(sws_token_bytes)
            set sws_out to push(sws_out, sws_token_status.text)
            if sws_token_status.truncated is yes then
                set sws_result.truncated to yes
            end
        end
    else if sws_in_token is yes then
        set sws_result.truncated to yes
    end
    // Any non-whitespace byte beyond the scan window means the token stream
    // was cut even though the loop ended on the byte budget.
    if sws_scan_len < length(sws_bytes) and sws_index < length(sws_bytes) then
        set sws_result.truncated to yes
    end
    if length(sws_out) >= CORE_MAX_WORD_TOKENS and sws_index < length(sws_bytes) then
        // Token budget reached: only trailing whitespace is harmless. Probe
        // the bounded unread suffix and flag truncation only for a real token.
        set sws_probe to sws_index
        while sws_probe < sws_scan_len
            set sws_probe_byte to sws_bytes[sws_probe]
            if sws_probe_byte is 32 or sws_probe_byte is 9 or sws_probe_byte is 13 or sws_probe_byte is 10 then
                set sws_probe to sws_probe + 1
            else
                set sws_result.truncated to yes
                set sws_probe to sws_scan_len
            end
        end
        if sws_scan_len < length(sws_bytes) then
            set sws_result.truncated to yes
        end
    end
    set sws_result.words to sws_out
    give back sws_result
end
to split_words(swd_value)
    give back split_words_status(swd_value).words
end
to has_negative_number(hnn_text)
    import BtopState
    if is_text(hnn_text) is no then
        give back no
    end
    // Pre-cap by characters, then by real UTF-8 bytes BEFORE materializing
    // bytes, exactly like split_words_status and text_is_printable_ascii, so a
    // hostile caller-supplied string cannot allocate an unbounded byte list
    // (~4x amplification) or force an unbounded scan. Inputs beyond the scan
    // budget cannot be certified negative-free, so fail closed: a truncated
    // scan must never report "no negative number" for data it did not read.
    if length(hnn_text) > CORE_MAX_WORD_SCAN_CHARS then
        give back yes
    end
    set hnn_source to BtopState.truncate_text_bytes(hnn_text, CORE_MAX_WORD_SCAN_CHARS)
    if length(hnn_source) is not length(hnn_text) then
        give back yes
    end
    // Single-pass byte scan with no token-list allocation: valid large proc
    // files keep working while real negative tokens anywhere in the input are
    // still detected.
    set hnn_bytes to bytes.from_text(hnn_source)
    set hnn_len to length(hnn_bytes)
    set hnn_index to 0
    while hnn_index < hnn_len
        set hnn_edge to hnn_bytes[hnn_index]
        if hnn_edge is 32 or hnn_edge is 9 or hnn_edge is 13 or hnn_edge is 10 then
            set hnn_index to hnn_index + 1
        else
            set hnn_start to hnn_index
            while hnn_index < hnn_len
                set hnn_edge to hnn_bytes[hnn_index]
                if hnn_edge is 32 or hnn_edge is 9 or hnn_edge is 13 or hnn_edge is 10 then
                    break
                end
                set hnn_index to hnn_index + 1
            end
            set hnn_token_len to hnn_index - hnn_start
            if hnn_token_len >= 2 and hnn_bytes[hnn_start] is 45 then
                // Strict signed-number tokenizer. Accept all common negative
                // numeric spellings (integer, leading/trailing dot, thousands
                // separators, scientific exponent) and fail closed on any
                // malformed tail instead of only scanning a digit/dot prefix.
                set hnn_pos to hnn_start + 1
                set hnn_end to hnn_start + hnn_token_len
                set hnn_seen_dot to no
                set hnn_seen_exp to no
                set hnn_exp_digits to 0
                set hnn_exp_sign_ok to no
                set hnn_mantissa_digits to 0
                set hnn_nonzero to no
                set hnn_valid to yes
                while hnn_pos < hnn_end
                    set hnn_digit to hnn_bytes[hnn_pos]
                    if hnn_seen_exp is yes then
                        if hnn_digit >= 48 and hnn_digit <= 57 then
                            set hnn_exp_digits to hnn_exp_digits + 1
                            set hnn_exp_sign_ok to no
                        else if (hnn_digit is 43 or hnn_digit is 45) and hnn_exp_sign_ok is yes then
                            set hnn_exp_sign_ok to no
                        else
                            set hnn_valid to no
                            break
                        end
                    else if hnn_digit >= 48 and hnn_digit <= 57 then
                        set hnn_mantissa_digits to hnn_mantissa_digits + 1
                        if hnn_digit is not 48 then
                            set hnn_nonzero to yes
                        end
                    else if hnn_digit is 46 and hnn_seen_dot is no then
                        set hnn_seen_dot to yes
                    else if hnn_digit is 44 then
                        // Thousands separator inside a numeric token.
                    else if (hnn_digit is 101 or hnn_digit is 69) and hnn_mantissa_digits > 0 then
                        set hnn_seen_exp to yes
                        set hnn_exp_sign_ok to yes
                    else
                        set hnn_valid to no
                        break
                    end
                    set hnn_pos to hnn_pos + 1
                end
                if hnn_valid is yes and hnn_mantissa_digits > 0 and hnn_nonzero is yes then
                    if hnn_seen_exp is no or hnn_exp_digits > 0 then
                        give back yes
                    end
                end
            end
        end
    end
    give back no
end
to split_key_value(skv_line)
    if is_text(skv_line) is no then
        give back {key: "", value: ""}
    end
    set skv_separator to text.index_of(skv_line, ":")
    if skv_separator is nothing then
        give back {key: "", value: ""}
    end
    set skv_key to text.trim(text.slice(skv_line, 0, skv_separator))
    set skv_value to text.trim(text.slice(skv_line, skv_separator + 1, length(skv_line) - skv_separator - 1))
    give back {key: skv_key, value: skv_value}
end
to number_at(nat_words, nat_index)
    if is_list(nat_words) is no then
        give back 0
    end
    if is_number(nat_index) is no or nat_index != nat_index then
        give back 0
    end
    // Reject non-finite and fractional indexes before list indexing. finite_or
    // can raise while comparing an infinity, so catch it and fail closed.
    set nat_index_safe to nothing
    try
        set nat_index_safe to finite_or(nat_index, nothing)
    catch nat_index_error
        set nat_index_safe to nothing
    end
    if nat_index_safe is nothing then
        give back 0
    end
    if math.floor(nat_index_safe) is not nat_index_safe then
        give back 0
    end
    if nat_index_safe < 0 then
        give back 0
    end
    if nat_index_safe < length(nat_words) then
        give back number_or(nat_words[nat_index_safe], 0)
    end
    give back 0
end
to text_at(tat_words, tat_index, tat_fallback)
    if is_list(tat_words) is no then
        give back tat_fallback
    end
    if is_number(tat_index) is no or tat_index != tat_index then
        give back tat_fallback
    end
    // Reject non-finite and fractional indexes before list indexing.
    set tat_index_safe to nothing
    try
        set tat_index_safe to finite_or(tat_index, nothing)
    catch tat_index_error
        set tat_index_safe to nothing
    end
    if tat_index_safe is nothing then
        give back tat_fallback
    end
    if math.floor(tat_index_safe) is not tat_index_safe then
        give back tat_fallback
    end
    if tat_index_safe < 0 then
        give back tat_fallback
    end
    if tat_index_safe < length(tat_words) then
        give back tat_words[tat_index_safe]
    end
    give back tat_fallback
end
to clamp(clp_value, clp_low, clp_high)
    // Non-finite bounds/values fail closed to a bounded finite result rather
    // than propagating NaN/Infinity through layout or history math. Inverted
    // bounds normalize high to low (matching BtopState.clamp_value) so clamp
    // never returns a value outside [low, high].
    set clp_low_safe to finite_or(clp_low, 0)
    set clp_high_safe to finite_or(clp_high, clp_low_safe)
    if clp_high_safe < clp_low_safe then
        set clp_high_safe to clp_low_safe
    end
    set clp_value_safe to finite_or(clp_value, clp_low_safe)
    if clp_value_safe < clp_low_safe then
        give back clp_low_safe
    end
    if clp_value_safe > clp_high_safe then
        give back clp_high_safe
    end
    give back clp_value_safe
end
to smaller(sml_left, sml_right)
    set sml_left_safe to finite_or(sml_left, nothing)
    set sml_right_safe to finite_or(sml_right, nothing)
    if sml_left_safe is nothing and sml_right_safe is nothing then
        give back 0
    end
    if sml_left_safe is nothing then
        give back sml_right_safe
    end
    if sml_right_safe is nothing then
        give back sml_left_safe
    end
    if sml_left_safe < sml_right_safe then
        give back sml_left_safe
    end
    give back sml_right_safe
end
to larger(lrg_left, lrg_right)
    set lrg_left_safe to finite_or(lrg_left, nothing)
    set lrg_right_safe to finite_or(lrg_right, nothing)
    if lrg_left_safe is nothing and lrg_right_safe is nothing then
        give back 0
    end
    if lrg_left_safe is nothing then
        give back lrg_right_safe
    end
    if lrg_right_safe is nothing then
        give back lrg_left_safe
    end
    if lrg_left_safe > lrg_right_safe then
        give back lrg_left_safe
    end
    give back lrg_right_safe
end
to refresh_limit_reached(rlr_refreshes, rlr_max)
    if is_number(rlr_refreshes) is no or is_number(rlr_max) is no then
        give back no
    end
    if rlr_refreshes is not rlr_refreshes or rlr_max is not rlr_max then
        give back no
    end
    if rlr_max <= 0 then
        give back no
    end
    give back rlr_refreshes >= rlr_max
end
to list_tail(lta_values, lta_capacity)
    if is_list(lta_values) is no then
        give back []
    end
    set lta_cap to clamp(math.floor(finite_or(lta_capacity, 0)), 0, CORE_MAX_HISTORY_CAPACITY)
    if lta_cap <= 0 then
        give back []
    end
    set lta_length to length(lta_values)
    if lta_length <= 0 then
        give back []
    end
    set lta_start to 0
    if lta_length > lta_cap then
        set lta_start to lta_length - lta_cap
    end
    // Always return a detached copy: sharing the caller's list allows later
    // mutations to corrupt history invariants through an alias. Index only the
    // bounded retained tail (at most lta_cap <= CORE_MAX_HISTORY_CAPACITY
    // elements) so a hostile huge direct-call list never forces an O(n) scan
    // or trips the interpreter per-loop iteration ceiling.
    set lta_out to []
    set lta_index to lta_start
    while lta_index < lta_length
        set lta_out to push(lta_out, lta_values[lta_index])
        set lta_index to lta_index + 1
    end
    give back lta_out
end
to drop_first(dfr_values)
    // Detached copy of all but the first element. Non-list or over-cap list
    // input fails closed to an empty list instead of raising or scanning an
    // unbounded caller-supplied list.
    if is_list(dfr_values) is no then
        give back []
    end
    set dfr_length to length(dfr_values)
    if dfr_length > CORE_MAX_HISTORY_CAPACITY then
        give back []
    end
    if dfr_length <= 1 then
        give back []
    end
    set dfr_out to []
    set dfr_index to 1
    while dfr_index < dfr_length
        set dfr_out to push(dfr_out, dfr_values[dfr_index])
        set dfr_index to dfr_index + 1
    end
    give back dfr_out
end
to repeat_text(rpt_character, rpt_count)
    import BtopState
    set rpt_out to ""
    if is_text(rpt_character) is no then
        give back rpt_out
    end
    // Pre-cap the repeated unit's character length before byte
    // materialization: a valid single UTF-8 codepoint is at most 4 chars, so
    // an oversized direct-call unit fails closed without allocating its bytes.
    if length(rpt_character) > 4 then
        give back rpt_out
    end
    // Validate the repeated unit is exactly one well-formed UTF-8 codepoint
    // before iterating so a large attacker-controlled unit cannot amplify
    // output by RENDER_MAX_WIDTH times.
    set rpt_unit_bytes to bytes.from_text(rpt_character)
    set rpt_unit_len to length(rpt_unit_bytes)
    if rpt_unit_len < 1 or rpt_unit_len > 4 then
        give back rpt_out
    end
    set rpt_unit_decoded to BtopState.decode_utf8_at_unchecked(rpt_unit_bytes, 0)
    if rpt_unit_decoded.ok is no or rpt_unit_decoded.length is not rpt_unit_len then
        give back rpt_out
    end
    // Reject control, terminal escape, format, and bidi codepoints before
    // repeating so callers cannot amplify hostile characters into output.
    if BtopState.is_control_codepoint(rpt_unit_decoded.codepoint) is yes then
        give back rpt_out
    end
    set rpt_count_safe to clamp(math.floor(finite_or(rpt_count, 0)), 0, RENDER_MAX_WIDTH)
    // Bound total output bytes as well as repeat count.
    // Defensive clamp: rpt_unit_len was validated to 1..4 above, so the
    // divisor is always positive; clamp again so floor can never divide by 0.
    set rpt_byte_cap_count to math.floor(RENDER_MAX_WIDTH / larger(1, rpt_unit_len))
    if rpt_count_safe > rpt_byte_cap_count then
        set rpt_count_safe to rpt_byte_cap_count
    end
    set rpt_index to 0
    while rpt_index < rpt_count_safe
        set rpt_out to rpt_out + rpt_character
        set rpt_index to rpt_index + 1
    end
    give back rpt_out
end
// ---- Formatting ----------------------------------------------------------
to expand_scientific_decimal_status(esd_value)
    // Convert a finite decimal/scientific text form into plain fixed-point
    // text and report whether the input was well formed. Callers
    // (format_decimal) must never leak "1e+21"-style output into
    // CSV/JSON/rendered panels, and malformed exported input (bad mantissa,
    // non-numeric/overflowing exponent) must fail closed with an explicit
    // invalid signal instead of being normalized to exponent 0.
    set esd_bad to {ok: no, value: "0", invalid: yes, reason: "invalid_input"}
    if is_text(esd_value) is no then
        give back esd_bad
    end
    // Exported helper: fail closed on oversized direct caller input before
    // trim/slice/index work or repeat amplification. Character length is
    // checked first so multi-megabyte text is rejected without materializing
    // its UTF-8 byte list, then the byte cap rejects multibyte inflation. The
    // cap matches the fixed-point render width so to_text of 1e308 still
    // expands while hostile multi-megabyte input is rejected up front.
    if length(esd_value) > RENDER_MAX_WIDTH then
        set esd_bad.reason to "too_long"
        give back esd_bad
    end
    if length(bytes.from_text(esd_value)) > RENDER_MAX_WIDTH then
        set esd_bad.reason to "too_long"
        give back esd_bad
    end
    set esd_text to text.trim(esd_value)
    if esd_text is "" then
        set esd_bad.reason to "empty"
        give back esd_bad
    end
    set esd_negative to no
    if text.starts_with(esd_text, "-") then
        set esd_negative to yes
        set esd_text to text.slice(esd_text, 1, length(esd_text) - 1)
    else if text.starts_with(esd_text, "+") then
        set esd_text to text.slice(esd_text, 1, length(esd_text) - 1)
    end
    set esd_e to text.index_of(esd_text, "e")
    if esd_e is nothing then
        set esd_e to text.index_of(esd_text, "E")
    end
    if esd_e is nothing then
        // Plain decimal only: a non-numeric token is malformed, not a
        // pass-through string that could reach a numeric consumer.
        if regex.is_match(esd_text, "\\A[0-9]+(\\.[0-9]+)?\\z") is no then
            set esd_bad.reason to "malformed_mantissa"
            give back esd_bad
        end
        if esd_negative is yes then
            // Normalize negative zero in the plain-decimal branch too, so this
            // exported helper never leaks "-0"/"-0.00" to direct consumers.
            if regex.is_match(esd_text, "[1-9]") is yes then
                give back {ok: yes, value: "-" + esd_text, invalid: no, reason: ""}
            end
            give back {ok: yes, value: "0", invalid: no, reason: ""}
        end
        give back {ok: yes, value: esd_text, invalid: no, reason: ""}
    end
    set esd_mantissa to text.slice(esd_text, 0, esd_e)
    set esd_exp_text to text.slice(esd_text, esd_e + 1, length(esd_text) - esd_e - 1)
    if regex.is_match(esd_mantissa, "\\A[0-9]+(\\.[0-9]+)?\\z") is no then
        set esd_bad.reason to "malformed_mantissa"
        give back esd_bad
    end
    // A signed run of digits only; reject "1e", "1e+", "1e2.5", "1eabc",
    // embedded signs, and overlong exponent tokens outright. Silent
    // normalization to exponent 0 would turn malformed input into a
    // plausible but wrong number.
    if regex.is_match(esd_exp_text, "\\A[+-]?[0-9]+\\z") is no or length(esd_exp_text) > 5 then
        set esd_bad.reason to "malformed_exponent"
        give back esd_bad
    end
    set esd_exp to nothing
    try
        set esd_exp to to_number(esd_exp_text)
    catch esd_exp_error
        set esd_exp to nothing
    end
    if esd_exp is nothing then
        set esd_bad.reason to "malformed_exponent"
        give back esd_bad
    end
    if is_number(esd_exp) is no or esd_exp is not esd_exp then
        set esd_bad.reason to "malformed_exponent"
        give back esd_bad
    end
    if esd_exp > 400 or esd_exp < -400 then
        set esd_bad.reason to "exponent_out_of_range"
        give back esd_bad
    end
    set esd_exp to math.floor(esd_exp)
    set esd_dot to text.index_of(esd_mantissa, ".")
    set esd_int to esd_mantissa
    set esd_frac to ""
    if esd_dot is not nothing then
        set esd_int to text.slice(esd_mantissa, 0, esd_dot)
        set esd_frac to text.slice(esd_mantissa, esd_dot + 1, length(esd_mantissa) - esd_dot - 1)
    end
    if esd_int is "" then
        set esd_int to "0"
    end
    set esd_digits to esd_int + esd_frac
    set esd_point to length(esd_int) + esd_exp
    if esd_point <= 0 then
        // Verify the full expansion fits the numeric width budget BEFORE
        // repeat_text, whose defensive cap would otherwise silently truncate
        // the zero run and return a corrupt number. Oversized direct inputs
        // fail closed to "0" with an explicit invalid signal rather than
        // emitting a partial value.
        set esd_zero_count to -esd_point
        set esd_total_len to 2 + esd_zero_count + length(esd_digits)
        if esd_negative is yes then
            set esd_total_len to esd_total_len + 1
        end
        if esd_total_len > RENDER_MAX_WIDTH then
            set esd_bad.reason to "too_wide"
            give back esd_bad
        end
        set esd_out to "0." + repeat_text("0", esd_zero_count) + esd_digits
    else if esd_point >= length(esd_digits) then
        set esd_zero_count to esd_point - length(esd_digits)
        set esd_total_len to length(esd_digits) + esd_zero_count
        if esd_negative is yes then
            set esd_total_len to esd_total_len + 1
        end
        if esd_total_len > RENDER_MAX_WIDTH then
            set esd_bad.reason to "too_wide"
            give back esd_bad
        end
        set esd_out to esd_digits + repeat_text("0", esd_zero_count)
    else
        set esd_out to text.slice(esd_digits, 0, esd_point) + "." + text.slice(esd_digits, esd_point, length(esd_digits) - esd_point)
    end
    // Trim redundant leading/trailing zeroes while preserving one integer 0.
    set esd_trimmed to yes
    while esd_trimmed is yes and text.starts_with(esd_out, "0")
        if length(esd_out) <= 1 then
            set esd_trimmed to no
        else if text.slice(esd_out, 1, 1) is "." then
            set esd_trimmed to no
        else
            set esd_out to text.slice(esd_out, 1, length(esd_out) - 1)
        end
    end
    if text.contains(esd_out, ".") then
        while text.ends_with(esd_out, "0")
            set esd_out to text.slice(esd_out, 0, length(esd_out) - 1)
        end
        if text.ends_with(esd_out, ".") then
            set esd_out to text.slice(esd_out, 0, length(esd_out) - 1)
        end
    end
    if esd_out is "" then
        set esd_out to "0"
    end
    if esd_negative is yes and esd_out is not "0" then
        give back {ok: yes, value: "-" + esd_out, invalid: no, reason: ""}
    end
    give back {ok: yes, value: esd_out, invalid: no, reason: ""}
end

to expand_scientific_decimal(esd_value)
    // Backwards-compatible text form: valid input expands exactly, malformed
    // input returns the fail-closed sentinel "0". Callers that must
    // distinguish malformed input from a genuine zero use
    // expand_scientific_decimal_status and check `invalid`.
    set esd_result to expand_scientific_decimal_status(esd_value)
    give back esd_result.value
end

to format_decimal(fdc_value, fdc_places)
    set fdc_safe to finite_or(fdc_value, 0)
    set fdc_places_safe to math.floor(clamp(finite_or(fdc_places, 0), 0, 8))
    // Exact decimal string rounding: binary float scaling turns 1.005 into
    // 100.49999999999999 and mis-rounds half boundaries (1.005/2dp, 0.145/2dp).
    // to_text emits the shortest round-trip decimal digits, so round the digit
    // string directly with half-away-from-zero semantics. Expand any
    // scientific notation first so huge/small magnitudes still obey the fixed
    // decimal output contract instead of leaking "1e+21".
    set fdc_expanded to expand_scientific_decimal_status(to_text(fdc_safe))
    if fdc_expanded.ok is no then
        give back "0"
    end
    set fdc_text to fdc_expanded.value
    set fdc_negative to no
    if text.starts_with(fdc_text, "-") then
        set fdc_negative to yes
        set fdc_text to text.slice(fdc_text, 1, length(fdc_text) - 1)
    end
    if text.contains(fdc_text, "e") or text.contains(fdc_text, "E") then
        // Defensive final guard: an unexpected form must not escape as
        // scientific notation. Treat it as zero rather than emitting "e".
        give back "0"
    end
    set fdc_parts to text.split(fdc_text, ".")
    set fdc_int_part to fdc_parts[0]
    if fdc_int_part is "" then
        set fdc_int_part to "0"
    end
    set fdc_frac_part to ""
    if length(fdc_parts) > 1 then
        set fdc_frac_part to fdc_parts[1]
    end
    if length(fdc_frac_part) <= fdc_places_safe then
        set fdc_pad to fdc_frac_part
        while length(fdc_pad) < fdc_places_safe
            set fdc_pad to fdc_pad + "0"
        end
        set fdc_out to fdc_int_part
        if fdc_places_safe > 0 then
            set fdc_out to fdc_out + "." + fdc_pad
        end
    else
        set fdc_kept to fdc_int_part
        set fdc_digit_i to 0
        while fdc_digit_i < fdc_places_safe
            set fdc_kept to fdc_kept + text.slice(fdc_frac_part, fdc_digit_i, 1)
            set fdc_digit_i to fdc_digit_i + 1
        end
        set fdc_round_digit to text.slice(fdc_frac_part, fdc_places_safe, 1)
        set fdc_round_byte to bytes.from_text(fdc_round_digit)[0]
        if fdc_round_byte >= 53 then
            // Increment the kept decimal digit string with carry.
            set fdc_pos to length(fdc_kept) - 1
            set fdc_carry to yes
            while fdc_pos >= 0 and fdc_carry is yes
                set fdc_cur_byte to bytes.from_text(text.slice(fdc_kept, fdc_pos, 1))[0]
                if fdc_cur_byte is 57 then
                    set fdc_kept to text.slice(fdc_kept, 0, fdc_pos) + "0" + text.slice(fdc_kept, fdc_pos + 1, length(fdc_kept) - fdc_pos - 1)
                    set fdc_pos to fdc_pos - 1
                else
                    set fdc_next_digit to text.slice("0123456789", fdc_cur_byte - 47, 1)
                    set fdc_kept to text.slice(fdc_kept, 0, fdc_pos) + fdc_next_digit + text.slice(fdc_kept, fdc_pos + 1, length(fdc_kept) - fdc_pos - 1)
                    set fdc_carry to no
                end
            end
            if fdc_carry is yes then
                set fdc_kept to "1" + fdc_kept
            end
        end
        if fdc_places_safe is 0 then
            set fdc_out to fdc_kept
        else
            set fdc_point to length(fdc_kept) - fdc_places_safe
            set fdc_out_int to text.slice(fdc_kept, 0, fdc_point)
            set fdc_out_frac to text.slice(fdc_kept, fdc_point, fdc_places_safe)
            if fdc_out_int is "" then
                set fdc_out_int to "0"
            end
            set fdc_out to fdc_out_int + "." + fdc_out_frac
        end
    end
    if text.contains(fdc_out, ".") then
        while text.ends_with(fdc_out, "0")
            set fdc_out to text.slice(fdc_out, 0, length(fdc_out) - 1)
        end
        if text.ends_with(fdc_out, ".") then
            set fdc_out to text.slice(fdc_out, 0, length(fdc_out) - 1)
        end
    end
    if fdc_out is "" then
        set fdc_out to "0"
    end
    // Normalize zero (including -0.04 rounded to 0) to plain "0".
    set fdc_nonzero to no
    set fdc_zero_i to 0
    while fdc_zero_i < length(fdc_out)
        set fdc_zero_char to text.slice(fdc_out, fdc_zero_i, 1)
        if fdc_zero_char is not "0" and fdc_zero_char is not "." then
            set fdc_nonzero to yes
            break
        end
        set fdc_zero_i to fdc_zero_i + 1
    end
    if fdc_nonzero is no then
        give back "0"
    end
    if fdc_negative is yes then
        give back "-" + fdc_out
    end
    give back fdc_out
end

to format_size(fsz_kilobytes)
    set fsz_amount to clamp(finite_or(fsz_kilobytes, 0), 0, 1000000000000)
    if fsz_amount >= 1048576 then
        give back format_decimal(fsz_amount / 1048576, 1) + " GB"
    end
    if fsz_amount >= 1024 then
        give back format_decimal(fsz_amount / 1024, 1) + " MB"
    end
    give back to_text(math.floor(fsz_amount)) + " kB"
end
to format_duration(fdu_seconds)
    set fdu_safe to finite_or(fdu_seconds, 0)
    if fdu_safe < 0 then
        set fdu_safe to 0
    end
    if fdu_safe > 315360000000 then
        set fdu_safe to 315360000000
    end
    set fdu_total to math.floor(fdu_safe)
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
// ---- /proc/stat and CPU usage -------------------------------------------
to truncate_display_text(tdt_value, tdt_limit)
    import BtopState
    if is_text(tdt_value) is no then
        give back ""
    end
    set tdt_limit_safe to clamp(math.floor(finite_or(tdt_limit, 0)), 0, 1024)
    if tdt_limit_safe <= 0 then
        give back ""
    end
    if text_is_printable_ascii(tdt_value) is yes then
        if length(tdt_value) <= tdt_limit_safe then
            give back tdt_value
        end
        give back text.slice(tdt_value, 0, tdt_limit_safe)
    end
    // Bound the raw prefix by real UTF-8 bytes (not characters) before
    // sanitizer allocation so a 4-byte codepoint cannot inflate the working
    // buffer to 4x the documented byte budget.
    set tdt_max_bytes to tdt_limit_safe * 16 + 16
    set tdt_raw to BtopState.truncate_text_bytes(tdt_value, tdt_max_bytes)
    set tdt_text to sanitize_display_text_preserving_zwj(tdt_raw)
    set tdt_bytes to bytes.from_text(tdt_text)
    set tdt_out to []
    set tdt_index to 0
    set tdt_width to 0
    set tdt_emitted to 0
    set tdt_zero_run to 0
    set tdt_full to no
    set tdt_has_visible to no
    set tdt_leading_zero_cps to 0
    // Bound output even when a small cell width is paired with an unbounded
    // stream of combining marks or format characters (amplification defense).
    while tdt_index < length(tdt_bytes) and tdt_full is no
        set tdt_cluster to grapheme_cluster_at(tdt_bytes, tdt_index)
        set tdt_len to tdt_cluster.length
        set tdt_cell to tdt_cluster.width
        set tdt_cps to tdt_cluster.codepoints
        if tdt_cluster.ok is no then
            set tdt_len to 1
            set tdt_cps to 1
            set tdt_cell to 1
        end
        if tdt_emitted >= tdt_max_bytes then
            set tdt_full to yes
        else if tdt_cell is 0 then
            if tdt_has_visible is no then
                // Preserve a short leading zero-width run (for example a
                // combining mark before visible text), but drop an all-zero
                // unbounded stream and keep scanning for a visible base.
                if tdt_leading_zero_cps + tdt_cps > CORE_MAX_GRAPHEME_EXTENDS then
                    set tdt_leading_zero_cps to tdt_leading_zero_cps + tdt_cps
                    set tdt_index to tdt_index + tdt_len
                else if tdt_width + tdt_cell > tdt_limit_safe then
                    set tdt_full to yes
                else
                    set tdt_seq to 0
                    while tdt_seq < tdt_len and tdt_index + tdt_seq < length(tdt_bytes)
                        set tdt_out to push(tdt_out, tdt_bytes[tdt_index + tdt_seq])
                        set tdt_seq to tdt_seq + 1
                    end
                    set tdt_emitted to tdt_emitted + tdt_cps
                    set tdt_leading_zero_cps to tdt_leading_zero_cps + tdt_cps
                    set tdt_index to tdt_index + tdt_len
                end
            else if tdt_zero_run >= CORE_MAX_GRAPHEME_EXTENDS then
                set tdt_index to tdt_index + tdt_len
            else if tdt_width + tdt_cell > tdt_limit_safe then
                set tdt_full to yes
            else
                set tdt_seq to 0
                while tdt_seq < tdt_len and tdt_index + tdt_seq < length(tdt_bytes)
                    set tdt_out to push(tdt_out, tdt_bytes[tdt_index + tdt_seq])
                    set tdt_seq to tdt_seq + 1
                end
                set tdt_emitted to tdt_emitted + tdt_cps
                set tdt_zero_run to tdt_zero_run + tdt_cps
                set tdt_index to tdt_index + tdt_len
            end
        else if tdt_width + tdt_cell > tdt_limit_safe then
            set tdt_full to yes
        else
            set tdt_seq to 0
            while tdt_seq < tdt_len and tdt_index + tdt_seq < length(tdt_bytes)
                set tdt_out to push(tdt_out, tdt_bytes[tdt_index + tdt_seq])
                set tdt_seq to tdt_seq + 1
            end
            set tdt_width to tdt_width + tdt_cell
            set tdt_emitted to tdt_emitted + tdt_cps
            set tdt_zero_run to tdt_cluster.zeros
            set tdt_has_visible to yes
            set tdt_index to tdt_index + tdt_len
        end
    end
    if tdt_has_visible is no and tdt_leading_zero_cps > CORE_MAX_GRAPHEME_EXTENDS then
        give back ""
    end
    give back bytes.text(tdt_out)
end
to parse_cpu_words(pcw_words, pcw_truncated)
    set pcl_words to pcw_words
    if is_list(pcl_words) is no then
        set pcl_words to []
    end
    set pcl_invalid to no
    // Linux /proc/stat has exactly 11 whitespace-separated fields per cpu row:
    // the name plus 10 counters. Extra or missing columns are malformed and
    // must degrade instead of being silently ignored. A tokenizer that hit its
    // byte/token/length cap is equally untrustworthy and fails closed.
    if pcw_truncated is yes then
        set pcl_invalid to yes
    end
    if length(pcl_words) is not 11 then
        set pcl_invalid to yes
    end
    // The first token is an identity, not free-form display text. Accept only
    // the aggregate "cpu" row or "cpu<1-4 digits>"; any other/overlong token
    // must not be able to inject an arbitrary or spoofed core identity.
    set pcl_name_source to text_at(pcl_words, 0, "cpu")
    if pcl_name_source is not "cpu" then
        // Require a real, canonical core identity. Comparing canonical_core_name
        // alone accepted "" because canonical_core_name("") is "" and
        // "" is not "" is false; require is_core_name/is_text as well.
        if is_core_name(pcl_name_source) is no or canonical_core_name(pcl_name_source) is not pcl_name_source then
            set pcl_invalid to yes
        end
    end
    // Padded decimal suffixes remain distinct logical IDs with collision-free
    // slots (matching core_name_slot); do not collapse cpu00 onto cpu0.
    set pcl_name_raw to pcl_name_source
    set pcl_counts to []
    set pcl_index to 1
    while pcl_index <= 10
        set pcl_value to 0
        if pcl_index < length(pcl_words) then
            set pcl_parsed to digits_to_number(pcl_words[pcl_index], MAX_SANE_PROC_NUMBER)
            if pcl_parsed is nothing then
                set pcl_invalid to yes
            else
                set pcl_value to pcl_parsed
            end
        else
            set pcl_invalid to yes
        end
        set pcl_counts to push(pcl_counts, pcl_value)
        set pcl_index to pcl_index + 1
    end
    set pcl_cpu to {name: truncate_display_text(pcl_name_raw, MAX_CORE_NAME_LENGTH), user: pcl_counts[0], nice: pcl_counts[1], system: pcl_counts[2], idle: pcl_counts[3], iowait: pcl_counts[4], irq: pcl_counts[5], softirq: pcl_counts[6], steal: pcl_counts[7], guest: pcl_counts[8], guest_nice: pcl_counts[9], total: 0, busy: 0, invalid: pcl_invalid}
    set pcl_cpu.total to saturated_add(pcl_cpu.total, pcl_cpu.user)
    set pcl_cpu.total to saturated_add(pcl_cpu.total, pcl_cpu.nice)
    set pcl_cpu.total to saturated_add(pcl_cpu.total, pcl_cpu.system)
    set pcl_cpu.total to saturated_add(pcl_cpu.total, pcl_cpu.idle)
    set pcl_cpu.total to saturated_add(pcl_cpu.total, pcl_cpu.iowait)
    set pcl_cpu.total to saturated_add(pcl_cpu.total, pcl_cpu.irq)
    set pcl_cpu.total to saturated_add(pcl_cpu.total, pcl_cpu.softirq)
    set pcl_cpu.total to saturated_add(pcl_cpu.total, pcl_cpu.steal)
    set pcl_cpu.busy to saturated_add(pcl_cpu.busy, pcl_cpu.user)
    set pcl_cpu.busy to saturated_add(pcl_cpu.busy, pcl_cpu.nice)
    set pcl_cpu.busy to saturated_add(pcl_cpu.busy, pcl_cpu.system)
    set pcl_cpu.busy to saturated_add(pcl_cpu.busy, pcl_cpu.irq)
    set pcl_cpu.busy to saturated_add(pcl_cpu.busy, pcl_cpu.softirq)
    set pcl_cpu.busy to saturated_add(pcl_cpu.busy, pcl_cpu.steal)
    if pcl_cpu.total > MAX_SANE_PROC_NUMBER or pcl_cpu.busy > MAX_SANE_PROC_NUMBER then
        set pcl_cpu.invalid to yes
    end
    give back pcl_cpu
end
to parse_cpu_line(pcl_line)
    set pcl_split to split_words_status(pcl_line)
    give back parse_cpu_words(pcl_split.words, pcl_split.truncated)
end
to cpu_usage(cus_previous, cus_current)
    import BtopState
    if is_record(cus_previous) is no or is_record(cus_current) is no then
        give back 0
    end
    set cus_prev_total to finite_or(BtopState.field(cus_previous, "total", 0), 0)
    set cus_cur_total to finite_or(BtopState.field(cus_current, "total", 0), 0)
    set cus_total_delta to cus_cur_total - cus_prev_total
    if cus_total_delta is not cus_total_delta then
        give back 0
    end
    if cus_total_delta > MAX_FINITE_NUMBER then
        set cus_total_delta to MAX_FINITE_NUMBER
    end
    if cus_total_delta <= 0 then
        give back 0
    end
    set cus_prev_idle to finite_or(BtopState.field(cus_previous, "idle", 0), 0)
    if cus_prev_idle < 0 then
        set cus_prev_idle to 0
    end
    set cus_prev_iowait to finite_or(BtopState.field(cus_previous, "iowait", 0), 0)
    if cus_prev_iowait < 0 then
        set cus_prev_iowait to 0
    end
    set cus_cur_idle to finite_or(BtopState.field(cus_current, "idle", 0), 0)
    if cus_cur_idle < 0 then
        set cus_cur_idle to 0
    end
    set cus_cur_iowait to finite_or(BtopState.field(cus_current, "iowait", 0), 0)
    if cus_cur_iowait < 0 then
        set cus_cur_iowait to 0
    end
    // Saturated idle+iowait sums avoid near-MAX_FINITE overflow to infinity
    // and NaN deltas when callers supply extreme counter records.
    set cus_idle_before to saturated_add(cus_prev_idle, cus_prev_iowait)
    set cus_idle_after to saturated_add(cus_cur_idle, cus_cur_iowait)
    set cus_idle_delta to cus_idle_after - cus_idle_before
    if cus_idle_delta is not cus_idle_delta then
        set cus_idle_delta to 0
    end
    if cus_idle_delta < 0 then
        set cus_idle_delta to 0
    end
    if cus_idle_delta > cus_total_delta then
        set cus_idle_delta to cus_total_delta
    end
    set cus_busy_delta to cus_total_delta - cus_idle_delta
    if cus_busy_delta is not cus_busy_delta or cus_busy_delta <= 0 then
        give back 0
    end
    give back clamp(finite_or(cus_busy_delta / cus_total_delta * 100, 0), 0, 100)
end
to zero_cpu(zcp_name)
    set zcp_name_safe to "cpu"
    if is_text(zcp_name) is yes then
        set zcp_name_clean to truncate_display_text(zcp_name, MAX_CORE_NAME_LENGTH)
        if zcp_name_clean is not "" then
            set zcp_name_safe to zcp_name_clean
        end
    end
    give back {name: zcp_name_safe, user: 0, nice: 0, system: 0, idle: 0, iowait: 0, irq: 0, softirq: 0, steal: 0, guest: 0, guest_nice: 0, total: 0, busy: 0, invalid: no}
end
to safe_cpu_field(scf_record, scf_name)
    import BtopState
    give back safe_cpu_number(BtopState.field(scf_record, scf_name, 0))
end
to add_cpu(acp_left, acp_right)
    import BtopState
    set acp_left_safe to acp_left
    if is_record(acp_left_safe) is no then
        set acp_left_safe to {}
    end
    set acp_right_safe to acp_right
    if is_record(acp_right_safe) is no then
        set acp_right_safe to {}
    end
    set acp_out to zero_cpu(BtopState.field(acp_left_safe, "name", "cpu"))
    if BtopState.field(acp_left_safe, "invalid", no) is yes or BtopState.field(acp_right_safe, "invalid", no) is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(safe_cpu_field(acp_left_safe, "user"), safe_cpu_field(acp_right_safe, "user"))
    set acp_out.user to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(safe_cpu_field(acp_left_safe, "nice"), safe_cpu_field(acp_right_safe, "nice"))
    set acp_out.nice to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(safe_cpu_field(acp_left_safe, "system"), safe_cpu_field(acp_right_safe, "system"))
    set acp_out.system to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(safe_cpu_field(acp_left_safe, "idle"), safe_cpu_field(acp_right_safe, "idle"))
    set acp_out.idle to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(safe_cpu_field(acp_left_safe, "iowait"), safe_cpu_field(acp_right_safe, "iowait"))
    set acp_out.iowait to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(safe_cpu_field(acp_left_safe, "irq"), safe_cpu_field(acp_right_safe, "irq"))
    set acp_out.irq to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(safe_cpu_field(acp_left_safe, "softirq"), safe_cpu_field(acp_right_safe, "softirq"))
    set acp_out.softirq to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(safe_cpu_field(acp_left_safe, "steal"), safe_cpu_field(acp_right_safe, "steal"))
    set acp_out.steal to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(safe_cpu_field(acp_left_safe, "guest"), safe_cpu_field(acp_right_safe, "guest"))
    set acp_out.guest to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(safe_cpu_field(acp_left_safe, "guest_nice"), safe_cpu_field(acp_right_safe, "guest_nice"))
    set acp_out.guest_nice to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(acp_out.user, acp_out.nice)
    set acp_out.total to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(acp_out.total, acp_out.system)
    set acp_out.total to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(acp_out.total, acp_out.idle)
    set acp_out.total to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(acp_out.total, acp_out.iowait)
    set acp_out.total to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(acp_out.total, acp_out.irq)
    set acp_out.total to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(acp_out.total, acp_out.softirq)
    set acp_out.total to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(acp_out.total, acp_out.steal)
    set acp_out.total to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(acp_out.user, acp_out.nice)
    set acp_out.busy to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(acp_out.busy, acp_out.system)
    set acp_out.busy to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(acp_out.busy, acp_out.irq)
    set acp_out.busy to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(acp_out.busy, acp_out.softirq)
    set acp_out.busy to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    set acp_sum to sane_proc_sum(acp_out.busy, acp_out.steal)
    set acp_out.busy to acp_sum.value
    if acp_sum.overflow is yes then
        set acp_out.invalid to yes
    end
    give back acp_out
end
to find_core(fcr_cores, fcr_name)
    import BtopState
    if is_list(fcr_cores) is no then
        give back nothing
    end
    for each fcr_core in fcr_cores
        if is_record(fcr_core) is yes and canonical_core_name(fcr_name) is not "" and canonical_core_name(BtopState.field(fcr_core, "name", nothing)) is canonical_core_name(fcr_name) then
            give back fcr_core
        end
    end
    give back nothing
end
to core_name_slot(cns_name)
    // Perfect, collision-free small integer key for cpu[0-9]{1,4} names.
    if is_text(cns_name) is no then
        give back -1
    end
    // Only canonical cpu[0-9]{1,4} identities may receive slots: a non-cpu
    // prefix such as "abc1" would otherwise collide with cpu1's slot.
    if canonical_core_name(cns_name) is not cns_name then
        give back -1
    end
    set cns_len to length(cns_name)
    if cns_len < 4 or cns_len > 7 then
        give back -1
    end
    set cns_digits to text.slice(cns_name, 3, cns_len - 3)
    set cns_value to digits_to_number(cns_digits, 9999)
    if cns_value is nothing then
        give back -1
    end
    if cns_len is 4 then
        give back cns_value
    end
    if cns_len is 5 then
        give back 10 + cns_value
    end
    if cns_len is 6 then
        give back 110 + cns_value
    end
    give back 1110 + cns_value
end
to sorted_slot_has(ssh_slots, ssh_slot)
    set ssh_low to 0
    set ssh_high to length(ssh_slots)
    while ssh_low < ssh_high
        set ssh_mid to math.floor((ssh_low + ssh_high) / 2)
        set ssh_value to ssh_slots[ssh_mid]
        if ssh_value is ssh_slot then
            give back yes
        end
        if ssh_value < ssh_slot then
            set ssh_low to ssh_mid + 1
        else
            set ssh_high to ssh_mid
        end
    end
    give back no
end
to sorted_slot_insert(ssi_slots, ssi_slot)
    if length(ssi_slots) is 0 then
        give back [ssi_slot]
    end
    if ssi_slot > ssi_slots[length(ssi_slots) - 1] then
        set ssi_fast to []
        for each ssi_old in ssi_slots
            set ssi_fast to push(ssi_fast, ssi_old)
        end
        set ssi_fast to push(ssi_fast, ssi_slot)
        give back ssi_fast
    end
    if ssi_slot < ssi_slots[0] then
        set ssi_fast to [ssi_slot]
        for each ssi_old in ssi_slots
            set ssi_fast to push(ssi_fast, ssi_old)
        end
        give back ssi_fast
    end
    set ssi_out to []
    set ssi_i to 0
    set ssi_inserted to no
    while ssi_i < length(ssi_slots)
        if ssi_inserted is no and ssi_slot < ssi_slots[ssi_i] then
            set ssi_out to push(ssi_out, ssi_slot)
            set ssi_inserted to yes
        end
        set ssi_out to push(ssi_out, ssi_slots[ssi_i])
        set ssi_i to ssi_i + 1
    end
    if ssi_inserted is no then
        set ssi_out to push(ssi_out, ssi_slot)
    end
    give back ssi_out
end
to parse_cpu_lines(pcs_lines)
    if is_list(pcs_lines) is no then
        set pcs_zero to zero_cpu("cpu")
        set pcs_zero.invalid to yes
        give back {aggregate: pcs_zero, cores: [], duplicate_aggregate: no, duplicate_cores: no, cores_truncated: no, sanitized_names: no, malformed_names: no, missing_aggregate: yes}
    end
    set pcs_aggregate to nothing
    set pcs_cores to []
    set pcs_missing_aggregate to no
    set pcs_duplicate_aggregate to no
    set pcs_duplicate_cores to no
    set pcs_cores_truncated to no
    set pcs_sanitized_names to no
    set pcs_malformed_names to no
    set pcs_seen_slots to []
    set pcs_scanned to 0
    for each pcs_line in pcs_lines
        if pcs_scanned >= CORE_MAX_PROC_LINES then
            set pcs_cores_truncated to yes
            break
        end
        set pcs_scanned to pcs_scanned + 1
        set pcs_split to split_words_status(pcs_line)
        set pcs_words to pcs_split.words
        if length(pcs_words) > 0 then
            if text.starts_with(pcs_words[0], "cpu") then
                if pcs_words[0] is "cpu" then
                    if pcs_aggregate is not nothing then
                        // Keep the first aggregate row so a later duplicate
                        // cannot spoof totals; mark it invalid and report the
                        // duplicate so callers fail closed/degrade.
                        set pcs_duplicate_aggregate to yes
                        set pcs_aggregate.invalid to yes
                    else
                        set pcs_aggregate to parse_cpu_words(pcs_words, pcs_split.truncated)
                    end
                else
                    set pcs_clean_name to canonical_core_name(pcs_words[0])
                    if pcs_clean_name is not pcs_words[0] then
                        set pcs_sanitized_names to yes
                    end
                    set pcs_clean_slot to core_name_slot(pcs_clean_name)
                    if pcs_clean_name is not pcs_words[0] or pcs_clean_slot < 0 then
                        set pcs_malformed_names to yes
                    else if length(pcs_cores) >= CORE_MAX_CORES then
                        set pcs_cores_truncated to yes
                    else
                        if sorted_slot_has(pcs_seen_slots, pcs_clean_slot) is yes then
                            set pcs_duplicate_cores to yes
                        else
                            set pcs_seen_slots to sorted_slot_insert(pcs_seen_slots, pcs_clean_slot)
                            set pcs_cores to push(pcs_cores, parse_cpu_words(pcs_words, pcs_split.truncated))
                        end
                    end
                end
            end
        end
    end
    if pcs_aggregate is nothing then
        // /proc/stat always carries an aggregate "cpu" row. Reject a missing
        // aggregate explicitly instead of synthesizing a trustworthy-looking
        // total from per-core rows: the synthesized record is marked invalid
        // (and reported) so callers fail closed/degrade.
        set pcs_missing_aggregate to yes
        set pcs_aggregate to zero_cpu("cpu")
        for each pcs_core in pcs_cores
            set pcs_aggregate to add_cpu(pcs_aggregate, pcs_core)
        end
        // A missing aggregate is always invalid, including empty /proc/stat
        // where there are no per-core rows to synthesize from.
        set pcs_aggregate.invalid to yes
    end
    give back {aggregate: pcs_aggregate, cores: pcs_cores, duplicate_aggregate: pcs_duplicate_aggregate, duplicate_cores: pcs_duplicate_cores, cores_truncated: pcs_cores_truncated, sanitized_names: pcs_sanitized_names, malformed_names: pcs_malformed_names, missing_aggregate: pcs_missing_aggregate}
end
to core_usages(cusg_previous, cusg_current)
    import BtopState
    set cusg_out to []
    if is_list(cusg_current) is no then
        give back cusg_out
    end
    set cusg_prev_safe to cusg_previous
    if is_list(cusg_prev_safe) is no then
        set cusg_prev_safe to []
    end
    set cusg_scanned to 0
    for each cusg_core in cusg_current
        if length(cusg_out) >= CORE_MAX_CORES or cusg_scanned >= CORE_MAX_LIST_SCAN then
            break
        end
        set cusg_scanned to cusg_scanned + 1
        if is_record(cusg_core) is yes then
            set cusg_name to BtopState.field(cusg_core, "name", nothing)
            if is_text(cusg_name) is yes then
                set cusg_prior to find_core(cusg_prev_safe, cusg_name)
                set cusg_usage to 0
                if cusg_prior is not nothing then
                    set cusg_usage to cpu_usage(cusg_prior, cusg_core)
                end
                set cusg_out to push(cusg_out, {name: cusg_name, usage: cusg_usage})
            end
        end
    end
    give back cusg_out
end
// Bounded UTF-8 byte-cap check for direct public parser calls. Checks the
// character count first, then converts only 4096-character windows so a
// hostile oversized string can never force a full byte-list materialization
// before CORE_MAX_PROC_BYTES is enforced.
to proc_text_within_byte_cap(ptwbc_value)
    if is_text(ptwbc_value) is no then
        give back no
    end
    if length(ptwbc_value) > CORE_MAX_PROC_BYTES then
        give back no
    end
    set ptwbc_total to length(ptwbc_value)
    set ptwbc_offset to 0
    set ptwbc_used to 0
    while ptwbc_offset < ptwbc_total
        set ptwbc_take to 4096
        if ptwbc_offset + ptwbc_take > ptwbc_total then
            set ptwbc_take to ptwbc_total - ptwbc_offset
        end
        set ptwbc_chunk to text.slice(ptwbc_value, ptwbc_offset, ptwbc_take)
        set ptwbc_used to ptwbc_used + length(bytes.from_text(ptwbc_chunk))
        if ptwbc_used > CORE_MAX_PROC_BYTES then
            give back no
        end
        set ptwbc_offset to ptwbc_offset + ptwbc_take
    end
    give back yes
end
// ---- /proc/meminfo -------------------------------------------------------
to parse_meminfo(pmi_value)
    import BtopState
    set pmi_memory to {total: 0, free: 0, available: 0, buffers: 0, cached: 0, sreclaimable: 0, shmem: 0, swap_total: 0, swap_free: 0, used: 0, used_percent: 0, available_percent: 0, cache: 0, swap_used: 0, swap_percent: 0, has_mem_total: no, has_mem_free: no, has_mem_available: no, invalid: no}
    set pmi_invalid to no
    if is_text(pmi_value) is no then
        set pmi_memory.invalid to yes
        give back pmi_memory
    end
    if proc_text_within_byte_cap(pmi_value) is no then
        set pmi_memory.invalid to yes
        give back pmi_memory
    end
    set pmi_seen to []
    set pmi_committed to []
    set pmi_split to split_lines_status(pmi_value)
    if pmi_split.truncated is yes then
        set pmi_invalid to yes
    end
    for each pmi_line in pmi_split.lines
        set pmi_pair to split_key_value(pmi_line)
        set pmi_key to pmi_pair.key
        set pmi_words_split to split_words_status(pmi_pair.value)
        set pmi_words to pmi_words_split.words
        if pmi_words_split.truncated is yes then
            set pmi_invalid to yes
        end
        if pmi_key is not "" and BtopState.state_has_control_chars(pmi_key) is yes then
            set pmi_invalid to yes
        end
        if pmi_key is not "" then
            set pmi_known to no
            if pmi_key is "MemTotal" or pmi_key is "MemFree" or pmi_key is "MemAvailable" or pmi_key is "Buffers" or pmi_key is "Cached" or pmi_key is "SReclaimable" or pmi_key is "Shmem" or pmi_key is "SwapTotal" or pmi_key is "SwapFree" then
                set pmi_known to yes
            end
            if pmi_known is yes then
                // Track every known key occurrence so duplicates are rejected
                // deterministically regardless of whether the first entry parsed.
                set pmi_duplicate to no
                for each pmi_prior in pmi_seen
                    if pmi_prior is pmi_key then
                        set pmi_duplicate to yes
                    end
                end
                if pmi_duplicate is yes then
                    // Duplicate keys fail closed: ignore the duplicate value
                    // completely, even when the first occurrence was invalid.
                    set pmi_invalid to yes
                else
                    set pmi_seen to push(pmi_seen, pmi_key)
                    // Validate the complete entry before committing its value.
                    set pmi_entry_ok to yes
                    set pmi_amount to 0
                    if length(pmi_words) is not 2 then
                        set pmi_entry_ok to no
                    else if text.lowercase(pmi_words[1]) is not "kb" then
                        set pmi_entry_ok to no
                    else
                        set pmi_parsed to digits_to_number(pmi_words[0], MAX_SANE_PROC_NUMBER)
                        if pmi_parsed is nothing then
                            set pmi_entry_ok to no
                        else
                            set pmi_amount to nonnegative(pmi_parsed)
                        end
                    end
                    if pmi_entry_ok is yes then
                        set pmi_already to no
                        for each pmi_committed_key in pmi_committed
                            if pmi_committed_key is pmi_key then
                                set pmi_already to yes
                            end
                        end
                        if pmi_already is no then
                            set pmi_committed to push(pmi_committed, pmi_key)
                            if pmi_key is "MemTotal" then
                                set pmi_memory.total to pmi_amount
                                set pmi_memory.has_mem_total to yes
                            else if pmi_key is "MemFree" then
                                set pmi_memory.free to pmi_amount
                                set pmi_memory.has_mem_free to yes
                            else if pmi_key is "MemAvailable" then
                                set pmi_memory.available to pmi_amount
                                set pmi_memory.has_mem_available to yes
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
                    else
                        set pmi_invalid to yes
                    end
                end
            end
        end
    end
    // MemTotal is mandatory for /proc/meminfo; an empty or missing-MemTotal
    // file must not masquerade as a healthy all-zero sample.
    if pmi_memory.has_mem_total is no then
        set pmi_invalid to yes
    end
    if pmi_memory.has_mem_available is no then
        // Fall back to MemFree only when MemAvailable was absent/invalid; an
        // explicit MemAvailable: 0 means genuinely zero available memory.
        set pmi_memory.available to pmi_memory.free
    end
    set pmi_memory.used to saturated_add(pmi_memory.total, -pmi_memory.available)
    if pmi_memory.used < 0 then
        set pmi_memory.used to 0
    end
    set pmi_memory.cache to saturated_add(pmi_memory.buffers, pmi_memory.cached)
    set pmi_memory.cache to saturated_add(pmi_memory.cache, pmi_memory.sreclaimable)
    set pmi_memory.cache to saturated_add(pmi_memory.cache, -pmi_memory.shmem)
    if pmi_memory.cache < 0 then
        set pmi_memory.cache to 0
    end
    set pmi_memory.swap_used to saturated_add(pmi_memory.swap_total, -pmi_memory.swap_free)
    if pmi_memory.swap_used < 0 then
        set pmi_memory.swap_used to 0
    end
    if pmi_memory.total > 0 then
        set pmi_memory.used_percent to clamp(finite_or(saturated_multiply(pmi_memory.used / pmi_memory.total, 100), 0), 0, 100)
        set pmi_memory.available_percent to clamp(finite_or(saturated_multiply(pmi_memory.available / pmi_memory.total, 100), 0), 0, 100)
    end
    if pmi_memory.swap_total > 0 then
        set pmi_memory.swap_percent to clamp(finite_or(saturated_multiply(pmi_memory.swap_used / pmi_memory.swap_total, 100), 0), 0, 100)
    end
    if pmi_invalid is yes then
        // Invalid entries are ignored while valid fields remain usable so a
        // single corrupt line does not discard all memory telemetry.
        set pmi_memory.invalid to yes
    end
    give back pmi_memory
end
// ---- /proc/loadavg and /proc/uptime -------------------------------------
to strict_decimal_token(sdt_value)
    // Parse a single non-negative plain-decimal token for exported parsers.
    // Returns `nothing` as the distinct failure sentinel so callers can mark
    // invalid/degraded input instead of silently substituting 0.
    import BtopState
    if is_text(sdt_value) is no then
        give back nothing
    end
    if length(sdt_value) > MAX_NUMBER_TEXT_LENGTH then
        give back nothing
    end
    if BtopState.state_has_control_chars(sdt_value) is yes then
        give back nothing
    end
    set sdt_text to text.trim(sdt_value)
    if length(sdt_text) > MAX_NUMBER_TEXT_LENGTH then
        give back nothing
    end
    // Reject scientific notation, hex, NaN/Infinity, embedded signs, and
    // malformed decimals before conversion; only plain decimal text is a
    // valid /proc numeric token.
    if regex.is_match(sdt_text, "\\A[0-9]+(\\.[0-9]+)?\\z") is no then
        give back nothing
    end
    if BtopState.decimal_token_exceeds_safe(sdt_text) is yes then
        give back nothing
    end
    if BtopState.decimal_token_precision_exceeds(sdt_text) is yes then
        give back nothing
    end
    set sdt_number to nothing
    try
        set sdt_number to to_number(sdt_text)
    catch sdt_error
        set sdt_number to nothing
    end
    if sdt_number is nothing then
        give back nothing
    end
    if is_number(sdt_number) is no then
        give back nothing
    end
    if sdt_number is not sdt_number then
        give back nothing
    end
    if sdt_number < 0 or sdt_number > MAX_SANE_PROC_NUMBER then
        give back nothing
    end
    give back sdt_number
end
to parse_loadavg(pla_value)
    set pla_invalid to {one: 0, five: 0, fifteen: 0, running: 0, total_tasks: 0, last_pid: 0, invalid: yes}
    if is_text(pla_value) is no then
        give back pla_invalid
    end
    // Enforce the proc byte ceiling before the tokenizer runs via the
    // bounded character-first, chunked byte-cap helper.
    if proc_text_within_byte_cap(pla_value) is no then
        give back pla_invalid
    end
    set pla_split to split_words_status(pla_value)
    // A truncated token stream can silently drop or shorten fields (for
    // example a huge last-pid token); reject it instead of returning a
    // partially parsed load record.
    if pla_split.truncated is yes then
        give back pla_invalid
    end
    set pla_words to pla_split.words
    // /proc/loadavg has at most five fields. Reject rows with extra tokens
    // consistently with collect_snapshot_from instead of silently ignoring
    // trailing garbage; require the three mandatory load fields.
    if length(pla_words) < 3 or length(pla_words) > 5 then
        give back pla_invalid
    end
    set pla_invalid_flag to no
    if length(pla_words) < 5 then
        // Short rows may still expose parsed prefix fields for diagnostics but
        // must carry an explicit invalid marker (missing task/pid fields).
        set pla_invalid_flag to yes
    end
    set pla_last_pid to 0
    if length(pla_words) > 4 then
        set pla_last_text to pla_words[4]
        set pla_last_number to digits_to_number(pla_last_text, MAX_SANE_PROC_NUMBER)
        if pla_last_number is not nothing then
            set pla_last_pid to pla_last_number
        else
            set pla_invalid_flag to yes
        end
    end
    // Mark malformed/negative/non-finite load tokens invalid before clamping
    // them to zero, so direct callers can distinguish corrupt rows.
    if strict_decimal_token(pla_words[0]) is nothing or strict_decimal_token(pla_words[1]) is nothing or strict_decimal_token(pla_words[2]) is nothing then
        set pla_invalid_flag to yes
    end
    // Clamp non-finite/negative load averages at parse time so degraded
    // snapshots never render negative or non-finite load values.
    set pla_load to {one: finite_or(nonnegative(number_at(pla_words, 0)), 0), five: finite_or(nonnegative(number_at(pla_words, 1)), 0), fifteen: finite_or(nonnegative(number_at(pla_words, 2)), 0), running: 0, total_tasks: 0, last_pid: pla_last_pid, invalid: no}
    // Task counts must be exactly <digits>/<digits> (is_task_counts), so
    // malformed rows such as 1/2/3 cannot silently parse as running=1,
    // total=2. Oversized fields fail closed to zero individually.
    if length(pla_words) > 3 then
        if is_task_counts(pla_words[3]) is yes then
            set pla_counts to text.split(pla_words[3], "/")
            if length(pla_counts) is 2 then
                set pla_running to digits_to_number(pla_counts[0], MAX_SANE_PROC_NUMBER)
                if pla_running is not nothing then
                    set pla_load.running to pla_running
                else
                    set pla_invalid_flag to yes
                end
                set pla_total to digits_to_number(pla_counts[1], MAX_SANE_PROC_NUMBER)
                if pla_total is not nothing then
                    set pla_load.total_tasks to pla_total
                else
                    set pla_invalid_flag to yes
                end
            else
                set pla_invalid_flag to yes
            end
        else
            set pla_invalid_flag to yes
        end
    end
    if pla_invalid_flag is yes then
        set pla_load.invalid to yes
    end
    give back pla_load
end
to parse_uptime(pup_value)
    // /proc/uptime contains "seconds.idle" fields. Malformed direct input must
    // fail closed with an explicit `invalid: yes` marker and a zeroed record;
    // it must never be reported as a plausible "0s" sample. The token parser
    // returns a distinct `nothing` sentinel on failure, so the invalid path is
    // observable and cannot be masked by a numeric fallback.
    set pup_invalid to {seconds: 0, days: 0, hours: 0, minutes: 0, text: format_duration(0), invalid: yes}
    if is_text(pup_value) is no then
        give back pup_invalid
    end
    if proc_text_within_byte_cap(pup_value) is no then
        give back pup_invalid
    end
    set pup_split to split_words_status(pup_value)
    if pup_split.truncated is yes then
        give back pup_invalid
    end
    set pup_words to pup_split.words
    // /proc/uptime has at most two numeric fields (uptime, idle); reject
    // extra-token rows rather than silently parsing only the leading token.
    if length(pup_words) < 1 or length(pup_words) > 2 then
        give back pup_invalid
    end
    set pup_seconds to strict_decimal_token(pup_words[0])
    if pup_seconds is nothing then
        give back pup_invalid
    end
    // Validate the idle field too when present so a malformed second column
    // cannot pass as a healthy sample.
    if length(pup_words) > 1 then
        if strict_decimal_token(pup_words[1]) is nothing then
            give back pup_invalid
        end
    end
    set pup_total to math.floor(pup_seconds)
    give back {seconds: pup_seconds, days: math.floor(pup_total / 86400), hours: math.floor(pup_total % 86400 / 3600), minutes: math.floor(pup_total % 3600 / 60), text: format_duration(pup_seconds), invalid: no}
end
// ---- Rolling sparkline history ------------------------------------------
to initial_history(ihs_capacity)
    set ihs_capacity_safe to clamp(math.floor(finite_or(ihs_capacity, 1)), 1, CORE_MAX_HISTORY_CAPACITY)
    give back {capacity: ihs_capacity_safe, cpu: [], mem: [], swap: [], cores: [], baseline: nothing, session: "", started_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"), saves: 0, errors: 0, loads: 0, corruptions: 0}
end
to sanitize_history_value(shv_value)
    // History samples are finite percentages in 0..100 for checkpoint_valid.
    // Map non-finite/non-numeric/negative input to 0 and clamp finite values
    // above 100 so crafted views cannot poison in-memory history.
    if is_number(shv_value) is no then
        give back 0
    end
    if shv_value is not shv_value then
        give back 0
    end
    if shv_value < 0 then
        give back 0
    end
    if shv_value > MAX_FINITE_NUMBER then
        // Non-finite positive values (Infinity) map to 0; the exact finite
        // MAX_FINITE_NUMBER stays finite and clamps to 100 below.
        give back 0
    end
    if shv_value > 100 then
        give back 100
    end
    give back shv_value
end
to append_sample(asp_values, asp_value, asp_capacity)
    set asp_values_safe to asp_values
    if is_list(asp_values_safe) is no then
        set asp_values_safe to []
    end
    set asp_capacity_safe to clamp(math.floor(finite_or(asp_capacity, 1)), 1, CORE_MAX_HISTORY_CAPACITY)
    set asp_start to 0
    if length(asp_values_safe) >= asp_capacity_safe then
        set asp_start to length(asp_values_safe) - asp_capacity_safe + 1
    end
    set asp_out to []
    set asp_index to 0
    for each asp_item in asp_values_safe
        if asp_index >= asp_start then
            set asp_out to push(asp_out, sanitize_history_value(asp_item))
        end
        set asp_index to asp_index + 1
    end
    set asp_value_safe to sanitize_history_value(asp_value)
    set asp_out to push(asp_out, asp_value_safe)
    give back asp_out
end
to max_history_cores(mhc_capacity)
    set mhc_cap to clamp(math.floor(finite_or(mhc_capacity, 1)), 1, CORE_MAX_HISTORY_CAPACITY)
    set mhc_remaining to CORE_MAX_HISTORY_SAMPLES - (mhc_cap * 3)
    if mhc_remaining <= 0 then
        give back 0
    end
    set mhc_count to math.floor(mhc_remaining / mhc_cap)
    if mhc_count > CORE_MAX_CORES then
        give back CORE_MAX_CORES
    end
    if mhc_count < 0 then
        give back 0
    end
    give back mhc_count
end
to update_core_history(uch_previous, uch_cores, uch_capacity)
    import BtopState
    set uch_previous_safe to uch_previous
    if is_list(uch_previous_safe) is no then
        set uch_previous_safe to []
    end
    set uch_cores_safe to uch_cores
    if is_list(uch_cores_safe) is no then
        set uch_cores_safe to []
    end
    set uch_out to []
    set uch_seen to []
    set uch_max_cores to max_history_cores(uch_capacity)
    set uch_scanned to 0
    for each uch_core in uch_cores_safe
        if length(uch_out) >= uch_max_cores or uch_scanned >= CORE_MAX_LIST_SCAN then
            break
        end
        set uch_scanned to uch_scanned + 1
        if length(uch_out) < uch_max_cores and is_record(uch_core) then
            set uch_name to BtopState.field(uch_core, "name", nothing)
            // Only canonical logical core IDs (cpu0, cpu1, ...) may enter
            // persisted history; noncanonical/control/non-text names are
            // dropped rather than carried until checkpoint validation fails.
            if is_text(uch_name) is yes and canonical_core_name(uch_name) is uch_name then
                set uch_duplicate to no
                for each uch_seen_name in uch_seen
                    if uch_seen_name is uch_name then
                        set uch_duplicate to yes
                    end
                end
                if uch_duplicate is no then
                    set uch_seen to push(uch_seen, uch_name)
                    set uch_values to []
                    set uch_prior to find_core(uch_previous_safe, uch_name)
                    if uch_prior is not nothing then
                        set uch_prior_values to BtopState.field(uch_prior, "values", nothing)
                        if is_list(uch_prior_values) is yes then
                            set uch_values to uch_prior_values
                        end
                    end
                    set uch_next to append_sample(uch_values, BtopState.field(uch_core, "usage", 0), uch_capacity)
                    set uch_out to push(uch_out, {name: uch_name, values: uch_next})
                end
            end
        end
    end
    give back uch_out
end
to update_history_with_baseline(uhb_history, uhb_cpu, uhb_mem, uhb_swap, uhb_cores, uhb_baseline)
    import BtopState
    set uhb_capacity to clamp(math.floor(finite_or(BtopState.field(uhb_history, "capacity", 1), 1)), 1, CORE_MAX_HISTORY_CAPACITY)
    set uhb_meta to BtopState.sanitize_history_metadata(uhb_history)
    set uhb_baseline_clone to nothing
    if uhb_baseline is not nothing then
        set uhb_baseline_clone to clone_record(uhb_baseline)
        if is_record(uhb_baseline_clone) is no then
            set uhb_baseline_clone to nothing
        end
    end
    give back {capacity: uhb_capacity, cpu: append_sample(BtopState.field(uhb_history, "cpu", []), uhb_cpu, uhb_capacity), mem: append_sample(BtopState.field(uhb_history, "mem", []), uhb_mem, uhb_capacity), swap: append_sample(BtopState.field(uhb_history, "swap", []), uhb_swap, uhb_capacity), cores: update_core_history(BtopState.field(uhb_history, "cores", []), uhb_cores, uhb_capacity), baseline: uhb_baseline_clone, session: uhb_meta.session, started_at: uhb_meta.started_at, saves: uhb_meta.saves, errors: uhb_meta.errors, loads: uhb_meta.loads, corruptions: uhb_meta.corruptions}
end
to update_history(uhs_history, uhs_cpu, uhs_mem, uhs_swap, uhs_cores)
    import BtopState
    give back update_history_with_baseline(uhs_history, uhs_cpu, uhs_mem, uhs_swap, uhs_cores, BtopState.field(uhs_history, "baseline", nothing))
end
to core_values(cvl_histories, cvl_name)
    import BtopState
    if is_list(cvl_histories) is no or is_text(cvl_name) is no then
        give back []
    end
    for each cvl_entry in cvl_histories
        if is_record(cvl_entry) is yes and BtopState.field(cvl_entry, "name", nothing) is cvl_name then
            set cvl_values to BtopState.field(cvl_entry, "values", nothing)
            if is_list(cvl_values) is yes then
                // Return a detached copy so callers cannot mutate shared
                // history through the returned alias.
                set cvl_out to []
                for each cvl_value in cvl_values
                    set cvl_out to push(cvl_out, cvl_value)
                end
                give back cvl_out
            end
            give back []
        end
    end
    give back []
end
// ---- Snapshots and views -------------------------------------------------
to read_proc_text_status(rts_path)
    // Proc-limited shared reader lives in BtopState so proc and state paths
    // enforce identical path validation, lstat pre/post checks, empty-file
    // rejection, NUL/binary rejection, and bounded-read limits.
    import BtopState
    set rts_status to BtopState.read_text_status_limited(rts_path, CORE_MAX_PROC_BYTES)
    give back {ok: rts_status.ok, text: rts_status.text, message: rts_status.message, too_large: rts_status.too_large, irregular: rts_status.irregular}
end
to read_text_status_for_root(rtsr_path, rtsr_proc_root)
    // Root-aware reader classifies proc pseudo-files as volatile relative to
    // the configured proc root instead of hardcoded /proc, so bind-mounted
    // roots do not fail content-digest binding on every refresh.
    import BtopState
    set rtsr_status to BtopState.read_text_status_limited_for_root(rtsr_path, CORE_MAX_PROC_BYTES, rtsr_proc_root)
    give back {ok: rtsr_status.ok, text: rtsr_status.text, message: rtsr_status.message, too_large: rtsr_status.too_large, irregular: rtsr_status.irregular}
end
to proc_root_path(prp_root)
    import BtopState
    // Lexical validation only; callers must fail closed on an empty result
    // instead of silently falling back to the host /proc.
    if is_text(prp_root) is no then
        give back ""
    end
    set prp_clean to text.trim(prp_root)
    if prp_clean is "" then
        give back ""
    end
    if length(prp_clean) > MAX_PATH_TEXT_LENGTH then
        give back ""
    end
    if length(bytes.from_text(prp_clean)) > MAX_PATH_TEXT_LENGTH then
        give back ""
    end
    if BtopState.state_has_control_chars(prp_clean) is yes then
        give back ""
    end
    if text.contains(prp_clean, "\\") is yes then
        give back ""
    end
    if BtopState.path_has_traversal(prp_clean) is yes then
        give back ""
    end
    while length(prp_clean) > 1 and text.ends_with(prp_clean, "/")
        set prp_clean to text.slice(prp_clean, 0, length(prp_clean) - 1)
    end
    if BtopState.path_is_canonical_lexical(prp_clean) is no then
        give back ""
    end
    give back prp_clean
end
to proc_root_is_relative(prr_root)
    set prr_clean to proc_root_path(prr_root)
    if prr_clean is "" then
        give back nothing
    end
    if text.starts_with(prr_clean, "/") is yes then
        give back no
    end
    give back yes
end
to proc_root_policy_status()
    // Relative --proc-root values are accepted for fixture/test workflow but
    // resolve against the process working directory (no cwd/chdir API is
    // exposed), so production callers should pass an absolute path. The
    // parser still rejects empty, traversal, control-character, and
    // backslash forms before any filesystem access.
    give back {ok: yes, relative_allowed: yes, relative_resolution: "process-working-directory", absolute_allowed: yes, traversal_rejected: yes, empty_rejected: yes, recommended: "absolute-path", message: "relative proc roots resolve against the process working directory; pass an absolute --proc-root in production"}
end
to proc_file(prf_root, prf_name)
    set prf_base to proc_root_path(prf_root)
    if prf_base is "" then
        give back ""
    end
    if prf_base is "/" then
        give back "/" + prf_name
    end
    give back prf_base + "/" + prf_name
end
to clock_sample_valid(csv_clock)
    import BtopState
    if is_record(csv_clock) is no then
        give back no
    end
    set csv_seconds to finite_or(BtopState.field(csv_clock, "seconds", nothing), nothing)
    set csv_nanos to finite_or(BtopState.field(csv_clock, "nanoseconds", 0), nothing)
    if csv_seconds is nothing or csv_nanos is nothing then
        give back no
    end
    if csv_seconds < 0 or csv_nanos < 0 or csv_nanos >= 1000000000 then
        give back no
    end
    if math.floor(csv_seconds) is not csv_seconds or math.floor(csv_nanos) is not csv_nanos then
        give back no
    end
    give back yes
end
to clock_regression_detected(crd_start, crd_end)
    // Wall-clock readings are not monotonic; a backwards jump or invalid
    // reading cannot bound elapsed time and must degrade the sample.
    if clock_sample_valid(crd_start) is no or clock_sample_valid(crd_end) is no then
        give back yes
    end
    if crd_end.seconds < crd_start.seconds then
        give back yes
    end
    if crd_end.seconds is crd_start.seconds and crd_end.nanoseconds < crd_start.nanoseconds then
        give back yes
    end
    give back no
end
to snapshot_generation_digest(sgd_stat, sgd_meminfo, sgd_load, sgd_uptime)
    if is_text(sgd_stat) is no or is_text(sgd_meminfo) is no or is_text(sgd_load) is no or is_text(sgd_uptime) is no then
        give back ""
    end
    set sgd_stat_hash to hash.sha256(sgd_stat)
    set sgd_mem_hash to hash.sha256(sgd_meminfo)
    set sgd_load_hash to hash.sha256(sgd_load)
    set sgd_uptime_hash to hash.sha256(sgd_uptime)
    give back hash.sha256(sgd_stat_hash + "|" + sgd_mem_hash + "|" + sgd_load_hash + "|" + sgd_uptime_hash)
end
to snapshot_generation_matches(sgm_first, sgm_second)
    if is_text(sgm_first) is no or is_text(sgm_second) is no then
        give back no
    end
    if sgm_first is "" or sgm_second is "" then
        give back no
    end
    give back sgm_first is sgm_second
end
to snapshot_cpu_invariants(sci_cpu, sci_cores)
    import BtopState
    // Cross-validate aggregate counters against the per-core rows. In /proc/stat
    // the aggregate is not necessarily the exact sum (hotplug/offline cores),
    // but it must never be smaller than the readable per-core totals, and every
    // counter must be finite/non-negative. A mismatch indicates torn or
    // inconsistent generation reads and degrades the snapshot.
    set sci_result to {ok: no, total_ok: no, busy_ok: no, core_count_ok: no, aggregate_total: 0, aggregate_busy: 0, core_total: 0, core_busy: 0, reason: ""}
    if is_record(sci_cpu) is no or is_list(sci_cores) is no then
        set sci_result.reason to "malformed_shape"
        give back sci_result
    end
    set sci_aggregate_total to finite_or(BtopState.field(sci_cpu, "total", nothing), nothing)
    set sci_aggregate_busy to finite_or(BtopState.field(sci_cpu, "busy", nothing), nothing)
    if sci_aggregate_total is nothing or sci_aggregate_busy is nothing then
        set sci_result.reason to "nonfinite_aggregate"
        give back sci_result
    end
    if sci_aggregate_total < 0 or sci_aggregate_busy < 0 then
        set sci_result.reason to "negative_aggregate"
        give back sci_result
    end
    set sci_result.aggregate_total to sci_aggregate_total
    set sci_result.aggregate_busy to sci_aggregate_busy
    set sci_core_total to 0
    set sci_core_busy to 0
    set sci_core_seen to 0
    for each sci_core in sci_cores
        if is_record(sci_core) is no then
            set sci_result.reason to "malformed_core"
            give back sci_result
        end
        set sci_one_total to finite_or(BtopState.field(sci_core, "total", nothing), nothing)
        set sci_one_busy to finite_or(BtopState.field(sci_core, "busy", nothing), nothing)
        if sci_one_total is nothing or sci_one_busy is nothing then
            set sci_result.reason to "nonfinite_core"
            give back sci_result
        end
        if sci_one_total < 0 or sci_one_busy < 0 then
            set sci_result.reason to "negative_core"
            give back sci_result
        end
        set sci_core_total to saturated_add(sci_core_total, sci_one_total)
        if sci_core_total > MAX_SANE_PROC_NUMBER then
            set sci_core_total to MAX_SANE_PROC_NUMBER
        end
        set sci_core_busy to saturated_add(sci_core_busy, sci_one_busy)
        if sci_core_busy > MAX_SANE_PROC_NUMBER then
            set sci_core_busy to MAX_SANE_PROC_NUMBER
        end
        set sci_core_seen to sci_core_seen + 1
    end
    set sci_result.core_total to sci_core_total
    set sci_result.core_busy to sci_core_busy
    set sci_result.total_ok to sci_aggregate_total >= sci_core_total
    set sci_result.busy_ok to sci_aggregate_busy >= sci_core_busy
    set sci_result.core_count_ok to sci_core_seen is length(sci_cores)
    if sci_result.total_ok is yes and sci_result.busy_ok is yes and sci_result.core_count_ok is yes then
        set sci_result.ok to yes
        set sci_result.reason to "ok"
    else if sci_result.total_ok is no or sci_result.busy_ok is no then
        set sci_result.reason to "aggregate_below_cores"
    else
        set sci_result.reason to "core_count_mismatch"
    end
    give back sci_result
end
to snapshot_generation_status(sgs_clock_start, sgs_clock_end, sgs_generation_first, sgs_generation_second, sgs_generation_checked, sgs_cpu, sgs_cores)
    // Pure aggregation seam combining clock monotonicity, generation stability,
    // and CPU counter invariants so deterministic tests can inject races and
    // clock rollbacks without relying on host scheduling.
    set sgs_clock_ok to clock_regression_detected(sgs_clock_start, sgs_clock_end) is no
    set sgs_generation_ok to yes
    if sgs_generation_checked is yes then
        set sgs_generation_ok to snapshot_generation_matches(sgs_generation_first, sgs_generation_second)
    end
    set sgs_invariants to snapshot_cpu_invariants(sgs_cpu, sgs_cores)
    set sgs_degraded to yes
    set sgs_reason to "ok"
    if sgs_clock_ok is no then
        set sgs_reason to "clock_regression"
    else if sgs_generation_ok is no then
        set sgs_reason to "generation_mismatch"
    else if sgs_invariants.ok is no then
        set sgs_reason to "cpu_invariant_mismatch"
    else
        set sgs_degraded to no
    end
    give back {ok: sgs_degraded is no, degraded: sgs_degraded, clock_ok: sgs_clock_ok, generation_ok: sgs_generation_ok, cpu_invariants_ok: sgs_invariants.ok, reason: sgs_reason}
end
to collect_snapshot_from(csf_root)
    set csf_root_path to proc_root_path(csf_root)
    // Bind the sample window to wall-clock start/end readings so a clock
    // regression during collection is detected and degrades the snapshot.
    set csf_clock_start to time.now()
    set csf_stat_file to read_text_status_for_root(proc_file(csf_root_path, "stat"), csf_root_path)
    set csf_meminfo_file to read_text_status_for_root(proc_file(csf_root_path, "meminfo"), csf_root_path)
    set csf_load_file to read_text_status_for_root(proc_file(csf_root_path, "loadavg"), csf_root_path)
    set csf_uptime_file to read_text_status_for_root(proc_file(csf_root_path, "uptime"), csf_root_path)
    set csf_stat_text to csf_stat_file.text
    set csf_meminfo_text to csf_meminfo_file.text
    set csf_stat_split to split_lines_status(csf_stat_text)
    set csf_parsed to parse_cpu_lines(csf_stat_split.lines)
    set csf_memory to parse_meminfo(csf_meminfo_text)
    set csf_load to parse_loadavg(csf_load_file.text)
    set csf_uptime to parse_uptime(csf_uptime_file.text)
    set csf_generation_first to snapshot_generation_digest(csf_stat_text, csf_meminfo_text, csf_load_file.text, csf_uptime_file.text)
    set csf_generation_checked to no
    set csf_generation_second to csf_generation_first
    set csf_generation_mismatch to no
    // Custom roots contain regular files whose content can be swapped between
    // the four individual reads. Re-read once and compare combined digests to
    // bind the sample to a consistent generation. The real kernel /proc view
    // is volatile by design, so its cross-file generation check is skipped.
    if csf_stat_file.ok is yes and csf_meminfo_file.ok is yes and csf_load_file.ok is yes and csf_uptime_file.ok is yes and csf_root_path is not "/proc" and csf_root_path is not "/" then
        set csf_stat_again to read_text_status_for_root(proc_file(csf_root_path, "stat"), csf_root_path)
        set csf_meminfo_again to read_text_status_for_root(proc_file(csf_root_path, "meminfo"), csf_root_path)
        set csf_load_again to read_text_status_for_root(proc_file(csf_root_path, "loadavg"), csf_root_path)
        set csf_uptime_again to read_text_status_for_root(proc_file(csf_root_path, "uptime"), csf_root_path)
        set csf_generation_checked to yes
        if csf_stat_again.ok is no or csf_meminfo_again.ok is no or csf_load_again.ok is no or csf_uptime_again.ok is no then
            set csf_generation_mismatch to yes
        else
            set csf_generation_second to snapshot_generation_digest(csf_stat_again.text, csf_meminfo_again.text, csf_load_again.text, csf_uptime_again.text)
            if snapshot_generation_matches(csf_generation_first, csf_generation_second) is no then
                set csf_generation_mismatch to yes
            end
        end
    end
    set csf_now to time.now()
    set csf_clock_regressed to clock_regression_detected(csf_clock_start, csf_now)
    set csf_cpu_count to larger(1, length(csf_parsed.cores))
    set csf_degraded to no
    if csf_stat_file.ok is no or csf_meminfo_file.ok is no or csf_load_file.ok is no or csf_uptime_file.ok is no then
        set csf_degraded to yes
    end
    if csf_clock_regressed is yes then
        set csf_degraded to yes
    end
    if csf_generation_mismatch is yes then
        set csf_degraded to yes
    end
    if csf_stat_text is "" or csf_meminfo_text is "" then
        set csf_degraded to yes
    end
    if csf_stat_text is not "" and csf_parsed.aggregate.total <= 0 then
        set csf_degraded to yes
    end
    if csf_stat_text is not "" and csf_parsed.aggregate.invalid is yes then
        set csf_degraded to yes
    end
    if csf_stat_text is not "" and length(csf_parsed.cores) is 0 then
        set csf_degraded to yes
    end
    for each csf_core in csf_parsed.cores
        if csf_core.invalid is yes then
            set csf_degraded to yes
        end
    end
    if csf_stat_text is not "" and csf_parsed.missing_aggregate is yes then
        set csf_degraded to yes
    end
    if csf_stat_text is not "" and csf_parsed.duplicate_aggregate is yes then
        set csf_degraded to yes
    end
    if csf_stat_text is not "" and csf_parsed.duplicate_cores is yes then
        set csf_degraded to yes
    end
    if csf_stat_text is not "" and csf_parsed.cores_truncated is yes then
        set csf_degraded to yes
    end
    if csf_stat_split.truncated is yes then
        set csf_degraded to yes
    end
    if csf_stat_text is not "" and csf_parsed.sanitized_names is yes then
        set csf_degraded to yes
    end
    if csf_stat_text is not "" and csf_parsed.malformed_names is yes then
        set csf_degraded to yes
    end
    set csf_cpu_invariants to snapshot_cpu_invariants(csf_parsed.aggregate, csf_parsed.cores)
    if csf_stat_text is not "" and csf_cpu_invariants.ok is no then
        set csf_degraded to yes
    end
    if csf_memory.invalid is yes then
        set csf_degraded to yes
    end
    if finite_or(csf_parsed.aggregate.total, -1) < 0 or finite_or(csf_parsed.aggregate.busy, -1) < 0 then
        set csf_degraded to yes
    end
    if csf_meminfo_text is not "" then
        if csf_memory.total <= 0 or csf_memory.has_mem_total is no then
            set csf_degraded to yes
        end
        if csf_memory.has_mem_free is no and csf_memory.has_mem_available is no then
            set csf_degraded to yes
        end
    end
    if finite_or(csf_memory.total, -1) < 0 or finite_or(csf_memory.used, -1) < 0 or finite_or(csf_memory.swap_total, -1) < 0 or finite_or(csf_memory.swap_used, -1) < 0 then
        set csf_degraded to yes
    end
    if finite_or(csf_load.one, -1) < 0 or finite_or(csf_load.five, -1) < 0 or finite_or(csf_load.fifteen, -1) < 0 then
        set csf_degraded to yes
    end
    if csf_load.one > MAX_SANE_PROC_NUMBER or csf_load.five > MAX_SANE_PROC_NUMBER or csf_load.fifteen > MAX_SANE_PROC_NUMBER then
        set csf_degraded to yes
    end
    if csf_uptime.seconds > MAX_SANE_PROC_NUMBER then
        set csf_degraded to yes
    end
    if has_negative_number(csf_stat_text) is yes or has_negative_number(csf_meminfo_text) is yes then
        set csf_degraded to yes
    end
    set csf_load_split to split_words_status(csf_load_file.text)
    set csf_load_words to csf_load_split.words
    if csf_load_split.truncated is yes then
        set csf_degraded to yes
    end
    if length(csf_load_words) is not 5 then
        set csf_degraded to yes
    else
        for each csf_load_index in [0, 1, 2]
            set csf_load_token to number_or(csf_load_words[csf_load_index], nothing)
            if csf_load_token is nothing then
                set csf_degraded to yes
            else if csf_load_token < 0 or csf_load_token > MAX_SANE_PROC_NUMBER then
                set csf_degraded to yes
            end
        end
        if not is_task_counts(csf_load_words[3]) then
            set csf_degraded to yes
        else
            set csf_task_parts to text.split(csf_load_words[3], "/")
            set csf_task_running to digits_to_number(text_at(csf_task_parts, 0, ""), MAX_SANE_PROC_NUMBER)
            set csf_task_total to digits_to_number(text_at(csf_task_parts, 1, ""), MAX_SANE_PROC_NUMBER)
            if csf_task_running is nothing or csf_task_total is nothing then
                set csf_degraded to yes
            end
        end
        set csf_last_pid_token to digits_to_number(csf_load_words[4], MAX_SANE_PROC_NUMBER)
        if csf_last_pid_token is nothing then
            set csf_degraded to yes
        end
    end
    if finite_or(csf_load.running, -1) < 0 or finite_or(csf_load.total_tasks, -1) < 0 or finite_or(csf_load.last_pid, -1) < 0 then
        set csf_degraded to yes
    end
    if csf_load.running > MAX_SANE_PROC_NUMBER or csf_load.total_tasks > MAX_SANE_PROC_NUMBER or csf_load.last_pid > MAX_SANE_PROC_NUMBER then
        set csf_degraded to yes
    end
    if math.floor(csf_load.running) is not csf_load.running or math.floor(csf_load.total_tasks) is not csf_load.total_tasks or math.floor(csf_load.last_pid) is not csf_load.last_pid then
        set csf_degraded to yes
    end
    if csf_load.invalid is yes then
        set csf_degraded to yes
    end
    if csf_uptime.invalid is yes then
        set csf_degraded to yes
    end
    set csf_uptime_split to split_words_status(csf_uptime_file.text)
    set csf_uptime_words to csf_uptime_split.words
    if csf_uptime_split.truncated is yes then
        set csf_degraded to yes
    end
    if length(csf_uptime_words) is not 2 then
        set csf_degraded to yes
    else
        for each csf_uptime_index in [0, 1]
            set csf_uptime_token to number_or(csf_uptime_words[csf_uptime_index], nothing)
            if csf_uptime_token is nothing then
                set csf_degraded to yes
            else if csf_uptime_token < 0 or csf_uptime_token > MAX_SANE_PROC_NUMBER then
                set csf_degraded to yes
            end
        end
    end
    set csf_errors to []
    if csf_stat_file.ok is no then
        set csf_errors to push(csf_errors, "stat unavailable: " + csf_stat_file.message)
    end
    if csf_meminfo_file.ok is no then
        set csf_errors to push(csf_errors, "meminfo unavailable: " + csf_meminfo_file.message)
    end
    if csf_load_file.ok is no then
        set csf_errors to push(csf_errors, "loadavg unavailable: " + csf_load_file.message)
    end
    if csf_uptime_file.ok is no then
        set csf_errors to push(csf_errors, "uptime unavailable: " + csf_uptime_file.message)
    end
    if csf_uptime.invalid is yes then
        set csf_errors to push(csf_errors, "uptime row is malformed or invalid")
    end
    if csf_parsed.aggregate.invalid is yes then
        set csf_errors to push(csf_errors, "invalid aggregate cpu counters in stat")
    end
    set csf_invalid_core_reported to no
    for each csf_core in csf_parsed.cores
        if csf_core.invalid is yes and csf_invalid_core_reported is no then
            set csf_errors to push(csf_errors, "invalid per-core cpu counters in stat")
            set csf_invalid_core_reported to yes
        end
    end
    if csf_parsed.missing_aggregate is yes and csf_stat_text is not "" then
        set csf_errors to push(csf_errors, "missing aggregate cpu row in stat")
    end
    if csf_parsed.duplicate_aggregate is yes then
        set csf_errors to push(csf_errors, "duplicate aggregate cpu rows in stat")
    end
    if csf_parsed.duplicate_cores is yes then
        set csf_errors to push(csf_errors, "duplicate per-core rows in stat")
    end
    if csf_parsed.cores_truncated is yes then
        set csf_errors to push(csf_errors, "core count exceeded " + to_text(CORE_MAX_CORES) + " limit in stat")
    end
    if csf_stat_split.truncated is yes then
        set csf_errors to push(csf_errors, "stat exceeded " + to_text(CORE_MAX_PROC_LINES) + " line limit")
    end
    if csf_parsed.sanitized_names is yes then
        set csf_errors to push(csf_errors, "control characters sanitized in core names")
    end
    if csf_parsed.malformed_names is yes then
        set csf_errors to push(csf_errors, "malformed per-core cpu names in stat")
    end
    if csf_memory.invalid is yes then
        set csf_errors to push(csf_errors, "meminfo contains invalid entries")
    end
    if finite_or(csf_memory.total, -1) < 0 or finite_or(csf_memory.used, -1) < 0 or finite_or(csf_memory.swap_total, -1) < 0 or finite_or(csf_memory.swap_used, -1) < 0 then
        set csf_errors to push(csf_errors, "meminfo contains non-finite values")
    end
    if finite_or(csf_load.one, -1) < 0 or finite_or(csf_load.five, -1) < 0 or finite_or(csf_load.fifteen, -1) < 0 then
        set csf_errors to push(csf_errors, "loadavg contains non-finite values")
    end
    if csf_clock_regressed is yes then
        set csf_errors to push(csf_errors, "wall clock regressed during snapshot collection")
    end
    if csf_generation_mismatch is yes then
        set csf_errors to push(csf_errors, "proc generation changed during snapshot collection")
    end
    if csf_stat_text is not "" and csf_cpu_invariants.ok is no then
        set csf_errors to push(csf_errors, "cpu aggregate/core counter invariant mismatch: " + csf_cpu_invariants.reason)
    end
    if csf_degraded is yes and length(csf_errors) is 0 then
        set csf_errors to push(csf_errors, "proc data is incomplete or malformed")
    end
    give back {cpu: csf_parsed.aggregate, cores: csf_parsed.cores, cpu_count: csf_cpu_count, memory: csf_memory, load: csf_load, uptime: csf_uptime, time_text: time.format(csf_now.seconds, "%H:%M:%S"), epoch: csf_now.seconds, clock_start_epoch: csf_clock_start.seconds, clock_end_epoch: csf_now.seconds, clock_monotonic: csf_clock_regressed is no, generation_checked: csf_generation_checked, generation_ok: csf_generation_mismatch is no, proc_root: csf_root_path, degraded: csf_degraded, errors: bounded_errors_list(csf_errors)}
end
to collect_snapshot()
    give back collect_snapshot_from("/proc")
end
to snapshot_cpu_safe(scs_value, scs_fallback_name)
    import BtopState
    set scs_name to "cpu"
    if is_text(scs_fallback_name) is yes then
        set scs_fallback_clean to truncate_display_text(scs_fallback_name, MAX_CORE_NAME_LENGTH)
        if scs_fallback_clean is not "" then
            set scs_name to scs_fallback_clean
        end
    end
    if is_record(scs_value) is no then
        give back zero_cpu(scs_name)
    end
    set scs_name_field to BtopState.field(scs_value, "name", scs_name)
    if is_text(scs_name_field) is yes then
        set scs_name_field to truncate_display_text(scs_name_field, MAX_CORE_NAME_LENGTH)
        if scs_name_field is not "" then
            set scs_name to scs_name_field
        end
    end
    set scs_out to zero_cpu(scs_name)
    set scs_out.user to safe_cpu_number(BtopState.field(scs_value, "user", 0))
    set scs_out.nice to safe_cpu_number(BtopState.field(scs_value, "nice", 0))
    set scs_out.system to safe_cpu_number(BtopState.field(scs_value, "system", 0))
    set scs_out.idle to safe_cpu_number(BtopState.field(scs_value, "idle", 0))
    set scs_out.iowait to safe_cpu_number(BtopState.field(scs_value, "iowait", 0))
    set scs_out.irq to safe_cpu_number(BtopState.field(scs_value, "irq", 0))
    set scs_out.softirq to safe_cpu_number(BtopState.field(scs_value, "softirq", 0))
    set scs_out.steal to safe_cpu_number(BtopState.field(scs_value, "steal", 0))
    set scs_out.guest to safe_cpu_number(BtopState.field(scs_value, "guest", 0))
    set scs_out.guest_nice to safe_cpu_number(BtopState.field(scs_value, "guest_nice", 0))
    set scs_out.total to safe_cpu_number(BtopState.field(scs_value, "total", 0))
    set scs_out.busy to safe_cpu_number(BtopState.field(scs_value, "busy", 0))
    give back scs_out
end
to name_in_list(nml_names, nml_name)
    for each nml_known in nml_names
        if nml_known is nml_name then
            give back yes
        end
    end
    give back no
end
to snapshot_cores_safe(scns_value)
    set scns_out to []
    set scns_seen to []
    if is_list(scns_value) is no then
        give back scns_out
    end
    set scns_index to 0
    set scns_scanned to 0
    for each scns_item in scns_value
        if length(scns_out) >= CORE_MAX_CORES or scns_scanned >= CORE_MAX_LIST_SCAN then
            break
        end
        set scns_scanned to scns_scanned + 1
        if is_record(scns_item) is yes and length(scns_out) < CORE_MAX_CORES then
            set scns_core to snapshot_cpu_safe(scns_item, "cpu" + to_text(scns_index))
            if name_in_list(scns_seen, scns_core.name) is no then
                set scns_seen to push(scns_seen, scns_core.name)
                set scns_out to push(scns_out, scns_core)
            end
        end
        set scns_index to scns_index + 1
    end
    give back scns_out
end
to clean_render_text(crt_value, crt_fallback, crt_limit)
    // Render-boundary hardening: sanitize unconditionally and bound both
    // fields even when the producer already cleaned them. The byte cap uses
    // the explicit UTF-8 byte helper so multibyte input stays bounded too.
    import BtopState
    if is_text(crt_value) is no then
        give back crt_fallback
    end
    if crt_value is "" then
        give back crt_fallback
    end
    set crt_clean to sanitize_display_text(crt_value)
    set crt_clean to truncate_display_text(crt_clean, crt_limit)
    set crt_clean to BtopState.truncate_text_bytes(crt_clean, crt_limit)
    if crt_clean is "" then
        give back crt_fallback
    end
    give back crt_clean
end
to snapshot_view_safe(svs_value)
    import BtopState
    set svs_view to svs_value
    if is_record(svs_view) is no then
        set svs_view to {}
    end
    set svs_mem_input to BtopState.field(svs_view, "memory", {})
    if is_record(svs_mem_input) is no then
        set svs_mem_input to {}
    end
    set svs_memory to {total: clamp(finite_or(BtopState.field(svs_mem_input, "total", 0), 0), 0, MAX_SANE_PROC_NUMBER), free: clamp(finite_or(BtopState.field(svs_mem_input, "free", 0), 0), 0, MAX_SANE_PROC_NUMBER), available: clamp(finite_or(BtopState.field(svs_mem_input, "available", 0), 0), 0, MAX_SANE_PROC_NUMBER), buffers: 0, cached: 0, sreclaimable: 0, shmem: 0, swap_total: clamp(finite_or(BtopState.field(svs_mem_input, "swap_total", 0), 0), 0, MAX_SANE_PROC_NUMBER), swap_free: 0, used: clamp(finite_or(BtopState.field(svs_mem_input, "used", 0), 0), 0, MAX_SANE_PROC_NUMBER), used_percent: clamp(finite_or(BtopState.field(svs_mem_input, "used_percent", 0), 0), 0, 100), available_percent: clamp(finite_or(BtopState.field(svs_mem_input, "available_percent", 0), 0), 0, 100), cache: clamp(finite_or(BtopState.field(svs_mem_input, "cache", 0), 0), 0, MAX_SANE_PROC_NUMBER), swap_used: clamp(finite_or(BtopState.field(svs_mem_input, "swap_used", 0), 0), 0, MAX_SANE_PROC_NUMBER), swap_percent: clamp(finite_or(BtopState.field(svs_mem_input, "swap_percent", 0), 0), 0, 100)}
    set svs_load_input to BtopState.field(svs_view, "load", {})
    if is_record(svs_load_input) is no then
        set svs_load_input to {}
    end
    set svs_load to {one: clamp(finite_or(BtopState.field(svs_load_input, "one", 0), 0), 0, 1000000000), five: clamp(finite_or(BtopState.field(svs_load_input, "five", 0), 0), 0, 1000000000), fifteen: clamp(finite_or(BtopState.field(svs_load_input, "fifteen", 0), 0), 0, 1000000000), running: clamp(math.floor(finite_or(BtopState.field(svs_load_input, "running", 0), 0)), 0, 1000000000), total_tasks: clamp(math.floor(finite_or(BtopState.field(svs_load_input, "total_tasks", 0), 0)), 0, 1000000000), last_pid: clamp(math.floor(finite_or(BtopState.field(svs_load_input, "last_pid", 0), 0)), 0, 1000000000)}
    set svs_uptime_input to BtopState.field(svs_view, "uptime", {})
    if is_record(svs_uptime_input) is no then
        set svs_uptime_input to {}
    end
    set svs_uptime_seconds to clamp(finite_or(BtopState.field(svs_uptime_input, "seconds", 0), 0), 0, 315360000000)
    // Lazily format only when the field is absent/invalid; sanitize the
    // render boundary unconditionally rather than trusting the producer.
    set svs_uptime_text_raw to BtopState.field(svs_uptime_input, "text", nothing)
    if is_text(svs_uptime_text_raw) is no or svs_uptime_text_raw is "" then
        set svs_uptime_text to clean_render_text(format_duration(svs_uptime_seconds), "0s", 64)
    else
        set svs_uptime_text to clean_render_text(svs_uptime_text_raw, "", 64)
        if svs_uptime_text is "" then
            set svs_uptime_text to clean_render_text(format_duration(svs_uptime_seconds), "0s", 64)
        end
    end
    set svs_uptime to {seconds: svs_uptime_seconds, days: math.floor(svs_uptime_seconds / 86400), hours: math.floor(svs_uptime_seconds % 86400 / 3600), minutes: math.floor(svs_uptime_seconds % 3600 / 60), text: svs_uptime_text}
    set svs_cpu_count to clamp(math.floor(finite_or(BtopState.field(svs_view, "cpu_count", 1), 1)), 1, CORE_MAX_CORES)
    set svs_time_text_raw to BtopState.field(svs_view, "time_text", nothing)
    if is_text(svs_time_text_raw) is no or svs_time_text_raw is "" then
        set svs_time_text to "00:00:00"
    else
        set svs_time_text to clean_render_text(svs_time_text_raw, "00:00:00", 32)
    end
    set svs_degraded to no
    if BtopState.field(svs_view, "degraded", no) is yes then
        set svs_degraded to yes
    end
    set svs_errors_input to BtopState.field(svs_view, "errors", [])
    if is_list(svs_errors_input) is no then
        set svs_errors_input to []
    end
    set svs_errors to bounded_errors_list(svs_errors_input)
    set svs_proc_root to clean_render_text(BtopState.field(svs_view, "proc_root", nothing), "/proc", MAX_PATH_TEXT_LENGTH)
    give back {memory: svs_memory, load: svs_load, uptime: svs_uptime, cpu_count: svs_cpu_count, time_text: svs_time_text, proc_root: svs_proc_root, degraded: svs_degraded, errors: svs_errors}
end
to build_view(bvw_previous, bvw_current, bvw_history)
    import BtopState
    set bvw_previous_safe to bvw_previous
    if is_record(bvw_previous_safe) is no then
        set bvw_previous_safe to {}
    end
    set bvw_current_safe to bvw_current
    if is_record(bvw_current_safe) is no then
        set bvw_current_safe to {}
    end
    set bvw_prev_cpu to snapshot_cpu_safe(BtopState.field(bvw_previous_safe, "cpu", nothing), "cpu")
    set bvw_cur_cpu to snapshot_cpu_safe(BtopState.field(bvw_current_safe, "cpu", nothing), "cpu")
    set bvw_prev_cores to snapshot_cores_safe(BtopState.field(bvw_previous_safe, "cores", []))
    set bvw_cur_cores to snapshot_cores_safe(BtopState.field(bvw_current_safe, "cores", []))
    set bvw_usage to cpu_usage(bvw_prev_cpu, bvw_cur_cpu)
    set bvw_cores to core_usages(bvw_prev_cores, bvw_cur_cores)
    set bvw_normalized to snapshot_view_safe(bvw_current_safe)
    set bvw_snapshot_cpu_count to clamp(larger(bvw_normalized.cpu_count, length(bvw_cur_cores)), 1, CORE_MAX_CORES)
    set bvw_epoch to finite_or(BtopState.field(bvw_current_safe, "epoch", nothing), nothing)
    set bvw_prev_epoch to finite_or(BtopState.field(bvw_previous_safe, "epoch", nothing), nothing)
    set bvw_degraded to bvw_normalized.degraded
    set bvw_errors to bvw_normalized.errors
    if bvw_epoch is nothing then
        set bvw_epoch to nothing
    else if bvw_epoch < 0 or math.floor(bvw_epoch) is not bvw_epoch then
        set bvw_epoch to nothing
        set bvw_degraded to yes
        if length(bvw_errors) < CORE_MAX_ERRORS and length(bvw_errors) < CORE_MAX_ERROR_SCAN then
            set bvw_errors to push(bvw_errors, "snapshot epoch is invalid")
        end
    end
    if bvw_prev_epoch is not nothing then
        if bvw_epoch is not nothing then
            if bvw_epoch < bvw_prev_epoch then
                set bvw_degraded to yes
                if length(bvw_errors) < CORE_MAX_ERRORS and length(bvw_errors) < CORE_MAX_ERROR_SCAN then
                    set bvw_errors to push(bvw_errors, "wall clock regressed since previous sample")
                end
            end
        end
    end
    set bvw_errors to bounded_errors_list(bvw_errors)
    set bvw_normalized.degraded to bvw_degraded
    set bvw_normalized.errors to bvw_errors
    set bvw_snapshot to {cpu: bvw_cur_cpu, cores: bvw_cur_cores, cpu_count: bvw_snapshot_cpu_count, memory: bvw_normalized.memory, load: bvw_normalized.load, uptime: bvw_normalized.uptime, time_text: bvw_normalized.time_text, epoch: bvw_epoch, proc_root: bvw_normalized.proc_root, degraded: bvw_degraded, errors: bvw_errors}
    set bvw_next_history to update_history_with_baseline(bvw_history, bvw_usage, bvw_normalized.memory.used_percent, bvw_normalized.memory.swap_percent, bvw_cores, bvw_snapshot)
    give back {cpu_usage: bvw_usage, cores: bvw_cores, memory: bvw_normalized.memory, load: bvw_normalized.load, uptime: bvw_normalized.uptime, cpu_count: bvw_normalized.cpu_count, time_text: bvw_normalized.time_text, history: bvw_next_history, total_cores: length(bvw_cores), proc_root: bvw_normalized.proc_root, degraded: bvw_degraded, errors: bvw_errors}
end
to baseline_for_history(bfh_history, bfh_root)
    import BtopState
    set bfh_baseline to BtopState.field(bfh_history, "baseline", nothing)
    if BtopState.field(bfh_baseline, "cpu", nothing) is not nothing then
        set bfh_saved_root to BtopState.field(bfh_baseline, "proc_root", "")
        if bfh_saved_root is "" then
            set bfh_saved_root to "/proc"
        end
        if bfh_saved_root is proc_root_path(bfh_root) and BtopState.baseline_valid(bfh_baseline) is yes then
            set bfh_clone to clone_record(bfh_baseline)
            if is_record(bfh_clone) is yes then
                give back bfh_clone
            end
        end
    end
    give back collect_snapshot_from(bfh_root)
end
to sample_interval_safe(sis_interval)
    set sis_interval_safe to finite_or(sis_interval, CORE_MIN_INTERVAL)
    if sis_interval_safe < CORE_MIN_INTERVAL then
        set sis_interval_safe to CORE_MIN_INTERVAL
    end
    if sis_interval_safe > 3600 then
        set sis_interval_safe to 3600
    end
    give back sis_interval_safe
end
to sleep_between_samples(sbs_interval)
    // Sleep only between an already-displayed sample and a subsequent refresh.
    // One-shot paths and the initial TUI sample never call this helper.
    time.sleep(sample_interval_safe(sbs_interval))
end
to collect_view_from(cvf_history, cvf_interval, cvf_root)
    // Collection is always immediate. Intervals are enforced only between
    // subsequent TUI refreshes via sleep_between_samples, so one-shot paths
    // cannot block for up to an hour on --interval values.
    set cvf_previous to baseline_for_history(cvf_history, cvf_root)
    set cvf_current to collect_snapshot_from(cvf_root)
    give back build_view(cvf_previous, cvf_current, cvf_history)
end
to collect_view(cvw_history, cvw_interval)
    give back collect_view_from(cvw_history, cvw_interval, "/proc")
end
// ---- Sparklines and layout helpers --------------------------------------
to level_for(lvf_value)
    set lvf_index to math.floor(clamp(finite_or(lvf_value, 0), 0, 100) / 100 * length(SPARK_LEVELS))
    give back clamp(lvf_index, 0, length(SPARK_LEVELS) - 1)
end
to render_spark(rsp_values, rsp_width, rsp_levels)
    set rsp_width_safe to clamp(math.floor(finite_or(rsp_width, 0)), 0, RENDER_MAX_WIDTH)
    if rsp_width_safe <= 0 then
        give back ""
    end
    set rsp_values_safe to rsp_values
    if is_list(rsp_values_safe) is no then
        set rsp_values_safe to []
    end
    set rsp_levels_safe to []
    if is_list(rsp_levels) is yes then
        set rsp_level_count to 0
        for each rsp_level_item in rsp_levels
            if rsp_level_count < 64 then
                set rsp_level_count to rsp_level_count + 1
                if is_text(rsp_level_item) is yes and rsp_level_item is not "" then
                    set rsp_level_clean to truncate_display_text(rsp_level_item, 1)
                    if rsp_level_clean is not "" then
                        set rsp_levels_safe to push(rsp_levels_safe, rsp_level_clean)
                    end
                end
            end
        end
    end
    if length(rsp_levels_safe) is 0 then
        set rsp_levels_safe to SPARK_LEVELS
    end
    set rsp_start to larger(0, length(rsp_values_safe) - rsp_width_safe)
    set rsp_shown to length(rsp_values_safe) - rsp_start
    set rsp_padding to rsp_width_safe - rsp_shown
    if rsp_padding < 0 then
        set rsp_padding to 0
    end
    set rsp_out to repeat_text(" ", rsp_padding)
    set rsp_index to rsp_start
    while rsp_index < length(rsp_values_safe)
        set rsp_level to level_for(rsp_values_safe[rsp_index])
        if rsp_level >= length(rsp_levels_safe) then
            set rsp_level to length(rsp_levels_safe) - 1
        end
        set rsp_out to rsp_out + rsp_levels_safe[rsp_level]
        set rsp_index to rsp_index + 1
    end
    give back rsp_out
end
to sparkline(spk_values, spk_width)
    give back render_spark(spk_values, spk_width, SPARK_LEVELS)
end
to ascii_sparkline(aspk_values, aspk_width)
    give back render_spark(aspk_values, aspk_width, ASCII_LEVELS)
end
to sparkline_for(spf_values, spf_width, spf_style)
    if spf_style is "ascii" then
        give back ascii_sparkline(spf_values, spf_width)
    end
    give back sparkline(spf_values, spf_width)
end
to bar(bar_percent, bar_width)
    set bar_width_safe to clamp(math.floor(finite_or(bar_width, 0)), 0, RENDER_MAX_WIDTH)
    if bar_width_safe <= 0 then
        give back ""
    end
    set bar_filled to math.floor(clamp(finite_or(bar_percent, 0), 0, 100) / 100 * bar_width_safe)
    set bar_out to ""
    set bar_index to 0
    while bar_index < bar_width_safe
        if bar_index < bar_filled then
            set bar_out to bar_out + "="
        else
            set bar_out to bar_out + "-"
        end
        set bar_index to bar_index + 1
    end
    give back bar_out
end
to display_padding_width(dpw_value, dpw_width)
    // Padding computed from display_text_width must be clamped: oversized or
    // non-UTF-8-safe inputs return the overflow sentinel
    // CORE_MAX_DISPLAY_SANITIZE_BYTES + 1 from display_text_width, which is
    // larger than any renderable width. Subtracting it without a floor would
    // go negative and produce a mis-sized/overlong line. Clamp to the bounded
    // render width and never return a negative pad count.
    set dpw_width_safe to clamp(math.floor(finite_or(dpw_width, 0)), 0, RENDER_MAX_WIDTH)
    set dpw_used to display_text_width(dpw_value)
    give back larger(0, dpw_width_safe - dpw_used)
end
to fit(fit_value, fit_width)
    set fit_width_safe to clamp(math.floor(finite_or(fit_width, 0)), 0, RENDER_MAX_WIDTH)
    if fit_width_safe <= 0 then
        give back ""
    end
    set fit_text to truncate_display_text(fit_value, fit_width_safe)
    set fit_pad to display_padding_width(fit_text, fit_width_safe)
    if fit_pad <= 0 then
        give back fit_text
    end
    give back fit_text + repeat_text(" ", fit_pad)
end
to fit_right(frt_value, frt_width)
    set frt_width_safe to clamp(math.floor(finite_or(frt_width, 0)), 0, RENDER_MAX_WIDTH)
    if frt_width_safe <= 0 then
        give back ""
    end
    set frt_text to truncate_display_text(frt_value, frt_width_safe)
    set frt_pad to display_padding_width(frt_text, frt_width_safe)
    if frt_pad <= 0 then
        give back frt_text
    end
    give back repeat_text(" ", frt_pad) + frt_text
end
// ---- Navigation state ----------------------------------------------------
to initial_state(ist_width, ist_page_size)
    set ist_width_safe to clamp(math.floor(finite_or(ist_width, 52)), RENDER_MIN_WIDTH, RENDER_MAX_WIDTH)
    set ist_page_safe to clamp(math.floor(finite_or(ist_page_size, 8)), 1, 500)
    give back {focus: "cpu", show_help: no, paused: no, running: yes, width: ist_width_safe, page_size: ist_page_safe, core_offset: 0, message: "", style: "block"}
end
to cycle_focus(cfc_focus)
    if cfc_focus is "cpu" then
        give back "memory"
    end
    if cfc_focus is "memory" then
        give back "system"
    end
    give back "cpu"
end
to clone_failure_state(cfs_state, cfs_reason, cfs_running_override)
    import BtopState
    if is_record(cfs_state) is no then
        give back nothing
    end
    // Never return the aliased input record when cloning fails: build a fresh,
    // bounded state with an explicit error message so node-budget pressure is
    // visible in the UI instead of silently dropping every keypress.
    set cfs_focus to BtopState.field(cfs_state, "focus", "cpu")
    if cfs_focus is not "cpu" and cfs_focus is not "memory" and cfs_focus is not "system" then
        set cfs_focus to "cpu"
    end
    set cfs_style to BtopState.field(cfs_state, "style", "block")
    if cfs_style is not "block" and cfs_style is not "ascii" then
        set cfs_style to "block"
    end
    set cfs_width to clamp(math.floor(finite_or(BtopState.field(cfs_state, "width", 52), 52)), 20, RENDER_MAX_WIDTH)
    set cfs_page_size to clamp(math.floor(finite_or(BtopState.field(cfs_state, "page_size", 8), 8)), 1, RENDER_MAX_PAGE)
    set cfs_core_offset to clamp(math.floor(finite_or(BtopState.field(cfs_state, "core_offset", 0), 0)), 0, 1000000)
    set cfs_running to BtopState.field(cfs_state, "running", yes)
    if cfs_running is not yes then
        set cfs_running to no
    end
    if cfs_running_override is not nothing then
        if cfs_running_override is yes then
            set cfs_running to yes
        else
            set cfs_running to no
        end
    end
    set cfs_reason_text to "state update failed"
    if is_text(cfs_reason) is yes then
        if text.trim(cfs_reason) is not "" then
            set cfs_reason_text to "state update failed: " + cfs_reason
        end
    end
    set cfs_message to truncate_display_text(bounded_error_text(cfs_reason_text), MAX_MESSAGE_TEXT_LENGTH)
    give back {focus: cfs_focus, show_help: no, paused: yes, running: cfs_running, width: cfs_width, page_size: cfs_page_size, core_offset: cfs_core_offset, message: cfs_message, style: cfs_style, degraded: yes}
end
to keep_cores_visible_with_clone_limit(kcvl_state, kcvl_count, kcvl_limit)
    import BtopState
    set kcvl_checked to BtopState.clone_state_structural_with_limit(kcvl_state, kcvl_limit)
    if kcvl_checked.ok is no or is_record(kcvl_checked.value) is no then
        give back clone_failure_state(kcvl_state, "clone budget exhausted while scrolling", nothing)
    end
    set kcvl_state to kcvl_checked.value
    give back clamp_core_offset(kcvl_state, kcvl_count)
end
to clamp_core_offset(cco_state, cco_count)
    import BtopState
    if is_record(cco_state) is no then
        give back {focus: "cpu", show_help: no, paused: no, running: yes, width: 52, page_size: 8, core_offset: 0, message: "", style: "block"}
    end
    set cco_count_safe to clamp(math.floor(finite_or(cco_count, 0)), 0, 1000000)
    set cco_state.core_offset to clamp(math.floor(finite_or(BtopState.field(cco_state, "core_offset", 0), 0)), 0, 1000000)
    if cco_count_safe <= 0 then
        set cco_state.core_offset to 0
        give back cco_state
    end
    set cco_page to clamp(math.floor(finite_or(BtopState.field(cco_state, "page_size", 8), 8)), 1, RENDER_MAX_PAGE)
    set cco_state.core_offset to clamp(cco_state.core_offset, 0, larger(0, cco_count_safe - cco_page))
    give back cco_state
end
to keep_cores_visible(kcv_state, kcv_count)
    import BtopState
    give back keep_cores_visible_with_clone_limit(kcv_state, kcv_count, BtopState.clone_node_budget())
end
to apply_key_with_clone_limit(aky_state, aky_key, aky_core_count, aky_limit)
    import BtopState
    set aky_key_safe to aky_key
    set aky_nontext to no
    if is_text(aky_key_safe) is no then
        // Non-text input must fail closed as an unknown key, never quit or
        // mutate navigation state.
        set aky_nontext to yes
        set aky_key_safe to ""
    end
    if length(aky_key_safe) > MAX_KEY_TEXT_LENGTH then
        set aky_key_safe to text.slice(aky_key_safe, 0, MAX_KEY_TEXT_LENGTH)
    end
    set aky_key_safe to sanitize_display_text(aky_key_safe)
    if length(aky_key_safe) > MAX_KEY_TEXT_LENGTH then
        set aky_key_safe to text.slice(aky_key_safe, 0, MAX_KEY_TEXT_LENGTH)
    end
    set aky_command to text.lowercase(text.trim(aky_key_safe))
    set aky_quit_key to no
    if aky_nontext is no and (aky_command is "q" or aky_command is "quit" or aky_command is "exit" or aky_command is "") then
        set aky_quit_key to yes
    end
    set aky_cloned to BtopState.clone_state_structural_with_limit(aky_state, aky_limit)
    if aky_cloned.ok is no or is_record(aky_cloned.value) is no then
        if aky_quit_key is yes then
            give back clone_failure_state(aky_state, "clone budget exhausted", no)
        end
        give back clone_failure_state(aky_state, "clone budget exhausted", yes)
    end
    set aky_core_count_safe to clamp(math.floor(finite_or(aky_core_count, 0)), 0, 1000000)
    set aky_state to aky_cloned.value
    // Never trust unvalidated core_offset/page_size from a hostile cloned
    // state: text/NaN/negative values would otherwise raise on arithmetic or
    // scroll out of the clamped page range. Normalize before any navigation.
    set aky_state.core_offset to clamp(math.floor(finite_or(BtopState.field(aky_state, "core_offset", 0), 0)), 0, 1000000)
    set aky_state.page_size to clamp(math.floor(finite_or(BtopState.field(aky_state, "page_size", 8), 8)), 1, RENDER_MAX_PAGE)
    if aky_quit_key is yes then
        set aky_state.running to no
        give back aky_state
    end
    if aky_command is "tab" or aky_command is "next-panel" then
        set aky_state.focus to cycle_focus(aky_state.focus)
        set aky_state.message to ""
    else if aky_command is "j" or aky_command is "down" then
        set aky_state.core_offset to aky_state.core_offset + 1
        set aky_state.message to ""
    else if aky_command is "k" or aky_command is "up" then
        set aky_state.core_offset to aky_state.core_offset - 1
        set aky_state.message to ""
    else if aky_command is "g" or aky_command is "home" then
        set aky_state.core_offset to 0
        set aky_state.message to ""
    else if aky_command is "end" then
        set aky_state.core_offset to larger(0, aky_core_count_safe - aky_state.page_size)
        set aky_state.message to ""
    else if aky_command is "p" or aky_command is "pause" then
        if aky_state.paused is yes then
            set aky_state.paused to no
            set aky_state.message to "Running"
        else
            set aky_state.paused to yes
            set aky_state.message to "Paused"
        end
    else if aky_command is "a" or aky_command is "ascii" then
        if aky_state.style is "ascii" then
            set aky_state.style to "block"
            set aky_state.message to "Block sparklines"
        else
            set aky_state.style to "ascii"
            set aky_state.message to "ASCII sparklines"
        end
    else if aky_command is "h" or aky_command is "?" then
        if aky_state.show_help is yes then
            set aky_state.show_help to no
        else
            set aky_state.show_help to yes
        end
        set aky_state.message to ""
    else if aky_command is "c" or aky_command is "clear" then
        set aky_state.message to ""
    else if aky_command is "r" or aky_command is "refresh" then
        set aky_state.message to "Refreshed"
    else
        if aky_nontext is yes then
            set aky_state.message to "Unknown key"
        else
            set aky_state.message to truncate_display_text("Unknown key: " + aky_command, MAX_MESSAGE_TEXT_LENGTH)
        end
    end
    // The state was already detached by clone_state_structural_with_limit
    // above; clamp in place instead of cloning a second time per keystroke.
    give back clamp_core_offset(aky_state, aky_core_count_safe)
end
to apply_key(aky_state, aky_key, aky_core_count)
    import BtopState
    give back apply_key_with_clone_limit(aky_state, aky_key, aky_core_count, BtopState.clone_node_budget())
end
// ---- Rendering -----------------------------------------------------------
to safe_render_state(srs_state)
    import BtopState
    set srs_width to clamp(math.floor(finite_or(BtopState.field(srs_state, "width", 52), 52)), 20, RENDER_MAX_WIDTH)
    set srs_page_size to clamp(math.floor(finite_or(BtopState.field(srs_state, "page_size", 8), 8)), 1, RENDER_MAX_PAGE)
    set srs_focus to BtopState.field(srs_state, "focus", "cpu")
    if srs_focus is not "cpu" and srs_focus is not "memory" and srs_focus is not "system" then
        set srs_focus to "cpu"
    end
    set srs_style to BtopState.field(srs_state, "style", "block")
    if srs_style is not "ascii" then
        set srs_style to "block"
    end
    set srs_show_help to no
    if BtopState.field(srs_state, "show_help", no) is yes then
        set srs_show_help to yes
    end
    set srs_paused to no
    if BtopState.field(srs_state, "paused", no) is yes then
        set srs_paused to yes
    end
    set srs_running to no
    if BtopState.field(srs_state, "running", yes) is yes then
        set srs_running to yes
    end
    set srs_message to BtopState.field(srs_state, "message", "")
    if is_text(srs_message) is no then
        set srs_message to ""
    else
        set srs_message to truncate_display_text(srs_message, MAX_MESSAGE_TEXT_LENGTH)
    end
    set srs_core_offset to clamp(math.floor(finite_or(BtopState.field(srs_state, "core_offset", 0), 0)), 0, 1000000)
    give back {focus: srs_focus, show_help: srs_show_help, paused: srs_paused, running: srs_running, width: srs_width, page_size: srs_page_size, core_offset: srs_core_offset, message: srs_message, style: srs_style}
end
to bounded_history_values(bhv_values, bhv_capacity)
    set bhv_out to []
    if is_list(bhv_values) is no then
        give back bhv_out
    end
    set bhv_cap to clamp(math.floor(finite_or(bhv_capacity, 1)), 1, CORE_MAX_HISTORY_CAPACITY)
    set bhv_count to length(bhv_values)
    set bhv_start to 0
    if bhv_count > bhv_cap then
        set bhv_start to bhv_count - bhv_cap
    end
    set bhv_index to bhv_start
    while bhv_index < bhv_count
        set bhv_value to bhv_values[bhv_index]
        if is_number(bhv_value) is yes then
            set bhv_out to push(bhv_out, clamp(finite_or(bhv_value, 0), 0, 100))
        else
            set bhv_out to push(bhv_out, 0)
        end
        set bhv_index to bhv_index + 1
    end
    give back bhv_out
end
to safe_render_view(srv_view)
    import BtopState
    if is_record(srv_view) is no then
        set srv_view to {}
    end
    set srv_cpu_usage to clamp(finite_or(BtopState.field(srv_view, "cpu_usage", 0), 0), 0, 100)
    set srv_cores_input to BtopState.field(srv_view, "cores", [])
    if is_list(srv_cores_input) is no then
        set srv_cores_input to []
    end
    set srv_cores to []
    set srv_core_names_seen to []
    set srv_core_index to 0
    set srv_core_scanned to 0
    for each srv_core in srv_cores_input
        if length(srv_cores) >= CORE_MAX_CORES or srv_core_scanned >= CORE_MAX_LIST_SCAN then
            break
        end
        set srv_core_scanned to srv_core_scanned + 1
        if is_record(srv_core) and length(srv_cores) < CORE_MAX_CORES then
            set srv_core_name to BtopState.field(srv_core, "name", "cpu0")
            if is_text(srv_core_name) is no then
                set srv_core_name to "cpu" + to_text(srv_core_index)
            else
                set srv_core_name to truncate_display_text(srv_core_name, MAX_CORE_NAME_LENGTH)
            end
            if srv_core_name is "" then
                set srv_core_name to "cpu" + to_text(srv_core_index)
            end
            if name_in_list(srv_core_names_seen, srv_core_name) is no then
                set srv_core_names_seen to push(srv_core_names_seen, srv_core_name)
                set srv_core_usage to clamp(finite_or(BtopState.field(srv_core, "usage", 0), 0), 0, 100)
                set srv_cores to push(srv_cores, {name: srv_core_name, usage: srv_core_usage})
            end
        end
        set srv_core_index to srv_core_index + 1
    end
    set srv_mem_input to BtopState.field(srv_view, "memory", {})
    if is_record(srv_mem_input) is no then
        set srv_mem_input to {}
    end
    set srv_memory to {total: clamp(finite_or(BtopState.field(srv_mem_input, "total", 0), 0), 0, MAX_SANE_PROC_NUMBER), free: clamp(finite_or(BtopState.field(srv_mem_input, "free", 0), 0), 0, MAX_SANE_PROC_NUMBER), available: clamp(finite_or(BtopState.field(srv_mem_input, "available", 0), 0), 0, MAX_SANE_PROC_NUMBER), buffers: 0, cached: 0, sreclaimable: 0, shmem: 0, swap_total: clamp(finite_or(BtopState.field(srv_mem_input, "swap_total", 0), 0), 0, MAX_SANE_PROC_NUMBER), swap_free: 0, used: clamp(finite_or(BtopState.field(srv_mem_input, "used", 0), 0), 0, MAX_SANE_PROC_NUMBER), used_percent: clamp(finite_or(BtopState.field(srv_mem_input, "used_percent", 0), 0), 0, 100), available_percent: clamp(finite_or(BtopState.field(srv_mem_input, "available_percent", 0), 0), 0, 100), cache: clamp(finite_or(BtopState.field(srv_mem_input, "cache", 0), 0), 0, MAX_SANE_PROC_NUMBER), swap_used: clamp(finite_or(BtopState.field(srv_mem_input, "swap_used", 0), 0), 0, MAX_SANE_PROC_NUMBER), swap_percent: clamp(finite_or(BtopState.field(srv_mem_input, "swap_percent", 0), 0), 0, 100)}
    set srv_load_input to BtopState.field(srv_view, "load", {})
    if is_record(srv_load_input) is no then
        set srv_load_input to {}
    end
    set srv_load to {one: clamp(finite_or(BtopState.field(srv_load_input, "one", 0), 0), 0, 1000000000), five: clamp(finite_or(BtopState.field(srv_load_input, "five", 0), 0), 0, 1000000000), fifteen: clamp(finite_or(BtopState.field(srv_load_input, "fifteen", 0), 0), 0, 1000000000), running: clamp(math.floor(finite_or(BtopState.field(srv_load_input, "running", 0), 0)), 0, 1000000000), total_tasks: clamp(math.floor(finite_or(BtopState.field(srv_load_input, "total_tasks", 0), 0)), 0, 1000000000), last_pid: clamp(math.floor(finite_or(BtopState.field(srv_load_input, "last_pid", 0), 0)), 0, 1000000000)}
    set srv_uptime_input to BtopState.field(srv_view, "uptime", {})
    if is_record(srv_uptime_input) is no then
        set srv_uptime_input to {}
    end
    set srv_uptime_seconds to clamp(finite_or(BtopState.field(srv_uptime_input, "seconds", 0), 0), 0, 315360000000)
    set srv_uptime_text_raw to BtopState.field(srv_uptime_input, "text", nothing)
    if is_text(srv_uptime_text_raw) is no or srv_uptime_text_raw is "" then
        set srv_uptime_text to format_duration(srv_uptime_seconds)
    else
        set srv_uptime_text to clean_render_text(srv_uptime_text_raw, "", 64)
        if srv_uptime_text is "" then
            set srv_uptime_text to format_duration(srv_uptime_seconds)
        end
    end
    set srv_uptime to {seconds: srv_uptime_seconds, text: srv_uptime_text}
    set srv_cpu_count_input to clamp(math.floor(finite_or(BtopState.field(srv_view, "cpu_count", 1), 1)), 1, CORE_MAX_CORES)
    set srv_cpu_count to clamp(larger(srv_cpu_count_input, length(srv_cores)), 1, CORE_MAX_CORES)
    set srv_time_text to clean_render_text(BtopState.field(srv_view, "time_text", nothing), "00:00:00", 32)
    set srv_history_input to BtopState.field(srv_view, "history", {})
    if is_record(srv_history_input) is no then
        set srv_history_input to {}
    end
    set srv_capacity to clamp(math.floor(finite_or(BtopState.field(srv_history_input, "capacity", 60), 60)), 1, CORE_MAX_HISTORY_CAPACITY)
    set srv_hist_cpu to bounded_history_values(BtopState.field(srv_history_input, "cpu", []), srv_capacity)
    set srv_hist_mem to bounded_history_values(BtopState.field(srv_history_input, "mem", []), srv_capacity)
    set srv_hist_swap to bounded_history_values(BtopState.field(srv_history_input, "swap", []), srv_capacity)
    set srv_hist_cores_input to BtopState.field(srv_history_input, "cores", [])
    if is_list(srv_hist_cores_input) is no then
        set srv_hist_cores_input to []
    end
    set srv_hist_cores to []
    set srv_hist_names_seen to []
    set srv_hist_core_index to 0
    set srv_hist_scanned to 0
    for each srv_hist_core in srv_hist_cores_input
        if length(srv_hist_cores) >= CORE_MAX_CORES or length(srv_hist_cores) >= srv_cpu_count or srv_hist_scanned >= CORE_MAX_LIST_SCAN then
            break
        end
        set srv_hist_scanned to srv_hist_scanned + 1
        if is_record(srv_hist_core) and length(srv_hist_cores) < CORE_MAX_CORES and length(srv_hist_cores) < srv_cpu_count then
            set srv_hist_name to BtopState.field(srv_hist_core, "name", "cpu0")
            if is_text(srv_hist_name) is no then
                set srv_hist_name to "cpu" + to_text(srv_hist_core_index)
            else
                set srv_hist_name to truncate_display_text(srv_hist_name, MAX_CORE_NAME_LENGTH)
            end
            if srv_hist_name is "" then
                set srv_hist_name to "cpu" + to_text(srv_hist_core_index)
            end
            if name_in_list(srv_hist_names_seen, srv_hist_name) is no then
                set srv_hist_names_seen to push(srv_hist_names_seen, srv_hist_name)
                set srv_hist_values to bounded_history_values(BtopState.field(srv_hist_core, "values", []), srv_capacity)
                set srv_hist_cores to push(srv_hist_cores, {name: srv_hist_name, values: srv_hist_values})
            end
        end
        set srv_hist_core_index to srv_hist_core_index + 1
    end
    set srv_history to {capacity: srv_capacity, cpu: srv_hist_cpu, mem: srv_hist_mem, swap: srv_hist_swap, cores: srv_hist_cores}
    set srv_degraded to no
    if BtopState.field(srv_view, "degraded", no) is yes then
        set srv_degraded to yes
    end
    set srv_errors_input to BtopState.field(srv_view, "errors", [])
    if is_list(srv_errors_input) is no then
        set srv_errors_input to []
    end
    set srv_errors to bounded_errors_list(srv_errors_input)
    set srv_proc_root to clean_render_text(BtopState.field(srv_view, "proc_root", nothing), "/proc", MAX_PATH_TEXT_LENGTH)
    give back {cpu_usage: srv_cpu_usage, cores: srv_cores, memory: srv_memory, load: srv_load, uptime: srv_uptime, cpu_count: srv_cpu_count, time_text: srv_time_text, history: srv_history, total_cores: length(srv_cores), proc_root: srv_proc_root, degraded: srv_degraded, errors: srv_errors}
end
to panel_label(pnl_title, pnl_state, pnl_focus)
    if is_record(pnl_state) is yes then
        if pnl_state.focus is pnl_focus then
            give back "> " + pnl_title
        end
    end
    give back "  " + pnl_title
end
to panel_rule(prl_title, prl_width)
    set prl_width_safe to clamp(math.floor(finite_or(prl_width, 0)), 0, RENDER_MAX_WIDTH)
    set prl_title_safe to prl_title
    if is_text(prl_title_safe) is no then
        set prl_title_safe to ""
    end
    if prl_width_safe < 6 then
        give back prl_title_safe
    end
    set prl_inner to prl_width_safe - 2
    set prl_label to truncate_display_text(" " + prl_title_safe + " ", prl_inner)
    set prl_pad to display_padding_width(prl_label, prl_inner)
    give back "+" + prl_label + repeat_text("-", prl_pad) + "+"
end
to panel_line(pln_content, pln_width)
    set pln_width_safe to clamp(math.floor(finite_or(pln_width, 0)), 0, RENDER_MAX_WIDTH)
    set pln_content_safe to pln_content
    if is_text(pln_content_safe) is no then
        set pln_content_safe to ""
    end
    if pln_width_safe < 6 then
        give back pln_content_safe
    end
    give back "| " + fit(pln_content_safe, pln_width_safe - 4) + " |"
end
to render_cpu_panel(rcp_view, rcp_state)
    set rcp_view to safe_render_view(rcp_view)
    set rcp_state to safe_render_state(rcp_state)
    set rcp_width to rcp_state.width
    set rcp_spark_width to larger(8, rcp_width - 4)
    set rcp_lines to []
    set rcp_label to panel_label("CPU", rcp_state, "cpu")
    set rcp_lines to push(rcp_lines, panel_rule(rcp_label + "  " + format_decimal(rcp_view.cpu_usage, 1) + "%", rcp_width))
    set rcp_lines to push(rcp_lines, panel_line(sparkline_for(rcp_view.history.cpu, rcp_spark_width, rcp_state.style), rcp_width))
    set rcp_cores to rcp_view.cores
    if length(rcp_cores) is 0 then
        set rcp_lines to push(rcp_lines, panel_line("no per-core data", rcp_width))
    else
        set rcp_offset to clamp(rcp_state.core_offset, 0, larger(0, length(rcp_cores) - rcp_state.page_size))
        set rcp_last to smaller(rcp_offset + rcp_state.page_size - 1, length(rcp_cores) - 1)
        for each rcp_index from rcp_offset to rcp_last
            set rcp_core to rcp_cores[rcp_index]
            set rcp_values to core_values(rcp_view.history.cores, rcp_core.name)
            set rcp_prefix to fit(truncate_display_text(rcp_core.name, 8), 8) + " " + fit_right(format_decimal(rcp_core.usage, 1) + "%", 6) + " "
            set rcp_row_width to larger(1, rcp_spark_width - display_text_width(rcp_prefix))
            // Clamp the sparkline width after subtracting the measured
            // prefix so an overflow sentinel can never produce a negative or
            // oversized row width.
            set rcp_row_width to clamp(rcp_row_width, 1, RENDER_MAX_WIDTH)
            set rcp_lines to push(rcp_lines, panel_line(rcp_prefix + sparkline_for(rcp_values, rcp_row_width, rcp_state.style), rcp_width))
        end
        if length(rcp_cores) > rcp_state.page_size then
            set rcp_lines to push(rcp_lines, panel_line("cores " + to_text(rcp_offset + 1) + "-" + to_text(rcp_last + 1) + " of " + to_text(length(rcp_cores)), rcp_width))
        end
    end
    give back rcp_lines
end
to render_mem_panel(rmp_view, rmp_state)
    set rmp_view to safe_render_view(rmp_view)
    set rmp_state to safe_render_state(rmp_state)
    set rmp_width to rmp_state.width
    set rmp_spark_width to larger(8, rmp_width - 4)
    set rmp_memory to rmp_view.memory
    set rmp_lines to []
    set rmp_label to panel_label("MEM", rmp_state, "memory")
    set rmp_lines to push(rmp_lines, panel_rule(rmp_label + "  " + format_decimal(rmp_memory.used_percent, 1) + "%", rmp_width))
    set rmp_lines to push(rmp_lines, panel_line(sparkline_for(rmp_view.history.mem, rmp_spark_width, rmp_state.style), rmp_width))
    set rmp_lines to push(rmp_lines, panel_line("used " + format_size(rmp_memory.used) + " / " + format_size(rmp_memory.total) + "   cache " + format_size(rmp_memory.cache), rmp_width))
    set rmp_lines to push(rmp_lines, panel_line(bar(rmp_memory.used_percent, larger(1, rmp_width - 4)), rmp_width))
    set rmp_lines to push(rmp_lines, panel_line("available " + format_size(rmp_memory.available), rmp_width))
    set rmp_swap_line to "swap " + format_decimal(rmp_memory.swap_percent, 1) + "%  " + format_size(rmp_memory.swap_used) + " / " + format_size(rmp_memory.swap_total)
    set rmp_lines to push(rmp_lines, panel_line(rmp_swap_line, rmp_width))
    set rmp_lines to push(rmp_lines, panel_line(sparkline_for(rmp_view.history.swap, rmp_spark_width, rmp_state.style), rmp_width))
    give back rmp_lines
end
to render_system_panel(rspn_view, rspn_state)
    set rspn_view to safe_render_view(rspn_view)
    set rspn_state to safe_render_state(rspn_state)
    set rspn_width to rspn_state.width
    set rspn_load to rspn_view.load
    set rspn_lines to []
    set rspn_label to panel_label("SYS", rspn_state, "system")
    set rspn_lines to push(rspn_lines, panel_rule(rspn_label, rspn_width))
    set rspn_lines to push(rspn_lines, panel_line("load  " + format_decimal(rspn_load.one, 2) + "  " + format_decimal(rspn_load.five, 2) + "  " + format_decimal(rspn_load.fifteen, 2), rspn_width))
    set rspn_lines to push(rspn_lines, panel_line("tasks " + to_text(rspn_load.running) + " running / " + to_text(rspn_load.total_tasks) + " total", rspn_width))
    set rspn_lines to push(rspn_lines, panel_line("uptime " + rspn_view.uptime.text + "   cpus " + to_text(rspn_view.cpu_count), rspn_width))
    give back rspn_lines
end
to render_help()
    give back ["Keys: tab cycle panel, j/k scroll cores, g/end ends", "      p pause, a ascii/block sparklines, h toggle help", "      c clear, r refresh, q or blank line quits"]
end
to ansi_clear()
    set anc_escape to bytes.text([27])
    give back anc_escape + "[2J" + anc_escape + "[H"
end
to render_screen(rsc_view, rsc_state)
    set rsc_view to safe_render_view(rsc_view)
    set rsc_state to safe_render_state(rsc_state)
    set rsc_lines to []
    set rsc_header to "BT-TOP-RB  " + rsc_view.time_text + "  " + to_text(rsc_view.cpu_count) + " CPUs  up " + format_duration(rsc_view.uptime.seconds)
    if rsc_view.degraded is yes then
        set rsc_header to rsc_header + "  DEGRADED"
    end
    set rsc_lines to push(rsc_lines, fit(rsc_header, rsc_state.width))
    for each rsc_line in render_cpu_panel(rsc_view, rsc_state)
        set rsc_lines to push(rsc_lines, rsc_line)
    end
    for each rsc_line in render_mem_panel(rsc_view, rsc_state)
        set rsc_lines to push(rsc_lines, rsc_line)
    end
    for each rsc_line in render_system_panel(rsc_view, rsc_state)
        set rsc_lines to push(rsc_lines, rsc_line)
    end
    if rsc_state.show_help is yes then
        for each rsc_line in render_help()
            set rsc_lines to push(rsc_lines, fit(rsc_line, rsc_state.width))
        end
    end
    set rsc_status to "focus " + rsc_state.focus + "  "
    if rsc_state.paused is yes then
        set rsc_status to rsc_status + "PAUSED  "
    end
    set rsc_status to rsc_status + rsc_state.message
    set rsc_lines to push(rsc_lines, fit(rsc_status, rsc_state.width))
    set rsc_clean_lines to []
    for each rsc_clean_line in rsc_lines
        // Keep ZWJ only inside emoji clusters; the display-safe sanitizer
        // validates cluster context instead of stripping or over-expanding.
        set rsc_clean_lines to push(rsc_clean_lines, sanitize_display_text_preserving_zwj(rsc_clean_line))
    end
    give back text.join(rsc_clean_lines, "\n")
end
// ---- CLI -----------------------------------------------------------------
to equals_value(eqv_argument, eqv_prefix)
    give back text.slice(eqv_argument, length(eqv_prefix), length(eqv_argument) - length(eqv_prefix))
end
to parse_numeric_option(pno_options, pno_name, pno_value)
    set pno_cloned to clone_record(pno_options)
    if is_record(pno_cloned) is no then
        give back pno_options
    end
    set pno_options to pno_cloned
    if is_text(pno_name) is no then
        give back add_option_error(pno_options, "invalid numeric option name: expected text")
    end
    set pno_number to number_or(pno_value, nothing)
    if pno_number is nothing or is_number(pno_number) is no or pno_number is not pno_number then
        set pno_options to add_option_error(pno_options, "invalid value for --" + pno_name + ": " + bounded_error_text(pno_value))
        give back pno_options
    end
    if pno_name is "interval" then
        // Keep the raw value so the caller-visible effective config still
        // clamps defensively, but reject values that would be silently
        // changed. Interval 0 is rejected too: the sampler enforces a
        // positive minimum floor and a zero value would otherwise mask a
        // tight-loop or config-drift bug.
        set pno_options.interval to pno_number
        if pno_number <= 0 or pno_number > 3600 or pno_number < CORE_MIN_INTERVAL then
            set pno_options to add_option_error(pno_options, "invalid value for --" + pno_name + ": " + bounded_error_text(pno_value))
        end
    else if pno_name is "width" then
        set pno_options.width to pno_number
        if pno_number < 20 or pno_number > RENDER_MAX_WIDTH or math.floor(pno_number) is not pno_number then
            set pno_options to add_option_error(pno_options, "invalid value for --" + pno_name + ": " + bounded_error_text(pno_value))
        end
    else if pno_name is "page-size" then
        set pno_options.page_size to pno_number
        if pno_number < 1 or pno_number > RENDER_MAX_PAGE or math.floor(pno_number) is not pno_number then
            set pno_options to add_option_error(pno_options, "invalid value for --" + pno_name + ": " + bounded_error_text(pno_value))
        end
    else if pno_name is "capacity" then
        set pno_options.capacity to pno_number
        set pno_options.capacity_explicit to yes
        if pno_number < 1 or pno_number > CORE_MAX_HISTORY_CAPACITY or math.floor(pno_number) is not pno_number then
            set pno_options to add_option_error(pno_options, "invalid value for --" + pno_name + ": " + bounded_error_text(pno_value))
        end
    else if pno_name is "lock-stale-age" then
        set pno_options.lock_stale_age to pno_number
        if pno_number < 0 or pno_number > 604800 or math.floor(pno_number) is not pno_number then
            set pno_options to add_option_error(pno_options, "invalid value for --" + pno_name + ": " + bounded_error_text(pno_value))
        end
    else if pno_name is "max-refreshes" then
        if pno_number < 0 or pno_number > CORE_MAX_REFRESHES or math.floor(pno_number) is not pno_number then
            set pno_options to add_option_error(pno_options, "invalid value for --" + pno_name + ": " + bounded_error_text(pno_value))
        else
            set pno_options.max_refreshes to pno_number
        end
    else
        // Fail closed instead of silently accepting a numeric value for an
        // unknown/misspelled option name.
        set pno_options to add_option_error(pno_options, "unknown numeric option: " + bounded_error_text(pno_name))
    end
    give back pno_options
end
to note_output_format(nof_options, nof_name)
    import BtopState
    set nof_cloned to clone_record(nof_options)
    if is_record(nof_cloned) is no then
        give back nof_options
    end
    set nof_options to nof_cloned
    // Format names are typed text; a record/number must not be silently
    // stringified into a valid-looking output selector.
    if is_text(nof_name) is no then
        give back add_option_error(nof_options, "invalid output format: expected text")
    end
    set nof_choice to text.lowercase(text.trim(nof_name))
    if nof_choice is "" then
        give back nof_options
    end
    set nof_previous to BtopState.field(nof_options, "format_choice", "")
    if is_text(nof_previous) is no then
        set nof_previous to ""
    end
    if nof_previous is "" then
        set nof_options.format_choice to nof_choice
    else if nof_previous is not nof_choice then
        set nof_options.format_conflict to yes
    end
    give back nof_options
end
to set_output_format(sof_options, sof_name)
    set sof_cloned to clone_record(sof_options)
    if is_record(sof_cloned) is no then
        give back sof_options
    end
    set sof_options to sof_cloned
    if is_text(sof_name) is no then
        give back add_option_error(sof_options, "invalid value for --format: expected text")
    end
    set sof_format to text.lowercase(text.trim(sof_name))
    set sof_options.format to sof_format
    set sof_options.format_explicit to yes
    set sof_options to note_output_format(sof_options, sof_format)
    give back sof_options
end
to parse_proc_root_option(ppr_options, ppr_value)
    import BtopState
    set ppr_cloned to clone_record(ppr_options)
    if is_record(ppr_cloned) is no then
        give back ppr_options
    end
    set ppr_options to ppr_cloned
    if is_text(ppr_value) is no then
        set ppr_options to add_option_error(ppr_options, "proc root must be text")
        set ppr_options.proc_root to ""
        give back ppr_options
    end
    set ppr_clean to text.trim(ppr_value)
    if ppr_clean is "" then
        set ppr_options to add_option_error(ppr_options, "proc root must not be empty")
        set ppr_options.proc_root to ""
    else if BtopState.state_has_control_chars(ppr_clean) is yes then
        set ppr_options to add_option_error(ppr_options, "proc root must not contain control characters")
        set ppr_options.proc_root to ""
    else if length(ppr_clean) > MAX_PATH_TEXT_LENGTH then
        set ppr_options to add_option_error(ppr_options, "proc root exceeds maximum length")
        set ppr_options.proc_root to ""
    else if length(bytes.from_text(ppr_clean)) > MAX_PATH_TEXT_LENGTH then
        set ppr_options to add_option_error(ppr_options, "proc root exceeds maximum length")
        set ppr_options.proc_root to ""
    else if text.contains(ppr_clean, "\\") is yes then
        set ppr_options to add_option_error(ppr_options, "proc root must not contain backslash separators")
        set ppr_options.proc_root to ""
    else if BtopState.path_has_traversal(ppr_clean) is yes then
        set ppr_options to add_option_error(ppr_options, "proc root must not contain '..' path components")
        set ppr_options.proc_root to ""
    else
        set ppr_normalized to proc_root_path(ppr_clean)
        if ppr_normalized is "" then
            set ppr_options to add_option_error(ppr_options, "invalid proc root")
            set ppr_options.proc_root to ""
        else
            set ppr_options.proc_root to ppr_normalized
        end
    end
    give back ppr_options
end
to default_options()
    give back options_from_schema(nothing, no)
end
to sanitize_options(sop_options)
    import BtopState
    set sop_cloned to clone_record(sop_options)
    if is_record(sop_cloned) is no then
        set sop_defaults to default_options()
        give back add_option_error(sop_defaults, "options must be a record")
    end
    set sop_options to sop_cloned
    // Normalize partial option records to the complete public schema so
    // direct option access cannot raise on a missing field.
    if BtopState.has_field(sop_options, "once") is no then
        set sop_options.once to no
    end
    if BtopState.has_field(sop_options, "json") is no then
        set sop_options.json to no
    end
    if BtopState.has_field(sop_options, "help") is no then
        set sop_options.help to no
    end
    if BtopState.has_field(sop_options, "version") is no then
        set sop_options.version to no
    end
    if BtopState.has_field(sop_options, "interval") is no then
        set sop_options.interval to 1
    end
    if BtopState.has_field(sop_options, "width") is no then
        set sop_options.width to 52
    end
    if BtopState.has_field(sop_options, "page_size") is no then
        set sop_options.page_size to 8
    end
    if BtopState.has_field(sop_options, "capacity") is no then
        set sop_options.capacity to 60
    end
    if BtopState.has_field(sop_options, "capacity_explicit") is no then
        set sop_options.capacity_explicit to no
    end
    if BtopState.has_field(sop_options, "ascii") is no then
        set sop_options.ascii to no
    end
    if BtopState.has_field(sop_options, "history") is no then
        set sop_options.history to nothing
    end
    if BtopState.has_field(sop_options, "no_history") is no then
        set sop_options.no_history to no
    end
    if BtopState.has_field(sop_options, "reset_history") is no then
        set sop_options.reset_history to no
    end
    if BtopState.has_field(sop_options, "force") is no then
        set sop_options.force to no
    end
    if BtopState.has_field(sop_options, "use_lock") is no then
        set sop_options.use_lock to yes
    end
    if BtopState.has_field(sop_options, "lock_path") is no then
        set sop_options.lock_path to nothing
    end
    if BtopState.has_field(sop_options, "lock_explicit") is no then
        set sop_options.lock_explicit to no
    end
    if BtopState.has_field(sop_options, "lock_stale_age") is no then
        set sop_options.lock_stale_age to 0
    end
    if BtopState.has_field(sop_options, "max_refreshes") is no then
        set sop_options.max_refreshes to 0
    end
    if BtopState.has_field(sop_options, "format") is no then
        set sop_options.format to "text"
    end
    if BtopState.has_field(sop_options, "format_explicit") is no then
        set sop_options.format_explicit to no
    end
    if BtopState.has_field(sop_options, "format_choice") is no then
        set sop_options.format_choice to ""
    end
    if BtopState.has_field(sop_options, "format_conflict") is no then
        set sop_options.format_conflict to no
    end
    if BtopState.has_field(sop_options, "summary") is no then
        set sop_options.summary to no
    end
    if BtopState.has_field(sop_options, "dump_config") is no then
        set sop_options.dump_config to no
    end
    if BtopState.has_field(sop_options, "repair") is no then
        set sop_options.repair to no
    end
    if BtopState.has_field(sop_options, "check_state") is no then
        set sop_options.check_state to no
    end
    if BtopState.has_field(sop_options, "clean_temps") is no then
        set sop_options.clean_temps to no
    end
    if BtopState.has_field(sop_options, "errors") is no then
        set sop_options.errors to []
    end
    set sop_options.width to clamp(math.floor(finite_or(number_or(BtopState.field(sop_options, "width", 52), 52), 52)), 20, 400)
    set sop_options.page_size to clamp(math.floor(finite_or(number_or(BtopState.field(sop_options, "page_size", 8), 8), 8)), 1, 500)
    set sop_options.capacity to clamp(math.floor(finite_or(number_or(BtopState.field(sop_options, "capacity", 60), 60), 60)), 1, 10000)
    set sop_options.interval to clamp(finite_or(number_or(BtopState.field(sop_options, "interval", 1), 1), 1), CORE_MIN_INTERVAL, 3600)
    set sop_root_existing_error to no
    set sop_existing_errors to BtopState.field(sop_options, "errors", [])
    if is_list(sop_existing_errors) is yes then
        for each sop_existing_error in sop_existing_errors
            if is_text(sop_existing_error) is yes then
                if text.contains(sop_existing_error, "proc root") is yes then
                    set sop_root_existing_error to yes
                end
            end
        end
    end
    if BtopState.has_field(sop_options, "proc_root") is no then
        set sop_options.proc_root to "/proc"
    else if is_text(sop_options.proc_root) is no then
        if sop_root_existing_error is no then
            set sop_options to add_option_error(sop_options, "proc root must be text")
        end
        set sop_options.proc_root to ""
    else
        set sop_root_raw to text.trim(sop_options.proc_root)
        if sop_root_raw is "" then
            if sop_root_existing_error is no then
                set sop_options to add_option_error(sop_options, "proc root must not be empty")
            end
            set sop_options.proc_root to ""
        else if BtopState.state_has_control_chars(sop_root_raw) is yes then
            if sop_root_existing_error is no then
                set sop_options to add_option_error(sop_options, "proc root must not contain control characters")
            end
            set sop_options.proc_root to ""
        else if length(sop_root_raw) > MAX_PATH_TEXT_LENGTH then
            if sop_root_existing_error is no then
                set sop_options to add_option_error(sop_options, "proc root exceeds maximum length")
            end
            set sop_options.proc_root to ""
        else if length(bytes.from_text(sop_root_raw)) > MAX_PATH_TEXT_LENGTH then
            if sop_root_existing_error is no then
                set sop_options to add_option_error(sop_options, "proc root exceeds maximum length")
            end
            set sop_options.proc_root to ""
        else if text.contains(sop_root_raw, "\\") is yes then
            if sop_root_existing_error is no then
                set sop_options to add_option_error(sop_options, "proc root must not contain backslash separators")
            end
            set sop_options.proc_root to ""
        else if BtopState.path_has_traversal(sop_root_raw) is yes then
            if sop_root_existing_error is no then
                set sop_options to add_option_error(sop_options, "proc root must not contain '..' path components")
            end
            set sop_options.proc_root to ""
        else
            set sop_root_safe to proc_root_path(sop_root_raw)
            if sop_root_safe is "" then
                if sop_root_existing_error is no then
                    set sop_options to add_option_error(sop_options, "invalid proc root")
                end
                set sop_options.proc_root to ""
            else
                set sop_options.proc_root to sop_root_safe
            end
        end
    end
    // Strict boolean test: a caller-supplied non-boolean truthy value must not
    // silently select ASCII style (parity with `no_history is yes` below).
    if BtopState.field(sop_options, "ascii", no) is yes then
        set sop_options.style to "ascii"
    else
        set sop_options.style to "block"
    end
    set sop_options.lock_stale_age to clamp(math.floor(number_or(BtopState.field(sop_options, "lock_stale_age", 0), 0)), 0, 604800)
    set sop_max_refreshes_raw to finite_or(number_or(BtopState.field(sop_options, "max_refreshes", nothing), nothing), nothing)
    if sop_max_refreshes_raw is nothing then
        set sop_max_refreshes_raw to 0
    else if sop_max_refreshes_raw < 0 or math.floor(sop_max_refreshes_raw) is not sop_max_refreshes_raw then
        set sop_options to add_option_error(sop_options, "invalid value for --max-refreshes: " + bounded_error_text(sop_options.max_refreshes))
        set sop_max_refreshes_raw to 0
    end
    set sop_options.max_refreshes to clamp(math.floor(sop_max_refreshes_raw), 0, CORE_MAX_REFRESHES)
    // Strict typing: a caller-supplied non-text history path must be rejected
    // instead of silently surviving as an untyped option field.
    set sop_history_raw to BtopState.field(sop_options, "history", nothing)
    if sop_history_raw is not nothing and is_text(sop_history_raw) is no then
        set sop_options to add_option_error(sop_options, "--history must be text")
        set sop_options.history to nothing
    end
    if is_text(sop_options.history) then
        set sop_options.history to text.trim(sop_options.history)
        if sop_options.history is "" then
            set sop_options to add_option_error(sop_options, "--history must not be empty")
            set sop_options.history to nothing
        else if BtopState.state_has_control_chars(sop_options.history) is yes then
            set sop_options to add_option_error(sop_options, "--history must not contain control characters")
            set sop_options.history to nothing
        else if length(sop_options.history) > MAX_PATH_TEXT_LENGTH then
            set sop_options to add_option_error(sop_options, "--history exceeds maximum length")
            set sop_options.history to nothing
        else if length(bytes.from_text(sop_options.history)) > MAX_PATH_TEXT_LENGTH then
            set sop_options to add_option_error(sop_options, "--history exceeds maximum length")
            set sop_options.history to nothing
        else if BtopState.path_has_traversal(sop_options.history) is yes then
            set sop_options to add_option_error(sop_options, "--history must not contain '..' path components")
            set sop_options.history to nothing
        end
    end
    if BtopState.field(sop_options, "no_history", no) is yes then
        set sop_options.history to nothing
    end
    set sop_lock_raw to BtopState.field(sop_options, "lock_path", nothing)
    if sop_lock_raw is not nothing and is_text(sop_lock_raw) is no then
        set sop_options to add_option_error(sop_options, "--lock must be text")
        set sop_options.lock_path to nothing
    end
    if is_text(BtopState.field(sop_options, "lock_path", nothing)) then
        set sop_options.lock_path to text.trim(sop_options.lock_path)
        if sop_options.lock_path is "" then
            set sop_options to add_option_error(sop_options, "--lock must not be empty")
            set sop_options.lock_path to nothing
        else
            if sop_options.use_lock is yes and is_text(sop_options.history) then
                if BtopState.paths_collide(sop_options.history, sop_options.lock_path) is yes then
                    set sop_options to add_option_error(sop_options, "--lock must differ from --history")
                    set sop_options.lock_path to nothing
                end
            end
            if sop_options.use_lock is yes and is_text(sop_options.history) and is_text(sop_options.lock_path) then
                if BtopState.paths_collide(BtopState.backup_path(sop_options.history), sop_options.lock_path) is yes then
                    set sop_options to add_option_error(sop_options, "--lock must differ from the checkpoint backup")
                    set sop_options.lock_path to nothing
                end
            end
            if is_text(sop_options.lock_path) then
                if BtopState.state_has_control_chars(sop_options.lock_path) is yes then
                    set sop_options to add_option_error(sop_options, "--lock must not contain control characters")
                    set sop_options.lock_path to nothing
                else if length(sop_options.lock_path) > MAX_PATH_TEXT_LENGTH then
                    set sop_options to add_option_error(sop_options, "--lock exceeds maximum length")
                    set sop_options.lock_path to nothing
                else if length(bytes.from_text(sop_options.lock_path)) > MAX_PATH_TEXT_LENGTH then
                    set sop_options to add_option_error(sop_options, "--lock exceeds maximum length")
                    set sop_options.lock_path to nothing
                else if BtopState.path_has_traversal(sop_options.lock_path) is yes then
                    set sop_options to add_option_error(sop_options, "--lock must not contain '..' path components")
                    set sop_options.lock_path to nothing
                end
            end
        end
    end
    if sop_options.use_lock is yes and sop_options.lock_explicit is no and is_text(sop_options.history) and sop_options.lock_path is nothing then
        set sop_options.lock_path to BtopState.default_lock_path(sop_options.history)
    end
    // Never coerce an untyped format value (record/number/list) into text:
    // that would turn an invalid value into a confusing error string later.
    if is_text(sop_options.format) is no then
        set sop_options to add_option_error(sop_options, "invalid --format: expected text")
        set sop_options.format to "text"
    end
    if is_text(BtopState.field(sop_options, "format_choice", "")) is no then
        set sop_options.format_choice to ""
    end
    set sop_options.format to text.lowercase(text.trim(sop_options.format))
    if sop_options.format_conflict is yes then
        set sop_options to add_option_error(sop_options, "conflicting output formats requested; choose one of text, json, or csv")
    end
    if sop_options.format is "json" then
        set sop_options.json to yes
        set sop_options.once to yes
    else if sop_options.format is "csv" then
        set sop_options.once to yes
    else if sop_options.format is not "text" then
        set sop_options to add_option_error(sop_options, "invalid --format: " + bounded_error_text(sop_options.format) + " (expected text, json, or csv)")
        set sop_options.format to "text"
    else if sop_options.format_explicit is yes then
        set sop_options.once to yes
    end
    set sop_options.errors to bounded_errors_list(sop_options.errors)
    give back sop_options
end
to parse_args(par_arg)
    import BtopState
    set par_options to default_options()
    // Cap both argument count and aggregate argument bytes before option
    // parsing so an argv flood cannot amplify clone_record/add_option_error
    // work across tens of thousands of entries. Non-text entries are rejected
    // with bounded errors and never reach the text-only parse loop.
    set par_source_list to par_arg
    if is_list(par_source_list) is no then
        set par_options to add_option_error(par_options, "argument list must be a list")
        set par_source_list to []
    end
    set par_arg_list to []
    set par_arg_total to 0
    set par_arg_overflow to no
    set par_arg_scan to 0
    while par_arg_scan < length(par_source_list) and par_arg_overflow is no
        if par_arg_scan >= CORE_MAX_ARGS then
            set par_arg_overflow to yes
        else
            set par_arg_scan_value to par_source_list[par_arg_scan]
            if is_text(par_arg_scan_value) is no then
                if CORE_MAX_ARG_BYTES - par_arg_total < 1 then
                    set par_arg_overflow to yes
                else
                    set par_arg_total to par_arg_total + 1
                    set par_options to add_option_error(par_options, "argument must be text at index " + to_text(par_arg_scan))
                end
            else
                // Pre-cap by characters before byte materialization: every
                // character costs at least one UTF-8 byte, so oversized argv
                // entries overflow without converting the whole string.
                if length(par_arg_scan_value) > CORE_MAX_ARG_BYTES - par_arg_total then
                    set par_arg_overflow to yes
                else
                    // Budget is enforced in real UTF-8 bytes, not codepoints:
                    // astral/CJK arguments cost 3-4 bytes each and must not slip
                    // a 4x larger argv past CORE_MAX_ARG_BYTES.
                    set par_arg_scan_bytes to BtopState.text_bytes(par_arg_scan_value)
                    if par_arg_scan_bytes > CORE_MAX_ARG_BYTES - par_arg_total then
                        set par_arg_overflow to yes
                    else
                        set par_arg_total to par_arg_total + par_arg_scan_bytes
                        set par_arg_list to push(par_arg_list, par_arg_scan_value)
                    end
                end
            end
            if par_arg_overflow is no then
                set par_arg_scan to par_arg_scan + 1
            end
        end
    end
    set par_arg_limit to length(par_arg_list)
    set par_index to 0
    while par_index < par_arg_limit
        set par_argument to par_arg_list[par_index]
        set par_next to ""
        set par_has_next to par_index + 1 < par_arg_limit
        if par_has_next then
            set par_next to par_arg_list[par_index + 1]
            if text.starts_with(par_next, "-") then
                // Any dash-prefixed token (including single-dash short flags
                // and negative numbers) is treated as an option, not a value.
                set par_has_next to no
            end
        end
        if par_argument is "--" then
            set par_index to par_index + 1
            while par_index < par_arg_limit and length(par_options.errors) < CORE_MAX_ERRORS - 1
                set par_options to add_option_error(par_options, "unexpected argument: " + bounded_error_text(par_arg_list[par_index]))
                set par_index to par_index + 1
            end
            if par_index < par_arg_limit then
                set par_options to add_option_error(par_options, "additional unexpected arguments omitted")
            end
            set par_index to par_arg_limit
        else if par_argument is "--once" or par_argument is "-1" then
            set par_options.once to yes
        else if par_argument is "--json" then
            set par_options.json to yes
            set par_options.once to yes
            set par_options to set_output_format(par_options, "json")
        else if par_argument is "--csv" then
            set par_options.once to yes
            set par_options to set_output_format(par_options, "csv")
        else if text.starts_with(par_argument, "--format=") then
            set par_options to set_output_format(par_options, equals_value(par_argument, "--format="))
        else if par_argument is "--format" or par_argument is "-f" then
            if par_has_next then
                set par_options to set_output_format(par_options, par_next)
                set par_index to par_index + 1
            else
                set par_options to add_option_error(par_options, "missing value for " + bounded_error_text(par_argument))
            end
        else if par_argument is "--help" or par_argument is "-h" then
            set par_options.help to yes
        else if par_argument is "--version" or par_argument is "-v" then
            set par_options.version to yes
        else if par_argument is "--ascii" then
            set par_options.ascii to yes
        else if par_argument is "--summary" then
            set par_options.summary to yes
        else if par_argument is "--dump-config" then
            set par_options.dump_config to yes
            set par_options.once to yes
        else if par_argument is "--check-state" or par_argument is "--status" then
            set par_options.check_state to yes
            set par_options.once to yes
        else if par_argument is "--clean-temps" then
            set par_options.clean_temps to yes
            set par_options.once to yes
        else if par_argument is "--repair" then
            set par_options.repair to yes
        else if par_argument is "--no-history" then
            set par_options.no_history to yes
            set par_options.history to nothing
        else if par_argument is "--reset-history" then
            set par_options.reset_history to yes
        else if par_argument is "--force" then
            set par_options.force to yes
        else if par_argument is "--persist" then
            set par_options.history to ".btop-rb.ckpt"
        else if text.starts_with(par_argument, "--history=") then
            set par_options.history to equals_value(par_argument, "--history=")
        else if text.starts_with(par_argument, "--checkpoint=") then
            set par_options.history to equals_value(par_argument, "--checkpoint=")
        else if par_argument is "--history" or par_argument is "--checkpoint" or par_argument is "-H" then
            if par_has_next then
                set par_options.history to par_next
                set par_index to par_index + 1
            else
                set par_options to add_option_error(par_options, "missing value for " + bounded_error_text(par_argument))
            end
        else if par_argument is "--no-lock" then
            set par_options.use_lock to no
        else if text.starts_with(par_argument, "--lock=") then
            set par_options.lock_path to equals_value(par_argument, "--lock=")
            set par_options.lock_explicit to yes
        else if par_argument is "--lock" or par_argument is "-L" then
            set par_options.lock_explicit to yes
            if par_has_next then
                set par_options.lock_path to par_next
                set par_index to par_index + 1
            else
                set par_options to add_option_error(par_options, "missing value for " + bounded_error_text(par_argument))
            end
        else if text.starts_with(par_argument, "--lock-stale-age=") then
            set par_options to parse_numeric_option(par_options, "lock-stale-age", equals_value(par_argument, "--lock-stale-age="))
        else if par_argument is "--lock-stale-age" then
            if par_has_next then
                set par_options to parse_numeric_option(par_options, "lock-stale-age", par_next)
                set par_index to par_index + 1
            else
                set par_options to add_option_error(par_options, "missing value for " + bounded_error_text(par_argument))
            end
        else if text.starts_with(par_argument, "--max-refreshes=") then
            set par_options to parse_numeric_option(par_options, "max-refreshes", equals_value(par_argument, "--max-refreshes="))
        else if par_argument is "--max-refreshes" then
            if par_has_next then
                set par_options to parse_numeric_option(par_options, "max-refreshes", par_next)
                set par_index to par_index + 1
            else
                set par_options to add_option_error(par_options, "missing value for " + bounded_error_text(par_argument))
            end
        else if text.starts_with(par_argument, "--interval=") then
            set par_options to parse_numeric_option(par_options, "interval", equals_value(par_argument, "--interval="))
        else if par_argument is "--interval" or par_argument is "-i" then
            if par_has_next then
                set par_options to parse_numeric_option(par_options, "interval", par_next)
                set par_index to par_index + 1
            else
                set par_options to add_option_error(par_options, "missing value for " + bounded_error_text(par_argument))
            end
        else if text.starts_with(par_argument, "--width=") then
            set par_options to parse_numeric_option(par_options, "width", equals_value(par_argument, "--width="))
        else if par_argument is "--width" or par_argument is "-w" then
            if par_has_next then
                set par_options to parse_numeric_option(par_options, "width", par_next)
                set par_index to par_index + 1
            else
                set par_options to add_option_error(par_options, "missing value for " + bounded_error_text(par_argument))
            end
        else if text.starts_with(par_argument, "--page-size=") then
            set par_options to parse_numeric_option(par_options, "page-size", equals_value(par_argument, "--page-size="))
        else if par_argument is "--page-size" then
            if par_has_next then
                set par_options to parse_numeric_option(par_options, "page-size", par_next)
                set par_index to par_index + 1
            else
                set par_options to add_option_error(par_options, "missing value for " + bounded_error_text(par_argument))
            end
        else if text.starts_with(par_argument, "--capacity=") then
            set par_options to parse_numeric_option(par_options, "capacity", equals_value(par_argument, "--capacity="))
        else if par_argument is "--capacity" then
            if par_has_next then
                set par_options to parse_numeric_option(par_options, "capacity", par_next)
                set par_index to par_index + 1
            else
                set par_options to add_option_error(par_options, "missing value for " + bounded_error_text(par_argument))
            end
        else if text.starts_with(par_argument, "--proc-root=") then
            set par_options to parse_proc_root_option(par_options, equals_value(par_argument, "--proc-root="))
        else if par_argument is "--proc-root" then
            if par_has_next then
                set par_options to parse_proc_root_option(par_options, par_next)
                set par_index to par_index + 1
            else
                set par_options to add_option_error(par_options, "missing value for " + bounded_error_text(par_argument))
            end
        else
            set par_options to add_option_error(par_options, "unknown option: " + bounded_error_text(par_argument))
        end
        set par_index to par_index + 1
    end
    if par_arg_overflow is yes then
        // Preserve the earliest concrete errors while ensuring an argv flood
        // always reports that the argument list was capped.
        set par_overflow_message to "argument list exceeds limit; additional errors omitted"
        if length(par_options.errors) < CORE_MAX_ERRORS - 1 then
            set par_options to add_option_error(par_options, par_overflow_message)
        else
            // Keep the earliest concrete errors, slot the cap warning before
            // the terminal overflow marker that bounded_errors_list appends.
            set par_overflow_errors to []
            set par_overflow_index to 0
            while par_overflow_index < CORE_MAX_ERRORS - 2 and par_overflow_index < length(par_options.errors)
                set par_overflow_errors to push(par_overflow_errors, par_options.errors[par_overflow_index])
                set par_overflow_index to par_overflow_index + 1
            end
            set par_overflow_errors to push(par_overflow_errors, par_overflow_message)
            if length(par_options.errors) >= CORE_MAX_ERRORS then
                set par_overflow_errors to push(par_overflow_errors, par_options.errors[CORE_MAX_ERRORS - 1])
            else
                set par_overflow_errors to push(par_overflow_errors, par_options.errors[CORE_MAX_ERRORS - 2])
            end
            set par_options.errors to par_overflow_errors
        end
    end
    give back sanitize_options(par_options)
end
to help_text()
    give back "btop-rb - a Redblue multi-panel resource monitor\n\nUsage:\n  rb run src/btop-rb.rbl                 interactive monitor\n  rb run src/btop-rb.rbl --once          print one snapshot\n  rb run src/btop-rb.rbl --json          print one snapshot as JSON\n  rb run src/btop-rb.rbl --format=csv    print one snapshot as CSV\n  rb run src/btop-rb.rbl --ascii         use ASCII sparklines\n  rb run src/btop-rb.rbl --interval=2    seconds between samples\n  rb run src/btop-rb.rbl --width=60      panel width\n  rb run src/btop-rb.rbl --page-size=8   visible core rows\n  rb run src/btop-rb.rbl --capacity=60   sparkline history length\n  rb run src/btop-rb.rbl --proc-root=/proc alternate proc mount\n  rb run src/btop-rb.rbl --history FILE  persist history across runs\n  rb run src/btop-rb.rbl --persist       use .btop-rb.ckpt\n  rb run src/btop-rb.rbl --reset-history discard saved history
  rb run src/btop-rb.rbl --force         replace/delete non-checkpoint files\n  rb run src/btop-rb.rbl --repair        restore a corrupt history from backup\n  rb run src/btop-rb.rbl --no-history    disable persistence\n  rb run src/btop-rb.rbl --lock FILE     single-instance lock path\n  rb run src/btop-rb.rbl --lock-stale-age=N reclaim an old live lock\n  rb run src/btop-rb.rbl --no-lock       bypass the instance lock\n  rb run src/btop-rb.rbl --max-refreshes=N stop after N sample refreshes\n  rb run src/btop-rb.rbl --csv           print one snapshot as CSV\n  rb run src/btop-rb.rbl --summary       append history summary\n  rb run src/btop-rb.rbl --dump-config   print the effective configuration\n  rb run src/btop-rb.rbl --check-state   validate checkpoint, backup and lock\n  rb run src/btop-rb.rbl --clean-temps   remove orphaned write temp files\n  rb run src/btop-rb.rbl --version       print the version\n\nOptions accept both --flag=value and --flag value forms. A bare -- ends option\nparsing; btop-rb accepts no positional arguments, so trailing values are errors.\n\nKeys:\n  tab             cycle CPU, MEM, SYS panels\n  j/down, k/up    scroll the per-core rows\n  g/home, end     first or last core page\n  p               pause or resume sampling\n  a               toggle ASCII and block sparklines\n  h/?             toggle help\n  c               clear the status message\n  r               take a fresh sample\n  q               quit (a blank line also quits on EOF)\n\nHistory files are checksummed and written through a temp-file rename. The\nprevious good file is kept as FILE.bak, and a corrupt primary is quarantined\nand restored from the backup when possible."
end
to version_text()
    give back APP_NAME + " " + APP_VERSION
end
to state_for(stf_options)
    import BtopState
    set stf_width to BtopState.field(stf_options, "width", 52)
    set stf_page_size to BtopState.field(stf_options, "page_size", 8)
    set stf_state to initial_state(stf_width, stf_page_size)
    if BtopState.field(stf_options, "ascii", no) is yes then
        set stf_state.style to "ascii"
    end
    set stf_style to BtopState.field(stf_options, "style", nothing)
    if stf_style is "ascii" or stf_style is "block" then
        set stf_state.style to stf_style
    end
    give back stf_state
end
to trim_history_capacity(thc_history, thc_capacity)
    import BtopState
    set thc_cloned to clone_record(thc_history)
    if is_record(thc_cloned) is no then
        give back thc_history
    end
    set thc_history to thc_cloned
    set thc_cap to clamp(math.floor(finite_or(thc_capacity, 1)), 1, CORE_MAX_HISTORY_CAPACITY)
    set thc_history.capacity to thc_cap
    set thc_cpu to BtopState.field(thc_history, "cpu", [])
    set thc_mem to BtopState.field(thc_history, "mem", [])
    set thc_swap to BtopState.field(thc_history, "swap", [])
    set thc_cpu to list_tail(thc_cpu, thc_cap)
    set thc_mem to list_tail(thc_mem, thc_cap)
    set thc_swap to list_tail(thc_swap, thc_cap)
    set thc_history.cpu to thc_cpu
    set thc_history.mem to thc_mem
    set thc_history.swap to thc_swap
    set thc_cores to []
    set thc_cores_input to BtopState.field(thc_history, "cores", [])
    if is_list(thc_cores_input) is yes then
        set thc_core_scanned to 0
        for each thc_core in thc_cores_input
            if thc_core_scanned >= CORE_MAX_LIST_SCAN then
                break
            end
            set thc_core_scanned to thc_core_scanned + 1
            if is_record(thc_core) is yes then
                set thc_name to BtopState.field(thc_core, "name", "cpu")
                if is_text(thc_name) is no then
                    set thc_name to "cpu"
                end
                set thc_values to list_tail(BtopState.field(thc_core, "values", []), thc_cap)
                set thc_cores to push(thc_cores, {name: thc_name, values: thc_values})
            end
        end
    end
    set thc_history.cores to thc_cores
    give back thc_history
end
to ensure_run_session(ers_options)
    import BtopState
    set ers_session to BtopState.field(ers_options, "session", nothing)
    if BtopState.session_valid(ers_session) is yes then
        give back ers_session
    end
    set ers_root to BtopState.field(ers_options, "proc_root", "/proc")
    if is_text(ers_root) is no then
        set ers_root to "/proc"
    end
    give back BtopState.new_session(BtopState.current_pid(ers_root))
end
to open_history(oh_options)
    import BtopState
    set oh_history to initial_history(oh_options.capacity)
    set oh_loaded to {ok: yes, history: oh_history, recovered: no, fresh: yes, backup: "", backup_used: no, message: ""}
    if is_text(oh_options.history) then
        set oh_force to no
        if BtopState.field(oh_options, "force", no) is yes then
            set oh_force to yes
        end
        set oh_root to BtopState.field(oh_options, "proc_root", "/proc")
        if is_text(oh_root) is no then
            set oh_root to "/proc"
        end
        set oh_loaded to BtopState.load_or_recover_checkpoint_for_root(oh_options.history, oh_options.capacity, oh_force, oh_root)
        if oh_loaded.history is not nothing then
            set oh_history to oh_loaded.history
        end
    end
    if oh_options.capacity_explicit is yes then
        set oh_history to trim_history_capacity(oh_history, oh_options.capacity)
    end
    // Use one canonical session per run: main_with_args / run_tui / once_result
    // place the session used for lock ownership on the options record, and
    // open_history stamps that same session into persisted history so lock and
    // checkpoint ownership can be correlated during recovery.
    set oh_session to ensure_run_session(oh_options)
    set oh_history.session to oh_session
    set oh_loaded.history to oh_history
    give back {history: oh_history, loaded: oh_loaded}
end
to apply_recovery_errors(are_view, are_loaded)
    import BtopState
    set are_cloned to clone_record(are_view)
    if is_record(are_cloned) is no then
        give back are_view
    end
    set are_view to are_cloned
    set are_errors to bounded_errors_list(BtopState.field(are_view, "errors", []))
    if BtopState.field(are_loaded, "read_error", no) is yes then
        set are_view.degraded to yes
        if length(are_errors) < CORE_MAX_ERRORS and length(are_errors) < CORE_MAX_ERROR_SCAN then
            set are_errors to push(are_errors, bounded_error_text("checkpoint read error (left untouched): " + to_text(BtopState.field(are_loaded, "message", ""))))
        end
    end
    if are_loaded.recovered is yes then
        set are_view.degraded to yes
        if BtopState.field(are_loaded, "backup_used", no) is yes then
            if length(are_errors) < CORE_MAX_ERRORS and length(are_errors) < CORE_MAX_ERROR_SCAN then
                set are_errors to push(are_errors, bounded_error_text("restored checkpoint backup after: " + to_text(BtopState.field(are_loaded, "message", ""))))
            end
        else
            if length(are_errors) < CORE_MAX_ERRORS and length(are_errors) < CORE_MAX_ERROR_SCAN then
                set are_errors to push(are_errors, bounded_error_text("recovered corrupt checkpoint: " + to_text(BtopState.field(are_loaded, "message", ""))))
            end
        end
    end
    if BtopState.field(are_loaded, "backup_used", no) is yes and are_loaded.recovered is no then
        set are_loaded_message to to_text(BtopState.field(are_loaded, "message", ""))
        if text.trim(are_loaded_message) is "" then
            if length(are_errors) < CORE_MAX_ERRORS and length(are_errors) < CORE_MAX_ERROR_SCAN then
                set are_errors to push(are_errors, bounded_error_text("restored a missing checkpoint from its backup"))
            end
        else
            set are_view.degraded to yes
            if length(are_errors) < CORE_MAX_ERRORS and length(are_errors) < CORE_MAX_ERROR_SCAN then
                set are_errors to push(are_errors, bounded_error_text("checkpoint backup restore failed: " + are_loaded_message))
            end
        end
    end
    set are_view.errors to bounded_errors_list(are_errors)
    give back are_view
end
to persist_view(pv_options, pv_view)
    import BtopState
    set pv_cloned to clone_record(pv_view)
    if is_record(pv_cloned) is no then
        give back pv_view
    end
    set pv_view to pv_cloned
    if is_text(pv_options.history) is no then
        set pv_view.save_ok to yes
        set pv_view.save_message to ""
        give back pv_view
    end
    set pv_saved to BtopState.save_checkpoint(pv_options.history, pv_view.history, pv_options)
    set pv_view.history to pv_saved.history
    if pv_saved.ok is no then
        set pv_view.degraded to yes
        set pv_errors to bounded_errors_list(BtopState.field(pv_view, "errors", []))
        set pv_safe_message to bounded_error_text(sanitize_display_text(to_text(BtopState.field(pv_saved, "message", ""))))
        if length(pv_errors) < CORE_MAX_ERRORS and length(pv_errors) < CORE_MAX_ERROR_SCAN then
            set pv_errors to push(pv_errors, pv_safe_message)
        end
        set pv_view.errors to bounded_errors_list(pv_errors)
        set pv_view.save_ok to no
        set pv_view.save_message to pv_safe_message
    else
        set pv_view.save_ok to yes
        set pv_view.save_message to ""
    end
    give back pv_view
end
to persist_warning(pw_view)
    import BtopState
    if BtopState.field(pw_view, "save_ok", yes) is no then
        set pw_message to to_text(BtopState.field(pw_view, "save_message", ""))
        if pw_message is "" then
            give back bounded_error_text("Warning: history was not saved.")
        end
        give back bounded_error_text("Warning: " + pw_message)
    end
    give back ""
end
to csv_escape(csv_value)
    // Compatibility name for the single CSV cell sanitizer.
    give back sanitize_csv_text(csv_value)
end
to render_csv(rcsv_view)
    set rcsv_view to safe_render_view(rcsv_view)
    set rcsv_lines to ["name,cpu_percent,mem_percent,swap_percent,degraded"]
    set rcsv_mem to rcsv_view.memory
    set rcsv_degraded to "no"
    if rcsv_view.degraded is yes then
        set rcsv_degraded to "yes"
    end
    set rcsv_lines to push(rcsv_lines, "total," + format_decimal(rcsv_view.cpu_usage, 1) + "," + format_decimal(rcsv_mem.used_percent, 1) + "," + format_decimal(rcsv_mem.swap_percent, 1) + "," + rcsv_degraded)
    for each rcsv_core in rcsv_view.cores
        set rcsv_lines to push(rcsv_lines, csv_escape(rcsv_core.name) + "," + format_decimal(rcsv_core.usage, 1) + "," + format_decimal(rcsv_mem.used_percent, 1) + "," + format_decimal(rcsv_mem.swap_percent, 1) + "," + rcsv_degraded)
    end
    // CSV records must be newline-terminated for strict consumers.
    give back text.join(rcsv_lines, "\n") + "\n"
end
to config_payload(cfp_options)
    import BtopState
    set cfp_ascii to BtopState.field(cfp_options, "ascii", no)
    set cfp_style to "block"
    if cfp_ascii is yes then
        set cfp_style to "ascii"
    end
    give back {app: APP_NAME, version: APP_VERSION, interval: BtopState.field(cfp_options, "interval", 1), width: BtopState.field(cfp_options, "width", 52), page_size: BtopState.field(cfp_options, "page_size", 8), capacity: BtopState.field(cfp_options, "capacity", 60), capacity_explicit: BtopState.field(cfp_options, "capacity_explicit", no), ascii: cfp_ascii, style: cfp_style, proc_root: BtopState.field(cfp_options, "proc_root", "/proc"), history: BtopState.field(cfp_options, "history", nothing), no_history: BtopState.field(cfp_options, "no_history", no), reset_history: BtopState.field(cfp_options, "reset_history", no), repair: BtopState.field(cfp_options, "repair", no), check_state: BtopState.field(cfp_options, "check_state", no), clean_temps: BtopState.field(cfp_options, "clean_temps", no), force: BtopState.field(cfp_options, "force", no), summary: BtopState.field(cfp_options, "summary", no), once: BtopState.field(cfp_options, "once", no), use_lock: BtopState.field(cfp_options, "use_lock", yes), lock_path: BtopState.field(cfp_options, "lock_path", nothing), lock_stale_age: BtopState.field(cfp_options, "lock_stale_age", 0), max_refreshes: BtopState.field(cfp_options, "max_refreshes", 0), format: BtopState.field(cfp_options, "format", "text")}
end
to dump_config(dcf_options)
    give back json.stringify(config_payload(dcf_options))
end
to reset_history(rsh_options)
    import BtopState
    if rsh_options.reset_history is no then
        give back {ok: yes, deleted: no, message: ""}
    end
    if is_text(rsh_options.history) is no then
        give back {ok: no, deleted: no, message: "--reset-history requires --history FILE"}
    end
    if BtopState.path_valid(rsh_options.history) is no then
        give back {ok: no, deleted: no, message: "refusing to reset unsafe history path " + rsh_options.history}
    end
    set rsh_force to no
    if BtopState.field(rsh_options, "force", no) is yes then
        set rsh_force to yes
    end
    set rsh_primary_stat to BtopState.path_stat_status(rsh_options.history)
    set rsh_primary_exists to no
    if rsh_primary_stat.ok is yes then
        if rsh_primary_stat.is_symlink is yes or rsh_primary_stat.kind is not "file" then
            give back {ok: no, deleted: no, message: "refusing to delete non-regular history path " + rsh_options.history}
        end
        set rsh_primary_exists to yes
    end
    set rsh_backup_path to BtopState.backup_path(rsh_options.history)
    set rsh_backup_exists to no
    set rsh_backup_stat to nothing
    if is_text(rsh_backup_path) then
        if BtopState.path_valid(rsh_backup_path) is no then
            if rsh_primary_stat.ok is yes then
                give back {ok: no, deleted: no, message: "refusing to reset unsafe backup path " + rsh_backup_path}
            end
        else
            set rsh_backup_stat to BtopState.path_stat_status(rsh_backup_path)
            if rsh_backup_stat.ok is yes then
                if rsh_backup_stat.is_symlink is yes or rsh_backup_stat.kind is not "file" then
                    give back {ok: no, deleted: no, message: "refusing to delete non-regular history backup " + rsh_backup_path}
                end
                set rsh_backup_exists to yes
            end
        end
    end
    if rsh_primary_exists is yes and rsh_force is no then
        if BtopState.checkpoint_path_managed(rsh_options.history) is no then
            give back {ok: no, deleted: no, message: "refusing to delete non-checkpoint file " + rsh_options.history + " without --force"}
        end
    end
    if rsh_backup_exists is yes and rsh_force is no then
        if BtopState.checkpoint_path_managed(rsh_backup_path) is no then
            give back {ok: no, deleted: no, message: "refusing to delete non-checkpoint backup " + rsh_backup_path + " without --force"}
        end
    end
    if rsh_primary_exists is no and rsh_backup_exists is no then
        give back {ok: yes, deleted: no, message: ""}
    end
    set rsh_deleted to no
    if rsh_primary_exists is yes then
        // Re-check the leaf immediately before the detach-verify removal and
        // never unlink through a direct path delete. remove_file_quiet renames
        // into a fresh exclusive sibling and verifies shape/digest before
        // deleting or restoring; any object that remains at the canonical
        // path fails closed instead of being reported as deleted.
        set rsh_primary_now to BtopState.path_stat_status(rsh_options.history)
        if rsh_primary_now.ok is yes then
            if rsh_primary_now.is_symlink is yes or rsh_primary_now.kind is not "file" then
                give back {ok: no, deleted: no, message: "refusing to delete non-regular history path " + rsh_options.history}
            end
            BtopState.remove_file_quiet_expected(rsh_options.history, rsh_primary_stat)
        end
        if BtopState.path_stat_status(rsh_options.history).ok is yes then
            give back {ok: no, deleted: no, message: "history file remains after reset " + rsh_options.history}
        end
        set rsh_deleted to yes
    end
    if rsh_backup_exists is yes then
        set rsh_backup_now_stat to BtopState.path_stat_status(rsh_backup_path)
        if rsh_backup_now_stat.ok is yes then
            if rsh_backup_now_stat.is_symlink is yes or rsh_backup_now_stat.kind is not "file" then
                give back {ok: no, deleted: rsh_deleted, message: "refusing to delete non-regular history backup " + rsh_backup_path}
            end
            BtopState.remove_file_quiet_expected(rsh_backup_path, rsh_backup_stat)
        end
        if BtopState.path_stat_status(rsh_backup_path).ok is yes then
            give back {ok: no, deleted: rsh_deleted, message: "history backup remains after reset " + rsh_backup_path}
        end
        set rsh_deleted to yes
    end
    give back {ok: yes, deleted: rsh_deleted, message: ""}
end
to cleanup_state_temps(cst_options)
    import BtopState
    set cst_result to {ok: yes, removed: 0, skipped: 0, messages: []}
    if is_text(cst_options.history) then
        set cst_checkpoint to BtopState.cleanup_checkpoint_temps(cst_options.history, cst_options.proc_root)
        set cst_result.removed to cst_result.removed + cst_checkpoint.removed
        set cst_result.skipped to cst_result.skipped + cst_checkpoint.skipped
        if cst_checkpoint.ok is no then
            set cst_result.ok to no
            set cst_result.messages to push(cst_result.messages, cst_checkpoint.message)
        end
    end
    if is_text(cst_options.lock_path) then
        set cst_lock to BtopState.cleanup_lock_temps(cst_options.lock_path, cst_options.proc_root)
        set cst_result.removed to cst_result.removed + cst_lock.removed
        set cst_result.skipped to cst_result.skipped + cst_lock.skipped
        if cst_lock.ok is no then
            set cst_result.ok to no
            set cst_result.messages to push(cst_result.messages, cst_lock.message)
        end
    end
    give back cst_result
end
to check_state_report(csr_options, csr_cleanup)
    import BtopState
    set csr_report to {app: APP_NAME, version: APP_VERSION, checkpoint: nothing, lock: nothing, cleanup: csr_cleanup}
    if is_text(csr_options.history) then
        set csr_report.checkpoint to BtopState.checkpoint_health(csr_options.history)
    end
    if is_text(csr_options.lock_path) then
        set csr_report.lock to BtopState.lock_status(csr_options.lock_path, csr_options.proc_root)
    end
    give back csr_report
end
to clean_check_state_text(ccst_value, ccst_limit)
    set ccst_text to ccst_value
    if is_text(ccst_text) is no then
        if ccst_text is nothing then
            set ccst_text to ""
        else
            set ccst_text to to_text(ccst_text)
        end
    end
    set ccst_text to sanitize_display_text(ccst_text)
    if is_number(ccst_limit) then
        if ccst_limit > 0 then
            set ccst_text to truncate_display_text(ccst_text, ccst_limit)
        end
    end
    give back ccst_text
end
to check_state_text(cst_options, cst_report)
    import BtopState
    set cst_lines to ["btop-rb state check"]
    if cst_report.checkpoint is not nothing then
        set cst_health to cst_report.checkpoint
        set cst_state to "missing"
        if cst_health.found is yes then
            if cst_health.valid is yes then
                set cst_state to "valid"
            else
                set cst_state to "invalid"
            end
        end
        set cst_checkpoint_path to clean_check_state_text(cst_health.path, MAX_PATH_TEXT_LENGTH)
        set cst_health_message to clean_check_state_text(BtopState.field(cst_health, "message", ""), CORE_MAX_ERROR_LENGTH)
        set cst_line to "checkpoint " + cst_checkpoint_path + ": " + cst_state
        if cst_health.valid is yes then
            set cst_samples_text to clean_check_state_text(BtopState.field(cst_health, "samples", 0), 64)
            set cst_loads_text to clean_check_state_text(BtopState.field(cst_health, "loads", 0), 64)
            set cst_line to cst_line + " (" + cst_samples_text + " samples, " + cst_loads_text + " loads)"
        else if cst_health_message is not "" then
            set cst_line to cst_line + " (" + cst_health_message + ")"
        end
        set cst_lines to push(cst_lines, cst_line)
        set cst_backup_state to "missing"
        if cst_health.backup_found is yes then
            if cst_health.backup_valid is yes then
                set cst_backup_state to "valid"
            else
                set cst_backup_state to "invalid"
            end
        end
        set cst_backup_path to clean_check_state_text(cst_health.backup_path, MAX_PATH_TEXT_LENGTH)
        set cst_lines to push(cst_lines, "backup " + cst_backup_path + ": " + cst_backup_state)
        if cst_health.quarantined > 0 then
            set cst_quarantine_text to clean_check_state_text(BtopState.field(cst_health, "quarantined", 0), 64)
            set cst_lines to push(cst_lines, "quarantined files: " + cst_quarantine_text)
        end
    end
    if cst_report.lock is not nothing then
        set cst_lock to cst_report.lock
        set cst_lock_state to "missing"
        if cst_lock.present is yes then
            if cst_lock.valid is yes then
                if cst_lock.stale is yes then
                    set cst_lock_state to "stale"
                else
                    set cst_lock_state to "live"
                end
            else
                set cst_lock_state to "invalid"
            end
        end
        set cst_lock_path to clean_check_state_text(cst_lock.path, MAX_PATH_TEXT_LENGTH)
        set cst_lock_message to clean_check_state_text(BtopState.field(cst_lock, "message", ""), CORE_MAX_ERROR_LENGTH)
        set cst_lock_line to "lock " + cst_lock_path + ": " + cst_lock_state
        if cst_lock.valid is yes then
            set cst_lock_pid_text to clean_check_state_text(BtopState.field(cst_lock, "pid", 0), 64)
            set cst_lock_line to cst_lock_line + " (pid " + cst_lock_pid_text + ")"
        else if cst_lock_message is not "" then
            set cst_lock_line to cst_lock_line + " (" + cst_lock_message + ")"
        end
        set cst_lines to push(cst_lines, cst_lock_line)
    end
    if cst_report.checkpoint is nothing and cst_report.lock is nothing then
        set cst_lines to push(cst_lines, "no checkpoint or lock path configured; use --history FILE or --lock FILE")
    end
    if cst_report.cleanup is not nothing then
        set cst_removed_text to clean_check_state_text(BtopState.field(cst_report.cleanup, "removed", 0), 64)
        set cst_skipped_text to clean_check_state_text(BtopState.field(cst_report.cleanup, "skipped", 0), 64)
        set cst_lines to push(cst_lines, "cleanup removed " + cst_removed_text + " orphan temp file(s), skipped " + cst_skipped_text)
        set cst_cleanup_messages to BtopState.field(cst_report.cleanup, "messages", [])
        if is_list(cst_cleanup_messages) is yes then
            for each cst_message in cst_cleanup_messages
                set cst_clean_message to clean_check_state_text(cst_message, CORE_MAX_ERROR_LENGTH)
                set cst_lines to push(cst_lines, "cleanup error: " + cst_clean_message)
            end
        end
    end
    set cst_safe_lines to []
    for each cst_line in cst_lines
        set cst_safe_lines to push(cst_safe_lines, clean_check_state_text(cst_line, 0))
    end
    give back text.join(cst_safe_lines, "\n")
end
to repair_history(rph_options, rph_loaded)
    import BtopState
    if rph_options.repair is no then
        give back {ok: yes, restored: no, message: ""}
    end
    if is_text(rph_options.history) is no then
        give back {ok: no, restored: no, message: "--repair requires --history FILE"}
    end
    if text.trim(rph_options.history) is "" then
        give back {ok: no, restored: no, message: "--repair requires --history FILE"}
    end
    // Validate before touching the filesystem (including files.exists) so an
    // unsafe/traversal/control-character path can never be probed.
    if BtopState.path_valid(rph_options.history) is no then
        give back {ok: no, restored: no, message: "invalid --history path"}
    end
    // Read without a path-existence preflight: read_checkpoint performs the
    // lstat/policy validation and returns an explicit missing kind when the
    // primary is absent, so a repair cannot be redirected by a swap between
    // files.exists and the restore path.
    set rph_current to BtopState.read_checkpoint(rph_options.history)
    if rph_current.ok is yes then
        give back {ok: yes, restored: no, message: "primary checkpoint is valid"}
    end
    set rph_force to no
    if BtopState.field(rph_options, "force", no) is yes then
        set rph_force to yes
    end
    set rph_root to BtopState.field(rph_options, "proc_root", "/proc")
    if is_text(rph_root) is no then
        set rph_root to "/proc"
    end
    give back BtopState.restore_backup_for_root(rph_options.history, rph_force, rph_root)
end
to once_result(ocr_options)
    import BtopState
    set ocr_options.session to ensure_run_session(ocr_options)
    set ocr_opened to open_history(ocr_options)
    set ocr_view to collect_view_from(ocr_opened.history, ocr_options.interval, ocr_options.proc_root)
    set ocr_view to apply_recovery_errors(ocr_view, ocr_opened.loaded)
    set ocr_view to persist_view(ocr_options, ocr_view)
    set ocr_warning to persist_warning(ocr_view)
    set ocr_ok to yes
    if BtopState.field(ocr_view, "save_ok", yes) is no then
        set ocr_ok to no
    end
    if ocr_options.summary then
        set ocr_summary to BtopState.history_summary(ocr_view.history)
        if ocr_options.json then
            set ocr_view.summary to ocr_summary
        else if ocr_options.format is "csv" then
            set ocr_view.csv_summary to ocr_summary
        end
    end
    set ocr_output to ""
    if ocr_options.json then
        set ocr_output to json.stringify(ocr_view)
    else if ocr_options.format is "csv" then
        set ocr_csv to render_csv(ocr_view)
        if ocr_options.summary then
            set ocr_json_summary to json.stringify(BtopState.history_summary(ocr_view.history))
            set ocr_csv to ocr_csv + "\n# summary " + ocr_json_summary
        end
        set ocr_output to ocr_csv
    else
        set ocr_text to render_screen(ocr_view, state_for(ocr_options))
        if ocr_options.summary then
            set ocr_text to ocr_text + "\nsummary " + json.stringify(BtopState.history_summary(ocr_view.history))
        end
        set ocr_output to ocr_text
    end
    set ocr_status to 0
    if ocr_ok is no then
        set ocr_status to 1
    end
    give back {ok: ocr_ok, status: ocr_status, output: ocr_output, message: ocr_warning}
end
to once_output(oco_options)
    set oco_result to once_result(oco_options)
    if oco_result.message is not "" then
        set oco_message to bounded_error_text(sanitize_display_text(oco_result.message))
        if oco_message is not "" then
            console.error(oco_message)
        end
    end
    give back oco_result.output
end
to run_once(ron_options)
    set ron_output to once_output(ron_options)
    say ron_output
    give back ron_output
end
to bound_input_text(bit_raw)
    // input() returns a complete line and Redblue exposes no length-limited or
    // raw stdin reader, so a hostile pipe can hand this process an arbitrarily
    // long line before any downstream clamp runs. Bound the value at the first
    // opportunity after input(), fail closed on absent/non-text results, and
    // keep the same 128-char / 512-byte key contract enforced by apply_key.
    if bit_raw is nothing then
        // No value is indistinguishable from an empty EOF line, which quits.
        give back ""
    end
    if is_text(bit_raw) is no then
        // Preserve non-text so apply_key fails closed as an unknown key
        // instead of silently treating it as quit.
        give back bit_raw
    end
    set bit_text to bit_raw
    if length(bit_text) > MAX_KEY_TEXT_LENGTH then
        set bit_text to text.slice(bit_text, 0, MAX_KEY_TEXT_LENGTH)
    end
    if length(bytes.from_text(bit_text)) > MAX_KEY_TEXT_BYTES then
        // Multibyte input can still exceed the byte budget at 128 chars;
        // 4 bytes is the UTF-8 maximum, so this slice always fits.
        set bit_text to text.slice(bit_text, 0, math.floor(MAX_KEY_TEXT_BYTES / 4))
    end
    give back bit_text
end
to tui_frame(tfrm_view, tfrm_state)
    // Single interactive-loop frame emitter: the clear sequence is produced
    // only here and is composed with the view renderer, never embedded in
    // plain once/json/csv output.
    give back ansi_clear() + render_screen(tfrm_view, tfrm_state)
end
to run_tui(rtu_options)
    import BtopState
    set rtu_options.session to ensure_run_session(rtu_options)
    set rtu_lock_owned to no
    if rtu_options.use_lock is yes and BtopState.field(rtu_options, "lock_owned", no) is yes and is_text(rtu_options.lock_path) then
        if text.trim(rtu_options.lock_path) is not "" then
            set rtu_lock_owned to yes
        end
    end
    set rtu_opened to open_history(rtu_options)
    set rtu_view to collect_view_from(rtu_opened.history, rtu_options.interval, rtu_options.proc_root)
    set rtu_view to apply_recovery_errors(rtu_view, rtu_opened.loaded)
    set rtu_state to state_for(rtu_options)
    set rtu_refreshes to 0
    while rtu_state.running is yes
        if rtu_lock_owned is yes then
            BtopState.pulse_lock(rtu_options.lock_path, rtu_options.pid, rtu_options.session)
        end
        say tui_frame(rtu_view, rtu_state)
        print "> "
        set rtu_key to ""
        try
            set rtu_key to bound_input_text(input())
        catch rtu_error
            set rtu_key to "q"
        end
        if rtu_lock_owned is yes then
            BtopState.pulse_lock(rtu_options.lock_path, rtu_options.pid, rtu_options.session)
        end
        set rtu_state to apply_key(rtu_state, rtu_key, length(rtu_view.cores))
        if rtu_state.running is yes then
            if rtu_state.paused is no then
                sleep_between_samples(rtu_options.interval)
                set rtu_view to collect_view_from(rtu_view.history, rtu_options.interval, rtu_options.proc_root)
                set rtu_refreshes to rtu_refreshes + 1
                if rtu_lock_owned is yes then
                    BtopState.pulse_lock(rtu_options.lock_path, rtu_options.pid, rtu_options.session)
                end
                if refresh_limit_reached(rtu_refreshes, rtu_options.max_refreshes) is yes then
                    set rtu_state.running to no
                    set rtu_state.message to "Reached refresh limit"
                end
            end
        end
    end
    set rtu_view to persist_view(rtu_options, rtu_view)
    set rtu_warning to persist_warning(rtu_view)
    set rtu_safe_warning to bounded_error_text(sanitize_display_text(rtu_warning))
    if rtu_safe_warning is not "" then
        console.error(rtu_safe_warning)
    end
    say "Goodbye."
    if BtopState.field(rtu_view, "save_ok", yes) is no then
        give back {ok: no, status: 1, history: rtu_view.history, refreshes: rtu_refreshes, message: rtu_safe_warning}
    end
    give back {ok: yes, status: 0, history: rtu_view.history, refreshes: rtu_refreshes, message: ""}
end
to lock_acquisition_confirmed(lac_result)
    import BtopState
    // A lock result is only usable when both the operation and the explicit
    // acquired flag are present and yes. Callers must not treat ok=yes alone
    // as ownership (for example a result that failed to confirm acquisition).
    if is_record(lac_result) is no then
        give back no
    end
    if BtopState.has_field(lac_result, "ok") is no or BtopState.has_field(lac_result, "acquired") is no then
        give back no
    end
    if BtopState.field(lac_result, "ok", no) is not yes then
        give back no
    end
    if BtopState.field(lac_result, "acquired", no) is not yes then
        give back no
    end
    give back yes
end
to main_with_args(mwa_args)
    import BtopState
    set mnt_options to parse_args(mwa_args)
    if mnt_options.help then
        say help_text()
        give back {ok: yes, status: 0, message: ""}
    end
    if mnt_options.version then
        say version_text()
        give back {ok: yes, status: 0, message: ""}
    end
    if length(mnt_options.errors) > 0 then
        set mnt_error_text to bounded_error_text(sanitize_display_text(text.join(mnt_options.errors, "; ")))
        console.error("Error: " + mnt_error_text)
        console.error("Run with --help for usage.")
        give back {ok: no, status: 2, message: mnt_error_text}
    end
    if mnt_options.dump_config then
        say dump_config(mnt_options)
        give back {ok: yes, status: 0, message: ""}
    end
    set mnt_pid to BtopState.current_pid(mnt_options.proc_root)
    set mnt_session to BtopState.new_session(mnt_pid)
    set mnt_options.pid to mnt_pid
    set mnt_options.session to mnt_session
    set mnt_acquired to nothing
    if mnt_options.use_lock is yes and is_text(mnt_options.lock_path) then
        if text.trim(mnt_options.lock_path) is not "" then
            set mnt_force to no
            if BtopState.field(mnt_options, "force", no) is yes then
                set mnt_force to yes
            end
            try
                set mnt_acquired to BtopState.acquire_lock_with_force(mnt_options.lock_path, mnt_pid, mnt_session, mnt_options.proc_root, mnt_options.lock_stale_age, mnt_force)
            catch error of Error mnt_acquire_problem
                // Acquisition can raise after creating the lock file (e.g.
                // verification read failure). Best-effort ownership-checked
                // release so the exception cannot leak our own lock.
                try
                    BtopState.release_lock_session_for_root(mnt_options.lock_path, mnt_pid, mnt_session, mnt_options.proc_root)
                catch error of Error mnt_acquire_release_problem
                    set mnt_acquire_cleanup to sanitize_display_text(mnt_acquire_release_problem.message)
                end
                set mnt_acquired to {ok: no, acquired: no, message: "cannot acquire lock: " + mnt_acquire_problem.message}
            end
            if mnt_acquired.ok is no or lock_acquisition_confirmed(mnt_acquired) is no then
                set mnt_acquired_message to bounded_error_text(sanitize_display_text(BtopState.field(mnt_acquired, "message", "cannot confirm lock ownership")))
                if text.trim(mnt_acquired_message) is "" then
                    set mnt_acquired_message to "cannot confirm lock ownership"
                end
                console.error("Error: " + mnt_acquired_message)
                // If acquisition explicitly reported ownership, release with
                // ownership verification before returning the failure.
                if BtopState.field(mnt_acquired, "acquired", no) is yes then
                    try
                        BtopState.release_lock_session_for_root(mnt_options.lock_path, mnt_pid, mnt_session, mnt_options.proc_root)
                    catch error of Error mnt_acquire_failure_release_problem
                        console.error("Error: " + bounded_error_text(sanitize_display_text("cannot release lock: " + mnt_acquire_failure_release_problem.message)))
                    end
                end
                give back {ok: no, status: 1, message: mnt_acquired_message}
            end
        end
    end
    set mnt_run_result to {ok: yes, status: 0, message: ""}
    // All operations that inspect or clean state run only after lock
    // acquisition/verification (when locking is enabled), so cleanup cannot
    // remove temps belonging to a live instance and --no-lock stays explicit.
    try
        if mnt_options.check_state is yes or mnt_options.clean_temps is yes then
            set mnt_cleanup to nothing
            if mnt_options.clean_temps is yes then
                set mnt_cleanup to cleanup_state_temps(mnt_options)
            end
            set mnt_report to check_state_report(mnt_options, mnt_cleanup)
            if mnt_options.json is yes or mnt_options.format is "json" then
                say json.stringify(mnt_report)
            else
                say check_state_text(mnt_options, mnt_report)
            end
            if mnt_cleanup is not nothing then
                if BtopState.field(mnt_cleanup, "ok", yes) is no then
                    set mnt_cleanup_message to text.join(BtopState.field(mnt_cleanup, "messages", []), "; ")
                    if text.trim(mnt_cleanup_message) is "" then
                        set mnt_cleanup_message to "cleanup failed"
                    end
                    set mnt_cleanup_message to bounded_error_text(sanitize_display_text(mnt_cleanup_message))
                    console.error("Error: " + mnt_cleanup_message)
                    set mnt_run_result to {ok: no, status: 1, message: mnt_cleanup_message}
                end
            end
        else
            set mnt_repair to repair_history(mnt_options, nothing)
            if mnt_repair.ok is no then
                set mnt_repair_message to bounded_error_text(sanitize_display_text(mnt_repair.message))
                console.error("Error: " + mnt_repair_message)
                set mnt_run_result to {ok: no, status: 1, message: mnt_repair_message}
            else
                set mnt_reset to reset_history(mnt_options)
                if mnt_reset.ok is no then
                    set mnt_reset_message to bounded_error_text(sanitize_display_text(mnt_reset.message))
                    console.error("Error: " + mnt_reset_message)
                    set mnt_run_result to {ok: no, status: 1, message: mnt_reset_message}
                else if mnt_options.once then
                    set mnt_once_result to once_result(mnt_options)
                    set mnt_once_message to bounded_error_text(sanitize_display_text(mnt_once_result.message))
                    if mnt_once_message is not "" then
                        console.error(mnt_once_message)
                    end
                    say mnt_once_result.output
                    set mnt_run_result to {ok: mnt_once_result.ok, status: mnt_once_result.status, message: mnt_once_message}
                else
                    set mnt_tui_result to run_tui(mnt_options)
                    set mnt_run_result to {ok: mnt_tui_result.ok, status: BtopState.field(mnt_tui_result, "status", 0), message: bounded_error_text(sanitize_display_text(BtopState.field(mnt_tui_result, "message", "")))}
                end
            end
        end
    catch error of Error mnt_problem
        set mnt_problem_message to bounded_error_text(sanitize_display_text(mnt_problem.message))
        console.error("Error: " + mnt_problem_message)
        set mnt_run_result to {ok: no, status: 1, message: mnt_problem_message}
    end
    if mnt_acquired is not nothing then
        if BtopState.field(mnt_acquired, "acquired", no) is yes then
            try
                set mnt_released to BtopState.release_lock_session_for_root(mnt_options.lock_path, mnt_pid, mnt_session, mnt_options.proc_root)
                if BtopState.field(mnt_released, "ok", yes) is no then
                    set mnt_release_message to bounded_error_text(sanitize_display_text("cannot release lock: " + to_text(BtopState.field(mnt_released, "message", "unknown error"))))
                    console.error("Error: " + mnt_release_message)
                    if mnt_run_result.ok is yes then
                        set mnt_run_result to {ok: no, status: 1, message: mnt_release_message}
                    end
                end
            catch error of Error mnt_release_problem
                set mnt_release_message to bounded_error_text(sanitize_display_text("cannot release lock: " + mnt_release_problem.message))
                console.error("Error: " + mnt_release_message)
                if mnt_run_result.ok is yes then
                    set mnt_run_result to {ok: no, status: 1, message: mnt_release_message}
                end
            end
        end
    end
    give back mnt_run_result
end
to main()
    give back main_with_args(sys.argv())
end
to exit_code(exc_result)
    import BtopState
    import sys
    // Fail closed on any contract violation: a success result must be a
    // record carrying ok == yes AND a numeric status == 0. Missing fields,
    // nothing, malformed values, and nonzero statuses are all failures and
    // call sys.exit with a real process status instead of a synthetic error.
    set exc_failed to no
    set exc_status_value to 1
    set exc_message to ""
    if is_record(exc_result) is yes then
        if BtopState.has_field(exc_result, "ok") is no then
            set exc_failed to yes
        else if BtopState.field(exc_result, "ok", no) is not yes then
            set exc_failed to yes
        end
        if BtopState.has_field(exc_result, "status") is no then
            set exc_failed to yes
        else
            set exc_raw_status to collections.field(exc_result, "status")
            if is_number(exc_raw_status) is no then
                set exc_failed to yes
            else
                set exc_status_number to exc_raw_status
                if exc_status_number is not exc_status_number then
                    set exc_failed to yes
                else if exc_status_number is not 0 then
                    set exc_failed to yes
                    set exc_floor_status to math.floor(exc_status_number)
                    if exc_floor_status >= 1 and exc_floor_status <= 255 and exc_floor_status is exc_status_number then
                        set exc_status_value to exc_floor_status
                    end
                end
            end
        end
        set exc_message to BtopState.field(exc_result, "message", "")
    else
        set exc_failed to yes
        if exc_result is nothing then
            set exc_message to "missing command result"
        else
            set exc_message to "invalid command result"
        end
    end
    if exc_failed is yes then
        if is_text(exc_message) is no then
            set exc_message to "command failed"
        else if text.trim(exc_message) is "" then
            set exc_message to "command failed"
        end
        set exc_safe_message to bounded_error_text(sanitize_display_text(exc_message))
        if text.trim(exc_safe_message) is "" then
            set exc_safe_message to "command failed"
        end
        // Emit a bounded, sanitized diagnostic and exit with the requested
        // nonzero status (or 1 when no valid status was present).
        console.error("btop-rb: " + exc_safe_message)
        sys.exit(exc_status_value)
    end
    give back 0
end
