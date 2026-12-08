test "app-jq: JSON parser reports deterministic byte offsets"
    import jq_core
    set good to jq_core.jq_parse_json("{\"a\": [1, 2]}")
    expect good.ok to be yes
    expect good.value.a[0] to be 1
    expect good.value.a[1] to be 2
    set bad to jq_core.jq_parse_json("[1, 2,]")
    expect bad.ok to be no
    expect text.contains(bad.message, "trailing comma") to be yes
    expect text.contains(bad.message, "byte 6") to be yes
    set tail to jq_core.jq_parse_json("1 2")
    expect tail.ok to be no
    expect text.contains(tail.message, "unexpected trailing data") to be yes
    expect text.contains(tail.message, "byte 2") to be yes
    set object_bad to jq_core.jq_parse_json("{\"a\": 1,}")
    expect object_bad.ok to be no
    expect text.contains(object_bad.message, "trailing comma") to be yes
end

test "app-jq: JSON streams isolate malformed records"
    import jq_core
    set streamed to jq_core.jq_parse_stream("{\"a\": 1}\nnot json\n{\"a\": 3}\n")
    expect streamed.ok to be no
    expect length(streamed.values) to be 2
    expect length(streamed.records) to be 3
    expect length(streamed.errors) to be 1
    expect streamed.values[0].a to be 1
    expect streamed.values[1].a to be 3
    expect streamed.errors[0].line to be 2
    expect streamed.records[1].ok to be no
    set ndjson to jq_core.jq_parse_ndjson("1\n2\nbad\n4\n")
    expect length(ndjson.values) to be 3
    expect length(ndjson.errors) to be 1
    expect ndjson.values to be [1, 2, 4]
    set clean to jq_core.jq_parse_stream("1\n2\n3\n")
    expect clean.ok to be yes
    expect length(clean.errors) to be 0
    expect clean.records[2].line to be 3
end

test "app-jq: malformed UTF-8 is rejected without crashing"
    import jq_core
    set leading to jq_core.jq_parse_bytes([255, 254, 65])
    expect leading.ok to be no
    expect text.contains(leading.message, "UTF-8") to be yes
    set truncated to jq_core.jq_parse_bytes([65, 226, 130])
    expect truncated.ok to be no
    expect text.contains(truncated.message, "UTF-8") to be yes
    set continuation to jq_core.jq_parse_bytes([65, 128])
    expect continuation.ok to be no
    expect text.contains(continuation.message, "UTF-8") to be yes
    set overlong to jq_core.jq_parse_bytes([224, 128, 128])
    expect overlong.ok to be no
    expect text.contains(overlong.message, "UTF-8") to be yes
    set surrogate to jq_core.jq_parse_bytes([237, 160, 128])
    expect surrogate.ok to be no
    expect text.contains(surrogate.message, "UTF-8") to be yes
    set out_of_range to jq_core.jq_parse_bytes([244, 144, 128, 128])
    expect out_of_range.ok to be no
    expect text.contains(out_of_range.message, "UTF-8") to be yes
    set valid to jq_core.jq_parse_bytes([104, 105])
    expect valid.ok to be yes
    expect valid.text to be "hi"
end

test "app-jq: deeply nested JSON is rejected, not crashed"
    import jq_core
    set deep to jq_core.jq_parse_json(jq_core.jq_repeat_text("[", 200) + jq_core.jq_repeat_text("]", 200))
    expect deep.ok to be no
    expect text.contains(deep.message, "depth") to be yes
    set deep_object to jq_core.jq_parse_json(jq_core.jq_repeat_text("{\"a\":", 200) + "1" + jq_core.jq_repeat_text("}", 200))
    expect deep_object.ok to be no
    expect text.contains(deep_object.message, "depth") to be yes
end

