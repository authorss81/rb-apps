test "hardening: delimiter detection and explicit delimiter parsing"
    import CsvInspector
    import uuid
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
    import uuid
    set table to CsvInspector.parse_with_options("a;b\n\"x;y\";\"q\"\"z\"\n", {delimiter: ";"})
    expect table.rows[0][0] to be "x;y"
    expect table.rows[0][1] to be "q\"z"
    set multiline to CsvInspector.parse_with_options("a;b\n\"line1\nline2\";2\n", {delimiter: ";"})
    expect multiline.rows[0][0] to be "line1\nline2"
    expect multiline.rows[0][1] to be "2"
end

test "hardening: no-header mode generates column names and pads rows"
    import CsvInspector
    import uuid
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
    import uuid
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
    import uuid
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
    import uuid
    set bad to CsvInspector.parse_with_options(42, {})
    expect bad.ok to be no
    expect contains(bad.message, "not text") to be yes
    set invalid to CsvInspector.parse_with_options("a,b\n1,2\n", {delimiter: "long"})
    expect invalid.ok to be no
    expect invalid.message to be "invalid delimiter"
end

test "hardening: numeric statistics handle signs exponents leading zeros and non-finite text"
    import CsvInspector
    import uuid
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
    import uuid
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
    import uuid
    set table to CsvInspector.parse("name,city\nAlice,Paris\nBob,London\nCara,\n")
    expect length(CsvInspector.filter_rows(table, "name", "totally unknown", "Alice").rows) to be 0
    expect length(CsvInspector.filter_rows(table, "city", "empty", "").rows) to be 1
    expect length(CsvInspector.filter_rows(table, "city", "not empty", "").rows) to be 2
    expect length(CsvInspector.filter_rows(table, "name", "contains", "AL").rows) to be 1
    expect CsvInspector.filter_rows(table, "name", "contains", "AL").rows[0][0] to be "Alice"
end

test "hardening: transforms compose unique offset limit and column selection"
    import CsvInspector
    import uuid
    set table to CsvInspector.parse("a,b\nx,1\nx,2\ny,3\nz,4\n")
    set unique to CsvInspector.unique_rows(table, "a")
    expect length(unique.rows) to be 3
    expect unique.rows[0] to be ["x", "1"]
    expect unique.rows[1] to be ["y", "3"]
    set options to {unique_column: "a", offset: 1, limit: 1, columns: "b,a"}
    set final to CsvInspector.transform_table(table, options)
    expect final.headers to be ["b", "a"]
    expect final.rows to be [["3", "y"]]
    set missing_unique to CsvInspector.unique_rows(table, "missing")
    expect missing_unique.ok to be no
    expect length(missing_unique.rows) to be 0
    expect contains(missing_unique.message, "unknown column") to be yes
end

test "hardening: csv output quotes special values and round trips"
    import CsvInspector
    import uuid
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
    import uuid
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
    import uuid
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
    import uuid
    set rendered to CsvInspector.inspect_text("a;b\n1;2\n", {delimiter: ";"})
    expect contains(rendered, "1") to be yes
    expect contains(rendered, "2") to be yes
    set machine to CsvInspector.inspect_text("a,b\n1,2\n", {output: "json"})
    expect contains(machine, "\"headers\"") to be yes
    expect contains(machine, "\"1\"") to be yes
end

test "hardening: snapshots save load and preserve the table"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set path to "tests/csv_inspector_hardening_snapshot_" + suffix + ".json"
    for each name in path.list("tests")
        if starts_with(name, "csv_inspector_hardening_snapshot_" + suffix) then
            files.delete(path.join("tests", name))
        end
    end
    set table to CsvInspector.parse("name,age\nAlice,30\nBob,25\n")
    set saved to CsvInspector.save_snapshot_unkeyed(path, table, {source: "people.csv", delimiter: ",", has_header: yes, saved_options: {}})
    expect saved.ok to be yes
    expect files.exists(path) to be yes
    set loaded to CsvInspector.load_snapshot_unkeyed(path)
    expect loaded.ok to be yes
    expect loaded.table.headers to be ["name", "age"]
    expect loaded.table.rows[0] to be ["Alice", "30"]
    expect loaded.payload.source to be "people.csv"
    expect loaded.payload.app to be "csv_inspector"
    files.delete(path)
end

test "hardening: snapshot backup recovers a corrupt main file and quarantines it"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set path to "tests/csv_inspector_hardening_snapshot_recover_" + suffix + ".json"
    for each name in path.list("tests")
        if starts_with(name, "csv_inspector_hardening_snapshot_recover_" + suffix) then
            files.delete(path.join("tests", name))
        end
    end
    set first to CsvInspector.parse("a,b\n1,2\n")
    set second to CsvInspector.parse("a,b\n3,4\n")
    expect CsvInspector.save_snapshot_unkeyed(path, first, {}).ok to be yes
    expect CsvInspector.save_snapshot_unkeyed(path, second, {}).ok to be yes
    expect files.exists(path + ".bak") to be yes
    set corrupt to "0000000000000000000000000000000000000000000000000000000000000000 {\"version\": 1, \"app\": \"csv_inspector\", \"table\": {\"headers\": [\"a\", \"b\"], \"rows\": [[\"9\", \"9\"]]}}\n"
    files.write(path, corrupt)
    set loaded to CsvInspector.load_or_recover_snapshot_unkeyed(path)
    expect loaded.ok to be yes
    expect loaded.recovered to be yes
    expect loaded.backup_used to be yes
    expect loaded.table.rows[0] to be ["1", "2"]
    expect files.exists(path) to be no
    for each name in path.list("tests")
        if starts_with(name, "csv_inspector_hardening_snapshot_recover_" + suffix) then
            files.delete(path.join("tests", name))
        end
    end
end

test "hardening: snapshots reject checksums versions shapes and trailing data"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set path to "tests/csv_inspector_hardening_snapshot_bad_" + suffix + ".json"
    if files.exists(path) then
        files.delete(path)
    end
    files.write(path, "deadbeef {\"version\": 1}\n")
    set mismatch to CsvInspector.load_snapshot_unkeyed(path)
    expect mismatch.ok to be no
    expect contains(mismatch.message, "checksum") to be yes
    set version_payload to {version: 999, app: "csv_inspector", table: {headers: [], rows: []}}
    files.write(path, CsvInspector.format_snapshot_unkeyed(version_payload))
    set wrong_version to CsvInspector.load_snapshot_unkeyed(path)
    expect wrong_version.ok to be no
    expect contains(wrong_version.message, "valid") to be yes
    set good to {version: 1, app: "csv_inspector", table: {headers: ["a"], rows: [["1"]]}}
    files.write(path, CsvInspector.format_snapshot_unkeyed(good) + "trailing\n")
    set trailing to CsvInspector.load_snapshot_unkeyed(path)
    expect trailing.ok to be no
    expect contains(trailing.message, "trailing") to be yes
    files.delete(path)
    set missing to CsvInspector.load_or_recover_snapshot_unkeyed("tests/csv_inspector_hardening_missing_" + suffix + ".json")
    expect missing.ok to be no
    expect missing.fresh to be yes
