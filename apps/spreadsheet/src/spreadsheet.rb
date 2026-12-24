module Spreadsheet

    constant DEFAULT_ROWS to 100
    constant DEFAULT_COLS to 26
    constant DEFAULT_MAX_WIDTH to 12
    constant ERROR_DIV_ZERO to "#DIV/0!"
    constant ERROR_VALUE to "#VALUE!"
    constant ERROR_REF to "#REF!"
    constant ERROR_NAME to "#NAME?"
    constant ERROR_NUM to "#NUM!"
    constant ERROR_CYCLE to "#CYCLE!"
    constant ERROR_PARSE to "#PARSE!"
    constant WORKBOOK_FORMAT to "spreadsheet-workbook"
    constant WORKBOOK_VERSION to 1
    constant WORKBOOK_BACKUP_SUFFIX to ".bak"
    constant WORKBOOK_LOCK_SUFFIX to ".lock"
    constant WORKBOOK_CORRUPT_SUFFIX to ".corrupt"
    constant LOCK_STALE_SECONDS to 300
    constant SPREADSHEET_VERSION to "0.3.0"
    constant MAX_WORKBOOK_BYTES to 4194304
    constant MAX_CSV_BYTES to 4194304
    constant CSV_DELIMITER to ","
    constant MAX_SHEET_ROWS to 100000
    constant MAX_SHEET_COLS to 4096
    constant MAX_SHEET_CELLS to 200000
    constant MAX_RANGE_CELLS to 100000
    constant MAX_CELL_INPUT to 32768
    constant MAX_FORMULA_LENGTH to 8192
    constant MAX_FINITE_NUMBER to 1.7976931348623157e308
    constant MAX_LOCK_BYTES to 65536
    constant MAX_EXPORT_CELLS to 200000
    constant MAX_EXPORT_BYTES to 8388608
    constant MAX_RENDER_CELLS to 200000
    constant MAX_RENDER_CELL_WIDTH to 512
    constant MAX_RENDER_BYTES to 8388608
    constant MAX_ROUND_DIGITS to 15
    constant MAX_GRAPH_WORK to 1000000
    constant MAX_RECALC_WORK to 1000000
    constant MAX_RECALC_RESULT_BYTES to 8388608
    constant MAX_REFERENCE_LETTERS to 8
    constant MAX_REFERENCE_DIGITS to 15
    constant MAX_SHEET_NAME to 255
    constant MAX_LOCK_TIMEOUT to 60
    constant MAX_JSON_DEPTH to 128
    constant MAX_FORMULA_TEXT_BYTES to 262144
    constant MAX_SAFE_INTEGER to 9007199254740991
    constant CSPRNG_UUID_PATH to "/proc/sys/kernel/random/uuid"

    set workbook_fallback_pid_state to nothing
    set workbook_guard_tokens_state to []

    to workbook_text_is_ascii(wtia_text)
        if is_text(wtia_text) is no then
            give back no
        end
        give back regex.is_match(wtia_text, "^[\\x00-\\x7F]*$")
    end

    to workbook_text_size(wts_text)
        if is_text(wts_text) is no then
            give back 0
        end
        if workbook_text_is_ascii(wts_text) then
            give back length(wts_text)
        end
        give back length(bytes.from_text(wts_text))
    end

    to workbook_text_too_large(wtl_text, wtl_limit)
        give back workbook_text_size(wtl_text) > wtl_limit
    end

    to work_budget_new()
        give back {used: 0, limit: MAX_RECALC_WORK}
    end

    to list_deque_push(ldp_deque, ldp_value)
        give back collections.push_right(ldp_deque, ldp_value)
    end

    to list_deque_to_list(ldtl_deque)
        if length(ldtl_deque) is 0 then
            give back []
        end
        // Collect small fixed-size chunks into deques, then pairwise-merge
        // them so building a public list never repeatedly copies the tail.
        set ldtl_chunks to collections.deque()
        set ldtl_current to []
        while length(ldtl_deque) > 0
            set ldtl_pop to collections.pop_left(ldtl_deque)
            set ldtl_deque to ldtl_pop.deque
            set ldtl_current to push(ldtl_current, ldtl_pop.value)
            if length(ldtl_current) >= 64 then
                set ldtl_chunks to collections.push_right(ldtl_chunks, ldtl_current)
                set ldtl_current to []
            end
        end
        if length(ldtl_current) > 0 then
            set ldtl_chunks to collections.push_right(ldtl_chunks, ldtl_current)
        end
        while length(ldtl_chunks) > 1
            set ldtl_next to collections.deque()
            while length(ldtl_chunks) >= 2
                set ldtl_a to collections.pop_left(ldtl_chunks)
                set ldtl_chunks to ldtl_a.deque
                set ldtl_b to collections.pop_left(ldtl_chunks)
                set ldtl_chunks to ldtl_b.deque
                set ldtl_next to collections.push_right(ldtl_next, chain(ldtl_a.value, ldtl_b.value))
            end
            if length(ldtl_chunks) is 1 then
                set ldtl_last to collections.pop_left(ldtl_chunks)
                set ldtl_chunks to ldtl_last.deque
                set ldtl_next to collections.push_right(ldtl_next, ldtl_last.value)
            end
            set ldtl_chunks to ldtl_next
        end
        set ldtl_only to collections.pop_left(ldtl_chunks)
        give back ldtl_only.value
    end

    to csv_text_builder_new()
        give back {parts: collections.deque(), current: []}
    end

    to csv_text_builder_push(ctb_builder, ctb_text)
        set ctb_current to push(ctb_builder.current, ctb_text)
        if length(ctb_current) < 64 then
            give back {parts: ctb_builder.parts, current: ctb_current}
        end
        give back {parts: collections.push_right(ctb_builder.parts, ctb_current), current: []}
    end

    to csv_text_builder_empty(ctb_builder)
        if length(ctb_builder.current) is 0 and length(ctb_builder.parts) is 0 then
            give back yes
        end
        give back no
    end

    to csv_text_builder_finish(ctb_builder)
        set ctb_parts to ctb_builder.parts
        if length(ctb_builder.current) > 0 then
            set ctb_parts to collections.push_right(ctb_parts, ctb_builder.current)
        end
        set ctb_count to length(ctb_parts)
        if ctb_count is 0 then
            give back ""
        end
        if ctb_count is 1 then
            set ctb_only to collections.pop_left(ctb_parts)
            give back text.join(ctb_only.value, "")
        end
        // The deque holds fixed-size chunks of text parts; flatten each chunk
        // before joining so multi-chunk builders never stringify inner lists.
        set ctb_chunks to list_deque_to_list(ctb_parts)
        set ctb_joined to []
        for each ctb_chunk in ctb_chunks
            set ctb_joined to push(ctb_joined, text.join(ctb_chunk, ""))
        end
        give back text.join(ctb_joined, "")
    end

    to is_finite_number(vnf_value)
        if is_number(vnf_value) is no then
            give back no
        end
        if vnf_value is not vnf_value then
            give back no
        end
        if vnf_value > MAX_FINITE_NUMBER or vnf_value < -MAX_FINITE_NUMBER then
            give back no
        end
        give back yes
    end

    to work_budget_charge(wbc_budget, wbc_amount)
        // Validate the caller-supplied budget on every charge so NaN/Infinity,
        // negative, fractional, string, missing, or inconsistent fields fail
        // closed rather than bypassing the limit comparison.
        if is_record(wbc_budget) is no then
            give back {ok: no, budget: {used: 0, limit: 0}}
        end
        set wbc_used to wbc_budget.used
        set wbc_limit to wbc_budget.limit
        if is_number(wbc_used) is no or is_number(wbc_limit) is no then
            give back {ok: no, budget: wbc_budget}
        end
        if wbc_used is not wbc_used or wbc_limit is not wbc_limit then
            give back {ok: no, budget: wbc_budget}
        end
        if wbc_used < 0 or wbc_limit < 0 then
            give back {ok: no, budget: wbc_budget}
        end
        if wbc_used > MAX_FINITE_NUMBER or wbc_limit > MAX_FINITE_NUMBER then
            give back {ok: no, budget: wbc_budget}
        end
        if math.floor(wbc_used) is not wbc_used or math.floor(wbc_limit) is not wbc_limit then
            give back {ok: no, budget: wbc_budget}
        end
        if wbc_used > wbc_limit then
            give back {ok: no, budget: wbc_budget}
        end
        if is_number(wbc_amount) is no then
            give back {ok: no, budget: wbc_budget}
        end
        if wbc_amount is not wbc_amount then
            give back {ok: no, budget: wbc_budget}
        end
        if wbc_amount > MAX_FINITE_NUMBER or wbc_amount < -MAX_FINITE_NUMBER then
            give back {ok: no, budget: wbc_budget}
        end
        if wbc_amount < 0 then
            set wbc_amount to 0
        end
        if math.floor(wbc_amount) is not wbc_amount then
            give back {ok: no, budget: wbc_budget}
        end
        set wbc_remaining to wbc_limit - wbc_used
        if wbc_amount > wbc_remaining then
            give back {ok: no, budget: wbc_budget}
        end
        set wbc_next to wbc_used + wbc_amount
        if wbc_next is not wbc_next or wbc_next > MAX_FINITE_NUMBER then
            give back {ok: no, budget: wbc_budget}
        end
        if wbc_next < wbc_used or wbc_next > wbc_limit then
            give back {ok: no, budget: wbc_budget}
        end
        give back {ok: yes, budget: {used: wbc_next, limit: wbc_limit}}
    end

    // ---- Numeric and text safety helpers ---------------------------------
    to finite_number_or_error(v41a_value)
        if is_finite_number(v41a_value) is no then
            give back ERROR_NUM
        end
        give back v41a_value
    end

    to ascii_upper_char(auc_value)
        if is_text(auc_value) is no then
            give back auc_value
        end
        if length(auc_value) is not 1 then
            give back auc_value
        end
        set auc_bytes to bytes.from_text(auc_value)
        if length(auc_bytes) is not 1 then
            give back auc_value
        end
        set auc_code to auc_bytes[0]
        if auc_code >= 97 and auc_code <= 122 then
            give back bytes.text([auc_code - 32])
        end
        give back auc_value
    end

    to is_ascii_text(iat_value)
        if is_text(iat_value) is no then
            give back no
        end
        set iat_bytes to bytes.from_text(iat_value)
        for each iat_byte in iat_bytes
            if iat_byte > 127 then
                give back no
            end
        end
        give back yes
    end

    to constant_time_text_equal(ctt_left, ctt_right)
        if is_text(ctt_left) is no or is_text(ctt_right) is no then
            give back no
        end
        set ctt_left_bytes to bytes.from_text(ctt_left)
        set ctt_right_bytes to bytes.from_text(ctt_right)
        // Large payloads are reduced to fixed-width digests before the scan so
        // the comparison never falls back to native string equality and never
        // depends on a variable-length interpreter loop. Length differences
        // are folded into the mismatch flag so unequal lengths do not return
        // before the scan.
        if length(ctt_left_bytes) > 4096 or length(ctt_right_bytes) > 4096 then
            set ctt_left_bytes to bytes.from_text(hash.sha256(ctt_left))
            set ctt_right_bytes to bytes.from_text(hash.sha256(ctt_right))
        end
        set ctt_left_len to length(ctt_left_bytes)
        set ctt_right_len to length(ctt_right_bytes)
        set ctt_max to ctt_left_len
        if ctt_right_len > ctt_max then
            set ctt_max to ctt_right_len
        end
        set ctt_mismatch to no
        if ctt_left_len is not ctt_right_len then
            set ctt_mismatch to yes
        end
        set ctt_i to 0
        while ctt_i < ctt_max
            set ctt_left_byte to 0
            if ctt_i < ctt_left_len then
                set ctt_left_byte to ctt_left_bytes[ctt_i]
            end
            set ctt_right_byte to 0
            if ctt_i < ctt_right_len then
                set ctt_right_byte to ctt_right_bytes[ctt_i]
            end
            if ctt_left_byte is not ctt_right_byte then
                set ctt_mismatch to yes
            end
            set ctt_i to ctt_i + 1
        end
        give back ctt_mismatch is no
    end

    to ascii_upper_text(aut_value)
        if is_text(aut_value) is no then
            give back to_text(aut_value)
        end
        set aut_out to []
        for each aut_byte in bytes.from_text(aut_value)
            if aut_byte >= 97 and aut_byte <= 122 then
                set aut_out to push(aut_out, aut_byte - 32)
            else
                set aut_out to push(aut_out, aut_byte)
            end
        end
        give back bytes.text(aut_out)
    end

    // ---- Character and reference helpers ---------------------------------
    to is_digit_char(v0_value)
        if v0_value is "0" or v0_value is "1" or v0_value is "2" or v0_value is "3" or v0_value is "4" then
            give back yes
        end
        if v0_value is "5" or v0_value is "6" or v0_value is "7" or v0_value is "8" or v0_value is "9" then
            give back yes
        end
        give back no
    end

    to is_letter_char(v1_value)
        if is_text(v1_value) is no then
            give back no
        end
        if length(v1_value) is not 1 then
            give back no
        end
        set v1_bytes to bytes.from_text(v1_value)
        if length(v1_bytes) is not 1 then
            give back no
        end
        set v1_code to v1_bytes[0]
        if v1_code >= 65 and v1_code <= 90 then
            give back yes
        end
        if v1_code >= 97 and v1_code <= 122 then
            give back yes
        end
        give back no
    end

    to is_ident_start_char(v2_value)
        if is_letter_char(v2_value) then
            give back yes
        end
        give back v2_value is "_" or v2_value is "$"
    end

    to is_ident_char(v3_value)
        if is_ident_start_char(v3_value) then
            give back yes
        end
        give back is_digit_char(v3_value)
    end

    to skip_spaces(v4_src, v4_index)
        set v4_position to v4_index
        set v4_done to no
        while v4_position < length(v4_src) and v4_done is no
            set v4_ch to text.slice(v4_src, v4_position, 1)
            if v4_ch is " " or v4_ch is "\t" or v4_ch is "\n" or v4_ch is "\r" then
                set v4_position to v4_position + 1
            else
                set v4_done to yes
            end
        end
        give back v4_position
    end

    to column_label(v5_index)
        if is_finite_number(v5_index) is no then
            give back ""
        end
        if floor(v5_index) is not v5_index then
            give back ""
        end
        if v5_index < 0 or v5_index >= MAX_SHEET_COLS then
            give back ""
        end
        set v5_remaining to v5_index
        set v5_out to ""
        set v5_done to no
        while v5_done is no
            set v5_remainder to v5_remaining mod 26
            set v5_letter to text.slice("ABCDEFGHIJKLMNOPQRSTUVWXYZ", v5_remainder, 1)
            set v5_out to v5_letter + v5_out
            if v5_remaining < 26 then
                set v5_done to yes
            else
                set v5_remaining to floor(v5_remaining / 26) - 1
            end
        end
        give back v5_out
    end

    to column_index_from_letters(v6_letters)
        if is_text(v6_letters) is no then
            give back -1
        end
        if is_ascii_text(v6_letters) is no then
            give back -1
        end
        if length(v6_letters) is 0 or length(v6_letters) > MAX_REFERENCE_LETTERS then
            give back -1
        end
        set v6_total to 0
        set v6_i to 0
        while v6_i < length(v6_letters)
            set v6_ch to ascii_upper_char(text.slice(v6_letters, v6_i, 1))
            if is_letter_char(v6_ch) is no then
                give back -1
            end
            set v6_total to v6_total * 26 + (text.index_of("ABCDEFGHIJKLMNOPQRSTUVWXYZ", v6_ch) + 1)
            set v6_i to v6_i + 1
        end
        if v6_total > MAX_SHEET_COLS then
            give back -1
        end
        give back v6_total - 1
    end

    to reference_position(v7_ref)
        if is_text(v7_ref) is no then
            give back nothing
        end
        if is_ascii_text(v7_ref) is no then
            give back nothing
        end
        set v7_trimmed to trim(v7_ref)
        if starts_with(v7_trimmed, "$") then
            set v7_trimmed to text.slice(v7_trimmed, 1, length(v7_trimmed) - 1)
        end
        set v7_clean to ascii_upper_text(v7_trimmed)
        if length(v7_clean) < 2 then
            give back nothing
        end
        set v7_letters to ""
        set v7_digits to ""
        set v7_anchor_seen to no
        set v7_i to 0
        while v7_i < length(v7_clean)
            set v7_ch to text.slice(v7_clean, v7_i, 1)
            if v7_ch is "$" then
                if v7_letters is "" or v7_digits is not "" or v7_anchor_seen is yes then
                    give back nothing
                end
                set v7_anchor_seen to yes
            else if is_letter_char(v7_ch) then
                if v7_digits is not "" or v7_anchor_seen is yes then
                    give back nothing
                end
                set v7_letters to v7_letters + v7_ch
            else if is_digit_char(v7_ch) then
                set v7_digits to v7_digits + v7_ch
            else
                give back nothing
            end
            set v7_i to v7_i + 1
        end
        if v7_letters is "" or v7_digits is "" then
            give back nothing
        end
        if length(v7_letters) > MAX_REFERENCE_LETTERS or length(v7_digits) > MAX_REFERENCE_DIGITS then
            give back nothing
        end
        set v7_col to column_index_from_letters(v7_letters)
        if v7_col < 0 or v7_col >= MAX_SHEET_COLS then
            give back nothing
        end
        set v7_row_number to 0
        try
            set v7_row_number to to_number(v7_digits)
        catch error
            give back nothing
        end
        if v7_row_number < 1 or v7_row_number > MAX_SHEET_ROWS then
            give back nothing
        end
        if floor(v7_row_number) is not v7_row_number then
            give back nothing
        end
        give back {row: v7_row_number - 1, col: v7_col}
    end

    to position_to_ref(v8_row, v8_col)
        if is_finite_number(v8_row) is no or is_finite_number(v8_col) is no then
            give back ""
        end
        if floor(v8_row) is not v8_row or floor(v8_col) is not v8_col then
            give back ""
        end
        if v8_row < 0 or v8_col < 0 then
            give back ""
        end
        if v8_row >= MAX_SHEET_ROWS or v8_col >= MAX_SHEET_COLS then
            give back ""
        end
        give back column_label(v8_col) + to_text(v8_row + 1)
    end

    to normalize_reference(v9_ref)
        set v9_position to reference_position(v9_ref)
        if v9_position is nothing then
            give back ""
        end
        give back position_to_ref(v9_position.row, v9_position.col)
    end

    to is_reference(v10_value)
        give back reference_position(v10_value) is not nothing
    end

    to is_plain_integer_text(ipit_text)
        if is_text(ipit_text) is no then
            give back no
        end
        if length(ipit_text) is 0 then
            give back no
        end
        set ipit_i to 0
        set ipit_start to 0
        set ipit_first to text.slice(ipit_text, 0, 1)
        if ipit_first is "+" or ipit_first is "-" then
            if length(ipit_text) is 1 then
                give back no
            end
            set ipit_start to 1
        end
        set ipit_i to ipit_start
        while ipit_i < length(ipit_text)
            if is_digit_char(text.slice(ipit_text, ipit_i, 1)) is no then
                give back no
            end
            set ipit_i to ipit_i + 1
        end
        give back yes
    end

    to integer_text_over_safe_limit(iots_text)
        // Plain integer literals outside the IEEE-754 exact range cannot be
        // represented without silent rounding. Keep them as text instead.
        if is_plain_integer_text(iots_text) is no then
            give back no
        end
        set iots_digits to iots_text
        set iots_first to text.slice(iots_digits, 0, 1)
        if iots_first is "+" or iots_first is "-" then
            set iots_digits to text.slice(iots_digits, 1, length(iots_digits) - 1)
        end
        // Trim leading zeros in one linear pass rather than repeatedly
        // slicing the remaining text, which made long zero runs quadratic.
        set iots_len to length(iots_digits)
        set iots_start to 0
        while iots_start + 1 < iots_len and text.slice(iots_digits, iots_start, 1) is "0"
            set iots_start to iots_start + 1
        end
        if iots_start > 0 then
            set iots_digits to text.slice(iots_digits, iots_start, iots_len - iots_start)
        end
        if length(iots_digits) > 16 then
            give back yes
        end
        if length(iots_digits) is 16 then
            set iots_limit to to_text(MAX_SAFE_INTEGER)
            set iots_i to 0
            while iots_i < 16
                set iots_digit to text.slice(iots_digits, iots_i, 1)
                set iots_limit_digit to text.slice(iots_limit, iots_i, 1)
                if iots_digit is not iots_limit_digit then
                    if bytes.from_text(iots_digit)[0] > bytes.from_text(iots_limit_digit)[0] then
                        give back yes
                    end
                    give back no
                end
                set iots_i to iots_i + 1
            end
        end
        give back no
    end

    to is_numeric_literal_text(nlt_text)
        if is_text(nlt_text) is no then
            give back no
        end
        set nlt_len to length(nlt_text)
        if nlt_len is 0 then
            give back no
        end
        set nlt_i to 0
        set nlt_first to text.slice(nlt_text, 0, 1)
        if nlt_first is "+" or nlt_first is "-" then
            set nlt_i to 1
        end
        set nlt_digits to 0
        set nlt_scanning to yes
        while nlt_i < nlt_len and nlt_scanning is yes
            if is_digit_char(text.slice(nlt_text, nlt_i, 1)) then
                set nlt_digits to nlt_digits + 1
                set nlt_i to nlt_i + 1
            else
                set nlt_scanning to no
            end
        end
        if nlt_i < nlt_len then
            if text.slice(nlt_text, nlt_i, 1) is "." then
                set nlt_i to nlt_i + 1
                set nlt_scanning to yes
                while nlt_i < nlt_len and nlt_scanning is yes
                    if is_digit_char(text.slice(nlt_text, nlt_i, 1)) then
                        set nlt_digits to nlt_digits + 1
                        set nlt_i to nlt_i + 1
                    else
                        set nlt_scanning to no
                    end
                end
            end
        end
        if nlt_digits is 0 then
            give back no
        end
        if nlt_i < nlt_len then
            set nlt_exp to text.slice(nlt_text, nlt_i, 1)
            if nlt_exp is not "e" and nlt_exp is not "E" then
                give back no
            end
            set nlt_i to nlt_i + 1
            if nlt_i < nlt_len then
                set nlt_sign to text.slice(nlt_text, nlt_i, 1)
                if nlt_sign is "+" or nlt_sign is "-" then
                    set nlt_i to nlt_i + 1
                end
            end
            set nlt_exp_digits to 0
            set nlt_scanning to yes
            while nlt_i < nlt_len and nlt_scanning is yes
                if is_digit_char(text.slice(nlt_text, nlt_i, 1)) then
                    set nlt_exp_digits to nlt_exp_digits + 1
                    set nlt_i to nlt_i + 1
                else
                    set nlt_scanning to no
                end
            end
            if nlt_exp_digits is 0 then
                give back no
            end
        end
        give back nlt_i is nlt_len
    end

    to numeric_text_over_safe_limit(nts_text)
        // Enforce exact IEEE-754 integer safety on every numeric coercion,
        // including decimal and exponent spellings that parse outside the
        // exact integer range (for example 9007199254740993.0 or 9e15-ish).
        if is_text(nts_text) is no then
            give back no
        end
        if integer_text_over_safe_limit(nts_text) is yes then
            give back yes
        end
        set nts_parsed to 0
        try
            set nts_parsed to to_number(nts_text)
        catch nts_error
            // A well-formed numeric literal that overflows the core number
            // range (for example 1e309) must be rejected rather than being
            // mistaken for non-numeric text after to_number throws.
            if is_numeric_literal_text(trim(nts_text)) then
                give back yes
            end
            give back no
        end
        if is_finite_number(nts_parsed) is no then
            give back yes
        end
        if nts_parsed > MAX_SAFE_INTEGER or nts_parsed < -MAX_SAFE_INTEGER then
            give back yes
        end
        give back no
    end

    to read_number(v11_src, v11_index)
        set v11_start to v11_index
        set v11_seen_dot to no
        set v11_seen_exp to no
        set v11_done to no
        while v11_index < length(v11_src) and v11_done is no
            set v11_ch to text.slice(v11_src, v11_index, 1)
            if is_digit_char(v11_ch) then
                set v11_index to v11_index + 1
            else if v11_ch is "." and v11_seen_dot is no and v11_seen_exp is no then
                set v11_seen_dot to yes
                set v11_index to v11_index + 1
            else if (v11_ch is "e" or v11_ch is "E") and v11_seen_exp is no and v11_index > v11_start then
                set v11_probe to v11_index + 1
                if v11_probe < length(v11_src) then
                    set v11_probe_ch to text.slice(v11_src, v11_probe, 1)
                    if v11_probe_ch is "+" or v11_probe_ch is "-" then
                        set v11_probe to v11_probe + 1
                    end
                end
                set v11_exp_ok to no
                if v11_probe < length(v11_src) then
                    if is_digit_char(text.slice(v11_src, v11_probe, 1)) then
                        set v11_exp_ok to yes
                    end
                end
                if v11_exp_ok is yes then
                    set v11_seen_exp to yes
                    set v11_index to v11_index + 1
                    if v11_index < length(v11_src) then
                        set v11_sign to text.slice(v11_src, v11_index, 1)
                        if v11_sign is "+" or v11_sign is "-" then
                            set v11_index to v11_index + 1
                        end
                    end
                else
                    set v11_done to yes
                end
            else
                set v11_done to yes
            end
        end
        set v11_raw to text.slice(v11_src, v11_start, v11_index - v11_start)
        set v11_number to 0
        try
            set v11_number to to_number(v11_raw)
        catch error
            give back {token: {type: "number", value: ERROR_NUM, text: v11_raw}, next: v11_index}
        end
        if is_finite_number(v11_number) is no then
            give back {token: {type: "number", value: ERROR_NUM, text: v11_raw}, next: v11_index}
        end
        if numeric_text_over_safe_limit(v11_raw) is yes then
            give back {token: {type: "number", value: ERROR_NUM, text: v11_raw}, next: v11_index}
        end
        give back {token: {type: "number", value: v11_number, text: v11_raw}, next: v11_index}
    end

    to read_string_budgeted(v12_src, v12_index, v12_budget)
        set v12_position to v12_index + 1
        set v12_chunks to collections.deque()
        set v12_done to no
        set v12_closed to no
        set v12_limited to no
        while v12_position < length(v12_src) and v12_done is no and v12_limited is no
            set v12_charge to work_budget_charge(v12_budget, 1)
            if v12_charge.ok is no then
                set v12_limited to yes
            else
                set v12_budget to v12_charge.budget
                set v12_ch to text.slice(v12_src, v12_position, 1)
                if v12_ch is "\\" then
                    if v12_position + 1 < length(v12_src) then
                        set v12_nxt to text.slice(v12_src, v12_position + 1, 1)
                        if v12_nxt is "n" then
                            set v12_chunks to list_deque_push(v12_chunks, "\n")
                        else if v12_nxt is "t" then
                            set v12_chunks to list_deque_push(v12_chunks, "\t")
                        else if v12_nxt is "\"" then
                            set v12_chunks to list_deque_push(v12_chunks, "\"")
                        else if v12_nxt is "\\" then
                            set v12_chunks to list_deque_push(v12_chunks, "\\")
                        else
                            set v12_chunks to list_deque_push(v12_chunks, v12_nxt)
                        end
                        set v12_position to v12_position + 2
                    else
                        set v12_chunks to list_deque_push(v12_chunks, v12_ch)
                        set v12_position to v12_position + 1
                    end
                else if v12_ch is "\"" then
                    set v12_is_escaped_quote to no
                    if v12_position + 1 < length(v12_src) then
                        if text.slice(v12_src, v12_position + 1, 1) is "\"" then
                            set v12_is_escaped_quote to yes
                        end
                    end
                    if v12_is_escaped_quote is yes then
                        set v12_chunks to list_deque_push(v12_chunks, "\"")
                        set v12_position to v12_position + 2
                    else
                        set v12_done to yes
                        set v12_closed to yes
                        set v12_position to v12_position + 1
                    end
                else
                    set v12_chunks to list_deque_push(v12_chunks, v12_ch)
                    set v12_position to v12_position + 1
                end
            end
        end
        if v12_limited is yes then
            give back {token: {type: "text", value: ""}, next: v12_position, closed: no, budget: v12_budget, limited: yes}
        end
        give back {token: {type: "text", value: text.join(list_deque_to_list(v12_chunks), "")}, next: v12_position, closed: v12_closed, budget: v12_budget, limited: no}
    end

    to read_string(v12a_src, v12a_index)
        set v12a_result to read_string_budgeted(v12a_src, v12a_index, work_budget_new())
        give back {token: v12a_result.token, next: v12a_result.next, closed: v12a_result.closed}
    end

    to read_identifier(v13_src, v13_index)
        set v13_start to v13_index
        set v13_position to v13_index
        set v13_done to no
        while v13_position < length(v13_src) and v13_done is no
            set v13_ch to text.slice(v13_src, v13_position, 1)
            if is_ident_char(v13_ch) then
                set v13_position to v13_position + 1
            else
                set v13_done to yes
            end
        end
        give back {token: text.slice(v13_src, v13_start, v13_position - v13_start), next: v13_position}
    end

    to append_unique(v14_values, v14_value)
        if v14_value is in v14_values then
            give back v14_values
        end
        give back push(v14_values, v14_value)
    end

    // ---- Formula tokenizer and parser -----------------------------------
    to formula_body(v15_value)
        set v15_clean to trim(to_text(v15_value))
        if length(v15_clean) > 0 then
            if text.slice(v15_clean, 0, 1) is "=" then
                give back text.slice(v15_clean, 1, length(v15_clean) - 1)
            end
        end
        give back v15_clean
    end

    to is_formula_input(v16_value)
        if is_text(v16_value) is no then
            give back no
        end
        set v16_clean to trim(v16_value)
        if length(v16_clean) is 0 then
            give back no
        end
        give back text.slice(v16_clean, 0, 1) is "="
    end

    to operator_precedence(v17_operator)
        if v17_operator is "u-" or v17_operator is "u+" then
            give back 70
        end
        if v17_operator is "^" then
            give back 60
        end
        if v17_operator is "*" or v17_operator is "/" or v17_operator is "%" then
            give back 50
        end
        if v17_operator is "+" or v17_operator is "-" then
            give back 40
        end
        if v17_operator is "&" then
            give back 30
        end
        if v17_operator is "=" or v17_operator is "==" or v17_operator is "<>" or v17_operator is "!=" then
            give back 20
        end
        if v17_operator is "<" or v17_operator is ">" or v17_operator is "<=" or v17_operator is ">=" then
            give back 20
        end
        give back 0
    end

    to operator_right_associative(v18_operator)
        if v18_operator is "^" or v18_operator is "u-" or v18_operator is "u+" then
            give back yes
        end
        give back no
    end

    to tokenize_formula_budgeted(v19_value, v19_budget)
        set v19_src to formula_body(v19_value)
        if length(v19_src) > MAX_FORMULA_LENGTH then
            give back {ok: no, tokens: [], message: "Formula is too long.", budget: v19_budget, limited: no}
        end
        set v19_tokens to collections.deque()
        set v19_index to 0
        set v19_expect_operand to yes
        set v19_limited to no
        while v19_index < length(v19_src) and v19_limited is no
            set v19_charge to work_budget_charge(v19_budget, 1)
            if v19_charge.ok is no then
                set v19_limited to yes
            else
                set v19_budget to v19_charge.budget
                set v19_step_start to v19_index
                set v19_ch to text.slice(v19_src, v19_index, 1)
                if v19_ch is " " or v19_ch is "\t" or v19_ch is "\n" or v19_ch is "\r" then
                    set v19_index to v19_index + 1
                else if is_digit_char(v19_ch) then
                    set v19_read to read_number(v19_src, v19_index)
                    set v19_tokens to list_deque_push(v19_tokens, v19_read.token)
                    set v19_index to v19_read.next
                    set v19_expect_operand to no
                else if v19_ch is "." then
                    set v19_is_decimal to no
                    if v19_index + 1 < length(v19_src) then
                        if is_digit_char(text.slice(v19_src, v19_index + 1, 1)) then
                            set v19_is_decimal to yes
                        end
                    end
                    if v19_is_decimal is yes then
                        set v19_read to read_number(v19_src, v19_index)
                        set v19_tokens to list_deque_push(v19_tokens, v19_read.token)
                        set v19_index to v19_read.next
                        set v19_expect_operand to no
                    else
                        give back {ok: no, tokens: [], message: "Unexpected character: .", budget: v19_budget, limited: no}
                    end
                else if v19_ch is "\"" then
                    set v19_read to read_string_budgeted(v19_src, v19_index, v19_budget)
                    set v19_budget to v19_read.budget
                    if v19_read.limited is yes then
                        set v19_limited to yes
                    else if v19_read.closed is no then
                        give back {ok: no, tokens: [], message: "Unterminated string literal.", budget: v19_budget, limited: no}
                    else
                        set v19_tokens to list_deque_push(v19_tokens, v19_read.token)
                        set v19_index to v19_read.next
                        set v19_expect_operand to no
                    end
                else if is_ident_start_char(v19_ch) then
                    set v19_read to read_identifier(v19_src, v19_index)
                    set v19_word to v19_read.token
                    set v19_index to v19_read.next
                    if is_reference(v19_word) then
                        set v19_after to skip_spaces(v19_src, v19_index)
                        set v19_range_done to no
                        if v19_after < length(v19_src) then
                            if text.slice(v19_src, v19_after, 1) is ":" then
                                set v19_next_start to skip_spaces(v19_src, v19_after + 1)
                                if v19_next_start < length(v19_src) then
                                    if is_ident_start_char(text.slice(v19_src, v19_next_start, 1)) then
                                        set v19_second to read_identifier(v19_src, v19_next_start)
                                        if is_reference(v19_second.token) then
                                            set v19_tokens to list_deque_push(v19_tokens, {type: "range", start: normalize_reference(v19_word), finish: normalize_reference(v19_second.token)})
                                            set v19_index to v19_second.next
                                            set v19_range_done to yes
                                        end
                                    end
                                end
                            end
                        end
                        if v19_range_done is no then
                            set v19_tokens to list_deque_push(v19_tokens, {type: "ref", value: normalize_reference(v19_word)})
                        end
                        set v19_expect_operand to no
                    else if uppercase(v19_word) is "TRUE" then
                        set v19_tokens to list_deque_push(v19_tokens, {type: "bool", value: yes})
                        set v19_expect_operand to no
                    else if uppercase(v19_word) is "FALSE" then
                        set v19_tokens to list_deque_push(v19_tokens, {type: "bool", value: no})
                        set v19_expect_operand to no
                    else
                        set v19_tokens to list_deque_push(v19_tokens, {type: "name", value: uppercase(v19_word)})
                        set v19_expect_operand to no
                    end
                else
                    set v19_operator to v19_ch
                    if v19_index + 1 < length(v19_src) then
                        set v19_pair to text.slice(v19_src, v19_index, 2)
                        if v19_pair is "<=" or v19_pair is ">=" or v19_pair is "<>" or v19_pair is "!=" or v19_pair is "==" then
                            set v19_operator to v19_pair
                            set v19_index to v19_index + 1
                        end
                    end
                    if v19_operator is "(" then
                        set v19_tokens to list_deque_push(v19_tokens, {type: "lparen"})
                        set v19_expect_operand to yes
                    else if v19_operator is ")" then
                        set v19_tokens to list_deque_push(v19_tokens, {type: "rparen"})
                        set v19_expect_operand to no
                    else if v19_operator is "," then
                        set v19_tokens to list_deque_push(v19_tokens, {type: "comma"})
                        set v19_expect_operand to yes
                    else if v19_operator is "+" or v19_operator is "-" then
                        if v19_expect_operand is yes then
                            set v19_operator to "u" + v19_operator
                        end
                        set v19_tokens to list_deque_push(v19_tokens, {type: "op", value: v19_operator})
                        set v19_expect_operand to yes
                    else if v19_operator is "*" or v19_operator is "/" or v19_operator is "^" or v19_operator is "%" or v19_operator is "&" then
                        set v19_tokens to list_deque_push(v19_tokens, {type: "op", value: v19_operator})
                        set v19_expect_operand to yes
                    else if v19_operator is "=" or v19_operator is "<" or v19_operator is ">" or v19_operator is "<=" or v19_operator is ">=" or v19_operator is "<>" or v19_operator is "!=" or v19_operator is "==" then
                        set v19_tokens to list_deque_push(v19_tokens, {type: "op", value: v19_operator})
                        set v19_expect_operand to yes
                    else
                        give back {ok: no, tokens: [], message: "Unexpected character: " + v19_operator, budget: v19_budget, limited: no}
                    end
                    set v19_index to v19_index + 1
                end
                if v19_limited is no then
                    set v19_consumed to v19_index - v19_step_start
                    if v19_consumed > 0 then
                        set v19_span_charge to work_budget_charge(v19_budget, v19_consumed)
                        if v19_span_charge.ok is no then
                            set v19_limited to yes
                        else
                            set v19_budget to v19_span_charge.budget
                        end
                    end
                end
            end
        end
        if v19_limited is yes then
            give back {ok: no, tokens: [], message: "Formula work budget exceeded.", budget: v19_budget, limited: yes}
        end
        give back {ok: yes, tokens: list_deque_to_list(v19_tokens), message: "", budget: v19_budget, limited: no}
    end

    to tokenize_formula(v19a_value)
        set v19a_result to tokenize_formula_budgeted(v19a_value, work_budget_new())
        give back {ok: v19a_result.ok, tokens: v19a_result.tokens, message: v19a_result.message}
    end

    to drop_last(v20_values)
        set v20_out to []
        set v20_i to 0
        while v20_i < length(v20_values) - 1
            set v20_out to push(v20_out, v20_values[v20_i])
            set v20_i to v20_i + 1
        end
        give back v20_out
    end

    to mark_top_frame_content(v100_frames)
        if length(v100_frames) is 0 then
            give back v100_frames
        end
        set v100_frame to v100_frames[length(v100_frames) - 1]
        if v100_frame.has_content is yes then
            give back v100_frames
        end
        set v100_frame.has_content to yes
        give back push(drop_last(v100_frames), v100_frame)
    end

    to mark_top_frame_value(v100a_frames)
        if length(v100a_frames) is 0 then
            give back v100a_frames
        end
        set v100a_frame to v100a_frames[length(v100a_frames) - 1]
        set v100a_frame.has_content to yes
        set v100a_frame.has_value to yes
        give back push(drop_last(v100a_frames), v100a_frame)
    end

    to drop_first(v21_values)
        set v21_out to []
        set v21_i to 1
        while v21_i < length(v21_values)
            set v21_out to push(v21_out, v21_values[v21_i])
            set v21_i to v21_i + 1
        end
        give back v21_out
    end

    to drop_last_n(v22_values, v22_count)
        set v22_take to 0
        if is_number(v22_count) then
            if is_finite_number(v22_count) then
                if v22_count > 0 then
                    set v22_take to math.floor(v22_count)
                end
            end
        end
        set v22_out to []
        set v22_limit to length(v22_values) - v22_take
        set v22_i to 0
        while v22_i < v22_limit
            set v22_out to push(v22_out, v22_values[v22_i])
            set v22_i to v22_i + 1
        end
        give back v22_out
    end

    to shunting_yard_budgeted(v23_tokens, v23_budget)
        set v23_output to collections.deque()
        set v23_operators to collections.deque()
        set v23_frames to collections.deque()
        // Validate operand structure while building RPN. Each frame tracks how
        // many unconsumed values are available inside that frame so operators
        // and unary signs can never reach across a function/parenthesis
        // boundary and consume an outer operand. Deques make push/pop O(1).
        set v23_expect_operand to yes
        set v23_i to 0
        set v23_limited to no
        while v23_i < length(v23_tokens) and v23_limited is no
            set v23_charge to work_budget_charge(v23_budget, 1)
            if v23_charge.ok is no then
                set v23_limited to yes
            else
                set v23_budget to v23_charge.budget
                set v23_token to v23_tokens[v23_i]
                if v23_token.type is "number" or v23_token.type is "text" or v23_token.type is "bool" or v23_token.type is "ref" or v23_token.type is "range" then
                    if v23_expect_operand is no then
                        // Adjacent operands are historically kept as an evaluable
                        // #VALUE! error rather than a parse failure (e.g. "=1 2"),
                        // but they still count as separate values below.
                    end
                    set v23_output to list_deque_push(v23_output, v23_token)
                    if length(v23_frames) is 0 then
                        set v23_frames to collections.push_right(v23_frames, {kind: "root"})
                    end
                    set v23_fpop to collections.pop_right(v23_frames)
                    set v23_frame to v23_fpop.value
                    set v23_frame.has_content to yes
                    set v23_frame.has_value to yes
                    set v23_frames to collections.push_right(v23_fpop.deque, v23_frame)
                    set v23_expect_operand to no
                else if v23_token.type is "name" then
                    if v23_i + 1 < length(v23_tokens) then
                        if v23_tokens[v23_i + 1].type is "lparen" then
                            set v23_operators to collections.push_right(v23_operators, {type: "funcmarker", name: v23_token.value})
                            set v23_expect_operand to yes
                        else
                            set v23_output to list_deque_push(v23_output, {type: "error", value: ERROR_NAME})
                            if length(v23_frames) is 0 then
                                set v23_frames to collections.push_right(v23_frames, {kind: "root"})
                            end
                            set v23_fpop to collections.pop_right(v23_frames)
                            set v23_frame to v23_fpop.value
                            set v23_frame.has_content to yes
                            set v23_frame.has_value to yes
                            set v23_frames to collections.push_right(v23_fpop.deque, v23_frame)
                            set v23_expect_operand to no
                        end
                    else
                        set v23_output to list_deque_push(v23_output, {type: "error", value: ERROR_NAME})
                        if length(v23_frames) is 0 then
                            set v23_frames to collections.push_right(v23_frames, {kind: "root"})
                        end
                        set v23_fpop to collections.pop_right(v23_frames)
                        set v23_frame to v23_fpop.value
                        set v23_frame.has_content to yes
                        set v23_frame.has_value to yes
                        set v23_frames to collections.push_right(v23_fpop.deque, v23_frame)
                        set v23_expect_operand to no
                    end
                else if v23_token.type is "lparen" then
                    set v23_frame_kind to "paren"
                    if length(v23_operators) > 0 then
                        set v23_opeek to collections.pop_right(v23_operators)
                        set v23_operators to collections.push_right(v23_opeek.deque, v23_opeek.value)
                        if v23_opeek.value.type is "funcmarker" then
                            set v23_frame_kind to "func"
                        end
                    end
                    set v23_operators to collections.push_right(v23_operators, {type: "lparen"})
                    set v23_frames to collections.push_right(v23_frames, {kind: v23_frame_kind, commas: 0, has_content: no, has_value: no})
                    set v23_expect_operand to yes
                else if v23_token.type is "rparen" then
                    if length(v23_frames) is 0 then
                        give back {ok: no, rpn: [], message: "Unmatched closing parenthesis.", budget: v23_budget, limited: no}
                    end
                    set v23_fpop to collections.pop_right(v23_frames)
                    set v23_frame to v23_fpop.value
                    set v23_frames to v23_fpop.deque
                    if v23_frame.has_content is yes then
                        if v23_expect_operand is yes then
                            give back {ok: no, rpn: [], message: "Missing operand before closing parenthesis.", budget: v23_budget, limited: no}
                        end
                        if v23_frame.has_value is no then
                            give back {ok: no, rpn: [], message: "Missing operand in expression.", budget: v23_budget, limited: no}
                        end
                    else if v23_frame.commas > 0 then
                        give back {ok: no, rpn: [], message: "Missing operand in function arguments.", budget: v23_budget, limited: no}
                    end
                    set v23_found to no
                    while length(v23_operators) > 0 and v23_found is no and v23_limited is no
                        set v23_pcharge to work_budget_charge(v23_budget, 1)
                        if v23_pcharge.ok is no then
                            set v23_limited to yes
                        else
                            set v23_budget to v23_pcharge.budget
                            set v23_opop to collections.pop_right(v23_operators)
                            set v23_top to v23_opop.value
                            set v23_operators to v23_opop.deque
                            if v23_top.type is "lparen" then
                                set v23_found to yes
                            else if v23_top.type is "funcmarker" then
                                give back {ok: no, rpn: [], message: "Unexpected function marker.", budget: v23_budget, limited: no}
                            else
                                set v23_output to list_deque_push(v23_output, v23_top)
                            end
                        end
                    end
                    if v23_limited is yes then
                        give back {ok: no, rpn: [], message: "Formula work budget exceeded.", budget: v23_budget, limited: yes}
                    end
                    if v23_found is no then
                        give back {ok: no, rpn: [], message: "Unmatched closing parenthesis.", budget: v23_budget, limited: no}
                    end
                    set v23_arity to 0
                    if v23_frame.has_content is yes then
                        set v23_arity to v23_frame.commas + 1
                    end
                    if v23_frame.kind is "func" then
                        if length(v23_operators) > 0 then
                            set v23_mop to collections.pop_right(v23_operators)
                            set v23_marker to v23_mop.value
                            set v23_operators to v23_mop.deque
                            if v23_marker.type is "funcmarker" then
                                set v23_output to list_deque_push(v23_output, {type: "func", name: v23_marker.name, arity: v23_arity})
                            else
                                give back {ok: no, rpn: [], message: "Missing function name.", budget: v23_budget, limited: no}
                            end
                        else
                            give back {ok: no, rpn: [], message: "Missing function name.", budget: v23_budget, limited: no}
                        end
                    end
                    if length(v23_frames) is 0 then
                        set v23_frames to collections.push_right(v23_frames, {kind: "root"})
                    end
                    set v23_fpop2 to collections.pop_right(v23_frames)
                    set v23_frame2 to v23_fpop2.value
                    set v23_frame2.has_content to yes
                    set v23_frame2.has_value to yes
                    set v23_frames to collections.push_right(v23_fpop2.deque, v23_frame2)
                    set v23_expect_operand to no
                else if v23_token.type is "comma" then
                    if v23_expect_operand is yes then
                        give back {ok: no, rpn: [], message: "Missing operand before comma.", budget: v23_budget, limited: no}
                    end
                    if length(v23_frames) is 0 then
                        give back {ok: no, rpn: [], message: "Unexpected comma.", budget: v23_budget, limited: no}
                    end
                    set v23_fpop to collections.pop_right(v23_frames)
                    set v23_frame to v23_fpop.value
                    if v23_frame.kind is not "func" then
                        give back {ok: no, rpn: [], message: "Unexpected comma.", budget: v23_budget, limited: no}
                    end
                    if v23_frame.has_value is no then
                        give back {ok: no, rpn: [], message: "Missing function argument.", budget: v23_budget, limited: no}
                    end
                    set v23_found to no
                    while length(v23_operators) > 0 and v23_found is no and v23_limited is no
                        set v23_pcharge to work_budget_charge(v23_budget, 1)
                        if v23_pcharge.ok is no then
                            set v23_limited to yes
                        else
                            set v23_budget to v23_pcharge.budget
                            set v23_opop to collections.pop_right(v23_operators)
                            set v23_top to v23_opop.value
                            if v23_top.type is "lparen" then
                                set v23_found to yes
                                set v23_operators to collections.push_right(v23_opop.deque, v23_top)
                            else if v23_top.type is "funcmarker" then
                                give back {ok: no, rpn: [], message: "Unexpected comma.", budget: v23_budget, limited: no}
                            else
                                set v23_operators to v23_opop.deque
                                set v23_output to list_deque_push(v23_output, v23_top)
                            end
                        end
                    end
                    if v23_limited is yes then
                        give back {ok: no, rpn: [], message: "Formula work budget exceeded.", budget: v23_budget, limited: yes}
                    end
                    if v23_found is no then
                        give back {ok: no, rpn: [], message: "Unexpected comma.", budget: v23_budget, limited: no}
                    end
                    set v23_frame.commas to v23_frame.commas + 1
                    set v23_frame.has_content to yes
                    set v23_frame.has_value to no
                    set v23_frames to collections.push_right(v23_fpop.deque, v23_frame)
                    set v23_expect_operand to yes
                else if v23_token.type is "op" then
                    set v23_is_unary to no
                    if v23_token.value is "u-" or v23_token.value is "u+" then
                        set v23_is_unary to yes
                    end
                    if v23_is_unary is no then
                        if v23_expect_operand is yes then
                            give back {ok: no, rpn: [], message: "Missing operand before operator.", budget: v23_budget, limited: no}
                        end
                    end
                    if length(v23_frames) > 0 then
                        set v23_fpop to collections.pop_right(v23_frames)
                        set v23_frame to v23_fpop.value
                        set v23_frame.has_content to yes
                        set v23_frames to collections.push_right(v23_fpop.deque, v23_frame)
                    end
                    set v23_precedence to operator_precedence(v23_token.value)
                    set v23_right_assoc to operator_right_associative(v23_token.value)
                    set v23_done to no
                    while length(v23_operators) > 0 and v23_done is no and v23_limited is no
                        set v23_pcharge to work_budget_charge(v23_budget, 1)
                        if v23_pcharge.ok is no then
                            set v23_limited to yes
                        else
                            set v23_budget to v23_pcharge.budget
                            set v23_opop to collections.pop_right(v23_operators)
                            set v23_top to v23_opop.value
                            set v23_rest to v23_opop.deque
                            if v23_top.type is "op" then
                                set v23_top_precedence to operator_precedence(v23_top.value)
                                if v23_top_precedence > v23_precedence then
                                    set v23_output to list_deque_push(v23_output, v23_top)
                                    set v23_operators to v23_rest
                                else if v23_top_precedence is v23_precedence and v23_right_assoc is no then
                                    set v23_output to list_deque_push(v23_output, v23_top)
                                    set v23_operators to v23_rest
                                else
                                    set v23_done to yes
                                    set v23_operators to collections.push_right(v23_rest, v23_top)
                                end
                            else
                                set v23_done to yes
                                set v23_operators to collections.push_right(v23_rest, v23_top)
                            end
                        end
                    end
                    if v23_limited is yes then
                        give back {ok: no, rpn: [], message: "Formula work budget exceeded.", budget: v23_budget, limited: yes}
                    end
                    set v23_operators to collections.push_right(v23_operators, v23_token)
                    set v23_expect_operand to yes
                else if v23_token.type is "error" then
                    set v23_output to list_deque_push(v23_output, v23_token)
                    if length(v23_frames) is 0 then
                        set v23_frames to collections.push_right(v23_frames, {kind: "root"})
                    end
                    set v23_fpop to collections.pop_right(v23_frames)
                    set v23_frame to v23_fpop.value
                    set v23_frame.has_content to yes
                    set v23_frame.has_value to yes
                    set v23_frames to collections.push_right(v23_fpop.deque, v23_frame)
                    set v23_expect_operand to no
                else
                    give back {ok: no, rpn: [], message: "Unknown token.", budget: v23_budget, limited: no}
                end
            end
            set v23_i to v23_i + 1
        end
        if v23_limited is yes then
            give back {ok: no, rpn: [], message: "Formula work budget exceeded.", budget: v23_budget, limited: yes}
        end
        if v23_expect_operand is yes then
            if length(v23_operators) > 0 then
                set v23_pending_peek to collections.pop_right(v23_operators)
                set v23_pending_top to v23_pending_peek.value
                if v23_pending_top.type is "lparen" then
                    give back {ok: no, rpn: [], message: "Unmatched opening parenthesis.", budget: v23_budget, limited: no}
                end
                if v23_pending_top.type is "funcmarker" then
                    give back {ok: no, rpn: [], message: "Function name without arguments.", budget: v23_budget, limited: no}
                end
            end
            give back {ok: no, rpn: [], message: "Missing operand at end of formula.", budget: v23_budget, limited: no}
        end
        while length(v23_operators) > 0 and v23_limited is no
            set v23_dcharge to work_budget_charge(v23_budget, 1)
            if v23_dcharge.ok is no then
                set v23_limited to yes
            else
                set v23_budget to v23_dcharge.budget
                set v23_dop to collections.pop_right(v23_operators)
                set v23_top to v23_dop.value
                set v23_operators to v23_dop.deque
                if v23_top.type is "lparen" then
                    give back {ok: no, rpn: [], message: "Unmatched opening parenthesis.", budget: v23_budget, limited: no}
                else if v23_top.type is "funcmarker" then
                    give back {ok: no, rpn: [], message: "Function name without arguments.", budget: v23_budget, limited: no}
                else
                    set v23_output to list_deque_push(v23_output, v23_top)
                end
            end
        end
        if v23_limited is yes then
            give back {ok: no, rpn: [], message: "Formula work budget exceeded.", budget: v23_budget, limited: yes}
        end
        // Validate stack arity of every operator/function in the emitted RPN.
        // Extra top-level values remain allowed so legacy "=1 2" still parses
        // and evaluates to #VALUE!, while missing operands are rejected now.
        set v23_output_list to list_deque_to_list(v23_output)
        set v23_stack to 0
        for each v23_out_token in v23_output_list
            set v23_vcharge to work_budget_charge(v23_budget, 1)
            if v23_vcharge.ok is no then
                give back {ok: no, rpn: [], message: "Formula work budget exceeded.", budget: v23_budget, limited: yes}
            end
            set v23_budget to v23_vcharge.budget
            if v23_out_token.type is "number" or v23_out_token.type is "text" or v23_out_token.type is "bool" or v23_out_token.type is "ref" or v23_out_token.type is "range" or v23_out_token.type is "error" then
                set v23_stack to v23_stack + 1
            else if v23_out_token.type is "op" then
                if v23_out_token.value is "u-" or v23_out_token.value is "u+" then
                    if v23_stack < 1 then
                        give back {ok: no, rpn: [], message: "Missing operand for unary operator.", budget: v23_budget, limited: no}
                    end
                else
                    if v23_stack < 2 then
                        give back {ok: no, rpn: [], message: "Missing operand for operator.", budget: v23_budget, limited: no}
                    end
                    set v23_stack to v23_stack - 1
                end
            else if v23_out_token.type is "func" then
                if v23_stack < v23_out_token.arity then
                    give back {ok: no, rpn: [], message: "Missing operand for function.", budget: v23_budget, limited: no}
                end
                set v23_stack to v23_stack - v23_out_token.arity + 1
            end
        end
        give back {ok: yes, rpn: v23_output_list, message: "", budget: v23_budget, limited: no}
    end

    to shunting_yard(v23a_tokens)
        set v23a_result to shunting_yard_budgeted(v23a_tokens, work_budget_new())
        give back {ok: v23a_result.ok, rpn: v23a_result.rpn, message: v23a_result.message}
    end

    to collect_dependencies(v24_rpn)
        set v24_refs to collections.deque()
        set v24_seen to collections.defaultdict(no)
        set v24_ranges to collections.deque()
        for each v24_token in v24_rpn
            if v24_token.type is "ref" then
                if collections.get(v24_seen, v24_token.value).value is no then
                    set v24_seen to collections.put(v24_seen, v24_token.value, yes)
                    set v24_refs to list_deque_push(v24_refs, v24_token.value)
                end
            else if v24_token.type is "range" then
                set v24_ranges to list_deque_push(v24_ranges, v24_token)
            end
        end
        give back {refs: list_deque_to_list(v24_refs), ranges: list_deque_to_list(v24_ranges)}
    end

    to parse_formula_budgeted(v25_value, v25_budget)
        set v25_tokenized to tokenize_formula_budgeted(v25_value, v25_budget)
        set v25_budget to v25_tokenized.budget
        if v25_tokenized.limited is yes then
            give back {ok: no, rpn: [], refs: [], ranges: [], message: v25_tokenized.message, budget: v25_budget, limited: yes}
        end
        if v25_tokenized.ok is no then
            give back {ok: no, rpn: [], refs: [], ranges: [], message: v25_tokenized.message, budget: v25_budget, limited: no}
        end
        set v25_parsed to shunting_yard_budgeted(v25_tokenized.tokens, v25_budget)
        set v25_budget to v25_parsed.budget
        if v25_parsed.limited is yes then
            give back {ok: no, rpn: [], refs: [], ranges: [], message: v25_parsed.message, budget: v25_budget, limited: yes}
        end
        if v25_parsed.ok is no then
            give back {ok: no, rpn: [], refs: [], ranges: [], message: v25_parsed.message, budget: v25_budget, limited: no}
        end
        set v25_dep_charge to work_budget_charge(v25_budget, length(v25_parsed.rpn))
        if v25_dep_charge.ok is no then
            give back {ok: no, rpn: [], refs: [], ranges: [], message: "Formula work budget exceeded.", budget: v25_dep_charge.budget, limited: yes}
        end
        set v25_budget to v25_dep_charge.budget
        set v25_deps to collect_dependencies(v25_parsed.rpn)
        give back {ok: yes, rpn: v25_parsed.rpn, refs: v25_deps.refs, ranges: v25_deps.ranges, message: "", budget: v25_budget, limited: no}
    end

    to parse_formula(v25a_value)
        set v25a_result to parse_formula_budgeted(v25a_value, work_budget_new())
        give back {ok: v25a_result.ok, rpn: v25a_result.rpn, refs: v25a_result.refs, ranges: v25a_result.ranges, message: v25a_result.message}
    end

    // ---- Value coercion and formatting ----------------------------------
    to is_error_value(v26_value)
        if is_text(v26_value) is no then
            give back no
        end
        if v26_value is ERROR_DIV_ZERO or v26_value is ERROR_VALUE or v26_value is ERROR_REF then
            give back yes
        end
        if v26_value is ERROR_NAME or v26_value is ERROR_NUM or v26_value is ERROR_CYCLE or v26_value is ERROR_PARSE then
            give back yes
        end
        give back no
    end

    to number_or_nothing(v27_value)
        if is_number(v27_value) then
            if is_finite_number(v27_value) is no then
                give back nothing
            end
            give back v27_value
        end
        if is_text(v27_value) is no then
            give back nothing
        end
        set v27_clean to trim(v27_value)
        if v27_clean is "" then
            give back nothing
        end
        if numeric_text_over_safe_limit(v27_clean) is yes then
            give back nothing
        end
        set v27_result to nothing
        try
            set v27_result to to_number(v27_clean)
        catch v27_error
            set v27_result to nothing
        end
        if v27_result is not nothing and is_finite_number(v27_result) is no then
            give back nothing
        end
        give back v27_result
    end

    to coerce_number(v28_value)
        if is_error_value(v28_value) then
            give back {ok: no, value: 0, error: v28_value}
        end
        if v28_value is nothing then
            give back {ok: yes, value: 0, error: ""}
        end
        if is_number(v28_value) then
            if is_finite_number(v28_value) is no then
                give back {ok: no, value: 0, error: ERROR_NUM}
            end
            give back {ok: yes, value: v28_value, error: ""}
        end
        if v28_value is yes then
            give back {ok: yes, value: 1, error: ""}
        end
        if v28_value is no then
            give back {ok: yes, value: 0, error: ""}
        end
        set v28_number to number_or_nothing(v28_value)
        if v28_number is not nothing then
            give back {ok: yes, value: v28_number, error: ""}
        end
        give back {ok: no, value: 0, error: ERROR_VALUE}
    end

    to format_number(v30_value)
        if is_finite_number(v30_value) is no then
            give back ERROR_NUM
        end
        if floor(v30_value) is v30_value then
            give back to_text(floor(v30_value))
        end
        if v30_value is 0 then
            give back "0"
        end
        give back to_text(v30_value)
    end

    to format_value(v31_value)
        if v31_value is nothing then
            give back ""
        end
        if v31_value is yes then
            give back "TRUE"
        end
        if v31_value is no then
            give back "FALSE"
        end
        if is_list(v31_value) then
            give back ""
        end
        if is_number(v31_value) then
            give back format_number(v31_value)
        end
        give back to_text(v31_value)
    end

    to text_argument(v29_value)
        if is_error_value(v29_value) then
            give back {ok: no, value: "", error: v29_value}
        end
        if v29_value is nothing then
            give back {ok: yes, value: "", error: ""}
        end
        if is_text(v29_value) then
            give back {ok: yes, value: v29_value, error: ""}
        end
        give back {ok: yes, value: format_value(v29_value), error: ""}
    end

    to truthy(v32_value)
        if is_error_value(v32_value) then
            give back no
        end
        if v32_value is nothing then
            give back no
        end
        if v32_value is yes then
            give back yes
        end
        if v32_value is no then
            give back no
        end
        if is_number(v32_value) then
            give back v32_value is not 0
        end
        if is_text(v32_value) then
            set v32_clean to trim(v32_value)
            if v32_clean is "" then
                give back no
            end
            if lowercase(v32_clean) is "false" then
                give back no
            end
            give back yes
        end
        give back no
    end

    to flatten_values(v33_values)
        set v33_out to []
        for each v33_value in v33_values
            if is_list(v33_value) then
                for each v33_item in v33_value
                    set v33_out to push(v33_out, v33_item)
                end
            else
                set v33_out to push(v33_out, v33_value)
            end
        end
        give back v33_out
    end

    to numeric_values(v34_values)
        set v34_numbers to []
        set v34_flat to flatten_values(v34_values)
        for each v34_value in v34_flat
            if is_error_value(v34_value) then
                give back {ok: no, numbers: [], error: v34_value}
            end
            if is_number(v34_value) then
                if is_finite_number(v34_value) is no then
                    give back {ok: no, numbers: [], error: ERROR_NUM}
                end
                set v34_numbers to push(v34_numbers, v34_value)
            else if is_text(v34_value) then
                set v34_number to number_or_nothing(v34_value)
                if v34_number is not nothing then
                    set v34_numbers to push(v34_numbers, v34_number)
                end
            end
        end
        give back {ok: yes, numbers: v34_numbers, error: ""}
    end

    to sum_numbers(v35_numbers)
        set v35_total to 0
        for each v35_number in v35_numbers
            try
                set v35_total to v35_total + v35_number
            catch error
                give back ERROR_NUM
            end
            if is_finite_number(v35_total) is no then
                give back ERROR_NUM
            end
        end
        give back v35_total
    end

    to min_numbers(v36_numbers)
        if length(v36_numbers) is 0 then
            give back 0
        end
        set v36_result to v36_numbers[0]
        for each v36_number in v36_numbers
            if is_finite_number(v36_number) is no then
                give back ERROR_NUM
            end
            if v36_number < v36_result then
                set v36_result to v36_number
            end
        end
        give back finite_number_or_error(v36_result)
    end

    to max_numbers(v37_numbers)
        if length(v37_numbers) is 0 then
            give back 0
        end
        set v37_result to v37_numbers[0]
        for each v37_number in v37_numbers
            if is_finite_number(v37_number) is no then
                give back ERROR_NUM
            end
            if v37_number > v37_result then
                set v37_result to v37_number
            end
        end
        give back finite_number_or_error(v37_result)
    end

    to product_numbers(v38_numbers)
        if length(v38_numbers) is 0 then
            give back 0
        end
        set v38_result to 1
        for each v38_number in v38_numbers
            try
                set v38_result to v38_result * v38_number
            catch error
                give back ERROR_NUM
            end
            if is_finite_number(v38_result) is no then
                give back ERROR_NUM
            end
        end
        give back v38_result
    end

    to compare_text_values(v39_left, v39_right)
        set v39_a to lowercase(to_text(v39_left))
        set v39_b to lowercase(to_text(v39_right))
        if v39_a is v39_b then
            give back 0
        end
        set v39_pair to sort([v39_a, v39_b])
        if v39_pair[0] is v39_a then
            give back -1
        end
        give back 1
    end

    to compare_values(v40_left, v40_right)
        set v40_left_number to coerce_number(v40_left)
        set v40_right_number to coerce_number(v40_right)
        set v40_use_numeric to no
        if v40_left_number.ok is yes and v40_right_number.ok is yes then
            if is_number(v40_left) or is_number(v40_right) or v40_left is nothing or v40_right is nothing then
                set v40_use_numeric to yes
            else if is_text(v40_left) and is_text(v40_right) then
                if trim(v40_left) is not "" and trim(v40_right) is not "" then
                    set v40_use_numeric to yes
                end
            else
                set v40_use_numeric to yes
            end
        end
        if v40_use_numeric is yes then
            if v40_left_number.value < v40_right_number.value then
                give back -1
            end
            if v40_left_number.value > v40_right_number.value then
                give back 1
            end
            give back 0
        end
        give back compare_text_values(format_value(v40_left), format_value(v40_right))
    end

    to apply_unary_operator(v41_operator, v41_value)
        if is_list(v41_value) then
            give back ERROR_VALUE
        end
        set v41_number to coerce_number(v41_value)
        if v41_number.ok is no then
            give back v41_number.error
        end
        if v41_operator is "u-" then
            set v41_result to 0
            try
                set v41_result to -v41_number.value
            catch error
                give back ERROR_NUM
            end
            give back finite_number_or_error(v41_result)
        end
        give back finite_number_or_error(v41_number.value)
    end

    to formula_text_bounded(ftb_value)
        if is_text(ftb_value) is no then
            give back ftb_value
        end
        if length(bytes.from_text(ftb_value)) > MAX_FORMULA_TEXT_BYTES then
            give back ERROR_NUM
        end
        give back ftb_value
    end

    to apply_binary_operator(v42_operator, v42_left, v42_right)
        if is_list(v42_left) or is_list(v42_right) then
            give back ERROR_VALUE
        end
        if v42_operator is "&" then
            if is_error_value(v42_left) then
                give back v42_left
            end
            if is_error_value(v42_right) then
                give back v42_right
            end
            give back formula_text_bounded(format_value(v42_left) + format_value(v42_right))
        end
        if v42_operator is "=" or v42_operator is "==" then
            if is_error_value(v42_left) then
                give back v42_left
            end
            if is_error_value(v42_right) then
                give back v42_right
            end
            give back compare_values(v42_left, v42_right) is 0
        end
        if v42_operator is "<>" or v42_operator is "!=" then
            if is_error_value(v42_left) then
                give back v42_left
            end
            if is_error_value(v42_right) then
                give back v42_right
            end
            give back compare_values(v42_left, v42_right) is not 0
        end
        if v42_operator is "<" or v42_operator is ">" or v42_operator is "<=" or v42_operator is ">=" then
            if is_error_value(v42_left) then
                give back v42_left
            end
            if is_error_value(v42_right) then
                give back v42_right
            end
            set v42_comparison to compare_values(v42_left, v42_right)
            if v42_operator is "<" then
                give back v42_comparison < 0
            end
            if v42_operator is ">" then
                give back v42_comparison > 0
            end
            if v42_operator is "<=" then
                give back v42_comparison <= 0
            end
            give back v42_comparison >= 0
        end
        set v42_left_number to coerce_number(v42_left)
        if v42_left_number.ok is no then
            give back v42_left_number.error
        end
        set v42_right_number to coerce_number(v42_right)
        if v42_right_number.ok is no then
            give back v42_right_number.error
        end
        set v42_result to 0
        if v42_operator is "+" then
            try
                set v42_result to v42_left_number.value + v42_right_number.value
            catch error
                give back ERROR_NUM
            end
            give back finite_number_or_error(v42_result)
        end
        if v42_operator is "-" then
            try
                set v42_result to v42_left_number.value - v42_right_number.value
            catch error
                give back ERROR_NUM
            end
            give back finite_number_or_error(v42_result)
        end
        if v42_operator is "*" then
            try
                set v42_result to v42_left_number.value * v42_right_number.value
            catch error
                give back ERROR_NUM
            end
            give back finite_number_or_error(v42_result)
        end
        if v42_operator is "/" then
            if v42_right_number.value is 0 then
                give back ERROR_DIV_ZERO
            end
            try
                set v42_result to v42_left_number.value / v42_right_number.value
            catch error
                give back ERROR_NUM
            end
            give back finite_number_or_error(v42_result)
        end
        if v42_operator is "%" then
            if v42_right_number.value is 0 then
                give back ERROR_DIV_ZERO
            end
            try
                set v42_result to v42_left_number.value mod v42_right_number.value
            catch error
                give back ERROR_NUM
            end
            give back finite_number_or_error(v42_result)
        end
        if v42_operator is "^" then
            if v42_left_number.value is 0 and v42_right_number.value < 0 then
                give back ERROR_DIV_ZERO
            end
            try
                set v42_result to math.pow(v42_left_number.value, v42_right_number.value)
            catch error
                give back ERROR_NUM
            end
            give back finite_number_or_error(v42_result)
        end
        give back ERROR_VALUE
    end

    to decimal_round_parse(drp_value)
        // Decompose to_text(n) into exact decimal digits and a decimal-point
        // position so rounding is independent of binary-float scaling.
        set drp_raw to to_text(drp_value)
        if starts_with(drp_raw, "-") then
            set drp_raw to text.slice(drp_raw, 1, length(drp_raw) - 1)
        end
        set drp_exp to 0
        set drp_epos to text.index_of(drp_raw, "e")
        if drp_epos is nothing then
            set drp_epos to text.index_of(drp_raw, "E")
        end
        if drp_epos is not nothing then
            set drp_etext to text.slice(drp_raw, drp_epos + 1, length(drp_raw) - drp_epos - 1)
            try
                set drp_exp to to_number(drp_etext)
            catch drp_exp_error
                set drp_exp to 0
            end
            set drp_raw to text.slice(drp_raw, 0, drp_epos)
        end
        set drp_dot to text.index_of(drp_raw, ".")
        set drp_int to drp_raw
        set drp_frac to ""
        if drp_dot is not nothing then
            set drp_int to text.slice(drp_raw, 0, drp_dot)
            set drp_frac to text.slice(drp_raw, drp_dot + 1, length(drp_raw) - drp_dot - 1)
        end
        if drp_int is "" then
            set drp_int to "0"
        end
        give back {digits: drp_int + drp_frac, dec_pos: length(drp_int) + drp_exp}
    end

    to decimal_round_increment(dri_text)
        set dri_out to ""
        set dri_carry to 1
        set dri_i to length(dri_text) - 1
        while dri_i >= 0
            set dri_ch to text.slice(dri_text, dri_i, 1)
            set dri_digit to text.index_of("0123456789", dri_ch)
            set dri_sum to dri_digit + dri_carry
            if dri_sum >= 10 then
                set dri_sum to dri_sum - 10
                set dri_carry to 1
            else
                set dri_carry to 0
            end
            set dri_out to text.slice("0123456789", dri_sum, 1) + dri_out
            set dri_i to dri_i - 1
        end
        if dri_carry is 1 then
            set dri_out to "1" + dri_out
        end
        give back dri_out
    end

    to decimal_round_nonzero(drn_text)
        set drn_i to 0
        while drn_i < length(drn_text)
            if text.slice(drn_text, drn_i, 1) is not "0" then
                give back yes
            end
            set drn_i to drn_i + 1
        end
        give back no
    end

    to decimal_round_number(drn_value, drn_places, drn_mode)
        if is_finite_number(drn_value) is no then
            give back ERROR_NUM
        end
        if is_finite_number(drn_places) is no then
            give back ERROR_VALUE
        end
        if math.floor(drn_places) is not drn_places then
            give back ERROR_VALUE
        end
        if drn_places > MAX_ROUND_DIGITS then
            give back drn_value
        end
        set drn_count to drn_places
        if drn_places < 0 then
            set drn_count to 0 - drn_places
        end
        if drn_count > 308 then
            if drn_mode is "up" and drn_value is not 0 then
                give back ERROR_NUM
            end
            give back 0
        end
        if drn_value is 0 then
            give back 0
        end
        set drn_parsed to decimal_round_parse(drn_value)
        set drn_digits to drn_parsed.digits
        set drn_cut to drn_parsed.dec_pos + drn_places
        if drn_cut >= length(drn_digits) then
            give back finite_number_or_error(drn_value)
        end
        set drn_kept to "0"
        if drn_cut > 0 then
            set drn_kept to text.slice(drn_digits, 0, drn_cut)
        end
        set drn_discard_nonzero to no
        if drn_cut <= 0 then
            set drn_discard_nonzero to yes
        else
            set drn_rem to text.slice(drn_digits, drn_cut, length(drn_digits) - drn_cut)
            set drn_discard_nonzero to decimal_round_nonzero(drn_rem)
        end
        set drn_round_up to no
        if drn_mode is "down" then
            set drn_round_up to no
        else if drn_mode is "up" then
            set drn_round_up to drn_discard_nonzero
        else
            if drn_cut < 0 then
                set drn_round_up to no
            else if drn_cut is 0 then
                if text.index_of("56789", text.slice(drn_digits, 0, 1)) is nothing then
                    set drn_round_up to no
                else
                    set drn_round_up to yes
                end
            else
                set drn_first to text.slice(drn_digits, drn_cut, 1)
                if text.index_of("56789", drn_first) is nothing then
                    set drn_round_up to no
                else
                    set drn_round_up to yes
                end
            end
        end
        set drn_rounded to drn_kept
        if drn_round_up is yes then
            set drn_rounded to decimal_round_increment(drn_rounded)
        end
        if decimal_round_nonzero(drn_rounded) is no then
            give back 0
        end
        set drn_exp to drn_parsed.dec_pos - drn_cut
        set drn_decimal_pos to length(drn_rounded) + drn_exp
        set drn_out to drn_rounded
        if drn_decimal_pos <= 0 then
            set drn_out to "0." + text.pad("", 0 - drn_decimal_pos, "0") + drn_rounded
        else if drn_decimal_pos < length(drn_rounded) then
            set drn_out to text.slice(drn_rounded, 0, drn_decimal_pos) + "." + text.slice(drn_rounded, drn_decimal_pos, length(drn_rounded) - drn_decimal_pos)
        else if drn_decimal_pos > length(drn_rounded) then
            set drn_out to drn_rounded + text.pad("", drn_decimal_pos - length(drn_rounded), "0")
        end
        if drn_value < 0 then
            set drn_out to "-" + drn_out
        end
        set drn_result to 0
        try
            set drn_result to to_number(drn_out)
        catch drn_error
            give back ERROR_NUM
        end
        give back finite_number_or_error(drn_result)
    end

    to round_directional(rdu_value, rdu_digits, rdu_up)
        set rdu_number to coerce_number(rdu_value)
        if rdu_number.ok is no then
            give back rdu_number.error
        end
        set rdu_digit_number to coerce_number(rdu_digits)
        if rdu_digit_number.ok is no then
            give back rdu_digit_number.error
        end
        set rdu_places to math.floor(rdu_digit_number.value)
        if rdu_up is yes then
            give back decimal_round_number(rdu_number.value, rdu_places, "up")
        end
        give back decimal_round_number(rdu_number.value, rdu_places, "down")
    end

    to median_numbers(med_numbers)
        if length(med_numbers) is 0 then
            give back ERROR_NUM
        end
        for each med_check in med_numbers
            if is_finite_number(med_check) is no then
                give back ERROR_NUM
            end
        end
        set med_sorted to sort(med_numbers)
        set med_middle to math.floor(length(med_sorted) / 2)
        if length(med_sorted) mod 2 is 1 then
            give back med_sorted[med_middle]
        end
        set med_sum to 0
        try
            set med_sum to med_sorted[med_middle - 1] + med_sorted[med_middle]
        catch error
            give back ERROR_NUM
        end
        if is_error_value(med_sum) then
            give back med_sum
        end
        give back finite_number_or_error(med_sum / 2)
    end

    to call_function(v43_name, v43_args)
        set v43_fname to uppercase(v43_name)
        if v43_fname is "SUM" then
            set v43_numbers to numeric_values(v43_args)
            if v43_numbers.ok is no then
                give back v43_numbers.error
            end
            give back sum_numbers(v43_numbers.numbers)
        end
        if v43_fname is "AVERAGE" or v43_fname is "AVG" then
            set v43_numbers to numeric_values(v43_args)
            if v43_numbers.ok is no then
                give back v43_numbers.error
            end
            if length(v43_numbers.numbers) is 0 then
                give back ERROR_DIV_ZERO
            end
            set v43_average_sum to sum_numbers(v43_numbers.numbers)
            if is_error_value(v43_average_sum) then
                give back v43_average_sum
            end
            set v43_average to 0
            try
                set v43_average to v43_average_sum / length(v43_numbers.numbers)
            catch error
                give back ERROR_NUM
            end
            give back finite_number_or_error(v43_average)
        end
        if v43_fname is "MIN" then
            set v43_numbers to numeric_values(v43_args)
            if v43_numbers.ok is no then
                give back v43_numbers.error
            end
            give back min_numbers(v43_numbers.numbers)
        end
        if v43_fname is "MAX" then
            set v43_numbers to numeric_values(v43_args)
            if v43_numbers.ok is no then
                give back v43_numbers.error
            end
            give back max_numbers(v43_numbers.numbers)
        end
        if v43_fname is "MEDIAN" then
            set v43_numbers to numeric_values(v43_args)
            if v43_numbers.ok is no then
                give back v43_numbers.error
            end
            give back median_numbers(v43_numbers.numbers)
        end
        if v43_fname is "PRODUCT" then
            set v43_numbers to numeric_values(v43_args)
            if v43_numbers.ok is no then
                give back v43_numbers.error
            end
            give back product_numbers(v43_numbers.numbers)
        end
        if v43_fname is "COUNT" then
            set v43_flat to flatten_values(v43_args)
            set v43_count to 0
            for each v43_value in v43_flat
                if is_error_value(v43_value) then
                    give back v43_value
                end
                if is_number(v43_value) then
                    set v43_count to v43_count + 1
                else if is_text(v43_value) then
                    if number_or_nothing(v43_value) is not nothing then
                        set v43_count to v43_count + 1
                    end
                end
            end
            give back v43_count
        end
        if v43_fname is "COUNTA" then
            set v43_flat to flatten_values(v43_args)
            set v43_count to 0
            for each v43_value in v43_flat
                if is_error_value(v43_value) then
                    give back v43_value
                end
                if v43_value is not nothing then
                    if format_value(v43_value) is not "" then
                        set v43_count to v43_count + 1
                    end
                end
            end
            give back v43_count
        end
        if v43_fname is "ABS" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_number to coerce_number(v43_args[0])
            if v43_number.ok is no then
                give back v43_number.error
            end
            give back finite_number_or_error(abs(v43_number.value))
        end
        if v43_fname is "ROUND" then
            if length(v43_args) < 1 or length(v43_args) > 2 then
                give back ERROR_VALUE
            end
            set v43_number to coerce_number(v43_args[0])
            if v43_number.ok is no then
                give back v43_number.error
            end
            set v43_digits to 0
            if length(v43_args) is 2 then
                set v43_digit_number to coerce_number(v43_args[1])
                if v43_digit_number.ok is no then
                    give back v43_digit_number.error
                end
                set v43_digits to math.floor(v43_digit_number.value)
            end
            give back decimal_round_number(v43_number.value, v43_digits, "nearest")
        end
        if v43_fname is "ROUNDUP" then
            if length(v43_args) < 1 or length(v43_args) > 2 then
                give back ERROR_VALUE
            end
            set v43_digits to 0
            if length(v43_args) is 2 then
                set v43_digit_number to coerce_number(v43_args[1])
                if v43_digit_number.ok is no then
                    give back v43_digit_number.error
                end
                set v43_digits to math.floor(v43_digit_number.value)
            end
            give back round_directional(v43_args[0], v43_digits, yes)
        end
        if v43_fname is "ROUNDDOWN" then
            if length(v43_args) < 1 or length(v43_args) > 2 then
                give back ERROR_VALUE
            end
            set v43_digits to 0
            if length(v43_args) is 2 then
                set v43_digit_number to coerce_number(v43_args[1])
                if v43_digit_number.ok is no then
                    give back v43_digit_number.error
                end
                set v43_digits to math.floor(v43_digit_number.value)
            end
            give back round_directional(v43_args[0], v43_digits, no)
        end
        if v43_fname is "FLOOR" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_number to coerce_number(v43_args[0])
            if v43_number.ok is no then
                give back v43_number.error
            end
            give back finite_number_or_error(math.floor(v43_number.value))
        end
        if v43_fname is "CEIL" or v43_fname is "CEILING" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_number to coerce_number(v43_args[0])
            if v43_number.ok is no then
                give back v43_number.error
            end
            give back finite_number_or_error(math.ceil(v43_number.value))
        end
        if v43_fname is "SQRT" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_number to coerce_number(v43_args[0])
            if v43_number.ok is no then
                give back v43_number.error
            end
            if v43_number.value < 0 then
                give back ERROR_NUM
            end
            give back finite_number_or_error(math.sqrt(v43_number.value))
        end
        if v43_fname is "POWER" or v43_fname is "POW" then
            if length(v43_args) is not 2 then
                give back ERROR_VALUE
            end
            set v43_left to coerce_number(v43_args[0])
            if v43_left.ok is no then
                give back v43_left.error
            end
            set v43_right to coerce_number(v43_args[1])
            if v43_right.ok is no then
                give back v43_right.error
            end
            if v43_left.value is 0 and v43_right.value < 0 then
                give back ERROR_DIV_ZERO
            end
            set v43_power_result to 0
            try
                set v43_power_result to math.pow(v43_left.value, v43_right.value)
            catch error
                give back ERROR_NUM
            end
            give back finite_number_or_error(v43_power_result)
        end
        if v43_fname is "MOD" then
            if length(v43_args) is not 2 then
                give back ERROR_VALUE
            end
            set v43_left to coerce_number(v43_args[0])
            if v43_left.ok is no then
                give back v43_left.error
            end
            set v43_right to coerce_number(v43_args[1])
            if v43_right.ok is no then
                give back v43_right.error
            end
            if v43_right.value is 0 then
                give back ERROR_DIV_ZERO
            end
            set v43_mod to 0
            try
                set v43_mod to v43_left.value mod v43_right.value
            catch error
                give back ERROR_NUM
            end
            give back finite_number_or_error(v43_mod)
        end
        if v43_fname is "LEN" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_text_value to text_argument(v43_args[0])
            if v43_text_value.ok is no then
                give back v43_text_value.error
            end
            give back length(v43_text_value.value)
        end
        if v43_fname is "UPPER" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_text_value to text_argument(v43_args[0])
            if v43_text_value.ok is no then
                give back v43_text_value.error
            end
            give back formula_text_bounded(uppercase(v43_text_value.value))
        end
        if v43_fname is "LOWER" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_text_value to text_argument(v43_args[0])
            if v43_text_value.ok is no then
                give back v43_text_value.error
            end
            give back formula_text_bounded(lowercase(v43_text_value.value))
        end
        if v43_fname is "TRIM" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            set v43_text_value to text_argument(v43_args[0])
            if v43_text_value.ok is no then
                give back v43_text_value.error
            end
            give back trim(v43_text_value.value)
        end
        if v43_fname is "CONCAT" or v43_fname is "CONCATENATE" then
            set v43_flat to flatten_values(v43_args)
            set v43_out to ""
            for each v43_value in v43_flat
                if is_error_value(v43_value) then
                    give back v43_value
                end
                set v43_out to v43_out + format_value(v43_value)
                if length(bytes.from_text(v43_out)) > MAX_FORMULA_TEXT_BYTES then
                    give back ERROR_NUM
                end
            end
            give back v43_out
        end
        if v43_fname is "LEFT" then
            if length(v43_args) is not 2 then
                give back ERROR_VALUE
            end
            set v43_text_value to text_argument(v43_args[0])
            if v43_text_value.ok is no then
                give back v43_text_value.error
            end
            set v43_count to coerce_number(v43_args[1])
            if v43_count.ok is no then
                give back v43_count.error
            end
            set v43_amount to math.floor(v43_count.value)
            if v43_amount < 0 then
                give back ERROR_VALUE
            end
            if v43_amount > length(v43_text_value.value) then
                set v43_amount to length(v43_text_value.value)
            end
            give back text.slice(v43_text_value.value, 0, v43_amount)
        end
        if v43_fname is "RIGHT" then
            if length(v43_args) is not 2 then
                give back ERROR_VALUE
            end
            set v43_text_value to text_argument(v43_args[0])
            if v43_text_value.ok is no then
                give back v43_text_value.error
            end
            set v43_count to coerce_number(v43_args[1])
            if v43_count.ok is no then
                give back v43_count.error
            end
            set v43_amount to math.floor(v43_count.value)
            if v43_amount < 0 then
                give back ERROR_VALUE
            end
            if v43_amount > length(v43_text_value.value) then
                set v43_amount to length(v43_text_value.value)
            end
            give back text.slice(v43_text_value.value, length(v43_text_value.value) - v43_amount, v43_amount)
        end
        if v43_fname is "MID" then
            if length(v43_args) is not 3 then
                give back ERROR_VALUE
            end
            set v43_text_value to text_argument(v43_args[0])
            if v43_text_value.ok is no then
                give back v43_text_value.error
            end
            set v43_start_number to coerce_number(v43_args[1])
            if v43_start_number.ok is no then
                give back v43_start_number.error
            end
            set v43_count to coerce_number(v43_args[2])
            if v43_count.ok is no then
                give back v43_count.error
            end
            set v43_start to math.floor(v43_start_number.value) - 1
            set v43_amount to math.floor(v43_count.value)
            if v43_start < 0 or v43_amount < 0 then
                give back ERROR_VALUE
            end
            if v43_start >= length(v43_text_value.value) then
                give back ""
            end
            if v43_start + v43_amount > length(v43_text_value.value) then
                set v43_amount to length(v43_text_value.value) - v43_start
            end
            give back text.slice(v43_text_value.value, v43_start, v43_amount)
        end
        if v43_fname is "AND" then
            set v43_flat to flatten_values(v43_args)
            set v43_result to yes
            for each v43_value in v43_flat
                if is_error_value(v43_value) then
                    give back v43_value
                end
                if truthy(v43_value) is no then
                    set v43_result to no
                end
            end
            give back v43_result
        end
        if v43_fname is "OR" then
            set v43_flat to flatten_values(v43_args)
            set v43_result to no
            for each v43_value in v43_flat
                if is_error_value(v43_value) then
                    give back v43_value
                end
                if truthy(v43_value) is yes then
                    set v43_result to yes
                end
            end
            give back v43_result
        end
        if v43_fname is "NOT" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            if is_error_value(v43_args[0]) then
                give back v43_args[0]
            end
            give back not truthy(v43_args[0])
        end
        if v43_fname is "IF" then
            if length(v43_args) < 2 then
                give back ERROR_VALUE
            end
            if is_error_value(v43_args[0]) then
                give back v43_args[0]
            end
            if truthy(v43_args[0]) is yes then
                give back v43_args[1]
            end
            if length(v43_args) >= 3 then
                give back v43_args[2]
            end
            give back no
        end
        if v43_fname is "IFERROR" then
            if length(v43_args) is not 2 then
                give back ERROR_VALUE
            end
            if is_error_value(v43_args[0]) then
                give back v43_args[1]
            end
            give back v43_args[0]
        end
        if v43_fname is "ISBLANK" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            if v43_args[0] is nothing then
                give back yes
            end
            give back is_text(v43_args[0]) and v43_args[0] is ""
        end
        if v43_fname is "ISNUMBER" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            give back is_number(v43_args[0])
        end
        if v43_fname is "ISTEXT" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            give back is_text(v43_args[0])
        end
        if v43_fname is "ISERROR" then
            if length(v43_args) is not 1 then
                give back ERROR_VALUE
            end
            give back is_error_value(v43_args[0])
        end
        if v43_fname is "TRUE" then
            give back yes
        end
        if v43_fname is "FALSE" then
            give back no
        end
        give back ERROR_NAME
    end

    // ---- Grid model ------------------------------------------------------
    to empty_sheet()
        give back {name: "Sheet1", rows: DEFAULT_ROWS, cols: DEFAULT_COLS, cells: []}
    end

    to create_sheet(v45_rows, v45_cols)
        set v45_sheet to empty_sheet()
        set v45_row_count to number_or_nothing(v45_rows)
        if v45_row_count is not nothing then
            if v45_row_count >= 1 then
                set v45_row_count to math.floor(v45_row_count)
                if v45_row_count > MAX_SHEET_ROWS then
                    set v45_row_count to MAX_SHEET_ROWS
                end
                set v45_sheet.rows to v45_row_count
            end
        end
        set v45_col_count to number_or_nothing(v45_cols)
        if v45_col_count is not nothing then
            if v45_col_count >= 1 then
                set v45_col_count to math.floor(v45_col_count)
                if v45_col_count > MAX_SHEET_COLS then
                    set v45_col_count to MAX_SHEET_COLS
                end
                set v45_sheet.cols to v45_col_count
            end
        end
        give back v45_sheet
    end

    to cell_key(v45a_row, v45a_col)
        give back v45a_row * MAX_SHEET_COLS + v45a_col
    end

    to cell_key_for_ref(v45b_ref)
        set v45b_position to reference_position(v45b_ref)
        if v45b_position is nothing then
            give back -1
        end
        give back cell_key(v45b_position.row, v45b_position.col)
    end

    to insert_cell_sorted(v45c_cells, v45c_cell)
        set v45c_key to cell_key(v45c_cell.row, v45c_cell.col)
        if length(v45c_cells) is 0 then
            give back [v45c_cell]
        end
        set v45c_last to v45c_cells[length(v45c_cells) - 1]
        if cell_key(v45c_last.row, v45c_last.col) < v45c_key then
            give back push(v45c_cells, v45c_cell)
        end
        set v45c_out to []
        set v45c_inserted to no
        for each v45c_existing in v45c_cells
            if v45c_inserted is no and v45c_key < cell_key(v45c_existing.row, v45c_existing.col) then
                set v45c_out to push(v45c_out, v45c_cell)
                set v45c_inserted to yes
            end
            set v45c_out to push(v45c_out, v45c_existing)
        end
        if v45c_inserted is no then
            set v45c_out to push(v45c_out, v45c_cell)
        end
        give back v45c_out
    end

    to find_cell(v46_sheet, v46_row, v46_col)
        set v46_key to cell_key(v46_row, v46_col)
        set v46_cells to v46_sheet.cells
        set v46_low to 0
        set v46_high to length(v46_cells) - 1
        while v46_low <= v46_high
            set v46_mid to floor((v46_low + v46_high) / 2)
            set v46_cell to v46_cells[v46_mid]
            set v46_cell_key to cell_key(v46_cell.row, v46_cell.col)
            if v46_cell_key is v46_key then
                give back v46_cell
            end
            if v46_cell_key < v46_key then
                set v46_low to v46_mid + 1
            else
                set v46_high to v46_mid - 1
            end
        end
        give back nothing
    end

    to find_cell_by_ref(v47_sheet, v47_ref)
        set v47_position to reference_position(v47_ref)
        if v47_position is nothing then
            give back nothing
        end
        give back find_cell(v47_sheet, v47_position.row, v47_position.col)
    end

    to cell_value(v48_sheet, v48_ref)
        set v48_cell to find_cell_by_ref(v48_sheet, v48_ref)
        if v48_cell is nothing then
            give back nothing
        end
        give back v48_cell.value
    end

    to input_text(v49_value)
        if v49_value is nothing then
            give back ""
        end
        if is_text(v49_value) then
            give back v49_value
        end
        give back to_text(v49_value)
    end

    to literal_value(v50_input)
        set v50_clean to trim(input_text(v50_input))
        if v50_clean is "" then
            give back nothing
        end
        set v50_number to number_or_nothing(v50_clean)
        if v50_number is not nothing then
            give back v50_number
        end
        give back v50_clean
    end

    to range_bounds(v51_range)
        set v51_start to reference_position(v51_range.start)
        set v51_finish to reference_position(v51_range.finish)
        if v51_start is nothing or v51_finish is nothing then
            give back nothing
        end
        set v51_min_row to v51_start.row
        if v51_finish.row < v51_min_row then
            set v51_min_row to v51_finish.row
        end
        set v51_max_row to v51_start.row
        if v51_finish.row > v51_max_row then
            set v51_max_row to v51_finish.row
        end
        set v51_min_col to v51_start.col
        if v51_finish.col < v51_min_col then
            set v51_min_col to v51_finish.col
        end
        set v51_max_col to v51_start.col
        if v51_finish.col > v51_max_col then
            set v51_max_col to v51_finish.col
        end
        give back {min_row: v51_min_row, max_row: v51_max_row, min_col: v51_min_col, max_col: v51_max_col}
    end

    to range_cell_count(v51b_range)
        set v51b_bounds to range_bounds(v51b_range)
        if v51b_bounds is nothing then
            give back -1
        end
        give back (v51b_bounds.max_row - v51b_bounds.min_row + 1) * (v51b_bounds.max_col - v51b_bounds.min_col + 1)
    end

    to range_positions(v51c_range)
        set v51c_bounds to range_bounds(v51c_range)
        if v51c_bounds is nothing then
            give back []
        end
        set v51c_count to (v51c_bounds.max_row - v51c_bounds.min_row + 1) * (v51c_bounds.max_col - v51c_bounds.min_col + 1)
        if v51c_count > MAX_RANGE_CELLS then
            give back []
        end
        set v51c_positions to []
        for each v51c_row from v51c_bounds.min_row to v51c_bounds.max_row
            for each v51c_col from v51c_bounds.min_col to v51c_bounds.max_col
                set v51c_positions to push(v51c_positions, {row: v51c_row, col: v51c_col})
            end
        end
        give back v51c_positions
    end

    to range_positions_in_sheet(v51d_range, v51d_sheet)
        set v51d_bounds to range_bounds(v51d_range)
        if v51d_bounds is nothing then
            give back []
        end
        if v51d_bounds.min_row < 0 or v51d_bounds.min_col < 0 then
            give back []
        end
        if v51d_bounds.max_row >= v51d_sheet.rows or v51d_bounds.max_col >= v51d_sheet.cols then
            give back []
        end
        set v51d_count to (v51d_bounds.max_row - v51d_bounds.min_row + 1) * (v51d_bounds.max_col - v51d_bounds.min_col + 1)
        if v51d_count > MAX_RANGE_CELLS then
            give back []
        end
        set v51d_positions to []
        for each v51d_row from v51d_bounds.min_row to v51d_bounds.max_row
            for each v51d_col from v51d_bounds.min_col to v51d_bounds.max_col
                set v51d_positions to push(v51d_positions, {row: v51d_row, col: v51d_col})
            end
        end
        give back v51d_positions
    end

    to range_positions_in_sheet_budgeted(rpb_range, rpb_sheet, rpb_budget)
        set rpb_bounds to range_bounds(rpb_range)
        if rpb_bounds is nothing then
            give back {positions: [], budget: rpb_budget, limited: no}
        end
        if rpb_bounds.min_row < 0 or rpb_bounds.min_col < 0 then
            give back {positions: [], budget: rpb_budget, limited: no}
        end
        if rpb_bounds.max_row >= rpb_sheet.rows or rpb_bounds.max_col >= rpb_sheet.cols then
            give back {positions: [], budget: rpb_budget, limited: no}
        end
        set rpb_count to (rpb_bounds.max_row - rpb_bounds.min_row + 1) * (rpb_bounds.max_col - rpb_bounds.min_col + 1)
        if rpb_count > MAX_RANGE_CELLS then
            give back {positions: [], budget: rpb_budget, limited: no}
        end
        set rpb_charge to work_budget_charge(rpb_budget, rpb_count)
        if rpb_charge.ok is no then
            give back {positions: [], budget: rpb_charge.budget, limited: yes}
        end
        set rpb_positions to []
        for each rpb_row from rpb_bounds.min_row to rpb_bounds.max_row
            for each rpb_col from rpb_bounds.min_col to rpb_bounds.max_col
                set rpb_positions to push(rpb_positions, {row: rpb_row, col: rpb_col})
            end
        end
        give back {positions: rpb_positions, budget: rpb_charge.budget, limited: no}
    end

    to evaluate_rpn_budgeted(erb_rpn, erb_sheet, erb_budget)
        set erb_stack to []
        for each erb_token in erb_rpn
            set erb_charge to work_budget_charge(erb_budget, 1)
            if erb_charge.ok is no then
                give back {value: ERROR_NUM, budget: erb_charge.budget, limited: yes}
            end
            set erb_budget to erb_charge.budget
            if erb_token.type is "number" or erb_token.type is "text" or erb_token.type is "bool" then
                set erb_stack to push(erb_stack, erb_token.value)
            else if erb_token.type is "ref" then
                set erb_position to reference_position(erb_token.value)
                if erb_position is nothing then
                    set erb_stack to push(erb_stack, ERROR_REF)
                else if erb_position.row < 0 or erb_position.col < 0 then
                    set erb_stack to push(erb_stack, ERROR_REF)
                else if erb_position.row >= erb_sheet.rows or erb_position.col >= erb_sheet.cols then
                    set erb_stack to push(erb_stack, ERROR_REF)
                else
                    set erb_stack to push(erb_stack, cell_value(erb_sheet, erb_token.value))
                end
            else if erb_token.type is "range" then
                set erb_range_result to range_positions_in_sheet_budgeted(erb_token, erb_sheet, erb_budget)
                set erb_budget to erb_range_result.budget
                if erb_range_result.limited is yes then
                    give back {value: ERROR_NUM, budget: erb_budget, limited: yes}
                end
                if length(erb_range_result.positions) is 0 then
                    set erb_stack to push(erb_stack, ERROR_REF)
                else
                    set erb_values to []
                    for each erb_position in erb_range_result.positions
                        set erb_ref to position_to_ref(erb_position.row, erb_position.col)
                        set erb_values to push(erb_values, cell_value(erb_sheet, erb_ref))
                    end
                    set erb_stack to push(erb_stack, erb_values)
                end
            else if erb_token.type is "op" then
                if erb_token.value is "u-" or erb_token.value is "u+" then
                    if length(erb_stack) < 1 then
                        give back {value: ERROR_VALUE, budget: erb_budget, limited: no}
                    end
                    set erb_operand to erb_stack[length(erb_stack) - 1]
                    set erb_stack to drop_last(erb_stack)
                    set erb_stack to push(erb_stack, apply_unary_operator(erb_token.value, erb_operand))
                else
                    if length(erb_stack) < 2 then
                        give back {value: ERROR_VALUE, budget: erb_budget, limited: no}
                    end
                    set erb_right to erb_stack[length(erb_stack) - 1]
                    set erb_stack to drop_last(erb_stack)
                    set erb_left to erb_stack[length(erb_stack) - 1]
                    set erb_stack to drop_last(erb_stack)
                    set erb_stack to push(erb_stack, apply_binary_operator(erb_token.value, erb_left, erb_right))
                end
            else if erb_token.type is "func" then
                if length(erb_stack) < erb_token.arity then
                    give back {value: ERROR_VALUE, budget: erb_budget, limited: no}
                end
                set erb_start to length(erb_stack) - erb_token.arity
                set erb_args to []
                set erb_i to erb_start
                while erb_i < length(erb_stack)
                    set erb_args to push(erb_args, erb_stack[erb_i])
                    set erb_i to erb_i + 1
                end
                set erb_stack to drop_last_n(erb_stack, erb_token.arity)
                set erb_stack to push(erb_stack, call_function(erb_token.name, erb_args))
            else if erb_token.type is "error" then
                set erb_stack to push(erb_stack, erb_token.value)
            end
        end
        if length(erb_stack) is not 1 then
            give back {value: ERROR_VALUE, budget: erb_budget, limited: no}
        end
        if is_list(erb_stack[0]) then
            give back {value: ERROR_VALUE, budget: erb_budget, limited: no}
        end
        give back {value: erb_stack[0], budget: erb_budget, limited: no}
    end

    to evaluate_rpn(v52_rpn, v52_sheet)
        set v52_evaluated to evaluate_rpn_budgeted(v52_rpn, v52_sheet, work_budget_new())
        give back v52_evaluated.value
    end

    to is_formula_cell_ready(v53_sheet, v53_ref)
        set v53_cell to find_cell_by_ref(v53_sheet, v53_ref)
        if v53_cell is nothing then
            give back no
        end
        if is_formula_input(v53_cell.input) is no then
            give back no
        end
        give back v53_cell.parse_ok
    end

    to collect_dependency_refs_budgeted(cdr_sheet, cdr_rpn, cdr_budget)
        set cdr_deps to []
        set cdr_seen to collections.defaultdict(no)
        set cdr_found to collect_dependencies(cdr_rpn)
        for each cdr_ref in cdr_found.refs
            set cdr_charge to work_budget_charge(cdr_budget, 1)
            if cdr_charge.ok is no then
                give back {deps: cdr_deps, budget: cdr_charge.budget, limited: yes}
            end
            set cdr_budget to cdr_charge.budget
            set cdr_position to reference_position(cdr_ref)
            if cdr_position is not nothing then
                if cdr_position.row >= 0 and cdr_position.col >= 0 then
                    if cdr_position.row < cdr_sheet.rows and cdr_position.col < cdr_sheet.cols then
                        if is_formula_cell_ready(cdr_sheet, cdr_ref) then
                            if collections.get(cdr_seen, cdr_ref).value is no then
                                set cdr_seen to collections.put(cdr_seen, cdr_ref, yes)
                                set cdr_deps to push(cdr_deps, cdr_ref)
                            end
                        end
                    end
                end
            end
        end
        for each cdr_range in cdr_found.ranges
            set cdr_range_result to range_positions_in_sheet_budgeted(cdr_range, cdr_sheet, cdr_budget)
            set cdr_budget to cdr_range_result.budget
            if cdr_range_result.limited is yes then
                give back {deps: cdr_deps, budget: cdr_budget, limited: yes}
            end
            for each cdr_position in cdr_range_result.positions
                set cdr_ref to position_to_ref(cdr_position.row, cdr_position.col)
                if is_formula_cell_ready(cdr_sheet, cdr_ref) then
                    if collections.get(cdr_seen, cdr_ref).value is no then
                        set cdr_seen to collections.put(cdr_seen, cdr_ref, yes)
                        set cdr_deps to push(cdr_deps, cdr_ref)
                    end
                end
            end
        end
        give back {deps: cdr_deps, budget: cdr_budget, limited: no}
    end

    to collect_dependency_refs(v54_sheet, v54_rpn)
        set v54_result to collect_dependency_refs_budgeted(v54_sheet, v54_rpn, work_budget_new())
        give back v54_result.deps
    end

    to replace_cell_record(v55_sheet, v55_row, v55_col, v55_replacement)
        set v55_out to []
        for each v55_cell in v55_sheet.cells
            if v55_cell.row is v55_row and v55_cell.col is v55_col then
                set v55_out to push(v55_out, v55_replacement)
            else
                set v55_out to push(v55_out, v55_cell)
            end
        end
        set v55_sheet.cells to v55_out
        give back v55_sheet
    end

    to set_cell_value(v56_sheet, v56_row, v56_col, v56_value)
        set v56_cell to find_cell(v56_sheet, v56_row, v56_col)
        if v56_cell is nothing then
            give back v56_sheet
        end
        set v56_replacement to {row: v56_cell.row, col: v56_cell.col, input: v56_cell.input, value: v56_value, rpn: v56_cell.rpn, deps: v56_cell.deps, parse_ok: v56_cell.parse_ok, literal: v56_cell.literal}
        give back replace_cell_record(v56_sheet, v56_row, v56_col, v56_replacement)
    end

    to prepare_cells_budgeted(pcb_sheet)
        set pcb_budget to work_budget_new()
        set pcb_prepared to collections.deque()
        for each pcb_cell in pcb_sheet.cells
            if is_formula_input(pcb_cell.input) and pcb_cell.literal is not yes then
                if pcb_budget.used >= pcb_budget.limit then
                    set pcb_prepared to list_deque_push(pcb_prepared, {row: pcb_cell.row, col: pcb_cell.col, input: pcb_cell.input, value: ERROR_NUM, rpn: [], deps: [], parse_ok: no, limited: yes, literal: no})
                else
                    set pcb_parsed to parse_formula_budgeted(pcb_cell.input, pcb_budget)
                    set pcb_budget to pcb_parsed.budget
                    if pcb_parsed.ok is yes then
                        set pcb_prepared to list_deque_push(pcb_prepared, {row: pcb_cell.row, col: pcb_cell.col, input: pcb_cell.input, value: nothing, rpn: pcb_parsed.rpn, deps: [], parse_ok: yes, limited: no, literal: no})
                    else if pcb_parsed.limited is yes then
                        set pcb_prepared to list_deque_push(pcb_prepared, {row: pcb_cell.row, col: pcb_cell.col, input: pcb_cell.input, value: ERROR_NUM, rpn: [], deps: [], parse_ok: no, limited: yes, literal: no})
                    else
                        set pcb_prepared to list_deque_push(pcb_prepared, {row: pcb_cell.row, col: pcb_cell.col, input: pcb_cell.input, value: ERROR_PARSE, rpn: [], deps: [], parse_ok: no, limited: no, literal: no})
                    end
                end
            else
                set pcb_prepared to list_deque_push(pcb_prepared, {row: pcb_cell.row, col: pcb_cell.col, input: pcb_cell.input, value: literal_value(pcb_cell.input), rpn: [], deps: [], parse_ok: no, limited: no, literal: pcb_cell.literal})
            end
        end
        set pcb_sheet.cells to list_deque_to_list(pcb_prepared)
        set pcb_with_deps to collections.deque()
        for each pcb_cell in pcb_sheet.cells
            if pcb_cell.parse_ok is yes then
                set pcb_deps_result to collect_dependency_refs_budgeted(pcb_sheet, pcb_cell.rpn, pcb_budget)
                set pcb_budget to pcb_deps_result.budget
                set pcb_limited to pcb_deps_result.limited
                set pcb_with_deps to list_deque_push(pcb_with_deps, {row: pcb_cell.row, col: pcb_cell.col, input: pcb_cell.input, value: pcb_cell.value, rpn: pcb_cell.rpn, deps: pcb_deps_result.deps, parse_ok: yes, limited: pcb_limited, literal: pcb_cell.literal})
            else
                set pcb_with_deps to list_deque_push(pcb_with_deps, pcb_cell)
            end
        end
        set pcb_sheet.cells to list_deque_to_list(pcb_with_deps)
        give back {sheet: pcb_sheet, budget: pcb_budget}
    end

    to prepare_cells(v57_sheet)
        set v57_prepared_result to prepare_cells_budgeted(v57_sheet)
        give back v57_prepared_result.sheet
    end

    to sorted_key_contains(v57a_keys, v57a_key)
        set v57a_low to 0
        set v57a_high to length(v57a_keys) - 1
        while v57a_low <= v57a_high
            set v57a_mid to floor((v57a_low + v57a_high) / 2)
            set v57a_value to v57a_keys[v57a_mid]
            if v57a_value is v57a_key then
                give back yes
            end
            if compare_values(v57a_value, v57a_key) < 0 then
                set v57a_low to v57a_mid + 1
            else
                set v57a_high to v57a_mid - 1
            end
        end
        give back no
    end

    to build_cell_index(v57b_cells)
        set v57b_entries to []
        set v57b_i to 0
        for each v57b_cell in v57b_cells
            set v57b_entries to push(v57b_entries, {key: cell_key(v57b_cell.row, v57b_cell.col), index: v57b_i})
            set v57b_i to v57b_i + 1
        end
        set v57b_entries to sort(v57b_entries, "key")
        give back v57b_entries
    end

    to index_find(v57c_entries, v57c_key)
        set v57c_low to 0
        set v57c_high to length(v57c_entries) - 1
        while v57c_low <= v57c_high
            set v57c_mid to floor((v57c_low + v57c_high) / 2)
            set v57c_value to v57c_entries[v57c_mid].key
            if v57c_value is v57c_key then
                give back v57c_mid
            end
            if compare_values(v57c_value, v57c_key) < 0 then
                set v57c_low to v57c_mid + 1
            else
                set v57c_high to v57c_mid - 1
            end
        end
        give back -1
    end

    to cell_index_for_key(v57d_entries, v57d_key)
        set v57d_found to index_find(v57d_entries, v57d_key)
        if v57d_found < 0 then
            give back -1
        end
        give back v57d_entries[v57d_found].index
    end

    to build_order_index(v57e_order)
        set v57e_entries to []
        set v57e_i to 0
        for each v57e_ref in v57e_order
            set v57e_key to cell_key_for_ref(v57e_ref)
            if v57e_key >= 0 then
                set v57e_entries to push(v57e_entries, {key: v57e_key, pos: v57e_i})
            end
            set v57e_i to v57e_i + 1
        end
        set v57e_entries to sort(v57e_entries, "key")
        give back v57e_entries
    end

    to order_position_for_key(v57f_entries, v57f_key)
        set v57f_found to index_find(v57f_entries, v57f_key)
        if v57f_found < 0 then
            give back -1
        end
        give back v57f_entries[v57f_found].pos
    end

    to value_for_key(v57g_cell_entries, v57g_order_entries, v57g_values, v57g_key, v57g_cells)
        set v57g_position to order_position_for_key(v57g_order_entries, v57g_key)
        if v57g_position >= 0 then
            if v57g_position < length(v57g_values) then
                give back v57g_values[v57g_position]
            end
            give back nothing
        end
        set v57g_index to cell_index_for_key(v57g_cell_entries, v57g_key)
        if v57g_index < 0 then
            give back nothing
        end
        give back v57g_cells[v57g_index].value
    end

    to evaluate_rpn_indexed_budgeted(eri_rpn, eri_sheet, eri_cell_entries, eri_order_entries, eri_values, eri_cells, eri_budget)
        set eri_stack to []
        for each eri_token in eri_rpn
            set eri_charge to work_budget_charge(eri_budget, 1)
            if eri_charge.ok is no then
                give back {value: ERROR_NUM, budget: eri_charge.budget, limited: yes}
            end
            set eri_budget to eri_charge.budget
            if eri_token.type is "number" or eri_token.type is "text" or eri_token.type is "bool" then
                set eri_stack to push(eri_stack, eri_token.value)
            else if eri_token.type is "ref" then
                set eri_position to reference_position(eri_token.value)
                if eri_position is nothing then
                    set eri_stack to push(eri_stack, ERROR_REF)
                else if eri_position.row < 0 or eri_position.col < 0 then
                    set eri_stack to push(eri_stack, ERROR_REF)
                else if eri_position.row >= eri_sheet.rows or eri_position.col >= eri_sheet.cols then
                    set eri_stack to push(eri_stack, ERROR_REF)
                else
                    set eri_key to cell_key(eri_position.row, eri_position.col)
                    set eri_stack to push(eri_stack, value_for_key(eri_cell_entries, eri_order_entries, eri_values, eri_key, eri_cells))
                end
            else if eri_token.type is "range" then
                set eri_range_result to range_positions_in_sheet_budgeted(eri_token, eri_sheet, eri_budget)
                set eri_budget to eri_range_result.budget
                if eri_range_result.limited is yes then
                    give back {value: ERROR_NUM, budget: eri_budget, limited: yes}
                end
                if length(eri_range_result.positions) is 0 then
                    set eri_stack to push(eri_stack, ERROR_REF)
                else
                    set eri_range_values to []
                    for each eri_position in eri_range_result.positions
                        set eri_key to cell_key(eri_position.row, eri_position.col)
                        set eri_range_values to push(eri_range_values, value_for_key(eri_cell_entries, eri_order_entries, eri_values, eri_key, eri_cells))
                    end
                    set eri_stack to push(eri_stack, eri_range_values)
                end
            else if eri_token.type is "op" then
                if eri_token.value is "u-" or eri_token.value is "u+" then
                    if length(eri_stack) < 1 then
                        give back {value: ERROR_VALUE, budget: eri_budget, limited: no}
                    end
                    set eri_operand to eri_stack[length(eri_stack) - 1]
                    set eri_stack to drop_last(eri_stack)
                    set eri_stack to push(eri_stack, apply_unary_operator(eri_token.value, eri_operand))
                else
                    if length(eri_stack) < 2 then
                        give back {value: ERROR_VALUE, budget: eri_budget, limited: no}
                    end
                    set eri_right to eri_stack[length(eri_stack) - 1]
                    set eri_stack to drop_last(eri_stack)
                    set eri_left to eri_stack[length(eri_stack) - 1]
                    set eri_stack to drop_last(eri_stack)
                    set eri_stack to push(eri_stack, apply_binary_operator(eri_token.value, eri_left, eri_right))
                end
            else if eri_token.type is "func" then
                if length(eri_stack) < eri_token.arity then
                    give back {value: ERROR_VALUE, budget: eri_budget, limited: no}
                end
                set eri_start to length(eri_stack) - eri_token.arity
                set eri_args to []
                set eri_i to eri_start
                while eri_i < length(eri_stack)
                    set eri_args to push(eri_args, eri_stack[eri_i])
                    set eri_i to eri_i + 1
                end
                set eri_stack to drop_last_n(eri_stack, eri_token.arity)
                set eri_stack to push(eri_stack, call_function(eri_token.name, eri_args))
            else if eri_token.type is "error" then
                set eri_stack to push(eri_stack, eri_token.value)
            end
        end
        if length(eri_stack) is not 1 then
            give back {value: ERROR_VALUE, budget: eri_budget, limited: no}
        end
        if is_list(eri_stack[0]) then
            give back {value: ERROR_VALUE, budget: eri_budget, limited: no}
        end
        give back {value: eri_stack[0], budget: eri_budget, limited: no}
    end

    to evaluate_rpn_indexed(v58a_rpn, v58a_sheet, v58a_cell_entries, v58a_order_entries, v58a_values, v58a_cells)
        set v58a_result to evaluate_rpn_indexed_budgeted(v58a_rpn, v58a_sheet, v58a_cell_entries, v58a_order_entries, v58a_values, v58a_cells, work_budget_new())
        give back v58a_result.value
    end

    to apply_cell_updates(v58b_cells, v58b_updates)
        set v58b_values to collections.defaultdict(nothing)
        set v58b_present to collections.defaultdict(no)
        for each v58b_update in v58b_updates
            set v58b_values to collections.put(v58b_values, v58b_update.index, v58b_update.value)
            set v58b_present to collections.put(v58b_present, v58b_update.index, yes)
        end
        set v58b_out to []
        set v58b_i to 0
        while v58b_i < length(v58b_cells)
            set v58b_cell to v58b_cells[v58b_i]
            if collections.get(v58b_present, v58b_i).value is yes then
                set v58b_out to push(v58b_out, {row: v58b_cell.row, col: v58b_cell.col, input: v58b_cell.input, value: collections.get(v58b_values, v58b_i).value, rpn: v58b_cell.rpn, deps: v58b_cell.deps, parse_ok: v58b_cell.parse_ok, literal: v58b_cell.literal})
            else
                set v58b_out to push(v58b_out, v58b_cell)
            end
            set v58b_i to v58b_i + 1
        end
        give back v58b_out
    end

    to build_graph(v59_sheet)
        set v59_entries to []
        set v59_work to 0
        for each v59_cell in v59_sheet.cells
            set v59_work to v59_work + 1
            if v59_work > MAX_GRAPH_WORK then
                give back {order: [], cycles: [], limited: yes}
            end
            if is_formula_input(v59_cell.input) and v59_cell.parse_ok is yes then
                set v59_ref to position_to_ref(v59_cell.row, v59_cell.col)
                set v59_dep_keys to []
                set v59_dep_seen to collections.defaultdict(no)
                for each v59_dep in v59_cell.deps
                    set v59_work to v59_work + 1
                    if v59_work > MAX_GRAPH_WORK then
                        give back {order: [], cycles: [], limited: yes}
                    end
                    set v59_dep_key to cell_key_for_ref(v59_dep)
                    if collections.get(v59_dep_seen, v59_dep_key).value is no then
                        set v59_dep_seen to collections.put(v59_dep_seen, v59_dep_key, yes)
                        set v59_dep_keys to push(v59_dep_keys, v59_dep_key)
                    end
                end
                set v59_entries to push(v59_entries, {ref: v59_ref, key: cell_key(v59_cell.row, v59_cell.col), deps: v59_dep_keys})
            end
        end
        set v59_indegree to collections.defaultdict(0)
        set v59_dependents to collections.defaultdict([])
        set v59_edge_seen to collections.defaultdict(no)
        set v59_refs to collections.defaultdict("")
        for each v59_entry in v59_entries
            set v59_work to v59_work + 1
            if v59_work > MAX_GRAPH_WORK then
                give back {order: [], cycles: [], limited: yes}
            end
            set v59_refs to collections.put(v59_refs, v59_entry.key, v59_entry.ref)
            set v59_indegree to collections.put(v59_indegree, v59_entry.key, collections.get(v59_indegree, v59_entry.key).value)
        end
        for each v59_entry in v59_entries
            for each v59_dep_key in v59_entry.deps
                set v59_work to v59_work + 1
                if v59_work > MAX_GRAPH_WORK then
                    give back {order: [], cycles: [], limited: yes}
                end
                if collections.get(v59_refs, v59_dep_key).value is not "" then
                    set v59_edge_key to to_text(v59_entry.key) + ":" + to_text(v59_dep_key)
                    if collections.get(v59_edge_seen, v59_edge_key).value is no then
                        set v59_edge_seen to collections.put(v59_edge_seen, v59_edge_key, yes)
                        set v59_indegree to collections.put(v59_indegree, v59_entry.key, collections.get(v59_indegree, v59_entry.key).value + 1)
                        set v59_dep_list to collections.get(v59_dependents, v59_dep_key).value
                        set v59_dependents to collections.put(v59_dependents, v59_dep_key, push(v59_dep_list, v59_entry.key))
                    end
                end
            end
        end
        set v59_queue to []
        for each v59_entry in v59_entries
            if collections.get(v59_indegree, v59_entry.key).value is 0 then
                set v59_queue to push(v59_queue, v59_entry.key)
            end
        end
        set v59_qi to 0
        set v59_order to []
        while v59_qi < length(v59_queue)
            set v59_key to v59_queue[v59_qi]
            set v59_qi to v59_qi + 1
            set v59_order to push(v59_order, collections.get(v59_refs, v59_key).value)
            for each v59_dependent in collections.get(v59_dependents, v59_key).value
                set v59_next_degree to collections.get(v59_indegree, v59_dependent).value - 1
                set v59_indegree to collections.put(v59_indegree, v59_dependent, v59_next_degree)
                if v59_next_degree is 0 then
                    set v59_queue to push(v59_queue, v59_dependent)
                end
            end
        end
        set v59_cycles to []
        for each v59_entry in v59_entries
            if collections.get(v59_indegree, v59_entry.key).value > 0 then
                set v59_cycles to push(v59_cycles, v59_entry.ref)
            end
        end
        give back {order: v59_order, cycles: v59_cycles, limited: no}
    end

    to formula_result_bytes(frb_value)
        // Iterative traversal avoids relying on recursive dispatch and keeps
        // deeply nested formula results bounded and linear.
        set frb_total to 0
        set frb_stack to collections.deque()
        set frb_stack to collections.push_right(frb_stack, frb_value)
        while length(frb_stack) > 0
            set frb_pop to collections.pop_right(frb_stack)
            set frb_stack to frb_pop.deque
            set frb_current to frb_pop.value
            if is_text(frb_current) is yes then
                set frb_total to frb_total + length(bytes.from_text(frb_current))
            else if is_list(frb_current) is yes then
                for each frb_item in frb_current
                    set frb_stack to collections.push_right(frb_stack, frb_item)
                end
            end
        end
        give back frb_total
    end

    to recalculate(v60_sheet)
        set v60_prepared_result to prepare_cells_budgeted(v60_sheet)
        set v60_sheet to v60_prepared_result.sheet
        set v60_budget to v60_prepared_result.budget
        set v60_graph to build_graph(v60_sheet)
        set v60_cells to v60_sheet.cells
        set v60_cell_entries to build_cell_index(v60_cells)
        set v60_order_entries to build_order_index(v60_graph.order)
        set v60_values to []
        set v60_updates to []
        set v60_output_bytes to 0
        set v60_output_limited to no
        for each v60_ref in v60_graph.order
            set v60_key to cell_key_for_ref(v60_ref)
            set v60_index to cell_index_for_key(v60_cell_entries, v60_key)
            if v60_index >= 0 then
                set v60_cell to v60_cells[v60_index]
                set v60_value to ERROR_NUM
                if v60_output_limited is yes then
                    set v60_value to ERROR_NUM
                else if v60_cell.limited is no then
                    set v60_eval to evaluate_rpn_indexed_budgeted(v60_cell.rpn, v60_sheet, v60_cell_entries, v60_order_entries, v60_values, v60_cells, v60_budget)
                    set v60_budget to v60_eval.budget
                    set v60_value to v60_eval.value
                    if v60_eval.limited is yes then
                        set v60_output_limited to yes
                        set v60_value to ERROR_NUM
                    else if v60_cell.parse_ok is yes then
                        set v60_value_bytes to formula_result_bytes(v60_value)
                        if v60_output_bytes + v60_value_bytes > MAX_RECALC_RESULT_BYTES then
                            set v60_output_limited to yes
                            set v60_value to ERROR_NUM
                        else
                            set v60_output_bytes to v60_output_bytes + v60_value_bytes
                        end
                    end
                end
                set v60_values to push(v60_values, v60_value)
                set v60_updates to push(v60_updates, {index: v60_index, value: v60_value})
            end
        end
        set v60_cycle_value to ERROR_CYCLE
        if v60_graph.limited is yes then
            set v60_cycle_value to ERROR_NUM
            for each v60_cell in v60_cells
                if is_formula_input(v60_cell.input) is yes and v60_cell.parse_ok is yes then
                    set v60_updates to push(v60_updates, {index: cell_index_for_key(v60_cell_entries, cell_key(v60_cell.row, v60_cell.col)), value: ERROR_NUM})
                end
            end
        end
        for each v60_ref in v60_graph.cycles
            set v60_key to cell_key_for_ref(v60_ref)
            set v60_index to cell_index_for_key(v60_cell_entries, v60_key)
            if v60_index >= 0 then
                set v60_updates to push(v60_updates, {index: v60_index, value: v60_cycle_value})
            end
        end
        set v60_sheet.cells to apply_cell_updates(v60_cells, v60_updates)
        give back v60_sheet
    end

    to store_input_kind_status(v61a_sheet, v61a_ref, v61a_input, v61a_literal)
        set v61a_position to reference_position(v61a_ref)
        if v61a_position is nothing then
            give back {ok: no, sheet: v61a_sheet, truncated: no, error: "invalid cell reference"}
        end
        if v61a_position.row < 0 or v61a_position.row >= v61a_sheet.rows then
            give back {ok: no, sheet: v61a_sheet, truncated: no, error: "cell row is out of range"}
        end
        if v61a_position.col < 0 or v61a_position.col >= v61a_sheet.cols then
            give back {ok: no, sheet: v61a_sheet, truncated: no, error: "cell column is out of range"}
        end
        set v61a_text to input_text(v61a_input)
        if workbook_text_size(v61a_text) > MAX_CELL_INPUT then
            give back {ok: no, sheet: v61a_sheet, truncated: yes, error: "cell input is too long (limit " + to_text(MAX_CELL_INPUT) + " bytes)"}
        end
        set v61a_cell to find_cell(v61a_sheet, v61a_position.row, v61a_position.col)
        if v61a_cell is nothing then
            if length(v61a_sheet.cells) >= MAX_SHEET_CELLS then
                give back {ok: no, sheet: v61a_sheet, truncated: no, error: "sheet cell limit reached"}
            end
            set v61a_new_cell to {row: v61a_position.row, col: v61a_position.col, input: v61a_text, value: nothing, rpn: [], deps: [], parse_ok: no, literal: v61a_literal}
            set v61a_sheet.cells to insert_cell_sorted(v61a_sheet.cells, v61a_new_cell)
        else
            set v61a_replacement to {row: v61a_cell.row, col: v61a_cell.col, input: v61a_text, value: nothing, rpn: [], deps: [], parse_ok: no, literal: v61a_literal}
            set v61a_sheet to replace_cell_record(v61a_sheet, v61a_position.row, v61a_position.col, v61a_replacement)
        end
        give back {ok: yes, sheet: v61a_sheet, truncated: no, error: ""}
    end

    to store_input_status(v61b_sheet, v61b_ref, v61b_input)
        give back store_input_kind_status(v61b_sheet, v61b_ref, v61b_input, no)
    end

    to store_input(v61_sheet, v61_ref, v61_input)
        set v61_result to store_input_kind_status(v61_sheet, v61_ref, v61_input, no)
        give back v61_result.sheet
    end

    to store_input_literal_status(v61c_sheet, v61c_ref, v61c_input)
        give back store_input_kind_status(v61c_sheet, v61c_ref, v61c_input, yes)
    end

    to set_cell(v62_sheet, v62_ref, v62_input)
        set v62_result to store_input_status(v62_sheet, v62_ref, v62_input)
        if v62_result.ok is no then
            give back v62_sheet
        end
        give back recalculate(v62_result.sheet)
    end

    to set_cell_at(v63_sheet, v63_row, v63_col, v63_input)
        give back set_cell(v63_sheet, position_to_ref(v63_row, v63_col), v63_input)
    end

    to clear_cell(v64_sheet, v64_ref)
        set v64_position to reference_position(v64_ref)
        if v64_position is nothing then
            give back v64_sheet
        end
        set v64_out to []
        for each v64_cell in v64_sheet.cells
            if v64_cell.row is not v64_position.row or v64_cell.col is not v64_position.col then
                set v64_out to push(v64_out, v64_cell)
            end
        end
        set v64_sheet.cells to v64_out
        give back recalculate(v64_sheet)
    end

    to get_cell(v65_sheet, v65_ref)
        give back find_cell_by_ref(v65_sheet, v65_ref)
    end

    to get_value(v66_sheet, v66_ref)
        give back cell_value(v66_sheet, v66_ref)
    end

    to get_input(v67_sheet, v67_ref)
        set v67_cell to find_cell_by_ref(v67_sheet, v67_ref)
        if v67_cell is nothing then
            give back ""
        end
        give back v67_cell.input
    end

    to has_cell(v68_sheet, v68_ref)
        give back find_cell_by_ref(v68_sheet, v68_ref) is not nothing
    end

    to used_bounds(v69_sheet)
        set v69_min_row to -1
        set v69_max_row to -1
        set v69_min_col to -1
        set v69_max_col to -1
        for each v69_cell in v69_sheet.cells
            if trim(v69_cell.input) is not "" then
                if v69_min_row < 0 or v69_cell.row < v69_min_row then
                    set v69_min_row to v69_cell.row
                end
                if v69_max_row < 0 or v69_cell.row > v69_max_row then
                    set v69_max_row to v69_cell.row
                end
                if v69_min_col < 0 or v69_cell.col < v69_min_col then
                    set v69_min_col to v69_cell.col
                end
                if v69_max_col < 0 or v69_cell.col > v69_max_col then
                    set v69_max_col to v69_cell.col
                end
            end
        end
        if v69_max_row < 0 then
            give back {min_row: 0, max_row: -1, min_col: 0, max_col: -1, rows: 0, cols: 0}
        end
        give back {min_row: v69_min_row, max_row: v69_max_row, min_col: v69_min_col, max_col: v69_max_col, rows: v69_max_row - v69_min_row + 1, cols: v69_max_col - v69_min_col + 1}
    end

    to topological_order(v70_sheet)
        set v70_sheet to recalculate(v70_sheet)
        set v70_graph to build_graph(v70_sheet)
        give back {order: v70_graph.order, cycles: v70_graph.cycles}
    end

    // ---- CSV import and export ------------------------------------------
    to csv_delimiter_error(cde_value)
        if is_text(cde_value) is no then
            give back "delimiter must be text"
        end
        if length(cde_value) is not 1 then
            give back "delimiter must be exactly one character"
        end
        if is_ascii_text(cde_value) is no then
            give back "delimiter must be printable ASCII"
        end
        set cde_bytes to bytes.from_text(cde_value)
        if length(cde_bytes) is not 1 then
            give back "delimiter must be exactly one character"
        end
        set cde_code to cde_bytes[0]
        if cde_value is "\"" then
            give back "delimiter must not be a quote"
        end
        if cde_value is "\r" or cde_value is "\n" then
            give back "delimiter must not be a line break"
        end
        if cde_code is not 9 then
            if cde_code < 32 or cde_code > 126 then
                give back "delimiter must not be a control character"
            end
        end
        give back ""
    end

    to csv_delimiter_or_default(cdd_value)
        if csv_delimiter_error(cdd_value) is "" then
            give back cdd_value
        end
        give back CSV_DELIMITER
    end

    to csv_codepoint_first(cp1_text)
        if is_text(cp1_text) is no then
            give back -1
        end
        if cp1_text is "" then
            give back -1
        end
        set cp1_raw to bytes.from_text(cp1_text)
        set cp1_n to length(cp1_raw)
        if cp1_n <= 0 then
            give back -1
        end
        set cp1_b0 to cp1_raw[0]
        if cp1_b0 < 128 then
            give back cp1_b0
        end
        if cp1_b0 >= 194 and cp1_b0 <= 223 then
            if cp1_n < 2 then
                give back -1
            end
            set cp1_b1 to cp1_raw[1]
            if cp1_b1 < 128 or cp1_b1 > 191 then
                give back -1
            end
            give back (cp1_b0 - 192) * 64 + (cp1_b1 - 128)
        end
        if cp1_b0 >= 224 and cp1_b0 <= 239 then
            if cp1_n < 3 then
                give back -1
            end
            set cp1_b1 to cp1_raw[1]
            set cp1_b2 to cp1_raw[2]
            if cp1_b1 < 128 or cp1_b1 > 191 then
                give back -1
            end
            if cp1_b2 < 128 or cp1_b2 > 191 then
                give back -1
            end
            set cp1_code to (cp1_b0 - 224) * 4096 + (cp1_b1 - 128) * 64 + (cp1_b2 - 128)
            if cp1_code < 2048 then
                give back -1
            end
            if cp1_code >= 55296 and cp1_code <= 57343 then
                give back -1
            end
            give back cp1_code
        end
        if cp1_b0 >= 240 and cp1_b0 <= 244 then
            if cp1_n < 4 then
                give back -1
            end
            set cp1_b1 to cp1_raw[1]
            set cp1_b2 to cp1_raw[2]
            set cp1_b3 to cp1_raw[3]
            if cp1_b1 < 128 or cp1_b1 > 191 then
                give back -1
            end
            if cp1_b2 < 128 or cp1_b2 > 191 then
                give back -1
            end
            if cp1_b3 < 128 or cp1_b3 > 191 then
                give back -1
            end
            set cp1_code to (cp1_b0 - 240) * 262144 + (cp1_b1 - 128) * 4096 + (cp1_b2 - 128) * 64 + (cp1_b3 - 128)
            if cp1_code < 65536 or cp1_code > 1114111 then
                give back -1
            end
            give back cp1_code
        end
        give back -1
    end

    to unicode_format_dangerous(ufd_code)
        if ufd_code < 0 then
            give back no
        end
        if ufd_code is 1564 then
            give back yes
        end
        if ufd_code is 6158 then
            give back yes
        end
        if ufd_code >= 8203 and ufd_code <= 8207 then
            give back yes
        end
        if ufd_code is 8232 or ufd_code is 8233 then
            give back yes
        end
        if ufd_code >= 8234 and ufd_code <= 8238 then
            give back yes
        end
        if ufd_code >= 8288 and ufd_code <= 8303 then
            give back yes
        end
        if ufd_code is 65279 then
            give back yes
        end
        if ufd_code >= 65529 and ufd_code <= 65531 then
            give back yes
        end
        if ufd_code >= 917504 and ufd_code <= 917631 then
            give back yes
        end
        give back no
    end

    to csv_code_dangerous(ccd_code)
        if ccd_code < 0 then
            give back no
        end
        if ccd_code < 32 or ccd_code is 127 then
            give back yes
        end
        if ccd_code >= 128 and ccd_code <= 159 then
            give back yes
        end
        if unicode_format_dangerous(ccd_code) is yes then
            give back yes
        end
        give back no
    end

    to csv_char_ignorable(cci_ch)
        if is_text(cci_ch) is no then
            give back no
        end
        if cci_ch is "" then
            give back no
        end
        if cci_ch is "\u0000" or cci_ch is "\ufeff" or cci_ch is "\u200b" or cci_ch is "\u200c" or cci_ch is "\u200d" then
            give back yes
        end
        if trim(cci_ch) is "" then
            give back yes
        end
        set cci_code to csv_codepoint_first(cci_ch)
        if cci_code < 0 then
            give back yes
        end
        if csv_code_dangerous(cci_code) is yes then
            give back yes
        end
        give back no
    end

    to csv_dangerous_prefix(v71a_text)
        if is_text(v71a_text) is no then
            give back no
        end
        if v71a_text is "" then
            give back no
        end
        set v71a_first to text.slice(v71a_text, 0, 1)
        if v71a_first is "=" or v71a_first is "+" or v71a_first is "-" or v71a_first is "@" then
            give back yes
        end
        if csv_code_dangerous(csv_codepoint_first(v71a_first)) is yes then
            give back yes
        end
        set v71a_i to 0
        // Scan the full bounded field: a fixed prefix window would let an
        // attacker hide a formula trigger behind more ignorable characters.
        while v71a_i < length(v71a_text) and csv_char_ignorable(text.slice(v71a_text, v71a_i, 1)) is yes
            set v71a_i to v71a_i + 1
        end
        if v71a_i < length(v71a_text) then
            set v71a_stripped_first to text.slice(v71a_text, v71a_i, 1)
            if v71a_stripped_first is "=" or v71a_stripped_first is "+" or v71a_stripped_first is "-" or v71a_stripped_first is "@" then
                give back yes
            end
        end
        give back no
    end

    to csv_neutralize_text(v71b_text)
        set v71b_out to to_text(v71b_text)
        if csv_dangerous_prefix(v71b_out) is yes then
            give back "'" + v71b_out
        end
        if starts_with(v71b_out, "'") then
            give back "'" + v71b_out
        end
        give back v71b_out
    end

    to csv_restore_text(crt_value)
        if is_text(crt_value) is no then
            give back crt_value
        end
        if starts_with(crt_value, "''") then
            give back text.slice(crt_value, 1, length(crt_value) - 1)
        end
        give back crt_value
    end

    to csv_import_is_literal(crt_value)
        if is_text(crt_value) is no then
            give back no
        end
        if starts_with(crt_value, "'") then
            give back yes
        end
        give back no
    end

    to csv_import_literal_text(crt_value)
        if is_text(crt_value) is no then
            give back crt_value
        end
        if starts_with(crt_value, "'") then
            give back text.slice(crt_value, 1, length(crt_value) - 1)
        end
        give back crt_value
    end

    to csv_escape_delimited(ced_value, ced_delimiter)
        set ced_out to format_value(ced_value)
        set ced_needs_quotes to contains(ced_out, "\"") or contains(ced_out, "\n") or contains(ced_out, "\r")
        if is_text(ced_delimiter) and ced_delimiter is not "" then
            if contains(ced_out, ced_delimiter) then
                set ced_needs_quotes to yes
            end
        end
        if ced_needs_quotes is yes then
            set ced_out to text.replace(ced_out, "\"", "\"\"")
            give back "\"" + ced_out + "\""
        end
        give back ced_out
    end

    to csv_escape(v71_value)
        give back csv_escape_delimited(v71_value, CSV_DELIMITER)
    end

    to export_value(v72_cell, v72_use_formulas)
        if v72_cell is nothing then
            give back ""
        end
        if v72_use_formulas is yes then
            if is_formula_input(v72_cell.input) then
                give back csv_neutralize_text(v72_cell.input)
            end
            if is_text(v72_cell.value) then
                give back csv_neutralize_text(v72_cell.input)
            end
            give back csv_neutralize_text(format_value(v72_cell.input))
        end
        if is_text(v72_cell.value) then
            give back csv_neutralize_text(format_value(v72_cell.value))
        end
        give back format_value(v72_cell.value)
    end

    to option_record_error(ore_options)
        if ore_options is nothing then
            give back ""
        end
        if is_record(ore_options) is no then
            give back "options must be an object"
        end
        give back ""
    end

    to export_bounds(v73a_sheet, v73a_options)
        set v73a_opts to v73a_options
        if v73a_opts is nothing then
            set v73a_opts to {}
        end
        if is_record(v73a_opts) is no then
            set v73a_opts to {}
        end
        set v73a_start_row to 0
        set v73a_start_col to 0
        set v73a_used to used_bounds(v73a_sheet)
        set v73a_end_row to v73a_used.max_row
        set v73a_end_col to v73a_used.max_col
        if v73a_opts.start_ref is not nothing then
            set v73a_position to reference_position(v73a_opts.start_ref)
            if v73a_position is not nothing then
                set v73a_start_row to v73a_position.row
                set v73a_start_col to v73a_position.col
            end
        end
        if v73a_opts.end_ref is not nothing then
            set v73a_position to reference_position(v73a_opts.end_ref)
            if v73a_position is not nothing then
                set v73a_end_row to v73a_position.row
                set v73a_end_col to v73a_position.col
            end
        end
        give back {start_row: v73a_start_row, start_col: v73a_start_col, end_row: v73a_end_row, end_col: v73a_end_col}
    end

    to export_area_too_large(v73b_sheet, v73b_options)
        if option_record_error(v73b_options) is not "" then
            give back no
        end
        set v73b_bounds to export_bounds(v73b_sheet, v73b_options)
        if v73b_bounds.end_row < v73b_bounds.start_row or v73b_bounds.end_col < v73b_bounds.start_col then
            give back no
        end
        set v73b_area to (v73b_bounds.end_row - v73b_bounds.start_row + 1) * (v73b_bounds.end_col - v73b_bounds.start_col + 1)
        give back v73b_area > MAX_EXPORT_CELLS
    end

    to export_csv_status(v73_sheet, v73_options)
        set v73_option_error to option_record_error(v73_options)
        if v73_option_error is not "" then
            give back {ok: no, text: "", error: v73_option_error}
        end
        set v73_opts to v73_options
        if v73_opts is nothing then
            set v73_opts to {}
        end
        set v73_use_formulas to no
        if v73_opts.formulas is yes then
            set v73_use_formulas to yes
        end
        set v73_delimiter to CSV_DELIMITER
        if v73_opts.delimiter is not nothing then
            if csv_delimiter_error(v73_opts.delimiter) is not "" then
                give back {ok: no, text: "", error: csv_delimiter_error(v73_opts.delimiter)}
            end
            set v73_delimiter to csv_delimiter_or_default(v73_opts.delimiter)
        end
        set v73_used to used_bounds(v73_sheet)
        if v73_used.max_row < 0 then
            give back {ok: yes, text: "", error: ""}
        end
        set v73_bounds to export_bounds(v73_sheet, v73_opts)
        set v73_start_row to v73_bounds.start_row
        set v73_start_col to v73_bounds.start_col
        set v73_end_row to v73_bounds.end_row
        set v73_end_col to v73_bounds.end_col
        if v73_end_row < v73_start_row or v73_end_col < v73_start_col then
            give back {ok: no, text: "", error: "export end must not precede export start"}
        end
        if export_area_too_large(v73_sheet, v73_opts) then
            give back {ok: no, text: "", error: "sheet area exceeds " + to_text(MAX_EXPORT_CELLS) + " cells"}
        end
        set v73_cell_entries to build_cell_index(v73_sheet.cells)
        set v73_lines to []
        set v73_bytes to 0
        for each v73_row from v73_start_row to v73_end_row
            set v73_cells to []
            for each v73_col from v73_start_col to v73_end_col
                set v73_index to cell_index_for_key(v73_cell_entries, cell_key(v73_row, v73_col))
                set v73_cell to nothing
                if v73_index >= 0 then
                    set v73_cell to v73_sheet.cells[v73_index]
                end
                set v73_escaped to csv_escape_delimited(export_value(v73_cell, v73_use_formulas), v73_delimiter)
                set v73_bytes to v73_bytes + length(bytes.from_text(v73_escaped))
                if v73_col < v73_end_col then
                    set v73_bytes to v73_bytes + length(bytes.from_text(v73_delimiter))
                end
                if v73_bytes > MAX_EXPORT_BYTES then
                    give back {ok: no, text: "", error: "sheet export exceeds " + to_text(MAX_EXPORT_BYTES) + " bytes"}
                end
                set v73_cells to push(v73_cells, v73_escaped)
            end
            if v73_row < v73_end_row then
                set v73_bytes to v73_bytes + 1
                if v73_bytes > MAX_EXPORT_BYTES then
                    give back {ok: no, text: "", error: "sheet export exceeds " + to_text(MAX_EXPORT_BYTES) + " bytes"}
                end
            end
            set v73_lines to push(v73_lines, text.join(v73_cells, v73_delimiter))
        end
        give back {ok: yes, text: text.join(v73_lines, "\n"), error: ""}
    end

    to export_csv_options(v73_sheet, v73_options)
        set v73_result to export_csv_status(v73_sheet, v73_options)
        if v73_result.ok is no then
            give back nothing
        end
        give back v73_result.text
    end

    to export_csv(v74_sheet)
        give back export_csv_options(v74_sheet, {})
    end

    to csv_rows_to_sheet_mode_status(crs_rows, crs_allow_formulas)
        if is_list(crs_rows) is no then
            give back {ok: no, sheet: nothing, error: "CSV rows must be a list"}
        end
        set crs_row_count to length(crs_rows)
        set crs_col_count to 0
        for each crs_row in crs_rows
            if is_list(crs_row) is no then
                give back {ok: no, sheet: nothing, error: "CSV row must be a list"}
            end
            if length(crs_row) > crs_col_count then
                set crs_col_count to length(crs_row)
            end
        end
        if crs_row_count > MAX_SHEET_ROWS then
            give back {ok: no, sheet: nothing, error: "CSV rows exceed limit (" + to_text(MAX_SHEET_ROWS) + ")"}
        end
        if crs_col_count > MAX_SHEET_COLS then
            give back {ok: no, sheet: nothing, error: "CSV columns exceed limit (" + to_text(MAX_SHEET_COLS) + ")"}
        end
        set crs_field_count to 0
        for each crs_budget_row in crs_rows
            set crs_field_count to crs_field_count + length(crs_budget_row)
            if crs_field_count > MAX_SHEET_CELLS then
                give back {ok: no, sheet: nothing, error: "CSV cells exceed limit (" + to_text(MAX_SHEET_CELLS) + ")"}
            end
        end
        set crs_rows_count to crs_row_count
        set crs_cols_count to crs_col_count
        if crs_rows_count < DEFAULT_ROWS then
            set crs_rows_count to DEFAULT_ROWS
        end
        if crs_cols_count < DEFAULT_COLS then
            set crs_cols_count to DEFAULT_COLS
        end
        set crs_sheet to create_sheet(crs_rows_count, crs_cols_count)
        set crs_row_index to 0
        for each crs_row in crs_rows
            set crs_col_index to 0
            for each crs_value in crs_row
                if is_text(crs_value) and workbook_text_size(crs_value) > MAX_CELL_INPUT then
                    give back {ok: no, sheet: nothing, error: "CSV cell input is too long (limit " + to_text(MAX_CELL_INPUT) + " bytes)"}
                end
                set crs_literal to no
                set crs_restored to crs_value
                if is_text(crs_value) and starts_with(crs_value, "''") then
                    set crs_restored to text.slice(crs_value, 1, length(crs_value) - 1)
                else if is_text(crs_value) and starts_with(crs_value, "'") then
                    set crs_literal to yes
                    set crs_restored to text.slice(crs_value, 1, length(crs_value) - 1)
                else if crs_allow_formulas is no and is_text(crs_value) and csv_dangerous_prefix(crs_value) is yes then
                    set crs_literal to yes
                    set crs_restored to crs_value
                else
                    set crs_restored to csv_restore_text(crs_value)
                end
                if to_text(crs_restored) is not "" then
                    set crs_ref to position_to_ref(crs_row_index, crs_col_index)
                    if crs_literal is yes then
                        set crs_stored to store_input_literal_status(crs_sheet, crs_ref, crs_restored)
                    else
                        set crs_stored to store_input_status(crs_sheet, crs_ref, crs_restored)
                    end
                    if crs_stored.ok is no then
                        give back {ok: no, sheet: nothing, error: crs_stored.error}
                    end
                    set crs_sheet to crs_stored.sheet
                end
                set crs_col_index to crs_col_index + 1
            end
            set crs_row_index to crs_row_index + 1
        end
        give back {ok: yes, sheet: recalculate(crs_sheet), error: ""}
    end

    to csv_rows_to_sheet_status(csr_rows)
        give back csv_rows_to_sheet_mode_status(csr_rows, no)
    end

    to csv_rows_to_sheet(csr_rows)
        set csr_mode to csv_rows_to_sheet_mode_status(csr_rows, no)
        if csr_mode.ok is no then
            give back nothing
        end
        give back csr_mode.sheet
    end

    to csv_field_budget_error(cfb_row_len, cfb_total)
        if is_finite_number(cfb_row_len) is no or is_finite_number(cfb_total) is no then
            give back "CSV budget input is invalid"
        end
        if floor(cfb_row_len) is not cfb_row_len or floor(cfb_total) is not cfb_total then
            give back "CSV budget input is invalid"
        end
        if cfb_row_len < 0 or cfb_total < 0 then
            give back "CSV budget input is invalid"
        end
        if cfb_row_len > MAX_SHEET_COLS then
            give back "CSV columns exceed limit (" + to_text(MAX_SHEET_COLS) + ")"
        end
        if cfb_total > MAX_SHEET_CELLS then
            give back "CSV cells exceed limit (" + to_text(MAX_SHEET_CELLS) + ")"
        end
        give back ""
    end

    to csv_row_budget_error(crb_row_count)
        if is_finite_number(crb_row_count) is no then
            give back "CSV budget input is invalid"
        end
        if floor(crb_row_count) is not crb_row_count then
            give back "CSV budget input is invalid"
        end
        if crb_row_count < 0 then
            give back "CSV budget input is invalid"
        end
        if crb_row_count > MAX_SHEET_ROWS then
            give back "CSV rows exceed limit (" + to_text(MAX_SHEET_ROWS) + ")"
        end
        give back ""
    end

    to csv_preflight_budget_error(cpb_text, cpb_delimiter)
        if is_text(cpb_text) is no then
            give back "CSV input must be text"
        end
        set cpb_delimiter_error to csv_delimiter_error(cpb_delimiter)
        if cpb_delimiter_error is not "" then
            give back cpb_delimiter_error
        end
        if length(bytes.from_text(cpb_text)) > MAX_CSV_BYTES then
            give back "CSV input is too large (limit " + to_text(MAX_CSV_BYTES) + " bytes)"
        end
        // Single-pass bounded scanner for both quoted and unquoted input.
        // Never call text.split on attacker-controlled CSV: a small comma- or
        // newline-only payload can materialize millions of strings before the
        // row/column/cell limits are checked.
        set cpb_raw to bytes.from_text(cpb_text)
        set cpb_n to length(cpb_raw)
        set cpb_delim_byte to bytes.from_text(cpb_delimiter)[0]
        set cpb_row_len to 0
        set cpb_total_fields to 0
        set cpb_row_count to 0
        set cpb_field_chars to 0
        set cpb_in_quotes to no
        set cpb_just_closed to no
        set cpb_record_started to no
        set cpb_skip_lf to no
        set cpb_i to 0
        while cpb_i < cpb_n
            set cpb_b to cpb_raw[cpb_i]
            if cpb_in_quotes is yes then
                set cpb_record_started to yes
                if cpb_b is 34 then
                    if cpb_i + 1 < cpb_n then
                        if cpb_raw[cpb_i + 1] is 34 then
                            set cpb_field_chars to cpb_field_chars + 2
                            if cpb_field_chars > MAX_CELL_INPUT then
                                give back "CSV field is too long (limit " + to_text(MAX_CELL_INPUT) + " characters)"
                            end
                            set cpb_i to cpb_i + 2
                        else
                            set cpb_in_quotes to no
                            set cpb_just_closed to yes
                            set cpb_i to cpb_i + 1
                        end
                    else
                        set cpb_in_quotes to no
                        set cpb_just_closed to yes
                        set cpb_i to cpb_i + 1
                    end
                else
                    set cpb_field_chars to cpb_field_chars + 1
                    if cpb_field_chars > MAX_CELL_INPUT then
                        give back "CSV field is too long (limit " + to_text(MAX_CELL_INPUT) + " characters)"
                    end
                    set cpb_i to cpb_i + 1
                end
            else if cpb_skip_lf is yes and cpb_b is 10 then
                set cpb_skip_lf to no
                set cpb_i to cpb_i + 1
            else
                set cpb_skip_lf to no
                if cpb_just_closed is yes then
                    if cpb_b is cpb_delim_byte then
                        set cpb_err to csv_field_budget_error(cpb_row_len + 1, cpb_total_fields + 1)
                        if cpb_err is not "" then
                            give back cpb_err
                        end
                        set cpb_row_len to cpb_row_len + 1
                        set cpb_total_fields to cpb_total_fields + 1
                        set cpb_field_chars to 0
                        set cpb_just_closed to no
                        set cpb_record_started to yes
                        set cpb_i to cpb_i + 1
                    else if cpb_b is 13 or cpb_b is 10 then
                        set cpb_err to csv_field_budget_error(cpb_row_len + 1, cpb_total_fields + 1)
                        if cpb_err is not "" then
                            give back cpb_err
                        end
                        set cpb_err to csv_row_budget_error(cpb_row_count + 1)
                        if cpb_err is not "" then
                            give back cpb_err
                        end
                        set cpb_row_len to 0
                        set cpb_total_fields to cpb_total_fields + 1
                        set cpb_row_count to cpb_row_count + 1
                        set cpb_field_chars to 0
                        set cpb_just_closed to no
                        set cpb_record_started to no
                        if cpb_b is 13 then
                            set cpb_skip_lf to yes
                        end
                        set cpb_i to cpb_i + 1
                    else
                        set cpb_field_chars to cpb_field_chars + 1
                        if cpb_field_chars > MAX_CELL_INPUT then
                            give back "CSV field is too long (limit " + to_text(MAX_CELL_INPUT) + " characters)"
                        end
                        set cpb_just_closed to no
                        set cpb_record_started to yes
                        set cpb_i to cpb_i + 1
                    end
                else if cpb_b is cpb_delim_byte then
                    set cpb_err to csv_field_budget_error(cpb_row_len + 1, cpb_total_fields + 1)
                    if cpb_err is not "" then
                        give back cpb_err
                    end
                    set cpb_row_len to cpb_row_len + 1
                    set cpb_total_fields to cpb_total_fields + 1
                    set cpb_field_chars to 0
                    set cpb_record_started to yes
                    set cpb_i to cpb_i + 1
                else if cpb_b is 13 or cpb_b is 10 then
                    set cpb_err to csv_field_budget_error(cpb_row_len + 1, cpb_total_fields + 1)
                    if cpb_err is not "" then
                        give back cpb_err
                    end
                    set cpb_err to csv_row_budget_error(cpb_row_count + 1)
                    if cpb_err is not "" then
                        give back cpb_err
                    end
                    set cpb_row_len to 0
                    set cpb_total_fields to cpb_total_fields + 1
                    set cpb_row_count to cpb_row_count + 1
                    set cpb_field_chars to 0
                    set cpb_record_started to no
                    if cpb_b is 13 then
                        set cpb_skip_lf to yes
                    end
                    set cpb_i to cpb_i + 1
                else if cpb_b is 34 then
                    set cpb_record_started to yes
                    if cpb_field_chars is 0 then
                        set cpb_in_quotes to yes
                    else
                        set cpb_field_chars to cpb_field_chars + 1
                        if cpb_field_chars > MAX_CELL_INPUT then
                            give back "CSV field is too long (limit " + to_text(MAX_CELL_INPUT) + " characters)"
                        end
                    end
                    set cpb_i to cpb_i + 1
                else
                    set cpb_record_started to yes
                    set cpb_field_chars to cpb_field_chars + 1
                    if cpb_field_chars > MAX_CELL_INPUT then
                        give back "CSV field is too long (limit " + to_text(MAX_CELL_INPUT) + " characters)"
                    end
                    set cpb_i to cpb_i + 1
                end
            end
        end
        if cpb_in_quotes is yes then
            if cpb_record_started is yes or cpb_field_chars > 0 or cpb_row_len > 0 then
                set cpb_err to csv_field_budget_error(cpb_row_len + 1, cpb_total_fields + 1)
                if cpb_err is not "" then
                    give back cpb_err
                end
                set cpb_err to csv_row_budget_error(cpb_row_count + 1)
                if cpb_err is not "" then
                    give back cpb_err
                end
            end
        else if cpb_just_closed is yes then
            set cpb_err to csv_field_budget_error(cpb_row_len + 1, cpb_total_fields + 1)
            if cpb_err is not "" then
                give back cpb_err
            end
            set cpb_err to csv_row_budget_error(cpb_row_count + 1)
            if cpb_err is not "" then
                give back cpb_err
            end
        else if cpb_record_started is yes or cpb_field_chars > 0 or cpb_row_len > 0 then
            set cpb_err to csv_field_budget_error(cpb_row_len + 1, cpb_total_fields + 1)
            if cpb_err is not "" then
                give back cpb_err
            end
            set cpb_err to csv_row_budget_error(cpb_row_count + 1)
            if cpb_err is not "" then
                give back cpb_err
            end
        end
        give back ""
    end

    to parse_csv_delimited_status(pcd_text, pcd_delimiter)
        if is_text(pcd_text) is no then
            give back {ok: no, rows: [], error: "CSV input must be text"}
        end
        if length(bytes.from_text(pcd_text)) > MAX_CSV_BYTES then
            give back {ok: no, rows: [], error: "CSV input is too large (limit " + to_text(MAX_CSV_BYTES) + " bytes)"}
        end
        set pcd_delim_error to csv_delimiter_error(pcd_delimiter)
        if pcd_delim_error is not "" then
            give back {ok: no, rows: [], error: pcd_delim_error}
        end
        set pcd_preflight_error to csv_preflight_budget_error(pcd_text, pcd_delimiter)
        if pcd_preflight_error is not "" then
            give back {ok: no, rows: [], error: pcd_preflight_error}
        end
        set pcd_rows to collections.deque()
        set pcd_row to collections.deque()
        set pcd_chunks to csv_text_builder_new()
        set pcd_field_len to 0
        set pcd_total_fields to 0
        set pcd_in_quotes to no
        set pcd_just_closed to no
        set pcd_record_started to no
        set pcd_skip_lf to no
        set pcd_error to ""
        set pcd_i to 0
        set pcd_len to length(pcd_text)
        while pcd_i < pcd_len
            set pcd_ch to text.slice(pcd_text, pcd_i, 1)
            if pcd_in_quotes is yes then
                set pcd_record_started to yes
                if pcd_ch is "\"" then
                    set pcd_double to no
                    if pcd_i + 1 < pcd_len then
                        if text.slice(pcd_text, pcd_i + 1, 1) is "\"" then
                            set pcd_double to yes
                        end
                    end
                    if pcd_double is yes then
                        set pcd_chunks to csv_text_builder_push(pcd_chunks, "\"")
                        set pcd_field_len to pcd_field_len + 1
                        if pcd_field_len > MAX_CELL_INPUT then
                            give back {ok: no, rows: [], error: "CSV field is too long (limit " + to_text(MAX_CELL_INPUT) + " characters)"}
                        end
                        set pcd_i to pcd_i + 2
                    else
                        set pcd_in_quotes to no
                        set pcd_just_closed to yes
                        set pcd_i to pcd_i + 1
                    end
                else
                    set pcd_chunks to csv_text_builder_push(pcd_chunks, pcd_ch)
                    set pcd_field_len to pcd_field_len + 1
                    if pcd_field_len > MAX_CELL_INPUT then
                        give back {ok: no, rows: [], error: "CSV field is too long (limit " + to_text(MAX_CELL_INPUT) + " characters)"}
                    end
                    set pcd_i to pcd_i + 1
                end
            else if pcd_skip_lf is yes and pcd_ch is "\n" then
                set pcd_skip_lf to no
                set pcd_i to pcd_i + 1
            else
                set pcd_skip_lf to no
                if pcd_just_closed is yes then
                    if pcd_ch is pcd_delimiter then
                        set pcd_budget_error to csv_field_budget_error(length(pcd_row) + 1, pcd_total_fields + 1)
                        if pcd_budget_error is not "" then
                            give back {ok: no, rows: [], error: pcd_budget_error}
                        end
                        set pcd_row to list_deque_push(pcd_row, csv_text_builder_finish(pcd_chunks))
                        set pcd_total_fields to pcd_total_fields + 1
                        set pcd_chunks to csv_text_builder_new()
                        set pcd_field_len to 0
                        set pcd_just_closed to no
                        set pcd_record_started to yes
                        set pcd_i to pcd_i + 1
                    else if pcd_ch is "\r" or pcd_ch is "\n" then
                        set pcd_budget_error to csv_field_budget_error(length(pcd_row) + 1, pcd_total_fields + 1)
                        if pcd_budget_error is not "" then
                            give back {ok: no, rows: [], error: pcd_budget_error}
                        end
                        set pcd_row_budget to csv_row_budget_error(length(pcd_rows) + 1)
                        if pcd_row_budget is not "" then
                            give back {ok: no, rows: [], error: pcd_row_budget}
                        end
                        set pcd_row to list_deque_push(pcd_row, csv_text_builder_finish(pcd_chunks))
                        set pcd_total_fields to pcd_total_fields + 1
                        set pcd_chunks to csv_text_builder_new()
                        set pcd_field_len to 0
                        set pcd_rows to list_deque_push(pcd_rows, list_deque_to_list(pcd_row))
                        set pcd_row to collections.deque()
                        set pcd_just_closed to no
                        set pcd_record_started to no
                        if pcd_ch is "\r" then
                            set pcd_skip_lf to yes
                        end
                        set pcd_i to pcd_i + 1
                    else
                        if pcd_error is "" then
                            set pcd_error to "unexpected character after closing quote in CSV"
                        end
                        set pcd_chunks to csv_text_builder_push(pcd_chunks, pcd_ch)
                        set pcd_field_len to pcd_field_len + 1
                        if pcd_field_len > MAX_CELL_INPUT then
                            give back {ok: no, rows: [], error: "CSV field is too long (limit " + to_text(MAX_CELL_INPUT) + " characters)"}
                        end
                        set pcd_just_closed to no
                        set pcd_record_started to yes
                        set pcd_i to pcd_i + 1
                    end
                else if pcd_ch is pcd_delimiter then
                    set pcd_budget_error to csv_field_budget_error(length(pcd_row) + 1, pcd_total_fields + 1)
                    if pcd_budget_error is not "" then
                        give back {ok: no, rows: [], error: pcd_budget_error}
                    end
                    set pcd_row to list_deque_push(pcd_row, csv_text_builder_finish(pcd_chunks))
                    set pcd_total_fields to pcd_total_fields + 1
                    set pcd_chunks to csv_text_builder_new()
                    set pcd_field_len to 0
                    set pcd_record_started to yes
                    set pcd_i to pcd_i + 1
                else if pcd_ch is "\r" then
                    set pcd_budget_error to csv_field_budget_error(length(pcd_row) + 1, pcd_total_fields + 1)
                    if pcd_budget_error is not "" then
                        give back {ok: no, rows: [], error: pcd_budget_error}
                    end
                    set pcd_row_budget to csv_row_budget_error(length(pcd_rows) + 1)
                    if pcd_row_budget is not "" then
                        give back {ok: no, rows: [], error: pcd_row_budget}
                    end
                    set pcd_row to list_deque_push(pcd_row, csv_text_builder_finish(pcd_chunks))
                    set pcd_total_fields to pcd_total_fields + 1
                    set pcd_chunks to csv_text_builder_new()
                    set pcd_field_len to 0
                    set pcd_rows to list_deque_push(pcd_rows, list_deque_to_list(pcd_row))
                    set pcd_row to collections.deque()
                    set pcd_record_started to no
                    set pcd_skip_lf to yes
                    set pcd_i to pcd_i + 1
                else if pcd_ch is "\n" then
                    set pcd_budget_error to csv_field_budget_error(length(pcd_row) + 1, pcd_total_fields + 1)
                    if pcd_budget_error is not "" then
                        give back {ok: no, rows: [], error: pcd_budget_error}
                    end
                    set pcd_row_budget to csv_row_budget_error(length(pcd_rows) + 1)
                    if pcd_row_budget is not "" then
                        give back {ok: no, rows: [], error: pcd_row_budget}
                    end
                    set pcd_row to list_deque_push(pcd_row, csv_text_builder_finish(pcd_chunks))
                    set pcd_total_fields to pcd_total_fields + 1
                    set pcd_chunks to csv_text_builder_new()
                    set pcd_field_len to 0
                    set pcd_rows to list_deque_push(pcd_rows, list_deque_to_list(pcd_row))
                    set pcd_row to collections.deque()
                    set pcd_record_started to no
                    set pcd_i to pcd_i + 1
                else if pcd_ch is "\"" then
                    set pcd_record_started to yes
                    if pcd_field_len is 0 and csv_text_builder_empty(pcd_chunks) is yes then
                        set pcd_in_quotes to yes
                    else
                        if pcd_error is "" then
                            set pcd_error to "unexpected quote in unquoted CSV field"
                        end
                        set pcd_chunks to csv_text_builder_push(pcd_chunks, "\"")
                        set pcd_field_len to pcd_field_len + 1
                        if pcd_field_len > MAX_CELL_INPUT then
                            give back {ok: no, rows: [], error: "CSV field is too long (limit " + to_text(MAX_CELL_INPUT) + " characters)"}
                        end
                    end
                    set pcd_i to pcd_i + 1
                else
                    set pcd_record_started to yes
                    set pcd_chunks to csv_text_builder_push(pcd_chunks, pcd_ch)
                    set pcd_field_len to pcd_field_len + 1
                    if pcd_field_len > MAX_CELL_INPUT then
                        give back {ok: no, rows: [], error: "CSV field is too long (limit " + to_text(MAX_CELL_INPUT) + " characters)"}
                    end
                    set pcd_i to pcd_i + 1
                end
            end
        end
        if pcd_in_quotes is yes then
            if pcd_record_started is yes or pcd_field_len > 0 or length(pcd_row) > 0 then
                set pcd_budget_error to csv_field_budget_error(length(pcd_row) + 1, pcd_total_fields + 1)
                if pcd_budget_error is not "" then
                    give back {ok: no, rows: [], error: pcd_budget_error}
                end
                set pcd_row_budget to csv_row_budget_error(length(pcd_rows) + 1)
                if pcd_row_budget is not "" then
                    give back {ok: no, rows: [], error: pcd_row_budget}
                end
                set pcd_row to list_deque_push(pcd_row, csv_text_builder_finish(pcd_chunks))
                set pcd_total_fields to pcd_total_fields + 1
                set pcd_rows to list_deque_push(pcd_rows, list_deque_to_list(pcd_row))
            end
            if pcd_error is "" then
                set pcd_error to "unterminated quoted field in CSV"
            end
        else if pcd_just_closed is yes then
            set pcd_budget_error to csv_field_budget_error(length(pcd_row) + 1, pcd_total_fields + 1)
            if pcd_budget_error is not "" then
                give back {ok: no, rows: [], error: pcd_budget_error}
            end
            set pcd_row_budget to csv_row_budget_error(length(pcd_rows) + 1)
            if pcd_row_budget is not "" then
                give back {ok: no, rows: [], error: pcd_row_budget}
            end
            set pcd_row to list_deque_push(pcd_row, csv_text_builder_finish(pcd_chunks))
            set pcd_total_fields to pcd_total_fields + 1
            set pcd_rows to list_deque_push(pcd_rows, list_deque_to_list(pcd_row))
        else if pcd_record_started is yes or pcd_field_len > 0 or length(pcd_row) > 0 then
            set pcd_budget_error to csv_field_budget_error(length(pcd_row) + 1, pcd_total_fields + 1)
            if pcd_budget_error is not "" then
                give back {ok: no, rows: [], error: pcd_budget_error}
            end
            set pcd_row_budget to csv_row_budget_error(length(pcd_rows) + 1)
            if pcd_row_budget is not "" then
                give back {ok: no, rows: [], error: pcd_row_budget}
            end
            set pcd_row to list_deque_push(pcd_row, csv_text_builder_finish(pcd_chunks))
            set pcd_total_fields to pcd_total_fields + 1
            set pcd_rows to list_deque_push(pcd_rows, list_deque_to_list(pcd_row))
        end
        if pcd_error is not "" then
            give back {ok: no, rows: [], error: pcd_error}
        end
        give back {ok: yes, rows: list_deque_to_list(pcd_rows), error: ""}
    end

    to parse_csv_delimited(pcd_text, pcd_delimiter)
        set pcd_result to parse_csv_delimited_status(pcd_text, pcd_delimiter)
        if pcd_result.ok is no then
            give back nothing
        end
        give back pcd_result.rows
    end

    to csv_parse_body(text_value)
        set v76_body to text_value
        if is_text(v76_body) is yes then
            set v76_bom to bytes.text([239, 187, 191])
            if starts_with(v76_body, v76_bom) then
                set v76_body to text.slice(v76_body, 1, length(v76_body) - 1)
            end
        end
        give back v76_body
    end

    to load_csv_with_mode_status(lcm_text_value, lcm_delimiter, lcm_allow_formulas)
        if is_text(lcm_text_value) is yes then
            if length(bytes.from_text(lcm_text_value)) > MAX_CSV_BYTES then
                give back {ok: no, sheet: nothing, error: "CSV input is too large (limit " + to_text(MAX_CSV_BYTES) + " bytes)"}
            end
        end
        set lcm_delim to CSV_DELIMITER
        if lcm_delimiter is not nothing then
            set lcm_delim_error to csv_delimiter_error(lcm_delimiter)
            if lcm_delim_error is not "" then
                give back {ok: no, sheet: nothing, error: lcm_delim_error}
            end
            set lcm_delim to lcm_delimiter
        end
        set lcm_body to csv_parse_body(lcm_text_value)
        set lcm_parsed to parse_csv_delimited_status(lcm_body, lcm_delim)
        if lcm_parsed.ok is no then
            give back {ok: no, sheet: nothing, error: lcm_parsed.error}
        end
        set lcm_result to csv_rows_to_sheet_mode_status(lcm_parsed.rows, lcm_allow_formulas)
        if lcm_result.ok is no then
            give back {ok: no, sheet: nothing, error: lcm_result.error}
        end
        give back {ok: yes, sheet: lcm_result.sheet, error: ""}
    end

    to load_csv_status_options(lco_text_value, lco_options)
        set lco_option_error to option_record_error(lco_options)
        if lco_option_error is not "" then
            give back {ok: no, sheet: nothing, error: lco_option_error}
        end
        set lco_opts to lco_options
        if lco_opts is nothing then
            set lco_opts to {}
        end
        set lco_delim to CSV_DELIMITER
        if lco_opts.delimiter is not nothing then
            set lco_delim to lco_opts.delimiter
        end
        set lco_allow_formulas to no
        if lco_opts.formulas is yes then
            set lco_allow_formulas to yes
        end
        give back load_csv_with_mode_status(lco_text_value, lco_delim, lco_allow_formulas)
    end

    to load_csv(v76_text_value)
        set v76_result to load_csv_with_mode_status(v76_text_value, CSV_DELIMITER, no)
        if v76_result.ok is no then
            give back nothing
        end
        give back v76_result.sheet
    end

    to load_csv_with_delimiter(lcd_text_value, lcd_delimiter)
        set lcd_result to load_csv_with_mode_status(lcd_text_value, lcd_delimiter, no)
        if lcd_result.ok is no then
            give back nothing
        end
        give back lcd_result.sheet
    end

    to workbook_blank(wbl_value)
        if is_text(wbl_value) is no then
            give back yes
        end
        give back trim(wbl_value) is ""
    end

    to json_depth_error(jde_text)
        if is_text(jde_text) is no then
            give back "JSON input must be text"
        end
        set jde_depth to 0
        set jde_in_string to no
        set jde_escaped to no
        set jde_i to 0
        while jde_i < length(jde_text)
            set jde_ch to text.slice(jde_text, jde_i, 1)
            if jde_in_string is yes then
                if jde_escaped is yes then
                    set jde_escaped to no
                else if jde_ch is "\\" then
                    set jde_escaped to yes
                else if jde_ch is "\"" then
                    set jde_in_string to no
                end
            else if jde_ch is "\"" then
                set jde_in_string to yes
            else if jde_ch is "{" or jde_ch is "[" then
                set jde_depth to jde_depth + 1
                if jde_depth > MAX_JSON_DEPTH then
                    give back "JSON nesting exceeds " + to_text(MAX_JSON_DEPTH) + " levels"
                end
            else if jde_ch is "}" or jde_ch is "]" then
                if jde_depth > 0 then
                    set jde_depth to jde_depth - 1
                end
            end
            set jde_i to jde_i + 1
        end
        give back ""
    end

    to workbook_read_status(wrs_file_path)
        if is_text(wrs_file_path) is no then
            give back {ok: no, text: "", error: "cannot read file: path must be text"}
        end
        if trim(wrs_file_path) is "" then
            give back {ok: no, text: "", error: "cannot read file: no path given"}
        end
        set wrs_result to {ok: no, text: "", error: "cannot read file: unknown read error"}
        try
            set wrs_result to {ok: yes, text: files.read(wrs_file_path), error: ""}
        catch error of Error wrs_problem
            set wrs_error to to_text(wrs_problem.message)
            if trim(wrs_error) is "" then
                set wrs_error to "unknown read error"
            end
            set wrs_result to {ok: no, text: "", error: wrs_error}
        end
        if wrs_result.ok is yes and is_text(wrs_result.text) is no then
            give back {ok: no, text: "", error: "cannot read file: read returned non-text content"}
        end
        give back wrs_result
    end


    to workbook_lstat_safe(wls_path)
        if is_text(wls_path) is no then
            give back nothing
        end
        if trim(wls_path) is "" then
            give back nothing
        end
        try
            set wls_stat to path.lstat(wls_path)
            if is_record(wls_stat) then
                give back wls_stat
            end
        catch wls_error
            give back nothing
        end
        give back nothing
    end

    to workbook_stat_is_regular(wst_stat)
        if is_record(wst_stat) is no then
            give back no
        end
        if wst_stat.is_symlink is yes or wst_stat.kind is "symlink" then
            give back no
        end
        if wst_stat.kind is not "file" then
            give back no
        end
        give back yes
    end

    to workbook_realpath_safe(wrp_path)
        if is_text(wrp_path) is no then
            give back ""
        end
        if trim(wrp_path) is "" then
            give back ""
        end
        try
            set wrp_real to to_text(path.realpath(wrp_path))
            if is_text(wrp_real) and wrp_real is not "" then
                give back wrp_real
            end
        catch wrp_error
            give back ""
        end
        give back ""
    end

    to workbook_path_parent_directory(wppd_path)
        if is_text(wppd_path) is no then
            give back ""
        end
        set wppd_slash to text.last_index_of(wppd_path, "/")
        if wppd_slash is nothing then
            give back "."
        end
        if wppd_slash is 0 then
            give back "/"
        end
        give back text.slice(wppd_path, 0, wppd_slash)
    end

    to workbook_path_parent_real_matches(wpm_path, wpm_expected_parent)
        set wpm_real to workbook_realpath_safe(wpm_path)
        if wpm_real is "" then
            give back no
        end
        set wpm_parent_real to workbook_realpath_safe(workbook_path_parent_directory(wpm_real))
        if wpm_parent_real is "" then
            give back no
        end
        give back constant_time_text_equal(wpm_parent_real, wpm_expected_parent)
    end

    to workbook_env_pwd()
        set wep_raw to ""
        try
            set wep_raw to files.read("/proc/self/environ")
        catch wep_error
            give back ""
        end
        for each wep_entry in text.split(wep_raw, "\u0000")
            set wep_sep to text.index_of(wep_entry, "=")
            if wep_sep is not nothing then
                if text.slice(wep_entry, 0, wep_sep) is "PWD" then
                    give back text.slice(wep_entry, wep_sep + 1, length(wep_entry) - wep_sep - 1)
                end
            end
        end
        give back ""
    end

    to workbook_path_has_unsafe_ancestor(wha_path)
        if is_text(wha_path) is no then
            give back no
        end
        if trim(wha_path) is "" then
            give back no
        end
        if contains(wha_path, "\u0000") then
            give back yes
        end
        // Relative paths must first be anchored lexically to the real current
        // working directory and then every component (including cwd ancestors)
        // must be lstat-walked. Checking only raw relative components skips
        // the cwd ancestry when the process was started through a symlink.
        set wha_anchored to wha_path
        if starts_with(wha_path, "/") is no then
            try
                set wha_dot_stat to path.lstat(".")
                if is_record(wha_dot_stat) is yes then
                    if wha_dot_stat.is_symlink is yes or wha_dot_stat.kind is "symlink" then
                        give back yes
                    end
                    if is_text(wha_dot_stat.kind) and wha_dot_stat.kind is not "directory" then
                        give back yes
                    end
                end
            catch wha_dot_error
                give back yes
            end
            try
                set wha_cwd to to_text(path.resolve("."))
            catch wha_cwd_error
                give back yes
            end
            if wha_cwd is "" or starts_with(wha_cwd, "/") is no then
                give back yes
            end
            // Also inspect the logical PWD spelling when it resolves to the
            // same physical directory. This catches a cwd reached through a
            // symlink even though getcwd/realpath report the target path.
            set wha_logical to workbook_env_pwd()
            if wha_logical is not "" and starts_with(wha_logical, "/") then
                set wha_logical_real to ""
                try
                    set wha_logical_real to to_text(path.realpath(wha_logical))
                catch wha_logical_error
                    set wha_logical_real to ""
                end
                if wha_logical_real is not "" and wha_logical_real is wha_cwd then
                    set wha_lparts to text.split(wha_logical, "/")
                    set wha_lstack to []
                    for each wha_lpart in wha_lparts
                        if wha_lpart is not "" and wha_lpart is not "." then
                            if wha_lpart is ".." then
                                if length(wha_lstack) > 0 then
                                    set wha_lstack to drop_last(wha_lstack)
                                end
                            else
                                set wha_lstack to push(wha_lstack, wha_lpart)
                                set wha_lprefix to "/" + text.join(wha_lstack, "/")
                                set wha_lstat to workbook_lstat_safe(wha_lprefix)
                                if wha_lstat is not nothing then
                                    if wha_lstat.is_symlink is yes or wha_lstat.kind is "symlink" then
                                        give back yes
                                    end
                                    if is_text(wha_lstat.kind) and wha_lstat.kind is not "directory" then
                                        give back yes
                                    end
                                else
                                    try
                                        if files.exists(wha_lprefix) is yes then
                                            give back yes
                                        end
                                    catch wha_lexists_error
                                        give back yes
                                    end
                                end
                            end
                        end
                    end
                end
            end
            if wha_cwd is "/" then
                set wha_anchored to "/" + wha_path
            else if ends_with(wha_cwd, "/") then
                set wha_anchored to wha_cwd + wha_path
            else
                set wha_anchored to wha_cwd + "/" + wha_path
            end
        end
        set wha_slash to text.last_index_of(wha_anchored, "/")
        if wha_slash is nothing then
            give back yes
        end
        set wha_parent to text.slice(wha_anchored, 0, wha_slash)
        if wha_parent is "" then
            set wha_parent to "/"
        end
        if wha_parent is "/" or wha_parent is "." then
            give back no
        end
        set wha_parts to text.split(wha_parent, "/")
        set wha_stack to []
        for each wha_part in wha_parts
            if wha_part is not "" and wha_part is not "." then
                if wha_part is ".." then
                    if length(wha_stack) > 0 then
                        set wha_stack to drop_last(wha_stack)
                    end
                else
                    set wha_stack to push(wha_stack, wha_part)
                    set wha_prefix to "/" + text.join(wha_stack, "/")
                    set wha_stat to workbook_lstat_safe(wha_prefix)
                    if wha_stat is not nothing then
                        if wha_stat.is_symlink is yes or wha_stat.kind is "symlink" then
                            give back yes
                        end
                        if is_text(wha_stat.kind) and wha_stat.kind is not "directory" then
                            give back yes
                        end
                    else
                        // Fail closed on every lstat error other than a genuinely
                        // absent component; if the path exists but lstat refused it,
                        // treat the ancestor as unsafe.
                        try
                            if files.exists(wha_prefix) is yes then
                                give back yes
                            end
                        catch wha_exists_error
                            give back yes
                        end
                    end
                end
            end
        end
        give back no
    end

    to workbook_path_is_special(wps_file_path)
        if is_text(wps_file_path) is no then
            give back no
        end
        set wps_resolved to wps_file_path
        try
            set wps_resolved to to_text(path.resolve(wps_file_path))
        catch error
            set wps_resolved to to_text(path.normalize(wps_file_path))
        end
        if wps_resolved is "/dev" or starts_with(wps_resolved, "/dev/") then
            give back yes
        end
        if wps_resolved is "/proc" or starts_with(wps_resolved, "/proc/") then
            give back yes
        end
        if wps_resolved is "/sys" or starts_with(wps_resolved, "/sys/") then
            give back yes
        end
        set wps_stat to workbook_lstat_safe(wps_file_path)
        if wps_stat is not nothing then
            if wps_stat.is_symlink is yes or wps_stat.kind is "symlink" then
                give back yes
            end
            if is_text(wps_stat.kind) and wps_stat.kind is "directory" then
                give back no
            end
            if workbook_stat_is_regular(wps_stat) is no then
                give back yes
            end
        end
        if workbook_path_has_unsafe_ancestor(wps_file_path) is yes then
            give back yes
        end
        give back no
    end

    to workbook_validate_regular_for_read(wvr_file_path, wvr_limit)
        set wvr_stat to workbook_lstat_safe(wvr_file_path)
        if wvr_stat is nothing then
            give back {ok: no, error: ""}
        end
        if workbook_stat_is_regular(wvr_stat) is no then
            give back {ok: no, error: "path is not a regular file"}
        end
        if is_finite_number(wvr_stat.size) is no then
            give back {ok: no, error: "cannot determine file size"}
        end
        if wvr_stat.size < 0 then
            give back {ok: no, error: "cannot determine file size"}
        end
        if math.floor(wvr_stat.size) > wvr_limit then
            give back {ok: no, error: "file is too large (limit " + to_text(wvr_limit) + " bytes)"}
        end
        give back {ok: yes, error: ""}
    end

    to workbook_path_is_directory(wpd_file_path)
        if is_text(wpd_file_path) is no then
            give back no
        end
        if files.exists(wpd_file_path) is no then
            give back no
        end
        set wpd_stat to workbook_lstat_safe(wpd_file_path)
        if wpd_stat is not nothing then
            if wpd_stat.is_symlink is yes or wpd_stat.kind is "symlink" then
                give back no
            end
            if is_text(wpd_stat.kind) then
                give back wpd_stat.kind is "directory"
            end
        end
        try
            path.list(wpd_file_path)
            give back yes
        catch error
            give back no
        end
    end


    to workbook_same_file_safe(wsf_a, wsf_b)
        if is_text(wsf_a) is no or is_text(wsf_b) is no then
            give back no
        end
        try
            if path.same_file(wsf_a, wsf_b) is yes then
                give back yes
            end
        catch wsf_error
            give back no
        end
        give back no
    end

    to workbook_csprng_uuid()
        // Direct kernel CSPRNG source with fail-closed validation. Never uses
        // global random_seed()/random(), timestamps, or pid material.
        set wcu_read to {ok: no, text: "", error: ""}
        try
            set wcu_read to {ok: yes, text: files.read(CSPRNG_UUID_PATH), error: ""}
        catch wcu_error
            set wcu_read to {ok: no, text: "", error: to_text(wcu_error)}
        end
        if wcu_read.ok is no or is_text(wcu_read.text) is no then
            give back ""
        end
        if workbook_text_size(wcu_read.text) > 128 then
            give back ""
        end
        set wcu_text to wcu_read.text
        if ends_with(wcu_text, "\n") then
            set wcu_text to text.slice(wcu_text, 0, length(wcu_text) - 1)
        end
        if ends_with(wcu_text, "\r") then
            set wcu_text to text.slice(wcu_text, 0, length(wcu_text) - 1)
        end
        if length(wcu_text) is not 36 then
            give back ""
        end
        set wcu_i to 0
        while wcu_i < 36
            set wcu_ch to text.slice(wcu_text, wcu_i, 1)
            if wcu_i is 8 or wcu_i is 13 or wcu_i is 18 or wcu_i is 23 then
                if wcu_ch is not "-" then
                    give back ""
                end
            else if text.index_of("0123456789abcdef", wcu_ch) is nothing then
                give back ""
            end
            set wcu_i to wcu_i + 1
        end
        give back wcu_text
    end

    to workbook_csprng_token(wct_prefix)
        if is_text(wct_prefix) is no or trim(wct_prefix) is "" then
            give back ""
        end
        set wct_uuid to workbook_csprng_uuid()
        if wct_uuid is "" then
            give back ""
        end
        give back wct_prefix + "-" + wct_uuid
    end

    to workbook_hex_prefix_number(whp_hex)
        if is_text(whp_hex) is no then
            give back nothing
        end
        if length(whp_hex) is 0 or length(whp_hex) > 12 then
            give back nothing
        end
        set whp_value to 0
        set whp_i to 0
        while whp_i < length(whp_hex)
            set whp_digit to text.index_of("0123456789abcdef", text.slice(whp_hex, whp_i, 1))
            if whp_digit is nothing then
                give back nothing
            end
            set whp_value to whp_value * 16 + whp_digit
            set whp_i to whp_i + 1
        end
        give back whp_value
    end

    to workbook_guard_token_set(wgts_path, wgts_token)
        set wgts_next to []
        for each wgts_item in workbook_guard_tokens_state
            if wgts_item.path is not wgts_path then
                set wgts_next to push(wgts_next, wgts_item)
            end
        end
        set wgts_next to push(wgts_next, {path: wgts_path, token: wgts_token})
        set workbook_guard_tokens_state to wgts_next
        give back nothing
    end

    to workbook_guard_token_get(wgtg_path)
        for each wgtg_item in workbook_guard_tokens_state
            if wgtg_item.path is wgtg_path then
                give back wgtg_item.token
            end
        end
        give back ""
    end

    to workbook_guard_token_clear(wgtc_path)
        set wgtc_next to []
        for each wgtc_item in workbook_guard_tokens_state
            if wgtc_item.path is not wgtc_path then
                set wgtc_next to push(wgtc_next, wgtc_item)
            end
        end
        set workbook_guard_tokens_state to wgtc_next
        give back nothing
    end

    to workbook_path_child(wpc_dir, wpc_name)
        if is_text(wpc_dir) is no or is_text(wpc_name) is no then
            give back ""
        end
        if wpc_dir is "/" then
            give back "/" + wpc_name
        end
        give back wpc_dir + "/" + wpc_name
    end

    to workbook_path_display_child(wpdc_parent, wpdc_name)
        if is_text(wpdc_parent) is no or is_text(wpdc_name) is no then
            give back ""
        end
        if wpdc_parent is "." then
            give back wpdc_name
        end
        if wpdc_parent is "/" then
            give back "/" + wpdc_name
        end
        give back wpdc_parent + "/" + wpdc_name
    end

    to workbook_split_path(wsp_path)
        if is_text(wsp_path) is no then
            give back nothing
        end
        if trim(wsp_path) is "" then
            give back nothing
        end
        if ends_with(wsp_path, "/") then
            give back nothing
        end
        set wsp_idx to text.last_index_of(wsp_path, "/")
        if wsp_idx is nothing then
            give back {parent: ".", leaf: wsp_path}
        end
        set wsp_leaf to text.slice(wsp_path, wsp_idx + 1, length(wsp_path) - wsp_idx - 1)
        if wsp_leaf is "" or wsp_leaf is "." or wsp_leaf is ".." then
            give back nothing
        end
        set wsp_parent to "."
        if wsp_idx is 0 then
            set wsp_parent to "/"
        else
            set wsp_parent to text.slice(wsp_path, 0, wsp_idx)
        end
        give back {parent: wsp_parent, leaf: wsp_leaf}
    end

    to workbook_anchor_open(wao_path)
        // Pin the canonical parent directory through files.open_lines and
        // address all leaf operations through /proc/self/fd/N/<leaf>. This
        // removes ancestor/parent path re-walks from the mutation/read path;
        // core still lacks O_NOFOLLOW open flags and fstat metadata, so the
        // remaining open-time special-file/fstat residual is documented as
        // [BLOCKED_BY_CORE] in the ledger.
        set wao_split to workbook_split_path(wao_path)
        if wao_split is nothing then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", leaf: "", error: "path is not a regular file"}
        end
        if workbook_path_has_unsafe_ancestor(wao_path) is yes then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", leaf: "", error: "path is not a regular file"}
        end
        set wao_parent to wao_split.parent
        set wao_parent_stat to workbook_lstat_safe(wao_parent)
        if wao_parent_stat is nothing then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", leaf: "", error: "parent directory is not available"}
        end
        if wao_parent_stat.is_symlink is yes or wao_parent_stat.kind is "symlink" then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", leaf: "", error: "path is not a regular file"}
        end
        if wao_parent_stat.kind is not "directory" then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", leaf: "", error: "parent directory is not available"}
        end
        set wao_parent_real to workbook_realpath_safe(wao_parent)
        if wao_parent_real is "" then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", leaf: "", error: "parent directory is not available"}
        end
        if wao_parent_real is not "/" then
            if workbook_same_file_safe(wao_parent, wao_parent_real) is no then
                give back {ok: no, handle: nothing, fd_path: "", dir: "", leaf: "", error: "parent directory is not available"}
            end
        end
        set wao_handle to nothing
        try
            set wao_handle to files.open_lines(wao_parent_real)
        catch wao_open_error
            give back {ok: no, handle: nothing, fd_path: "", dir: "", leaf: "", error: "parent directory is not available"}
        end
        if wao_handle is nothing then
            give back {ok: no, handle: nothing, fd_path: "", dir: "", leaf: "", error: "parent directory is not available"}
        end
        set wao_fds to []
        try
            set wao_fds to path.list("/proc/self/fd")
        catch wao_fd_error
            try
                files.close(wao_handle)
            catch wao_close_error
            end
            give back {ok: no, handle: nothing, fd_path: "", dir: "", leaf: "", error: "cannot inspect directory descriptors"}
        end
        set wao_fd to nothing
        for each wao_entry in wao_fds
            try
                set wao_link to to_text(path.readlink("/proc/self/fd/" + to_text(wao_entry)))
                if wao_link is wao_parent_real then
                    if wao_fd is nothing then
                        set wao_fd to wao_entry
                    else if wao_entry > wao_fd then
                        set wao_fd to wao_entry
                    end
                end
            catch wao_link_error
            end
        end
        if wao_fd is nothing then
            try
                files.close(wao_handle)
            catch wao_close_error
            end
            give back {ok: no, handle: nothing, fd_path: "", dir: "", leaf: "", error: "cannot pin directory descriptor"}
        end
        set wao_fd_path to "/proc/self/fd/" + to_text(wao_fd)
        if workbook_realpath_safe(wao_fd_path) is not wao_parent_real then
            try
                files.close(wao_handle)
            catch wao_close_error
            end
            give back {ok: no, handle: nothing, fd_path: "", dir: "", leaf: "", error: "pinned directory changed identity"}
        end
        give back {ok: yes, handle: wao_handle, fd_path: wao_fd_path, dir: wao_parent_real, leaf: wao_split.leaf, parent: wao_parent, error: ""}
    end

    to workbook_anchor_close(wac_anchor)
        if is_record(wac_anchor) is no then
            give back nothing
        end
        if wac_anchor.handle is nothing then
            give back nothing
        end
        try
            files.close(wac_anchor.handle)
        catch wac_error
        end
        give back nothing
    end

    to workbook_anchor_entry_path(wap_anchor, wap_name)
        set wap_split to workbook_split_path(wap_name)
        if wap_split is nothing then
            give back nothing
        end
        if wap_split.parent is not "." then
            give back nothing
        end
        give back workbook_path_child(wap_anchor.fd_path, wap_split.leaf)
    end

    to workbook_anchored_read_at(war_anchor, war_name, war_limit)
        if is_record(war_anchor) is no or war_anchor.ok is not yes then
            give back {ok: no, text: "", error: "parent directory is not available"}
        end
        if is_text(war_name) is no or war_name is "" or war_name is "." or war_name is ".." or contains(war_name, "/") then
            give back {ok: no, text: "", error: "path is not a regular file"}
        end
        if is_finite_number(war_limit) is no or war_limit < 0 then
            give back {ok: no, text: "", error: "invalid read limit"}
        end
        set war_anchored to workbook_path_child(war_anchor.fd_path, war_name)
        set war_expected to workbook_path_child(war_anchor.dir, war_name)
        set war_pre to workbook_lstat_safe(war_anchored)
        if war_pre is nothing then
            give back {ok: no, text: "", error: "path is not a readable regular file"}
        end
        if war_pre.is_symlink is yes or war_pre.kind is "symlink" then
            give back {ok: no, text: "", error: "path is not a regular file"}
        end
        if is_text(war_pre.kind) and war_pre.kind is "directory" then
            give back {ok: no, text: "", error: "path is a directory"}
        end
        if workbook_stat_is_regular(war_pre) is no then
            give back {ok: no, text: "", error: "path is not a regular file"}
        end
        if is_finite_number(war_pre.size) is no or war_pre.size < 0 then
            give back {ok: no, text: "", error: "cannot determine file size"}
        end
        if math.floor(war_pre.size) > war_limit then
            give back {ok: no, text: "", error: "file is too large (limit " + to_text(war_limit) + " bytes)"}
        end
        if workbook_realpath_safe(war_anchored) is not war_expected then
            give back {ok: no, text: "", error: "file changed while it was being read"}
        end
        if workbook_same_file_safe(war_anchored, war_expected) is no then
            give back {ok: no, text: "", error: "file changed while it was being read"}
        end
        set war_handle to nothing
        try
            set war_handle to files.open_lines(war_anchored)
        catch war_open_error
            give back {ok: no, text: "", error: "cannot read file"}
        end
        if war_handle is nothing then
            give back {ok: no, text: "", error: "cannot read file"}
        end
        set war_fds to []
        try
            set war_fds to path.list("/proc/self/fd")
        catch war_fd_error
            try
                files.close(war_handle)
            catch war_close_error
            end
            give back {ok: no, text: "", error: "cannot inspect file descriptors"}
        end
        set war_fd_path to ""
        for each war_entry in war_fds
            set war_candidate to "/proc/self/fd/" + to_text(war_entry)
            set war_match to no
            try
                if workbook_realpath_safe(war_candidate) is war_expected then
                    if workbook_same_file_safe(war_candidate, war_expected) is yes then
                        set war_match to yes
                    end
                end
            catch war_candidate_error
                set war_match to no
            end
            if war_match is yes then
                set war_fd_path to war_candidate
            end
        end
        if war_fd_path is "" then
            try
                files.close(war_handle)
            catch war_close_error
            end
            give back {ok: no, text: "", error: "cannot pin file descriptor"}
        end
        if workbook_realpath_safe(war_fd_path) is not war_expected then
            try
                files.close(war_handle)
            catch war_close_error
            end
            give back {ok: no, text: "", error: "file changed while it was being read"}
        end
        if workbook_same_file_safe(war_fd_path, war_expected) is no then
            try
                files.close(war_handle)
            catch war_close_error
            end
            give back {ok: no, text: "", error: "file changed while it was being read"}
        end
        set war_after_open to workbook_lstat_safe(war_expected)
        if workbook_stat_is_regular(war_after_open) is no then
            try
                files.close(war_handle)
            catch war_close_error
            end
            give back {ok: no, text: "", error: "path is not a regular file"}
        end
        if math.floor(war_after_open.size) > war_limit then
            try
                files.close(war_handle)
            catch war_close_error
            end
            give back {ok: no, text: "", error: "file is too large (limit " + to_text(war_limit) + " bytes)"}
        end
        if war_after_open.size is not war_pre.size then
            try
                files.close(war_handle)
            catch war_close_error
            end
            give back {ok: no, text: "", error: "file changed while it was being read"}
        end
        set war_text to ""
        set war_read_ok to yes
        set war_read_error to ""
        try
            set war_text to files.read(war_fd_path)
        catch war_read_problem
            set war_read_ok to no
            set war_read_error to to_text(war_read_problem)
        end
        set war_post_real to workbook_realpath_safe(war_fd_path)
        set war_post_same to workbook_same_file_safe(war_fd_path, war_expected)
        set war_post_stat to workbook_lstat_safe(war_expected)
        try
            files.close(war_handle)
        catch war_close_error
        end
        if war_read_ok is no then
            give back {ok: no, text: "", error: "cannot read file: " + war_read_error}
        end
        if is_text(war_text) is no then
            give back {ok: no, text: "", error: "cannot read file: non-text content"}
        end
        if war_post_real is not war_expected or war_post_same is no then
            give back {ok: no, text: "", error: "file changed while it was being read"}
        end
        if workbook_stat_is_regular(war_post_stat) is no then
            give back {ok: no, text: "", error: "path is not a regular file"}
        end
        if war_post_stat.size is not war_pre.size then
            give back {ok: no, text: "", error: "file changed while it was being read"}
        end
        if workbook_text_size(war_text) > war_limit then
            give back {ok: no, text: "", error: "file is too large (limit " + to_text(war_limit) + " bytes)"}
        end
        if workbook_text_size(war_text) is not war_pre.size then
            give back {ok: no, text: "", error: "file changed while it was being read"}
        end
        give back {ok: yes, text: war_text, error: ""}
    end

    to workbook_anchored_read_path(warp_path, warp_limit)
        if workbook_path_is_special(warp_path) is yes then
            give back {ok: no, text: "", error: "path is not a regular file"}
        end
        if workbook_path_is_directory(warp_path) is yes then
            give back {ok: no, text: "", error: "path is a directory"}
        end
        set warp_anchor to workbook_anchor_open(warp_path)
        if warp_anchor.ok is no then
            give back {ok: no, text: "", error: warp_anchor.error}
        end
        set warp_read to workbook_anchored_read_at(warp_anchor, warp_anchor.leaf, warp_limit)
        workbook_anchor_close(warp_anchor)
        give back warp_read
    end

    to workbook_unique_leaf(wul_anchor, wul_base, wul_suffix)
        if is_record(wul_anchor) is no or wul_anchor.ok is not yes then
            give back ""
        end
        if is_text(wul_base) is no or is_text(wul_suffix) is no then
            give back ""
        end
        set wul_now to time.now()
        set wul_attempt to 0
        while wul_attempt < 100
            set wul_nonce to text.replace(uuid.generate(), "-", "")
            set wul_candidate to wul_base + wul_suffix + "." + to_text(wul_now.seconds) + "." + to_text(wul_now.nanoseconds) + "." + wul_nonce + "." + to_text(wul_attempt)
            if workbook_lstat_safe(workbook_path_child(wul_anchor.fd_path, wul_candidate)) is nothing then
                give back wul_candidate
            end
            set wul_attempt to wul_attempt + 1
        end
        give back ""
    end

    to workbook_create_sibling_anchored(wcsa_anchor, wcsa_base, wcsa_suffix, wcsa_content)
        if is_record(wcsa_anchor) is no or wcsa_anchor.ok is not yes then
            give back {ok: no, name: "", error: "parent directory is not available"}
        end
        if is_text(wcsa_content) is no then
            give back {ok: no, name: "", error: "content must be text"}
        end
        set wcsa_attempt to 0
        while wcsa_attempt < 100
            set wcsa_name to workbook_unique_leaf(wcsa_anchor, wcsa_base, wcsa_suffix)
            if wcsa_name is "" then
                give back {ok: no, name: "", error: "temporary path is not available"}
            end
            set wcsa_created to no
            set wcsa_create_error to ""
            try
                set wcsa_created to files.create_exclusive(workbook_path_child(wcsa_anchor.fd_path, wcsa_name), wcsa_content)
            catch wcsa_error
                set wcsa_created to no
                set wcsa_create_error to to_text(wcsa_error)
            end
            if wcsa_created is yes then
                give back {ok: yes, name: wcsa_name, error: ""}
            end
            set wcsa_attempt to wcsa_attempt + 1
        end
        give back {ok: no, name: "", error: "temporary path is not available"}
    end

    to workbook_create_exclusive_anchored(wcea_path, wcea_content)
        set wcea_anchor to workbook_anchor_open(wcea_path)
        if wcea_anchor.ok is no then
            give back {ok: no, error: wcea_anchor.error}
        end
        set wcea_created to no
        set wcea_error to ""
        try
            set wcea_created to files.create_exclusive(workbook_path_child(wcea_anchor.fd_path, wcea_anchor.leaf), wcea_content)
        catch wcea_problem
            set wcea_created to no
            set wcea_error to to_text(wcea_problem)
        end
        workbook_anchor_close(wcea_anchor)
        give back {ok: wcea_created, error: wcea_error}
    end

    to workbook_remove_anchored_quiet(wraq_anchor, wraq_name)
        if is_record(wraq_anchor) is no or wraq_anchor.ok is not yes then
            give back nothing
        end
        if is_text(wraq_name) is no or wraq_name is "" or wraq_name is "." or wraq_name is ".." or contains(wraq_name, "/") then
            give back nothing
        end
        set wraq_anchored to workbook_path_child(wraq_anchor.fd_path, wraq_name)
        set wraq_stat to workbook_lstat_safe(wraq_anchored)
        if wraq_stat is nothing then
            give back nothing
        end
        if wraq_stat.is_symlink is yes or wraq_stat.kind is "symlink" then
            give back nothing
        end
        if workbook_stat_is_regular(wraq_stat) is no then
            give back nothing
        end
        try
            files.delete(wraq_anchored)
        catch wraq_error
            give back nothing
        end
        give back nothing
    end

    to workbook_restore_old_text_anchored(rota_anchor, rota_leaf, rota_old_text)
        if is_record(rota_anchor) is no or rota_anchor.ok is not yes then
            give back no
        end
        if is_text(rota_leaf) is no or rota_leaf is "" or contains(rota_leaf, "/") then
            give back no
        end
        if is_text(rota_old_text) is no then
            give back no
        end
        set rota_limit to workbook_text_size(rota_old_text) + 1
        if rota_limit < MAX_WORKBOOK_BYTES then
            set rota_limit to MAX_WORKBOOK_BYTES
        end
        set rota_created to workbook_create_sibling_anchored(rota_anchor, rota_leaf, ".restore", rota_old_text)
        if rota_created.ok is no then
            give back no
        end
        set rota_tmp_leaf to rota_created.name
        set rota_tmp_stat to workbook_lstat_safe(workbook_path_child(rota_anchor.fd_path, rota_tmp_leaf))
        if workbook_stat_is_regular(rota_tmp_stat) is no then
            workbook_remove_anchored_quiet(rota_anchor, rota_tmp_leaf)
            give back no
        end
        set rota_tmp_check to workbook_anchored_read_at(rota_anchor, rota_tmp_leaf, rota_limit)
        if rota_tmp_check.ok is no or constant_time_text_equal(rota_tmp_check.text, rota_old_text) is no then
            workbook_remove_anchored_quiet(rota_anchor, rota_tmp_leaf)
            give back no
        end
        set rota_dest_stat to workbook_lstat_safe(workbook_path_child(rota_anchor.fd_path, rota_leaf))
        if rota_dest_stat is not nothing then
            if workbook_stat_is_regular(rota_dest_stat) is no then
                workbook_remove_anchored_quiet(rota_anchor, rota_tmp_leaf)
                give back no
            end
        end
        try
            files.rename(workbook_path_child(rota_anchor.fd_path, rota_tmp_leaf), workbook_path_child(rota_anchor.fd_path, rota_leaf))
        catch rota_rename_error
            workbook_remove_anchored_quiet(rota_anchor, rota_tmp_leaf)
            give back no
        end
        set rota_final_check to workbook_anchored_read_at(rota_anchor, rota_leaf, rota_limit)
        if rota_final_check.ok is yes and constant_time_text_equal(rota_final_check.text, rota_old_text) then
            give back yes
        end
        give back no
    end

    to workbook_write_text_atomic_anchored(wtaa_anchor, wtaa_path, wtaa_content)
        if is_record(wtaa_anchor) is no or wtaa_anchor.ok is not yes then
            give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": parent directory is not available"}
        end
        set wtaa_leaf to wtaa_anchor.leaf
        set wtaa_dest_path to workbook_path_child(wtaa_anchor.fd_path, wtaa_leaf)
        set wtaa_dest_stat to workbook_lstat_safe(wtaa_dest_path)
        if wtaa_dest_stat is not nothing then
            if wtaa_dest_stat.is_symlink is yes or wtaa_dest_stat.kind is "symlink" then
                give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": path is not a regular file"}
            end
            if is_text(wtaa_dest_stat.kind) and wtaa_dest_stat.kind is "directory" then
                give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": path is a directory"}
            end
            if workbook_stat_is_regular(wtaa_dest_stat) is no then
                give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": path is not a regular file"}
            end
        end
        set wtaa_check_limit to workbook_text_size(wtaa_content) + 1
        if wtaa_check_limit < MAX_WORKBOOK_BYTES then
            set wtaa_check_limit to MAX_WORKBOOK_BYTES
        end
        set wtaa_had_old to no
        set wtaa_old_text to ""
        if wtaa_dest_stat is not nothing then
            set wtaa_old_read to workbook_anchored_read_at(wtaa_anchor, wtaa_leaf, MAX_WORKBOOK_BYTES)
            if wtaa_old_read.ok is no then
                give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": cannot read existing file (" + wtaa_old_read.error + ")"}
            end
            set wtaa_had_old to yes
            set wtaa_old_text to wtaa_old_read.text
        end
        set wtaa_created to workbook_create_sibling_anchored(wtaa_anchor, wtaa_leaf, ".tmp", wtaa_content)
        if wtaa_created.ok is no then
            give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": " + wtaa_created.error}
        end
        set wtaa_tmp_leaf to wtaa_created.name
        set wtaa_temp_stat to workbook_lstat_safe(workbook_path_child(wtaa_anchor.fd_path, wtaa_tmp_leaf))
        if workbook_stat_is_regular(wtaa_temp_stat) is no then
            workbook_remove_anchored_quiet(wtaa_anchor, wtaa_tmp_leaf)
            give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": temporary path is not a regular file"}
        end
        set wtaa_temp_check to workbook_anchored_read_at(wtaa_anchor, wtaa_tmp_leaf, wtaa_check_limit)
        if wtaa_temp_check.ok is no then
            workbook_remove_anchored_quiet(wtaa_anchor, wtaa_tmp_leaf)
            give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": temporary write verification failed (" + wtaa_temp_check.error + ")"}
        end
        if constant_time_text_equal(wtaa_temp_check.text, wtaa_content) is no then
            workbook_remove_anchored_quiet(wtaa_anchor, wtaa_tmp_leaf)
            give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": temporary write verification failed (content mismatch)"}
        end
        set wtaa_dest_recheck to workbook_lstat_safe(wtaa_dest_path)
        if wtaa_dest_recheck is not nothing then
            if wtaa_dest_recheck.is_symlink is yes or wtaa_dest_recheck.kind is "symlink" then
                workbook_remove_anchored_quiet(wtaa_anchor, wtaa_tmp_leaf)
                give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": path is not a regular file"}
            end
            if workbook_stat_is_regular(wtaa_dest_recheck) is no then
                workbook_remove_anchored_quiet(wtaa_anchor, wtaa_tmp_leaf)
                give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": path is not a regular file"}
            end
        end
        try
            files.rename(workbook_path_child(wtaa_anchor.fd_path, wtaa_tmp_leaf), wtaa_dest_path)
        catch wtaa_rename_problem
            workbook_remove_anchored_quiet(wtaa_anchor, wtaa_tmp_leaf)
            give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": " + to_text(wtaa_rename_problem)}
        end
        set wtaa_final_stat to workbook_lstat_safe(wtaa_dest_path)
        if workbook_stat_is_regular(wtaa_final_stat) is no then
            workbook_remove_anchored_quiet(wtaa_anchor, wtaa_leaf)
            give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": destination is not a regular file after rename"}
        end
        set wtaa_verify to workbook_anchored_read_at(wtaa_anchor, wtaa_leaf, wtaa_check_limit)
        if wtaa_verify.ok is no then
            if wtaa_had_old is yes then
                set wtaa_restored to workbook_restore_old_text_anchored(wtaa_anchor, wtaa_leaf, wtaa_old_text)
                if wtaa_restored is yes then
                    give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": verification failed (" + wtaa_verify.error + "); restored the previous file"}
                end
                give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": verification failed (" + wtaa_verify.error + "); the previous file could not be restored"}
            end
            workbook_remove_anchored_quiet(wtaa_anchor, wtaa_leaf)
            give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": verification failed (" + wtaa_verify.error + ")"}
        end
        if constant_time_text_equal(wtaa_verify.text, wtaa_content) is no then
            if wtaa_had_old is yes then
                set wtaa_restored to workbook_restore_old_text_anchored(wtaa_anchor, wtaa_leaf, wtaa_old_text)
                if wtaa_restored is yes then
                    give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": verification failed (content mismatch); restored the previous file"}
                end
                give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": verification failed (content mismatch); the previous file could not be restored"}
            end
            workbook_remove_anchored_quiet(wtaa_anchor, wtaa_leaf)
            give back {ok: no, path: "", error: "cannot write " + wtaa_path + ": verification failed (content mismatch)"}
        end
        give back {ok: yes, path: wtaa_path, error: ""}
    end

    to workbook_read_bounded(wrb_file_path, wrb_limit)
        give back workbook_anchored_read_path(wrb_file_path, wrb_limit)
    end
    to workbook_read_regular(wrr_file_path, wrr_limit)
        give back workbook_read_bounded(wrr_file_path, wrr_limit)
    end

    to workbook_procfs_available()
        give back files.exists("/proc/self/stat")
    end

    to workbook_fallback_pid()
        if workbook_fallback_pid_state is nothing then
            // Derive a stable per-process lock identity from direct kernel
            // CSPRNG UUID material. Never seeds or consumes the global PRNG.
            // On hosts without /proc, uuid.generate() is used only as a
            // last-resort identity source, hashed into a positive safe int.
            set wfp_uuid to workbook_csprng_uuid()
            if wfp_uuid is "" then
                try
                    set wfp_uuid to to_text(uuid.generate())
                catch wfp_uuid_error
                    set wfp_uuid to ""
                end
            end
            if wfp_uuid is "" then
                set wfp_uuid to to_text(time.now().seconds) + ":" + to_text(time.now().nanoseconds)
            end
            set wfp_digest to hash.sha256("spreadsheet-fallback-pid-v1:" + wfp_uuid)
            set wfp_value to workbook_hex_prefix_number(text.slice(wfp_digest, 0, 12))
            if wfp_value is nothing then
                set wfp_value to 2
            end
            if wfp_value <= 1 then
                set wfp_value to wfp_value + 2
            end
            set workbook_fallback_pid_state to wfp_value
        end
        give back workbook_fallback_pid_state
    end
    to workbook_pid()
        set wpid_read to workbook_read_status("/proc/self/stat")
        if wpid_read.ok is yes then
            set wpid_words to []
            for each wpid_word in text.split(wpid_read.text, " ")
                if wpid_word is not "" then
                    set wpid_words to push(wpid_words, wpid_word)
                end
            end
            if length(wpid_words) > 0 then
                set wpid_value to number_or_nothing(wpid_words[0])
                if wpid_value is not nothing then
                    if wpid_value > 0 then
                        give back math.floor(wpid_value)
                    end
                end
            end
        end
        // Redblue has no portable process-id API. Use a per-process random
        // fallback that is stable within this process but not shared by every
        // process on non-/proc hosts.
        give back workbook_fallback_pid()
    end

    to workbook_pid_start(wps_pid)
        set wps_value to number_or_nothing(wps_pid)
        if wps_value is nothing then
            give back ""
        end
        if wps_value <= 0 then
            give back ""
        end
        if workbook_procfs_available() is no then
            give back ""
        end
        set wps_read to workbook_read_status("/proc/" + to_text(math.floor(wps_value)) + "/stat")
        if wps_read.ok is no then
            give back ""
        end
        set wps_close to text.last_index_of(wps_read.text, ")")
        if wps_close is nothing then
            give back ""
        end
        if wps_close + 2 >= length(wps_read.text) then
            give back ""
        end
        set wps_rest to trim(text.slice(wps_read.text, wps_close + 2, length(wps_read.text) - wps_close - 2))
        set wps_fields to text.split(wps_rest, " ")
        set wps_clean to []
        for each wps_field in wps_fields
            if wps_field is not "" then
                set wps_clean to push(wps_clean, wps_field)
            end
        end
        if length(wps_clean) <= 19 then
            give back ""
        end
        give back wps_clean[19]
    end

    to workbook_pid_alive(wpa_pid)
        set wpa_value to number_or_nothing(wpa_pid)
        if wpa_value is nothing then
            give back no
        end
        if wpa_value <= 0 then
            give back no
        end
        if workbook_procfs_available() is no then
            // Cannot prove a process is dead without a portable liveness API;
            // conservative liveness avoids instantly stealing every lock on
            // macOS/BSD/Windows while epoch/heartbeat staleness still applies.
            give back yes
        end
        give back files.exists("/proc/" + to_text(math.floor(wpa_value)))
    end

    to workbook_unique_path(wup_file_path, wup_suffix)
        if is_text(wup_file_path) is no or is_text(wup_suffix) is no then
            give back nothing
        end
        if trim(wup_file_path) is "" then
            give back nothing
        end
        set wup_now to time.now()
        set wup_nonce to text.replace(uuid.generate(), "-", "")
        set wup_base to wup_file_path + wup_suffix + "." + to_text(wup_now.seconds) + "." + to_text(wup_now.nanoseconds) + "." + wup_nonce
        set wup_candidate to wup_base
        set wup_attempt to 0
        while files.exists(wup_candidate) and wup_attempt < 100
            set wup_attempt to wup_attempt + 1
            set wup_candidate to wup_base + "-" + to_text(wup_attempt)
        end
        if files.exists(wup_candidate) then
            give back nothing
        end
        give back wup_candidate
    end

    to workbook_exclusive_sibling(wes_file_path, wes_suffix, wes_content)
        if is_text(wes_file_path) is no or is_text(wes_suffix) is no then
            give back nothing
        end
        if trim(wes_file_path) is "" then
            give back nothing
        end
        if is_text(wes_content) is no then
            give back nothing
        end
        if workbook_path_is_directory(wes_file_path) is yes then
            give back nothing
        end
        if workbook_path_is_special(wes_file_path) is yes then
            give back nothing
        end
        set wes_split to workbook_split_path(wes_file_path)
        if wes_split is nothing then
            give back nothing
        end
        set wes_anchor to workbook_anchor_open(wes_file_path)
        if wes_anchor.ok is no then
            give back nothing
        end
        set wes_created to workbook_create_sibling_anchored(wes_anchor, wes_split.leaf, wes_suffix, wes_content)
        workbook_anchor_close(wes_anchor)
        if wes_created.ok is no then
            give back nothing
        end
        give back workbook_path_display_child(wes_split.parent, wes_created.name)
    end
    to workbook_remove_quiet(wrq_file_path)
        if is_text(wrq_file_path) is no then
            give back nothing
        end
        if trim(wrq_file_path) is "" then
            give back nothing
        end
        if workbook_path_is_special(wrq_file_path) is yes then
            give back nothing
        end
        set wrq_anchor to workbook_anchor_open(wrq_file_path)
        if wrq_anchor.ok is no then
            give back nothing
        end
        workbook_remove_anchored_quiet(wrq_anchor, wrq_anchor.leaf)
        workbook_anchor_close(wrq_anchor)
        give back nothing
    end
    to read_text_quiet(rtq_file_path)
        try
            give back {ok: yes, text: files.read(rtq_file_path), error: ""}
        catch error of Error rtq_problem
            give back {ok: no, text: "", error: to_text(rtq_problem.message)}
        end
    end

    to read_text_limited_quiet(rtl_file_path, rtl_limit)
        give back workbook_anchored_read_path(rtl_file_path, rtl_limit)
    end
    to restore_old_text_quiet(rot_file_path, rot_old_text)
        if workbook_blank(rot_file_path) then
            give back no
        end
        if is_text(rot_old_text) is no then
            give back no
        end
        if workbook_path_is_directory(rot_file_path) is yes then
            give back no
        end
        if workbook_path_is_special(rot_file_path) is yes then
            give back no
        end
        set rot_anchor to workbook_anchor_open(rot_file_path)
        if rot_anchor.ok is no then
            give back no
        end
        set rot_restored to workbook_restore_old_text_anchored(rot_anchor, rot_anchor.leaf, rot_old_text)
        workbook_anchor_close(rot_anchor)
        give back rot_restored
    end
    to write_text_atomic(wta_file_path, wta_content)
        if workbook_blank(wta_file_path) then
            give back {ok: no, path: "", error: "no output path given"}
        end
        if is_text(wta_content) is no then
            give back {ok: no, path: "", error: "cannot write " + wta_file_path + ": content must be text"}
        end
        if workbook_path_is_directory(wta_file_path) is yes then
            give back {ok: no, path: "", error: "cannot write " + wta_file_path + ": path is a directory"}
        end
        if workbook_path_is_special(wta_file_path) is yes then
            give back {ok: no, path: "", error: "cannot write " + wta_file_path + ": path is not a regular file"}
        end
        set wta_anchor to workbook_anchor_open(wta_file_path)
        if wta_anchor.ok is no then
            give back {ok: no, path: "", error: "cannot write " + wta_file_path + ": " + wta_anchor.error}
        end
        set wta_result to workbook_write_text_atomic_anchored(wta_anchor, wta_file_path, wta_content)
        workbook_anchor_close(wta_anchor)
        give back wta_result
    end
    to workbook_sorted_cells(wsc_sheet)
        set wsc_items to []
        for each wsc_cell in wsc_sheet.cells
            if wsc_cell.input is not "" then
                if wsc_cell.literal is yes then
                    set wsc_items to push(wsc_items, {row: wsc_cell.row, col: wsc_cell.col, input: wsc_cell.input, literal: yes})
                else
                    set wsc_items to push(wsc_items, {row: wsc_cell.row, col: wsc_cell.col, input: wsc_cell.input})
                end
            end
        end
        set wsc_items to sort(wsc_items, "col")
        set wsc_items to sort(wsc_items, "row")
        give back wsc_items
    end

    to workbook_core(wco_sheet)
        give back {format: WORKBOOK_FORMAT, version: WORKBOOK_VERSION, name: wco_sheet.name, rows: wco_sheet.rows, cols: wco_sheet.cols, cells: workbook_sorted_cells(wco_sheet)}
    end

    to workbook_integrity(win_core)
        // Unkeyed SHA-256 checksum for accidental-corruption detection and
        // optimistic concurrency only. This is not a tamper-resistance or
        // authenticity boundary: anyone who can rewrite the workbook can
        // recompute it (see ledger SS-009). Constant-time validation still
        // avoids timing leaks when comparing checksum strings.
        give back "sha256:" + hash.sha256(json.stringify(win_core))
    end

    to workbook_integrity_format_ok(wif_value)
        if is_text(wif_value) is no then
            give back no
        end
        if starts_with(wif_value, "sha256:") is no then
            give back no
        end
        set wif_hex to text.slice(wif_value, 7, length(wif_value) - 7)
        if length(wif_hex) is not 64 then
            give back no
        end
        set wif_i to 0
        while wif_i < length(wif_hex)
            if text.index_of("0123456789abcdef", text.slice(wif_hex, wif_i, 1)) is nothing then
                give back no
            end
            set wif_i to wif_i + 1
        end
        give back yes
    end

    to workbook_expected_integrity_error(wei_expected)
        if wei_expected is nothing then
            give back ""
        end
        set wei_text to trim(to_text(wei_expected))
        if wei_text is "" then
            give back ""
        end
        if workbook_integrity_format_ok(wei_text) is no then
            give back "expected integrity hash is malformed"
        end
        give back ""
    end

    to workbook_json_record_bytes(wjrb_text)
        if is_text(wjrb_text) is no then
            give back 2
        end
        try
            give back workbook_text_size(json.stringify(wjrb_text))
        catch wjrb_error
            give back 12
        end
    end

    to workbook_payload_size_error(wpse_sheet)
        // Preflight the serialized workbook size before json.stringify so a
        // sheet with up to 200,000 cells of 32 KiB input cannot force multi-GB
        // materialization before returning "too large". The first pass counts
        // raw bytes plus a conservative record floor and stops as soon as the
        // limit is crossed; a second pass computes a tight per-record encoded
        // upper bound only for sheets that may plausibly fit.
        set wpse_limit to MAX_WORKBOOK_BYTES
        set wpse_raw to workbook_text_size(wpse_sheet.name)
        if wpse_raw > wpse_limit then
            give back "workbook is too large (limit " + to_text(wpse_limit) + " bytes)"
        end
        set wpse_cell_count to 0
        set wpse_nonempty to 0
        for each wpse_cell in wpse_sheet.cells
            set wpse_cell_count to wpse_cell_count + 1
            if wpse_cell.input is not "" then
                set wpse_nonempty to wpse_nonempty + 1
                set wpse_raw to wpse_raw + workbook_text_size(wpse_cell.input)
                if wpse_raw + wpse_nonempty * 40 > wpse_limit then
                    give back "workbook is too large (limit " + to_text(wpse_limit) + " bytes)"
                end
            end
        end
        // Header/footer/integrity overhead is bounded and small; per-record
        // encoding is measured on individual cells (at most 32 KiB each) so
        // the full payload is never materialized during preflight.
        set wpse_total to 256 + workbook_text_size(json.stringify(wpse_sheet.name))
        set wpse_i to 0
        for each wpse_cell in wpse_sheet.cells
            if wpse_cell.input is not "" then
                set wpse_record to {row: wpse_cell.row, col: wpse_cell.col, input: wpse_cell.input}
                if wpse_cell.literal is yes then
                    set wpse_record.literal to yes
                end
                set wpse_total to wpse_total + workbook_text_size(json.stringify(wpse_record)) + 2
                if wpse_total > wpse_limit then
                    give back "workbook is too large (limit " + to_text(wpse_limit) + " bytes)"
                end
            end
            set wpse_i to wpse_i + 1
        end
        give back ""
    end

    to workbook_payload_json(wplj_sheet)
        // Serialize the core object once; the integrity hash is computed over
        // that exact JSON and appended as the final field, matching
        // json.stringify(workbook_payload(sheet)) without a second full copy.
        set wplj_core to workbook_core(wplj_sheet)
        set wplj_core_json to json.stringify(wplj_core)
        set wplj_integrity to "sha256:" + hash.sha256(wplj_core_json)
        if length(wplj_core_json) < 1 then
            give back ""
        end
        set wplj_prefix to text.slice(wplj_core_json, 0, length(wplj_core_json) - 1)
        set wplj_text to wplj_prefix + ", \"integrity\": \"" + wplj_integrity + "\"}"
        if workbook_text_too_large(wplj_text, MAX_WORKBOOK_BYTES) then
            give back ""
        end
        give back wplj_text
    end

    to workbook_payload(wpl_sheet)
        set wpl_core to workbook_core(wpl_sheet)
        give back {format: wpl_core.format, version: wpl_core.version, name: wpl_core.name, rows: wpl_core.rows, cols: wpl_core.cols, cells: wpl_core.cells, integrity: workbook_integrity(wpl_core)}
    end

    to workbook_sheet_name_error(wne_name)
        if is_text(wne_name) is no then
            give back "workbook name is not text"
        end
        if trim(wne_name) is "" then
            give back "workbook name is blank"
        end
        if length(wne_name) > MAX_SHEET_NAME then
            give back "workbook name is too long (limit " + to_text(MAX_SHEET_NAME) + " characters)"
        end
        if contains(wne_name, "\n") or contains(wne_name, "\r") then
            give back "workbook name must not contain line breaks"
        end
        set wne_i to 0
        while wne_i < length(wne_name)
            set wne_ch to text.slice(wne_name, wne_i, 1)
            set wne_code to csv_codepoint_first(wne_ch)
            if wne_code < 0 then
                give back "workbook name contains invalid text"
            end
            if csv_code_dangerous(wne_code) is yes then
                give back "workbook name must not contain control characters"
            end
            set wne_i to wne_i + 1
        end
        give back ""
    end

    to workbook_cell_shape(wcs_raw_cell, wcs_rows, wcs_cols)
        if is_record(wcs_raw_cell) is no then
            give back {ok: no, row: 0, col: 0, input: "", error: "cell is not an object"}
        end
        if is_finite_number(wcs_raw_cell.row) is no then
            give back {ok: no, row: 0, col: 0, input: "", error: "cell row is not a number"}
        end
        if math.floor(wcs_raw_cell.row) is not wcs_raw_cell.row then
            give back {ok: no, row: 0, col: 0, input: "", error: "cell row is not an integer"}
        end
        if wcs_raw_cell.row < 0 or wcs_raw_cell.row >= wcs_rows then
            give back {ok: no, row: 0, col: 0, input: "", error: "cell row is out of range"}
        end
        if is_finite_number(wcs_raw_cell.col) is no then
            give back {ok: no, row: 0, col: 0, input: "", error: "cell column is not a number"}
        end
        if math.floor(wcs_raw_cell.col) is not wcs_raw_cell.col then
            give back {ok: no, row: 0, col: 0, input: "", error: "cell column is not an integer"}
        end
        if wcs_raw_cell.col < 0 or wcs_raw_cell.col >= wcs_cols then
            give back {ok: no, row: 0, col: 0, input: "", error: "cell column is out of range"}
        end
        if is_text(wcs_raw_cell.input) is no then
            give back {ok: no, row: 0, col: 0, input: "", error: "cell input is not text"}
        end
        if workbook_text_size(wcs_raw_cell.input) > MAX_CELL_INPUT then
            give back {ok: no, row: 0, col: 0, input: "", literal: no, error: "cell input is too long"}
        end
        set wcs_literal to no
        if wcs_raw_cell.literal is yes then
            set wcs_literal to yes
        else if wcs_raw_cell.literal is not nothing and wcs_raw_cell.literal is not no then
            give back {ok: no, row: 0, col: 0, input: "", literal: no, error: "cell literal flag is invalid"}
        end
        give back {ok: yes, row: wcs_raw_cell.row, col: wcs_raw_cell.col, input: wcs_raw_cell.input, literal: wcs_literal, error: ""}
    end

    to workbook_sheet_error(wse_sheet)
        if is_record(wse_sheet) is no then
            give back "sheet is not an object"
        end
        set wse_name_error to workbook_sheet_name_error(wse_sheet.name)
        if wse_name_error is not "" then
            give back wse_name_error
        end
        if is_finite_number(wse_sheet.rows) is no then
            give back "sheet rows are not a number"
        end
        if math.floor(wse_sheet.rows) is not wse_sheet.rows or wse_sheet.rows < 1 then
            give back "sheet rows are invalid"
        end
        if wse_sheet.rows > MAX_SHEET_ROWS then
            give back "sheet rows exceed limit"
        end
        if is_finite_number(wse_sheet.cols) is no then
            give back "sheet columns are not a number"
        end
        if math.floor(wse_sheet.cols) is not wse_sheet.cols or wse_sheet.cols < 1 then
            give back "sheet columns are invalid"
        end
        if wse_sheet.cols > MAX_SHEET_COLS then
            give back "sheet columns exceed limit"
        end
        if is_list(wse_sheet.cells) is no then
            give back "sheet cells are not a list"
        end
        if length(wse_sheet.cells) > MAX_SHEET_CELLS then
            give back "sheet has too many cells"
        end
        set wse_shaped_cells to []
        for each wse_cell in wse_sheet.cells
            set wse_shaped to workbook_cell_shape(wse_cell, wse_sheet.rows, wse_sheet.cols)
            if wse_shaped.ok is no then
                give back wse_shaped.error
            end
            set wse_shaped_cells to push(wse_shaped_cells, {row: wse_shaped.row, col: wse_shaped.col})
        end
        set wse_entries to build_cell_index(wse_shaped_cells)
        set wse_i to 1
        while wse_i < length(wse_entries)
            if wse_entries[wse_i].key is wse_entries[wse_i - 1].key then
                give back "sheet has duplicate cells"
            end
            set wse_i to wse_i + 1
        end
        give back ""
    end

    to workbook_shape(wsh_raw)
        if is_record(wsh_raw) is no then
            give back {ok: no, kind: "schema", sheet: nothing, error: "workbook is not an object"}
        end
        if is_text(wsh_raw.format) is no or wsh_raw.format is not WORKBOOK_FORMAT then
            give back {ok: no, kind: "schema", sheet: nothing, error: "workbook has an unknown format"}
        end
        if is_finite_number(wsh_raw.version) is no then
            give back {ok: no, kind: "schema", sheet: nothing, error: "workbook has no numeric version"}
        end
        if math.floor(wsh_raw.version) is not wsh_raw.version or wsh_raw.version is not WORKBOOK_VERSION then
            give back {ok: no, kind: "version", sheet: nothing, error: "workbook version is not supported"}
        end
        set wsh_name_error to workbook_sheet_name_error(wsh_raw.name)
        if wsh_name_error is not "" then
            give back {ok: no, kind: "schema", sheet: nothing, error: wsh_name_error}
        end
        if is_finite_number(wsh_raw.rows) is no then
            give back {ok: no, kind: "schema", sheet: nothing, error: "workbook rows are not a number"}
        end
        if math.floor(wsh_raw.rows) is not wsh_raw.rows or wsh_raw.rows < 1 then
            give back {ok: no, kind: "schema", sheet: nothing, error: "workbook rows are invalid"}
        end
        if wsh_raw.rows > MAX_SHEET_ROWS then
            give back {ok: no, kind: "schema", sheet: nothing, error: "workbook rows exceed limit"}
        end
        if is_finite_number(wsh_raw.cols) is no then
            give back {ok: no, kind: "schema", sheet: nothing, error: "workbook columns are not a number"}
        end
        if math.floor(wsh_raw.cols) is not wsh_raw.cols or wsh_raw.cols < 1 then
            give back {ok: no, kind: "schema", sheet: nothing, error: "workbook columns are invalid"}
        end
        if wsh_raw.cols > MAX_SHEET_COLS then
            give back {ok: no, kind: "schema", sheet: nothing, error: "workbook columns exceed limit"}
        end
        if is_list(wsh_raw.cells) is no then
            give back {ok: no, kind: "schema", sheet: nothing, error: "workbook cells are not a list"}
        end
        if length(wsh_raw.cells) > MAX_SHEET_CELLS then
            give back {ok: no, kind: "schema", sheet: nothing, error: "workbook has too many cells"}
        end
        if is_text(wsh_raw.integrity) is no then
            give back {ok: no, kind: "integrity", sheet: nothing, error: "workbook has no integrity hash"}
        end
        set wsh_cells to []
        set wsh_seen to collections.defaultdict(no)
        for each wsh_raw_cell in wsh_raw.cells
            set wsh_shaped to workbook_cell_shape(wsh_raw_cell, wsh_raw.rows, wsh_raw.cols)
            if wsh_shaped.ok is no then
                give back {ok: no, kind: "schema", sheet: nothing, error: wsh_shaped.error}
            end
            set wsh_key to to_text(wsh_shaped.row) + ":" + to_text(wsh_shaped.col)
            if collections.get(wsh_seen, wsh_key).value is yes then
                give back {ok: no, kind: "schema", sheet: nothing, error: "workbook has duplicate cells"}
            end
            set wsh_seen to collections.put(wsh_seen, wsh_key, yes)
            if wsh_shaped.literal is yes then
                set wsh_cells to push(wsh_cells, {row: wsh_shaped.row, col: wsh_shaped.col, input: wsh_shaped.input, literal: yes})
            else
                set wsh_cells to push(wsh_cells, {row: wsh_shaped.row, col: wsh_shaped.col, input: wsh_shaped.input})
            end
        end
        set wsh_cells to sort(wsh_cells, "col")
        set wsh_cells to sort(wsh_cells, "row")
        if workbook_integrity_format_ok(wsh_raw.integrity) is no then
            give back {ok: no, kind: "integrity", sheet: nothing, error: "workbook integrity hash is malformed"}
        end
        set wsh_core to {format: wsh_raw.format, version: wsh_raw.version, name: wsh_raw.name, rows: wsh_raw.rows, cols: wsh_raw.cols, cells: wsh_cells}
        if constant_time_text_equal(workbook_integrity(wsh_core), wsh_raw.integrity) is no then
            give back {ok: no, kind: "integrity", sheet: nothing, error: "workbook integrity does not match"}
        end
        set wsh_sheet to create_sheet(wsh_raw.rows, wsh_raw.cols)
        set wsh_sheet.name to wsh_raw.name
        for each wsh_cell in wsh_cells
            set wsh_ref to position_to_ref(wsh_cell.row, wsh_cell.col)
            if wsh_cell.literal is yes then
                set wsh_sheet to store_input_literal_status(wsh_sheet, wsh_ref, wsh_cell.input).sheet
            else
                set wsh_sheet to store_input(wsh_sheet, wsh_ref, wsh_cell.input)
            end
        end
        set wsh_sheet to recalculate(wsh_sheet)
        give back {ok: yes, kind: "", sheet: wsh_sheet, integrity: wsh_raw.integrity, error: ""}
    end

    to workbook_read_integrity(wri_file_path)
        if workbook_blank(wri_file_path) then
            give back {ok: no, integrity: "", error: "no workbook path given"}
        end
        if files.exists(wri_file_path) is no then
            give back {ok: no, integrity: "", error: "workbook not found: " + wri_file_path}
        end
        if workbook_path_is_directory(wri_file_path) is yes then
            give back {ok: no, integrity: "", error: "cannot read workbook: path is a directory"}
        end
        if workbook_path_is_special(wri_file_path) is yes then
            give back {ok: no, integrity: "", error: "cannot read workbook: path is not a regular file"}
        end
        set wri_read to workbook_read_bounded(wri_file_path, MAX_WORKBOOK_BYTES)
        if wri_read.ok is no then
            give back {ok: no, integrity: "", error: "cannot read workbook: " + wri_read.error}
        end
        set wri_body to wri_read.text
        set wri_bom to bytes.text([239, 187, 191])
        if starts_with(wri_body, wri_bom) then
            set wri_body to text.slice(wri_body, 1, length(wri_body) - 1)
        end
        set wri_depth_error to json_depth_error(wri_body)
        if wri_depth_error is not "" then
            give back {ok: no, integrity: "", error: "cannot parse workbook: " + wri_depth_error}
        end
        set wri_raw to nothing
        try
            set wri_raw to json.parse(wri_body)
        catch error
            give back {ok: no, integrity: "", error: "cannot parse workbook: malformed JSON"}
        end
        if is_record(wri_raw) is no then
            give back {ok: no, integrity: "", error: "cannot read workbook: payload is not an object"}
        end
        if workbook_integrity_format_ok(wri_raw.integrity) is no then
            give back {ok: no, integrity: "", error: "cannot read workbook: integrity hash is malformed"}
        end
        set wri_shaped to workbook_shape(wri_raw)
        if wri_shaped.ok is no then
            give back {ok: no, integrity: "", error: "cannot read workbook: " + wri_shaped.error}
        end
        give back {ok: yes, integrity: wri_shaped.integrity, error: ""}
    end

    to save_workbook(svw_sheet, svw_file_path)
        set svw_sheet_error to workbook_sheet_error(svw_sheet)
        if svw_sheet_error is not "" then
            give back {ok: no, path: "", backup: "", error: "cannot save workbook: " + svw_sheet_error}
        end
        set svw_size_error to workbook_payload_size_error(svw_sheet)
        if svw_size_error is not "" then
            give back {ok: no, path: "", backup: "", error: "cannot save workbook: " + svw_size_error}
        end
        set svw_text to workbook_payload_json(svw_sheet)
        if svw_text is "" then
            give back {ok: no, path: "", backup: "", error: "cannot save workbook: workbook is too large (limit " + to_text(MAX_WORKBOOK_BYTES) + " bytes)"}
        end
        if workbook_text_too_large(svw_text, MAX_WORKBOOK_BYTES) then
            give back {ok: no, path: "", backup: "", error: "cannot save workbook: workbook is too large (limit " + to_text(MAX_WORKBOOK_BYTES) + " bytes)"}
        end
        set svw_written to write_text_atomic(svw_file_path, svw_text)
        if svw_written.ok is no then
            give back {ok: no, path: "", backup: "", error: "cannot save workbook: " + svw_written.error}
        end
        give back {ok: yes, path: svw_file_path, backup: "", error: ""}
    end
    to load_workbook(lwb_file_path)
        if workbook_blank(lwb_file_path) then
            give back {ok: no, kind: "missing", sheet: nothing, error: "no workbook path given"}
        end
        if files.exists(lwb_file_path) is no then
            give back {ok: no, kind: "missing", sheet: nothing, error: "workbook not found: " + lwb_file_path}
        end
        if workbook_path_is_directory(lwb_file_path) is yes then
            give back {ok: no, kind: "io", sheet: nothing, error: "cannot read workbook: path is a directory"}
        end
        if workbook_path_is_special(lwb_file_path) is yes then
            give back {ok: no, kind: "io", sheet: nothing, error: "cannot read workbook: path is not a regular file"}
        end
        set lwb_read to workbook_read_bounded(lwb_file_path, MAX_WORKBOOK_BYTES)
        if lwb_read.ok is no then
            give back {ok: no, kind: "io", sheet: nothing, error: "cannot read workbook: " + lwb_read.error}
        end
        set lwb_body to lwb_read.text
        set lwb_bom to bytes.text([239, 187, 191])
        if starts_with(lwb_body, lwb_bom) then
            set lwb_body to text.slice(lwb_body, 1, length(lwb_body) - 1)
        end
        if trim(lwb_body) is "" then
            give back {ok: no, kind: "empty", sheet: nothing, error: "workbook is empty: " + lwb_file_path}
        end
        set lwb_depth_error to json_depth_error(lwb_body)
        if lwb_depth_error is not "" then
            give back {ok: no, kind: "parse", sheet: nothing, error: "cannot parse workbook: " + lwb_depth_error}
        end
        set lwb_raw to nothing
        try
            set lwb_raw to json.parse(lwb_body)
        catch error of Error lwb_problem
            give back {ok: no, kind: "parse", sheet: nothing, error: "cannot parse workbook: " + to_text(lwb_problem.message)}
        end
        set lwb_shaped to workbook_shape(lwb_raw)
        if lwb_shaped.ok is no then
            give back {ok: no, kind: lwb_shaped.kind, sheet: nothing, error: "cannot read workbook: " + lwb_shaped.error}
        end
        give back {ok: yes, kind: "", sheet: lwb_shaped.sheet, integrity: lwb_shaped.integrity, error: ""}
    end

    to backup_workbook_file(bwf_file_path)
        if workbook_blank(bwf_file_path) then
            give back {ok: no, path: "", error: "no workbook path given"}
        end
        if files.exists(bwf_file_path) is no then
            give back {ok: yes, path: "", error: ""}
        end
        if workbook_path_is_directory(bwf_file_path) is yes then
            give back {ok: no, path: "", error: "cannot back up workbook: path is a directory"}
        end
        if workbook_path_is_special(bwf_file_path) is yes then
            give back {ok: no, path: "", error: "cannot back up workbook: path is not a regular file"}
        end
        set bwf_read to workbook_read_regular(bwf_file_path, MAX_WORKBOOK_BYTES)
        if bwf_read.ok is no then
            give back {ok: no, path: "", error: "cannot back up workbook: " + bwf_read.error}
        end
        set bwf_loaded to load_workbook(bwf_file_path)
        if bwf_loaded.ok is no then
            give back {ok: no, path: "", error: "cannot back up workbook: " + bwf_loaded.error}
        end
        set bwf_destination to bwf_file_path + WORKBOOK_BACKUP_SUFFIX
        set bwf_written to write_text_atomic(bwf_destination, bwf_read.text)
        if bwf_written.ok is no then
            give back {ok: no, path: "", error: bwf_written.error}
        end
        give back {ok: yes, path: bwf_destination, error: ""}
    end

    to copy_workbook_file(cwf_source, cwf_destination)
        if workbook_blank(cwf_source) then
            give back {ok: no, path: "", error: "no workbook path given"}
        end
        if workbook_blank(cwf_destination) then
            give back {ok: no, path: "", error: "no destination path given"}
        end
        if files.exists(cwf_source) is no then
            give back {ok: no, path: "", error: "workbook not found: " + cwf_source}
        end
        if workbook_path_is_directory(cwf_source) is yes then
            give back {ok: no, path: "", error: "cannot copy workbook: path is a directory"}
        end
        if workbook_path_is_special(cwf_source) is yes then
            give back {ok: no, path: "", error: "cannot copy workbook: path is not a regular file"}
        end
        set cwf_read to workbook_read_regular(cwf_source, MAX_WORKBOOK_BYTES)
        if cwf_read.ok is no then
            give back {ok: no, path: "", error: "cannot copy workbook: " + cwf_read.error}
        end
        set cwf_loaded to load_workbook(cwf_source)
        if cwf_loaded.ok is no then
            give back {ok: no, path: "", error: "cannot copy workbook: " + cwf_loaded.error}
        end
        set cwf_written to write_text_atomic(cwf_destination, cwf_read.text)
        if cwf_written.ok is no then
            give back {ok: no, path: "", error: cwf_written.error}
        end
        give back {ok: yes, path: cwf_destination, error: ""}
    end

    to save_workbook_with_backup(swb_sheet, swb_file_path)
        set swb_backup to backup_workbook_file(swb_file_path)
        if swb_backup.ok is no then
            give back {ok: no, path: "", backup: "", error: swb_backup.error}
        end
        set swb_saved to save_workbook(swb_sheet, swb_file_path)
        if swb_saved.ok is no then
            if swb_backup.path is not "" and files.exists(swb_backup.path) is yes then
                set swb_primary_now to load_workbook(swb_file_path)
                if swb_primary_now.ok is no then
                    set swb_backup_read to workbook_read_regular(swb_backup.path, MAX_WORKBOOK_BYTES)
                    if swb_backup_read.ok is yes then
                        set swb_restore_try to write_text_atomic(swb_file_path, swb_backup_read.text)
                    end
                end
            end
            give back {ok: no, path: "", backup: swb_backup.path, error: swb_saved.error}
        end
        give back {ok: yes, path: swb_file_path, backup: swb_backup.path, error: ""}
    end

    to restore_workbook_file(rwf_source, rwf_destination)
        if workbook_blank(rwf_source) then
            give back {ok: no, path: "", error: "no backup path given"}
        end
        if workbook_blank(rwf_destination) then
            give back {ok: no, path: "", error: "no workbook path given"}
        end
        if files.exists(rwf_source) is no then
            give back {ok: no, path: "", error: "backup not found: " + rwf_source}
        end
        if workbook_path_is_directory(rwf_source) is yes then
            give back {ok: no, path: "", error: "cannot restore: path is a directory"}
        end
        if workbook_path_is_special(rwf_source) is yes then
            give back {ok: no, path: "", error: "cannot restore: path is not a regular file"}
        end
        if workbook_path_is_directory(rwf_destination) is yes then
            give back {ok: no, path: "", error: "cannot restore: destination is a directory"}
        end
        set rwf_read to workbook_read_regular(rwf_source, MAX_WORKBOOK_BYTES)
        if rwf_read.ok is no then
            give back {ok: no, path: "", error: "cannot restore: " + rwf_read.error}
        end
        set rwf_loaded to load_workbook(rwf_source)
        if rwf_loaded.ok is no then
            give back {ok: no, path: "", error: "cannot restore: " + rwf_loaded.error}
        end
        set rwf_saved to save_workbook(rwf_loaded.sheet, rwf_destination)
        if rwf_saved.ok is no then
            give back {ok: no, path: "", error: rwf_saved.error}
        end
        give back {ok: yes, path: rwf_destination, error: ""}
    end

    to workbook_lock_payload(wlp_pid, wlp_session)
        set wlp_epoch to time.now().seconds
        give back {app: "spreadsheet", version: SPREADSHEET_VERSION, pid: wlp_pid, session: wlp_session, epoch: wlp_epoch, heartbeat: wlp_epoch, pid_start: workbook_pid_start(wlp_pid), started_at: time.format(wlp_epoch, "%Y-%m-%d %H:%M:%S")}
    end

    to read_workbook_lock(rwl_file_path)
        set rwl_read to workbook_read_regular(rwl_file_path, MAX_LOCK_BYTES)
        if rwl_read.ok is no then
            give back {ok: no, owner: nothing, error: rwl_read.error}
        end
        set rwl_owner to nothing
        set rwl_text to trim(rwl_read.text)
        try
            set rwl_owner to json.parse(rwl_text)
        catch error
            set rwl_lines to text.split(rwl_text, "\n")
            if length(rwl_lines) > 1 then
                set rwl_first to trim(rwl_lines[0])
                if rwl_first is not "" then
                    try
                        set rwl_owner to json.parse(rwl_first)
                    catch first_error
                        set rwl_owner to nothing
                    end
                end
            end
            if rwl_owner is nothing then
                give back {ok: no, owner: nothing, error: "lock is not valid JSON"}
            end
        end
        if is_record(rwl_owner) is no then
            give back {ok: no, owner: nothing, error: "lock payload is not an object"}
        end
        give back {ok: yes, owner: rwl_owner, error: ""}
    end

    to workbook_lock_owner_stale(wls_owner, wls_now)
        if is_record(wls_owner) is no then
            give back yes
        end
        set wls_latest to nothing
        set wls_heartbeat to number_or_nothing(wls_owner.heartbeat)
        if wls_heartbeat is not nothing then
            if wls_heartbeat > 0 then
                set wls_latest to wls_heartbeat
            end
        end
        if wls_latest is nothing then
            set wls_epoch to number_or_nothing(wls_owner.epoch)
            if wls_epoch is not nothing then
                if wls_epoch > 0 then
                    set wls_latest to wls_epoch
                end
            end
        end
        // Liveness and process identity are authoritative over wall-clock
        // timestamps. Checking them first prevents a backwards clock step from
        // making a live owner's future heartbeat look corrupt and stealing it.
        set wls_owner_pid to number_or_nothing(wls_owner.pid)
        if wls_owner_pid is not nothing and wls_owner_pid > 0 then
            if workbook_pid_alive(wls_owner_pid) is no then
                give back yes
            end
            if workbook_procfs_available() is no then
                give back no
            end
            set wls_recorded_start to ""
            if wls_owner.pid_start is not nothing then
                set wls_recorded_start to to_text(wls_owner.pid_start)
            end
            set wls_current_start to workbook_pid_start(wls_owner_pid)
            if wls_recorded_start is not "" and wls_current_start is not "" then
                if constant_time_text_equal(wls_recorded_start, wls_current_start) is no then
                    give back yes
                end
                give back no
            end
        end
        // A timestamp far in the future is invalid metadata, not proof that
        // an owner is dead: clock rollback, NTP skew, or forgery must never
        // let a live lock be reclaimed. Only PID liveness/start identity can
        // mark a future-stamped owner stale, and that check ran above.
        if wls_latest is not nothing then
            if wls_latest > wls_now + LOCK_STALE_SECONDS then
                give back no
            end
        end
        if wls_latest is not nothing then
            if wls_now - wls_latest > LOCK_STALE_SECONDS then
                give back yes
            end
            give back no
        end
        give back yes
    end

    to workbook_lock_stale(wls_file_path)
        set wls_current to read_workbook_lock(wls_file_path)
        if wls_current.ok is no then
            give back yes
        end
        give back workbook_lock_owner_stale(wls_current.owner, time.now().seconds)
    end

    to default_workbook_lock_path(dlp_file_path)
        if workbook_blank(dlp_file_path) then
            give back ""
        end
        give back dlp_file_path + WORKBOOK_LOCK_SUFFIX
    end

    to lock_guard_owner_signature(lgos_owner)
        if is_record(lgos_owner) is no then
            give back "invalid"
        end
        set lgos_session to ""
        if lgos_owner.session is not nothing then
            set lgos_session to to_text(lgos_owner.session)
        end
        set lgos_pid to ""
        if lgos_owner.pid is not nothing then
            set lgos_pid to to_text(lgos_owner.pid)
        end
        set lgos_epoch to ""
        if lgos_owner.epoch is not nothing then
            set lgos_epoch to to_text(lgos_owner.epoch)
        end
        set lgos_heartbeat to ""
        if lgos_owner.heartbeat is not nothing then
            set lgos_heartbeat to to_text(lgos_owner.heartbeat)
        end
        give back hash.sha256(lgos_session + "|" + lgos_pid + "|" + lgos_epoch + "|" + lgos_heartbeat)
    end

    to workbook_unlink_matching_text(wumt_file_path, wumt_expected)
        if workbook_blank(wumt_file_path) then
            give back no
        end
        if workbook_path_is_special(wumt_file_path) is yes then
            give back no
        end
        set wumt_anchor to workbook_anchor_open(wumt_file_path)
        if wumt_anchor.ok is no then
            give back no
        end
        set wumt_leaf to wumt_anchor.leaf
        set wumt_anchored to workbook_path_child(wumt_anchor.fd_path, wumt_leaf)
        set wumt_pre_stat to workbook_lstat_safe(wumt_anchored)
        if workbook_stat_is_regular(wumt_pre_stat) is no then
            workbook_anchor_close(wumt_anchor)
            give back no
        end
        set wumt_tomb_leaf to wumt_leaf + ".remove." + text.replace(uuid.generate(), "-", "")
        set wumt_tomb to workbook_path_child(wumt_anchor.fd_path, wumt_tomb_leaf)
        set wumt_renamed to no
        try
            files.rename(wumt_anchored, wumt_tomb)
            set wumt_renamed to yes
        catch wumt_rename_error
            set wumt_renamed to no
        end
        if wumt_renamed is no then
            workbook_anchor_close(wumt_anchor)
            give back no
        end
        set wumt_moved to workbook_anchored_read_at(wumt_anchor, wumt_tomb_leaf, MAX_LOCK_BYTES)
        if wumt_moved.ok is no then
            // The claimed file could not be inspected (unreadable, malformed
            // UTF-8, or over the lock size cap). Put it back under its
            // original name when that name is still free.
            set wumt_moved_stat to workbook_lstat_safe(wumt_tomb)
            if workbook_stat_is_regular(wumt_moved_stat) is yes then
                if workbook_lstat_safe(wumt_anchored) is nothing then
                    try
                        files.rename(wumt_tomb, wumt_anchored)
                    catch wumt_unreadable_restore_error
                    end
                end
            end
            workbook_anchor_close(wumt_anchor)
            give back no
        end
        if constant_time_text_equal(wumt_moved.text, wumt_expected) is yes then
            workbook_remove_anchored_quiet(wumt_anchor, wumt_tomb_leaf)
            workbook_anchor_close(wumt_anchor)
            give back yes
        end
        // The entry changed before it could be claimed. Restore the exact
        // moved contents with O_EXCL semantics instead of deleting a live file.
        set wumt_restored to no
        try
            set wumt_restored to files.create_exclusive(wumt_anchored, wumt_moved.text)
        catch wumt_restore_error
            set wumt_restored to no
        end
        if wumt_restored is yes then
            workbook_remove_anchored_quiet(wumt_anchor, wumt_tomb_leaf)
        end
        workbook_anchor_close(wumt_anchor)
        give back no
    end
    to workbook_unlink_unreadable_stale(wuus_file_path, wuus_limit)
        if workbook_blank(wuus_file_path) then
            give back no
        end
        if is_finite_number(wuus_limit) is no then
            give back no
        end
        if wuus_limit < 0 then
            give back no
        end
        if workbook_path_is_special(wuus_file_path) is yes then
            give back no
        end
        set wuus_anchor to workbook_anchor_open(wuus_file_path)
        if wuus_anchor.ok is no then
            give back no
        end
        set wuus_leaf to wuus_anchor.leaf
        set wuus_anchored to workbook_path_child(wuus_anchor.fd_path, wuus_leaf)
        set wuus_pre_stat to workbook_lstat_safe(wuus_anchored)
        if workbook_stat_is_regular(wuus_pre_stat) is no then
            workbook_anchor_close(wuus_anchor)
            give back no
        end
        set wuus_tomb_leaf to wuus_leaf + ".remove." + text.replace(uuid.generate(), "-", "")
        set wuus_tomb to workbook_path_child(wuus_anchor.fd_path, wuus_tomb_leaf)
        set wuus_renamed to no
        try
            files.rename(wuus_anchored, wuus_tomb)
            set wuus_renamed to yes
        catch wuus_rename_error
            set wuus_renamed to no
        end
        if wuus_renamed is no then
            workbook_anchor_close(wuus_anchor)
            give back no
        end
        set wuus_moved to workbook_anchored_read_at(wuus_anchor, wuus_tomb_leaf, wuus_limit)
        if wuus_moved.ok is no then
            set wuus_moved_stat to workbook_lstat_safe(wuus_tomb)
            if workbook_stat_is_regular(wuus_moved_stat) is yes then
                workbook_remove_anchored_quiet(wuus_anchor, wuus_tomb_leaf)
                workbook_anchor_close(wuus_anchor)
                give back yes
            end
            if workbook_lstat_safe(wuus_anchored) is nothing then
                try
                    files.rename(wuus_tomb, wuus_anchored)
                catch wuus_restore_error
                end
            end
            workbook_anchor_close(wuus_anchor)
            give back no
        end
        set wuus_restored to no
        try
            set wuus_restored to files.create_exclusive(wuus_anchored, wuus_moved.text)
        catch wuus_create_error
            set wuus_restored to no
        end
        if wuus_restored is yes then
            workbook_remove_anchored_quiet(wuus_anchor, wuus_tomb_leaf)
            workbook_anchor_close(wuus_anchor)
            give back no
        end
        if workbook_lstat_safe(wuus_anchored) is nothing then
            try
                files.rename(wuus_tomb, wuus_anchored)
            catch wuus_rename_back_error
            end
        end
        workbook_anchor_close(wuus_anchor)
        give back no
    end
    to acquire_lock_mutation_guard(almg_lock_path)
        if workbook_blank(almg_lock_path) then
            give back {ok: no, path: "", error: "no lock path given"}
        end
        set almg_guard_path to almg_lock_path + ".guard"
        if workbook_path_is_special(almg_guard_path) is yes then
            give back {ok: no, path: "", error: "lock guard " + almg_guard_path + " is not a regular file"}
        end
        set almg_pid to workbook_pid()
        set almg_session to workbook_csprng_token("guard")
        if almg_session is "" then
            give back {ok: no, path: "", error: "cannot acquire lock mutation guard: CSPRNG token unavailable"}
        end
        set almg_raw to json.stringify(workbook_lock_payload(almg_pid, almg_session)) + "\n"
        set almg_create to workbook_create_exclusive_anchored(almg_guard_path, almg_raw)
        set almg_created to almg_create.ok
        if almg_created is yes then
            workbook_guard_token_set(almg_guard_path, almg_session)
            give back {ok: yes, path: almg_guard_path, error: ""}
        end
        set almg_existing to read_workbook_lock(almg_guard_path)
        if almg_existing.ok is yes then
            if workbook_lock_owner_stale(almg_existing.owner, time.now().seconds) is yes then
                set almg_sig to lock_guard_owner_signature(almg_existing.owner)
                set almg_claim_path to almg_guard_path + ".reclaim." + almg_sig
                set almg_claim_create to workbook_create_exclusive_anchored(almg_claim_path, almg_raw)
                set almg_claim_created to almg_claim_create.ok
                if almg_claim_created is yes then
                    set almg_recheck to read_workbook_lock(almg_guard_path)
                    if almg_recheck.ok is yes then
                        if workbook_lock_owner_stale(almg_recheck.owner, time.now().seconds) is yes then
                            if constant_time_text_equal(lock_guard_owner_signature(almg_recheck.owner), almg_sig) is yes then
                                set almg_expected_raw to read_text_limited_quiet(almg_guard_path, MAX_LOCK_BYTES)
                                if almg_expected_raw.ok is yes then
                                    if workbook_unlink_matching_text(almg_guard_path, almg_expected_raw.text) is yes then
                                        set almg_recreate to workbook_create_exclusive_anchored(almg_guard_path, almg_raw)
                                        set almg_created to almg_recreate.ok
                                    end
                                end
                            end
                        end
                    end
                    workbook_remove_quiet(almg_claim_path)
                end
            end
        end
        if almg_created is yes then
            workbook_guard_token_set(almg_guard_path, almg_session)
            give back {ok: yes, path: almg_guard_path, error: ""}
        end
        give back {ok: no, path: "", error: "another spreadsheet command is already using " + almg_lock_path + " (lock mutation in progress)"}
    end
    to text_ends_with(tew_value, tew_suffix)
        if is_text(tew_value) is no or is_text(tew_suffix) is no then
            give back no
        end
        set tew_text to lowercase(tew_value)
        set tew_tail to lowercase(tew_suffix)
        if length(tew_text) < length(tew_tail) then
            give back no
        end
        if length(tew_tail) is 0 then
            give back yes
        end
        give back text.slice(tew_text, length(tew_text) - length(tew_tail), length(tew_tail)) is tew_tail
    end

    to release_lock_mutation_guard(rlmg_guard_path)
        if is_text(rlmg_guard_path) is no then
            give back nothing
        end
        if trim(rlmg_guard_path) is "" then
            give back nothing
        end
        if text_ends_with(rlmg_guard_path, ".guard") is no then
            give back nothing
        end
        set rlmg_stored_token to workbook_guard_token_get(rlmg_guard_path)
        if rlmg_stored_token is "" then
            // A guard not acquired through this process has no in-process
            // token ownership and must never be removed by path alone.
            give back nothing
        end
        set rlmg_current to read_workbook_lock(rlmg_guard_path)
        if rlmg_current.ok is no then
            workbook_guard_token_clear(rlmg_guard_path)
            give back nothing
        end
        set rlmg_owner_pid to number_or_nothing(rlmg_current.owner.pid)
        if rlmg_owner_pid is nothing then
            workbook_guard_token_clear(rlmg_guard_path)
            give back nothing
        end
        set rlmg_pid to workbook_pid()
        if math.floor(rlmg_owner_pid) is not rlmg_pid then
            workbook_guard_token_clear(rlmg_guard_path)
            give back nothing
        end
        if is_text(rlmg_current.owner.session) is no then
            workbook_guard_token_clear(rlmg_guard_path)
            give back nothing
        end
        if constant_time_text_equal(to_text(rlmg_current.owner.session), rlmg_stored_token) is no then
            workbook_guard_token_clear(rlmg_guard_path)
            give back nothing
        end
        set rlmg_expected_raw to read_text_limited_quiet(rlmg_guard_path, MAX_LOCK_BYTES)
        if rlmg_expected_raw.ok is no then
            workbook_guard_token_clear(rlmg_guard_path)
            give back nothing
        end
        // Claim the guard by atomic rename, verify the moved bytes are still
        // our guard, and only then remove the private tombstone. If another
        // writer replaced it between read and rename the helper restores it
        // with O_EXCL semantics instead of deleting the live replacement.
        workbook_unlink_matching_text(rlmg_guard_path, rlmg_expected_raw.text)
        workbook_guard_token_clear(rlmg_guard_path)
        give back nothing
    end
    to renew_workbook_lock(rnl_file_path, rnl_pid, rnl_session)
        if workbook_blank(rnl_file_path) then
            give back {ok: no, renewed: no, owner: nothing, heartbeat: 0, error: "no lock path given"}
        end
        set rnl_pid_number to number_or_nothing(rnl_pid)
        if rnl_pid_number is nothing then
            give back {ok: no, renewed: no, owner: nothing, heartbeat: 0, error: "no owner pid given for lock renewal"}
        end
        if rnl_pid_number <= 0 then
            give back {ok: no, renewed: no, owner: nothing, heartbeat: 0, error: "no owner pid given for lock renewal"}
        end
        set rnl_pid to math.floor(rnl_pid_number)
        if is_text(rnl_session) is no then
            give back {ok: no, renewed: no, owner: nothing, heartbeat: 0, error: "lock renewal requires a session token"}
        end
        if trim(rnl_session) is "" then
            give back {ok: no, renewed: no, owner: nothing, heartbeat: 0, error: "lock renewal requires a session token"}
        end
        if workbook_path_is_special(rnl_file_path) is yes then
            give back {ok: no, renewed: no, owner: nothing, heartbeat: 0, error: "workbook lock " + rnl_file_path + " is not a regular file"}
        end
        if files.exists(rnl_file_path) is no then
            give back {ok: no, renewed: no, owner: nothing, heartbeat: 0, error: "workbook lock " + rnl_file_path + " does not exist"}
        end
        set rnl_guard to acquire_lock_mutation_guard(rnl_file_path)
        if rnl_guard.ok is no then
            give back {ok: no, renewed: no, owner: nothing, heartbeat: 0, error: rnl_guard.error}
        end
        set rnl_guard_path to rnl_guard.path
        set rnl_current to read_workbook_lock(rnl_file_path)
        if rnl_current.ok is no then
            release_lock_mutation_guard(rnl_guard_path)
            give back {ok: no, renewed: no, owner: nothing, heartbeat: 0, error: "cannot verify lock " + rnl_file_path + ": " + rnl_current.error}
        end
        set rnl_owner_pid to number_or_nothing(rnl_current.owner.pid)
        if rnl_owner_pid is nothing then
            release_lock_mutation_guard(rnl_guard_path)
            give back {ok: no, renewed: no, owner: rnl_current.owner, heartbeat: 0, error: "lock is not owned by pid " + to_text(rnl_pid)}
        end
        if rnl_owner_pid <= 0 then
            release_lock_mutation_guard(rnl_guard_path)
            give back {ok: no, renewed: no, owner: rnl_current.owner, heartbeat: 0, error: "lock is not owned by pid " + to_text(rnl_pid)}
        end
        if math.floor(rnl_owner_pid) is not rnl_pid then
            release_lock_mutation_guard(rnl_guard_path)
            give back {ok: no, renewed: no, owner: rnl_current.owner, heartbeat: 0, error: "lock is not owned by pid " + to_text(rnl_pid)}
        end
        set rnl_owner_session to ""
        if rnl_current.owner.session is not nothing then
            set rnl_owner_session to to_text(rnl_current.owner.session)
        end
        if rnl_owner_session is "" or constant_time_text_equal(rnl_owner_session, to_text(rnl_session)) is no then
            release_lock_mutation_guard(rnl_guard_path)
            give back {ok: no, renewed: no, owner: rnl_current.owner, heartbeat: 0, error: "lock session does not match the current owner"}
        end
        set rnl_payload to workbook_lock_payload(rnl_pid, rnl_session)
        set rnl_epoch to number_or_nothing(rnl_current.owner.epoch)
        if rnl_epoch is not nothing and rnl_epoch > 0 then
            set rnl_payload.epoch to rnl_epoch
        end
        set rnl_written to write_text_atomic(rnl_file_path, json.stringify(rnl_payload) + "\n")
        if rnl_written.ok is no then
            release_lock_mutation_guard(rnl_guard_path)
            give back {ok: no, renewed: no, owner: rnl_current.owner, heartbeat: 0, error: "cannot write lock " + rnl_file_path + ": " + rnl_written.error}
        end
        set rnl_after to read_workbook_lock(rnl_file_path)
        if rnl_after.ok is no then
            release_lock_mutation_guard(rnl_guard_path)
            give back {ok: no, renewed: no, owner: rnl_current.owner, heartbeat: 0, error: "cannot verify lock " + rnl_file_path + ": " + rnl_after.error}
        end
        set rnl_after_session to ""
        if rnl_after.owner.session is not nothing then
            set rnl_after_session to to_text(rnl_after.owner.session)
        end
        if constant_time_text_equal(rnl_after_session, to_text(rnl_session)) is no then
            release_lock_mutation_guard(rnl_guard_path)
            give back {ok: no, renewed: no, owner: rnl_after.owner, heartbeat: 0, error: "workbook lock " + rnl_file_path + " changed while renewing it"}
        end
        set rnl_after_pid to number_or_nothing(rnl_after.owner.pid)
        if rnl_after_pid is nothing then
            release_lock_mutation_guard(rnl_guard_path)
            give back {ok: no, renewed: no, owner: rnl_after.owner, heartbeat: 0, error: "workbook lock " + rnl_file_path + " changed while renewing it"}
        end
        if math.floor(rnl_after_pid) is not rnl_pid then
            release_lock_mutation_guard(rnl_guard_path)
            give back {ok: no, renewed: no, owner: rnl_after.owner, heartbeat: 0, error: "workbook lock " + rnl_file_path + " changed while renewing it"}
        end
        set rnl_heartbeat to number_or_nothing(rnl_after.owner.heartbeat)
        if rnl_heartbeat is nothing then
            set rnl_heartbeat to 0
        end
        release_lock_mutation_guard(rnl_guard_path)
        give back {ok: yes, renewed: yes, owner: rnl_after.owner, heartbeat: rnl_heartbeat, error: ""}
    end

    to refresh_workbook_lock_heartbeat(rfl_file_path, rfl_pid, rfl_session)
        give back renew_workbook_lock(rfl_file_path, rfl_pid, rfl_session)
    end

    to acquire_workbook_lock(awl_file_path, awl_pid, awl_session)
        if workbook_blank(awl_file_path) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, error: "no lock path given"}
        end
        set awl_pid_number to number_or_nothing(awl_pid)
        if awl_pid_number is nothing then
            give back {ok: no, acquired: no, stale: no, owner: nothing, error: "no owner pid given for lock"}
        end
        if awl_pid_number <= 0 then
            give back {ok: no, acquired: no, stale: no, owner: nothing, error: "no owner pid given for lock"}
        end
        set awl_pid to math.floor(awl_pid_number)
        if is_text(awl_session) is no then
            give back {ok: no, acquired: no, stale: no, owner: nothing, error: "lock session token must not be blank"}
        end
        if trim(awl_session) is "" then
            give back {ok: no, acquired: no, stale: no, owner: nothing, error: "lock session token must not be blank"}
        end
        if workbook_path_is_special(awl_file_path) is yes then
            give back {ok: no, acquired: no, stale: no, owner: nothing, error: "workbook lock " + awl_file_path + " is not a regular file"}
        end
        set awl_stale to no
        if files.exists(awl_file_path) is yes then
            if workbook_path_is_directory(awl_file_path) is yes then
                give back {ok: no, acquired: no, stale: no, owner: nothing, error: "workbook lock " + awl_file_path + " exists but cannot be read safely"}
            end
            set awl_current to read_workbook_lock(awl_file_path)
            if awl_current.ok is yes then
                set awl_owner_pid to number_or_nothing(awl_current.owner.pid)
                if awl_owner_pid is not nothing and awl_owner_pid > 0 and awl_owner_pid is awl_pid then
                    set awl_owner_session to ""
                    if awl_current.owner.session is not nothing then
                        set awl_owner_session to to_text(awl_current.owner.session)
                    end
                    if constant_time_text_equal(awl_owner_session, to_text(awl_session)) is yes then
                        set awl_renewed to renew_workbook_lock(awl_file_path, awl_pid, awl_session)
                        if awl_renewed.ok is yes then
                            give back {ok: yes, acquired: yes, stale: no, owner: awl_renewed.owner, error: ""}
                        end
                        give back {ok: no, acquired: no, stale: no, owner: awl_renewed.owner, error: awl_renewed.error}
                    end
                    if workbook_lock_owner_stale(awl_current.owner, time.now().seconds) is yes then
                        set awl_stale to yes
                    else
                        give back {ok: no, acquired: no, stale: no, owner: awl_current.owner, error: "another spreadsheet command is already using " + awl_file_path + " (pid " + to_text(awl_owner_pid) + " in another session)"}
                    end
                else if workbook_lock_owner_stale(awl_current.owner, time.now().seconds) is yes then
                    set awl_stale to yes
                else if awl_owner_pid is not nothing and awl_owner_pid > 0 then
                    give back {ok: no, acquired: no, stale: no, owner: awl_current.owner, error: "another spreadsheet command is already using " + awl_file_path + " (pid " + to_text(awl_owner_pid) + ")"}
                else
                    give back {ok: no, acquired: no, stale: no, owner: awl_current.owner, error: "workbook lock " + awl_file_path + " is held by an unknown process"}
                end
            else
                if workbook_lock_stale(awl_file_path) is no then
                    give back {ok: no, acquired: no, stale: no, owner: nothing, error: "workbook lock " + awl_file_path + " exists but cannot be read safely"}
                end
                set awl_stale to yes
            end
        end
        set awl_guard_path to ""
        if awl_stale is yes then
            set awl_guard to acquire_lock_mutation_guard(awl_file_path)
            if awl_guard.ok is no then
                give back {ok: no, acquired: no, stale: awl_stale, owner: nothing, error: awl_guard.error}
            end
            set awl_guard_path to awl_guard.path
            set awl_reclaim_check to read_workbook_lock(awl_file_path)
            if awl_reclaim_check.ok is yes then
                if workbook_lock_owner_stale(awl_reclaim_check.owner, time.now().seconds) is no then
                    release_lock_mutation_guard(awl_guard_path)
                    give back {ok: no, acquired: no, stale: no, owner: awl_reclaim_check.owner, error: "workbook lock " + awl_file_path + " changed while reclaiming it"}
                end
            end
            set awl_reclaim_raw to read_text_limited_quiet(awl_file_path, MAX_LOCK_BYTES)
            if awl_reclaim_raw.ok is yes then
                if workbook_unlink_matching_text(awl_file_path, awl_reclaim_raw.text) is no then
                    release_lock_mutation_guard(awl_guard_path)
                    give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "workbook lock " + awl_file_path + " changed while reclaiming it"}
                end
            else if workbook_unlink_unreadable_stale(awl_file_path, MAX_LOCK_BYTES) is no then
                release_lock_mutation_guard(awl_guard_path)
                give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "workbook lock " + awl_file_path + " changed while reclaiming it"}
            end
            if files.exists(awl_file_path) is yes then
                release_lock_mutation_guard(awl_guard_path)
                give back {ok: no, acquired: no, stale: yes, owner: nothing, error: "workbook lock " + awl_file_path + " changed while reclaiming it"}
            end
        end
        set awl_payload to workbook_lock_payload(awl_pid, awl_session)
        set awl_raw to json.stringify(awl_payload)
        set awl_create to workbook_create_exclusive_anchored(awl_file_path, awl_raw + "\n")
        set awl_created to awl_create.ok
        if awl_created is not yes and awl_create.error is not "" then
            release_lock_mutation_guard(awl_guard_path)
            give back {ok: no, acquired: no, stale: awl_stale, owner: awl_payload, error: "cannot write lock " + awl_file_path + ": " + awl_create.error}
        end
        release_lock_mutation_guard(awl_guard_path)
        if awl_created is not yes then
            set awl_race_read to read_workbook_lock(awl_file_path)
            set awl_race_pid to nothing
            if awl_race_read.ok is yes then
                set awl_race_pid to number_or_nothing(awl_race_read.owner.pid)
            end
            if awl_race_pid is not nothing and awl_race_pid > 0 then
                give back {ok: no, acquired: no, stale: awl_stale, owner: awl_race_read.owner, error: "another spreadsheet command is already using " + awl_file_path + " (pid " + to_text(awl_race_pid) + ")"}
            end
            if awl_race_read.ok is yes then
                give back {ok: no, acquired: no, stale: awl_stale, owner: awl_race_read.owner, error: "workbook lock " + awl_file_path + " is held by an unknown process"}
            end
            give back {ok: no, acquired: no, stale: awl_stale, owner: nothing, error: "workbook lock " + awl_file_path + " is held by an unknown process"}
        end
        set awl_after to read_workbook_lock(awl_file_path)
        if awl_after.ok is no then
            give back {ok: no, acquired: no, stale: awl_stale, owner: awl_payload, error: "cannot verify lock " + awl_file_path + ": " + awl_after.error}
        end
        set awl_after_pid to number_or_nothing(awl_after.owner.pid)
        set awl_after_session to ""
        if awl_after.owner.session is not nothing then
            set awl_after_session to to_text(awl_after.owner.session)
        end
        if constant_time_text_equal(to_text(awl_after_session), to_text(awl_session)) and awl_after_pid is awl_pid then
            give back {ok: yes, acquired: yes, stale: awl_stale, owner: awl_after.owner, error: ""}
        end
        if awl_after_pid is not nothing and awl_after_pid > 0 then
            give back {ok: no, acquired: no, stale: awl_stale, owner: awl_after.owner, error: "another spreadsheet command is already using " + awl_file_path + " (pid " + to_text(awl_after_pid) + ")"}
        end
        give back {ok: no, acquired: no, stale: awl_stale, owner: awl_after.owner, error: "workbook lock " + awl_file_path + " is held by an unknown process"}
    end

    to workbook_lock_wait_retryable(wlw_error)
        if is_text(wlw_error) is no then
            give back no
        end
        if contains(wlw_error, "already using") then
            give back yes
        end
        if contains(wlw_error, "held by an unknown process") then
            give back yes
        end
        give back no
    end

    to bounded_lock_timeout(blt_timeout)
        // Timeout inputs are capped to MAX_LOCK_TIMEOUT, so accept any finite
        // numeric spelling instead of applying the cell safe-integer guard.
        set blt_wait to nothing
        if is_number(blt_timeout) then
            if is_finite_number(blt_timeout) then
                set blt_wait to blt_timeout
            end
        else if is_text(blt_timeout) then
            if trim(blt_timeout) is not "" then
                try
                    set blt_parsed to to_number(trim(blt_timeout))
                    if is_finite_number(blt_parsed) then
                        set blt_wait to blt_parsed
                    end
                catch blt_error
                    set blt_wait to nothing
                end
            end
        end
        if blt_wait is nothing then
            give back 0
        end
        if blt_wait <= 0 then
            give back 0
        end
        if blt_wait > MAX_LOCK_TIMEOUT then
            give back MAX_LOCK_TIMEOUT
        end
        give back blt_wait
    end

    to workbook_monotonic_seconds()
        // Prefer Linux's monotonic uptime clock so wall-clock rollback or NTP
        // jumps cannot shorten or extend the bounded lock wait. Fall back to
        // wall time only where /proc/uptime is unavailable.
        try
            set wms_raw to trim(files.read("/proc/uptime"))
            set wms_parts to text.split(wms_raw, " ")
            if length(wms_parts) > 0 then
                set wms_value to to_number(wms_parts[0])
                if is_finite_number(wms_value) is yes and wms_value >= 0 then
                    give back wms_value
                end
            end
        catch wms_error
            set wms_raw to ""
        end
        set wms_now to time.now()
        give back wms_now.seconds + wms_now.nanoseconds / 1000000000
    end

    to acquire_workbook_lock_wait(aww_file_path, aww_pid, aww_session, aww_timeout)
        set aww_wait to bounded_lock_timeout(aww_timeout)
        if aww_wait <= 0 then
            give back acquire_workbook_lock(aww_file_path, aww_pid, aww_session)
        end
        set aww_start to workbook_monotonic_seconds()
        set aww_result to acquire_workbook_lock(aww_file_path, aww_pid, aww_session)
        while aww_result.ok is no and workbook_lock_wait_retryable(aww_result.error) is yes and workbook_monotonic_seconds() - aww_start < aww_wait
            time.sleep(0.05)
            set aww_result to acquire_workbook_lock(aww_file_path, aww_pid, aww_session)
        end
        give back aww_result
    end

    to release_workbook_lock_token(rlt_file_path, rlt_pid, rlt_session)
        if workbook_blank(rlt_file_path) then
            give back {ok: no, error: "no lock path given"}
        end
        if rlt_session is nothing then
            give back {ok: no, error: "lock release requires a session token"}
        end
        if is_text(rlt_session) is no then
            give back {ok: no, error: "lock release requires a session token"}
        end
        if trim(rlt_session) is "" then
            give back {ok: no, error: "lock release requires a session token"}
        end
        if files.exists(rlt_file_path) is no then
            give back {ok: yes, error: ""}
        end
        if workbook_path_is_directory(rlt_file_path) is yes then
            give back {ok: no, error: "cannot remove lock " + rlt_file_path + ": path is a directory"}
        end
        if workbook_path_is_special(rlt_file_path) is yes then
            give back {ok: no, error: "cannot remove lock " + rlt_file_path + ": path is not a regular file"}
        end
        set rlt_current to read_workbook_lock(rlt_file_path)
        if rlt_current.ok is no then
            give back {ok: no, error: "cannot verify lock " + rlt_file_path + ": " + rlt_current.error}
        end
        set rlt_pid_number to number_or_nothing(rlt_pid)
        if rlt_pid_number is nothing then
            give back {ok: no, error: "no owner pid given for lock release"}
        end
        if rlt_pid_number <= 0 then
            give back {ok: no, error: "no owner pid given for lock release"}
        end
        set rlt_owner_pid to number_or_nothing(rlt_current.owner.pid)
        if rlt_owner_pid is nothing then
            give back {ok: no, error: "lock has no valid owner pid"}
        end
        if rlt_owner_pid <= 0 then
            give back {ok: no, error: "lock has no valid owner pid"}
        end
        if rlt_owner_pid is not rlt_pid_number then
            give back {ok: no, error: "lock is owned by pid " + to_text(rlt_owner_pid)}
        end
        if is_text(rlt_current.owner.session) is no then
            give back {ok: no, error: "lock has no session token"}
        end
        if trim(rlt_current.owner.session) is "" then
            give back {ok: no, error: "lock has no session token"}
        end
        if constant_time_text_equal(to_text(rlt_current.owner.session), to_text(rlt_session)) is no then
            give back {ok: no, error: "lock session does not match the current owner"}
        end
        set rlt_guard to acquire_lock_mutation_guard(rlt_file_path)
        if rlt_guard.ok is no then
            give back {ok: no, error: rlt_guard.error}
        end
        set rlt_guard_path to rlt_guard.path
        set rlt_recheck to read_workbook_lock(rlt_file_path)
        if rlt_recheck.ok is no then
            release_lock_mutation_guard(rlt_guard_path)
            give back {ok: no, error: "cannot verify lock " + rlt_file_path + ": " + rlt_recheck.error}
        end
        set rlt_recheck_pid to number_or_nothing(rlt_recheck.owner.pid)
        if rlt_recheck_pid is nothing then
            release_lock_mutation_guard(rlt_guard_path)
            give back {ok: no, error: "lock owner changed before release"}
        end
        if rlt_recheck_pid is not rlt_owner_pid then
            release_lock_mutation_guard(rlt_guard_path)
            give back {ok: no, error: "lock owner changed before release"}
        end
        if is_text(rlt_recheck.owner.session) is no then
            release_lock_mutation_guard(rlt_guard_path)
            give back {ok: no, error: "lock session changed before release"}
        end
        if constant_time_text_equal(to_text(rlt_recheck.owner.session), to_text(rlt_session)) is no then
            release_lock_mutation_guard(rlt_guard_path)
            give back {ok: no, error: "lock session changed before release"}
        end
        set rlt_expected_raw to read_text_limited_quiet(rlt_file_path, MAX_LOCK_BYTES)
        if rlt_expected_raw.ok is no then
            release_lock_mutation_guard(rlt_guard_path)
            give back {ok: no, error: "cannot remove lock " + rlt_file_path + ": lock changed during release"}
        end
        if workbook_unlink_matching_text(rlt_file_path, rlt_expected_raw.text) is no then
            release_lock_mutation_guard(rlt_guard_path)
            give back {ok: no, error: "cannot remove lock " + rlt_file_path + ": lock changed during release"}
        end
        release_lock_mutation_guard(rlt_guard_path)
        give back {ok: yes, error: ""}
    end

    to release_workbook_lock(rlk_file_path, rlk_pid)
        give back {ok: no, error: "lock release requires a session token"}
    end

    to save_workbook_locked(swl_sheet, swl_file_path, swl_options)
        set swl_option_error to option_record_error(swl_options)
        if swl_option_error is not "" then
            give back {ok: no, locked: no, path: "", backup: "", lock_path: "", owner: nothing, released: no, conflict: no, error: swl_option_error}
        end
        set swl_opts to swl_options
        if swl_opts is nothing then
            set swl_opts to {}
        end
        if workbook_blank(swl_file_path) then
            give back {ok: no, locked: no, path: "", backup: "", lock_path: "", owner: nothing, released: no, conflict: no, error: "no workbook path given"}
        end
        set swl_lock_path to default_workbook_lock_path(swl_file_path)
        set swl_pid to workbook_pid()
        set swl_session to workbook_csprng_token("lock")
        if swl_session is "" then
            give back {ok: no, locked: no, path: "", backup: "", lock_path: swl_lock_path, owner: nothing, released: no, conflict: no, error: "cannot save workbook: CSPRNG lock session token unavailable"}
        end
        set swl_timeout to bounded_lock_timeout(swl_opts.lock_timeout)
        set swl_acquired to acquire_workbook_lock_wait(swl_lock_path, swl_pid, swl_session, swl_timeout)
        if swl_acquired.ok is no then
            give back {ok: no, locked: no, path: "", backup: "", lock_path: swl_lock_path, owner: swl_acquired.owner, released: no, conflict: no, error: swl_acquired.error}
        end
        set swl_block_error to ""
        if swl_opts.expected_integrity is not nothing then
            if workbook_blank(to_text(swl_opts.expected_integrity)) is no then
                set swl_expected_text to trim(to_text(swl_opts.expected_integrity))
                set swl_expected_error to workbook_expected_integrity_error(swl_expected_text)
                if swl_expected_error is not "" then
                    set swl_block_error to "cannot save workbook: " + swl_expected_error
                else
                    set swl_current to workbook_read_integrity(swl_file_path)
                    if swl_current.ok is no then
                        set swl_block_error to "cannot save workbook: " + swl_current.error
                    else if constant_time_text_equal(swl_current.integrity, swl_expected_text) is no then
                        set swl_block_error to "cannot save workbook: the file changed since it was loaded"
                    end
                end
            end
        end
        if swl_block_error is not "" then
            set swl_block_release to release_workbook_lock_token(swl_lock_path, swl_pid, swl_session)
            give back {ok: no, locked: yes, path: "", backup: "", lock_path: swl_lock_path, owner: swl_acquired.owner, released: swl_block_release.ok, conflict: yes, error: swl_block_error}
        end
        set swl_saved to {ok: no, path: "", backup: "", error: ""}
        if swl_opts.backup is yes then
            set swl_saved to save_workbook_with_backup(swl_sheet, swl_file_path)
        else
            set swl_saved to save_workbook(swl_sheet, swl_file_path)
        end
        // Refresh the heartbeat after the potentially long write so observers
        // never mistake an active slow save for an abandoned lock.
        refresh_workbook_lock_heartbeat(swl_lock_path, swl_pid, swl_session)
        set swl_released_result to release_workbook_lock_token(swl_lock_path, swl_pid, swl_session)
        set swl_released to swl_released_result.ok
        if swl_saved.ok is no then
            give back {ok: no, locked: yes, path: "", backup: swl_saved.backup, lock_path: swl_lock_path, owner: swl_acquired.owner, released: swl_released, conflict: no, error: swl_saved.error}
        end
        if swl_released_result.ok is no then
            give back {ok: no, locked: yes, path: swl_file_path, backup: swl_saved.backup, lock_path: swl_lock_path, owner: swl_acquired.owner, released: no, conflict: no, error: swl_released_result.error}
        end
        give back {ok: yes, locked: yes, path: swl_file_path, backup: swl_saved.backup, lock_path: swl_lock_path, owner: swl_acquired.owner, released: yes, conflict: no, error: ""}
    end

    to quarantine_workbook_guarded(qwb_file_path)
        if workbook_blank(qwb_file_path) then
            give back ""
        end
        if workbook_path_is_directory(qwb_file_path) is yes then
            give back ""
        end
        if workbook_path_is_special(qwb_file_path) is yes then
            give back ""
        end
        if files.exists(qwb_file_path) is no then
            give back ""
        end
        set qwb_read to read_text_limited_quiet(qwb_file_path, MAX_WORKBOOK_BYTES)
        if qwb_read.ok is no then
            give back ""
        end
        // Reserve the destination with O_EXCL semantics and copy the bytes
        // into it instead of using rename-over-destination, which could
        // clobber a path created by another writer between existence check
        // and rename.
        set qwb_destination to workbook_exclusive_sibling(qwb_file_path, WORKBOOK_CORRUPT_SUFFIX, qwb_read.text)
        if qwb_destination is nothing then
            give back ""
        end
        set qwb_check to read_text_limited_quiet(qwb_destination, MAX_WORKBOOK_BYTES)
        if qwb_check.ok is no or constant_time_text_equal(qwb_check.text, qwb_read.text) is no then
            workbook_remove_quiet(qwb_destination)
            give back ""
        end
        if workbook_path_is_special(qwb_file_path) is yes then
            workbook_remove_quiet(qwb_destination)
            give back ""
        end
        set qwb_source_stat to workbook_lstat_safe(qwb_file_path)
        if workbook_stat_is_regular(qwb_source_stat) is no then
            workbook_remove_quiet(qwb_destination)
            give back ""
        end
        if is_finite_number(qwb_source_stat.size) is yes then
            if math.floor(qwb_source_stat.size) is not workbook_text_size(qwb_read.text) then
                workbook_remove_quiet(qwb_destination)
                give back ""
            end
        end
        // Re-read immediately before deletion, still under the lock guard, so a
        // concurrent writer that replaced the file cannot lose its data.
        set qwb_confirm to read_text_limited_quiet(qwb_file_path, MAX_WORKBOOK_BYTES)
        if qwb_confirm.ok is no then
            workbook_remove_quiet(qwb_destination)
            give back ""
        end
        if constant_time_text_equal(qwb_confirm.text, qwb_read.text) is no then
            workbook_remove_quiet(qwb_destination)
            give back ""
        end
        set qwb_confirm_stat to workbook_lstat_safe(qwb_file_path)
        if workbook_stat_is_regular(qwb_confirm_stat) is no then
            workbook_remove_quiet(qwb_destination)
            give back ""
        end
        if is_finite_number(qwb_confirm_stat.size) is yes then
            if math.floor(qwb_confirm_stat.size) is not workbook_text_size(qwb_read.text) then
                workbook_remove_quiet(qwb_destination)
                give back ""
            end
        end
        if workbook_unlink_matching_text(qwb_file_path, qwb_confirm.text) is no then
            workbook_remove_quiet(qwb_destination)
            give back ""
        end
        give back qwb_destination
    end

    to quarantine_workbook(qwb_file_path)
        if workbook_blank(qwb_file_path) then
            give back ""
        end
        if files.exists(qwb_file_path) is no then
            give back ""
        end
        if workbook_path_is_directory(qwb_file_path) is yes then
            give back ""
        end
        if workbook_path_is_special(qwb_file_path) is yes then
            give back ""
        end
        // Serialize quarantine with cooperative saves and other lock
        // mutations: hold the workbook lock and the lock mutation guard across
        // read/copy/delete so a concurrent valid save cannot be quarantined.
        set qwb_lock_path to default_workbook_lock_path(qwb_file_path)
        set qwb_pid to workbook_pid()
        set qwb_session to workbook_csprng_token("quarantine")
        if qwb_session is "" then
            give back ""
        end
        set qwb_lock to acquire_workbook_lock_wait(qwb_lock_path, qwb_pid, qwb_session, 0)
        if qwb_lock.ok is no then
            give back ""
        end
        set qwb_guard to acquire_lock_mutation_guard(qwb_lock_path)
        if qwb_guard.ok is no then
            release_workbook_lock_token(qwb_lock_path, qwb_pid, qwb_session)
            give back ""
        end
        set qwb_result to quarantine_workbook_guarded(qwb_file_path)
        release_lock_mutation_guard(qwb_guard.path)
        release_workbook_lock_token(qwb_lock_path, qwb_pid, qwb_session)
        give back qwb_result
    end

    to workbook_kind_recoverable(wkr_kind)
        if wkr_kind is "parse" or wkr_kind is "schema" or wkr_kind is "version" or wkr_kind is "integrity" or wkr_kind is "empty" then
            give back yes
        end
        give back no
    end

    to load_workbook_with_recovery(lwr_file_path)
        set lwr_primary to load_workbook(lwr_file_path)
        set lwr_backup_path to lwr_file_path + WORKBOOK_BACKUP_SUFFIX
        if lwr_primary.ok is yes then
            give back {ok: yes, sheet: lwr_primary.sheet, recovered: no, source: "primary", quarantine: "", backup: "", kind: "", integrity: lwr_primary.integrity, error: ""}
        end
        if lwr_primary.kind is "missing" then
            if files.exists(lwr_backup_path) is yes then
                set lwr_backup to load_workbook(lwr_backup_path)
                if lwr_backup.ok is yes then
                    set lwr_restored to save_workbook_locked(lwr_backup.sheet, lwr_file_path, {})
                    if lwr_restored.ok is yes then
                        give back {ok: yes, sheet: lwr_backup.sheet, recovered: yes, source: "backup", quarantine: "", backup: lwr_backup_path, kind: lwr_primary.kind, integrity: lwr_backup.integrity, error: lwr_primary.error}
                    end
                    give back {ok: no, sheet: nothing, recovered: no, source: "backup", quarantine: "", backup: lwr_backup_path, kind: lwr_primary.kind, error: "recovered a backup but cannot restore the workbook: " + lwr_restored.error}
                end
                give back {ok: no, sheet: nothing, recovered: no, source: "backup", quarantine: "", backup: lwr_backup_path, kind: lwr_primary.kind, error: lwr_primary.error + " (backup is not usable: " + lwr_backup.error + ")"}
            end
            give back {ok: no, sheet: nothing, recovered: no, source: "", quarantine: "", backup: lwr_backup_path, kind: lwr_primary.kind, error: lwr_primary.error}
        end
        if workbook_kind_recoverable(lwr_primary.kind) is no then
            give back {ok: no, sheet: nothing, recovered: no, source: "", quarantine: "", backup: lwr_backup_path, kind: lwr_primary.kind, error: lwr_primary.error}
        end
        set lwr_quarantine to quarantine_workbook(lwr_file_path)
        if lwr_quarantine is "" then
            give back {ok: no, sheet: nothing, recovered: no, source: "backup", quarantine: "", backup: lwr_backup_path, kind: lwr_primary.kind, error: lwr_primary.error + " (cannot quarantine the corrupt workbook; the primary workbook was left in place)"}
        end
        set lwr_backup to load_workbook(lwr_backup_path)
        if lwr_backup.ok is no then
            give back {ok: no, sheet: nothing, recovered: no, source: "backup", quarantine: lwr_quarantine, backup: lwr_backup_path, kind: lwr_primary.kind, error: lwr_primary.error + " (backup is not usable: " + lwr_backup.error + "; corrupt primary saved as " + lwr_quarantine + ")"}
        end
        set lwr_restored to save_workbook_locked(lwr_backup.sheet, lwr_file_path, {})
        if lwr_restored.ok is yes then
            give back {ok: yes, sheet: lwr_backup.sheet, recovered: yes, source: "backup", quarantine: lwr_quarantine, backup: lwr_backup_path, kind: lwr_primary.kind, integrity: lwr_backup.integrity, error: lwr_primary.error}
        end
        give back {ok: no, sheet: nothing, recovered: no, source: "backup", quarantine: lwr_quarantine, backup: lwr_backup_path, kind: lwr_primary.kind, error: "recovered a backup but cannot restore the workbook: " + lwr_restored.error + " (corrupt primary saved as " + lwr_quarantine + ")"}
    end

    to save_workbook_checked(swc_sheet, swc_file_path, swc_expected)
        if swc_expected is nothing then
            set swc_plain to save_workbook_locked(swc_sheet, swc_file_path, {})
            if swc_plain.ok is no then
                give back {ok: no, path: "", backup: "", conflict: no, error: swc_plain.error}
            end
            give back {ok: yes, path: swc_plain.path, backup: "", conflict: no, error: ""}
        end
        if workbook_blank(to_text(swc_expected)) then
            set swc_plain to save_workbook_locked(swc_sheet, swc_file_path, {})
            if swc_plain.ok is no then
                give back {ok: no, path: "", backup: "", conflict: no, error: swc_plain.error}
            end
            give back {ok: yes, path: swc_plain.path, backup: "", conflict: no, error: ""}
        end
        set swc_expected_text to trim(to_text(swc_expected))
        set swc_locked to save_workbook_locked(swc_sheet, swc_file_path, {expected_integrity: swc_expected_text})
        if swc_locked.ok is yes then
            give back {ok: yes, path: swc_locked.path, backup: "", conflict: no, error: ""}
        end
        if swc_locked.conflict is yes then
            give back {ok: no, path: "", backup: "", conflict: yes, error: swc_locked.error}
        end
        give back {ok: no, path: "", backup: "", conflict: no, error: swc_locked.error}
    end

    to load_csv_status_mode(lcsm_text_value, lcsm_delimiter, lcsm_allow_formulas)
        if workbook_text_too_large(lcsm_text_value, MAX_CSV_BYTES) then
            give back {ok: no, kind: "io", sheet: nothing, error: "cannot parse CSV: input is too large (limit " + to_text(MAX_CSV_BYTES) + " bytes)"}
        end
        set lcsm_loaded to load_csv_with_mode_status(lcsm_text_value, lcsm_delimiter, lcsm_allow_formulas)
        if lcsm_loaded.ok is no then
            give back {ok: no, kind: "parse", sheet: nothing, error: "cannot parse CSV: " + lcsm_loaded.error}
        end
        give back {ok: yes, kind: "", sheet: lcsm_loaded.sheet, error: ""}
    end

    to load_csv_status(lcs_text_value)
        give back load_csv_status_mode(lcs_text_value, CSV_DELIMITER, no)
    end

    to load_csv_status_with_delimiter(lcsd_text_value, lcsd_delimiter)
        give back load_csv_status_mode(lcsd_text_value, lcsd_delimiter, no)
    end

    to load_csv_status_safe(lcs_text_value)
        give back load_csv_status_mode(lcs_text_value, CSV_DELIMITER, no)
    end

    to load_csv_status_safe_with_delimiter(lcsd_text_value, lcsd_delimiter)
        give back load_csv_status_mode(lcsd_text_value, lcsd_delimiter, no)
    end

    to read_csv_status_mode(rcsm_file_path, rcsm_delimiter, rcsm_allow_formulas)
        if workbook_blank(rcsm_file_path) then
            give back {ok: no, kind: "missing", sheet: nothing, error: "no input path given"}
        end
        if files.exists(rcsm_file_path) is no then
            give back {ok: no, kind: "missing", sheet: nothing, error: "file not found: " + rcsm_file_path}
        end
        if workbook_path_is_directory(rcsm_file_path) is yes then
            give back {ok: no, kind: "io", sheet: nothing, error: "cannot read file: path is a directory"}
        end
        if workbook_path_is_special(rcsm_file_path) is yes then
            give back {ok: no, kind: "io", sheet: nothing, error: "cannot read file: path is not a regular file"}
        end
        set rcsm_read to workbook_read_bounded(rcsm_file_path, MAX_CSV_BYTES)
        if rcsm_read.ok is no then
            give back {ok: no, kind: "io", sheet: nothing, error: "cannot read file: " + rcsm_read.error}
        end
        give back load_csv_status_mode(rcsm_read.text, rcsm_delimiter, rcsm_allow_formulas)
    end

    to read_csv_status(rcs_file_path)
        give back read_csv_status_mode(rcs_file_path, CSV_DELIMITER, no)
    end

    to read_csv_status_with_delimiter(rcsd_file_path, rcsd_delimiter)
        give back read_csv_status_mode(rcsd_file_path, rcsd_delimiter, no)
    end

    to read_csv_status_safe(rcs_file_path)
        give back read_csv_status_mode(rcs_file_path, CSV_DELIMITER, no)
    end

    to read_csv_status_safe_with_delimiter(rcsd_file_path, rcsd_delimiter)
        give back read_csv_status_mode(rcsd_file_path, rcsd_delimiter, no)
    end

    to verify_workbook_file(vwf_file_path)
        set vwf_loaded to load_workbook(vwf_file_path)
        if vwf_loaded.ok is no then
            give back {ok: no, kind: vwf_loaded.kind, rows: 0, cols: 0, cells: 0, used_rows: 0, used_cols: 0, integrity: "", error: vwf_loaded.error}
        end
        set vwf_bounds to used_bounds(vwf_loaded.sheet)
        give back {ok: yes, kind: "", rows: vwf_loaded.sheet.rows, cols: vwf_loaded.sheet.cols, cells: length(workbook_sorted_cells(vwf_loaded.sheet)), used_rows: vwf_bounds.rows, used_cols: vwf_bounds.cols, integrity: vwf_loaded.integrity, error: ""}
    end

    to verify_csv_file(vcf_file_path)
        set vcf_loaded to read_csv_status(vcf_file_path)
        if vcf_loaded.ok is no then
            give back {ok: no, kind: vcf_loaded.kind, rows: 0, cols: 0, cells: 0, used_rows: 0, used_cols: 0, integrity: "", error: vcf_loaded.error}
        end
        set vcf_bounds to used_bounds(vcf_loaded.sheet)
        give back {ok: yes, kind: "", rows: vcf_loaded.sheet.rows, cols: vcf_loaded.sheet.cols, cells: length(workbook_sorted_cells(vcf_loaded.sheet)), used_rows: vcf_bounds.rows, used_cols: vcf_bounds.cols, integrity: "", error: ""}
    end

    to verify_csv_file_with_delimiter(vcfd_file_path, vcfd_delimiter)
        set vcfd_loaded to read_csv_status_with_delimiter(vcfd_file_path, vcfd_delimiter)
        if vcfd_loaded.ok is no then
            give back {ok: no, kind: vcfd_loaded.kind, rows: 0, cols: 0, cells: 0, used_rows: 0, used_cols: 0, integrity: "", error: vcfd_loaded.error}
        end
        set vcfd_bounds to used_bounds(vcfd_loaded.sheet)
        give back {ok: yes, kind: "", rows: vcfd_loaded.sheet.rows, cols: vcfd_loaded.sheet.cols, cells: length(workbook_sorted_cells(vcfd_loaded.sheet)), used_rows: vcfd_bounds.rows, used_cols: vcfd_bounds.cols, integrity: "", error: ""}
    end

    to write_csv_options_atomic(wca_sheet, wca_file_path, wca_options)
        if option_record_error(wca_options) is not "" then
            give back {ok: no, path: "", error: "cannot export " + to_text(wca_file_path) + ": options must be an object"}
        end
        set wca_opts to wca_options
        if wca_opts is nothing then
            set wca_opts to {}
        end
        set wca_exported to export_csv_status(wca_sheet, wca_opts)
        if wca_exported.ok is no then
            give back {ok: no, path: "", error: "cannot export " + wca_file_path + ": " + wca_exported.error}
        end
        set wca_written to write_text_atomic(wca_file_path, wca_exported.text)
        give back wca_written
    end

    to write_csv_atomic(wca_sheet, wca_file_path)
        give back write_csv_options_atomic(wca_sheet, wca_file_path, {})
    end

    to write_csv(v75_sheet, v75_path)
        set v75_written to write_csv_atomic(v75_sheet, v75_path)
        if v75_written.ok is no then
            give back nothing
        end
        give back v75_written.path
    end

    to read_csv(v77_path)
        set v77_status to read_csv_status(v77_path)
        if v77_status.ok is no then
            give back nothing
        end
        give back v77_status.sheet
    end

    // ---- TUI rendering and commands -------------------------------------
    to repeat_text(v78_value, v78_count)
        if is_text(v78_value) is no then
            give back ""
        end
        if is_finite_number(v78_count) is no then
            give back ""
        end
        if floor(v78_count) is not v78_count then
            give back ""
        end
        if v78_count < 0 then
            give back ""
        end
        if v78_count is 0 or v78_value is "" then
            give back ""
        end
        set v78_unit to length(bytes.from_text(v78_value))
        if v78_unit <= 0 then
            give back ""
        end
        if v78_count > floor(MAX_RENDER_BYTES / v78_unit) then
            give back ""
        end
        set v78_out to ""
        set v78_n to v78_count
        set v78_piece to v78_value
        // Exponentiation by squaring keeps construction linear-ish instead of
        // rebuilding the accumulator once per repetition.
        while v78_n > 0
            if v78_n % 2 is 1 then
                set v78_out to v78_out + v78_piece
            end
            set v78_n to math.floor(v78_n / 2)
            if v78_n > 0 then
                set v78_piece to v78_piece + v78_piece
            end
        end
        give back v78_out
    end

    to truncate_display(v79_value, v79_width)
        if is_finite_number(v79_width) is no then
            give back ""
        end
        if floor(v79_width) is not v79_width then
            give back ""
        end
        if v79_width <= 0 or v79_width > MAX_RENDER_BYTES then
            give back ""
        end
        set v79_text to to_text(v79_value)
        if length(v79_text) <= v79_width then
            give back v79_text
        end
        if v79_width <= 3 then
            give back text.slice(v79_text, 0, v79_width)
        end
        give back text.slice(v79_text, 0, v79_width - 3) + "..."
    end

    to sanitize_display_text(sdt_value)
        set sdt_text to to_text(sdt_value)
        set sdt_out to ""
        set sdt_i to 0
        while sdt_i < length(sdt_text)
            set sdt_ch to text.slice(sdt_text, sdt_i, 1)
            set sdt_code to csv_codepoint_first(sdt_ch)
            if sdt_code < 0 then
                set sdt_out to sdt_out + "\ufffd"
            else if csv_code_dangerous(sdt_code) is yes then
                set sdt_out to sdt_out + " "
            else
                set sdt_out to sdt_out + sdt_ch
            end
            set sdt_i to sdt_i + 1
        end
        give back sdt_out
    end

    to sanitize_terminal_output(sto_value)
        set sto_text to to_text(sto_value)
        set sto_out to ""
        set sto_i to 0
        while sto_i < length(sto_text)
            set sto_ch to text.slice(sto_text, sto_i, 1)
            if sto_ch is "\n" then
                set sto_out to sto_out + "\n"
            else
                set sto_code to csv_codepoint_first(sto_ch)
                if sto_code < 0 then
                    set sto_out to sto_out + "\ufffd"
                else if csv_code_dangerous(sto_code) is yes then
                    set sto_out to sto_out + " "
                else
                    set sto_out to sto_out + sto_ch
                end
            end
            set sto_i to sto_i + 1
        end
        give back sto_out
    end

    to display_cell(v80_value)
        set v80_out to format_value(v80_value)
        set v80_out to sanitize_display_text(v80_out)
        give back text.replace(v80_out, "|", "\u00a6")
    end

    to pad_display(v81_value, v81_width)
        if is_finite_number(v81_width) is no then
            give back ""
        end
        if floor(v81_width) is not v81_width then
            give back ""
        end
        if v81_width < 0 or v81_width > MAX_RENDER_BYTES then
            give back ""
        end
        set v81_shortened to truncate_display(v81_value, v81_width)
        if length(v81_shortened) < v81_width then
            set v81_shortened to v81_shortened + repeat_text(" ", v81_width - length(v81_shortened))
        end
        give back v81_shortened
    end

    to render_column_widths(v82_sheet, v82_start_row, v82_end_row, v82_start_col, v82_end_col, v82_max_width)
        set v82_width_map to collections.defaultdict(0)
        for each v82_col from v82_start_col to v82_end_col
            set v82_width_map to collections.put(v82_width_map, v82_col, length(column_label(v82_col)))
        end
        for each v82_cell in v82_sheet.cells
            if v82_cell.col >= v82_start_col and v82_cell.col <= v82_end_col and v82_cell.row >= v82_start_row and v82_cell.row <= v82_end_row then
                set v82_cell_width to length(display_cell(v82_cell.value))
                if v82_cell_width > collections.get(v82_width_map, v82_cell.col).value then
                    set v82_width_map to collections.put(v82_width_map, v82_cell.col, v82_cell_width)
                end
            end
        end
        set v82_widths to []
        for each v82_col from v82_start_col to v82_end_col
            set v82_width to collections.get(v82_width_map, v82_col).value
            if v82_width > v82_max_width then
                set v82_width to v82_max_width
            end
            if v82_width < 3 then
                set v82_width to 3
            end
            set v82_widths to push(v82_widths, v82_width)
        end
        give back v82_widths
    end

    to render_sheet(v83_sheet, v83_options)
        if option_record_error(v83_options) is not "" then
            give back ""
        end
        set v83_opts to v83_options
        if v83_opts is nothing then
            set v83_opts to {}
        end
        set v83_start_row to 0
        if v83_opts.start_row is not nothing then
            set v83_start_row to math.floor(coerce_number(v83_opts.start_row).value)
        end
        set v83_start_col to 0
        if v83_opts.start_col is not nothing then
            set v83_start_col to math.floor(coerce_number(v83_opts.start_col).value)
        end
        set v83_height to 10
        if v83_opts.height is not nothing then
            set v83_height to math.floor(coerce_number(v83_opts.height).value)
        end
        if v83_height < 1 then
            set v83_height to 1
        end
        set v83_width_count to 6
        if v83_opts.width is not nothing then
            set v83_width_count to math.floor(coerce_number(v83_opts.width).value)
        end
        if v83_width_count < 1 then
            set v83_width_count to 1
        end
        set v83_max_width to DEFAULT_MAX_WIDTH
        if v83_opts.max_width is not nothing then
            set v83_max_width to math.floor(coerce_number(v83_opts.max_width).value)
        end
        if v83_max_width < 3 then
            set v83_max_width to 3
        end
        if v83_max_width > MAX_RENDER_CELL_WIDTH then
            set v83_max_width to MAX_RENDER_CELL_WIDTH
        end
        if v83_height > MAX_SHEET_ROWS then
            set v83_height to MAX_SHEET_ROWS
        end
        if v83_width_count > MAX_SHEET_COLS then
            set v83_width_count to MAX_SHEET_COLS
        end
        if v83_width_count * v83_height > MAX_RENDER_CELLS then
            set v83_height to math.floor(MAX_RENDER_CELLS / v83_width_count)
            if v83_height < 1 then
                set v83_height to 1
            end
        end
        set v83_max_row_budget to math.floor(MAX_RENDER_BYTES / 2)
        set v83_row_budget to (v83_max_width * 4 + 3) * v83_width_count + 16
        if v83_row_budget > v83_max_row_budget then
            set v83_width_count to math.floor((v83_max_row_budget - 16) / (v83_max_width * 4 + 3))
            if v83_width_count < 1 then
                set v83_width_count to 1
            end
            set v83_row_budget to (v83_max_width * 4 + 3) * v83_width_count + 16
        end
        if v83_row_budget < 1 then
            set v83_row_budget to 1
        end
        if (v83_height + 1) * v83_row_budget > MAX_RENDER_BYTES then
            set v83_height to math.floor(MAX_RENDER_BYTES / v83_row_budget) - 1
            if v83_height < 1 then
                set v83_height to 1
            end
        end
        // The header line plus at least one data row must always fit within
        // MAX_RENDER_BYTES even when max_width and width are both large.
        if (v83_height + 1) * v83_row_budget > MAX_RENDER_BYTES then
            set v83_height to 1
            set v83_width_count to math.floor((v83_max_row_budget - 16) / (v83_max_width * 4 + 3))
            if v83_width_count < 1 then
                set v83_width_count to 1
            end
            set v83_row_budget to (v83_max_width * 4 + 3) * v83_width_count + 16
        end
        if v83_start_row < 0 then
            set v83_start_row to 0
        end
        if v83_start_col < 0 then
            set v83_start_col to 0
        end
        set v83_end_row to v83_start_row + v83_height - 1
        if v83_end_row >= v83_sheet.rows then
            set v83_end_row to v83_sheet.rows - 1
        end
        set v83_end_col to v83_start_col + v83_width_count - 1
        if v83_end_col >= v83_sheet.cols then
            set v83_end_col to v83_sheet.cols - 1
        end
        set v83_cursor_row to -1
        if v83_opts.cursor_row is not nothing then
            set v83_cursor_row to math.floor(coerce_number(v83_opts.cursor_row).value)
        end
        set v83_widths to render_column_widths(v83_sheet, v83_start_row, v83_end_row, v83_start_col, v83_end_col, v83_max_width)
        set v83_row_width to length(to_text(v83_end_row + 1))
        if v83_row_width < 1 then
            set v83_row_width to 1
        end
        set v83_header_cells to []
        for each v83_col from v83_start_col to v83_end_col
            set v83_header_cells to push(v83_header_cells, pad_display(column_label(v83_col), v83_widths[v83_col - v83_start_col]))
        end
        set v83_lines to []
        set v83_lines to push(v83_lines, " " + repeat_text(" ", v83_row_width) + " " + text.join(v83_header_cells, " | "))
        for each v83_row from v83_start_row to v83_end_row
            set v83_marker to " "
            if v83_row is v83_cursor_row then
                set v83_marker to ">"
            end
            set v83_row_label to to_text(v83_row + 1)
            if length(v83_row_label) < v83_row_width then
                set v83_row_label to repeat_text(" ", v83_row_width - length(v83_row_label)) + v83_row_label
            end
            set v83_cells to []
            for each v83_col from v83_start_col to v83_end_col
                set v83_cell to find_cell(v83_sheet, v83_row, v83_col)
                set v83_value to nothing
                if v83_cell is not nothing then
                    set v83_value to v83_cell.value
                end
                set v83_cells to push(v83_cells, pad_display(display_cell(v83_value), v83_widths[v83_col - v83_start_col]))
            end
            set v83_lines to push(v83_lines, v83_marker + v83_row_label + " " + text.join(v83_cells, " | "))
        end
        give back text.join(v83_lines, "\n")
    end

    to render(v84_sheet)
        give back render_sheet(v84_sheet, {})
    end

    to initial_state(v85_sheet)
        give back {sheet: v85_sheet, cursor_row: 0, cursor_col: 0, offset_row: 0, offset_col: 0, page_rows: 10, page_cols: 6, message: "", running: yes}
    end

    to keep_state_visible(v86_state)
        if v86_state.cursor_row < v86_state.offset_row then
            set v86_state.offset_row to v86_state.cursor_row
        end
        if v86_state.cursor_row >= v86_state.offset_row + v86_state.page_rows then
            set v86_state.offset_row to v86_state.cursor_row - v86_state.page_rows + 1
        end
        if v86_state.cursor_col < v86_state.offset_col then
            set v86_state.offset_col to v86_state.cursor_col
        end
        if v86_state.cursor_col >= v86_state.offset_col + v86_state.page_cols then
            set v86_state.offset_col to v86_state.cursor_col - v86_state.page_cols + 1
        end
        if v86_state.offset_row < 0 then
            set v86_state.offset_row to 0
        end
        if v86_state.offset_col < 0 then
            set v86_state.offset_col to 0
        end
        give back v86_state
    end

    to move_state(v87_state, v87_row_delta, v87_col_delta)
        set v87_state.cursor_row to v87_state.cursor_row + v87_row_delta
        set v87_state.cursor_col to v87_state.cursor_col + v87_col_delta
        if v87_state.cursor_row < 0 then
            set v87_state.cursor_row to 0
        end
        if v87_state.cursor_col < 0 then
            set v87_state.cursor_col to 0
        end
        if v87_state.cursor_row >= v87_state.sheet.rows then
            set v87_state.cursor_row to v87_state.sheet.rows - 1
        end
        if v87_state.cursor_col >= v87_state.sheet.cols then
            set v87_state.cursor_col to v87_state.sheet.cols - 1
        end
        give back keep_state_visible(v87_state)
    end

    to goto_state(v88_state, v88_ref)
        set v88_position to reference_position(v88_ref)
        if v88_position is nothing then
            set v88_label to ""
            if is_text(v88_ref) is yes then
                set v88_label to sanitize_display_text(v88_ref)
            else
                set v88_label to to_text(v88_ref)
            end
            set v88_state.message to "Invalid reference: " + v88_label
            give back v88_state
        end
        set v88_state.cursor_row to v88_position.row
        set v88_state.cursor_col to v88_position.col
        if v88_state.cursor_row >= v88_state.sheet.rows then
            set v88_state.cursor_row to v88_state.sheet.rows - 1
        end
        if v88_state.cursor_col >= v88_state.sheet.cols then
            set v88_state.cursor_col to v88_state.sheet.cols - 1
        end
        set v88_state.message to "Moved to " + normalize_reference(v88_ref)
        give back keep_state_visible(v88_state)
    end

    to set_state_cell(v89_state, v89_input)
        set v89_ref to position_to_ref(v89_state.cursor_row, v89_state.cursor_col)
        set v89_state.sheet to set_cell(v89_state.sheet, v89_ref, v89_input)
        set v89_state.message to "Set " + v89_ref
        give back v89_state
    end

    to clear_state_cell(v90_state)
        set v90_ref to position_to_ref(v90_state.cursor_row, v90_state.cursor_col)
        set v90_state.sheet to clear_cell(v90_state.sheet, v90_ref)
        set v90_state.message to "Cleared " + v90_ref
        give back v90_state
    end

    to parse_nonnegative_integer(pni_value)
        if is_text(pni_value) is no then
            give back nothing
        end
        if length(pni_value) is 0 then
            give back nothing
        end
        set pni_i to 0
        while pni_i < length(pni_value)
            if is_digit_char(text.slice(pni_value, pni_i, 1)) is no then
                give back nothing
            end
            set pni_i to pni_i + 1
        end
        set pni_number to number_or_nothing(pni_value)
        if pni_number is nothing then
            give back nothing
        end
        if math.floor(pni_number) is not pni_number or pni_number < 0 then
            give back nothing
        end
        give back pni_number
    end

    to words_of(v91_line)
        set v91_out to []
        if is_text(v91_line) is no then
            give back v91_out
        end
        set v91_text to text.replace(v91_line, "\t", " ")
        for each v91_word in text.split(trim(v91_text), " ")
            if v91_word is not "" then
                set v91_out to push(v91_out, v91_word)
            end
        end
        give back v91_out
    end

    to render_state(v92_state)
        set v92_body to render_sheet(v92_state.sheet, {start_row: v92_state.offset_row, start_col: v92_state.offset_col, height: v92_state.page_rows, width: v92_state.page_cols, cursor_row: v92_state.cursor_row, max_width: DEFAULT_MAX_WIDTH})
        set v92_position to position_to_ref(v92_state.cursor_row, v92_state.cursor_col)
        set v92_status to "Cell " + v92_position + "  " + v92_state.message
        give back v92_body + "\n" + sanitize_display_text(v92_status)
    end

    to apply_command(v93_state, v93_line)
        set v93_words to words_of(v93_line)
        if length(v93_words) is 0 then
            give back v93_state
        end
        set v93_command to lowercase(v93_words[0])
        if v93_command is "quit" or v93_command is "exit" or v93_command is "q" then
            set v93_state.running to no
            set v93_state.message to "Goodbye."
            give back v93_state
        end
        if v93_command is "help" or v93_command is "?" then
            set v93_state.message to "Commands: move up/down/left/right [n], goto A1, set <value>, clear, name <text>, load <file>, recover <file>, verify <file>, save <file> [backup] [expect <hash>] [timeout N], export <file> [formulas] [delimiter <char>], import <file> [delimiter <char>], render, quit"
            give back v93_state
        end
        if v93_command is "name" then
            if length(v93_words) < 2 then
                set v93_state.message to "name needs text."
                give back v93_state
            end
            set v93_new_name to text.join(skip(v93_words, 1), " ")
            set v93_name_error to workbook_sheet_name_error(v93_new_name)
            if v93_name_error is not "" then
                set v93_state.message to "Rename failed: " + v93_name_error
                give back v93_state
            end
            set v93_sheet to v93_state.sheet
            set v93_sheet.name to v93_new_name
            set v93_state.sheet to v93_sheet
            set v93_state.message to "Sheet renamed to " + v93_new_name
            give back v93_state
        end
        if v93_command is "up" or v93_command is "k" then
            give back move_state(v93_state, -1, 0)
        end
        if v93_command is "down" or v93_command is "j" then
            give back move_state(v93_state, 1, 0)
        end
        if v93_command is "left" or v93_command is "h" then
            give back move_state(v93_state, 0, -1)
        end
        if v93_command is "right" or v93_command is "l" then
            give back move_state(v93_state, 0, 1)
        end
        if v93_command is "move" then
            if length(v93_words) < 2 then
                set v93_state.message to "move needs a direction."
                give back v93_state
            end
            set v93_direction to lowercase(v93_words[1])
            set v93_amount to 1
            if length(v93_words) >= 3 then
                set v93_parsed_amount to parse_nonnegative_integer(v93_words[2])
                if v93_parsed_amount is nothing then
                    set v93_numeric_amount to number_or_nothing(v93_words[2])
                    if v93_numeric_amount is not nothing and v93_numeric_amount < 0 then
                        set v93_state.message to "move amount must not be negative."
                    else
                        set v93_state.message to "move amount must be a non-negative integer."
                    end
                    give back v93_state
                end
                set v93_amount to v93_parsed_amount
            end
            if v93_amount < 0 then
                set v93_state.message to "move amount must not be negative."
                give back v93_state
            end
            if v93_direction is "up" then
                give back move_state(v93_state, -v93_amount, 0)
            end
            if v93_direction is "down" then
                give back move_state(v93_state, v93_amount, 0)
            end
            if v93_direction is "left" then
                give back move_state(v93_state, 0, -v93_amount)
            end
            if v93_direction is "right" then
                give back move_state(v93_state, 0, v93_amount)
            end
            set v93_state.message to "Unknown direction: " + v93_direction
            give back v93_state
        end
        if v93_command is "goto" or v93_command is "go" then
            if length(v93_words) < 2 then
                set v93_state.message to "goto needs a cell reference."
                give back v93_state
            end
            give back goto_state(v93_state, v93_words[1])
        end
        if v93_command is "set" then
            if length(v93_words) < 2 then
                set v93_state.message to "set needs a value."
                give back v93_state
            end
            set v93_input to text.join(skip(v93_words, 1), " ")
            give back set_state_cell(v93_state, v93_input)
        end
        if v93_command is "clear" then
            give back clear_state_cell(v93_state)
        end
        if v93_command is "save" then
            if length(v93_words) < 2 then
                set v93_state.message to "save needs a file path."
                give back v93_state
            end
            set v93_backup to no
            set v93_expected to nothing
            set v93_save_timeout to 0
            set v93_save_index to 2
            while v93_save_index < length(v93_words)
                set v93_save_word to lowercase(v93_words[v93_save_index])
                if v93_save_word is "backup" or v93_save_word is "bak" then
                    set v93_backup to yes
                    set v93_save_index to v93_save_index + 1
                else if v93_save_word is "expect" then
                    if v93_save_index + 1 >= length(v93_words) then
                        set v93_state.message to "save expect needs a hash."
                        give back v93_state
                    end
                    set v93_expected to trim(v93_words[v93_save_index + 1])
                    if v93_expected is "" then
                        set v93_state.message to "save expect needs a hash."
                        give back v93_state
                    end
                    set v93_expected_error to workbook_expected_integrity_error(v93_expected)
                    if v93_expected_error is not "" then
                        set v93_state.message to "Save failed: " + v93_expected_error
                        give back v93_state
                    end
                    set v93_save_index to v93_save_index + 2
                else if v93_save_word is "timeout" then
                    if v93_save_index + 1 >= length(v93_words) then
                        set v93_state.message to "save timeout needs a number of seconds."
                        give back v93_state
                    end
                    set v93_save_timeout_number to parse_nonnegative_integer(v93_words[v93_save_index + 1])
                    if v93_save_timeout_number is nothing then
                        set v93_state.message to "save timeout must be a non-negative integer."
                        give back v93_state
                    end
                    if v93_save_timeout_number > MAX_LOCK_TIMEOUT then
                        set v93_state.message to "save timeout exceeds the maximum wait (" + to_text(MAX_LOCK_TIMEOUT) + " seconds)."
                        give back v93_state
                    end
                    set v93_save_timeout to v93_save_timeout_number
                    set v93_save_index to v93_save_index + 2
                else
                    set v93_state.message to "save option is unknown: " + v93_save_word
                    give back v93_state
                end
            end
            set v93_saved to save_workbook_locked(v93_state.sheet, v93_words[1], {backup: v93_backup, expected_integrity: v93_expected, lock_timeout: v93_save_timeout})
            if v93_saved.ok is no then
                set v93_state.message to "Save failed: " + v93_saved.error
                give back v93_state
            end
            set v93_state.message to "Saved " + v93_saved.path
            if v93_saved.backup is not "" then
                set v93_state.message to v93_state.message + " (backup " + v93_saved.backup + ")"
            end
            give back v93_state
        end
        if v93_command is "verify" then
            if length(v93_words) < 2 then
                set v93_state.message to "verify needs a file path."
                give back v93_state
            end
            set v93_verify_path to v93_words[1]
            set v93_verified to {ok: no, kind: "", rows: 0, cols: 0, cells: 0, used_rows: 0, used_cols: 0, integrity: "", error: ""}
            if text_ends_with(v93_verify_path, ".csv") then
                set v93_verified to verify_csv_file(v93_verify_path)
            else if text_ends_with(v93_verify_path, ".tsv") then
                set v93_verified to verify_csv_file_with_delimiter(v93_verify_path, "\t")
            else
                set v93_verified to verify_workbook_file(v93_verify_path)
            end
            if v93_verified.ok is no then
                set v93_state.message to "Verify failed: " + v93_verified.error
                give back v93_state
            end
            set v93_verify_message to "Verified " + v93_words[1] + " rows=" + to_text(v93_verified.rows) + " cols=" + to_text(v93_verified.cols) + " cells=" + to_text(v93_verified.cells) + " used=" + to_text(v93_verified.used_rows) + "x" + to_text(v93_verified.used_cols)
            if v93_verified.integrity is not "" then
                set v93_verify_message to v93_verify_message + " integrity=" + v93_verified.integrity
            end
            set v93_state.message to v93_verify_message
            give back v93_state
        end
        if v93_command is "load" or v93_command is "recover" then
            if length(v93_words) < 2 then
                set v93_state.message to v93_command + " needs a file path."
                give back v93_state
            end
            set v93_loaded to {ok: no, sheet: nothing, recovered: no, error: ""}
            if v93_command is "recover" then
                set v93_loaded to load_workbook_with_recovery(v93_words[1])
            else
                set v93_loaded to load_workbook(v93_words[1])
            end
            if v93_loaded.ok is no then
                set v93_state.message to "Load failed: " + v93_loaded.error
                give back v93_state
            end
            set v93_state.sheet to v93_loaded.sheet
            if v93_loaded.recovered is yes then
                set v93_state.message to "Recovered " + v93_words[1] + " from backup"
            else
                set v93_state.message to "Loaded " + v93_words[1]
            end
            give back move_state(v93_state, 0, 0)
        end
        if v93_command is "export" then
            if length(v93_words) < 2 then
                set v93_state.message to "export needs a file path."
                give back v93_state
            end
            set v93_export_formulas to no
            set v93_export_delimiter to nothing
            set v93_export_index to 2
            while v93_export_index < length(v93_words)
                set v93_export_word to lowercase(v93_words[v93_export_index])
                if v93_export_word is "formulas" then
                    set v93_export_formulas to yes
                    set v93_export_index to v93_export_index + 1
                else if v93_export_word is "delimiter" then
                    if v93_export_index + 1 >= length(v93_words) then
                        set v93_state.message to "export delimiter needs a character."
                        give back v93_state
                    end
                    set v93_export_delimiter to v93_words[v93_export_index + 1]
                    set v93_export_delimiter_error to csv_delimiter_error(v93_export_delimiter)
                    if v93_export_delimiter_error is not "" then
                        set v93_state.message to "Export failed: " + v93_export_delimiter_error
                        give back v93_state
                    end
                    set v93_export_index to v93_export_index + 2
                else
                    set v93_state.message to "export option is unknown: " + v93_export_word
                    give back v93_state
                end
            end
            set v93_exported to write_csv_options_atomic(v93_state.sheet, v93_words[1], {formulas: v93_export_formulas, delimiter: v93_export_delimiter})
            if v93_exported.ok is no then
                set v93_state.message to "Export failed: " + v93_exported.error
                give back v93_state
            end
            set v93_state.message to "Exported " + v93_exported.path
            give back v93_state
        end
        if v93_command is "import" then
            if length(v93_words) < 2 then
                set v93_state.message to "import needs a file path."
                give back v93_state
            end
            set v93_import_delimiter to nothing
            set v93_import_index to 2
            while v93_import_index < length(v93_words)
                set v93_import_word to lowercase(v93_words[v93_import_index])
                if v93_import_word is "delimiter" then
                    if v93_import_index + 1 >= length(v93_words) then
                        set v93_state.message to "import delimiter needs a character."
                        give back v93_state
                    end
                    set v93_import_delimiter to v93_words[v93_import_index + 1]
                    set v93_import_delimiter_error to csv_delimiter_error(v93_import_delimiter)
                    if v93_import_delimiter_error is not "" then
                        set v93_state.message to "Import failed: " + v93_import_delimiter_error
                        give back v93_state
                    end
                    set v93_import_index to v93_import_index + 2
                else
                    set v93_state.message to "import option is unknown: " + v93_import_word
                    give back v93_state
                end
            end
            set v93_imported to read_csv_status_with_delimiter(v93_words[1], v93_import_delimiter)
            if v93_imported.ok is no then
                set v93_state.message to "Import failed: " + v93_imported.error
                give back v93_state
            end
            set v93_state.sheet to v93_imported.sheet
            set v93_state.message to "Imported " + v93_words[1]
            give back keep_state_visible(v93_state)
        end
        if v93_command is "render" then
            set v93_render_ref to position_to_ref(v93_state.cursor_row, v93_state.cursor_col)
            set v93_state.message to "Rendered view at Cell " + v93_render_ref
            give back v93_state
        end
        set v93_state.message to "Unknown command: " + v93_command
        give back v93_state
    end

    // ---- CLI -------------------------------------------------------------
    to parse_assignment(v94_value)
        if is_text(v94_value) is no then
            give back {ok: no, ref: "", input: "", message: "Assignment needs REF=VALUE."}
        end
        set v94_equals to text.index_of(v94_value, "=")
        if v94_equals is nothing then
            give back {ok: no, ref: "", input: "", message: "Assignment needs REF=VALUE."}
        end
        set v94_ref to text.slice(v94_value, 0, v94_equals)
        if reference_position(v94_ref) is nothing then
            give back {ok: no, ref: "", input: "", message: "Invalid cell reference: " + v94_ref}
        end
        set v94_input to text.slice(v94_value, v94_equals + 1, length(v94_value) - v94_equals - 1)
        give back {ok: yes, ref: normalize_reference(v94_ref), input: v94_input, message: ""}
    end

    to parse_positive_integer(v95_value, v95_fallback)
        set v95_number to number_or_nothing(v95_value)
        if v95_number is nothing then
            give back v95_fallback
        end
        set v95_whole to math.floor(v95_number)
        if v95_whole < 1 then
            give back v95_fallback
        end
        give back v95_whole
    end

    to parse_strict_positive_integer(psi_value)
        if is_text(psi_value) is no then
            give back nothing
        end
        if length(psi_value) is 0 then
            give back nothing
        end
        set psi_i to 0
        while psi_i < length(psi_value)
            if is_digit_char(text.slice(psi_value, psi_i, 1)) is no then
                give back nothing
            end
            set psi_i to psi_i + 1
        end
        set psi_number to number_or_nothing(psi_value)
        if psi_number is nothing then
            give back nothing
        end
        if math.floor(psi_number) is not psi_number or psi_number < 1 then
            give back nothing
        end
        give back psi_number
    end

    to canonical_path_best_effort(cpb_path)
        try
            set cpb_files to files.realpath(cpb_path)
            if is_text(cpb_files) and trim(cpb_files) is not "" then
                give back cpb_files
            end
        catch error of Error cpb_file_error
            set cpb_files to nothing
        end
        try
            set cpb_paths to path.realpath(cpb_path)
            if is_text(cpb_paths) and trim(cpb_paths) is not "" then
                give back cpb_paths
            end
        catch error of Error cpb_path_error
            set cpb_paths to nothing
        end
        try
            give back to_text(path.resolve(cpb_path))
        catch error of Error cpb_resolve_error
            give back to_text(path.normalize(cpb_path))
        end
    end

    to same_path(spa_left, spa_right)
        if is_text(spa_left) is no or is_text(spa_right) is no then
            give back no
        end
        if workbook_blank(spa_left) is yes or workbook_blank(spa_right) is yes then
            give back no
        end
        if contains(spa_left, "\u0000") or contains(spa_right, "\u0000") then
            give back no
        end
        set spa_a to canonical_path_best_effort(spa_left)
        set spa_b to canonical_path_best_effort(spa_right)
        if starts_with(spa_a, "//") and starts_with(spa_a, "///") is no then
            set spa_a to "/" + text.slice(spa_a, 1, length(spa_a) - 1)
        end
        if starts_with(spa_b, "//") and starts_with(spa_b, "///") is no then
            set spa_b to "/" + text.slice(spa_b, 1, length(spa_b) - 1)
        end
        if length(spa_a) > 1 and ends_with(spa_a, "/") then
            set spa_a to text.slice(spa_a, 0, length(spa_a) - 1)
        end
        if length(spa_b) > 1 and ends_with(spa_b, "/") then
            set spa_b to text.slice(spa_b, 0, length(spa_b) - 1)
        end
        give back spa_a is spa_b
    end

    to parse_arguments(v96_arguments)
        set v96_options to {path: nothing, export_path: nothing, load_path: nothing, save_path: nothing, backup: no, recover: no, version: no, interactive: no, help: no, verify: no, expect_integrity: nothing, export_formulas: no, sheet_name: nothing, lock_timeout: 0, delimiter: nothing, width: 6, height: 10, sets: [], error: nothing}
        set v96_i to 0
        set v96_end_options to no
        while v96_i < length(v96_arguments)
            set v96_argument to v96_arguments[v96_i]
            if v96_end_options is yes then
                if v96_options.path is nothing then
                    set v96_options.path to v96_argument
                    set v96_i to v96_i + 1
                else
                    set v96_options.error to "Unexpected argument: " + v96_argument
                    give back v96_options
                end
            else if v96_argument is "--" then
                set v96_end_options to yes
                set v96_i to v96_i + 1
            else if v96_argument is "--help" or v96_argument is "-h" then
                set v96_options.help to yes
                set v96_i to v96_i + 1
            else if v96_argument is "--interactive" or v96_argument is "-i" then
                set v96_options.interactive to yes
                set v96_i to v96_i + 1
            else if v96_argument is "--verify" then
                set v96_options.verify to yes
                set v96_i to v96_i + 1
            else if v96_argument is "--export" then
                if v96_i + 1 >= length(v96_arguments) then
                    set v96_options.error to "--export needs a file path."
                    give back v96_options
                end
                if trim(v96_arguments[v96_i + 1]) is "" then
                    set v96_options.error to "--export path must not be blank."
                    give back v96_options
                end
                set v96_options.export_path to v96_arguments[v96_i + 1]
                set v96_i to v96_i + 2
            else if text.starts_with(v96_argument, "--export=") then
                set v96_export_text to text.slice(v96_argument, 9, length(v96_argument) - 9)
                if trim(v96_export_text) is "" then
                    set v96_options.error to "--export path must not be blank."
                    give back v96_options
                end
                set v96_options.export_path to v96_export_text
                set v96_i to v96_i + 1
            else if v96_argument is "--export-formulas" then
                set v96_options.export_formulas to yes
                set v96_i to v96_i + 1
            else if v96_argument is "--sheet-name" then
                if v96_i + 1 >= length(v96_arguments) then
                    set v96_options.error to "--sheet-name needs text."
                    give back v96_options
                end
                set v96_name_error to workbook_sheet_name_error(v96_arguments[v96_i + 1])
                if v96_name_error is not "" then
                    set v96_options.error to "--sheet-name is invalid: " + v96_name_error
                    give back v96_options
                end
                set v96_options.sheet_name to v96_arguments[v96_i + 1]
                set v96_i to v96_i + 2
            else if text.starts_with(v96_argument, "--sheet-name=") then
                set v96_name_text to text.slice(v96_argument, 13, length(v96_argument) - 13)
                set v96_name_error to workbook_sheet_name_error(v96_name_text)
                if v96_name_error is not "" then
                    set v96_options.error to "--sheet-name is invalid: " + v96_name_error
                    give back v96_options
                end
                set v96_options.sheet_name to v96_name_text
                set v96_i to v96_i + 1
            else if v96_argument is "--width" then
                if v96_i + 1 >= length(v96_arguments) then
                    set v96_options.error to "--width needs a number."
                    give back v96_options
                end
                set v96_width to parse_strict_positive_integer(v96_arguments[v96_i + 1])
                if v96_width is nothing then
                    set v96_options.error to "--width must be a positive integer."
                    give back v96_options
                end
                if v96_width > MAX_SHEET_COLS then
                    set v96_options.error to "--width exceeds the maximum sheet width (" + to_text(MAX_SHEET_COLS) + ")."
                    give back v96_options
                end
                set v96_options.width to v96_width
                set v96_i to v96_i + 2
            else if text.starts_with(v96_argument, "--width=") then
                set v96_width to parse_strict_positive_integer(text.slice(v96_argument, 8, length(v96_argument) - 8))
                if v96_width is nothing then
                    set v96_options.error to "--width must be a positive integer."
                    give back v96_options
                end
                if v96_width > MAX_SHEET_COLS then
                    set v96_options.error to "--width exceeds the maximum sheet width (" + to_text(MAX_SHEET_COLS) + ")."
                    give back v96_options
                end
                set v96_options.width to v96_width
                set v96_i to v96_i + 1
            else if v96_argument is "--height" then
                if v96_i + 1 >= length(v96_arguments) then
                    set v96_options.error to "--height needs a number."
                    give back v96_options
                end
                set v96_height to parse_strict_positive_integer(v96_arguments[v96_i + 1])
                if v96_height is nothing then
                    set v96_options.error to "--height must be a positive integer."
                    give back v96_options
                end
                if v96_height > MAX_SHEET_ROWS then
                    set v96_options.error to "--height exceeds the maximum sheet height (" + to_text(MAX_SHEET_ROWS) + ")."
                    give back v96_options
                end
                set v96_options.height to v96_height
                set v96_i to v96_i + 2
            else if text.starts_with(v96_argument, "--height=") then
                set v96_height to parse_strict_positive_integer(text.slice(v96_argument, 9, length(v96_argument) - 9))
                if v96_height is nothing then
                    set v96_options.error to "--height must be a positive integer."
                    give back v96_options
                end
                if v96_height > MAX_SHEET_ROWS then
                    set v96_options.error to "--height exceeds the maximum sheet height (" + to_text(MAX_SHEET_ROWS) + ")."
                    give back v96_options
                end
                set v96_options.height to v96_height
                set v96_i to v96_i + 1
            else if v96_argument is "--load" then
                if v96_i + 1 >= length(v96_arguments) then
                    set v96_options.error to "--load needs a file path."
                    give back v96_options
                end
                if trim(v96_arguments[v96_i + 1]) is "" then
                    set v96_options.error to "--load path must not be blank."
                    give back v96_options
                end
                set v96_options.load_path to v96_arguments[v96_i + 1]
                set v96_i to v96_i + 2
            else if text.starts_with(v96_argument, "--load=") then
                set v96_load_text to text.slice(v96_argument, 7, length(v96_argument) - 7)
                if trim(v96_load_text) is "" then
                    set v96_options.error to "--load path must not be blank."
                    give back v96_options
                end
                set v96_options.load_path to v96_load_text
                set v96_i to v96_i + 1
            else if v96_argument is "--save" then
                if v96_i + 1 >= length(v96_arguments) then
                    set v96_options.error to "--save needs a file path."
                    give back v96_options
                end
                if trim(v96_arguments[v96_i + 1]) is "" then
                    set v96_options.error to "--save path must not be blank."
                    give back v96_options
                end
                set v96_options.save_path to v96_arguments[v96_i + 1]
                set v96_i to v96_i + 2
            else if text.starts_with(v96_argument, "--save=") then
                set v96_save_text to text.slice(v96_argument, 7, length(v96_argument) - 7)
                if trim(v96_save_text) is "" then
                    set v96_options.error to "--save path must not be blank."
                    give back v96_options
                end
                set v96_options.save_path to v96_save_text
                set v96_i to v96_i + 1
            else if v96_argument is "--expect-integrity" then
                if v96_i + 1 >= length(v96_arguments) then
                    set v96_options.error to "--expect-integrity needs a hash."
                    give back v96_options
                end
                if trim(v96_arguments[v96_i + 1]) is "" then
                    set v96_options.error to "--expect-integrity needs a hash."
                    give back v96_options
                end
                set v96_options.expect_integrity to v96_arguments[v96_i + 1]
                set v96_i to v96_i + 2
            else if text.starts_with(v96_argument, "--expect-integrity=") then
                set v96_expected_text to text.slice(v96_argument, 19, length(v96_argument) - 19)
                if trim(v96_expected_text) is "" then
                    set v96_options.error to "--expect-integrity needs a hash."
                    give back v96_options
                end
                set v96_options.expect_integrity to v96_expected_text
                set v96_i to v96_i + 1
            else if v96_argument is "--delimiter" then
                if v96_i + 1 >= length(v96_arguments) then
                    set v96_options.error to "--delimiter needs a character."
                    give back v96_options
                end
                set v96_delimiter_error to csv_delimiter_error(v96_arguments[v96_i + 1])
                if v96_delimiter_error is not "" then
                    set v96_options.error to "--delimiter is invalid: " + v96_delimiter_error
                    give back v96_options
                end
                set v96_options.delimiter to v96_arguments[v96_i + 1]
                set v96_i to v96_i + 2
            else if text.starts_with(v96_argument, "--delimiter=") then
                set v96_delimiter_text to text.slice(v96_argument, 12, length(v96_argument) - 12)
                set v96_delimiter_error to csv_delimiter_error(v96_delimiter_text)
                if v96_delimiter_error is not "" then
                    set v96_options.error to "--delimiter is invalid: " + v96_delimiter_error
                    give back v96_options
                end
                set v96_options.delimiter to v96_delimiter_text
                set v96_i to v96_i + 1
            else if v96_argument is "--lock-timeout" then
                if v96_i + 1 >= length(v96_arguments) then
                    set v96_options.error to "--lock-timeout needs a number of seconds."
                    give back v96_options
                end
                set v96_timeout to parse_nonnegative_integer(v96_arguments[v96_i + 1])
                if v96_timeout is nothing then
                    set v96_options.error to "--lock-timeout must be a non-negative integer."
                    give back v96_options
                end
                if v96_timeout > MAX_LOCK_TIMEOUT then
                    set v96_options.error to "--lock-timeout exceeds the maximum wait (" + to_text(MAX_LOCK_TIMEOUT) + " seconds)."
                    give back v96_options
                end
                set v96_options.lock_timeout to v96_timeout
                set v96_i to v96_i + 2
            else if text.starts_with(v96_argument, "--lock-timeout=") then
                set v96_timeout to parse_nonnegative_integer(text.slice(v96_argument, 15, length(v96_argument) - 15))
                if v96_timeout is nothing then
                    set v96_options.error to "--lock-timeout must be a non-negative integer."
                    give back v96_options
                end
                if v96_timeout > MAX_LOCK_TIMEOUT then
                    set v96_options.error to "--lock-timeout exceeds the maximum wait (" + to_text(MAX_LOCK_TIMEOUT) + " seconds)."
                    give back v96_options
                end
                set v96_options.lock_timeout to v96_timeout
                set v96_i to v96_i + 1
            else if v96_argument is "--backup" then
                set v96_options.backup to yes
                set v96_i to v96_i + 1
            else if v96_argument is "--recover" then
                set v96_options.recover to yes
                set v96_i to v96_i + 1
            else if v96_argument is "--version" or v96_argument is "-V" then
                set v96_options.version to yes
                set v96_i to v96_i + 1
            else if v96_argument is "--set" then
                if v96_i + 1 >= length(v96_arguments) then
                    set v96_options.error to "--set needs REF=VALUE."
                    give back v96_options
                end
                set v96_parsed to parse_assignment(v96_arguments[v96_i + 1])
                if v96_parsed.ok is no then
                    set v96_options.error to v96_parsed.message
                    give back v96_options
                end
                set v96_options.sets to push(v96_options.sets, {ref: v96_parsed.ref, input: v96_parsed.input})
                set v96_i to v96_i + 2
            else if text.starts_with(v96_argument, "--set=") then
                set v96_parsed to parse_assignment(text.slice(v96_argument, 6, length(v96_argument) - 6))
                if v96_parsed.ok is no then
                    set v96_options.error to v96_parsed.message
                    give back v96_options
                end
                set v96_options.sets to push(v96_options.sets, {ref: v96_parsed.ref, input: v96_parsed.input})
                set v96_i to v96_i + 1
            else if text.starts_with(v96_argument, "-") then
                set v96_options.error to "Unknown option: " + v96_argument
                give back v96_options
            else if v96_options.path is nothing then
                set v96_options.path to v96_argument
                set v96_i to v96_i + 1
            else
                set v96_options.error to "Unexpected argument: " + v96_argument
                give back v96_options
            end
        end
        if v96_options.path is not nothing then
            if trim(v96_options.path) is "" then
                set v96_options.error to "CSV path must not be blank."
                give back v96_options
            end
        end
        if v96_options.path is not nothing and v96_options.load_path is not nothing then
            set v96_options.error to "Cannot combine a CSV path with --load."
            give back v96_options
        end
        if v96_options.verify is yes then
            if v96_options.save_path is not nothing then
                set v96_options.error to "Cannot combine --verify with --save."
                give back v96_options
            end
            if v96_options.export_path is not nothing then
                set v96_options.error to "Cannot combine --verify with --export."
                give back v96_options
            end
            if v96_options.backup is yes then
                set v96_options.error to "Cannot combine --verify with --backup."
                give back v96_options
            end
            if v96_options.expect_integrity is not nothing then
                set v96_options.error to "Cannot combine --verify with --expect-integrity."
                give back v96_options
            end
            if v96_options.lock_timeout > 0 then
                set v96_options.error to "Cannot combine --verify with --lock-timeout."
                give back v96_options
            end
            if v96_options.interactive is yes then
                set v96_options.error to "Cannot combine --verify with --interactive."
                give back v96_options
            end
            if v96_options.sheet_name is not nothing then
                set v96_options.error to "Cannot combine --verify with --sheet-name."
                give back v96_options
            end
            if length(v96_options.sets) > 0 then
                set v96_options.error to "Cannot combine --verify with --set."
                give back v96_options
            end
            if v96_options.recover is yes then
                set v96_options.error to "Cannot combine --verify with --recover."
                give back v96_options
            end
        end
        if v96_options.recover is yes and v96_options.load_path is nothing then
            set v96_options.error to "--recover requires --load."
            give back v96_options
        end
        if v96_options.backup is yes and v96_options.save_path is nothing then
            set v96_options.error to "--backup requires --save."
            give back v96_options
        end
        if v96_options.expect_integrity is not nothing and v96_options.save_path is nothing then
            set v96_options.error to "--expect-integrity requires --save."
            give back v96_options
        end
        if v96_options.export_formulas is yes and v96_options.export_path is nothing then
            set v96_options.error to "--export-formulas requires --export."
            give back v96_options
        end
        if v96_options.lock_timeout > 0 and v96_options.save_path is nothing then
            set v96_options.error to "--lock-timeout requires --save."
            give back v96_options
        end
        if v96_options.delimiter is not nothing then
            if v96_options.path is nothing and v96_options.export_path is nothing then
                set v96_options.error to "--delimiter requires a CSV path or --export."
                give back v96_options
            end
        end
        if v96_options.verify is yes and v96_options.path is nothing and v96_options.load_path is nothing then
            set v96_options.error to "--verify requires a CSV path or --load file."
            give back v96_options
        end
        set v96_input_path to v96_options.path
        if v96_options.load_path is not nothing then
            set v96_input_path to v96_options.load_path
        end
        if v96_input_path is not nothing and v96_options.save_path is not nothing then
            if same_path(v96_input_path, v96_options.save_path) then
                set v96_options.error to "Save path must differ from input path."
                give back v96_options
            end
        end
        if v96_input_path is not nothing and v96_options.export_path is not nothing then
            if same_path(v96_input_path, v96_options.export_path) then
                set v96_options.error to "Export path must differ from input path."
                give back v96_options
            end
        end
        if v96_options.save_path is not nothing and v96_options.export_path is not nothing then
            if same_path(v96_options.save_path, v96_options.export_path) then
                set v96_options.error to "Save and export paths must differ."
                give back v96_options
            end
        end
        give back v96_options
    end

    to usage()
        set v97_lines to [
            "Usage: rb run src/spreadsheet.rb [file.csv] [options]",
            "  --interactive, -i   open the line-oriented TUI",
            "  --set REF=VALUE     set a cell before rendering or exporting",
            "  --export FILE       write the sheet to a CSV file",
            "  --export-formulas   export formula text instead of computed values",
            "  --delimiter CHAR    CSV delimiter for import/export (default comma)",
            "  --sheet-name NAME   set the worksheet name before saving or rendering",
            "  --load FILE         load a native workbook file",
            "  --save FILE         save a native workbook file atomically",
            "  --backup            keep the previous workbook file when saving",
            "  --lock-timeout N    wait up to N seconds for a live save lock (default 0)",
            "  --recover           recover a workbook from its backup if needed",
            "  --expect-integrity H  refuse to save unless the workbook hash still matches H",
            "  --verify            validate the input and print a summary without writing",
            "  --width N           number of columns to render (default 6)",
            "  --height N          number of rows to render (default 10)",
            "  --                  treat all remaining arguments as paths",
            "  --version, -V       show the spreadsheet version",
            "  --help, -h          show this help",
            "",
            "Formula examples: =A1+B1, =SUM(A1:A10), =IF(A1>0,1,0), =AVERAGE(B1:B4)",
            "TUI commands: move up/down/left/right [n], goto A1, set <value>, clear, name <text>, load <file>, recover <file>, verify <file>, save <file> [backup] [expect <hash>] [timeout N], export <file> [formulas] [delimiter <char>], import <file> [delimiter <char>], render, quit"
        ]
        give back text.join(v97_lines, "\n")
    end

    to run_tui(v98_sheet)
        set v98_state to initial_state(v98_sheet)
        while v98_state.running is yes
            say sanitize_terminal_output(render_state(v98_state))
            print "> "
            set v98_line to ""
            set v98_eof to no
            try
                set v98_line to input()
            catch v98_error
                set v98_eof to yes
            end
            // EOF (including non-interactive stdin) yields an empty line and
            // must not spin forever re-rendering the sheet.
            set v98_exit to v98_eof
            if v98_line is nothing then
                set v98_exit to yes
            else if is_text(v98_line) is no then
                set v98_exit to yes
            else if trim(v98_line) is "" then
                set v98_exit to yes
            end
            if v98_exit is yes then
                set v98_state.running to no
                set v98_state.message to "Goodbye."
            else
                try
                    set v98_state to apply_command(v98_state, v98_line)
                catch error of Error v98_problem
                    set v98_state.message to "Command failed: " + to_text(v98_problem.message)
                end
            end
        end
        say "Goodbye."
    end

    to strip_script_argument(ssa_arguments)
        if is_list(ssa_arguments) is no then
            give back ssa_arguments
        end
        if length(ssa_arguments) is 0 then
            give back ssa_arguments
        end
        set ssa_first to ssa_arguments[0]
        if is_text(ssa_first) is no then
            give back ssa_arguments
        end
        if ssa_first is "spreadsheet.rb" or ssa_first is "spreadsheet.rbl" or ssa_first is "main.rb" then
            give back drop_first(ssa_arguments)
        end
        if ends_with(ssa_first, "/spreadsheet.rb") or ends_with(ssa_first, "/spreadsheet.rbl") then
            give back drop_first(ssa_arguments)
        end
        if ends_with(ssa_first, "/main.rb") then
            give back drop_first(ssa_arguments)
        end
        give back ssa_arguments
    end

    to main(v99_arguments)
        set v99_clean_arguments to strip_script_argument(v99_arguments)
        set v99_options to parse_arguments(v99_clean_arguments)
        if v99_options.error is not nothing then
            console.error(sanitize_terminal_output("Error: " + v99_options.error))
            console.error(sanitize_terminal_output(usage()))
            give back {ok: no, error: v99_options.error}
        end
        if v99_options.version is yes then
            say sanitize_terminal_output("spreadsheet " + SPREADSHEET_VERSION)
            give back {ok: yes, error: ""}
        end
        if v99_options.help is yes then
            say sanitize_terminal_output(usage())
            give back {ok: yes, error: ""}
        end
        if v99_options.verify is yes then
            set v99_verified to {ok: no, rows: 0, cols: 0, cells: 0, used_rows: 0, used_cols: 0, integrity: "", error: ""}
            set v99_verify_path to v99_options.path
            if v99_options.load_path is not nothing then
                set v99_verify_path to v99_options.load_path
                set v99_verified to verify_workbook_file(v99_options.load_path)
            else if v99_options.path is not nothing then
                set v99_verified to verify_csv_file_with_delimiter(v99_options.path, v99_options.delimiter)
            end
            if v99_verified.ok is no then
                console.error(sanitize_terminal_output("Error: " + v99_verified.error))
                give back {ok: no, error: v99_verified.error}
            end
            set v99_summary to "OK " + v99_verify_path + " rows=" + to_text(v99_verified.rows) + " cols=" + to_text(v99_verified.cols) + " cells=" + to_text(v99_verified.cells) + " used=" + to_text(v99_verified.used_rows) + "x" + to_text(v99_verified.used_cols)
            if v99_verified.integrity is not "" then
                set v99_summary to v99_summary + " integrity=" + v99_verified.integrity
            end
            say sanitize_terminal_output(v99_summary)
            give back {ok: yes, error: ""}
        end
        if v99_options.path is nothing and v99_options.load_path is nothing and v99_options.save_path is nothing and v99_options.interactive is no and v99_options.export_path is nothing and v99_options.sheet_name is nothing and length(v99_options.sets) is 0 then
            say sanitize_terminal_output(usage())
            give back {ok: yes, error: ""}
        end
        set v99_sheet to empty_sheet()
        if v99_options.load_path is not nothing then
            set v99_loaded to {ok: no, sheet: nothing, recovered: no, error: ""}
            if v99_options.recover is yes then
                set v99_loaded to load_workbook_with_recovery(v99_options.load_path)
            else
                set v99_loaded to load_workbook(v99_options.load_path)
            end
            if v99_loaded.ok is no then
                console.error(sanitize_terminal_output("Error: " + v99_loaded.error))
                if v99_loaded.quarantine is not nothing and v99_loaded.quarantine is not "" then
                    console.error(sanitize_terminal_output("Quarantined " + v99_loaded.quarantine))
                end
                give back {ok: no, error: v99_loaded.error}
            end
            set v99_sheet to v99_loaded.sheet
            if v99_loaded.recovered is yes then
                say sanitize_terminal_output("Recovered " + v99_options.load_path + " from backup")
            end
            if v99_loaded.quarantine is not nothing and v99_loaded.quarantine is not "" then
                say sanitize_terminal_output("Quarantined " + v99_loaded.quarantine)
            end
        else if v99_options.path is not nothing then
            set v99_csv to read_csv_status_with_delimiter(v99_options.path, v99_options.delimiter)
            if v99_csv.ok is no then
                console.error(sanitize_terminal_output("Error: " + v99_csv.error))
                give back {ok: no, error: v99_csv.error}
            end
            set v99_sheet to v99_csv.sheet
        end
        if v99_options.sheet_name is not nothing then
            set v99_sheet.name to v99_options.sheet_name
        end
        for each v99_assignment in v99_options.sets
            set v99_sheet to set_cell(v99_sheet, v99_assignment.ref, v99_assignment.input)
        end
        if v99_options.save_path is not nothing then
            set v99_saved to save_workbook_locked(v99_sheet, v99_options.save_path, {backup: v99_options.backup, expected_integrity: v99_options.expect_integrity, lock_timeout: v99_options.lock_timeout})
            if v99_saved.ok is no then
                console.error(sanitize_terminal_output("Error: " + v99_saved.error))
                give back {ok: no, error: v99_saved.error}
            end
            say sanitize_terminal_output("Saved " + v99_options.save_path)
            if v99_saved.backup is not "" then
                say sanitize_terminal_output("Backup " + v99_saved.backup)
            end
        end
        if v99_options.export_path is not nothing then
            set v99_exported to write_csv_options_atomic(v99_sheet, v99_options.export_path, {formulas: v99_options.export_formulas, delimiter: v99_options.delimiter})
            if v99_exported.ok is no then
                console.error(sanitize_terminal_output("Error: " + v99_exported.error))
                give back {ok: no, error: v99_exported.error}
            end
            say sanitize_terminal_output("Exported " + v99_options.export_path)
            give back {ok: yes, error: ""}
        end
        if v99_options.interactive is yes then
            run_tui(v99_sheet)
            give back {ok: yes, error: ""}
        end
        say sanitize_terminal_output(render_sheet(v99_sheet, {width: v99_options.width, height: v99_options.height}))
        give back {ok: yes, error: ""}
    end

    export all
end
