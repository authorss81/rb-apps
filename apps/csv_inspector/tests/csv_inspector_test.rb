test "parse reads headers and rows"
    import CsvInspector
    set table to CsvInspector.parse("name,age,city\nAlice,30,Paris\nBob,25,London\n")
    expect table.headers to be ["name", "age", "city"]
    expect length(table.rows) to be 2
    expect table.rows[0][0] to be "Alice"
    expect table.rows[1][2] to be "London"
end

test "parse handles empty and header only input"
    import CsvInspector
    set empty to CsvInspector.parse("")
    expect empty.headers to be []
    expect empty.rows to be []
    set header_only to CsvInspector.parse("a,b\n")
    expect header_only.headers to be ["a", "b"]
    expect header_only.rows to be []
end

test "parse normalizes blank duplicate and ragged columns"
    import CsvInspector
    set table to CsvInspector.parse(",A,a,A\n1,2,3,4\n")
    expect table.headers to be ["column_1", "A", "a_2", "A_3"]
    expect table.rows[0] to be ["1", "2", "3", "4"]
    set ragged to CsvInspector.parse("a,b\n1\n2,3,4\n")
    expect ragged.headers to be ["a", "b", "column_3"]
    expect ragged.rows[0] to be ["1", "", ""]
    expect ragged.rows[1] to be ["2", "3", "4"]
end

test "parse skips blank rows and strips a byte order mark"
    import CsvInspector
    set table to CsvInspector.parse("\uFEFFname,age\n\nAlice,30\n,\n")
    expect table.headers to be ["name", "age"]
    expect length(table.rows) to be 1
    expect table.rows[0] to be ["Alice", "30"]
end

test "parse keeps quoted commas and newlines"
    import CsvInspector
    set table to CsvInspector.parse("a,b\n\"x,y\",\"line1\nline2\"\n")
    expect table.rows[0][0] to be "x,y"
    expect table.rows[0][1] to be "line1\nline2"
end

test "column lookup is case insensitive and values preserve order"
    import CsvInspector
    set table to CsvInspector.parse("Name,Age\nAlice,30\nBob,25\n")
    expect CsvInspector.column_index(table, "name") to be 0
    expect CsvInspector.column_index(table, "AGE") to be 1
    expect CsvInspector.column_index(table, "missing") is nothing to be yes
    expect CsvInspector.column_values(table, "age") to be ["30", "25"]
    expect CsvInspector.column_values(table, "missing") to be []
end

test "select columns keeps the requested order and rejects unknown names"
    import CsvInspector
    set table to CsvInspector.parse("name,age,city\nAlice,30,Paris\nBob,25,London\n")
    set selected to CsvInspector.select_columns(table, ["city", "name"])
    expect selected.ok to be yes
    expect selected.headers to be ["city", "name"]
    expect selected.rows[0] to be ["Paris", "Alice"]
    expect selected.rows[1] to be ["London", "Bob"]
    set text_selected to CsvInspector.select_columns(table, "name, city, nope")
    expect text_selected.ok to be no
    expect length(text_selected.rows) to be 0
    expect contains(text_selected.message, "unknown column") to be yes
end

test "limit rows keeps the first rows"
    import CsvInspector
    set table to CsvInspector.parse("a\n1\n2\n3\n")
    set limited to CsvInspector.limit_rows(table, 2)
    expect length(limited.rows) to be 2
    expect limited.rows[0] to be ["1"]
    expect limited.rows[1] to be ["2"]
    expect length(CsvInspector.limit_rows(table, 99).rows) to be 3
end

test "filter equals is case insensitive and numeric aware"
    import CsvInspector
    set table to CsvInspector.parse("name,age,city\nAlice,30,Paris\nBob,25,London\nCara,,Berlin\nDan,40,Paris\nEve,35,\n")
    set paris to CsvInspector.filter_rows(table, "city", "equals", "paris")
    expect length(paris.rows) to be 2
    expect paris.rows[0][0] to be "Alice"
    expect paris.rows[1][0] to be "Dan"
    set age to CsvInspector.filter_rows(table, "age", "=", "030")
    expect length(age.rows) to be 1
    expect age.rows[0][0] to be "Alice"