end

test "hardening: snapshot save reports a write failure instead of crashing"
    import CsvInspector
    import uuid
    set table to CsvInspector.parse("a\n1\n")
    set saved to CsvInspector.save_snapshot_unkeyed("tests/no-such-directory/value.json", table, {})
    expect saved.ok to be no
    expect contains(saved.message, "cannot write snapshot") to be yes
end

test "hardening: cooperative locks block a live owner and reclaim stale owners"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set lock_path to "tests/csv_inspector_hardening_" + suffix + ".lock"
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
    expect CsvInspector.release_lock(lock_path, pid).ok to be no
    expect files.exists(lock_path) to be yes
    files.delete(lock_path)
    expect CsvInspector.default_lock_path("x.json") to be "x.json.lock"
end

test "hardening: parse arguments supports equals forms and load without a path"
    import CsvInspector
    import uuid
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
    import uuid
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
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set csv_path to "tests/csv_inspector_hardening_run_" + suffix + ".csv"
    set snapshot_path to "tests/csv_inspector_hardening_run_" + suffix + ".snapshot"
    set lock_path to snapshot_path + ".lock"
    for each name in path.list("tests")
        if starts_with(name, "csv_inspector_hardening_run_" + suffix) then
            files.delete(path.join("tests", name))
        end
    end
    files.write(csv_path, "name,age\nAlice,30\nBob,25\n")
    set counted to CsvInspector.run_cli([csv_path, "--count"])
    expect counted.ok to be yes
    expect counted.output to be "2"
    set saved to CsvInspector.run_cli(["--allow-unkeyed-snapshot", csv_path, "--save", snapshot_path, "--count"])
    expect saved.ok to be yes
    expect saved.output to be "2"
    expect files.exists(snapshot_path) to be yes
    expect files.exists(lock_path) to be no
    set loaded to CsvInspector.run_cli(["--allow-unkeyed-snapshot", "--load", snapshot_path, "--count"])
    expect loaded.ok to be yes
    expect loaded.output to be "2"
    set missing to CsvInspector.run_cli(["tests/csv_inspector_hardening_absent_" + suffix + ".csv"])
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
        if starts_with(name, "csv_inspector_hardening_run_" + suffix) then
            files.delete(path.join("tests", name))
        end
    end
end

test "hardening: structured outputs remove terminal controls and bidi overrides"
    import CsvInspector
    import uuid
    set esc to "\u001B"
    set bell to "\u0007"
    set bidi to "\u202E"
    set c1 to "\u0085"
    set table to {headers: ["h" + esc + "1"], rows: [["x" + esc + "[31mX" + esc + "]" + bell + bidi + c1 + "y"]]}
    set csv to CsvInspector.render_csv(table)
    expect contains(csv, esc) to be no
    expect contains(csv, bell) to be no
    expect contains(csv, bidi) to be no
    expect contains(csv, c1) to be no
    expect contains(csv, "X") to be yes
    expect contains(csv, "y") to be yes
    set rendered_json to CsvInspector.render_output(table, {output: "json"})
    expect contains(rendered_json, esc) to be no
    expect contains(rendered_json, bell) to be no
    expect contains(rendered_json, bidi) to be no
    expect contains(rendered_json, c1) to be no
    expect contains(rendered_json, "X") to be yes
    set rendered_errors to CsvInspector.render_errors([{row: "1" + esc, message: "bad" + esc + "[2J" + bidi}])
    expect contains(rendered_errors, esc) to be no
    expect contains(rendered_errors, bidi) to be no
    expect contains(rendered_errors, "bad") to be yes
    set cli_bad to CsvInspector.run_cli(["x.csv", "--bad" + esc + bidi])
    expect cli_bad.ok to be no
    expect contains(cli_bad.message, esc) to be no
    expect contains(cli_bad.message, bidi) to be no
end

test "hardening: sanitizer drops all declared unsafe unicode controls"
    import CsvInspector
    import uuid
    import bytes
    set tag_start to bytes.text([243, 160, 128, 128])
    set tag_end to bytes.text([243, 160, 129, 191])
    set unsafe_chars to ["\u034F", "\u061C", "\u180B", "\u180C", "\u180D", "\u180E", "\u180F", "\u200B", "\u200F", "\u202E", "\u2060", "\u206A", "\u206F", "\uFEFF", "\uFFF9", "\uFFFA", "\uFFFB", tag_start, tag_end]
    for each unsafe_char in unsafe_chars
        set dirty to "a" + unsafe_char + "b"
        set clean to CsvInspector.sanitize_control_text(dirty)
        expect contains(clean, unsafe_char) to be no
        expect contains(clean, "a") to be yes
        expect contains(clean, "b") to be yes
        set table to {headers: ["h"], rows: [[dirty]]}
        expect contains(CsvInspector.render(table), unsafe_char) to be no
        expect contains(CsvInspector.render_output(table, {output: "json"}), unsafe_char) to be no
        expect contains(CsvInspector.render_csv(table), unsafe_char) to be no
    end
    expect CsvInspector.sanitize_control_text("é") to be "é"
    expect CsvInspector.secure_text_equal("é", "a") to be no
    expect CsvInspector.secure_text_equal("abc", "abc") to be yes
    expect CsvInspector.secure_text_equal("abc", "abd") to be no
end

test "hardening: csv formula neutralization covers unicode prefix bypasses"
    import CsvInspector
    import uuid
    set table to {headers: ["h"], rows: [["\u200B=cmd"], ["\u00A0+1"], ["\u3000@x"], ["\u2060-1"], ["\uFEFF=1"], ["\t=1"], ["safe"]]}
    set rendered to CsvInspector.render_csv(table)
    expect contains(rendered, "'=cmd") to be yes
    expect contains(rendered, "'\u00A0+1") to be yes
    expect contains(rendered, "'\u3000@x") to be yes
    expect contains(rendered, "'-1") to be yes
    expect contains(rendered, "'=1") to be yes
    expect contains(rendered, "\uFEFF") to be no
    expect contains(rendered, "'\t=1") to be yes
    expect contains(rendered, "\nsafe") to be yes
    expect contains(rendered, "\n=") to be no
    expect contains(rendered, "\n+") to be no
    expect contains(rendered, "\n@") to be no
    expect contains(rendered, "\n-") to be no
    expect contains(rendered, "\n\u00A0") to be no
end

