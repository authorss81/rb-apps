test "app-yq: YAML parser handles block, flow and multi-document input"
    import yq_yaml
    set parsed to yq_yaml.yy_parse_documents("# leading comment\nname: \"Alice\"\nage: 30\nactive: true\nplain_yes: yes\nempty: null\ntilde: ~\nquoted: 'a b'\nitems:\n  - one\n  - two\nnested:\n  a: 1\n  b:\n    c: x\nflow: {a: [1, 2], b: {c: d}}\nblock: |\n  line one\n  line two\n")
    expect parsed.ok to be yes
    expect length(parsed.docs) to be 1
    expect parsed.docs[0].name to be "Alice"
    expect parsed.docs[0].age to be 30
    expect parsed.docs[0].active to be yes
    expect parsed.docs[0].plain_yes to be "yes"
    expect parsed.docs[0].empty to be nothing
    expect parsed.docs[0].tilde to be nothing
    expect parsed.docs[0].quoted to be "a b"
    expect parsed.docs[0].items to be ["one", "two"]
    expect parsed.docs[0].nested.b.c to be "x"
    expect parsed.docs[0].flow.a to be [1, 2]
    expect parsed.docs[0].flow.b.c to be "d"
    expect text.contains(parsed.docs[0].block, "line one") to be yes
    set multi to yq_yaml.yy_parse_documents("---\na: 1\n---\nb: 2\n")
    expect multi.ok to be yes
    expect length(multi.docs) to be 2
    expect multi.docs[0].a to be 1
    expect multi.docs[1].b to be 2
    set bad to yq_yaml.yy_parse_documents("a:\n   b: 1\n  c: 2\n")
    expect bad.ok to be no
    expect bad.errors[0].line to be 3
    expect bad.errors[0].column to be 3
    expect text.contains(bad.errors[0].message, "indentation") to be yes
end

test "app-yq: YAML serializer emits documents that parse back"
    import yq_yaml
    set parsed to yq_yaml.yy_parse_documents("root:\n  items:\n    - one\n    - two\n  nested:\n    a: 1\n")
    expect parsed.ok to be yes
    set emitted to yq_yaml.yy_stringify_documents(parsed.docs)
    set reparsed to yq_yaml.yy_parse_documents(emitted)
    expect reparsed.ok to be yes
    expect reparsed.docs[0].root.items to be ["one", "two"]
    expect reparsed.docs[0].root.nested.a to be 1
    set multi to yq_yaml.yy_stringify_documents([{a: 1}, {b: 2}])
    expect text.contains(multi, "---") to be yes
end

test "app-yq: XML parser projects attributes, repeated children and text"
    import yq_xml
    set parsed to yq_xml.xx_parse_documents("<?xml version=\"1.0\"?><root id=\"7\"><name>Alice</name><item>a</item><item>b</item><note>hi &amp; bye</note><self/></root>")
    expect parsed.ok to be yes
    expect collections.field(parsed.docs[0].root, "+@id") to be "7"
    expect parsed.docs[0].root.name to be "Alice"
    expect parsed.docs[0].root.item to be ["a", "b"]
    expect parsed.docs[0].root.note to be "hi & bye"
    expect parsed.docs[0].root.self to be ""
    set cdata to yq_xml.xx_parse_documents("<a><![CDATA[x < y & z]]></a>")
    expect cdata.ok to be yes
    expect cdata.docs[0].a to be "x < y & z"
    set bad_close to yq_xml.xx_parse_documents("<a><b></a>")
    expect bad_close.ok to be no
    expect text.contains(bad_close.errors[0].message, "does not match") to be yes
    expect bad_close.errors[0].column to be 7
    set bad_entity to yq_xml.xx_parse_documents("<a>&bogus;</a>")
    expect bad_entity.ok to be no
    expect text.contains(bad_entity.errors[0].message, "entity") to be yes
end

