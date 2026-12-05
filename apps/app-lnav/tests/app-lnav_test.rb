test "plain log lines expose timestamp level logger message and fields"
    import app_lnav_core
    set text to "2026-01-02 03:04:05,123 INFO api: started id=7 user=alice\n2026-01-02 03:04:06,001 ERROR api: failed code=500\n"
    set entries to app_lnav_core.ln_parse_log(text, "app.log")
    expect length(entries) to be 2
    expect entries[0].number to be 1
    expect entries[0].source to be "app.log"
    expect entries[0].timestamp to be "2026-01-02 03:04:05,123"
    expect entries[0].level to be "INFO"
    expect entries[0].logger to be "api"
    expect entries[0].message to be "started id=7 user=alice"
    expect app_lnav_core.ln_entry_field(entries[0], "user") to be "alice"
    expect app_lnav_core.ln_entry_field(entries[0], "id") to be "7"
    expect app_lnav_core.ln_entry_field(entries[0], "level") to be "INFO"
    expect app_lnav_core.ln_entry_field(entries[0], "line") to be "1"
    expect app_lnav_core.ln_entry_field(entries[0], "raw") to be "2026-01-02 03:04:05,123 INFO api: started id=7 user=alice"
end

test "bracket levels syslog stamps time-only stamps and fallbacks parse"
    import app_lnav_core
    set entries to app_lnav_core.ln_parse_log("2026-01-02 03:04:05 [ERROR] db - boom\nJan  2 03:04:05 host app: message\n03:04:05 [WARN] worker: slow\njust a plain line\n", "")
    expect entries[0].level to be "ERROR"
    expect entries[0].logger to be "db"
    expect entries[0].message to be "boom"
    expect entries[1].timestamp to be "Jan  2 03:04:05"
    expect entries[1].level to be "UNKNOWN"
    expect entries[2].timestamp to be "03:04:05"
    expect entries[2].level to be "WARN"
    expect entries[2].logger to be "worker"
    expect entries[3].timestamp to be ""
    expect entries[3].level to be "UNKNOWN"
    expect entries[3].message to be "just a plain line"
end

test "level aliases normalize to a small canonical set"
    import app_lnav_core
    expect app_lnav_core.ln_normalize_level("warning") to be "WARN"
    expect app_lnav_core.ln_normalize_level("ERR") to be "ERROR"
    expect app_lnav_core.ln_normalize_level("crit") to be "CRITICAL"
    expect app_lnav_core.ln_normalize_level("emergency") to be "FATAL"
    expect app_lnav_core.ln_normalize_level(" information ") to be "INFO"
    expect app_lnav_core.ln_normalize_level("verbose") to be "UNKNOWN"
    expect app_lnav_core.ln_normalize_levels("error, WARNING,error,nope") to be ["ERROR", "WARN"]
end

test "json log lines extract standard keys and preserve extra fields"
    import app_lnav_core
    set line to "{\"timestamp\":\"2026-01-02T03:04:09Z\",\"level\":\"warning\",\"service\":\"db\",\"message\":\"pool exhausted\",\"user\":\"alice\",\"retries\":3,\"context\":{\"pool\":\"main\"}}"
    set entries to app_lnav_core.ln_parse_log(line, "api.json")
    expect length(entries) to be 1
    expect entries[0].timestamp to be "2026-01-02T03:04:09Z"
    expect entries[0].level to be "WARN"
    expect entries[0].logger to be "db"
    expect entries[0].message to be "pool exhausted"
    expect app_lnav_core.ln_entry_field(entries[0], "user") to be "alice"
    expect app_lnav_core.ln_entry_field(entries[0], "retries") to be "3"
    expect contains(app_lnav_core.ln_entry_field(entries[0], "context"), "main") to be yes
    expect length(entries[0].fields) to be 3
    expect entries[0].fields[0].key to be "context"
    expect entries[0].fields[1].key to be "retries"
    expect entries[0].fields[2].key to be "user"
end