test "app-jq: lexer and parser accept jq constructs"
    import jq_filter
    set pipeline to jq_filter.jq_parse_filter(".items[] | select(.active) | {name, n: (.tags | length)}")
    expect pipeline.ok to be yes
    expect pipeline.ast.kind to be "pipe"
    set reduced to jq_filter.jq_parse_filter("reduce .[] as $x (0; . + $x)")
    expect reduced.ok to be yes
    expect reduced.ast.kind to be "reduce"
    set branched to jq_filter.jq_parse_filter("if .a > 1 then \"big\" elif .b then \"b\" else \"c\" end")
    expect branched.ok to be yes
    expect branched.ast.kind to be "if"
    set sliced to jq_filter.jq_parse_filter(".[1:3]")
    expect sliced.ok to be yes
    expect sliced.ast.kind to be "slice"
    set optional to jq_filter.jq_parse_filter(".a?")
    expect optional.ok to be yes
    expect optional.ast.kind to be "optional"
    set bad to jq_filter.jq_parse_filter(".a |")
    expect bad.ok to be no
    expect text.contains(bad.message, "unexpected") to be yes
end

test "app-jq: filter parser rejects pathological nesting"
    import jq_core
    import jq_filter
    set parens to jq_core.jq_repeat_text("(", 200) + "." + jq_core.jq_repeat_text(")", 200)
    set parsed_parens to jq_filter.jq_parse_filter(parens)
    expect parsed_parens.ok to be no
    expect text.contains(parsed_parens.message, "nesting") to be yes
    set brackets to jq_core.jq_repeat_text("[", 200) + "1" + jq_core.jq_repeat_text("]", 200)
    set parsed_brackets to jq_filter.jq_parse_filter(brackets)
    expect parsed_brackets.ok to be no
    expect text.contains(parsed_brackets.message, "nesting") to be yes
    set nots to jq_core.jq_repeat_text("not ", 200) + "true"
    set parsed_nots to jq_filter.jq_parse_filter(nots)
    expect parsed_nots.ok to be no
    expect text.contains(parsed_nots.message, "nesting") to be yes
    set ifs to jq_core.jq_repeat_text("if true then ", 200) + "1" + jq_core.jq_repeat_text(" end", 200)
    set parsed_ifs to jq_filter.jq_parse_filter(ifs)
    expect parsed_ifs.ok to be no
    expect text.contains(parsed_ifs.message, "nesting") to be yes
    set pipes to ""
    set pipes_i to 0
    while pipes_i < 200
        set pipes to pipes + "1|"
        set pipes_i to pipes_i + 1
    end
    set parsed_pipes to jq_filter.jq_parse_filter(pipes + "1")
    expect parsed_pipes.ok to be no
    expect text.contains(parsed_pipes.message, "nesting") to be yes
end

test "app-jq: path navigation and null-safe pipelines"
    import jq_cli
    expect jq_cli.run_filter(".a.b", {a: {b: 2}}).values to be [2]
    expect jq_cli.run_filter(".missing", {a: 1}).values to be [nothing]
    expect jq_cli.run_filter(".a.b", {a: nothing}).values to be [nothing]
    expect jq_cli.run_filter(".a.b // \"fallback\"", {}).values to be ["fallback"]
    expect jq_cli.run_filter(".a.missing // 9", {a: {b: 1}}).values to be [9]
    expect jq_cli.run_filter(".a?", 5).values to be []
    expect jq_cli.run_filter(".a[1]", {a: [10, 20, 30]}).values to be [20]
    expect jq_cli.run_filter(".[-1]", [10, 20, 30]).values to be [30]
    expect jq_cli.run_filter(".[1:3]", [0, 1, 2, 3]).values to be [[1, 2]]
    expect jq_cli.run_filter(".[]", [1, 2, 3]).values to be [1, 2, 3]
    expect jq_cli.run_filter(".[\"x\"]", {x: 7}).values to be [7]
    expect jq_cli.run_filter(".[0]", "abc").values to be ["a"]
    expect jq_cli.run_filter(".[] | . + 1", [1, 2, 3]).values to be [2, 3, 4]