test "app-yq: XML serializer round-trips attributes, content and repeated elements"
    import yq_xml
    import yq_yaml
    set root to collections.namedtuple(["+@id", "name", "item", "note", "self"], ["7", "Alice", ["a", "b"], "hi & bye", ""])
    set value to yq_yaml.yy_obj_set({}, "root", root)
    set emitted to yq_xml.xx_stringify_checked(value)
    expect emitted.ok to be yes
    expect text.contains(emitted.output, "<root id=\"7\">") to be yes
    expect text.contains(emitted.output, "<item>a</item>") to be yes
    expect text.contains(emitted.output, "<item>b</item>") to be yes
    expect text.contains(emitted.output, "hi &amp; bye") to be yes
    set reparsed to yq_xml.xx_parse_documents(emitted.output)
    expect reparsed.ok to be yes
    expect collections.field(reparsed.docs[0].root, "+@id") to be "7"
    expect reparsed.docs[0].root.item to be ["a", "b"]
    expect reparsed.docs[0].root.note to be "hi & bye"
end

test "app-yq: format detection chooses yaml, json and xml"
    import yq_engine
    expect yq_engine.ye_detect_format("data.json", "") to be "json"
    expect yq_engine.ye_detect_format("data.yaml", "") to be "yaml"
    expect yq_engine.ye_detect_format("data.yml", "") to be "yaml"
    expect yq_engine.ye_detect_format("data.xml", "") to be "xml"
    expect yq_engine.ye_detect_format("", "{\"a\": 1}") to be "json"
    expect yq_engine.ye_detect_format("", "<root/>") to be "xml"
    expect yq_engine.ye_detect_format("", "a: 1\n") to be "yaml"
    set parsed_json to yq_engine.ye_parse_text("{\"a\": {\"b\": 2}}", "", "x.json")
    expect parsed_json.ok to be yes
    expect parsed_json.format to be "json"
    set parsed_xml to yq_engine.ye_parse_text("<root><a>1</a></root>", "", "x.xml")
    expect parsed_xml.ok to be yes
    expect parsed_xml.format to be "xml"
end

test "app-yq: jq-style queries support paths, wildcards, slices and pipes"
    import yq_engine
    set doc to {a: {b: 1, c: ["x", "y", "z"]}, list: [{name: "A", active: yes}, {name: "B", active: no}]}
    set direct to yq_engine.ye_eval_expression(".a.b", doc)
    expect direct.ok to be yes
    expect direct.values to be [1]
    set each_name to yq_engine.ye_eval_expression(".list[].name", doc)
    expect each_name.values to be ["A", "B"]
    set star to yq_engine.ye_eval_expression(".a.c[*]", doc)
    expect star.values to be ["x", "y", "z"]
    set sliced to yq_engine.ye_eval_expression(".a.c[1:3]", doc)
    expect sliced.values to be ["y", "z"]
    set piped to yq_engine.ye_eval_expression(".list[] | select(.active) | .name", doc)
    expect piped.values to be ["A"]
    set missing to yq_engine.ye_eval_expression(".missing.deep", doc)
    expect missing.ok to be yes
    expect missing.values to be [nothing]
    set bad to yq_engine.ye_eval_expression(".a |", doc)
    expect bad.ok to be no
end

test "app-yq: assignment creates and updates paths"
    import yq_engine
    set doc to {a: {b: 1, c: ["x", "y"]}, list: [{name: "A"}, {name: "B"}], keep: 3}
    set replaced to yq_engine.ye_eval_expression(".a.b = 9", doc)
    expect replaced.ok to be yes
    expect replaced.values[0].a.b to be 9
    set updated to yq_engine.ye_eval_expression(".a.b |= . + 1", doc)
    expect updated.values[0].a.b to be 2
    set created to yq_engine.ye_eval_expression(".a.d.e = 5", doc)
    expect created.values[0].a.d.e to be 5
    expect created.values[0].keep to be 3
    set wildcard to yq_engine.ye_eval_expression(".list[].name = \"X\"", doc)
    expect wildcard.values[0].list[0].name to be "X"
    expect wildcard.values[0].list[1].name to be "X"
    set list_add to yq_engine.ye_eval_expression(".a.c += [\"z\"]", doc)
    expect list_add.values[0].a.c to be ["x", "y", "z"]
    set text_add to yq_engine.ye_eval_expression(".keep += 1", doc)
    expect text_add.values[0].keep to be 4
    set list_sub to yq_engine.ye_eval_expression(".a.c -= [\"x\"]", doc)
    expect list_sub.values[0].a.c to be ["y"]
    set fallback to yq_engine.ye_eval_expression(".missing //= 7", doc)
    expect fallback.values[0].missing to be 7
    set multi to yq_engine.ye_eval_expression(".a.b = 1 | .keep = 8", doc)
    expect multi.values[0].a.b to be 1
    expect multi.values[0].keep to be 8
