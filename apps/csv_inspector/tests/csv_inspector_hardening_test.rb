test "hardening: delimiter detection and explicit delimiter parsing"
    import CsvInspector
    set semicolon to CsvInspector.parse_with_options("name;age;city\nAlice;30;Paris\nBob;25;London\n", {delimiter: "auto"})
    expect semicolon.delimiter to be ";"
    expect semicolon.headers to be ["name", "age", "city"]
    expect semicolon.rows[1] to be ["Bob", "25", "London"]
    set tabbed to CsvInspector.parse_with_options("a\tb\n1\t2\n", {delimiter: "tab"})
    expect tabbed.delimiter to be "\t"
    expect tabbed.rows[0] to be ["1", "2"]
    set piped to CsvInspector.parse_with_options("a|b\n1|2\n", {delimiter: "pipe"})
    expect piped.rows[0] to be ["1", "2"]
    set comma to CsvInspector.parse_with_options("a,b\n1,2\n", {delimiter: ","})
    expect comma.headers to be ["a", "b"]
end

test "hardening: quoted delimiters escaped quotes and embedded newlines"
    import CsvInspector
    set table to CsvInspector.parse_with_options("a;b\n\"x;y\";\"q\"\"z\"\n", {delimiter: ";"})
    expect table.rows[0][0] to be "x;y"
    expect table.rows[0][1] to be "q\"z"
    set multiline to CsvInspector.parse_with_options("a;b\n\"line1\nline2\";2\n", {delimiter: ";"})
    expect multiline.rows[0][0] to be "line1\nline2"
    expect multiline.rows[0][1] to be "2"
end

test "hardening: no-header mode generates column names and pads rows"
    import CsvInspector
    set table to CsvInspector.parse_with_options("1,2\n3\n", {has_header: no})
    expect table.headers to be ["column_1", "column_2"]
    expect table.rows[0] to be ["1", "2"]
    expect table.rows[1] to be ["3", ""]
    set blank to CsvInspector.parse_with_options("\n\n", {has_header: no})
    expect blank.headers to be []
    expect blank.rows to be []
end

test "hardening: lenient mode reports ragged rows and strict mode rejects them"
    import CsvInspector
    set lenient to CsvInspector.parse_with_options("a,b\n1\n2,3,4\n", {})
    expect lenient.ok to be yes
    expect lenient.delimiter to be ","
    expect lenient.headers to be ["a", "b", "column_3"]
    expect lenient.rows[0] to be ["1", "", ""]
    expect length(lenient.errors) to be 1
    expect contains(lenient.errors[0].message, "ragged") to be yes
    set strict to CsvInspector.parse_with_options("a,b\n1\n2,3,4\n", {strict: yes})
    expect strict.ok to be no
    expect contains(strict.message, "malformed") to be yes
    set clean to CsvInspector.parse_with_options("a,b\n1,2\n", {strict: yes})
    expect clean.ok to be yes
    expect clean.errors to be []
end

test "hardening: parser accepts CRLF lone CR BOM and trailing delimiters"
    import CsvInspector
    set crlf to CsvInspector.parse_with_options("a,b,\r\n1,2,\r\n", {})
    expect crlf.headers to be ["a", "b", "column_3"]
    expect crlf.rows[0] to be ["1", "2", ""]
    set cr to CsvInspector.parse_with_options("a,b\r1,2\r", {})
    expect cr.rows[0] to be ["1", "2"]
    set bom to CsvInspector.parse_with_options("\uFEFFname,age\nAlice,30\n", {})
    expect bom.headers to be ["name", "age"]
    expect bom.rows[0] to be ["Alice", "30"]
end

test "hardening: parser rejects non-text and invalid delimiter cleanly"
    import CsvInspector
    set bad to CsvInspector.parse_with_options(42, {})
    expect bad.ok to be no
    expect contains(bad.message, "not text") to be yes
    set invalid to CsvInspector.parse_with_options("a,b\n1,2\n", {delimiter: "long"})
    expect invalid.ok to be no
    expect invalid.message to be "invalid delimiter"
end

