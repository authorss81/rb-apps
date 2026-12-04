module CsvInspector

    constant DEFAULT_MAX_WIDTH to 24

    to parse(f0_text)
        set f0_ci_cleaned to CsvInspector.strip_bom(f0_text)
        set f0_ci_raw to csv.parse(f0_ci_cleaned)
        if length(f0_ci_raw) is 0 then
            give back {headers: [], rows: []}
        end
        set f0_ci_raw_headers to f0_ci_raw[0]
        set f0_ci_data_rows to []
        set f0_ci_i to 1
        while f0_ci_i < length(f0_ci_raw)
            if CsvInspector.is_blank_row(f0_ci_raw[f0_ci_i]) is no then
                append("f0_ci_data_rows", f0_ci_raw[f0_ci_i])
            end
            set f0_ci_i to f0_ci_i + 1
        end
        set f0_ci_width to length(f0_ci_raw_headers)
        for each f0_row in f0_ci_data_rows
            if length(f0_row) > f0_ci_width then
                set f0_ci_width to length(f0_row)
            end
        end
        set f0_ci_headers to CsvInspector.normalize_headers(f0_ci_raw_headers, f0_ci_width)
        set f0_ci_rows to []
        for each f0_row in f0_ci_data_rows
            append("f0_ci_rows", CsvInspector.normalize_row(f0_row, f0_ci_width))
        end
        give back {headers: f0_ci_headers, rows: f0_ci_rows}
    end

    to load(f1_path)
        give back CsvInspector.parse(files.read(f1_path))
    end

    to strip_bom(f2_text)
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
            append("f4_ci_headers", CsvInspector.unique_header(f4_ci_headers, f4_ci_candidate))
            set f4_ci_i to f4_ci_i + 1
        end
        give back f4_ci_headers
    end

    to unique_header(f5_ci_headers, f5_ci_candidate)
        set f5_ci_name to f5_ci_candidate
        set f5_ci_suffix to 2
        while CsvInspector.header_taken(f5_ci_headers, f5_ci_name)
            set f5_ci_name to f5_ci_candidate + "_" + to_text(f5_ci_suffix)
            set f5_ci_suffix to f5_ci_suffix + 1
        end
        give back f5_ci_name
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
        for each f11_row in f11_ci_table.rows
            set f11_ci_out to []
            for each f11_ci_index in f11_ci_indexes
                append("f11_ci_out", CsvInspector.cell(f11_row, f11_ci_index))
            end
            append("f11_ci_rows", f11_ci_out)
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
        set f13_ci_count to CsvInspector.to_number_or(f13_ci_limit, 0)
        set f13_ci_out to []
        set f13_ci_i to 0
        while f13_ci_i < length(f13_ci_table.rows) and f13_ci_i < f13_ci_count
            append("f13_ci_out", f13_ci_table.rows[f13_ci_i])
            set f13_ci_i to f13_ci_i + 1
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
        for each f14_row in f14_ci_table.rows
            if CsvInspector.row_matches(CsvInspector.cell(f14_row, f14_ci_index), f14_ci_op, f14_ci_wanted) then
                append("f14_ci_out", f14_row)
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
        set f21_ci_out to []
        for each f21_row in f21_ci_table.rows
            set f21_ci_next_rows to []
            set f21_ci_placed to no
            for each f21_existing in f21_ci_out
                if f21_ci_placed is no then
                    set f21_ci_order to CsvInspector.compare_rows_for_sort(f21_existing, f21_row, f21_ci_index, f21_ci_descending_flag)
                    if f21_ci_order <= 0 then
                        append("f21_ci_next_rows", f21_existing)
                    else
                        append("f21_ci_next_rows", f21_row)
                        append("f21_ci_next_rows", f21_existing)
                        set f21_ci_placed to yes
                    end
                else
                    append("f21_ci_next_rows", f21_existing)
                end
            end
            if f21_ci_placed is no then
                append("f21_ci_next_rows", f21_row)
            end
            set f21_ci_out to f21_ci_next_rows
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
            set f25_ci_result.min to f25_ci_sorted[0]
            set f25_ci_result.max to f25_ci_sorted[length(f25_ci_sorted) - 1]
            set f25_ci_result.sum to f25_ci_total
            set f25_ci_result.mean to f25_ci_mean_value
            set f25_ci_result.median to CsvInspector.median_of_sorted(f25_ci_sorted)
            set f25_ci_result.variance to f25_ci_variance_value
            set f25_ci_result.stddev to sqrt(f25_ci_variance_value)
        end
        if length(f25_ci_counter.counts) > 0 then
            set f25_ci_common to collections.most_common(f25_ci_counter)
            set f25_ci_result.top to f25_ci_common[0][0]
            set f25_ci_result.top_count to f25_ci_common[0][1]
        end
        give back f25_ci_result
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
        give back (f26_ci_sorted[f26_ci_lower] + f26_ci_sorted[f26_ci_upper]) / 2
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
        set f32_ci_out to to_text(f32_ci_value)
        set f32_ci_out to text.replace(f32_ci_out, "\r", " ")
        set f32_ci_out to text.replace(f32_ci_out, "\n", " ")
        set f32_ci_out to text.replace(f32_ci_out, "\t", " ")
        give back f32_ci_out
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
        set f38_ci_rounded to round(f38_ci_value * 10000) / 10000
        give back to_text(f38_ci_rounded)
    end

    to inspect_text(f39_text, f39_ci_options)
        set f39_ci_opts to f39_ci_options
        if f39_ci_opts is nothing then
            set f39_ci_opts to {}
        end
        set f39_ci_table to CsvInspector.parse(f39_text)
        if f39_ci_opts.filters is not nothing then
            set f39_ci_table to CsvInspector.apply_filters(f39_ci_table, f39_ci_opts.filters)
        end
        if f39_ci_opts.filter_column is not nothing then
            set f39_ci_operator to f39_ci_opts.filter_operator
            if f39_ci_operator is nothing then
                set f39_ci_operator to "equals"
            end
            set f39_ci_table to CsvInspector.filter_rows(f39_ci_table, f39_ci_opts.filter_column, f39_ci_operator, f39_ci_opts.filter_value)
        end
        if f39_ci_opts.sort_column is not nothing then
            set f39_ci_descending to f39_ci_opts.descending
            if f39_ci_descending is nothing then
                set f39_ci_descending to no
            end
            set f39_ci_table to CsvInspector.sort_rows(f39_ci_table, f39_ci_opts.sort_column, f39_ci_descending)
        end
        if f39_ci_opts.limit is not nothing then
            set f39_ci_table to CsvInspector.limit_rows(f39_ci_table, f39_ci_opts.limit)
        end
        if f39_ci_opts.columns is not nothing then
            set f39_ci_table to CsvInspector.select_columns(f39_ci_table, f39_ci_opts.columns)
        end
        set f39_ci_width to f39_ci_opts.max_width
        if f39_ci_width is nothing then
            set f39_ci_width to DEFAULT_MAX_WIDTH
        end
        set f39_ci_body to CsvInspector.render_with_width(f39_ci_table, f39_ci_width)
        if f39_ci_opts.show_stats is yes then
            give back f39_ci_body + "\n\n" + CsvInspector.render_stats(f39_ci_table)
        end
        give back f39_ci_body
    end

    to inspect_file(f40_path, f40_ci_options)
        give back CsvInspector.inspect_text(files.read(f40_path), f40_ci_options)
    end

    to usage()
        set f41_ci_lines to [
            "Usage: rb run src/main.rb <file.csv> [options]",
            "  --columns a,b        show only these columns",
            "  --filter col op val  keep rows matching a column filter",
            "  --sort col           sort rows by a column",
            "  --desc               sort descending",
            "  --limit n            show at most n rows",
            "  --stats              print a stats summary",
            "  --max-width n        cap each rendered column width",
            "  --help               show this help"
        ]
        give back text.join(f41_ci_lines, "\n")
    end

    to parse_arguments(f42_arguments)
        set f42_ci_result to {path: nothing, options: nothing, error: nothing}
        set f42_ci_options to {filters: []}
        if length(f42_arguments) is 0 then
            set f42_ci_result.error to "No CSV file given."
            give back f42_ci_result
        end
        set f42_ci_first to f42_arguments[0]
        if f42_ci_first is "--help" or f42_ci_first is "-h" then
            set f42_ci_result.error to "help"
            give back f42_ci_result
        end
        set f42_ci_result.path to f42_ci_first
        set f42_ci_filters to []
        set f42_ci_i to 1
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
            else if f42_ci_argument is "--help" or f42_ci_argument is "-h" then
                set f42_ci_result.error to "help"
                give back f42_ci_result
            else
                set f42_ci_result.error to "Unknown option: " + f42_ci_argument
                give back f42_ci_result
            end
        end
        if length(f42_ci_filters) > 0 then
            set f42_ci_options.filters to f42_ci_filters
        end
        set f42_ci_result.options to f42_ci_options
        give back f42_ci_result
    end

    to main(f43_arguments)
        set f43_ci_parsed to CsvInspector.parse_arguments(f43_arguments)
        if f43_ci_parsed.error is "help" then
            say CsvInspector.usage()
            give back nothing
        end
        if f43_ci_parsed.error is not nothing then
            console.error("Error: " + to_text(f43_ci_parsed.error))
            console.error(CsvInspector.usage())
            give back nothing
        end
        set f43_ci_failed to no
        set f43_ci_output to ""
        try
            set f43_ci_output to CsvInspector.inspect_file(f43_ci_parsed.path, f43_ci_parsed.options)
        catch f43_error
            set f43_ci_failed to yes
            console.error("Error: " + to_text(f43_error))
        end
        if f43_ci_failed is no then
            say f43_ci_output
        end
        give back nothing
    end

    export all
end
