module CsvInspector

    constant DEFAULT_MAX_WIDTH to 24
    constant APP_NAME to "csv_inspector"
    constant APP_VERSION to "0.3.0"
    constant SNAPSHOT_VERSION to 1
    constant DEFAULT_LOCK_SUFFIX to ".lock"
    constant DETECT_SAMPLE_CHARS to 262144
    constant LOOP_CHUNK to 200000
    constant SCAN_CHUNK to 400000
    constant MAX_LOCK_WAIT to 5
    constant MIN_LOCK_POLL to 0.001
    constant MAX_LOCK_ATTEMPTS to 5000
    constant UNSAFE_TEXT_PATTERN to "[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u2028-\u202E\u2060-\u206F\uFEFF\uFFF9-\uFFFB]"

    set ci_build_state to {index: 0, width: 0, skip_header: no, skip_blank: yes, report_ragged: yes, row_number: 0}
    set ci_count_state to {index: 0, has_header: yes}

    to parse(f0_text)
        if is_text(f0_text) is no then
            give back {headers: [], rows: []}
        end
        set f0_ci_table to nothing
        try
            set f0_ci_table to CsvInspector.parse_with_options(f0_text, {delimiter: ","})
        catch error
            give back {headers: [], rows: []}
        end
        if f0_ci_table is nothing or f0_ci_table.ok is no then
            give back {headers: [], rows: []}
        end
        give back {headers: f0_ci_table.headers, rows: f0_ci_table.rows}
    end

    to load(f1_path)
        set f1_ci_text to ""
        try
            set f1_ci_text to files.read(f1_path)
        catch error of Error f1_ci_problem
            give back {headers: [], rows: []}
        end
        give back CsvInspector.parse(f1_ci_text)
    end

    to strip_bom(f2_text)
        if is_text(f2_text) is no then
            give back ""
        end
        if length(f2_text) is 0 then
            give back f2_text
        end
        if starts_with(f2_text, "\uFEFF") then
            give back text.slice(f2_text, 1, length(f2_text) - 1)
        end
        give back f2_text
    end

    to is_blank_row(f3_row)
        if length(f3_row) is 0 then
            give back yes
        end
        for each f3_ci_value in f3_row
            if trim(to_text(f3_ci_value)) is not "" then
                give back no
            end
        end
        give back yes
    end

    to normalize_headers(f4_ci_raw, f4_ci_width)
        set f4_ci_headers to []
        set f4_ci_used to collections.defaultdict(no)
        set f4_ci_next to collections.defaultdict(2)
        set f4_ci_i to 0
        while f4_ci_i < f4_ci_width
            set f4_ci_candidate to ""
            if f4_ci_i < length(f4_ci_raw) then
                set f4_ci_candidate to trim(to_text(f4_ci_raw[f4_ci_i]))
            end
            if f4_ci_i is 0 then
                set f4_ci_candidate to CsvInspector.strip_bom(f4_ci_candidate)
            end
            if f4_ci_candidate is "" then
                set f4_ci_candidate to "column_" + to_text(f4_ci_i + 1)
            end
            set f4_ci_reserved to CsvInspector.reserve_header(f4_ci_used, f4_ci_next, f4_ci_candidate)
            append("f4_ci_headers", f4_ci_reserved.name)
            set f4_ci_used to f4_ci_reserved.used
            set f4_ci_next to f4_ci_reserved.next
            set f4_ci_i to f4_ci_i + 1
        end
        give back f4_ci_headers
    end

    to reserve_header(f5_ci_used, f5_ci_next, f5_ci_candidate)
        set f5_ci_base to lowercase(f5_ci_candidate)
        set f5_ci_name to f5_ci_candidate
        if collections.get(f5_ci_used, lowercase(f5_ci_name)).value is yes then
            set f5_ci_suffix to collections.get(f5_ci_next, f5_ci_base).value
            while collections.get(f5_ci_used, lowercase(f5_ci_name)).value is yes
                set f5_ci_name to f5_ci_candidate + "_" + to_text(f5_ci_suffix)
                set f5_ci_suffix to f5_ci_suffix + 1
            end
            set f5_ci_next to collections.put(f5_ci_next, f5_ci_base, f5_ci_suffix)
        end
        set f5_ci_used to collections.put(f5_ci_used, lowercase(f5_ci_name), yes)
        give back {name: f5_ci_name, used: f5_ci_used, next: f5_ci_next}
    end

    to unique_header(f5_ci_headers, f5_ci_candidate)
        set f5_ci_used to collections.defaultdict(no)
        set f5_ci_next to collections.defaultdict(2)
        for each f5_ci_header in f5_ci_headers
            set f5_ci_used to collections.put(f5_ci_used, lowercase(f5_ci_header), yes)
        end
        give back CsvInspector.reserve_header(f5_ci_used, f5_ci_next, f5_ci_candidate).name
    end

    to header_taken(f6_ci_headers, f6_ci_name)
        for each f6_header in f6_ci_headers
            if lowercase(f6_header) is lowercase(f6_ci_name) then
                give back yes
            end
        end
        give back no
    end

    to normalize_row(f7_row, f7_ci_width)
        set f7_ci_out to []
        set f7_ci_i to 0
        while f7_ci_i < f7_ci_width
            if f7_ci_i < length(f7_row) then
                append("f7_ci_out", to_text(f7_row[f7_ci_i]))
            else
                append("f7_ci_out", "")
            end
            set f7_ci_i to f7_ci_i + 1
        end
        give back f7_ci_out
    end

    to cell(f8_row, f8_ci_index)
        if f8_ci_index < length(f8_row) then
            give back f8_row[f8_ci_index]
        end
        give back ""
    end

    to column_index(f9_ci_table, f9_ci_name)
        set f9_ci_wanted to lowercase(trim(to_text(f9_ci_name)))
        set f9_ci_i to 0
        while f9_ci_i < length(f9_ci_table.headers)
            if lowercase(f9_ci_table.headers[f9_ci_i]) is f9_ci_wanted then
                give back f9_ci_i
            end
            set f9_ci_i to f9_ci_i + 1
        end
        give back nothing
    end

    to column_values(f10_ci_table, f10_ci_name)
        set f10_ci_index to CsvInspector.column_index(f10_ci_table, f10_ci_name)
        if f10_ci_index is nothing then
            give back []
        end
        set f10_ci_out to []
        for each f10_row in f10_ci_table.rows
            append("f10_ci_out", CsvInspector.cell(f10_row, f10_ci_index))
        end
        give back f10_ci_out
    end

    to select_columns(f11_ci_table, f11_names)
        set f11_ci_wanted to CsvInspector.names_list(f11_names)
        set f11_ci_indexes to []
        set f11_ci_headers to []
        for each f11_ci_name in f11_ci_wanted
            set f11_ci_index to CsvInspector.column_index(f11_ci_table, f11_ci_name)
            if f11_ci_index is not nothing then
                append("f11_ci_indexes", f11_ci_index)
                append("f11_ci_headers", f11_ci_table.headers[f11_ci_index])
            end
        end
        set f11_ci_rows to []
        set f11_ci_total to length(f11_ci_table.rows)
        set f11_ci_i to 0
        while f11_ci_i < f11_ci_total
            set f11_ci_stop to f11_ci_i + LOOP_CHUNK
            if f11_ci_stop > f11_ci_total then
                set f11_ci_stop to f11_ci_total
            end
            while f11_ci_i < f11_ci_stop
                set f11_row to f11_ci_table.rows[f11_ci_i]
                set f11_ci_out to []
                for each f11_ci_index in f11_ci_indexes
                    append("f11_ci_out", CsvInspector.cell(f11_row, f11_ci_index))
                end
                append("f11_ci_rows", f11_ci_out)
                set f11_ci_i to f11_ci_i + 1
            end
        end
        give back {headers: f11_ci_headers, rows: f11_ci_rows}
    end

    to names_list(f12_names)
        if is_text(f12_names) then
            set f12_ci_out to []
            for each f12_part in split(f12_names, ",")
                set f12_ci_trimmed to trim(f12_part)
                if f12_ci_trimmed is not "" then
                    append("f12_ci_out", f12_ci_trimmed)
                end
            end
            give back f12_ci_out
        end
        if is_list(f12_names) then
            give back f12_names
        end
        give back []
    end

    to limit_rows(f13_ci_table, f13_ci_limit)
        set f13_ci_count to math.floor(CsvInspector.to_number_or(f13_ci_limit, 0))
        if f13_ci_count < 0 then
            set f13_ci_count to 0
        end
        set f13_ci_total to length(f13_ci_table.rows)
        if f13_ci_count > f13_ci_total then
            set f13_ci_count to f13_ci_total
        end
        set f13_ci_out to []
        set f13_ci_i to 0
        while f13_ci_i < f13_ci_count
            set f13_ci_stop to f13_ci_i + LOOP_CHUNK
            if f13_ci_stop > f13_ci_count then
                set f13_ci_stop to f13_ci_count
            end
            while f13_ci_i < f13_ci_stop
                append("f13_ci_out", f13_ci_table.rows[f13_ci_i])
                set f13_ci_i to f13_ci_i + 1
            end
        end
        give back {headers: f13_ci_table.headers, rows: f13_ci_out}
    end

    to filter_rows(f14_ci_table, f14_ci_column, f14_ci_operator, f14_ci_value)
        set f14_ci_index to CsvInspector.column_index(f14_ci_table, f14_ci_column)
        if f14_ci_index is nothing then
            give back f14_ci_table
        end
        set f14_ci_op to CsvInspector.normalize_operator(f14_ci_operator)
        set f14_ci_wanted to to_text(f14_ci_value)
        set f14_ci_out to []
        set f14_ci_total to length(f14_ci_table.rows)
        set f14_ci_i to 0
        while f14_ci_i < f14_ci_total
            set f14_ci_stop to f14_ci_i + LOOP_CHUNK
            if f14_ci_stop > f14_ci_total then
                set f14_ci_stop to f14_ci_total
            end
            while f14_ci_i < f14_ci_stop
                set f14_row to f14_ci_table.rows[f14_ci_i]
                if CsvInspector.row_matches(CsvInspector.cell(f14_row, f14_ci_index), f14_ci_op, f14_ci_wanted) then
                    append("f14_ci_out", f14_row)
                end
                set f14_ci_i to f14_ci_i + 1
            end
        end
        give back {headers: f14_ci_table.headers, rows: f14_ci_out}
    end

    to apply_filters(f15_ci_table, f15_ci_filters)
        set f15_ci_result to f15_ci_table
        if f15_ci_filters is nothing then
            give back f15_ci_result
        end
        for each f15_spec in f15_ci_filters
            set f15_ci_op to f15_spec.operator
            if f15_ci_op is nothing then
                set f15_ci_op to "equals"
            end
            set f15_ci_result to CsvInspector.filter_rows(f15_ci_result, f15_spec.column, f15_ci_op, f15_spec.value)
        end
        give back f15_ci_result
    end

    to normalize_operator(f16_ci_operator)
        set f16_ci_op to lowercase(trim(to_text(f16_ci_operator)))
        if f16_ci_op is "=" or f16_ci_op is "==" or f16_ci_op is "is" or f16_ci_op is "equal" or f16_ci_op is "equals" then
            give back "equals"
        end
        if f16_ci_op is "!=" or f16_ci_op is "is not" or f16_ci_op is "not equal" or f16_ci_op is "not equals" then
            give back "not equals"
        end
        if f16_ci_op is ">" or f16_ci_op is "gt" or f16_ci_op is "greater than" then
            give back "greater than"
        end
        if f16_ci_op is "<" or f16_ci_op is "lt" or f16_ci_op is "less than" then
            give back "less than"
        end
        if f16_ci_op is ">=" or f16_ci_op is "gte" or f16_ci_op is "greater or equal" or f16_ci_op is "greater than or equal to" then
            give back "greater or equal"
        end
        if f16_ci_op is "<=" or f16_ci_op is "lte" or f16_ci_op is "less or equal" or f16_ci_op is "less than or equal to" then
            give back "less or equal"
        end
        if f16_ci_op is "contains" or f16_ci_op is "has" then
            give back "contains"
        end
        if f16_ci_op is "starts with" or f16_ci_op is "starts_with" or f16_ci_op is "prefix" then
            give back "starts with"
        end
        if f16_ci_op is "ends with" or f16_ci_op is "ends_with" or f16_ci_op is "suffix" then
            give back "ends with"
        end
        if f16_ci_op is "empty" or f16_ci_op is "is empty" or f16_ci_op is "blank" then
            give back "empty"
        end
        if f16_ci_op is "not empty" or f16_ci_op is "is not empty" or f16_ci_op is "present" then
            give back "not empty"
        end
        give back f16_ci_op
    end

    to row_matches(f17_actual, f17_ci_op, f17_ci_wanted)
        set f17_ci_value to to_text(f17_actual)
        if f17_ci_op is "empty" then
            give back f17_ci_value is ""
        end
        if f17_ci_op is "not empty" then
            give back f17_ci_value is not ""
        end
        if f17_ci_op is "contains" then
            give back contains(lowercase(f17_ci_value), lowercase(f17_ci_wanted))
        end
        if f17_ci_op is "starts with" then
            give back starts_with(lowercase(f17_ci_value), lowercase(f17_ci_wanted))
        end
        if f17_ci_op is "ends with" then
            give back ends_with(lowercase(f17_ci_value), lowercase(f17_ci_wanted))
        end
        if f17_ci_op is "equals" then
            give back CsvInspector.cell_equals(f17_ci_value, f17_ci_wanted)
        end
        if f17_ci_op is "not equals" then
            give back not CsvInspector.cell_equals(f17_ci_value, f17_ci_wanted)
        end
        if f17_ci_value is "" then
            give back no
        end
        set f17_ci_comparison to CsvInspector.compare_values(f17_ci_value, f17_ci_wanted)
        if f17_ci_op is "greater than" then
            give back f17_ci_comparison > 0
        end
        if f17_ci_op is "less than" then
            give back f17_ci_comparison < 0
        end
        if f17_ci_op is "greater or equal" then
            give back f17_ci_comparison >= 0
        end
        if f17_ci_op is "less or equal" then
            give back f17_ci_comparison <= 0
        end
        give back no
    end

    to cell_equals(f18_actual, f18_ci_wanted)
        if f18_actual is f18_ci_wanted then
            give back yes
        end
        if lowercase(f18_actual) is lowercase(f18_ci_wanted) then
            give back yes
        end
        set f18_ci_left to CsvInspector.number_or_nothing(f18_actual)
        set f18_ci_right to CsvInspector.number_or_nothing(f18_ci_wanted)
        if f18_ci_left is not nothing and f18_ci_right is not nothing then
            give back f18_ci_left is f18_ci_right
        end
        give back no
    end

    to compare_values(f19_ci_left, f19_ci_right)
        set f19_ci_a to CsvInspector.number_or_nothing(f19_ci_left)
        set f19_ci_b to CsvInspector.number_or_nothing(f19_ci_right)
        if f19_ci_a is not nothing and f19_ci_b is not nothing then
            if f19_ci_a < f19_ci_b then
                give back -1
            end
            if f19_ci_a > f19_ci_b then
                give back 1
            end
            give back 0
        end
        give back CsvInspector.compare_text(f19_ci_left, f19_ci_right)
    end

    to compare_text(f20_ci_left, f20_ci_right)
        set f20_ci_left_text to lowercase(to_text(f20_ci_left))
        set f20_ci_right_text to lowercase(to_text(f20_ci_right))
        if f20_ci_left_text is f20_ci_right_text then
            give back 0
        end
        set f20_ci_pair to sort([f20_ci_left_text, f20_ci_right_text])
        if f20_ci_pair[0] is f20_ci_left_text then
            give back -1
        end
        give back 1
    end

    to sort_rows(f21_ci_table, f21_ci_column, f21_ci_descending)
        set f21_ci_index to CsvInspector.column_index(f21_ci_table, f21_ci_column)
        if f21_ci_index is nothing then
            give back f21_ci_table
        end
        set f21_ci_descending_flag to no
        if f21_ci_descending is yes then
            set f21_ci_descending_flag to yes
        end
        set f21_ci_out to f21_ci_table.rows
        set f21_ci_size to length(f21_ci_out)
        set f21_ci_width to 1
        while f21_ci_width < f21_ci_size
            set f21_ci_next_rows to []
            set f21_ci_start to 0
            while f21_ci_start < f21_ci_size
                set f21_ci_middle to f21_ci_start + f21_ci_width
                if f21_ci_middle > f21_ci_size then
                    set f21_ci_middle to f21_ci_size
                end
                set f21_ci_stop to f21_ci_start + f21_ci_width * 2
                if f21_ci_stop > f21_ci_size then
                    set f21_ci_stop to f21_ci_size
                end
                set f21_ci_left to f21_ci_start
                set f21_ci_right to f21_ci_middle
                while f21_ci_left < f21_ci_middle and f21_ci_right < f21_ci_stop
                    set f21_ci_order to CsvInspector.compare_rows_for_sort(f21_ci_out[f21_ci_left], f21_ci_out[f21_ci_right], f21_ci_index, f21_ci_descending_flag)
                    if f21_ci_order <= 0 then
                        append("f21_ci_next_rows", f21_ci_out[f21_ci_left])
                        set f21_ci_left to f21_ci_left + 1
                    else
                        append("f21_ci_next_rows", f21_ci_out[f21_ci_right])
                        set f21_ci_right to f21_ci_right + 1
                    end
                end
                while f21_ci_left < f21_ci_middle
                    append("f21_ci_next_rows", f21_ci_out[f21_ci_left])
                    set f21_ci_left to f21_ci_left + 1
                end
                while f21_ci_right < f21_ci_stop
                    append("f21_ci_next_rows", f21_ci_out[f21_ci_right])
                    set f21_ci_right to f21_ci_right + 1
                end
                set f21_ci_start to f21_ci_stop
            end
            set f21_ci_out to f21_ci_next_rows
            set f21_ci_width to f21_ci_width * 2
        end
        give back {headers: f21_ci_table.headers, rows: f21_ci_out}
    end

    to compare_rows_for_sort(f22_left_row, f22_right_row, f22_ci_index, f22_ci_descending)
        set f22_ci_left to CsvInspector.cell(f22_left_row, f22_ci_index)
        set f22_ci_right to CsvInspector.cell(f22_right_row, f22_ci_index)
        if f22_ci_left is "" and f22_ci_right is "" then
            give back 0
        end
        if f22_ci_left is "" then
            give back 1
        end
        if f22_ci_right is "" then
            give back -1
        end
        set f22_ci_comparison to CsvInspector.compare_values(f22_ci_left, f22_ci_right)
        if f22_ci_descending is yes then
            give back -f22_ci_comparison
        end
        give back f22_ci_comparison
    end

    to stats(f23_ci_table)
        set f23_ci_out to []
        set f23_ci_i to 0
        while f23_ci_i < length(f23_ci_table.headers)
            append("f23_ci_out", CsvInspector.column_stats(f23_ci_table, f23_ci_i))
            set f23_ci_i to f23_ci_i + 1
        end
        give back f23_ci_out
    end

    to stats_for_column(f24_ci_table, f24_ci_name)
        set f24_ci_index to CsvInspector.column_index(f24_ci_table, f24_ci_name)
        if f24_ci_index is nothing then
            give back nothing
        end
        give back CsvInspector.column_stats(f24_ci_table, f24_ci_index)
    end

    to column_stats(f25_ci_table, f25_ci_index)
        set f25_ci_present to []
        set f25_ci_numbers to []
        for each f25_row in f25_ci_table.rows
            set f25_ci_value to CsvInspector.cell(f25_row, f25_ci_index)
            if f25_ci_value is not "" then
                append("f25_ci_present", f25_ci_value)
                set f25_ci_number to CsvInspector.number_or_nothing(f25_ci_value)
                if f25_ci_number is not nothing then
                    append("f25_ci_numbers", f25_ci_number)
                end
            end
        end
        set f25_ci_counter to collections.counter(f25_ci_present)
        set f25_ci_result to {
            name: f25_ci_table.headers[f25_ci_index],
            count: length(f25_ci_table.rows),
            present: length(f25_ci_present),
            missing: length(f25_ci_table.rows) - length(f25_ci_present),
            numeric: length(f25_ci_numbers),
            distinct: length(f25_ci_counter.counts),
            min: nothing,
            max: nothing,
            sum: nothing,
            mean: nothing,
            median: nothing,
            variance: nothing,
            stddev: nothing,
            top: nothing,
            top_count: 0
        }
        if length(f25_ci_numbers) > 0 then
            set f25_ci_sorted to sort(f25_ci_numbers)
            set f25_ci_result.min to f25_ci_sorted[0]
            set f25_ci_result.max to f25_ci_sorted[length(f25_ci_sorted) - 1]
            set f25_ci_result.median to CsvInspector.median_of_sorted(f25_ci_sorted)
            set f25_ci_max_magnitude to CsvInspector.magnitude_of(f25_ci_sorted[0])
            set f25_ci_last_magnitude to CsvInspector.magnitude_of(f25_ci_sorted[length(f25_ci_sorted) - 1])
            if f25_ci_last_magnitude > f25_ci_max_magnitude then
                set f25_ci_max_magnitude to f25_ci_last_magnitude
            end
            if f25_ci_max_magnitude <= 1e150 then
                set f25_ci_total to 0
                for each f25_ci_number in f25_ci_numbers
                    set f25_ci_total to f25_ci_total + f25_ci_number
                end
                set f25_ci_mean_value to f25_ci_total / length(f25_ci_numbers)
                set f25_ci_variance_value to 0
                for each f25_ci_number in f25_ci_numbers
                    set f25_ci_difference to f25_ci_number - f25_ci_mean_value
                    set f25_ci_variance_value to f25_ci_variance_value + f25_ci_difference * f25_ci_difference
                end
                set f25_ci_variance_value to f25_ci_variance_value / length(f25_ci_numbers)
                set f25_ci_result.sum to f25_ci_total
                set f25_ci_result.mean to f25_ci_mean_value
                set f25_ci_result.variance to f25_ci_variance_value
                set f25_ci_result.stddev to sqrt(f25_ci_variance_value)
            else
                set f25_ci_large to CsvInspector.large_number_stats(f25_ci_numbers, f25_ci_sorted)
                set f25_ci_result.sum to f25_ci_large.sum
                set f25_ci_result.mean to f25_ci_large.mean
                set f25_ci_result.variance to f25_ci_large.variance
                set f25_ci_result.stddev to f25_ci_large.stddev
            end
        end
        if length(f25_ci_counter.counts) > 0 then
            set f25_ci_common to collections.most_common(f25_ci_counter)
            set f25_ci_result.top to f25_ci_common[0][0]
            set f25_ci_result.top_count to f25_ci_common[0][1]
        end
        give back f25_ci_result
    end

    to magnitude_of(f26_ci_value)
        if f26_ci_value < 0 then
            give back -f26_ci_value
        end
        give back f26_ci_value
    end

    to large_number_stats(f26_ci_numbers, f26_ci_sorted)
        set f26_ci_size to length(f26_ci_numbers)
        set f26_ci_scale to CsvInspector.magnitude_of(f26_ci_sorted[0])
        set f26_ci_last to CsvInspector.magnitude_of(f26_ci_sorted[f26_ci_size - 1])
        if f26_ci_last > f26_ci_scale then
            set f26_ci_scale to f26_ci_last
        end
        set f26_ci_result to {sum: nothing, mean: nothing, variance: nothing, stddev: nothing}
        if f26_ci_scale is 0 then
            set f26_ci_result.sum to 0
            set f26_ci_result.mean to 0
            set f26_ci_result.variance to 0
            set f26_ci_result.stddev to 0
            give back f26_ci_result
        end
        set f26_ci_sum_scaled to 0
        for each f26_ci_number in f26_ci_numbers
            set f26_ci_sum_scaled to f26_ci_sum_scaled + f26_ci_number / f26_ci_scale
        end
        set f26_ci_mean to f26_ci_scale * (f26_ci_sum_scaled / f26_ci_size)
        set f26_ci_result.mean to f26_ci_mean
        if f26_ci_sum_scaled is 0 then
            set f26_ci_result.sum to 0
        else if CsvInspector.magnitude_of(f26_ci_sum_scaled) <= 1.7e308 / f26_ci_scale then
            set f26_ci_result.sum to f26_ci_scale * f26_ci_sum_scaled
        end
        set f26_ci_mean_scaled to f26_ci_mean / f26_ci_scale
        set f26_ci_variance_scaled to 0
        for each f26_ci_number in f26_ci_numbers
            set f26_ci_difference to f26_ci_number / f26_ci_scale - f26_ci_mean_scaled
            set f26_ci_variance_scaled to f26_ci_variance_scaled + f26_ci_difference * f26_ci_difference
        end
        set f26_ci_variance_scaled to f26_ci_variance_scaled / f26_ci_size
        set f26_ci_std_scaled to sqrt(f26_ci_variance_scaled)
        if f26_ci_std_scaled is 0 then
            set f26_ci_result.variance to 0
            set f26_ci_result.stddev to 0
        else if f26_ci_scale <= 1.7e308 / f26_ci_std_scaled then
            set f26_ci_result.stddev to f26_ci_scale * f26_ci_std_scaled
            if f26_ci_result.stddev <= 1e150 then
                set f26_ci_result.variance to f26_ci_result.stddev * f26_ci_result.stddev
            end
        end
        give back f26_ci_result
    end

    to median_of_sorted(f26_ci_sorted)
        set f26_ci_size to length(f26_ci_sorted)
        if f26_ci_size is 0 then
            give back nothing
        end
        if f26_ci_size mod 2 is 1 then
            give back f26_ci_sorted[floor(f26_ci_size / 2)]
        end
        set f26_ci_upper to f26_ci_size / 2
        set f26_ci_lower to f26_ci_upper - 1
        give back f26_ci_sorted[f26_ci_lower] / 2 + f26_ci_sorted[f26_ci_upper] / 2
    end

    to number_or_nothing(f27_ci_value)
        if is_number(f27_ci_value) then
            give back f27_ci_value
        end
        if is_text(f27_ci_value) is no then
            give back nothing
        end
        set f27_ci_trimmed to trim(f27_ci_value)
        if f27_ci_trimmed is "" then
            give back nothing
        end
        set f27_ci_result to nothing
        try
            set f27_ci_result to to_number(f27_ci_trimmed)
        catch f27_error
            set f27_ci_result to nothing
        end
        give back f27_ci_result
    end

    to to_number_or(f28_ci_value, f28_fallback)
        set f28_ci_result to CsvInspector.number_or_nothing(f28_ci_value)
        if f28_ci_result is nothing then
            give back f28_fallback
        end
        give back f28_ci_result
    end

    to render(f29_ci_table)
        give back CsvInspector.render_with_width(f29_ci_table, DEFAULT_MAX_WIDTH)
    end

    to render_with_width(f30_ci_table, f30_max_width)
        set f30_ci_limit to CsvInspector.to_number_or(f30_max_width, DEFAULT_MAX_WIDTH)
        if f30_ci_limit < 4 then
            set f30_ci_limit to 4
        end
        set f30_ci_widths to CsvInspector.column_widths(f30_ci_table, f30_ci_limit)
        set f30_ci_lines to []
        set f30_ci_header_cells to []
        set f30_ci_i to 0
        while f30_ci_i < length(f30_ci_table.headers)
            append("f30_ci_header_cells", CsvInspector.pad_cell(f30_ci_table.headers[f30_ci_i], f30_ci_widths[f30_ci_i]))
            set f30_ci_i to f30_ci_i + 1
        end
        append("f30_ci_lines", text.join(f30_ci_header_cells, " | "))
        set f30_ci_separator_cells to []
        for each f30_ci_width in f30_ci_widths
            append("f30_ci_separator_cells", CsvInspector.repeat_text("-", f30_ci_width))
        end
        append("f30_ci_lines", text.join(f30_ci_separator_cells, "-+-"))
        if length(f30_ci_table.rows) is 0 then
            append("f30_ci_lines", "(no rows)")
        else
            for each f30_row in f30_ci_table.rows
                set f30_ci_cells to []
                set f30_ci_column to 0
                while f30_ci_column < length(f30_ci_table.headers)
                    append("f30_ci_cells", CsvInspector.pad_cell(CsvInspector.cell(f30_row, f30_ci_column), f30_ci_widths[f30_ci_column]))
                    set f30_ci_column to f30_ci_column + 1
                end
                append("f30_ci_lines", text.join(f30_ci_cells, " | "))
            end
        end
        give back text.join(f30_ci_lines, "\n")
    end

    to column_widths(f31_ci_table, f31_ci_limit)
        set f31_ci_widths to []
        set f31_ci_i to 0
        while f31_ci_i < length(f31_ci_table.headers)
            set f31_ci_width to length(CsvInspector.display_cell(f31_ci_table.headers[f31_ci_i]))
            if f31_ci_width > f31_ci_limit then
                set f31_ci_width to f31_ci_limit
            end
            for each f31_row in f31_ci_table.rows
                set f31_ci_cell_width to length(CsvInspector.display_cell(CsvInspector.cell(f31_row, f31_ci_i)))
                if f31_ci_cell_width > f31_ci_width then
                    set f31_ci_width to f31_ci_cell_width
                end
            end
            if f31_ci_width > f31_ci_limit then
                set f31_ci_width to f31_ci_limit
            end
            append("f31_ci_widths", f31_ci_width)
            set f31_ci_i to f31_ci_i + 1
        end
        give back f31_ci_widths
    end

    to display_cell(f32_ci_value)
        set f32_ci_out to CsvInspector.sanitize_control_text(to_text(f32_ci_value))
        set f32_ci_out to text.replace(f32_ci_out, "\r", " ")
        set f32_ci_out to text.replace(f32_ci_out, "\n", " ")
        set f32_ci_out to text.replace(f32_ci_out, "\t", " ")
        give back f32_ci_out
    end

    to escape_for_terminal(f32_ci_value)
        give back CsvInspector.sanitize_control_text(to_text(f32_ci_value))
    end

    to sanitize_control_text(f32_ci_text)
        if is_text(f32_ci_text) is no then
            give back to_text(f32_ci_text)
        end
        try
            if regex.is_match(f32_ci_text, UNSAFE_TEXT_PATTERN) is no then
                give back f32_ci_text
            end
        catch error
            set f32_ci_regex_problem to nothing
        end
        set f32_ci_bytes to bytes.from_text(f32_ci_text)
        set f32_ci_length to length(f32_ci_bytes)
        set f32_ci_out to []
        set f32_ci_index to 0
        while f32_ci_index < f32_ci_length
            set f32_ci_chunk_stop to f32_ci_index + SCAN_CHUNK
            if f32_ci_chunk_stop > f32_ci_length then
                set f32_ci_chunk_stop to f32_ci_length
            end
            while f32_ci_index < f32_ci_chunk_stop
                set f32_ci_byte to f32_ci_bytes[f32_ci_index]
                set f32_ci_width to 1
                set f32_ci_keep to yes
                set f32_ci_replace to no
                if f32_ci_byte < 32 then
                    set f32_ci_replace to yes
                else if f32_ci_byte is 127 then
                    set f32_ci_keep to no
                else if f32_ci_byte is 194 then
                    set f32_ci_width to 2
                    if f32_ci_index + 1 < f32_ci_length then
                        set f32_ci_next to f32_ci_bytes[f32_ci_index + 1]
                        if f32_ci_next >= 128 and f32_ci_next <= 159 then
                            set f32_ci_keep to no
                        end
                    end
                else if f32_ci_byte is 216 then
                    set f32_ci_width to 2
                    if f32_ci_index + 1 < f32_ci_length then
                        if f32_ci_bytes[f32_ci_index + 1] is 156 then
                            set f32_ci_keep to no
                        end
                    end
                else if f32_ci_byte is 226 then
                    set f32_ci_width to 3
                    if f32_ci_index + 2 < f32_ci_length then
                        set f32_ci_second to f32_ci_bytes[f32_ci_index + 1]
                        set f32_ci_third to f32_ci_bytes[f32_ci_index + 2]
                        if CsvInspector.is_bidi_or_separator(f32_ci_second, f32_ci_third) is yes then
                            set f32_ci_keep to no
                        end
                    end
                else if f32_ci_byte is 239 then
                    set f32_ci_width to 3
                    if f32_ci_index + 2 < f32_ci_length then
                        if f32_ci_bytes[f32_ci_index + 1] is 187 then
                            if f32_ci_bytes[f32_ci_index + 2] is 191 then
                                set f32_ci_keep to no
                            end
                        end
                    end
                else if f32_ci_byte >= 240 then
                    if f32_ci_byte <= 244 then
                        set f32_ci_width to 4
                    else
                        set f32_ci_keep to no
                    end
                else if f32_ci_byte >= 224 then
                    set f32_ci_width to 3
                else if f32_ci_byte >= 192 then
                    set f32_ci_width to 2
                else if f32_ci_byte >= 128 then
                    set f32_ci_keep to no
                end
                if f32_ci_index + f32_ci_width > f32_ci_length then
                    set f32_ci_keep to no
                    set f32_ci_width to f32_ci_length - f32_ci_index
                end
                if f32_ci_replace is yes then
                    append("f32_ci_out", 32)
                    set f32_ci_index to f32_ci_index + 1
                else
                    if f32_ci_keep is yes then
                        set f32_ci_j to 0
                        while f32_ci_j < f32_ci_width
                            append("f32_ci_out", f32_ci_bytes[f32_ci_index + f32_ci_j])
                            set f32_ci_j to f32_ci_j + 1
                        end
                    end
                    set f32_ci_index to f32_ci_index + f32_ci_width
                end
            end
        end
        give back bytes.text(f32_ci_out)
    end

    to is_bidi_or_separator(f32_ci_second, f32_ci_third)
        if f32_ci_second is 128 then
            if f32_ci_third is 139 or f32_ci_third is 140 or f32_ci_third is 141 then
                give back yes
            end
            if f32_ci_third is 142 or f32_ci_third is 143 then
                give back yes
            end
            if f32_ci_third >= 168 and f32_ci_third <= 174 then
                give back yes
            end
        end
        if f32_ci_second is 129 then
            if f32_ci_third >= 160 and f32_ci_third <= 169 then
                give back yes
            end
        end
        give back no
    end

    to pad_cell(f33_ci_value, f33_ci_width)
        give back text.pad(CsvInspector.truncate_text(CsvInspector.display_cell(f33_ci_value), f33_ci_width), f33_ci_width, " ")
    end

    to truncate_text(f34_ci_value, f34_ci_width)
        if f34_ci_width <= 0 then
            give back ""
        end
        if length(f34_ci_value) <= f34_ci_width then
            give back f34_ci_value
        end
        if f34_ci_width <= 3 then
            give back text.slice(f34_ci_value, 0, f34_ci_width)
        end
        give back text.slice(f34_ci_value, 0, f34_ci_width - 3) + "..."
    end

    to repeat_text(f35_ci_value, f35_ci_count)
        set f35_ci_parts to []
        set f35_ci_i to 0
        while f35_ci_i < f35_ci_count
            append("f35_ci_parts", f35_ci_value)
            set f35_ci_i to f35_ci_i + 1
        end
        give back text.join(f35_ci_parts, "")
    end

    to render_stats(f36_ci_table)
        set f36_ci_headers to ["column", "count", "present", "missing", "numeric", "distinct", "min", "max", "mean", "median", "stddev", "top"]
        set f36_ci_rows to []
        for each f36_stat in CsvInspector.stats(f36_ci_table)
            append("f36_ci_rows", [
                f36_stat.name,
                to_text(f36_stat.count),
                to_text(f36_stat.present),
                to_text(f36_stat.missing),
                to_text(f36_stat.numeric),
                to_text(f36_stat.distinct),
                CsvInspector.stat_text(f36_stat.min),
                CsvInspector.stat_text(f36_stat.max),
                CsvInspector.stat_text(f36_stat.mean),
                CsvInspector.stat_text(f36_stat.median),
                CsvInspector.stat_text(f36_stat.stddev),
                CsvInspector.stat_text(f36_stat.top)
            ])
        end
        give back CsvInspector.render_with_width({headers: f36_ci_headers, rows: f36_ci_rows}, 18)
    end

    to stat_text(f37_ci_value)
        if f37_ci_value is nothing then
            give back "-"
        end
        if is_number(f37_ci_value) then
            give back CsvInspector.format_number(f37_ci_value)
        end
        give back to_text(f37_ci_value)
    end

    to format_number(f38_ci_value)
        if CsvInspector.magnitude_of(f38_ci_value) > 1e150 then
            give back to_text(f38_ci_value)
        end
        set f38_ci_rounded to round(f38_ci_value * 10000) / 10000
        give back to_text(f38_ci_rounded)
    end

    to inspect_text(f39_text, f39_ci_options)
        set f39_ci_opts to f39_ci_options
        if f39_ci_opts is nothing then
            set f39_ci_opts to {}
        end
        set f39_ci_parsed to CsvInspector.parse_with_options(f39_text, f39_ci_opts)
        set f39_ci_table to CsvInspector.transform_table(f39_ci_parsed, f39_ci_opts)
        give back CsvInspector.render_output(f39_ci_table, f39_ci_opts)
    end

    to inspect_file(f40_path, f40_ci_options)
        set f40_ci_text to ""
        try
            set f40_ci_text to files.read(f40_path)
        catch error of Error f40_ci_problem
            give back "Error: cannot read " + CsvInspector.escape_for_terminal(f40_path) + ": " + CsvInspector.escape_for_terminal(f40_ci_problem.message)
        end
        give back CsvInspector.inspect_text(f40_ci_text, f40_ci_options)
    end

    to usage()
        set f41_ci_lines to [
            "Usage: rb run src/main.rb <file.csv> [options]",
            "  --columns a,b        show only these columns",
            "  --filter col op val  keep rows matching a column filter",
            "  --sort col           sort rows by a column",
            "  --desc               sort descending",
            "  --asc                sort ascending",
            "  --limit n            show at most n rows",
            "  --stats              print a stats summary",
            "  --max-width n        cap each rendered column width",
            "  --delimiter c        auto, comma, tab, semicolon, pipe or a character",
            "  --no-header          treat the first row as data",
            "  --output text|json|csv  choose the output format",
            "  --count              print only the number of rows",
            "  --errors             print parse errors",
            "  --unique col         keep the first row for each value in col",
            "  --offset n           skip the first n rows after sorting",
            "  --strict             fail when a row has the wrong field count",
            "  --save FILE          write a checksummed snapshot",
            "  --load FILE          read a checksummed snapshot",
            "  --lock FILE          lock file used while saving",
            "  --no-lock            skip the cooperative save lock",
            "  --lock-timeout s     wait up to s seconds for the save lock",
            "  --lock-poll s        seconds between save lock attempts",
            "  --no-backup          keep the existing .bak instead of rotating it",
            "  --no-recover         do not fall back to .bak or quarantine a corrupt snapshot",
            "  --sanitize-csv       prefix spreadsheet formula cells on CSV export (default)",
            "  --no-sanitize-csv    export CSV cells exactly as parsed",
            "  --version            print the version",
            "  --help               show this help"
        ]
        give back text.join(f41_ci_lines, "\n")
    end

    to parse_arguments(f42_arguments)
        set f42_arguments to CsvInspector.expand_option_equals(f42_arguments)
        set f42_ci_result to {path: nothing, options: nothing, error: nothing}
        set f42_ci_options to {filters: [], delimiter: nothing, has_header: yes, output: "text", count_only: no, errors_only: no, unique_column: nothing, offset: 0, snapshot_save: nothing, snapshot_load: nothing, lock_path: nothing, use_lock: yes, lock_timeout: 0, lock_poll: 0.05, no_backup: no, recover: yes, strict: no, show_stats: no, max_width: nothing, limit: nothing, columns: nothing, sort_column: nothing, descending: nothing, filter_column: nothing, filter_operator: nothing, filter_value: nothing, sanitize_csv: yes}
        if length(f42_arguments) is 0 then
            set f42_ci_result.error to "No CSV file given."
            give back f42_ci_result
        end
        set f42_ci_first to f42_arguments[0]
        if f42_ci_first is "--help" or f42_ci_first is "-h" then
            set f42_ci_result.error to "help"
            give back f42_ci_result
        end
        if f42_ci_first is "--version" or f42_ci_first is "-V" then
            set f42_ci_result.error to "version"
            give back f42_ci_result
        end
        set f42_ci_filters to []
        set f42_ci_i to 1
        if f42_ci_first is "--" then
            if length(f42_arguments) < 2 then
                set f42_ci_result.error to "No CSV file given."
                give back f42_ci_result
            end
            set f42_ci_result.path to f42_arguments[1]
            set f42_ci_i to 2
        else if starts_with(f42_ci_first, "-") then
            set f42_ci_i to 0
        else
            set f42_ci_result.path to f42_ci_first
        end
        while f42_ci_i < length(f42_arguments)
            set f42_ci_argument to f42_arguments[f42_ci_i]
            if f42_ci_argument is "--filter" then
                if f42_ci_i + 3 >= length(f42_arguments) then
                    set f42_ci_result.error to "--filter needs a column, an operator and a value."
                    give back f42_ci_result
                end
                append("f42_ci_filters", {column: f42_arguments[f42_ci_i + 1], operator: f42_arguments[f42_ci_i + 2], value: f42_arguments[f42_ci_i + 3]})
                set f42_ci_i to f42_ci_i + 4
            else if f42_ci_argument is "--sort" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--sort needs a column."
                    give back f42_ci_result
                end
                set f42_ci_options.sort_column to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--desc" then
                set f42_ci_options.descending to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--asc" then
                set f42_ci_options.descending to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--columns" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--columns needs a comma separated list."
                    give back f42_ci_result
                end
                set f42_ci_options.columns to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--limit" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--limit needs a number."
                    give back f42_ci_result
                end
                set f42_ci_options.limit to CsvInspector.to_number_or(f42_arguments[f42_ci_i + 1], 0)
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--stats" then
                set f42_ci_options.show_stats to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--max-width" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--max-width needs a number."
                    give back f42_ci_result
                end
                set f42_ci_options.max_width to CsvInspector.to_number_or(f42_arguments[f42_ci_i + 1], DEFAULT_MAX_WIDTH)
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--delimiter" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--delimiter needs a character."
                    give back f42_ci_result
                end
                set f42_ci_options.delimiter to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--no-header" then
                set f42_ci_options.has_header to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--output" or f42_ci_argument is "-o" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--output needs text, json or csv."
                    give back f42_ci_result
                end
                set f42_ci_options.output to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--json" then
                set f42_ci_options.output to "json"
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--csv" then
                set f42_ci_options.output to "csv"
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--count" then
                set f42_ci_options.count_only to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--errors" then
                set f42_ci_options.errors_only to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--strict" then
                set f42_ci_options.strict to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--unique" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--unique needs a column."
                    give back f42_ci_result
                end
                set f42_ci_options.unique_column to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--offset" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--offset needs a number."
                    give back f42_ci_result
                end
                set f42_ci_options.offset to CsvInspector.to_number_or(f42_arguments[f42_ci_i + 1], 0)
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--save" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--save needs a file."
                    give back f42_ci_result
                end
                set f42_ci_options.snapshot_save to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--load" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--load needs a file."
                    give back f42_ci_result
                end
                set f42_ci_options.snapshot_load to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--lock" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--lock needs a file."
                    give back f42_ci_result
                end
                set f42_ci_options.lock_path to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--no-lock" then
                set f42_ci_options.use_lock to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--lock-timeout" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--lock-timeout needs a number."
                    give back f42_ci_result
                end
                set f42_ci_options.lock_timeout to CsvInspector.to_number_or(f42_arguments[f42_ci_i + 1], 0)
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--lock-poll" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--lock-poll needs a number."
                    give back f42_ci_result
                end
                set f42_ci_options.lock_poll to CsvInspector.to_number_or(f42_arguments[f42_ci_i + 1], 0.05)
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--no-backup" then
                set f42_ci_options.no_backup to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--backup" then
                set f42_ci_options.no_backup to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--no-recover" then
                set f42_ci_options.recover to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--recover" then
                set f42_ci_options.recover to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--sanitize-csv" or f42_ci_argument is "--safe-csv" then
                set f42_ci_options.sanitize_csv to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--no-sanitize-csv" or f42_ci_argument is "--unsafe-csv" then
                set f42_ci_options.sanitize_csv to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--" then
                if f42_ci_i + 1 < length(f42_arguments) then
                    if f42_ci_result.path is nothing then
                        set f42_ci_result.path to f42_arguments[f42_ci_i + 1]
                        set f42_ci_i to f42_ci_i + 2
                    else
                        set f42_ci_i to f42_ci_i + 1
                    end
                else
                    set f42_ci_i to f42_ci_i + 1
                end
            else if f42_ci_argument is "--version" or f42_ci_argument is "-V" then
                set f42_ci_result.error to "version"
                give back f42_ci_result
            else if f42_ci_argument is "--help" or f42_ci_argument is "-h" then
                set f42_ci_result.error to "help"
                give back f42_ci_result
            else
                set f42_ci_result.error to "Unknown option: " + CsvInspector.escape_for_terminal(f42_ci_argument)
                give back f42_ci_result
            end
        end
        if length(f42_ci_filters) > 0 then
            set f42_ci_options.filters to f42_ci_filters
        end
        set f42_ci_resolved_delimiter to CsvInspector.resolve_delimiter(f42_ci_options.delimiter)
        if f42_ci_resolved_delimiter is "" then
            set f42_ci_result.error to "Invalid delimiter: " + CsvInspector.escape_for_terminal(f42_ci_options.delimiter)
            give back f42_ci_result
        end
        set f42_ci_options.delimiter to f42_ci_resolved_delimiter
        set f42_ci_options.output to lowercase(trim(to_text(f42_ci_options.output)))
        if f42_ci_options.output is not "text" and f42_ci_options.output is not "json" and f42_ci_options.output is not "csv" then
            set f42_ci_result.error to "Invalid output: " + CsvInspector.escape_for_terminal(f42_ci_options.output) + " (expected text, json or csv)"
            give back f42_ci_result
        end
        if f42_ci_options.snapshot_save is not nothing and f42_ci_options.lock_path is not nothing then
            if CsvInspector.paths_alias(f42_ci_options.snapshot_save, f42_ci_options.lock_path) then
                set f42_ci_result.error to "--lock must not be the same file as --save."
                give back f42_ci_result
            end
        end
        if f42_ci_options.lock_timeout < 0 then
            set f42_ci_options.lock_timeout to 0
        end
        if f42_ci_options.lock_poll <= 0 then
            set f42_ci_options.lock_poll to 0.05
        end
        set f42_ci_result.options to f42_ci_options
        give back f42_ci_result
    end

    to version_text()
        give back APP_NAME + " " + APP_VERSION
    end

    // ---- option expansion and delimiter handling ---------------------------
    to expand_option_equals(h2_arguments)
        set h2_out to []
        for each h2_argument in h2_arguments
            set h2_equals to nothing
            if is_text(h2_argument) then
                if starts_with(h2_argument, "--") then
                    set h2_equals to text.index_of(h2_argument, "=")
                end
            end
            if h2_equals is nothing then
                append("h2_out", h2_argument)
            else if h2_equals > 2 then
                append("h2_out", text.slice(h2_argument, 0, h2_equals))
                append("h2_out", text.slice(h2_argument, h2_equals + 1, length(h2_argument) - h2_equals - 1))
            else
                append("h2_out", h2_argument)
            end
        end
        give back h2_out
    end

    to resolve_delimiter(h2_value)
        if h2_value is nothing then
            give back "auto"
        end
        set h2_raw to to_text(h2_value)
        if h2_raw is " " or h2_raw is "\t" or h2_raw is "," or h2_raw is ";" or h2_raw is "|" then
            give back h2_raw
        end
        set h2_trimmed to trim(h2_raw)
        if length(h2_trimmed) is 1 then
            give back h2_trimmed
        end
        set h2_text to lowercase(h2_trimmed)
        if h2_text is "" or h2_text is "auto" then
            give back "auto"
        end
        if h2_text is "comma" or h2_text is "," then
            give back ","
        end
        if h2_text is "tab" or h2_text is "\\t" or h2_text is "\t" then
            give back "\t"
        end
        if h2_text is "semicolon" or h2_text is ";" then
            give back ";"
        end
        if h2_text is "pipe" or h2_text is "|" then
            give back "|"
        end
        if h2_text is "space" then
            give back " "
        end
        if length(h2_text) is 1 then
            give back h2_text
        end
        give back ""
    end

    to detect_delimiter(h2_text)
        set h2_candidates to [",", ";", "\t", "|"]
        set h2_sample to h2_text
        if is_text(h2_text) is no then
            set h2_sample to ""
        else if length(h2_text) > DETECT_SAMPLE_CHARS then
            set h2_sample to text.slice(h2_text, 0, DETECT_SAMPLE_CHARS)
        end
        set h2_best to ","
        set h2_best_score to -1
        for each h2_candidate in h2_candidates
            set h2_records to CsvInspector.scan_records(h2_sample, h2_candidate)
            set h2_score to CsvInspector.delimiter_score(h2_records)
            if h2_score > h2_best_score then
                set h2_best to h2_candidate
                set h2_best_score to h2_score
            end
        end
        give back h2_best
    end

    to delimiter_score(h2_records)
        set h2_width to 0
        set h2_seen to 0
        set h2_multi to 0
        set h2_max_width to 0
        set h2_total_fields to 0
        set h2_mismatches to 0
        for each h2_record in h2_records
            if h2_seen < 50 then
                if CsvInspector.is_blank_row(h2_record) is no then
                    set h2_seen to h2_seen + 1
                    set h2_length to length(h2_record)
                    set h2_total_fields to h2_total_fields + h2_length
                    if h2_length > h2_max_width then
                        set h2_max_width to h2_length
                    end
                    if h2_length > 1 then
                        set h2_multi to h2_multi + 1
                    end
                    if h2_width is 0 then
                        set h2_width to h2_length
                    else if h2_length is not h2_width then
                        set h2_mismatches to h2_mismatches + 1
                    end
                end
            end
        end
        if h2_max_width <= 1 or h2_seen is 0 then
            give back 0
        end
        give back h2_multi * 100 + (h2_max_width - 1) * 10 + (h2_total_fields - h2_seen) - h2_mismatches * 2
    end

    to scan_records(h2_text, h2_delimiter)
        if is_text(h2_text) is no then
            give back []
        end
        if length(h2_text) is 0 then
            give back []
        end
        if contains(h2_text, "\"") is no then
            give back CsvInspector.scan_records_unquoted(h2_text, h2_delimiter)
        end
        give back CsvInspector.scan_records_quoted(h2_text, h2_delimiter)
    end

    to scan_records_unquoted(h2_text, h2_delimiter)
        set h2_normalized to text.replace(h2_text, "\r\n", "\n")
        set h2_normalized to text.replace(h2_normalized, "\r", "\n")
        set h2_lines to text.split(h2_normalized, "\n")
        set h2_total to length(h2_lines)
        if h2_total is 0 then
            give back []
        end
        set h2_count to h2_total
        if h2_lines[h2_total - 1] is "" then
            set h2_count to h2_total - 1
        end
        set h2_records to []
        set h2_i to 0
        while h2_i < h2_count
            set h2_stop to h2_i + LOOP_CHUNK
            if h2_stop > h2_count then
                set h2_stop to h2_count
            end
            while h2_i < h2_stop
                append("h2_records", text.split(h2_lines[h2_i], h2_delimiter))
                set h2_i to h2_i + 1
            end
        end
        give back h2_records
    end

    to scan_records_quoted(h2_text, h2_delimiter)
        set h2_records to []
        set h2_fields to []
        set h2_parts to []
        set h2_in_quotes to no
        set h2_started to no
        set h2_index to 0
        set h2_size to length(h2_text)
        while h2_index < h2_size
            set h2_chunk_stop to h2_index + SCAN_CHUNK
            if h2_chunk_stop > h2_size then
                set h2_chunk_stop to h2_size
            end
            while h2_index < h2_chunk_stop
                set h2_char to text.slice(h2_text, h2_index, 1)
                if h2_in_quotes is yes then
                    if h2_char is "\"" then
                        if h2_index + 1 < h2_size then
                            if text.slice(h2_text, h2_index + 1, 1) is "\"" then
                                append("h2_parts", "\"")
                                set h2_index to h2_index + 2
                            else
                                set h2_in_quotes to no
                                set h2_index to h2_index + 1
                            end
                        else
                            set h2_in_quotes to no
                            set h2_index to h2_index + 1
                        end
                    else
                        append("h2_parts", h2_char)
                        set h2_index to h2_index + 1
                    end
                else
                    if h2_char is "\"" and length(h2_parts) is 0 then
                        set h2_in_quotes to yes
                        set h2_started to yes
                        set h2_index to h2_index + 1
                    else if h2_char is h2_delimiter then
                        append("h2_fields", text.join(h2_parts, ""))
                        set h2_parts to []
                        set h2_started to yes
                        set h2_index to h2_index + 1
                    else if h2_char is "\r" then
                        append("h2_fields", text.join(h2_parts, ""))
                        append("h2_records", h2_fields)
                        set h2_fields to []
                        set h2_parts to []
                        set h2_started to no
                        set h2_index to h2_index + 1
                        if h2_index < h2_size then
                            if text.slice(h2_text, h2_index, 1) is "\n" then
                                set h2_index to h2_index + 1
                            end
                        end
                    else if h2_char is "\n" then
                        append("h2_fields", text.join(h2_parts, ""))
                        append("h2_records", h2_fields)
                        set h2_fields to []
                        set h2_parts to []
                        set h2_started to no
                        set h2_index to h2_index + 1
                    else
                        append("h2_parts", h2_char)
                        set h2_started to yes
                        set h2_index to h2_index + 1
                    end
                end
            end
        end
        if h2_started is yes then
            append("h2_fields", text.join(h2_parts, ""))
            append("h2_records", h2_fields)
        end
        give back h2_records
    end

    to parse_raw_text(h2_text, h2_delimiter)
        if h2_delimiter is "," then
            give back csv.parse(h2_text)
        end
        give back CsvInspector.scan_records(h2_text, h2_delimiter)
    end

    to raw_tail(h2_values)
        set h2_out to []
        set h2_total to length(h2_values)
        set h2_index to 1
        while h2_index < h2_total
            set h2_stop to h2_index + LOOP_CHUNK
            if h2_stop > h2_total then
                set h2_stop to h2_total
            end
            while h2_index < h2_stop
                append("h2_out", h2_values[h2_index])
                set h2_index to h2_index + 1
            end
        end
        give back h2_out
    end

    to build_data_row_keep(bd_row)
        set ci_build_state.index to ci_build_state.index + 1
        if ci_build_state.skip_header is yes and ci_build_state.index is 1 then
            give back no
        end
        if ci_build_state.skip_blank is yes and CsvInspector.is_blank_row(bd_row) is yes then
            give back no
        end
        give back yes
    end

    to build_width_step(bw_acc, bw_row)
        set bw_row_width to length(bw_row)
        if bw_row_width > ci_build_state.width then
            set ci_build_state.width to bw_row_width
        end
        give back bw_acc
    end

    to build_prepare_row(bp_row)
        set ci_build_state.row_number to ci_build_state.row_number + 1
        set bp_error to nothing
        if ci_build_state.report_ragged is yes and length(bp_row) is not ci_build_state.width then
            set bp_error to {row: ci_build_state.row_number, message: "ragged row has " + to_text(length(bp_row)) + " fields, expected " + to_text(ci_build_state.width)}
        end
        set bp_normalized to CsvInspector.normalize_row(bp_row, ci_build_state.width)
        give back {row: bp_normalized, error: bp_error}
    end

    to build_prepared_row(bp_item)
        give back bp_item.row
    end

    to build_prepared_has_error(bp_item)
        give back bp_item.error is not nothing
    end

    to build_prepared_error(bp_item)
        give back bp_item.error
    end

    to build_table_from_raw(h2_raw, h2_opts)
        set h2_result to {headers: [], rows: [], errors: [], header: h2_opts.has_header, record_count: length(h2_raw)}
        if length(h2_raw) is 0 then
            give back h2_result
        end
        set h2_raw_headers to []
        set h2_width to 0
        if h2_opts.has_header is yes then
            set h2_raw_headers to h2_raw[0]
            set h2_width to length(h2_raw_headers)
        end
        set ci_build_state.index to 0
        set ci_build_state.width to h2_width
        set ci_build_state.skip_header to h2_opts.has_header
        set ci_build_state.skip_blank to h2_opts.skip_blank
        set ci_build_state.report_ragged to h2_opts.report_ragged
        set ci_build_state.row_number to 0
        set h2_data to filter(h2_raw, build_data_row_keep)
        set h2_width_seen to reduce(h2_data, build_width_step, 0)
        set h2_width to ci_build_state.width
        if h2_opts.has_header is no then
            set h2_raw_headers to []
            set h2_index to 0
            while h2_index < h2_width
                append("h2_raw_headers", "column_" + to_text(h2_index + 1))
                set h2_index to h2_index + 1
            end
        end
        set h2_headers to CsvInspector.normalize_headers(h2_raw_headers, h2_width)
        set h2_prepared to map(h2_data, build_prepare_row)
        set h2_rows to map(h2_prepared, build_prepared_row)
        set h2_errors to map(filter(h2_prepared, build_prepared_has_error), build_prepared_error)
        set h2_result.headers to h2_headers
        set h2_result.rows to h2_rows
        set h2_result.errors to h2_errors
        set h2_result.width to h2_width
        give back h2_result
    end

    to parse_with_options(h2_text, h2_options)
        set h2_opts to {has_header: yes, skip_blank: yes, strict: no, report_ragged: yes, delimiter: "auto"}
        if h2_options is not nothing then
            if h2_options.has_header is not nothing then
                set h2_opts.has_header to h2_options.has_header
            end
            if h2_options.strict is not nothing then
                set h2_opts.strict to h2_options.strict
            end
            if h2_options.delimiter is not nothing then
                set h2_opts.delimiter to h2_options.delimiter
            end
            if h2_opts.strict is yes then
                set h2_opts.report_ragged to yes
            end
        end
        if is_text(h2_text) is no then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "input is not text"}], delimiter: ",", record_count: 0, width: 0, message: "input is not text"}
        end
        set h2_clean_text to CsvInspector.strip_bom(h2_text)
        set h2_delimiter to CsvInspector.resolve_delimiter(h2_opts.delimiter)
        if h2_delimiter is "" then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "invalid delimiter"}], delimiter: "", record_count: 0, width: 0, message: "invalid delimiter"}
        end
        if h2_delimiter is "auto" then
            set h2_delimiter to CsvInspector.detect_delimiter(h2_clean_text)
        end
        set h2_raw to []
        set h2_problem to nothing
        try
            set h2_raw to CsvInspector.parse_raw_text(h2_clean_text, h2_delimiter)
        catch error
            set h2_problem to to_text(error)
        end
        if h2_problem is not nothing then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "cannot parse CSV: " + h2_problem}], delimiter: h2_delimiter, record_count: 0, width: 0, message: "cannot parse CSV: " + h2_problem}
        end
        set h2_table to CsvInspector.build_table_from_raw(h2_raw, h2_opts)
        set h2_table.ok to yes
        set h2_table.delimiter to h2_delimiter
        set h2_table.message to ""
        if h2_opts.strict is yes and length(h2_table.errors) > 0 then
            set h2_table.ok to no
            set h2_table.message to "CSV has " + to_text(length(h2_table.errors)) + " malformed row(s)"
        end
        give back h2_table
    end

    // ---- table transform helpers ------------------------------------------
    to offset_rows(h2_table, h2_count)
        set h2_start to math.floor(CsvInspector.to_number_or(h2_count, 0))
        if h2_start < 0 then
            set h2_start to 0
        end
        set h2_total to length(h2_table.rows)
        if h2_start > h2_total then
            set h2_start to h2_total
        end
        set h2_out to []
        set h2_index to 0
        while h2_index < h2_total
            set h2_stop to h2_index + LOOP_CHUNK
            if h2_stop > h2_total then
                set h2_stop to h2_total
            end
            while h2_index < h2_stop
                if h2_index >= h2_start then
                    append("h2_out", h2_table.rows[h2_index])
                end
                set h2_index to h2_index + 1
            end
        end
        give back {headers: h2_table.headers, rows: h2_out}
    end

    to list_contains_text(h2_values, h2_wanted)
        for each h2_value in h2_values
            if h2_value is h2_wanted then
                give back yes
            end
        end
        give back no
    end

    to unique_rows(h2_table, h2_column)
        set h2_index to nothing
        set h2_whole_row to no
        if h2_column is nothing or trim(to_text(h2_column)) is "" then
            set h2_whole_row to yes
        else
            set h2_index to CsvInspector.column_index(h2_table, h2_column)
            if h2_index is nothing then
                give back h2_table
            end
        end
        set h2_keyed to []
        set h2_row_index to 0
        set h2_rows_total to length(h2_table.rows)
        set h2_cursor to 0
        while h2_cursor < h2_rows_total
            set h2_cursor_stop to h2_cursor + LOOP_CHUNK
            if h2_cursor_stop > h2_rows_total then
                set h2_cursor_stop to h2_rows_total
            end
            while h2_cursor < h2_cursor_stop
                set h2_row to h2_table.rows[h2_cursor]
                set h2_key to ""
                if h2_whole_row is yes then
                    set h2_key to json.stringify(h2_row)
                else
                    set h2_key to CsvInspector.cell(h2_row, h2_index)
                end
                append("h2_keyed", {key: h2_key, index: h2_row_index})
                set h2_row_index to h2_row_index + 1
                set h2_cursor to h2_cursor + 1
            end
        end
        set h2_ordered to sort(h2_keyed, "key")
        set h2_selected to []
        set h2_have_group to no
        set h2_group_key to ""
        set h2_group_min to 0
        set h2_ordered_total to length(h2_ordered)
        set h2_cursor to 0
        while h2_cursor < h2_ordered_total
            set h2_cursor_stop to h2_cursor + LOOP_CHUNK
            if h2_cursor_stop > h2_ordered_total then
                set h2_cursor_stop to h2_ordered_total
            end
            while h2_cursor < h2_cursor_stop
                set h2_item to h2_ordered[h2_cursor]
                if h2_have_group is no then
                    set h2_group_key to h2_item.key
                    set h2_group_min to h2_item.index
                    set h2_have_group to yes
                else if h2_item.key is h2_group_key then
                    if h2_item.index < h2_group_min then
                        set h2_group_min to h2_item.index
                    end
                else
                    append("h2_selected", h2_group_min)
                    set h2_group_key to h2_item.key
                    set h2_group_min to h2_item.index
                end
                set h2_cursor to h2_cursor + 1
            end
        end
        if h2_have_group is yes then
            append("h2_selected", h2_group_min)
        end
        set h2_selected to sort(h2_selected)
        set h2_out to []
        set h2_selected_total to length(h2_selected)
        set h2_cursor to 0
        while h2_cursor < h2_selected_total
            set h2_cursor_stop to h2_cursor + LOOP_CHUNK
            if h2_cursor_stop > h2_selected_total then
                set h2_cursor_stop to h2_selected_total
            end
            while h2_cursor < h2_cursor_stop
                append("h2_out", h2_table.rows[h2_selected[h2_cursor]])
                set h2_cursor to h2_cursor + 1
            end
        end
        give back {headers: h2_table.headers, rows: h2_out}
    end

    to transform_table(h2_table, h2_options)
        set h2_result to h2_table
        if h2_options is nothing then
            give back h2_result
        end
        if h2_options.filters is not nothing then
            set h2_result to CsvInspector.apply_filters(h2_result, h2_options.filters)
        end
        if h2_options.filter_column is not nothing then
            set h2_operator to h2_options.filter_operator
            if h2_operator is nothing then
                set h2_operator to "equals"
            end
            set h2_result to CsvInspector.filter_rows(h2_result, h2_options.filter_column, h2_operator, h2_options.filter_value)
        end
        if h2_options.sort_column is not nothing then
            set h2_descending to h2_options.descending
            if h2_descending is nothing then
                set h2_descending to no
            end
            set h2_result to CsvInspector.sort_rows(h2_result, h2_options.sort_column, h2_descending)
        end
        if h2_options.unique_column is not nothing then
            set h2_result to CsvInspector.unique_rows(h2_result, h2_options.unique_column)
        end
        if h2_options.offset is not nothing then
            set h2_result to CsvInspector.offset_rows(h2_result, h2_options.offset)
        end
        if h2_options.limit is not nothing then
            set h2_result to CsvInspector.limit_rows(h2_result, h2_options.limit)
        end
        if h2_options.columns is not nothing then
            set h2_result to CsvInspector.select_columns(h2_result, h2_options.columns)
        end
        give back h2_result
    end

    // ---- output formats ----------------------------------------------------
    to csv_safe_cell(h2_value)
        set h2_text to to_text(h2_value)
        if length(h2_text) is 0 then
            give back h2_text
        end
        set h2_dangerous to no
        try
            if regex.is_match(h2_text, "^[ \t\r\n\u000B\u000C\uFEFF]*[=+@-]") is yes then
                set h2_dangerous to yes
            end
        catch error
            set h2_first to text.slice(h2_text, 0, 1)
            if h2_first is "=" or h2_first is "+" or h2_first is "-" or h2_first is "@" then
                set h2_dangerous to yes
            end
        end
        if starts_with(h2_text, "\t") or starts_with(h2_text, "\r") then
            set h2_dangerous to yes
        end
        if h2_dangerous is yes then
            give back "'" + h2_text
        end
        give back h2_text
    end

    to csv_quote_cell(h2_value)
        give back CsvInspector.csv_export_cell(h2_value, no)
    end

    to csv_export_cell(h2_value, h2_sanitize)
        set h2_text to to_text(h2_value)
        if h2_sanitize is yes then
            set h2_text to CsvInspector.csv_safe_cell(h2_text)
        end
        if contains(h2_text, ",") or contains(h2_text, "\"") or contains(h2_text, "\n") or contains(h2_text, "\r") then
            give back "\"" + text.replace(h2_text, "\"", "\"\"") + "\""
        end
        give back h2_text
    end

    to render_csv(h2_table)
        give back CsvInspector.render_csv_with_options(h2_table, nothing)
    end

    to render_csv_with_options(h2_table, h2_options)
        set h2_sanitize to yes
        if h2_options is not nothing then
            if h2_options.sanitize_csv is no then
                set h2_sanitize to no
            end
        end
        set h2_lines to []
        set h2_header_cells to []
        for each h2_header in h2_table.headers
            append("h2_header_cells", CsvInspector.csv_export_cell(h2_header, h2_sanitize))
        end
        append("h2_lines", text.join(h2_header_cells, ","))
        set h2_rows_total to length(h2_table.rows)
        set h2_row_index to 0
        while h2_row_index < h2_rows_total
            set h2_row_stop to h2_row_index + LOOP_CHUNK
            if h2_row_stop > h2_rows_total then
                set h2_row_stop to h2_rows_total
            end
            while h2_row_index < h2_row_stop
                set h2_row to h2_table.rows[h2_row_index]
                set h2_cells to []
                for each h2_cell in h2_row
                    append("h2_cells", CsvInspector.csv_export_cell(h2_cell, h2_sanitize))
                end
                append("h2_lines", text.join(h2_cells, ","))
                set h2_row_index to h2_row_index + 1
            end
        end
        give back text.join(h2_lines, "\n")
    end

    to render_json(h2_table, h2_options)
        set h2_payload to {headers: h2_table.headers, rows: h2_table.rows, count: length(h2_table.rows)}
        if h2_options is not nothing then
            if h2_options.show_stats is yes then
                set h2_payload.stats to CsvInspector.stats(h2_table)
            end
        end
        give back json.stringify(h2_payload)
    end

    to render_output(h2_table, h2_options)
        if h2_options is not nothing then
            if h2_options.count_only is yes then
                give back to_text(length(h2_table.rows))
            end
        end
        set h2_output to "text"
        if h2_options is not nothing then
            if h2_options.output is not nothing then
                set h2_output to lowercase(trim(to_text(h2_options.output)))
            end
        end
        if h2_output is "json" then
            give back CsvInspector.render_json(h2_table, h2_options)
        end
        if h2_output is "csv" then
            give back CsvInspector.render_csv_with_options(h2_table, h2_options)
        end
        set h2_width to DEFAULT_MAX_WIDTH
        if h2_options is not nothing then
            if h2_options.max_width is not nothing then
                set h2_width to h2_options.max_width
            end
        end
        set h2_body to CsvInspector.render_with_width(h2_table, h2_width)
        if h2_options is not nothing then
            if h2_options.show_stats is yes then
                give back h2_body + "\n\n" + CsvInspector.render_stats(h2_table)
            end
        end
        give back h2_body
    end

    to render_errors(h2_errors)
        if length(h2_errors) is 0 then
            give back "No parse errors."
        end
        set h2_lines to []
        for each h2_error in h2_errors
            append("h2_lines", "row " + to_text(h2_error.row) + ": " + to_text(h2_error.message))
        end
        give back text.join(h2_lines, "\n")
    end

    // ---- crash-safe snapshots ---------------------------------------------
    to snapshot_table(h2_table)
        set h2_raw_headers to []
        for each h2_header in h2_table.headers
            append("h2_raw_headers", to_text(h2_header))
        end
        set h2_width to length(h2_raw_headers)
        for each h2_row in h2_table.rows
            if length(h2_row) > h2_width then
                set h2_width to length(h2_row)
            end
        end
        set h2_headers to CsvInspector.normalize_headers(h2_raw_headers, h2_width)
        set h2_rows to []
        for each h2_row in h2_table.rows
            append("h2_rows", CsvInspector.normalize_row(h2_row, h2_width))
        end
        give back {headers: h2_headers, rows: h2_rows}
    end

    to snapshot_options(h2_options)
        set h2_out to {}
        if h2_options is nothing then
            give back h2_out
        end
        if h2_options.filters is not nothing then
            set h2_out.filters to h2_options.filters
        end
        if h2_options.delimiter is not nothing then
            set h2_out.delimiter to h2_options.delimiter
        end
        if h2_options.has_header is not nothing then
            set h2_out.has_header to h2_options.has_header
        end
        if h2_options.output is not nothing then
            set h2_out.output to h2_options.output
        end
        if h2_options.count_only is not nothing then
            set h2_out.count_only to h2_options.count_only
        end
        if h2_options.errors_only is not nothing then
            set h2_out.errors_only to h2_options.errors_only
        end
        if h2_options.unique_column is not nothing then
            set h2_out.unique_column to h2_options.unique_column
        end
        if h2_options.offset is not nothing then
            set h2_out.offset to h2_options.offset
        end
        if h2_options.limit is not nothing then
            set h2_out.limit to h2_options.limit
        end
        if h2_options.sort_column is not nothing then
            set h2_out.sort_column to h2_options.sort_column
        end
        if h2_options.descending is not nothing then
            set h2_out.descending to h2_options.descending
        end
        if h2_options.columns is not nothing then
            set h2_out.columns to h2_options.columns
        end
        if h2_options.strict is not nothing then
            set h2_out.strict to h2_options.strict
        end
        if h2_options.show_stats is not nothing then
            set h2_out.show_stats to h2_options.show_stats
        end
        if h2_options.max_width is not nothing then
            set h2_out.max_width to h2_options.max_width
        end
        if h2_options.sanitize_csv is not nothing then
            set h2_out.sanitize_csv to h2_options.sanitize_csv
        end
        if h2_options.no_backup is not nothing then
            set h2_out.no_backup to h2_options.no_backup
        end
        if h2_options.lock_timeout is not nothing then
            set h2_out.lock_timeout to h2_options.lock_timeout
        end
        if h2_options.lock_poll is not nothing then
            set h2_out.lock_poll to h2_options.lock_poll
        end
        give back h2_out
    end

    to backup_wanted(h2_options)
        if h2_options is nothing then
            give back yes
        end
        if h2_options.no_backup is yes then
            give back no
        end
        give back yes
    end

    to snapshot_payload(h2_table, h2_meta)
        set h2_source to ""
        set h2_delimiter to ","
        set h2_has_header to yes
        set h2_saved_options to {}
        if h2_meta is not nothing then
            if h2_meta.source is not nothing then
                set h2_source to to_text(h2_meta.source)
            end
            if h2_meta.delimiter is not nothing then
                set h2_delimiter to to_text(h2_meta.delimiter)
            end
            if h2_meta.has_header is not nothing then
                set h2_has_header to h2_meta.has_header
            end
            if h2_meta.saved_options is not nothing then
                set h2_saved_options to h2_meta.saved_options
            end
        end
        set h2_table_payload to CsvInspector.snapshot_table(h2_table)
        give back {version: SNAPSHOT_VERSION, app: APP_NAME, app_version: APP_VERSION, saved_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"), source: h2_source, source_hash: hash_sha256(json.stringify(h2_table_payload)), delimiter: h2_delimiter, has_header: h2_has_header, table: h2_table_payload, options: h2_saved_options}
    end

    to format_snapshot(h2_snapshot)
        set h2_body to json.stringify(h2_snapshot)
        give back hash_sha256(h2_body) + " " + h2_body + "\n"
    end

    to unique_temp_path(h2_base, h2_tag)
        set h2_pid to CsvInspector.current_pid()
        set h2_now to time.now()
        set h2_counter to 0
        set h2_candidate to h2_base + "." + h2_tag + "." + to_text(h2_pid) + "." + to_text(h2_now.seconds) + "." + to_text(h2_now.nanoseconds) + "." + to_text(h2_counter) + ".tmp"
        while files.exists(h2_candidate) and h2_counter < 100
            set h2_counter to h2_counter + 1
            set h2_candidate to h2_base + "." + h2_tag + "." + to_text(h2_pid) + "." + to_text(h2_now.seconds) + "." + to_text(h2_now.nanoseconds) + "." + to_text(h2_counter) + ".tmp"
        end
        if files.exists(h2_candidate) then
            give back ""
        end
        give back h2_candidate
    end

    to remove_file_quiet(h2_path)
        if not is_text(h2_path) then
            give back nothing
        end
        if trim(h2_path) is "" then
            give back nothing
        end
        if files.exists(h2_path) is no then
            give back nothing
        end
        try
            files.delete(h2_path)
        catch error
            give back nothing
        end
        give back nothing
    end

    to unique_quarantine_path(h2_base)
        if not is_text(h2_base) or trim(h2_base) is "" then
            give back ""
        end
        if files.exists(h2_base) is no then
            give back h2_base
        end
        set h2_now to time.now()
        set h2_candidate to h2_base + "." + to_text(h2_now.nanoseconds)
        set h2_counter to 0
        while files.exists(h2_candidate) and h2_counter < 1000
            set h2_counter to h2_counter + 1
            set h2_candidate to h2_base + "." + to_text(h2_now.nanoseconds) + "." + to_text(h2_counter)
        end
        if files.exists(h2_candidate) then
            give back ""
        end
        give back h2_candidate
    end

    to save_snapshot(h2_path, h2_table, h2_meta)
        if not is_text(h2_path) or trim(h2_path) is "" then
            give back {ok: no, message: "no snapshot path given"}
        end
        set h2_make_backup to yes
        if h2_meta is not nothing then
            if h2_meta.backup is no then
                set h2_make_backup to no
            end
        end
        set h2_content to CsvInspector.format_snapshot(CsvInspector.snapshot_payload(h2_table, h2_meta))
        set h2_backup to h2_path + ".bak"
        set h2_temporary to CsvInspector.unique_temp_path(h2_path, "write")
        set h2_backup_temporary to CsvInspector.unique_temp_path(h2_path, "backup")
        if h2_temporary is "" or h2_backup_temporary is "" then
            give back {ok: no, message: "cannot choose a snapshot temporary path for " + h2_path}
        end
        try
            if h2_make_backup is yes and files.exists(h2_path) is yes then
                if CsvInspector.read_snapshot_file(h2_path).ok is yes then
                    set h2_old to files.read(h2_path)
                    files.write(h2_backup_temporary, h2_old)
                    files.rename(h2_backup_temporary, h2_backup)
                end
            end
            files.write(h2_temporary, h2_content)
            files.rename(h2_temporary, h2_path)
        catch error of Error h2_problem
            CsvInspector.remove_file_quiet(h2_temporary)
            CsvInspector.remove_file_quiet(h2_backup_temporary)
            give back {ok: no, message: "cannot write snapshot " + h2_path + ": " + h2_problem.message}
        end
        give back {ok: yes, message: ""}
    end

    to parse_snapshot_line(h2_line)
        if not is_text(h2_line) or trim(h2_line) is "" then
            give back {ok: no, payload: nothing, message: "snapshot is empty"}
        end
        set h2_separator to text.index_of(h2_line, " ")
        if h2_separator is nothing or h2_separator is 0 then
            give back {ok: no, payload: nothing, message: "snapshot has no checksum"}
        end
        set h2_checksum to text.slice(h2_line, 0, h2_separator)
        set h2_body to text.slice(h2_line, h2_separator + 1, length(h2_line) - h2_separator - 1)
        if hash_sha256(h2_body) is not h2_checksum then
            give back {ok: no, payload: nothing, message: "snapshot checksum mismatch"}
        end
        set h2_payload to nothing
        try
            set h2_payload to json.parse(h2_body)
        catch error
            give back {ok: no, payload: nothing, message: "snapshot is not valid JSON"}
        end
        if not is_record(h2_payload) then
            give back {ok: no, payload: nothing, message: "snapshot payload is not an object"}
        end
        give back {ok: yes, payload: h2_payload, message: ""}
    end

    to is_sha256_hex(sv_text)
        if not is_text(sv_text) then
            give back no
        end
        if length(sv_text) is not 64 then
            give back no
        end
        try
            if regex.is_match(sv_text, "^[0-9a-fA-F]+$") is yes then
                give back yes
            end
        catch error
            give back no
        end
        give back no
    end

    to snapshot_headers_unique(sv_headers)
        set sv_seen to collections.defaultdict(no)
        for each sv_header in sv_headers
            set sv_key to lowercase(sv_header)
            if collections.get(sv_seen, sv_key).value is yes then
                give back no
            end
            set sv_seen to collections.put(sv_seen, sv_key, yes)
        end
        give back yes
    end

    to optional_snapshot_fields_valid(h2_payload)
        if h2_payload.app_version is not nothing and not is_text(h2_payload.app_version) then
            give back no
        end
        if h2_payload.saved_at is not nothing and not is_text(h2_payload.saved_at) then
            give back no
        end
        if h2_payload.source is not nothing and not is_text(h2_payload.source) then
            give back no
        end
        if h2_payload.delimiter is not nothing and not is_text(h2_payload.delimiter) then
            give back no
        end
        if h2_payload.has_header is not nothing then
            if h2_payload.has_header is not yes and h2_payload.has_header is not no then
                give back no
            end
        end
        if h2_payload.options is not nothing and not is_record(h2_payload.options) then
            give back no
        end
        if h2_payload.source_hash is not nothing then
            if CsvInspector.is_sha256_hex(h2_payload.source_hash) is no then
                give back no
            end
        end
        give back yes
    end

    to snapshot_valid(h2_payload)
        if not is_record(h2_payload) then
            give back no
        end
        if not is_number(h2_payload.version) or h2_payload.version is not SNAPSHOT_VERSION then
            give back no
        end
        if not is_text(h2_payload.app) or h2_payload.app is not APP_NAME then
            give back no
        end
        if CsvInspector.optional_snapshot_fields_valid(h2_payload) is no then
            give back no
        end
        if not is_record(h2_payload.table) then
            give back no
        end
        if not is_list(h2_payload.table.headers) or not is_list(h2_payload.table.rows) then
            give back no
        end
        set h2_header_count to length(h2_payload.table.headers)
        for each h2_header in h2_payload.table.headers
            if not is_text(h2_header) then
                give back no
            end
            if trim(h2_header) is "" then
                give back no
            end
        end
        if CsvInspector.snapshot_headers_unique(h2_payload.table.headers) is no then
            give back no
        end
        if h2_header_count is 0 and length(h2_payload.table.rows) > 0 then
            give back no
        end
        for each h2_row in h2_payload.table.rows
            if not is_list(h2_row) then
                give back no
            end
            if length(h2_row) is not h2_header_count then
                give back no
            end
            for each h2_cell in h2_row
                if not is_text(h2_cell) then
                    give back no
                end
            end
        end
        give back yes
    end

    to read_snapshot_file(h2_path)
        if not is_text(h2_path) or trim(h2_path) is "" then
            give back {ok: no, payload: nothing, table: nothing, message: "no snapshot path given"}
        end
        if files.exists(h2_path) is no then
            give back {ok: no, payload: nothing, table: nothing, message: "snapshot not found: " + h2_path}
        end
        set h2_lines to []
        try
            set h2_lines to files.lines(h2_path)
        catch error of Error h2_problem
            give back {ok: no, payload: nothing, table: nothing, message: "cannot read snapshot: " + h2_problem.message}
        end
        if length(h2_lines) is 0 then
            give back {ok: no, payload: nothing, table: nothing, message: "snapshot is empty"}
        end
        set h2_index to 1
        while h2_index < length(h2_lines)
            if trim(h2_lines[h2_index]) is not "" then
                give back {ok: no, payload: nothing, table: nothing, message: "snapshot has trailing data"}
            end
            set h2_index to h2_index + 1
        end
        set h2_loaded to CsvInspector.parse_snapshot_line(h2_lines[0])
        if h2_loaded.ok is no then
            give back {ok: no, payload: nothing, table: nothing, message: h2_loaded.message}
        end
        if CsvInspector.snapshot_valid(h2_loaded.payload) is no then
            give back {ok: no, payload: nothing, table: nothing, message: "snapshot is not a valid csv_inspector state"}
        end
        set h2_expected_hash to nothing
        try
            set h2_expected_hash to h2_loaded.payload.source_hash
        catch error
            set h2_expected_hash to nothing
        end
        if is_text(h2_expected_hash) then
            if hash_sha256(json.stringify(h2_loaded.payload.table)) is not h2_expected_hash then
                give back {ok: no, payload: nothing, table: nothing, message: "snapshot table hash mismatch"}
            end
        end
        give back {ok: yes, payload: h2_loaded.payload, table: {headers: h2_loaded.payload.table.headers, rows: h2_loaded.payload.table.rows}, message: ""}
    end

    to load_snapshot(h2_path)
        give back CsvInspector.read_snapshot_file(h2_path)
    end

    to looks_like_snapshot(h2_path)
        if not is_text(h2_path) or trim(h2_path) is "" then
            give back no
        end
        if files.exists(h2_path) is no then
            give back no
        end
        set h2_lines to []
        try
            set h2_lines to files.lines(h2_path)
        catch error
            give back no
        end
        if length(h2_lines) is 0 then
            give back no
        end
        set h2_first to h2_lines[0]
        if length(h2_first) < 66 then
            give back no
        end
        set h2_checksum to text.slice(h2_first, 0, 64)
        if regex.is_match(h2_checksum, "^[0-9a-f]+$") is no then
            give back no
        end
        if text.slice(h2_first, 64, 1) is not " " then
            give back no
        end
        set h2_body to text.slice(h2_first, 65, length(h2_first) - 65)
        set h2_payload to nothing
        try
            set h2_payload to json.parse(h2_body)
        catch error
            give back no
        end
        if is_record(h2_payload) is no then
            give back no
        end
        if is_number(h2_payload.version) is no or h2_payload.version is not SNAPSHOT_VERSION then
            give back no
        end
        if is_text(h2_payload.app) is no or h2_payload.app is not APP_NAME then
            give back no
        end
        if is_record(h2_payload.table) is no then
            give back no
        end
        if is_list(h2_payload.table.headers) is no or is_list(h2_payload.table.rows) is no then
            give back no
        end
        give back yes
    end

    to quarantine_snapshot(h2_path)
        if not is_text(h2_path) or trim(h2_path) is "" then
            give back ""
        end
        if files.exists(h2_path) is no then
            give back ""
        end
        if CsvInspector.looks_like_snapshot(h2_path) is no then
            give back ""
        end
        set h2_backup to CsvInspector.unique_quarantine_path(h2_path + ".corrupt." + to_text(time.now().seconds))
        if h2_backup is "" then
            give back ""
        end
        try
            files.rename(h2_path, h2_backup)
        catch error
            give back ""
        end
        give back h2_backup
    end

    to load_or_recover_snapshot(h2_path)
        if not is_text(h2_path) or trim(h2_path) is "" then
            give back {ok: no, payload: nothing, table: nothing, recovered: no, fresh: yes, backup: "", backup_used: no, message: "no snapshot path given"}
        end
        set h2_backup_path to h2_path + ".bak"
        if files.exists(h2_path) is no then
            if files.exists(h2_backup_path) is yes then
                set h2_missing_backup to CsvInspector.read_snapshot_file(h2_backup_path)
                if h2_missing_backup.ok is yes then
                    give back {ok: yes, payload: h2_missing_backup.payload, table: h2_missing_backup.table, recovered: no, fresh: no, backup: "", backup_used: yes, message: ""}
                end
                CsvInspector.quarantine_snapshot(h2_backup_path)
            end
            give back {ok: no, payload: nothing, table: nothing, recovered: no, fresh: yes, backup: "", backup_used: no, message: "snapshot not found: " + h2_path}
        end
        set h2_loaded to CsvInspector.read_snapshot_file(h2_path)
        if h2_loaded.ok is yes then
            give back {ok: yes, payload: h2_loaded.payload, table: h2_loaded.table, recovered: no, fresh: no, backup: "", backup_used: no, message: ""}
        end
        set h2_backup to CsvInspector.quarantine_snapshot(h2_path)
        set h2_backup_loaded to CsvInspector.read_snapshot_file(h2_backup_path)
        if h2_backup_loaded.ok is yes then
            give back {ok: yes, payload: h2_backup_loaded.payload, table: h2_backup_loaded.table, recovered: yes, fresh: no, backup: h2_backup, backup_used: yes, message: h2_loaded.message}
        end
        set h2_backup_quarantine to CsvInspector.quarantine_snapshot(h2_backup_path)
        if h2_backup_quarantine is not "" then
            set h2_backup to h2_backup_quarantine
        end
        give back {ok: no, payload: nothing, table: nothing, recovered: yes, fresh: yes, backup: h2_backup, backup_used: no, message: h2_loaded.message}
    end

    // ---- cooperative single-writer lock -----------------------------------
    to normalize_path(h2_path)
        if not is_text(h2_path) then
            give back ""
        end
        set h2_value to text.replace(h2_path, "\\", "/")
        set h2_absolute to starts_with(h2_value, "/")
        set h2_parts to text.split(h2_value, "/")
        set h2_stack to []
        for each h2_part in h2_parts
            if h2_part is not "" and h2_part is not "." then
                if h2_part is ".." then
                    if length(h2_stack) > 0 then
                        if h2_stack[length(h2_stack) - 1] is not ".." then
                            set h2_stack to take(h2_stack, length(h2_stack) - 1)
                        else if h2_absolute is no then
                            set h2_stack to push(h2_stack, h2_part)
                        end
                    else if h2_absolute is no then
                        set h2_stack to push(h2_stack, h2_part)
                    end
                else
                    set h2_stack to push(h2_stack, h2_part)
                end
            end
        end
        if h2_absolute is yes then
            give back "/" + join(h2_stack, "/")
        end
        if length(h2_stack) is 0 then
            give back "."
        end
        give back join(h2_stack, "/")
    end

    to paths_alias(h2_left, h2_right)
        give back CsvInspector.normalize_path(h2_left) is CsvInspector.normalize_path(h2_right)
    end

    to current_pid()
        set h2_text to ""
        try
            set h2_text to files.read("/proc/self/stat")
        catch error
            give back 0
        end
        set h2_words to split(h2_text, " ")
        if length(h2_words) is 0 then
            give back 0
        end
        give back math.floor(CsvInspector.to_number_or(h2_words[0], 0))
    end

    to default_lock_path(h2_path)
        if not is_text(h2_path) then
            give back ""
        end
        if trim(h2_path) is "" then
            give back ""
        end
        give back h2_path + DEFAULT_LOCK_SUFFIX
    end

    to new_session(h2_pid)
        give back to_text(h2_pid) + "-" + to_text(time.now().seconds)
    end

    to lock_payload(h2_pid, h2_session)
        give back {pid: h2_pid, session: h2_session, started_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"), app: APP_NAME, version: APP_VERSION}
    end

    to read_lock(h2_path)
        if not is_text(h2_path) or trim(h2_path) is "" then
            give back {ok: no, owner: nothing, message: "no lock path given"}
        end
        if files.exists(h2_path) is no then
            give back {ok: no, owner: nothing, message: "lock not found"}
        end
        set h2_text to ""
        try
            set h2_text to files.read(h2_path)
        catch error of Error h2_problem
            give back {ok: no, owner: nothing, message: "cannot read lock: " + h2_problem.message}
        end
        set h2_owner to nothing
        try
            set h2_owner to json.parse(trim(h2_text))
        catch error
            give back {ok: no, owner: nothing, message: "lock is not valid JSON"}
        end
        if not is_record(h2_owner) then
            give back {ok: no, owner: nothing, message: "lock payload is not an object"}
        end
        give back {ok: yes, owner: h2_owner, message: ""}
    end

    to pid_alive(h2_pid, h2_root)
        set h2_number to math.floor(CsvInspector.to_number_or(h2_pid, 0))
        if h2_number <= 0 then
            give back no
        end
        set h2_proc_root to h2_root
        if h2_root is nothing or trim(to_text(h2_root)) is "" then
            set h2_proc_root to "/proc"
        end
        give back files.exists(path.join(h2_proc_root, to_text(h2_number)))
    end

    to lock_stale(h2_path, h2_root)
        set h2_current to CsvInspector.read_lock(h2_path)
        if h2_current.ok is no then
            give back yes
        end
        set h2_owner_pid to math.floor(CsvInspector.to_number_or(h2_current.owner.pid, 0))
        if h2_owner_pid <= 0 then
            give back yes
        end
        give back not CsvInspector.pid_alive(h2_owner_pid, h2_root)
    end

    to acquire_lock(h2_path, h2_pid, h2_session, h2_root)
        if not is_text(h2_path) or trim(h2_path) is "" then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        set h2_stale to no
        if files.exists(h2_path) is yes then
            set h2_current to CsvInspector.read_lock(h2_path)
            if h2_current.ok is yes then
                set h2_owner_pid to math.floor(CsvInspector.to_number_or(h2_current.owner.pid, 0))
                if h2_owner_pid > 0 and h2_owner_pid is not h2_pid then
                    if CsvInspector.pid_alive(h2_owner_pid, h2_root) is yes then
                        give back {ok: no, acquired: no, stale: no, owner: h2_current.owner, message: "csv_inspector is already running (pid " + to_text(h2_owner_pid) + ")"}
                    end
                end
                if h2_owner_pid is not h2_pid then
                    set h2_stale to yes
                end
            else
                set h2_stale to yes
            end
        end
        set h2_payload to CsvInspector.lock_payload(h2_pid, h2_session)
        set h2_temporary to CsvInspector.unique_temp_path(h2_path, "lock")
        if h2_temporary is "" then
            give back {ok: no, acquired: no, stale: h2_stale, owner: h2_payload, message: "cannot choose a lock temporary path for " + h2_path}
        end
        try
            files.write(h2_temporary, json.stringify(h2_payload) + "\n")
            files.rename(h2_temporary, h2_path)
        catch error of Error h2_problem
            CsvInspector.remove_file_quiet(h2_temporary)
            give back {ok: no, acquired: no, stale: h2_stale, owner: h2_payload, message: "cannot write lock " + h2_path + ": " + h2_problem.message}
        end
        give back {ok: yes, acquired: yes, stale: h2_stale, owner: h2_payload, message: ""}
    end

    to acquire_lock_wait(h2_path, h2_pid, h2_session, h2_root, h2_timeout, h2_poll)
        set h2_wait to CsvInspector.to_number_or(h2_timeout, 0)
        if h2_wait <= 0 then
            give back CsvInspector.acquire_lock(h2_path, h2_pid, h2_session, h2_root)
        end
        if h2_wait > MAX_LOCK_WAIT then
            set h2_wait to MAX_LOCK_WAIT
        end
        set h2_interval to CsvInspector.to_number_or(h2_poll, 0.05)
        if h2_interval <= 0 then
            set h2_interval to 0.05
        end
        if h2_interval < MIN_LOCK_POLL then
            set h2_interval to MIN_LOCK_POLL
        end
        set h2_attempts to math.floor(h2_wait / h2_interval)
        if h2_attempts < 1 then
            set h2_attempts to 1
        end
        if h2_attempts > MAX_LOCK_ATTEMPTS then
            set h2_attempts to MAX_LOCK_ATTEMPTS
            set h2_interval to h2_wait / h2_attempts
        end
        set h2_result to CsvInspector.acquire_lock(h2_path, h2_pid, h2_session, h2_root)
        set h2_tries to 1
        while h2_result.acquired is no and h2_tries < h2_attempts
            if starts_with(to_text(h2_result.message), "cannot ") then
                give back h2_result
            end
            time.sleep(h2_interval)
            set h2_result to CsvInspector.acquire_lock(h2_path, h2_pid, h2_session, h2_root)
            set h2_tries to h2_tries + 1
        end
        if h2_result.acquired is no and h2_result.ok is no then
            set h2_result.message to h2_result.message + " (waited " + to_text(h2_wait) + "s)"
        end
        give back h2_result
    end

    to release_lock(h2_path, h2_pid)
        if not is_text(h2_path) or trim(h2_path) is "" then
            give back {ok: no, message: "no lock path given"}
        end
        if files.exists(h2_path) is no then
            give back {ok: yes, message: ""}
        end
        set h2_current to CsvInspector.read_lock(h2_path)
        if h2_current.ok is yes then
            set h2_owner_pid to math.floor(CsvInspector.to_number_or(h2_current.owner.pid, 0))
            if h2_owner_pid is not h2_pid then
                give back {ok: no, message: "lock is owned by pid " + to_text(h2_owner_pid)}
            end
        end
        try
            files.delete(h2_path)
        catch error of Error h2_problem
            give back {ok: no, message: "cannot remove lock " + h2_path + ": " + h2_problem.message}
        end
        give back {ok: yes, message: ""}
    end

    to release_lock_session(h2_path, h2_pid, h2_session)
        if not is_text(h2_path) or trim(h2_path) is "" then
            give back {ok: no, message: "no lock path given"}
        end
        if files.exists(h2_path) is no then
            give back {ok: yes, message: ""}
        end
        set h2_current to CsvInspector.read_lock(h2_path)
        if h2_current.ok is yes then
            set h2_owner_pid to math.floor(CsvInspector.to_number_or(h2_current.owner.pid, 0))
            if h2_owner_pid is not h2_pid then
                give back {ok: no, message: "lock is owned by pid " + to_text(h2_owner_pid)}
            end
            if h2_session is not nothing then
                set h2_wanted_session to trim(to_text(h2_session))
                if h2_wanted_session is not "" then
                    set h2_owner_session to trim(to_text(h2_current.owner.session))
                    if h2_owner_session is not h2_wanted_session then
                        give back {ok: no, message: "lock is owned by another session"}
                    end
                end
            end
        end
        try
            files.delete(h2_path)
        catch error of Error h2_problem
            give back {ok: no, message: "cannot remove lock " + h2_path + ": " + h2_problem.message}
        end
        give back {ok: yes, message: ""}
    end

    to count_keep_row(ck_row)
        set ci_count_state.index to ci_count_state.index + 1
        if ci_count_state.has_header is yes and ci_count_state.index is 1 then
            give back no
        end
        give back not CsvInspector.is_blank_row(ck_row)
    end

    to plain_count_options(po_options)
        if po_options.count_only is no then
            give back no
        end
        if po_options.errors_only is yes then
            give back no
        end
        if po_options.strict is yes then
            give back no
        end
        if po_options.snapshot_save is not nothing then
            give back no
        end
        if po_options.filters is not nothing and length(po_options.filters) > 0 then
            give back no
        end
        if po_options.sort_column is not nothing or po_options.unique_column is not nothing then
            give back no
        end
        if po_options.limit is not nothing or po_options.columns is not nothing then
            give back no
        end
        if po_options.offset is not nothing and CsvInspector.to_number_or(po_options.offset, 0) > 0 then
            give back no
        end
        give back yes
    end

    // ---- command runner ----------------------------------------------------
    to run_cli(h2_arguments)
        try
            give back CsvInspector.run_cli_inner(h2_arguments)
        catch error of Error h2_problem
            set h2_failure to "unexpected failure: " + to_text(h2_problem.message)
            console.error("Error: " + CsvInspector.escape_for_terminal(h2_failure))
            give back {ok: no, message: h2_failure, output: ""}
        end
    end

    to run_cli_inner(h2_arguments)
        set h2_parsed to CsvInspector.parse_arguments(h2_arguments)
        if h2_parsed.error is "help" then
            set h2_help_text to CsvInspector.usage()
            say h2_help_text
            give back {ok: yes, message: "", output: h2_help_text}
        end
        if h2_parsed.error is "version" then
            set h2_version_text to CsvInspector.version_text()
            say h2_version_text
            give back {ok: yes, message: "", output: h2_version_text}
        end
        if h2_parsed.error is not nothing then
            console.error("Error: " + CsvInspector.escape_for_terminal(h2_parsed.error))
            console.error(CsvInspector.usage())
            give back {ok: no, message: to_text(h2_parsed.error), output: ""}
        end
        set h2_options to h2_parsed.options
        set h2_table to nothing
        set h2_errors to []
        set h2_message to ""
        set h2_input_path to nothing
        if h2_options.snapshot_load is not nothing then
            set h2_input_path to h2_options.snapshot_load
            if h2_options.recover is no then
                set h2_loaded to CsvInspector.read_snapshot_file(h2_options.snapshot_load)
            else
                set h2_loaded to CsvInspector.load_or_recover_snapshot(h2_options.snapshot_load)
            end
            if h2_loaded.ok is no then
                console.error("Error: " + CsvInspector.escape_for_terminal(h2_loaded.message))
                give back {ok: no, message: h2_loaded.message, output: ""}
            end
            if h2_loaded.recovered is yes then
                console.error("Warning: recovered snapshot after error: " + CsvInspector.escape_for_terminal(h2_loaded.message))
            end
            set h2_table to h2_loaded.table
            set h2_loaded_delimiter to h2_loaded.payload.delimiter
            if h2_loaded_delimiter is nothing then
                set h2_loaded_delimiter to ","
            end
            set h2_loaded_header to h2_loaded.payload.has_header
            if h2_loaded_header is nothing then
                set h2_loaded_header to yes
            end
            set h2_meta to {source: to_text(h2_options.snapshot_load), delimiter: h2_loaded_delimiter, has_header: h2_loaded_header, saved_options: {}}
        else
            if h2_parsed.path is nothing then
                console.error("Error: No CSV file given.")
                give back {ok: no, message: "No CSV file given.", output: ""}
            end
            set h2_input_path to h2_parsed.path
            set h2_text to ""
            set h2_read_problem to nothing
            try
                set h2_text to files.read(h2_parsed.path)
            catch error of Error h2_problem
                set h2_read_problem to h2_problem.message
            end
            if h2_read_problem is not nothing then
                set h2_read_message to "cannot read " + to_text(h2_parsed.path) + ": " + to_text(h2_read_problem)
                console.error("Error: " + CsvInspector.escape_for_terminal(h2_read_message))
                give back {ok: no, message: CsvInspector.escape_for_terminal(h2_read_message), output: ""}
            end
            if CsvInspector.plain_count_options(h2_options) is yes then
                set ci_count_body to h2_text
                set ci_count_delimiter to CsvInspector.resolve_delimiter(h2_options.delimiter)
                if ci_count_delimiter is "auto" then
                    set ci_count_delimiter to CsvInspector.detect_delimiter(ci_count_body)
                end
                set ci_count_raw to []
                try
                    set ci_count_raw to CsvInspector.parse_raw_text(ci_count_body, ci_count_delimiter)
                catch error
                    set ci_count_raw to []
                end
                set ci_count_state.index to 0
                set ci_count_state.has_header to h2_options.has_header
                set ci_count_clean to filter(ci_count_raw, count_keep_row)
                set ci_count_text to to_text(length(ci_count_clean))
                say ci_count_text
                give back {ok: yes, message: "", output: ci_count_text}
            end
            set h2_parsed_table to CsvInspector.parse_with_options(h2_text, h2_options)
            if h2_parsed_table.ok is no then
                for each h2_error in h2_parsed_table.errors
                    console.error("Error: row " + CsvInspector.escape_for_terminal(h2_error.row) + ": " + CsvInspector.escape_for_terminal(h2_error.message))
                end
                give back {ok: no, message: h2_parsed_table.message, output: ""}
            end
            set h2_table to h2_parsed_table
            set h2_errors to h2_parsed_table.errors
            set h2_meta to {source: h2_parsed.path, delimiter: h2_parsed_table.delimiter, has_header: h2_options.has_header, saved_options: {}}
        end
        set h2_meta.saved_options to CsvInspector.snapshot_options(h2_options)
        set h2_meta.backup to CsvInspector.backup_wanted(h2_options)
        if h2_options.snapshot_save is not nothing then
            set h2_lock_path to h2_options.lock_path
            if h2_lock_path is nothing then
                set h2_lock_path to CsvInspector.default_lock_path(h2_options.snapshot_save)
            end
            if h2_options.use_lock is yes then
                set h2_alias to CsvInspector.paths_alias(h2_lock_path, h2_options.snapshot_save)
                if CsvInspector.paths_alias(h2_lock_path, h2_options.snapshot_save + ".bak") then
                    set h2_alias to yes
                end
                if h2_input_path is not nothing then
                    if CsvInspector.paths_alias(h2_lock_path, h2_input_path) then
                        set h2_alias to yes
                    end
                end
                if h2_alias is yes then
                    set h2_alias_message to "--lock must not match the snapshot, backup, or input path."
                    console.error("Error: " + h2_alias_message)
                    give back {ok: no, message: h2_alias_message, output: ""}
                end
            end
            set h2_pid to CsvInspector.current_pid()
            set h2_session to CsvInspector.new_session(h2_pid)
            if h2_options.use_lock is yes then
                set h2_acquired to CsvInspector.acquire_lock_wait(h2_lock_path, h2_pid, h2_session, "/proc", h2_options.lock_timeout, h2_options.lock_poll)
                if h2_acquired.acquired is no then
                    console.error("Error: " + CsvInspector.escape_for_terminal(h2_acquired.message))
                    give back {ok: no, message: h2_acquired.message, output: ""}
                end
            end
            set h2_saved to CsvInspector.save_snapshot(h2_options.snapshot_save, h2_table, h2_meta)
            if h2_options.use_lock is yes then
                set h2_released to CsvInspector.release_lock_session(h2_lock_path, h2_pid, h2_session)
                if h2_released.ok is no then
                    console.error("Warning: " + CsvInspector.escape_for_terminal(h2_released.message))
                end
            end
            if h2_saved.ok is no then
                console.error("Error: " + CsvInspector.escape_for_terminal(h2_saved.message))
                give back {ok: no, message: h2_saved.message, output: ""}
            end
        end
        if h2_options.errors_only is yes then
            set h2_error_text to CsvInspector.render_errors(h2_errors)
            say h2_error_text
            give back {ok: yes, message: h2_message, output: h2_error_text}
        end
        set h2_final to CsvInspector.transform_table(h2_table, h2_options)
        set h2_rendered to CsvInspector.render_output(h2_final, h2_options)
        say h2_rendered
        give back {ok: yes, message: h2_message, output: h2_rendered}
    end

    to main(f43_arguments)
        CsvInspector.run_cli(f43_arguments)
        give back nothing
    end

    export all
end