test "hardening: strict parser rejects malformed quote forms"
    import CsvInspector
    import uuid
    set unclosed to CsvInspector.parse_with_options("a,b\n\"1,2\n", {strict: yes})
    expect unclosed.ok to be no
    expect contains(unclosed.message, "unclosed") to be yes
    set unclosed_lenient to CsvInspector.parse_with_options("a,b\n\"1,2\n", {})
    expect unclosed_lenient.ok to be yes
    expect length(unclosed_lenient.errors) > 0 to be yes
    set unclosed_scan to no
    for each unclosed_error in unclosed_lenient.errors
        if contains(unclosed_error.message, "unclosed") then
            set unclosed_scan to yes
        end
    end
    expect unclosed_scan to be yes
    set after_quote to CsvInspector.parse_with_options("a,b\n\"1\"x,2\n", {strict: yes})
    expect after_quote.ok to be no
    expect contains(after_quote.message, "after closing quote") to be yes
    set in_unquoted to CsvInspector.parse_with_options("a,b\n1\"x,2\n", {strict: yes})
    expect in_unquoted.ok to be no
    expect contains(in_unquoted.message, "unquoted") to be yes
    set escaped to CsvInspector.parse_with_options("a,b\n\"x\"\"y\",2\n", {strict: yes})
    expect escaped.ok to be yes
    expect escaped.rows[0] to be ["x\"y", "2"]
end

test "hardening: delimiter validation rejects quote controls empty and multibyte"
    import CsvInspector
    import uuid
    for each bad_delim in ["\"", "\u0000", "\u0001", "\n", "\r", "é", "", "  ", "ab"]
        set parsed to CsvInspector.parse_arguments(["x.csv", "--delimiter", bad_delim])
        expect parsed.error is nothing to be no
        expect contains(parsed.error, "Invalid delimiter") to be yes
        set table to CsvInspector.parse_with_options("a,b\n1,2\n", {delimiter: bad_delim})
        expect table.ok to be no
        expect contains(table.message, "invalid delimiter") to be yes
    end
    expect CsvInspector.resolve_delimiter(" ") to be " "
    expect CsvInspector.resolve_delimiter("comma") to be ","
    expect CsvInspector.resolve_delimiter("TAB") to be "\t"
end

test "hardening: option equals normalization preserves operands and values"
    import CsvInspector
    import uuid
    set dashed to CsvInspector.parse_arguments(["--", "--weird=file.csv"])
    expect dashed.error is nothing to be yes
    expect dashed.path to be "--weird=file.csv"
    set parsed to CsvInspector.parse_arguments(["a=b.csv", "--filter=name=full", "=", "x=y", "--columns=a=b", "--sort=name=full", "--save=out=1.json", "--delimiter=;", "--max-width=12"])
    expect parsed.error is nothing to be yes
    expect parsed.path to be "a=b.csv"
    expect parsed.options.filters[0].column to be "name=full"
    expect parsed.options.filters[0].operator to be "="
    expect parsed.options.filters[0].value to be "x=y"
    expect parsed.options.columns to be "a=b"
    expect parsed.options.sort_column to be "name=full"
    expect parsed.options.snapshot_save to be "out=1.json"
    expect parsed.options.delimiter to be ";"
    expect parsed.options.max_width to be 12
    set output_equals to CsvInspector.parse_arguments(["x.csv", "--output=json", "-o=csv", "--delimiter=="])
    expect output_equals.error is nothing to be yes
    expect output_equals.options.output to be "csv"
    expect output_equals.options.delimiter to be "="
end

test "hardening: cli numeric values are validated and widths clamped"
    import CsvInspector
    import uuid
    expect CsvInspector.parse_arguments(["x.csv", "--limit", "abc"]).error to be "--limit must be a number."
    expect CsvInspector.parse_arguments(["x.csv", "--limit", "NaN"]).error to be "--limit must be a number."
    expect CsvInspector.parse_arguments(["x.csv", "--limit", "Infinity"]).error to be "--limit must be a number."
    expect CsvInspector.parse_arguments(["x.csv", "--limit", "1.5"]).error to be "--limit must be an integer."
    expect CsvInspector.parse_arguments(["x.csv", "--offset", "many"]).error to be "--offset must be a number."
    expect CsvInspector.parse_arguments(["x.csv", "--offset", "2.5"]).error to be "--offset must be an integer."
    expect CsvInspector.parse_arguments(["x.csv", "--max-width", "wide"]).error to be "--max-width must be a number."
    expect CsvInspector.parse_arguments(["x.csv", "--max-width", "3.5"]).error to be "--max-width must be an integer."
    expect CsvInspector.parse_arguments(["x.csv", "--max-width", "2"]).options.max_width to be 4
    expect CsvInspector.parse_arguments(["x.csv", "--max-width", "999999"]).options.max_width to be 4096
    expect CsvInspector.parse_arguments(["x.csv", "--lock-timeout", "later"]).error to be "--lock-timeout must be a number."
    expect CsvInspector.parse_arguments(["x.csv", "--lock-poll", "later"]).error to be "--lock-poll must be a number."
    expect contains(CsvInspector.parse_arguments(["x.csv", "--limit", "-2"]).error, "negative") to be yes
    expect contains(CsvInspector.parse_arguments(["x.csv", "--offset", "-2"]).error, "negative") to be yes
end

test "hardening: parse options honor skip_blank and report_ragged"
    import CsvInspector
    import uuid
    set skipped to CsvInspector.parse_with_options("a,b\n\n1,2\n", {})
    expect length(skipped.rows) to be 1
    expect skipped.rows[0] to be ["1", "2"]
    set kept to CsvInspector.parse_with_options("a,b\n\n1,2\n", {skip_blank: no, report_ragged: no})
    expect length(kept.rows) to be 2
    expect kept.rows[0] to be ["", ""]
    expect kept.rows[1] to be ["1", "2"]
    expect kept.errors to be []
    set quiet to CsvInspector.parse_with_options("a,b\n1\n", {report_ragged: no})
    expect quiet.ok to be yes
    expect quiet.errors to be []
    set reporting to CsvInspector.parse_with_options("a,b\n1\n", {})
    expect length(reporting.errors) to be 1
end

test "hardening: mixed numeric and text sorting is deterministic and transitive"
    import CsvInspector
    import uuid
    set table to CsvInspector.parse("v\n9\n10\n5x\n")
    set sorted to CsvInspector.sort_rows(table, "v", no)
    expect CsvInspector.column_values(sorted, "v") to be ["9", "10", "5x"]
    set more to CsvInspector.parse("v\n5x\n9\n10\n2x\n9\n100\n")
    set more_sorted to CsvInspector.sort_rows(more, "v", no)
    expect CsvInspector.column_values(more_sorted, "v") to be ["9", "9", "10", "100", "2x", "5x"]
    set desc to CsvInspector.sort_rows(more, "v", yes)
    expect CsvInspector.column_values(desc, "v") to be ["5x", "2x", "100", "10", "9", "9"]