end

test "app-jq: out-of-range indexes stay null while slices clamp"
    import jq_cli
    expect jq_cli.run_filter(".[-10]", [1, 2, 3]).values to be [nothing]
    expect jq_cli.run_filter(".[-4]", [1, 2, 3]).values to be [nothing]
    expect jq_cli.run_filter(".[3]", [1, 2, 3]).values to be [nothing]
    expect jq_cli.run_filter(".[99]", [1, 2, 3]).values to be [nothing]
    expect jq_cli.run_filter("nth(-10)", [1, 2, 3]).values to be []
    expect jq_cli.run_filter("nth(-4)", [1, 2, 3]).values to be []
    expect jq_cli.run_filter("nth(99)", [1, 2, 3]).values to be []
    expect jq_cli.run_filter(".[-10]", "abc").values to be [nothing]
    expect jq_cli.run_filter(".[3]", "abc").values to be [nothing]
    expect jq_cli.run_filter(".[-10:2]", [1, 2, 3]).values to be [[1, 2]]
    expect jq_cli.run_filter(".[-10:-5]", [1, 2, 3]).values to be [[]]
    expect jq_cli.run_filter(".[2:-10]", [1, 2, 3]).values to be [[]]
    expect jq_cli.run_filter(".[5:10]", [1, 2, 3]).values to be [[]]
    expect jq_cli.run_filter(".[-2:]", [1, 2, 3]).values to be [[2, 3]]
    expect jq_cli.run_filter(".[:-10]", [1, 2, 3]).values to be [[]]
end

test "app-jq: map, select and reduce over the fixture suite"
    import jq_cli
    import jq_core
    set users_text to files.read("tests/fixtures/users.json")
    set users to jq_core.jq_parse_json(users_text)
    expect users.ok to be yes
    set active_names to jq_cli.run_filter("map(select(.active)) | map(.name)", users.value)
    expect active_names.ok to be yes
    expect active_names.values to be [["Ada", "Linus"]]
    set older to jq_cli.run_filter("[.[] | select(.age >= 40) | .name]", users.value)
    expect older.values to be [["Grace", "Linus"]]
    set cities to jq_cli.run_filter("map(.address.city // \"unknown\")", users.value)
    expect cities.values to be [["London", "New York", "unknown"]]
    set total to jq_cli.run_filter("reduce .[] as $u (0; . + $u.age)", users.value)
    expect total.values to be [135]
    set coders to jq_cli.run_filter(".[] | select(.tags | any(. == \"code\")) | .name", users.value)
    expect coders.values to be ["Ada", "Grace"]
    set sorted to jq_cli.run_filter("sort_by(.age) | map(.name)", users.value)
    expect sorted.values to be [["Ada", "Grace", "Linus"]]
    set summary to jq_cli.run_filter("map({name: .name, tags: (.tags | length)})", users.value)
    expect summary.values[0][0].name to be "Ada"
    expect summary.values[0][0].tags to be 2
    set grouped to jq_cli.run_filter("group_by(.active) | map(length)", users.value)
    expect grouped.values to be [[1, 2]]
end