test "hardening: numeric statistics handle signs exponents leading zeros and non-finite text"
    import CsvInspector
    set table to CsvInspector.parse("v\n+5\n1e3\n030\n-2.5\n.5\nNaN\nInfinity\n")
    set summary to CsvInspector.stats_for_column(table, "v")
    expect summary.count to be 7
    expect summary.present to be 7
    expect summary.missing to be 0
    expect summary.numeric to be 5
    expect summary.distinct to be 7
    expect summary.min to be -2.5
    expect summary.max to be 1000
    expect summary.sum to be 1033
    expect summary.mean to be 206.6
    expect summary.median to be 5
end

test "hardening: median and variance cover single and even samples"
    import CsvInspector
    set single to CsvInspector.stats_for_column(CsvInspector.parse("v\n7\n"), "v")
    expect single.median to be 7
    expect single.variance to be 0
    expect single.stddev to be 0
    set even to CsvInspector.stats_for_column(CsvInspector.parse("v\n10\n20\n"), "v")
    expect even.median to be 15
    expect even.mean to be 15
    expect even.variance to be 25
    set negative to CsvInspector.stats_for_column(CsvInspector.parse("v\n-10\n-20\n0\n"), "v")
    expect negative.min to be -20
    expect negative.max to be 0
    expect negative.sum to be -30
end

test "hardening: unknown filter operators match nothing and text filters are case insensitive"
    import CsvInspector
    set table to CsvInspector.parse("name,city\nAlice,Paris\nBob,London\nCara,\n")
    expect length(CsvInspector.filter_rows(table, "name", "totally unknown", "Alice").rows) to be 0
    expect length(CsvInspector.filter_rows(table, "city", "empty", "").rows) to be 1
    expect length(CsvInspector.filter_rows(table, "city", "not empty", "").rows) to be 2
    expect length(CsvInspector.filter_rows(table, "name", "contains", "AL").rows) to be 1
    expect CsvInspector.filter_rows(table, "name", "contains", "AL").rows[0][0] to be "Alice"
end

test "hardening: transforms compose unique offset limit and column selection"
    import CsvInspector
    set table to CsvInspector.parse("a,b\nx,1\nx,2\ny,3\nz,4\n")
    set unique to CsvInspector.unique_rows(table, "a")
    expect length(unique.rows) to be 3
    expect unique.rows[0] to be ["x", "1"]
    expect unique.rows[1] to be ["y", "3"]
    set options to {unique_column: "a", offset: 1, limit: 1, columns: "b,a"}
    set final to CsvInspector.transform_table(table, options)
    expect final.headers to be ["b", "a"]
    expect final.rows to be [["3", "y"]]
    expect CsvInspector.unique_rows(table, "missing").rows to be table.rows
end

test "hardening: csv output quotes special values and round trips"
    import CsvInspector
    set table to {headers: ["a", "b"], rows: [["x,y", "q\"z"], ["line1\nline2", ""]]}
    set rendered to CsvInspector.render_csv(table)
    expect contains(rendered, "\"x,y\"") to be yes
    expect contains(rendered, "\"q\"\"z\"") to be yes
    expect contains(rendered, "\"line1\nline2\"") to be yes
    set parsed to CsvInspector.parse_with_options(rendered, {})
    expect parsed.rows[0] to be ["x,y", "q\"z"]
    expect parsed.rows[1][0] to be "line1\nline2"
end

test "hardening: json output includes headers rows count and optional stats"
    import CsvInspector
    set table to CsvInspector.parse("a,b\n1,2\n3,4\n")
    set plain to json.parse(CsvInspector.render_output(table, {output: "json"}))
    expect plain.headers to be ["a", "b"]
    expect plain.rows[0] to be ["1", "2"]
    expect plain.count to be 2
    set with_stats to json.parse(CsvInspector.render_output(table, {output: "json", show_stats: yes}))
    expect length(with_stats.stats) to be 2
    expect with_stats.stats[0].name to be "a"
    expect CsvInspector.render_output(table, {count_only: yes}) to be "2"
end

