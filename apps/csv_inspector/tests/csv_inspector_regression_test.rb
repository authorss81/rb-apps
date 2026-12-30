test "regression: oversized numeric stats render without overflow"
    import CsvInspector
    set single to CsvInspector.stats_for_column(CsvInspector.parse("v\n1e305\n"), "v")
    expect single.numeric to be 1
    expect single.sum to be 1e305
    expect single.mean to be 1e305
    expect single.median to be 1e305
    expect single.variance to be 0
    set one to CsvInspector.inspect_text("v\n1e305\n", {show_stats: yes})
    expect contains(one, "column") to be yes
    expect contains(one, "1e305") to be yes
    set pair to CsvInspector.parse("v\n1e308\n1e308\n")
    set stats to CsvInspector.stats_for_column(pair, "v")
    expect stats.numeric to be 2
    expect stats.sum is nothing to be yes
    expect stats.mean to be 1e308
    expect stats.variance to be 0
    expect stats.stddev to be 0
    set two to CsvInspector.inspect_text("v\n1e308\n1e308\n", {show_stats: yes})
    expect contains(two, "stddev") to be yes
end

test "regression: duplicate headers are normalized in linear-ish time"
    import CsvInspector
    set header_parts to []
    set row_parts to []
    set i to 0
    while i < 500
        append("header_parts", "a")
        append("row_parts", "1")
        set i to i + 1
    end
    set text to text.join(header_parts, ",") + "\n" + text.join(row_parts, ",") + "\n"
    set table to CsvInspector.parse(text)
    expect length(table.headers) to be 500
    expect table.headers[0] to be "a"
    expect table.headers[1] to be "a_2"
    expect table.headers[499] to be "a_500"
    expect length(table.rows[0]) to be 500
end

test "regression: large sorts stay within the step budget"
    import CsvInspector
    set lines to ["v,name"]
    set i to 1
    while i <= 3000
        append("lines", to_text((i * 7919) mod 1000003) + ",row" + to_text(i))
        set i to i + 1
    end
    set table to CsvInspector.parse(text.join(lines, "\n") + "\n")
    set sorted to CsvInspector.sort_rows(table, "v", no)
    expect length(sorted.rows) to be 3000
    expect sorted.rows[0][0] to be "375"
    set descending to CsvInspector.sort_rows(table, "v", yes)
    expect length(descending.rows) to be 3000
    expect descending.rows[0][0] to be "999836"
end

test "regression: large unique reductions stay within the step budget"
    import CsvInspector
    set lines to ["v,name"]
    set i to 1
    while i <= 30000
        append("lines", to_text(i) + ",row" + to_text(i))
        set i to i + 1
    end
    set table to CsvInspector.parse(text.join(lines, "\n") + "\n")
    set by_name to CsvInspector.unique_rows(table, "name")
    expect length(by_name.rows) to be 30000
    set whole to CsvInspector.unique_rows(table, nothing)
    expect length(whole.rows) to be 30000
    set duplicated to CsvInspector.parse("a,b\n1,2\n1,2\n2,2\n")
    expect length(CsvInspector.unique_rows(duplicated, "a").rows) to be 2
end

test "regression: whole-row uniqueness does not collide on unit separators"
    import CsvInspector
    set table to {headers: ["a", "b"], rows: [["x\u001Fy", "z"], ["x", "y\u001Fz"], ["x\u001Fy", "z"]]}
    set unique to CsvInspector.unique_rows(table, nothing)
    expect length(unique.rows) to be 2
    expect unique.rows[0] to be ["x\u001Fy", "z"]
    expect unique.rows[1] to be ["x", "y\u001Fz"]
end

test "regression: delimiter space and fractional limits are honored"
    import CsvInspector
    set table to CsvInspector.parse_with_options("a b\n1 2\n3 4\n", {delimiter: " "})
    expect table.headers to be ["a", "b"]
    expect table.rows[0] to be ["1", "2"]
    set options to CsvInspector.parse_arguments(["x.csv", "--delimiter", " "])
    expect options.error is nothing to be yes
    expect options.options.delimiter to be " "
    expect CsvInspector.resolve_delimiter(" ") to be " "
    set rows to CsvInspector.parse("v\n1\n2\n3\n")
    expect length(CsvInspector.limit_rows(rows, 2.9).rows) to be 2
    expect length(CsvInspector.limit_rows(rows, -4).rows) to be 0
    expect CsvInspector.parse(nothing).rows to be []
    expect CsvInspector.parse(nothing).headers to be []
    expect CsvInspector.inspect_text("v\n1\n", {limit: 2.9}) to be "v\n-\n1"
end

test "regression: csv export neutralizes spreadsheet formulas by default"
    import CsvInspector
    set table to {headers: ["a"], rows: [["=1+1"], ["+1"], ["-1"], ["@x"], ["\t=1"], ["\r=1"], ["\uFEFF=1"], ["safe"]]}
    set raw to CsvInspector.render_csv(table)
    expect contains(raw, "'=1+1") to be yes
    expect contains(raw, "'+1") to be yes
    expect contains(raw, "'-1") to be yes
    expect contains(raw, "'@x") to be yes
    expect contains(raw, "'\t=1") to be yes
    expect contains(raw, "'\r=1") to be yes
    expect contains(raw, "'=1") to be yes
    expect contains(raw, "\uFEFF") to be no
    expect contains(raw, "\nsafe") to be yes
    set unsafe to CsvInspector.render_csv_with_options(table, {sanitize_csv: no})
    expect contains(unsafe, "'=1+1") to be no
    expect contains(unsafe, "\n=1+1") to be yes