test "app-jq: builtins behave like jq"
    import jq_cli
    expect jq_cli.run_filter("length", {a: 1, b: 2}).values to be [2]
    expect jq_cli.run_filter("keys", {b: 1, a: 2}).values to be [["a", "b"]]
    expect jq_cli.run_filter("add", [1, 2, 3]).values to be [6]
    expect jq_cli.run_filter("sort", [3, 1, 2]).values to be [[1, 2, 3]]
    expect jq_cli.run_filter("unique", [3, 1, 2, 1]).values to be [[1, 2, 3]]
    expect jq_cli.run_filter("has(\"a\")", {a: 1}).values to be [yes]
    expect jq_cli.run_filter("split(\",\")", "a,b").values to be [["a", "b"]]
    expect jq_cli.run_filter("join(\"-\")", ["a", "b"]).values to be ["a-b"]
    expect jq_cli.run_filter("to_entries", {a: 1}).values to be [[{key: "a", value: 1}]]
    expect jq_cli.run_filter("from_entries", [{key: "a", value: 1}]).values to be [{a: 1}]
    expect jq_cli.run_filter("range(1; 4)", nothing).values to be [1, 2, 3]
    expect jq_cli.run_filter("map_values(. + 1)", {a: 1, b: 2}).values to be [{a: 2, b: 3}]
    expect jq_cli.run_filter("any(. > 2)", [1, 2, 3]).values to be [yes]
    expect jq_cli.run_filter("all(. > 0)", [1, 2, 3]).values to be [yes]
    expect jq_cli.run_filter("flatten", [[1, 2], [3]]).values to be [[1, 2, 3]]
    expect jq_cli.run_filter("reverse", [1, 2, 3]).values to be [[3, 2, 1]]
    expect jq_cli.run_filter("min", [3, 1, 2]).values to be [1]
    expect jq_cli.run_filter("max", [3, 1, 2]).values to be [3]
    expect jq_cli.run_filter("type", nothing).values to be ["null"]
    expect jq_cli.run_filter("tostring", 5).values to be ["5"]
    expect jq_cli.run_filter("tonumber", "12").values to be [12]
    expect jq_cli.run_filter("startswith(\"ab\")", "abc").values to be [yes]
    expect jq_cli.run_filter("ltrimstr(\"ab\")", "abc").values to be ["c"]
    expect jq_cli.run_filter("rtrimstr(\"bc\")", "abc").values to be ["a"]
    expect jq_cli.run_filter("nth(1)", [1, 2, 3]).values to be [2]
end

test "app-jq: control flow, variables and controlled evaluation errors"
    import jq_cli
    expect jq_cli.run_filter(".[] as $x | {v: $x}", [1, 2]).values to be [{v: 1}, {v: 2}]
    expect jq_cli.run_filter("if .a > 1 then \"big\" else \"small\" end", {a: 2}).values to be ["big"]
    set caught to jq_cli.run_filter("try .a catch .", 5)
    expect caught.ok to be yes
    expect text.contains(caught.values[0], "cannot index") to be yes
    set missing_catch to jq_cli.run_filter(".a?", 5)
    expect missing_catch.ok to be yes
    expect missing_catch.values to be []
    set divided to jq_cli.run_filter("1 / 0", nothing)
    expect divided.ok to be no
    expect text.contains(divided.message, "division by zero") to be yes
    set undefined to jq_cli.run_filter("$missing", nothing)
    expect undefined.ok to be no
    expect text.contains(undefined.message, "undefined variable") to be yes
end

test "app-jq: evaluator rejects excessive AST depth"
    import jq_eval
    set deep_ast to {kind: "identity", pos: 0}
    set deep_i to 0
    while deep_i < 600
        set deep_ast to {kind: "field", base: deep_ast, key: "a", pos: 0}
        set deep_i to deep_i + 1
    end
    set deep_result to jq_eval.evaluate(deep_ast, {a: 1})
    expect deep_result.ok to be no
    expect text.contains(deep_result.message, "depth") to be yes
end