test "line splitting keeps interior blanks and drops a trailing newline"
    import app_lnav_core
    expect app_lnav_core.ln_split_lines("a\r\nb\r\n") to be ["a", "b"]
    expect app_lnav_core.ln_split_lines("a\n\nb") to be ["a", "", "b"]
    expect app_lnav_core.ln_split_lines("") to be []
    expect length(app_lnav_core.ln_parse_log("", "")) to be 0
end

test "level text regex and logger filters combine with and"
    import app_lnav_core
    set entries to app_lnav_core.ln_parse_log("2026-01-02 03:04:01,000 INFO api: alpha\n2026-01-02 03:04:02,000 WARN api: beta id=2\n2026-01-02 03:04:03,000 ERROR db: gamma id=3\n2026-01-02 03:04:04,000 ERROR api: delta id=4\n", "")
    set by_level to app_lnav_core.ln_filter_entries(entries, {levels: ["ERROR"]})
    expect length(by_level) to be 2
    set by_text to app_lnav_core.ln_filter_entries(entries, {texts: ["BETA", "api"]})
    expect length(by_text) to be 1
    expect by_text[0].message to be "beta id=2"
    set by_regex to app_lnav_core.ln_filter_entries(entries, {regex: "id=[34]"})
    expect length(by_regex) to be 2
    set by_logger to app_lnav_core.ln_filter_entries(entries, {logger: "DB"})
    expect length(by_logger) to be 1
    set combined to app_lnav_core.ln_filter_entries(entries, {levels: ["ERROR"], texts: ["api"], field_filters: [{name: "id", operator: ">=", value: "4"}]})
    expect length(combined) to be 1
    expect combined[0].message to be "delta id=4"
end

test "time invert limit and field operators filter deterministically"
    import app_lnav_core
    set entries to app_lnav_core.ln_parse_log("2026-01-02 03:00:00,000 INFO api: one id=1\n2026-01-02 04:00:00,000 WARN api: two id=2\n2026-01-02 05:00:00,000 ERROR api: three id=3\n", "")
    set window to app_lnav_core.ln_filter_entries(entries, {since: "2026-01-02 03:30", before: "2026-01-02 05:00"})
    expect length(window) to be 1
    expect window[0].level to be "WARN"
    set inverted to app_lnav_core.ln_filter_entries(entries, {levels: ["ERROR"], invert: yes})
    expect length(inverted) to be 2
    set limited to app_lnav_core.ln_filter_entries(entries, {limit: 2})
    expect length(limited) to be 2
    expect app_lnav_core.ln_field_operator("Hello", "contains", "ell") to be yes
    expect app_lnav_core.ln_field_operator("Hello", "starts with", "he") to be yes
    expect app_lnav_core.ln_field_operator("Hello", "ends with", "lo") to be yes
    expect app_lnav_core.ln_field_operator("10", ">", "9") to be yes
    expect app_lnav_core.ln_field_operator("", "empty", "") to be yes
    expect app_lnav_core.ln_field_operator("x", "not equals", "y") to be yes
end

test "highlighting is opt-in and maps severity colors"
    import app_lnav_core
    expect app_lnav_core.ln_highlight("boom", "ERROR", no) to be "boom"
    set colored to app_lnav_core.ln_highlight("boom", "ERROR", yes)
    expect contains(colored, "boom") to be yes
    expect starts_with(colored, "\u001b[1;31m") to be yes
    expect ends_with(colored, "\u001b[0m") to be yes
    expect app_lnav_core.ln_level_color("FATAL") to be "\u001b[1;35m"
    expect app_lnav_core.ln_level_color("DEBUG") to be "\u001b[1;36m"
    expect app_lnav_core.ln_level_color("UNKNOWN") to be ""
    set entry to {number: 1, raw: "a", timestamp: "", level: "INFO", logger: "", message: "x", fields: [], source: ""}
    expect app_lnav_core.ln_highlight_entry(entry, no) to be "a"
end