end

test "app-yq: del removes keys, indexes and multiple paths"
    import yq_engine
    set doc to {a: {b: 1, c: ["x", "y", "z"]}, b: 2, c: 3}
    set one to yq_engine.ye_eval_expression("del(.a.c[0])", doc)
    expect one.ok to be yes
    expect one.values[0].a.c to be ["y", "z"]
    set many to yq_engine.ye_eval_expression("del(.b, .c)", doc)
    expect many.values[0].b to be nothing
    expect many.values[0].c to be nothing
    expect many.values[0].a.b to be 1
    set missing to yq_engine.ye_eval_expression("del(.nothing.here)", doc)
    expect missing.ok to be yes
    expect missing.values[0].a.b to be 1
end

test "app-yq: merge is recursive and overwrite is shallow"
    import yq_engine
    set left to {a: 1, b: {x: 1, y: 2}, list: [1]}
    set right to {a: 2, b: {y: 9, z: 3}, list: [2], c: 4}
    set merged to yq_engine.ye_merge_documents([left, right], yes)
    expect merged[0].a to be 2
    expect merged[0].b.x to be 1
    expect merged[0].b.y to be 9
    expect merged[0].b.z to be 3
    expect merged[0].list to be [1, 2]
    expect merged[0].c to be 4
    set overwritten to yq_engine.ye_merge_documents([left, right], no)
    expect overwritten[0].a to be 2
    expect overwritten[0].b.y to be 9
    expect overwritten[0].b.x to be nothing
    expect overwritten[0].c to be 4
end

test "app-yq: CLI parses formats, options and multi-document streams"
    import yq_cli
    set yaml_in to "a: 1\nlist:\n  - name: A\n  - name: B\n"
    set json_out to yq_cli.yc_run_command(["-o=json", ".list[].name", "-"], yaml_in)
    expect json_out.ok to be yes
    expect json_out.output to be "\"A\"\n\"B\""
    set yaml_out to yq_cli.yc_run_command(["--output-format=yaml", ".a", "-"], yaml_in)
    expect yaml_out.output to be "1"
    set raw to yq_cli.yc_run_command(["-r", ".list[0].name", "-"], yaml_in)
    expect raw.output to be "A"
    set null_input to yq_cli.yc_run_command(["-n", "-o=json", "{x: 1}"], "")
    expect null_input.output to be "{\"x\": 1}"
    set slurp to yq_cli.yc_run_command(["-s", "-o=json", "length", "-"], "{\"a\":1}\n{\"a\":2}\n")
    expect slurp.output to be "2"
    set multi to yq_cli.yc_run_command([".", "-"], "---\na: 1\n---\nb: 2\n")
    expect multi.ok to be yes
    expect text.contains(multi.output, "---") to be yes
    set no_sep to yq_cli.yc_run_command(["-N", ".", "-"], "---\na: 1\n---\nb: 2\n")
    expect text.contains(no_sep.output, "---") to be no
    set json_stream to yq_cli.yc_run_command([".", "-"], "{\"a\":1}\n{\"a\":2}\n")
    expect json_stream.ok to be yes
    expect text.contains(json_stream.output, "\"a\": 1") to be yes
    expect text.contains(json_stream.output, "\"a\": 2") to be yes
end

test "app-yq: CLI reports usage, input and query errors"
    import yq_cli
    set missing_expression to yq_cli.yc_run_command([], "")
    expect missing_expression.ok to be no
    expect missing_expression.status to be 2
    set unknown to yq_cli.yc_run_command(["--nope", ".a", "-"], "a: 1\n")
    expect unknown.status to be 2
    expect text.contains(unknown.message, "unknown option") to be yes
    set missing_file to yq_cli.yc_run_command([".a", "does-not-exist.yaml"], "")
    expect missing_file.ok to be no
    expect missing_file.status to be 5
    set invalid_yaml to yq_cli.yc_run_command([".", "-"], "a:\n   b: 1\n  c: 2\n")
    expect invalid_yaml.ok to be no
    expect invalid_yaml.errors[0].line to be 3
    expect invalid_yaml.errors[0].column to be 3
    set invalid_json to yq_cli.yc_run_command(["--input-format=json", ".", "-"], "{\"a\": 1,}")
    expect invalid_json.ok to be no
    expect text.contains(invalid_json.errors[0].message, "trailing comma") to be yes
    set status to yq_cli.yc_run_command(["-e", ".missing", "-"], "a: 1\n")
    expect status.status to be 1
    expect status.output to be "null"
    set empty_status to yq_cli.yc_run_command(["-e", "empty", "-"], "a: 1\n")
    expect empty_status.status to be 4