end

test "regression: run_cli sanitizes csv by default and can opt out"
    import CsvInspector
    import uuid
    set path to "tests/csv_inspector_regression_formula_" + text.replace(uuid.generate(), "-", "") + ".csv"
    if files.exists(path) then
        files.delete(path)
    end
    files.write(path, "a\n=1+1\n")
    set exported to CsvInspector.run_cli([path, "--sanitize-csv", "--output", "csv"])
    expect exported.ok to be yes
    expect contains(exported.output, "'=1+1") to be yes
    set plain to CsvInspector.run_cli([path, "--output", "csv"])
    expect plain.ok to be yes
    expect contains(plain.output, "'=1+1") to be yes
    set unsafe to CsvInspector.run_cli([path, "--no-sanitize-csv", "--output", "csv"])
    expect unsafe.ok to be yes
    expect contains(unsafe.output, "'=1+1") to be no
    expect contains(unsafe.output, "\n=1+1") to be yes
    files.delete(path)
end

test "regression: loading a non-snapshot never renames the user file"
    import CsvInspector
    import uuid
    set prefix to "csv_inspector_regression_plain_load_" + text.replace(uuid.generate(), "-", "")
    set path to "tests/" + prefix + ".csv"
    for each name in path.list("tests")
        if starts_with(name, prefix) then
            files.delete(path.join("tests", name))
        end
    end
    files.write(path, "important,data\n1,2\n")
    set loaded to CsvInspector.run_cli(["--allow-unkeyed-snapshot", "--load", path])
    expect loaded.ok to be no
    expect files.exists(path) to be yes
    expect files.read(path) to be "important,data\n1,2\n"
    for each name in path.list("tests")
        if starts_with(name, prefix) then
            files.delete(path.join("tests", name))
        end
    end
end

test "regression: snapshot writes reject symlink targets without touching victims"
    import CsvInspector
    import uuid
    set suffix to text.replace(uuid.generate(), "-", "")
    set victim to "tests/csv_inspector_regression_symlink_victim_" + suffix + ".txt"
    files.write(victim, "victim-data\n")
    set before to files.read(victim)
    set victim_real to to_text(path.realpath(victim))
    set before_matches to CsvInspector.matching_bound_descriptor_entries(victim_real)
    set victim_handle to files.open_lines(victim)
    set target to CsvInspector.find_new_matching_descriptor(victim_real, before_matches)
    expect target is not "" to be yes
    set first to CsvInspector.parse("a\n1\n")
    set saved to CsvInspector.save_snapshot_unkeyed(target, first, {})
    expect saved.ok to be no
    expect contains(saved.message, "not a regular file") to be yes
    expect files.read(victim) to be before
    expect CsvInspector.lstat_optional(target).is_symlink to be yes
    CsvInspector.close_handle_quiet(victim_handle)
    files.delete(victim)
end

test "regression: lock paths may not alias source snapshot or backup"
    import CsvInspector
    import uuid
    set dir to "tests"
    set prefix to "csv_inspector_regression_lock_" + text.replace(uuid.generate(), "-", "")
    set source to "tests/" + prefix + "in.csv"
    set snapshot to "tests/" + prefix + "state.json"
    for each name in path.list(dir)
        if starts_with(name, prefix) then
            files.delete(path.join(dir, name))
        end
    end
    files.write(source, "a\n1\n")
    set source_alias to CsvInspector.run_cli(["--allow-unkeyed-snapshot", source, "--save", snapshot, "--lock", source, "--count"])
    expect source_alias.ok to be no
    expect contains(source_alias.message, "--lock must not match") to be yes
    expect files.exists(source) to be yes
    expect files.read(source) to be "a\n1\n"
    expect files.exists(snapshot) to be no
    set snapshot_alias to CsvInspector.run_cli(["--allow-unkeyed-snapshot", source, "--save", snapshot, "--lock", snapshot, "--count"])
    expect snapshot_alias.ok to be no
    expect files.exists(snapshot) to be no
    set backup_alias to CsvInspector.run_cli(["--allow-unkeyed-snapshot", source, "--save", snapshot, "--lock", snapshot + ".bak", "--count"])
    expect backup_alias.ok to be no
    expect contains(backup_alias.message, "--lock must not match") to be yes
    expect files.exists(snapshot) to be no
    for each name in path.list(dir)
        if starts_with(name, prefix) then
            files.delete(path.join(dir, name))
        end
    end
end

test "regression: snapshots verify the source hash as well as the checksum"
    import CsvInspector
    import uuid
    set path to "tests/csv_inspector_regression_hash_" + text.replace(uuid.generate(), "-", "") + ".json"
    if files.exists(path) then
        files.delete(path)
    end
    set original to {headers: ["a"], rows: [["1"]]}
    set tampered to {headers: ["a"], rows: [["2"]]}
    set payload to {version: 1, app: "csv_inspector", source_hash: hash_sha256(json.stringify(original)), table: tampered}
    files.write(path, CsvInspector.format_snapshot_unkeyed(payload))
    set loaded to CsvInspector.load_snapshot_unkeyed(path)
    expect loaded.ok to be no
    expect contains(loaded.message, "hash mismatch") to be yes
    files.delete(path)
end