test "rendering formats entries and handles raw and empty views"
    import app_lnav_core
    set entries to app_lnav_core.ln_parse_log("2026-01-02 03:04:05,123 INFO api: hello\n2026-01-02 03:04:06,001 ERROR db: bad\n", "app.log")
    set rendered to app_lnav_core.ln_render(entries, {numbers: yes, color: no, show_source: yes})
    expect contains(rendered, "app.log") to be yes
    expect contains(rendered, "INFO") to be yes
    expect contains(rendered, "api:") to be yes
    expect contains(rendered, "hello") to be yes
    expect contains(rendered, "ERROR") to be yes
    set raw to app_lnav_core.ln_render(entries, {raw: yes, color: no})
    expect raw to be "2026-01-02 03:04:05,123 INFO api: hello\n2026-01-02 03:04:06,001 ERROR db: bad"
    set no_numbers to app_lnav_core.ln_format_entry(entries[0], {numbers: no, color: no})
    expect starts_with(no_numbers, "2026-01-02") to be yes
    expect app_lnav_core.ln_render([], nothing) to be "(no matching log lines)"
end

test "stats summarize totals levels errors warnings and time bounds"
    import app_lnav_core
    set entries to app_lnav_core.ln_parse_log("2026-01-02 03:00:00,000 INFO api: one\n2026-01-02 04:00:00,000 WARN api: two\n2026-01-02 05:00:00,000 ERROR api: three\n2026-01-02 06:00:00,000 ERROR api: four\n", "")
    set stats to app_lnav_core.ln_stats(entries)
    expect stats.total to be 4
    expect stats.errors to be 2
    expect stats.warnings to be 1
    expect stats.first to be "2026-01-02 03:00:00,000"
    expect stats.last to be "2026-01-02 06:00:00,000"
    expect stats.levels[0].name to be "ERROR"
    expect stats.levels[0].count to be 2
    expect contains(app_lnav_core.ln_render_stats(stats), "total: 4") to be yes
end

test "sql parser reads select where group order and limit clauses"
    import app_lnav_core
    set parsed to app_lnav_core.ln_sql_parse("SELECT level, count(*) AS n FROM logs WHERE level = 'ERROR' GROUP BY level ORDER BY n DESC, level ASC LIMIT 5")
    expect parsed.ok to be yes
    expect length(parsed.query.items) to be 2
    expect parsed.query.items[0].kind to be "column"
    expect parsed.query.items[1].kind to be "aggregate"
    expect parsed.query.items[1].name to be "count"
    expect parsed.query.items[1].alias to be "n"
    expect parsed.query.where.kind to be "compare"
    expect parsed.query.group_by to be ["level"]
    expect length(parsed.query.order_by) to be 2
    expect parsed.query.order_by[0].column to be "n"
    expect parsed.query.order_by[0].descending to be yes
    expect parsed.query.order_by[1].descending to be no
    expect parsed.query.limit to be 5
end

test "sql parser rejects missing clauses bad literals and stray tokens"
    import app_lnav_core
    expect app_lnav_core.ln_sql_parse("SELECT * logs").ok to be no
    expect app_lnav_core.ln_sql_parse("SELECT FROM logs").ok to be no
    expect app_lnav_core.ln_sql_parse("SELECT * FROM").ok to be no
    expect app_lnav_core.ln_sql_parse("SELECT * FROM logs WHERE").ok to be no
    expect app_lnav_core.ln_sql_parse("SELECT * FROM logs LIMIT -1").ok to be no
    expect app_lnav_core.ln_sql_parse("SELECT * FROM logs LIMIT nope").ok to be no
    expect app_lnav_core.ln_sql_parse("SELECT * FROM logs GARBAGE").ok to be no
    expect app_lnav_core.ln_sql_parse("SELECT * FROM logs WHERE message = 'oops").ok to be no
    expect contains(app_lnav_core.ln_sql_parse("SELECT * logs").message, "FROM") to be yes
end