test "hardening: text rendering clamps widths and strips control characters"
    import CsvInspector
    set table to CsvInspector.parse("a\n\"x\ty\"\n")
    expect CsvInspector.render_with_width(table, 2) to be "a  \n---\nx y"
    set long to CsvInspector.parse("long\nabcdefghij\n")
    expect CsvInspector.render_with_width(long, 6) to be "long  \n------\nabc..."
    set escape to "\u001b"
    set bell to "\u0007"
    set bidi to "\u202E"
    set ansi to CsvInspector.parse("a\n\"" + escape + "[31mEVIL" + escape + "[0m\"\n")
    set ansi_render to CsvInspector.render(ansi)
    expect contains(ansi_render, escape) to be no
    expect contains(ansi_render, "EVIL") to be yes
    set osc to CsvInspector.parse("a\n\"" + escape + "]0;pwned" + bell + "\"\n")
    set osc_render to CsvInspector.render(osc)
    expect contains(osc_render, escape) to be no
    expect contains(osc_render, bell) to be no
    set rtl to CsvInspector.parse("a\n\"safe" + bidi + "gpj.exe\"\n")
    set rtl_render to CsvInspector.render(rtl)
    expect contains(rtl_render, bidi) to be no
    expect contains(rtl_render, "gpj.exe") to be yes
    set c1 to CsvInspector.parse("a\n\"x\u0085y\u007Fz\"\n")
    set c1_render to CsvInspector.render(c1)
    expect contains(c1_render, "\u0085") to be no
    expect contains(c1_render, "\u007F") to be no
end

test "hardening: inspect_text honors delimiter and output options"
    import CsvInspector
    set rendered to CsvInspector.inspect_text("a;b\n1;2\n", {delimiter: ";"})
    expect contains(rendered, "1") to be yes
    expect contains(rendered, "2") to be yes
    set machine to CsvInspector.inspect_text("a,b\n1,2\n", {output: "json"})
    expect contains(machine, "\"headers\"") to be yes
    expect contains(machine, "\"1\"") to be yes
end

test "hardening: snapshots save load and preserve the table"
    import CsvInspector
    set path to "tests/csv_inspector_hardening_snapshot.json"
    for each name in path.list("tests")
        if starts_with(name, "csv_inspector_hardening_snapshot") then
            files.delete(path.join("tests", name))
        end
    end
    set table to CsvInspector.parse("name,age\nAlice,30\nBob,25\n")
    set saved to CsvInspector.save_snapshot(path, table, {source: "people.csv", delimiter: ",", has_header: yes, saved_options: {}})
    expect saved.ok to be yes
    expect files.exists(path) to be yes
    set loaded to CsvInspector.load_snapshot(path)
    expect loaded.ok to be yes
    expect loaded.table.headers to be ["name", "age"]
    expect loaded.table.rows[0] to be ["Alice", "30"]
    expect loaded.payload.source to be "people.csv"
    expect loaded.payload.app to be "csv_inspector"
    files.delete(path)
end

test "hardening: snapshot backup recovers a corrupt main file and quarantines it"
    import CsvInspector
    set path to "tests/csv_inspector_hardening_snapshot_recover.json"
    for each name in path.list("tests")
        if starts_with(name, "csv_inspector_hardening_snapshot_recover") then
            files.delete(path.join("tests", name))
        end
    end
    set first to CsvInspector.parse("a,b\n1,2\n")
    set second to CsvInspector.parse("a,b\n3,4\n")
    expect CsvInspector.save_snapshot(path, first, {}).ok to be yes
    expect CsvInspector.save_snapshot(path, second, {}).ok to be yes
    expect files.exists(path + ".bak") to be yes
    set corrupt to "0000000000000000000000000000000000000000000000000000000000000000 {\"version\": 1, \"app\": \"csv_inspector\", \"table\": {\"headers\": [\"a\", \"b\"], \"rows\": [[\"9\", \"9\"]]}}\n"
    files.write(path, corrupt)
    set loaded to CsvInspector.load_or_recover_snapshot(path)
    expect loaded.ok to be yes
    expect loaded.recovered to be yes
    expect loaded.backup_used to be yes
    expect loaded.table.rows[0] to be ["1", "2"]
    expect files.exists(path) to be no
    for each name in path.list("tests")
        if starts_with(name, "csv_inspector_hardening_snapshot_recover") then
            files.delete(path.join("tests", name))
        end
    end
end