end

test "filter not equals and text operators work"
    import CsvInspector
    set table to CsvInspector.parse("name,age,city\nAlice,30,Paris\nBob,25,London\nCara,,Berlin\nDan,40,Paris\nEve,35,\n")
    set not_paris to CsvInspector.filter_rows(table, "city", "not equals", "Paris")
    expect length(not_paris.rows) to be 3
    set contains_a to CsvInspector.filter_rows(table, "name", "contains", "A")
    expect length(contains_a.rows) to be 3
    set starts_a to CsvInspector.filter_rows(table, "name", "starts with", "a")
    expect length(starts_a.rows) to be 1
    set ends_on to CsvInspector.filter_rows(table, "city", "ends with", "ON")
    expect length(ends_on.rows) to be 1
    expect ends_on.rows[0][0] to be "Bob"
end

test "filter numeric comparisons and empty checks work"
    import CsvInspector
    set table to CsvInspector.parse("name,age,city\nAlice,30,Paris\nBob,25,London\nCara,,Berlin\nDan,40,Paris\nEve,35,\n")
    expect length(CsvInspector.filter_rows(table, "age", ">", "30").rows) to be 2
    expect length(CsvInspector.filter_rows(table, "age", ">=", "35").rows) to be 2
    expect length(CsvInspector.filter_rows(table, "age", "<", "30").rows) to be 1
    expect length(CsvInspector.filter_rows(table, "age", "<=", "30").rows) to be 2
    expect length(CsvInspector.filter_rows(table, "age", "empty", "").rows) to be 1
    expect length(CsvInspector.filter_rows(table, "age", "not empty", "").rows) to be 4
    expect length(CsvInspector.filter_rows(table, "age", "greater than or equal to", "40").rows) to be 1
end

test "filter unknown column fails closed"
    import CsvInspector
    set table to CsvInspector.parse("a\n1\n2\n")
    set filtered to CsvInspector.filter_rows(table, "nope", "equals", "1")
    expect filtered.ok to be no
    expect length(filtered.rows) to be 0
    expect contains(filtered.message, "unknown column") to be yes
end

test "apply filters combines conditions with and"
    import CsvInspector
    set table to CsvInspector.parse("name,age,city\nAlice,30,Paris\nBob,25,London\nCara,,Berlin\nDan,40,Paris\nEve,35,\n")
    set filters to [{column: "city", operator: "equals", value: "Paris"}, {column: "age", operator: ">", value: "35"}]
    set filtered to CsvInspector.apply_filters(table, filters)
    expect length(filtered.rows) to be 1
    expect filtered.rows[0][0] to be "Dan"
end

test "sort rows ascending is numeric and puts blanks last"
    import CsvInspector
    set table to CsvInspector.parse("name,age\nAlice,30\nBob,25\nCara,\nDan,40\nEve,35\n")
    set sorted to CsvInspector.sort_rows(table, "age", no)
    expect sorted.rows[0][0] to be "Bob"
    expect sorted.rows[1][0] to be "Alice"
    expect sorted.rows[2][0] to be "Eve"
    expect sorted.rows[3][0] to be "Dan"
    expect sorted.rows[4][0] to be "Cara"
end

test "sort rows descending is numeric and keeps blanks last"
    import CsvInspector
    set table to CsvInspector.parse("name,age\nAlice,30\nBob,25\nCara,\nDan,40\nEve,35\n")
    set sorted to CsvInspector.sort_rows(table, "age", yes)
    expect sorted.rows[0][0] to be "Dan"
    expect sorted.rows[1][0] to be "Eve"
    expect sorted.rows[2][0] to be "Alice"
    expect sorted.rows[3][0] to be "Bob"
    expect sorted.rows[4][0] to be "Cara"