test "sql select star and explicit columns return aligned rows"
    import app_lnav_core
    set entries to app_lnav_core.ln_parse_log("2026-01-02 03:00:00,000 INFO api: one id=1\n2026-01-02 04:00:00,000 ERROR db: two id=2\n", "")
    set result to app_lnav_core.ln_run_query(entries, "SELECT level, message FROM logs WHERE level = 'ERROR'")
    expect result.ok to be yes
    expect result.columns to be ["level", "message"]
    expect result.count to be 1
    expect result.rows[0] to be ["ERROR", "two id=2"]
    set star to app_lnav_core.ln_run_query(entries, "SELECT * FROM logs ORDER BY line DESC LIMIT 1")
    expect star.ok to be yes
    expect star.columns to be ["line", "timestamp", "level", "logger", "message"]
    expect star.rows[0][0] to be "2"
    expect star.rows[0][2] to be "ERROR"
end

test "sql where supports comparisons like in null boolean and parentheses"
    import app_lnav_core
    set entries to app_lnav_core.ln_parse_log("2026-01-02 03:00:00,000 INFO api: one code=200 user=alice\n2026-01-02 03:00:01,000 WARN api: two code=404 user=bob\n2026-01-02 03:00:02,000 ERROR db: three code=500\n2026-01-02 03:00:03,000 DEBUG api: four code=503 user=carol\n", "")
    set gt to app_lnav_core.ln_run_query(entries, "SELECT line FROM logs WHERE code > 400 AND level = 'ERROR'")
    expect gt.rows to be [["3"]]
    set in_list to app_lnav_core.ln_run_query(entries, "SELECT line FROM logs WHERE user IN ('alice', 'carol') ORDER BY line")
    expect in_list.rows to be [["1"], ["4"]]
    set like to app_lnav_core.ln_run_query(entries, "SELECT line FROM logs WHERE message LIKE '%t%' ORDER BY line")
    expect like.rows to be [["2"], ["3"]]
    set missing to app_lnav_core.ln_run_query(entries, "SELECT line FROM logs WHERE user IS NULL ORDER BY line")
    expect missing.rows to be [["3"]]
    set not_null to app_lnav_core.ln_run_query(entries, "SELECT line FROM logs WHERE user IS NOT NULL ORDER BY line")
    expect not_null.rows to be [["1"], ["2"], ["4"]]
    set grouped_bool to app_lnav_core.ln_run_query(entries, "SELECT line FROM logs WHERE (code = 404 OR code = 500) AND user IS NOT NULL ORDER BY line")
    expect grouped_bool.rows to be [["2"]]
    set negated to app_lnav_core.ln_run_query(entries, "SELECT line FROM logs WHERE level NOT IN ('ERROR', 'DEBUG') ORDER BY line")
    expect negated.rows to be [["1"], ["2"]]
end

test "sql aggregates count sum avg min max and distinct"
    import app_lnav_core
    set entries to app_lnav_core.ln_parse_log("2026-01-02 03:00:00,000 INFO api: one code=100 user=alice\n2026-01-02 03:00:01,000 INFO api: two code=200 user=alice\n2026-01-02 03:00:02,000 ERROR db: three code=300 user=bob\n2026-01-02 03:00:03,000 INFO api: four user=carol\n", "")
    set result to app_lnav_core.ln_run_query(entries, "SELECT count(*) AS total, count(code) AS coded, count(distinct user) AS users, sum(code) AS total_code, avg(code) AS mean_code, min(code) AS lo, max(code) AS hi FROM logs")
    expect result.ok to be yes
    expect result.rows[0] to be ["4", "3", "3", "600", "200", "100", "300"]
    set empty to app_lnav_core.ln_run_query([], "SELECT count(*) AS n FROM logs")
    expect empty.rows to be [["0"]]
end

test "sql group by order by and limit compose"
    import app_lnav_core
    set entries to app_lnav_core.ln_parse_log("2026-01-02 03:00:00,000 INFO api: one\n2026-01-02 03:00:01,000 ERROR db: two\n2026-01-02 03:00:02,000 ERROR api: three\n2026-01-02 03:00:03,000 WARN db: four\n2026-01-02 03:00:04,000 ERROR db: five\n", "")
    set result to app_lnav_core.ln_run_query(entries, "SELECT logger, count(*) AS n FROM logs GROUP BY logger ORDER BY n DESC, logger ASC LIMIT 2")
    expect result.ok to be yes
    expect result.columns to be ["logger", "n"]
    expect result.rows[0] to be ["db", "3"]
    expect result.rows[1] to be ["api", "2"]
    set descending to app_lnav_core.ln_run_query(entries, "SELECT line, level FROM logs ORDER BY line DESC LIMIT 3")
    expect descending.rows[0] to be ["5", "ERROR"]
    expect descending.rows[2] to be ["3", "ERROR"]