test "app-jq: CLI slurp, raw output and exit status"
    import jq_cli
    set slurped to jq_cli.cli_run_command(["-s", "add"], "1\n2\n3\n")
    expect slurped.ok to be yes
    expect slurped.values to be [6]
    expect slurped.output to be "6"
    set counted to jq_cli.cli_run_command(["--slurp", "length"], "1\n2\n3\n")
    expect counted.values to be [3]
    set raw to jq_cli.cli_run_command(["-r", "."], "\"hi\"\n")
    expect raw.ok to be yes
    expect raw.values to be ["hi"]
    expect raw.output to be "hi"
    set quoted to jq_cli.cli_run_command(["."], "\"hi\"\n")
    expect quoted.output to be "\"hi\""
    set false_status to jq_cli.cli_run_command(["-e", "."], "false\n")
    expect false_status.status to be 1
    expect false_status.exit_status to be 1
    set null_status to jq_cli.cli_run_command(["-e", "."], "null\n")
    expect null_status.status to be 1
    set true_status to jq_cli.cli_run_command(["-e", "."], "true\n")
    expect true_status.status to be 0
    set empty_status to jq_cli.cli_run_command(["-e", "empty"], "1\n")
    expect empty_status.status to be 4
    expect empty_status.has_output to be no
    set plain_status to jq_cli.cli_run_command(["."], "false\n")
    expect plain_status.status to be 0
    set error_status to jq_cli.cli_run_command(["-e", "error(\"boom\")"], "1\n")
    expect error_status.ok to be no
    expect error_status.status to be 5
    expect text.contains(error_status.message, "boom") to be yes
end

test "app-jq: CLI NDJSON isolates per-record failures"
    import jq_cli
    set parsed to jq_cli.cli_run_command(["."], "{\"x\": 1}\nnot json\n{\"x\": 3}\n")
    expect parsed.ok to be no
    expect parsed.values to be [{x: 1}, {x: 3}]
    expect length(parsed.errors) to be 1
    expect parsed.errors[0].line to be 2
    expect parsed.status to be 5
    expect parsed.has_output to be yes
    set evaluated to jq_cli.cli_run_command([".x + 1"], "{\"x\": 1}\n{\"x\": \"bad\"}\n{\"x\": 3}\n")
    expect evaluated.ok to be no
    expect evaluated.values to be [2, 4]
    expect length(evaluated.errors) to be 1
    expect text.contains(evaluated.errors[0].message, "cannot add") to be yes
    set clean to jq_cli.cli_run_command([".x"], "{\"x\": 1}\n{\"x\": 3}\n")
    expect clean.ok to be yes
    expect clean.values to be [1, 3]
end

test "app-jq: CLI raw input, null input and file input"
    import jq_cli
    set raw_lines to jq_cli.cli_run_command(["-R", "-r", "."], "hello\nworld\n")
    expect raw_lines.ok to be yes
    expect raw_lines.values to be ["hello", "world"]
    expect raw_lines.output to be "hello\nworld"
    set null_run to jq_cli.cli_run_command(["-n", "1 + 2"], "")
    expect null_run.ok to be yes
    expect null_run.values to be [3]
    set file_run to jq_cli.cli_run_command([".name", "tests/fixtures/users.ndjson"], "")
    expect file_run.ok to be yes
    expect file_run.values to be ["Ada", "Grace", "Linus"]
end

test "app-jq: CLI usage errors and byte input stay controlled"
    import jq_cli
    set unknown to jq_cli.cli_run_command(["--nope", "."], "")
    expect unknown.ok to be no
    expect unknown.status to be 2
    expect text.contains(unknown.message, "unknown option") to be yes
    set missing to jq_cli.cli_run_command([], "")
    expect missing.ok to be no
    expect missing.status to be 2
    expect text.contains(missing.message, "missing filter") to be yes
    set help to jq_cli.cli_run_command(["--help"], "")
    expect help.ok to be yes
    expect help.has_output to be yes
    expect text.contains(help.output, "Usage") to be yes
    set version to jq_cli.cli_run_command(["--version"], "")
    expect text.contains(version.output, "app-jq") to be yes
    set options to jq_cli.cli_parse_args(["-s", "add"])
    set bytes to jq_cli.cli_run_bytes("add", [49, 10, 50, 10], options)
    expect bytes.ok to be yes
    expect bytes.values to be [3]
    set bad_bytes to jq_cli.cli_run_bytes(".", [255, 254, 65], options)
    expect bad_bytes.ok to be no
    expect bad_bytes.status to be 5
    expect text.contains(bad_bytes.message, "UTF-8") to be yes
    set bad_json to jq_cli.run_json(".", "[1,]")
    expect bad_json.ok to be no
    expect text.contains(bad_json.message, "byte") to be yes