test "hardening: snapshots reject checksums versions shapes and trailing data"
    import CsvInspector
    set path to "tests/csv_inspector_hardening_snapshot_bad.json"
    if files.exists(path) then
        files.delete(path)
    end
    files.write(path, "deadbeef {\"version\": 1}\n")
    set mismatch to CsvInspector.load_snapshot(path)
    expect mismatch.ok to be no
    expect contains(mismatch.message, "checksum") to be yes
    set version_payload to {version: 999, app: "csv_inspector", table: {headers: [], rows: []}}
    files.write(path, CsvInspector.format_snapshot(version_payload))
    set wrong_version to CsvInspector.load_snapshot(path)
    expect wrong_version.ok to be no
    expect contains(wrong_version.message, "valid") to be yes
    set good to {version: 1, app: "csv_inspector", table: {headers: ["a"], rows: [["1"]]}}
    files.write(path, CsvInspector.format_snapshot(good) + "trailing\n")
    set trailing to CsvInspector.load_snapshot(path)
    expect trailing.ok to be no
    expect contains(trailing.message, "trailing") to be yes
    files.delete(path)
    set missing to CsvInspector.load_or_recover_snapshot("tests/csv_inspector_hardening_missing.json")
    expect missing.ok to be no
    expect missing.fresh to be yes
end

test "hardening: snapshot save reports a write failure instead of crashing"
    import CsvInspector
    set table to CsvInspector.parse("a\n1\n")
    set saved to CsvInspector.save_snapshot("tests/no-such-directory/value.json", table, {})
    expect saved.ok to be no
    expect contains(saved.message, "cannot write snapshot") to be yes
end

test "hardening: cooperative locks block a live owner and reclaim stale owners"
    import CsvInspector
    set lock_path to "tests/csv_inspector_hardening.lock"
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    set pid to CsvInspector.current_pid()
    expect pid > 0 to be yes
    set first to CsvInspector.acquire_lock(lock_path, pid, CsvInspector.new_session(pid), "/proc")
    expect first.acquired to be yes
    expect files.exists(lock_path) to be yes
    set conflict to CsvInspector.acquire_lock(lock_path, pid + 1, "other", "/proc")
    expect conflict.acquired to be no
    expect contains(conflict.message, "already running") to be yes
    set wrong_release to CsvInspector.release_lock(lock_path, pid + 1)
    expect wrong_release.ok to be no
    expect CsvInspector.release_lock(lock_path, pid).ok to be yes
    expect files.exists(lock_path) to be no
    set stale_owner to CsvInspector.acquire_lock(lock_path, 999999999, "dead", "/proc")
    expect stale_owner.acquired to be yes
    expect CsvInspector.lock_stale(lock_path, "/proc") to be yes
    set reclaimed to CsvInspector.acquire_lock(lock_path, pid, "live", "/proc")
    expect reclaimed.acquired to be yes
    expect reclaimed.stale to be yes
    set malformed_owner to CsvInspector.release_lock(lock_path, pid)
    expect malformed_owner.ok to be yes
    files.write(lock_path, "not json\n")
    expect CsvInspector.lock_stale(lock_path, "/proc") to be yes
    expect CsvInspector.release_lock(lock_path, pid).ok to be yes
    expect files.exists(lock_path) to be no
    expect CsvInspector.default_lock_path("x.json") to be "x.json.lock"
end

test "hardening: parse arguments supports equals forms and load without a path"
    import CsvInspector
    set parsed to CsvInspector.parse_arguments(["data.csv", "--delimiter=;", "--no-header", "--output=json", "--unique", "city", "--offset=2", "--strict", "--save", "state.json", "--lock", "state.lock", "--no-lock", "--count", "--errors"])
    expect parsed.error is nothing to be yes
    expect parsed.options.delimiter to be ";"
    expect parsed.options.has_header to be no
    expect parsed.options.output to be "json"
    expect parsed.options.unique_column to be "city"
    expect parsed.options.offset to be 2
    expect parsed.options.strict to be yes
    expect parsed.options.snapshot_save to be "state.json"
    expect parsed.options.lock_path to be "state.lock"
    expect parsed.options.use_lock to be no
    expect parsed.options.count_only to be yes
    expect parsed.options.errors_only to be yes
    set loaded to CsvInspector.parse_arguments(["--load", "state.json"])
    expect loaded.error is nothing to be yes
    expect loaded.path is nothing to be yes
    expect loaded.options.snapshot_load to be "state.json"
    expect CsvInspector.parse_arguments(["--version"]).error to be "version"
    expect CsvInspector.parse_arguments(["-V"]).error to be "version"