end

test "sql scalar functions aliases and expressions work in select and where"
    import app_lnav_core
    set entries to app_lnav_core.ln_parse_log("2026-01-02 03:00:00,000 INFO api: Hello\n2026-01-02 03:00:01,000 ERROR db: Bad\n", "")
    set result to app_lnav_core.ln_run_query(entries, "SELECT upper(level) AS loud, lower(logger) AS who, length(message) AS size FROM logs WHERE lower(level) = 'error'")
    expect result.ok to be yes
    expect result.rows[0] to be ["ERROR", "db", "3"]
    set alias_order to app_lnav_core.ln_run_query(entries, "SELECT line AS n FROM logs ORDER BY n DESC")
    expect alias_order.rows to be [["2"], ["1"]]
end

test "sql query rendering produces a stable table"
    import app_lnav_core
    set result to app_lnav_core.ln_run_query([], "SELECT level, count(*) AS n FROM logs GROUP BY level")
    set rendered to app_lnav_core.ln_render_query(result)
    expect contains(rendered, "level") to be yes
    expect contains(rendered, "n") to be yes
    expect contains(rendered, "(no rows)") to be yes
    set entries to app_lnav_core.ln_parse_log("2026-01-02 03:00:00,000 INFO api: one\n", "")
    set filled to app_lnav_core.ln_render_query(app_lnav_core.ln_run_query(entries, "SELECT level, message FROM logs"))
    expect contains(filled, "INFO") to be yes
    expect contains(filled, "one") to be yes
    expect contains(app_lnav_core.ln_render_query({ok: no, message: "bad", columns: [], rows: []}), "SQL error: bad") to be yes
end

test "files load with their source path and missing files report errors"
    import app_lnav_core
    set path to "tests/app_lnav_tmp.log"
    files.write(path, "2026-01-02 03:00:00,000 INFO api: one\n2026-01-02 03:00:01,000 ERROR api: two\n")
    set loaded to app_lnav_core.ln_load_files([path])
    expect loaded.ok to be yes
    expect length(loaded.entries) to be 2
    expect loaded.entries[0].source to be path
    set single to app_lnav_core.ln_parse_file(path)
    expect single.ok to be yes
    expect length(single.entries) to be 2
    set missing to app_lnav_core.ln_parse_file("tests/no-such-lnav.log")
    expect missing.ok to be no
    expect contains(missing.message, "Cannot read") to be yes
    files.delete(path)
end

test "cli runs filters stats and sql queries over a file"
    import app_lnav_core
    set path to "tests/app_lnav_cli.log"
    files.write(path, "2026-01-02 03:00:00,000 INFO api: one id=1\n2026-01-02 03:00:01,000 ERROR api: two id=2\n2026-01-02 03:00:02,000 ERROR db: three id=3\n")
    set filtered to app_lnav_core.ln_run(["--level", "ERROR", "--no-numbers", path])
    expect filtered.ok to be yes
    expect contains(filtered.output, "two") to be yes
    expect contains(filtered.output, "three") to be yes
    expect contains(filtered.output, "one") to be no
    set query to app_lnav_core.ln_run(["--query", "SELECT logger, count(*) AS n FROM logs GROUP BY logger ORDER BY n DESC", path])
    expect query.ok to be yes
    expect contains(query.output, "logger") to be yes
    expect contains(query.output, "api") to be yes
    set stats to app_lnav_core.ln_run(["--stats", path])
    expect stats.ok to be yes
    expect contains(stats.output, "total: 3") to be yes
    set json_result to app_lnav_core.ln_run(["--json", path])
    expect json_result.ok to be yes
    expect contains(json_result.output, "\"count\": 3") to be yes
    set raw to app_lnav_core.ln_run(["--raw", path])
    expect raw.ok to be yes
    expect starts_with(raw.output, "2026-01-02") to be yes
    files.delete(path)