end

test "app-yq: in-place edits are atomic, preserve content on error and can back up"
    import yq_cli
    set path to "tests/fixtures/inplace_unit.yaml"
    set backup_path to path + ".backup"
    files.write(path, "a: 1\nb:\n  c: 2\n")
    set first to yq_cli.yc_run_command(["-i", ".a = 5", path], "")
    expect first.ok to be yes
    expect first.mutated to be yes
    expect first.output to be ""
    expect files.read(path) to be "a: 5\nb:\n  c: 2\n"
    set second to yq_cli.yc_run_command(["-i", "--backup", "--backup-suffix=.backup", ".b.c |= . + 1", path], "")
    expect second.ok to be yes
    expect files.read(path) to be "a: 5\nb:\n  c: 3\n"
    expect files.read(backup_path) to be "a: 5\nb:\n  c: 2\n"
    set before to files.read(path)
    set bad to yq_cli.yc_run_command(["-i", ".a = 9", "tests/fixtures/inplace_unit_bad.yaml"], "")
    expect bad.ok to be no
    expect bad.status to be 5
    set same to yq_cli.yc_run_command(["-i", ".a = 9", path], "")
    expect same.ok to be yes
    set badpath to "tests/fixtures/inplace_unit_bad.yaml"
    files.write(badpath, "a:\n   b: 1\n  c: 2\n")
    set bad_before to files.read(badpath)
    set failed to yq_cli.yc_run_command(["-i", ".a = 1", badpath], "")
    expect failed.ok to be no
    expect files.read(badpath) to be bad_before
    set stdin_edit to yq_cli.yc_run_command(["-i", ".a = 1", "-"], "a: 1\n")
    expect stdin_edit.status to be 2
    files.delete(path)
    files.delete(backup_path)
    files.delete(badpath)
end

test "app-yq: library helpers evaluate text and documents"
    import yq_cli
    set text_result to yq_cli.yq_run_text(".a.b", "a:\n  b: 3\n", "yaml", nothing)
    expect text_result.ok to be yes
    expect text_result.values to be [3]
    set xml_result to yq_cli.yq_run_text(".root.name", "<root><name>Alice</name></root>", "xml", nothing)
    expect xml_result.ok to be yes
    expect xml_result.values to be ["Alice"]
    set doc_result to yq_cli.yq_run_document(".a + 1", {a: 4}, "yaml", nothing)
    expect doc_result.values to be [5]
    set invalid to yq_cli.yq_run_text(".", "{\"a\": 1,}", "json", nothing)
    expect invalid.ok to be no
    expect text.contains(invalid.message, "trailing comma") to be yes
end

test "app-yq: flow and XML nesting limits are enforced"
    import yq_yaml
    import yq_xml
    set flow_text to "a: "
    set flow_i to 0
    while flow_i < 200
        set flow_text to flow_text + "["
        set flow_i to flow_i + 1
    end
    while flow_i > 0
        set flow_text to flow_text + "]"
        set flow_i to flow_i - 1
    end
    set flow_text to flow_text + "\n"
    set flow to yq_yaml.yy_parse_documents(flow_text)
    expect flow.ok to be no
    expect text.contains(flow.errors[0].message, "nesting") to be yes
    set xml_text to ""
    set xml_i to 0
    while xml_i < 200
        set xml_text to xml_text + "<a>"
        set xml_i to xml_i + 1
    end
    while xml_i > 0
        set xml_text to xml_text + "</a>"
        set xml_i to xml_i - 1
    end
    set xml_deep to yq_xml.xx_parse_documents(xml_text)
    expect xml_deep.ok to be no
    expect text.contains(xml_deep.errors[0].message, "nesting") to be yes
end