end

test "hardening: integers above two to the fifty-third compare exactly"
    import CsvInspector
    import uuid
    set table to CsvInspector.parse("v\n9007199254740993\n9007199254740992\n9007199254740994\n")
    set exact_filter to CsvInspector.filter_rows(table, "v", "equals", "9007199254740993")
    expect length(exact_filter.rows) to be 1
    expect exact_filter.rows[0][0] to be "9007199254740993"
    expect length(CsvInspector.filter_rows(table, "v", "equals", "9007199254740992").rows) to be 1
    expect length(CsvInspector.filter_rows(table, "v", "equals", "9007199254740994").rows) to be 1
    set sorted to CsvInspector.sort_rows(table, "v", no)
    expect CsvInspector.column_values(sorted, "v") to be ["9007199254740992", "9007199254740993", "9007199254740994"]
    set summary to CsvInspector.stats_for_column(table, "v")
    expect summary.numeric to be 3
    expect summary.distinct to be 3
    expect to_text(summary.min) to be "9007199254740992"
    expect to_text(summary.max) to be "9007199254740994"
end

test "hardening: malformed API filters fail closed while malformed non-filter options stay safe"
    import CsvInspector
    import uuid
    set table to CsvInspector.parse("a\n1\n2\n")
    set bad_filters to [
        [{column: "a"}],
        [{column: 1, value: "1"}],
        [{column: "a", operator: "equals", value: {}}],
        [{column: "a", operator: "equals", value: ["1"]}],
        "bad"
    ]
    for each bad_filter in bad_filters
        set applied to CsvInspector.apply_filters(table, bad_filter)
        expect applied.ok to be no
        expect length(applied.rows) to be 0
        expect contains(applied.message, "invalid filter") to be yes
    end
    expect contains(CsvInspector.inspect_text("a\n1\n", "bad"), "1") to be yes
    expect contains(CsvInspector.inspect_text("a\n1\n", {filters: "bad"}), "Error") to be yes
    expect contains(CsvInspector.render_csv_with_options(table, "bad"), "1") to be yes
    expect contains(CsvInspector.render_output(table, "bad"), "1") to be yes
    set parsed to CsvInspector.parse_with_options("a\n1\n", "bad")
    expect parsed.ok to be yes
    expect parsed.rows[0][0] to be "1"
end

test "hardening: bounded reader rejects links directories oversize and invalid text"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    import bytes
    set path to "tests/csv_inspector_hardening_bounded_" + suffix + ".bin"
    if files.exists(path) then
        files.delete(path)
    end
    set linked to CsvInspector.read_text_bounded("tests/fixtures/symlink-temp/state.json.tmp", 100)
    expect linked.ok to be no
    expect contains(linked.message, "symbolic link") to be yes
    set directory to CsvInspector.read_text_bounded("tests/fixtures", 100)
    expect directory.ok to be no
    expect contains(directory.message, "not a regular file") to be yes
    set missing to CsvInspector.read_text_bounded("tests/csv_inspector_hardening_bounded_absent_" + suffix, 100)
    expect missing.ok to be no
    expect contains(missing.message, "file not found") to be yes
    files.write(path, "0123456789")
    set oversized to CsvInspector.read_text_bounded(path, 5)
    expect oversized.ok to be no
    expect contains(oversized.message, "exceeds size limit") to be yes
    bytes.write(path, [255, 61, 49])
    set invalid to CsvInspector.read_text_bounded(path, 100)
    expect invalid.ok to be no
    expect contains(invalid.message, "cannot read file") to be yes
    if files.exists(path) then
        files.delete(path)
    end
end

test "hardening: non-finite numeric values are excluded from stats and JSON"
    import CsvInspector
    import uuid
    set nan to nothing
    set inf to nothing
    try
        set nan to 0.0 / 0.0
        set inf to 1.0 / 0.0
    catch non_finite_error
        set nan to nothing
        set inf to nothing
    end
    expect CsvInspector.number_or_nothing("NaN") is nothing to be yes
    expect CsvInspector.number_or_nothing("Infinity") is nothing to be yes
    expect CsvInspector.number_or_nothing("-Infinity") is nothing to be yes
    set text_table to {headers: ["v"], rows: [["NaN"], ["1"], ["Infinity"], ["2"], ["-Infinity"]]}
    set text_summary to CsvInspector.stats_for_column(text_table, "v")
    expect text_summary.numeric to be 2
    expect text_summary.sum to be 3
    set text_rendered to CsvInspector.render_output(text_table, {output: "json", show_stats: yes})
    set text_parsed to json.parse(text_rendered)
    expect text_parsed.count to be 5
    expect text_parsed.rows[0][0] to be "NaN"
    expect text_parsed.stats[0].numeric to be 2
    expect text_parsed.stats[0].sum to be 3
    if nan is not nothing then
        expect CsvInspector.number_or_nothing(nan) is nothing to be yes
        expect CsvInspector.number_or_nothing(inf) is nothing to be yes
        set table to {headers: ["v"], rows: [[nan], ["1"], [inf], ["2"]]}
        set summary to CsvInspector.stats_for_column(table, "v")
        expect summary.numeric to be 2
        expect summary.sum to be 3
        set rendered to CsvInspector.render_output(table, {output: "json"})
        expect contains(rendered, "NaN") to be no
        expect contains(rendered, "Infinity") to be no
        set parsed to json.parse(rendered)
        expect parsed.count to be 4
    end
end

test "hardening: snapshot backup cannot overwrite input or load file"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set input_path to "tests/csv_inspector_hardening_alias_" + suffix + ".csv"
    set backup_input to "tests/csv_inspector_hardening_alias_" + suffix + "_snapshot.json.bak"
    for each name in path.list("tests")
        if starts_with(name, "csv_inspector_hardening_alias_" + suffix) then
            files.delete(path.join("tests", name))
        end
    end
    files.write(backup_input, "a\n1\n")
    set parsed to CsvInspector.parse_arguments([backup_input, "--save", "tests/csv_inspector_hardening_alias_" + suffix + "_snapshot.json"])
    expect parsed.error is not nothing to be yes
    expect contains(parsed.error, "input") to be yes
    set cli to CsvInspector.run_cli(["--allow-unkeyed-snapshot", backup_input, "--save", "tests/csv_inspector_hardening_alias_" + suffix + "_snapshot.json", "--count"])
    expect cli.ok to be no
    expect files.read(backup_input) to be "a\n1\n"
    expect files.exists("tests/csv_inspector_hardening_alias_" + suffix + "_snapshot.json") to be no
    set load_alias to CsvInspector.parse_arguments(["--load", backup_input, "--save", "tests/csv_inspector_hardening_alias_" + suffix + "_snapshot.json"])
    expect load_alias.error is not nothing to be yes
    set lock_alias to CsvInspector.parse_arguments(["tests/csv_inspector_hardening_alias_" + suffix + ".csv", "--save", "tests/csv_inspector_hardening_alias_" + suffix + "_snapshot.json", "--lock", "tests/csv_inspector_hardening_alias_" + suffix + "_snapshot.json.bak"])
    expect lock_alias.error is not nothing to be yes
    for each name in path.list("tests")
        if starts_with(name, "csv_inspector_hardening_alias_" + suffix) then
            files.delete(path.join("tests", name))
        end
    end