end

test "app-jq: sort and unique handle empty, single and mixed values"
    import jq_cli
    expect jq_cli.run_filter("sort", []).values to be [[]]
    expect jq_cli.run_filter("sort", [7]).values to be [[7]]
    expect jq_cli.run_filter("unique", []).values to be [[]]
    expect jq_cli.run_filter("unique", [1]).values to be [[1]]
    expect jq_cli.run_filter("unique", [3, 1, 2, 1, 3, 2]).values to be [[1, 2, 3]]
    expect jq_cli.run_filter("sort", [3, "b", nothing, yes, 1, "a", no]).values to be [[nothing, no, yes, 1, 3, "a", "b"]]
    expect jq_cli.run_filter("sort", [[2], [1, 2], [1]]).values to be [[[1], [1, 2], [2]]]
    expect jq_cli.run_filter("sort", [{b: 1}, {a: 2}]).values to be [[{a: 2}, {b: 1}]]
    expect jq_cli.run_filter("keys", {b: 1, a: 2, c: 3}).values to be [["a", "b", "c"]]
    set sort_type to jq_cli.run_filter("sort", {a: 1})
    expect sort_type.ok to be no
    expect text.contains(sort_type.message, "array") to be yes
    set unique_type to jq_cli.run_filter("unique", "nope")
    expect unique_type.ok to be no
    expect text.contains(unique_type.message, "array") to be yes
end

test "app-jq: oversized sort and unique are rejected, not silently wrong"
    import jq_eval
    set sorted_ok to jq_eval.ev_sort_values_checked([3, 1, 2], 3)
    expect sorted_ok.ok to be yes
    expect sorted_ok.values to be [1, 2, 3]
    set sorted_big to jq_eval.ev_sort_values_checked([3, 1, 2], 2)
    expect sorted_big.ok to be no
    expect text.contains(sorted_big.message, "too large") to be yes
    expect sorted_big.values to be []
    set sorted_type to jq_eval.ev_sort_values_checked({a: 1}, 10)
    expect sorted_type.ok to be no
    expect text.contains(sorted_type.message, "array") to be yes
    set unique_ok to jq_eval.ev_unique_values_checked([3, 1, 3], 3)
    expect unique_ok.ok to be yes
    expect unique_ok.values to be [1, 3]
    set unique_big to jq_eval.ev_unique_values_checked([3, 1, 3], 2)
    expect unique_big.ok to be no
    expect text.contains(unique_big.message, "too large") to be yes
    set unique_type to jq_eval.ev_unique_values_checked("nope", 10)
    expect unique_type.ok to be no
    expect text.contains(unique_type.message, "array") to be yes
    set direct to jq_eval.ev_sort_values([3, 1, 2])
    expect direct to be [1, 2, 3]
end