end

test "sort rows is stable for equal values and case insensitive for text"
    import CsvInspector
    set table to CsvInspector.parse("name,score\nBob,80\nAlice,90\nEve,80\nDan,100\nCara,70\n")
    set sorted to CsvInspector.sort_rows(table, "score", yes)
    expect sorted.rows[0][0] to be "Dan"
    expect sorted.rows[1][0] to be "Alice"
    expect sorted.rows[2][0] to be "Bob"
    expect sorted.rows[3][0] to be "Eve"
    expect sorted.rows[4][0] to be "Cara"
    set by_name to CsvInspector.sort_rows(table, "name", no)
    expect by_name.rows[0][0] to be "Alice"
    expect by_name.rows[1][0] to be "Bob"
    expect by_name.rows[2][0] to be "Cara"
    expect by_name.rows[3][0] to be "Dan"
    expect by_name.rows[4][0] to be "Eve"
end

test "sort unknown column fails closed"
    import CsvInspector
    set table to CsvInspector.parse("a\n2\n1\n")
    set sorted to CsvInspector.sort_rows(table, "nope", no)
    expect sorted.ok to be no
    expect length(sorted.rows) to be 0
    expect contains(sorted.message, "unknown column") to be yes
end

test "stats summarize numeric and text columns"
    import CsvInspector
    set table to CsvInspector.parse("name,age,score,city\nAlice,30,90,Paris\nBob,25,80,London\nCara,,70,Berlin\nDan,40,100,Paris\nEve,35,80,\n")
    set age to CsvInspector.stats_for_column(table, "age")
    expect age.name to be "age"
    expect age.count to be 5
    expect age.present to be 4
    expect age.missing to be 1
    expect age.numeric to be 4
    expect age.distinct to be 4
    expect age.min to be 25
    expect age.max to be 40
    expect age.sum to be 130
    expect age.mean to be 32.5
    expect age.median to be 32.5
    expect age.variance to be 31.25
    expect age.stddev to be sqrt(31.25)
    set score to CsvInspector.stats_for_column(table, "score")
    expect score.numeric to be 5
    expect score.sum to be 420
    expect score.mean to be 84
    expect score.median to be 80
    expect score.variance to be 104
    expect score.stddev to be sqrt(104)
    expect score.distinct to be 4
    expect score.top to be "80"
    expect score.top_count to be 2
    set city to CsvInspector.stats_for_column(table, "city")
    expect city.numeric to be 0
    expect city.present to be 4
    expect city.missing to be 1
    expect city.distinct to be 3
    expect city.min is nothing to be yes
    expect city.max is nothing to be yes
    expect city.mean is nothing to be yes
    expect city.top to be "Paris"
    expect city.top_count to be 2
    expect CsvInspector.stats_for_column(table, "nope") is nothing to be yes
end

test "stats returns one record per column in header order"
    import CsvInspector
    set table to CsvInspector.parse("a,b\n1,x\n2,y\n")
    set summary to CsvInspector.stats(table)
    expect length(summary) to be 2
    expect summary[0].name to be "a"
    expect summary[1].name to be "b"
    expect summary[0].numeric to be 2
    expect summary[1].numeric to be 0
end

test "render draws an aligned table"
    import CsvInspector
    set table to CsvInspector.parse("a,b\n1,22\n")
    expect CsvInspector.render(table) to be "a | b \n--+---\n1 | 22"
    set empty to CsvInspector.parse("a,b\n")
    expect CsvInspector.render(empty) to be "a | b\n--+--\n(no rows)"
end

test "render truncates wide cells and sanitizes control characters"
    import CsvInspector
    set table to CsvInspector.parse("long\nabcdefghij\n")
    expect CsvInspector.render_with_width(table, 6) to be "long  \n------\nabc..."
    set multiline to CsvInspector.parse("a\n\"x\ny\"\n")
    expect CsvInspector.render(multiline) to be "a  \n---\nx y"