end

test "hardening: invalid snapshot offset and limit are rejected while optional values round trip"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set path to "tests/csv_inspector_hardening_neg_options_" + suffix + ".json"
    for each name in path.list("tests")
        if starts_with(name, "csv_inspector_hardening_neg_options_" + suffix) then
            files.delete(path.join("tests", name))
        end
    end
    set table to CsvInspector.parse("a\n1\n")
    set rejected_limit to CsvInspector.save_snapshot_unkeyed(path, table, {saved_options: {limit: -2}})
    expect rejected_limit.ok to be no
    expect contains(rejected_limit.message, "invalid snapshot limit option") to be yes
    expect files.exists(path) to be no
    set rejected_offset to CsvInspector.save_snapshot_unkeyed(path, table, {saved_options: {offset: -3}})
    expect rejected_offset.ok to be no
    expect contains(rejected_offset.message, "invalid snapshot offset option") to be yes
    expect files.exists(path) to be no
    set rejected_fraction to CsvInspector.save_snapshot_unkeyed(path, table, {saved_options: {limit: 1.5}})
    expect rejected_fraction.ok to be no
    expect contains(rejected_fraction.message, "invalid snapshot limit option") to be yes
    expect files.exists(path) to be no
    set saved to CsvInspector.save_snapshot_unkeyed(path, table, {saved_options: {max_width: -4, lock_timeout: -1, lock_poll: -2, unknown: yes}})
    expect saved.ok to be yes
    set loaded to CsvInspector.load_snapshot_unkeyed(path)
    expect loaded.ok to be yes
    expect loaded.payload.options.max_width to be 24
    expect loaded.payload.options.lock_timeout to be 0
    expect loaded.payload.options.lock_poll to be 0.05
    files.delete(path)
end

test "hardening: oversize snapshot is rejected before backup rotation"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set path to "tests/csv_inspector_hardening_oversize_" + suffix + ".json"
    for each name in path.list("tests")
        if starts_with(name, "csv_inspector_hardening_oversize_" + suffix) then
            files.delete(path.join("tests", name))
        end
    end
    expect CsvInspector.save_snapshot_unkeyed(path, CsvInspector.parse("a\n1\n"), {}).ok to be yes
    set before to files.read(path)
    set big to "x"
    set i to 0
    while i < 24
        set big to big + big
        set i to i + 1
    end
    set big to big + "x"
    set oversized to {headers: ["a"], rows: [[big]]}
    set saved to CsvInspector.save_snapshot_unkeyed(path, oversized, {})
    expect saved.ok to be no
    expect contains(saved.message, "size limit") to be yes
    expect files.read(path) to be before
    expect files.exists(path + ".bak") to be no
    files.delete(path)
end

test "hardening: row flood input is rejected before full expansion"
    import CsvInspector
    import uuid
    set flood to "\n"
    set i to 0
    while i < 20
        set flood to flood + flood
        set i to i + 1
    end
    set parsed to CsvInspector.parse_with_options("a,b\n" + flood, {})
    expect parsed.ok to be no
    expect contains(parsed.message, "too many records") to be yes
end

test "hardening: formula neutralization covers full unicode whitespace and format set"
    import CsvInspector
    import uuid
    set chars to ["\u202F", "\u180E", "\u2007", "\u2065", "\u00AD", "\u0085"]
    for each ch in chars
        set table to {headers: ["h"], rows: [[ch + "=1"]]}
        set rendered to CsvInspector.render_csv(table)
        expect contains(rendered, "\n'") to be yes
        expect contains(rendered, "\n=") to be no
        expect contains(rendered, "=1") to be yes
    end
end

test "hardening: too many filters is rejected and filter work is bounded"
    import CsvInspector
    import uuid
    set args to ["x.csv"]
    set i to 0
    while i < 1001
        append("args", "--filter")
        append("args", "a")
        append("args", "equals")
        append("args", "1")
        set i to i + 1
    end
    set parsed to CsvInspector.parse_arguments(args)
    expect parsed.error is not nothing to be yes
    expect contains(parsed.error, "too many") to be yes
    set table to CsvInspector.parse("a\n1\n2\n")
    expect length(CsvInspector.apply_filters(table, [{column: "a", operator: "equals", value: "1"}]).rows) to be 1
end

test "hardening: cli results expose nonzero exit codes for failures"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set missing to CsvInspector.run_cli(["--allow-unkeyed-snapshot", "--load", "tests/csv_inspector_hardening_missing_exit_" + suffix + ".json", "--no-recover"])
    expect missing.ok to be no
    expect missing.exit_code to be 1
    set version to CsvInspector.run_cli(["--version"])
    expect version.ok to be yes
    expect version.exit_code to be 0
end

test "hardening: malformed quote flood is rejected by the parse error budget"
    import CsvInspector
    import uuid
    set flood to "\"x\"x"
    set i to 0
    while i < 17
        set flood to flood + flood
        set i to i + 1
    end
    set parsed to CsvInspector.parse_with_options(flood, {delimiter: ","})
    expect parsed.ok to be no
    expect contains(parsed.message, "too many") to be yes
end

test "hardening: qualified bounded reads reject symlinks and non-regular files"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set symlink_path to "tests/fixtures/symlink-temp/state.json.tmp"
    set read to CsvInspector.read_text_bounded(symlink_path, 1024)
    expect read.ok to be no
    expect contains(read.message, "symbolic link") to be yes
    set snapshot_read to CsvInspector.read_snapshot_file_unkeyed(symlink_path)
    expect snapshot_read.ok to be no
    set lock_read to CsvInspector.read_lock(symlink_path)
    expect lock_read.ok to be no
    set okay_path to "tests/csv_inspector_hardening_bounded_" + suffix + ".txt"
    files.write(okay_path, "alpha\nbeta\n")
    set okay to CsvInspector.read_text_bounded(okay_path, 1024)
    expect okay.ok to be yes
    expect okay.text to be "alpha\nbeta\n"
    set directory_read to CsvInspector.read_text_bounded("tests", 1024)
    expect directory_read.ok to be no
    expect contains(directory_read.message, "not a regular file") to be yes
    files.delete(okay_path)