test "app-jq: raw and byte inputs enforce size and record limits"
    import jq_cli
    set raw_small to jq_cli.cli_default_options()
    set raw_small.raw_input to yes
    set raw_small.max_input_chars to 2
    set raw_too_big to jq_cli.cli_ingest_text("abc", "<raw>", raw_small)
    expect length(raw_too_big.records) to be 0
    expect length(raw_too_big.errors) to be 1
    expect text.contains(raw_too_big.errors[0].message, "larger") to be yes
    expect raw_too_big.errors[0].source to be "<raw>"
    set raw_fits to jq_cli.cli_default_options()
    set raw_fits.raw_input to yes
    set raw_fits.max_input_chars to 6
    set raw_fits.max_raw_records to 2
    set raw_ok to jq_cli.cli_ingest_text("hi\nyo\n", "<raw>", raw_fits)
    expect length(raw_ok.errors) to be 0
    expect length(raw_ok.records) to be 2
    expect raw_ok.records[0].value to be "hi"
    expect raw_ok.records[1].value to be "yo"
    set empty_raw to jq_cli.cli_ingest_text("", "<raw>", raw_fits)
    expect length(empty_raw.records) to be 0
    expect length(empty_raw.errors) to be 0
    set raw_record_bomb to jq_cli.cli_default_options()
    set raw_record_bomb.raw_input to yes
    set raw_record_bomb.max_raw_records to 1
    set raw_bomb to jq_cli.cli_ingest_text("a\nb\nc\n", "<raw>", raw_record_bomb)
    expect length(raw_bomb.errors) to be 1
    expect text.contains(raw_bomb.errors[0].message, "records") to be yes
    set byte_options to jq_cli.cli_default_options()
    set byte_options.max_input_bytes to 2
    set byte_big to jq_cli.cli_run_bytes(".", [65, 66, 67], byte_options)
    expect byte_big.ok to be no
    expect byte_big.status to be 5
    expect byte_big.exit_status to be 5
    expect text.contains(byte_big.message, "larger") to be yes
    set byte_ok to jq_cli.cli_run_bytes(".", [49], byte_options)
    expect byte_ok.ok to be yes
    expect byte_ok.values to be [1]
end

test "app-jq: configured limits also bound JSON, file and stdin input"
    import jq_cli
    set json_small to jq_cli.cli_default_options()
    set json_small.max_input_chars to 3
    set json_limited to jq_cli.cli_ingest_text("[1,2,3]", "<json>", json_small)
    expect length(json_limited.records) to be 0
    expect length(json_limited.errors) to be 1
    expect text.contains(json_limited.errors[0].message, "larger") to be yes
    expect json_limited.errors[0].source to be "<json>"
    set json_run to jq_cli.cli_run_texts(".", [{name: "<json>", text: "[1,2,3]"}], json_small)
    expect json_run.status to be 5
    expect json_run.values to be []
    set json_fits to jq_cli.cli_default_options()
    set json_fits.max_input_chars to 7
    set json_ok to jq_cli.cli_ingest_text("[1,2,3]", "<json>", json_fits)
    expect length(json_ok.errors) to be 0
    expect length(json_ok.records) to be 1
    set json_byte_small to jq_cli.cli_default_options()
    set json_byte_small.max_input_bytes to 2
    set json_byte_limited to jq_cli.cli_ingest_text("[1]", "<json>", json_byte_small)
    expect length(json_byte_limited.records) to be 0
    expect length(json_byte_limited.errors) to be 1
    expect text.contains(json_byte_limited.errors[0].message, "bytes") to be yes
    set file_small to jq_cli.cli_default_options()
    set file_small.max_input_chars to 5
    set file_limited to jq_cli.cli_collect_inputs(["tests/fixtures/users.ndjson"], "", file_small)
    expect length(file_limited.texts) to be 0
    expect length(file_limited.errors) to be 1
    expect text.contains(file_limited.errors[0].message, "larger") to be yes
    expect file_limited.errors[0].source to be "tests/fixtures/users.ndjson"
    set stdin_small to jq_cli.cli_default_options()
    set stdin_small.max_input_chars to 3
    set stdin_limited to jq_cli.cli_collect_inputs([], "abcdef", stdin_small)
    expect length(stdin_limited.texts) to be 0
    expect length(stdin_limited.errors) to be 1
    expect text.contains(stdin_limited.errors[0].message, "larger") to be yes
    expect stdin_limited.errors[0].source to be "<stdin>"
    set stdin_fits to jq_cli.cli_collect_inputs([], "abc", stdin_small)
    expect length(stdin_fits.errors) to be 0
    expect length(stdin_fits.texts) to be 1
end

test "app-jq: byte parser handles empty and non-list input"
    import jq_core
    set empty to jq_core.jq_parse_bytes([])
    expect empty.ok to be yes
    expect empty.text to be ""
    set nonlist to jq_core.jq_parse_bytes("nope")
    expect nonlist.ok to be no
    expect text.contains(nonlist.message, "list") to be yes
end