end

test "cli argument parsing fills every option and rejects bad input"
    import app_lnav_core
    set parsed to app_lnav_core.ln_parse_arguments(["--level", "error,warn", "--filter", "boom", "--filter", "kapow", "--regex", "id=[0-9]+", "--logger", "api", "--since", "A", "--until", "Z", "--field", "user=alice", "--query", "SELECT * FROM logs", "--limit", "3", "--color", "--no-numbers", "--stats", "--json", "--raw", "--source", "file.log"])
    expect parsed.error is nothing to be yes
    expect parsed.levels to be ["ERROR", "WARN"]
    expect parsed.texts to be ["boom", "kapow"]
    expect parsed.regex to be "id=[0-9]+"
    expect parsed.logger to be "api"
    expect parsed.since to be "A"
    expect parsed.before to be "Z"
    expect parsed.field_filters[0].name to be "user"
    expect parsed.field_filters[0].value to be "alice"
    expect parsed.query to be "SELECT * FROM logs"
    expect parsed.limit to be 3
    expect parsed.color to be yes
    expect parsed.numbers to be no
    expect parsed.stats to be yes
    expect parsed.json to be yes
    expect parsed.raw to be yes
    expect parsed.source to be yes
    expect parsed.files to be ["file.log"]
    expect app_lnav_core.ln_parse_arguments(["--wat"]).error to be "Unknown option: --wat"
    expect contains(app_lnav_core.ln_parse_arguments(["--level"]).error, "needs") to be yes
    expect contains(app_lnav_core.ln_parse_arguments(["--filter"]).error, "needs") to be yes
    expect contains(app_lnav_core.ln_parse_arguments(["--field", "user"]).error, "NAME=VALUE") to be yes
    expect contains(app_lnav_core.ln_parse_arguments(["--limit", "nope"]).error, "non-negative") to be yes
end

test "cli handles help version missing files and invalid regex"
    import app_lnav_core
    set help to app_lnav_core.ln_run(["--help"])
    expect help.ok to be yes
    expect contains(help.output, "app-lnav") to be yes
    expect contains(help.output, "--query") to be yes
    set version to app_lnav_core.ln_run(["--version"])
    expect version.ok to be yes
    expect version.output to be "app-lnav 0.1.0"
    set no_file to app_lnav_core.ln_run(["--stats"])
    expect no_file.ok to be no
    expect contains(no_file.message, "No log file") to be yes
    set missing to app_lnav_core.ln_run(["tests/no-such-lnav.log"])
    expect missing.ok to be no
    expect contains(missing.message, "Cannot read") to be yes
    set bad_regex to app_lnav_core.ln_run(["--regex", "[", "tests/no-such-lnav.log"])
    expect bad_regex.ok to be no
    expect contains(bad_regex.message, "Invalid regular expression") to be yes
end

test "numeric and text comparison helpers are stable"
    import app_lnav_core
    expect app_lnav_core.ln_compare_text("10", "9") > 0 to be yes
    expect app_lnav_core.ln_compare_text("Alpha", "alpha") to be 0
    expect app_lnav_core.ln_compare_text("apple", "banana") < 0 to be yes
    expect app_lnav_core.ln_number_value("42.5") to be 42.5
    expect app_lnav_core.ln_number_value("nope") is nothing to be yes
    expect app_lnav_core.ln_number_text(4) to be "4"
    expect app_lnav_core.ln_number_text(4.25) to be "4.25"
    expect app_lnav_core.ln_text_equals("030", "30") to be yes
    expect app_lnav_core.ln_text_equals("no", "yes") to be no
    expect app_lnav_core.ln_sql_like_match("abcdef", "a%f") to be yes
    expect app_lnav_core.ln_sql_like_match("abcdef", "a_c%f") to be yes
    expect app_lnav_core.ln_sql_like_match("abcdef", "a%z") to be no
end