end

test "hardening: lock contention keeps the first live owner while waiting"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set lock_path to "tests/csv_inspector_hardening_wait_" + suffix + ".lock"
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    set pid to CsvInspector.current_pid()
    set session_a to CsvInspector.new_session(pid)
    set session_b to CsvInspector.new_session(pid)
    set first to CsvInspector.acquire_lock(lock_path, pid, session_a, "/proc")
    expect first.acquired to be yes
    set waiter to CsvInspector.acquire_lock_wait(lock_path, pid, session_b, "/proc", 0.05, 0.01)
    expect waiter.acquired to be no
    expect contains(waiter.message, "already running") to be yes
    expect contains(waiter.message, "waited") to be yes
    set still_there to CsvInspector.read_lock(lock_path)
    expect still_there.ok to be yes
    expect still_there.owner.session to be session_a
    expect CsvInspector.release_lock_session(lock_path, pid, session_a).ok to be yes
    set second to CsvInspector.acquire_lock(lock_path, pid, session_b, "/proc")
    expect second.acquired to be yes
    expect CsvInspector.release_lock_session(lock_path, pid, session_b).ok to be yes
    expect files.exists(lock_path) to be no
end

test "hardening: cli rejects negative limit and offset before snapshot save"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set input_path to "tests/csv_inspector_hardening_neg_cli_" + suffix + ".csv"
    set snapshot_path to "tests/csv_inspector_hardening_neg_cli_" + suffix + ".json"
    files.write(input_path, "a\n1\n2\n")
    for each option in ["--limit", "--offset"]
        set result to CsvInspector.run_cli(["--allow-unkeyed-snapshot", input_path, option, "-1", "--save", snapshot_path])
        expect result.ok to be no
        expect contains(result.message, "negative") to be yes
        expect files.exists(snapshot_path) to be no
    end
    files.delete(input_path)
end

test "hardening: snapshot rejects rows wider than the column limit before writing"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set path to "tests/csv_inspector_hardening_wide_" + suffix + ".json"
    if files.exists(path) then
        files.delete(path)
    end
    set wide to []
    set i to 0
    while i < 10001
        append("wide", "x")
        set i to i + 1
    end
    set saved to CsvInspector.save_snapshot_unkeyed(path, {headers: ["a"], rows: [wide]}, {})
    expect saved.ok to be no
    expect contains(saved.message, "size limit") to be yes
    expect files.exists(path) to be no
end

test "hardening: formula neutralization covers cited unicode prefix gaps"
    import CsvInspector
    import uuid
    import bytes
    set tag to bytes.text([243, 160, 128, 128])
    set prefixes to ["\u061C", "\u034F", "\u180B", "\u180C", "\u180D", "\u180F", tag]
    for each prefix in prefixes
        set cell to prefix + "=1"
        expect CsvInspector.csv_safe_cell(cell) to be "'" + cell
        set table to {headers: ["h"], rows: [[cell]]}
        set rendered to CsvInspector.render_csv(table)
        expect contains(rendered, "\n'") to be yes
        expect contains(rendered, "\n=") to be no
        expect contains(rendered, "=1") to be yes
    end
end

test "hardening: leading blank records do not displace the header"
    import CsvInspector
    import uuid
    set table to CsvInspector.parse_with_options("\n\na,b\n1,2\n", {})
    expect table.ok to be yes
    expect table.headers to be ["a", "b"]
    expect table.rows to be [["1", "2"]]
    set comma_blank to CsvInspector.parse_with_options(",\na,b\n1,2\n", {})
    expect comma_blank.headers to be ["a", "b"]
    expect comma_blank.rows to be [["1", "2"]]
end

test "hardening: quoted newlines are not mistaken for record floods"
    import CsvInspector
    import uuid
    set newlines to "\n"
    set i to 0
    while i < 20
        set newlines to newlines + newlines
        set i to i + 1
    end
    expect CsvInspector.scan_linebreak_over_limit("\"" + newlines + "\"") to be no
    set small_nl to "x\n"
    set i to 0
    while i < 12
        set small_nl to small_nl + small_nl
        set i to i + 1
    end
    set table to CsvInspector.parse_with_options("a\n\"" + small_nl + "\"\n", {})
    expect table.ok to be yes
    expect length(table.rows) to be 1
    expect table.rows[0][0] to be small_nl
end

test "hardening: snapshot and lock JSON depth is bounded before parsing"
    import CsvInspector
    import uuid
    set prefix to "csv_inspector_hardening_deep_" + text.replace(uuid.generate(), "-", "")
    for each name in path.list("tests")
        if starts_with(name, prefix) then
            files.delete(path.join("tests", name))
        end
    end
    set deep to ""
    set i to 0
    while i < 100
        set deep to deep + "["
        set i to i + 1
    end
    set i to 0
    while i < 100
        set deep to deep + "]"
        set i to i + 1
    end
    set line to hash_sha256(deep) + " " + deep
    set parsed_line to CsvInspector.parse_snapshot_line_unkeyed(line)
    expect parsed_line.ok to be no
    expect contains(parsed_line.message, "structure limits") to be yes
    set path to "tests/" + prefix + ".json"
    files.write(path, line + "\n")
    set loaded to CsvInspector.load_snapshot_unkeyed(path)
    expect loaded.ok to be no
    expect contains(loaded.message, "structure limits") to be yes
    expect CsvInspector.looks_like_snapshot(path) to be no
    set lock_path to "tests/" + prefix + ".lock"
    files.write(lock_path, deep + "\n")
    set lock_read to CsvInspector.read_lock(lock_path)
    expect lock_read.ok to be no
    expect contains(lock_read.message, "structure limits") to be yes
    for each name in path.list("tests")
        if starts_with(name, prefix) then
            files.delete(path.join("tests", name))
        end
    end
end