end

test "render stats prints a summary table"
    import CsvInspector
    set table to CsvInspector.parse("age\n30\n40\n")
    set rendered to CsvInspector.render_stats(table)
    expect contains(rendered, "column") to be yes
    expect contains(rendered, "mean") to be yes
    expect contains(rendered, "35") to be yes
end

test "inspect text applies filters sort limit columns and stats"
    import CsvInspector
    set table to "name,age,city\nAlice,30,Paris\nBob,25,London\nCara,,Berlin\nDan,40,Paris\nEve,35,\n"
    set options to {filters: [{column: "city", operator: "equals", value: "Paris"}], sort_column: "age", descending: yes, limit: 1, columns: "name,age", show_stats: yes, max_width: 10}
    set rendered to CsvInspector.inspect_text(table, options)
    expect contains(rendered, "Dan") to be yes
    expect contains(rendered, "Alice") to be no
    expect contains(rendered, "city") to be no
    expect contains(rendered, "mean") to be yes
end

test "inspect text accepts single filter fields and defaults"
    import CsvInspector
    set table to "name,age\nAlice,30\nBob,25\n"
    set rendered to CsvInspector.inspect_text(table, {filter_column: "name", filter_value: "bob"})
    expect contains(rendered, "Bob") to be yes
    expect contains(rendered, "Alice") to be no
    set plain to CsvInspector.inspect_text(table, nothing)
    expect contains(plain, "Alice") to be yes
    expect contains(plain, "Bob") to be yes
end

test "load and inspect file read csv text from disk"
    import CsvInspector
    import uuid
    set path to "tests/csv_inspector_tmp_" + text.replace(uuid.generate(), "-", "") + ".csv"
    files.write(path, "name,age\nAlice,30\nBob,25\n")
    set loaded to CsvInspector.load(path)
    expect loaded.headers to be ["name", "age"]
    expect length(loaded.rows) to be 2
    set rendered to CsvInspector.inspect_file(path, {sort_column: "age", columns: "name"})
    expect contains(rendered, "Bob") to be yes
    expect contains(rendered, "Alice") to be yes
    files.delete(path)
end

test "parse arguments reads the cli shape"
    import CsvInspector
    set parsed to CsvInspector.parse_arguments(["data.csv", "--filter", "age", ">", "30", "--sort", "name", "--desc", "--columns", "name,age", "--limit", "5", "--stats", "--max-width", "12"])
    expect parsed.error is nothing to be yes
    expect parsed.path to be "data.csv"
    expect parsed.options.sort_column to be "name"
    expect parsed.options.descending to be yes
    expect parsed.options.columns to be "name,age"
    expect parsed.options.limit to be 5
    expect parsed.options.show_stats to be yes
    expect parsed.options.max_width to be 12
    expect length(parsed.options.filters) to be 1
    expect parsed.options.filters[0].column to be "age"
    expect parsed.options.filters[0].operator to be ">"
    expect parsed.options.filters[0].value to be "30"
end

test "parse arguments reports help and invalid input"
    import CsvInspector
    expect CsvInspector.parse_arguments([]).error to be "No CSV file given."
    expect CsvInspector.parse_arguments(["--help"]).error to be "help"
    expect CsvInspector.parse_arguments(["data.csv", "--nope"]).error to be "Unknown option: --nope"
    expect CsvInspector.parse_arguments(["data.csv", "--sort"]).error to be "--sort needs a column."
    expect CsvInspector.parse_arguments(["data.csv", "--filter", "a"]).error to be "--filter needs a column, an operator and a value."
end

test "usage names every option"
    import CsvInspector
    set help to CsvInspector.usage()
    expect contains(help, "--columns") to be yes
    expect contains(help, "--filter") to be yes
    expect contains(help, "--sort") to be yes
    expect contains(help, "--stats") to be yes
end