end

test "hardening: parse arguments validates new options"
    import CsvInspector
    expect CsvInspector.parse_arguments(["x.csv", "--delimiter", "long"]).error to be "Invalid delimiter: long"
    expect CsvInspector.parse_arguments(["x.csv", "--output", "xml"]).error to be "Invalid output: xml (expected text, json or csv)"
    expect CsvInspector.parse_arguments(["x.csv", "--save"]).error to be "--save needs a file."
    expect CsvInspector.parse_arguments(["x.csv", "--load"]).error to be "--load needs a file."
    expect CsvInspector.parse_arguments(["x.csv", "--lock"]).error to be "--lock needs a file."
    expect CsvInspector.parse_arguments(["x.csv", "--unique"]).error to be "--unique needs a column."
    expect CsvInspector.parse_arguments(["x.csv", "--offset"]).error to be "--offset needs a number."
    expect CsvInspector.parse_arguments(["x.csv", "--delimiter"]).error to be "--delimiter needs a character."
    expect CsvInspector.parse_arguments(["x.csv", "--output"]).error to be "--output needs text, json or csv."
    expect CsvInspector.parse_arguments(["x.csv", "--json"]).options.output to be "json"
    expect CsvInspector.parse_arguments(["x.csv", "--csv"]).options.output to be "csv"
    expect CsvInspector.parse_arguments(["x.csv", "--sanitize-csv"]).options.sanitize_csv to be yes
    expect CsvInspector.parse_arguments(["x.csv", "--safe-csv"]).options.sanitize_csv to be yes
    expect CsvInspector.parse_arguments(["--", "-dash.csv", "--count"]).path to be "-dash.csv"
    expect CsvInspector.parse_arguments(["-dash.csv"]).error to be "Unknown option: -dash.csv"
    expect CsvInspector.parse_arguments(["x.csv", "--save", "s.json", "--lock", "./s.json"]).error to be "--lock must not be the same file as --save."
end

test "hardening: run_cli handles files snapshots counters errors and failures"
    import CsvInspector
    set csv_path to "tests/csv_inspector_hardening_run.csv"
    set snapshot_path to "tests/csv_inspector_hardening_run.snapshot"
    set lock_path to snapshot_path + ".lock"
    for each name in path.list("tests")
        if starts_with(name, "csv_inspector_hardening_run") then
            files.delete(path.join("tests", name))
        end
    end
    files.write(csv_path, "name,age\nAlice,30\nBob,25\n")
    set counted to CsvInspector.run_cli([csv_path, "--count"])
    expect counted.ok to be yes
    expect counted.output to be "2"
    set saved to CsvInspector.run_cli([csv_path, "--save", snapshot_path, "--count"])
    expect saved.ok to be yes
    expect saved.output to be "2"
    expect files.exists(snapshot_path) to be yes
    expect files.exists(lock_path) to be no
    set loaded to CsvInspector.run_cli(["--load", snapshot_path, "--count"])
    expect loaded.ok to be yes
    expect loaded.output to be "2"
    set missing to CsvInspector.run_cli(["tests/csv_inspector_hardening_absent.csv"])
    expect missing.ok to be no
    expect missing.output to be ""
    expect CsvInspector.run_cli([]).ok to be no
    set version to CsvInspector.run_cli(["--version"])
    expect version.ok to be yes
    expect contains(version.output, "csv_inspector") to be yes
    set help to CsvInspector.run_cli(["--help"])
    expect help.ok to be yes
    expect contains(help.output, "Usage:") to be yes
    files.write(csv_path, "a,b\n1\n")
    set strict to CsvInspector.run_cli([csv_path, "--strict"])
    expect strict.ok to be no
    for each name in path.list("tests")
        if starts_with(name, "csv_inspector_hardening_run") then
            files.delete(path.join("tests", name))
        end
    end
end