test "hardening: snapshot and lock diagnostics escape terminal controls in paths"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set esc to "\u001B"
    set bidi to "\u202E"
    set evil to "tests/csv_inspector_hardening_" + suffix + "_" + esc + bidi + "_missing.json"
    set read to CsvInspector.read_snapshot_file_unkeyed(evil)
    expect read.ok to be no
    expect contains(read.message, "snapshot not found") to be yes
    expect contains(read.message, esc) to be no
    expect contains(read.message, bidi) to be no
    set recovered to CsvInspector.load_or_recover_snapshot_unkeyed(evil)
    expect recovered.ok to be no
    expect contains(recovered.message, esc) to be no
    expect contains(recovered.message, bidi) to be no
    set saved to CsvInspector.save_snapshot_unkeyed("tests/no-such-dir-" + esc + bidi + "/x.json", CsvInspector.parse("a\n1\n"), {})
    expect saved.ok to be no
    expect contains(saved.message, esc) to be no
    expect contains(saved.message, bidi) to be no
    set bounded to CsvInspector.read_text_bounded(evil, 16)
    expect bounded.ok to be no
    expect contains(bounded.message, esc) to be no
    expect contains(bounded.message, bidi) to be no
    set lock_path to "tests/csv_inspector_hardening_" + suffix + "_" + esc + bidi + ".lock"
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
    files.write(lock_path, "{\"pid\": ")
    set pid to CsvInspector.current_pid()
    set acquired to CsvInspector.acquire_lock(lock_path, pid, "session", "/proc")
    expect acquired.ok to be no
    expect acquired.acquired to be no
    expect contains(acquired.message, "malformed") to be yes
    expect contains(acquired.message, esc) to be no
    expect contains(acquired.message, bidi) to be no
    if files.exists(lock_path) then
        files.delete(lock_path)
    end
end

test "hardening: extreme exponents compare and sort without saturation"
    import CsvInspector
    import uuid
    set table to CsvInspector.parse("v\n1e1000000000\n1e999999999\n10e999999999\n-1e1000000000\n0.1e-999999999\n1e-1000000000\n")
    expect length(CsvInspector.filter_rows(table, "v", "equals", "1e1000000000").rows) to be 2
    expect length(CsvInspector.filter_rows(table, "v", "equals", "1e-1000000000").rows) to be 2
    expect length(CsvInspector.filter_rows(table, "v", "less than", "1e1000000000").rows) to be 4
    expect length(CsvInspector.filter_rows(table, "v", "greater than", "1e1000000000").rows) to be 0
    expect length(CsvInspector.filter_rows(table, "v", "greater than", "1e999999999").rows) to be 2
    set sorted to CsvInspector.sort_rows(table, "v", no)
    expect CsvInspector.column_values(sorted, "v") to be ["-1e1000000000", "0.1e-999999999", "1e-1000000000", "1e999999999", "1e1000000000", "10e999999999"]
end

test "hardening: large integer statistics use exact decimal arithmetic"
    import CsvInspector
    import uuid
    set pair to CsvInspector.parse("v\n9007199254740992\n9007199254740994\n")
    set stats to CsvInspector.stats_for_column(pair, "v")
    expect to_text(stats.sum) to be "18014398509481986"
    expect to_text(stats.mean) to be "9007199254740993"
    expect to_text(stats.median) to be "9007199254740993"
    expect stats.variance to be 1
    expect stats.stddev to be 1
    set fractional to CsvInspector.parse("v\n9007199254740992.5\n9007199254740993.5\n")
    set fstats to CsvInspector.stats_for_column(fractional, "v")
    expect to_text(fstats.sum) to be "18014398509481986"
    expect to_text(fstats.mean) to be "9007199254740993"
    expect to_text(fstats.median) to be "9007199254740993"
    expect fstats.variance to be 0.25
    expect fstats.stddev to be 0.5
end

test "hardening: parser cell budget rejects total and ragged expansion floods"
    import CsvInspector
    import uuid
    set headers to []
    set i to 0
    while i < 10000
        append("headers", "h")
        set i to i + 1
    end
    set header_line to text.join(headers, ",")
    set rows_text to "1"
    set i to 1
    while i < 21
        set rows_text to rows_text + "\n1"
        set i to i + 1
    end
    set ragged to CsvInspector.parse_with_options(header_line + "\n" + rows_text + "\n", {delimiter: ","})
    expect ragged.ok to be no
    expect contains(ragged.message, "too many cells") to be yes
    set row_parts to []
    set i to 0
    while i < 10000
        append("row_parts", "1")
        set i to i + 1
    end
    set row_line to text.join(row_parts, ",")
    set flood_text to header_line + "\n"
    set i to 0
    while i < 20
        set flood_text to flood_text + row_line + "\n"
        set i to i + 1
    end
    set flood to CsvInspector.parse_with_options(flood_text, {delimiter: ","})
    expect flood.ok to be no
    expect contains(flood.message, "too many cells") to be yes
end

test "hardening: stats sort render and width work is bounded"
    import CsvInspector
    import uuid
    set headers to []
    set i to 0
    while i < 129
        append("headers", "h" + to_text(i))
        set i to i + 1
    end
    set wide_table to {headers: headers, rows: []}
    expect CsvInspector.stats_for_column(wide_table, "h0") is nothing to be yes
    expect CsvInspector.stats(wide_table) to be []
    set render_headers to []
    set i to 0
    while i < 1001
        append("render_headers", "h")
        set i to i + 1
    end
    set render_rows to []
    set i to 0
    while i < 1000
        append("render_rows", [])
        set i to i + 1
    end
    set oversized to {headers: render_headers, rows: render_rows}
    expect CsvInspector.render_with_width(oversized, 10) to be "Error: render exceeds cell limit"
    expect CsvInspector.render_csv(oversized) to be "Error: render exceeds cell limit"
    expect CsvInspector.render_output(oversized, {output: "json"}) to be "Error: render exceeds cell limit"
    expect CsvInspector.column_widths(oversized, 10) to be []
    set many_rows to []
    set i to 0
    while i < 100001
        append("many_rows", ["1"])
        set i to i + 1
    end
    set big_table to {headers: ["a"], rows: many_rows}
    set sorted to CsvInspector.sort_rows(big_table, "a", no)
    expect sorted.ok to be no
    expect contains(sorted.message, "row limit") to be yes
    expect CsvInspector.stats_for_column(big_table, "a") is nothing to be yes
end

test "hardening: filter work overflow fails closed"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set path to "tests/csv_inspector_hardening_filter_work_" + suffix + ".csv"
    if files.exists(path) then
        files.delete(path)
    end
    set lines to ["a"]
    set i to 0
    while i < 50001
        append("lines", "1")
        set i to i + 1
    end
    set content to text.join(lines, "\n") + "\n"
    files.write(path, content)
    set table to CsvInspector.parse(content)
    set filters to [{column: "a", operator: "equals", value: "1"}, {column: "a", operator: "equals", value: "1"}]
    set filtered to CsvInspector.apply_filters(table, filters)
    expect filtered.ok to be no
    expect length(filtered.rows) to be 0
    expect contains(filtered.message, "filter work budget exceeded") to be yes
    set transformed to CsvInspector.transform_table(table, {filters: filters})
    expect transformed.ok to be no
    expect contains(transformed.message, "filter work budget exceeded") to be yes
    set cli to CsvInspector.run_cli([path, "--filter", "a", "equals", "1", "--filter", "a", "equals", "1"])
    expect cli.ok to be no
    expect contains(cli.message, "filter work budget exceeded") to be yes
    if files.exists(path) then
        files.delete(path)
    end
end

test "hardening: json sanitization recurses through nested cell structures"
    import CsvInspector
    import uuid
    set bidi to "\u202E"
    set bom to "\uFEFF"
    set cell to {label: "a" + bidi + "b", items: ["c" + bom + "d", {inner: "e" + bidi}], flag: yes, empty: nothing}
    set table to {headers: ["h" + bidi], rows: [[cell]]}
    set rendered to CsvInspector.render_output(table, {output: "json"})
    expect contains(rendered, bidi) to be no
    expect contains(rendered, bom) to be no
    set parsed to json.parse(rendered)
    expect parsed.headers[0] to be "h"
    expect parsed.rows[0][0].label to be "ab"
    expect parsed.rows[0][0].items[0] to be "cd"
    expect parsed.rows[0][0].items[1].inner to be "e"
    expect parsed.rows[0][0].flag to be yes
    expect parsed.rows[0][0].empty is nothing to be yes
    set deep to "leaf"
    set i to 0
    while i < 70
        set deep to [deep]
        set i to i + 1
    end
    set deep_table to {headers: ["h"], rows: [[deep]]}
    expect CsvInspector.render_output(deep_table, {output: "json"}) to be "Error: render exceeds cell limit"
end

test "hardening: snapshot save rejects invalid metadata and options before touching files"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set path to "tests/csv_inspector_hardening_bad_meta_" + suffix + ".json"
    for each name in path.list("tests")
        if starts_with(name, "csv_inspector_hardening_bad_meta_" + suffix) then
            files.delete(path.join("tests", name))
        end
    end
    expect CsvInspector.save_snapshot_unkeyed(path, CsvInspector.parse("a\n1\n"), {}).ok to be yes
    expect CsvInspector.save_snapshot_unkeyed(path, CsvInspector.parse("a\n2\n"), {}).ok to be yes
    set before to files.read(path)
    set before_backup to files.read(path + ".bak")
    set bad_metas to [
        {delimiter: "long"},
        {has_header: "yes"},
        {saved_options: {filters: "bad"}},
        {saved_options: {filters: [{column: "a", operator: "equals", value: {}}]}},
        {saved_options: {delimiter: "long"}},
        {saved_options: {output: "xml"}},
        {saved_options: {columns: [1]}}
    ]
    for each bad_meta in bad_metas
        set saved to CsvInspector.save_snapshot_unkeyed(path, CsvInspector.parse("a\n3\n"), bad_meta)
        expect saved.ok to be no
        expect contains(saved.message, "cannot write snapshot") to be yes
        expect files.read(path) to be before
        expect files.read(path + ".bak") to be before_backup
    end
    for each name in path.list("tests")
        if starts_with(name, "csv_inspector_hardening_bad_meta_" + suffix) then
            files.delete(path.join("tests", name))
        end
    end
end

test "hardening: snapshot validation rejects non-positive lock_poll and invalid delimiters"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set path to "tests/csv_inspector_hardening_bad_payload_" + suffix + ".json"
    if files.exists(path) then
        files.delete(path)
    end
    set table to {headers: ["a"], rows: [["1"]]}
    set base to {version: 1, app: "csv_inspector", source_hash: hash_sha256(json.stringify(table)), table: table}
    set bad_payloads to [
        {version: 1, app: "csv_inspector", source_hash: hash_sha256(json.stringify(table)), table: table, options: {lock_poll: 0}},
        {version: 1, app: "csv_inspector", source_hash: hash_sha256(json.stringify(table)), table: table, options: {lock_poll: -1}},
        {version: 1, app: "csv_inspector", source_hash: hash_sha256(json.stringify(table)), table: table, delimiter: "long"}
    ]
    for each bad_payload in bad_payloads
        files.write(path, CsvInspector.format_snapshot_unkeyed(bad_payload))
        set loaded to CsvInspector.load_snapshot_unkeyed(path)
        expect loaded.ok to be no
        expect contains(loaded.message, "valid") to be yes
    end
    files.write(path, CsvInspector.format_snapshot_unkeyed(base))
    expect CsvInspector.load_snapshot_unkeyed(path).ok to be yes
    files.delete(path)
end

test "hardening: transform helpers preserve parse errors and metadata"
    import CsvInspector
    import uuid
    set table to CsvInspector.parse_with_options("a,b\n\"unclosed,2\n", {strict: yes})
    expect table.ok to be no
    expect contains(table.message, "malformed") to be yes
    expect length(table.errors) > 0 to be yes
    set transformed to CsvInspector.transform_table(table, {limit: 1})
    expect transformed.ok to be no
    expect contains(transformed.message, "malformed") to be yes
    expect length(transformed.errors) > 0 to be yes
    set limited to CsvInspector.limit_rows(table, 1)
    expect limited.ok to be no
    expect contains(limited.message, "malformed") to be yes
    expect length(limited.errors) > 0 to be yes
    set filtered to CsvInspector.filter_rows(table, "a", "equals", "x")
    expect filtered.ok to be no
    expect length(filtered.errors) > 0 to be yes
    set sorted to CsvInspector.sort_rows(table, "a", no)
    expect sorted.ok to be no
    expect length(sorted.errors) > 0 to be yes
    set selected to CsvInspector.select_columns(table, ["a"])
    expect selected.ok to be no
    expect length(selected.errors) > 0 to be yes
    set unique to CsvInspector.unique_rows(table, "a")
    expect unique.ok to be no
    expect length(unique.errors) > 0 to be yes
    set offsetted to CsvInspector.offset_rows(table, 1)
    expect offsetted.ok to be no
    expect length(offsetted.errors) > 0 to be yes
    set applied to CsvInspector.apply_filters(table, [{column: "a", operator: "equals", value: "x"}])
    expect applied.ok to be no
    expect length(applied.errors) > 0 to be yes
    expect table.delimiter to be ","
end

test "hardening: exact statistics preserve close values above 1e150"
    import CsvInspector
    import uuid
    set large to "1"
    set i to 0
    while i < 200
        set large to large + "0"
        set i to i + 1
    end
    set large_plus_one to text.slice(large, 0, 200) + "1"
    set table to CsvInspector.parse("v\n" + large + "\n" + large_plus_one + "\n")
    set summary to CsvInspector.stats_for_column(table, "v")
    expect summary.numeric to be 2
    expect summary.distinct to be 2
    expect to_text(summary.min) to be large
    expect to_text(summary.max) to be large_plus_one
    set expected_sum to "2"
    set i to 0
    while i < 199
        set expected_sum to expected_sum + "0"
        set i to i + 1
    end
    set expected_sum to expected_sum + "1"
    expect to_text(summary.sum) to be expected_sum
    expect to_text(summary.mean) to be large + ".5"
    expect summary.variance to be 0.25
    expect summary.stddev to be 0.5
end
