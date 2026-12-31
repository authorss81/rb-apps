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
    import uuid
    set fixture_dir to "tests/fixtures/tmp"
    set fixture_name to "app_yq_" + text.replace(uuid.generate(), "-", "") + "_inplace_unit.yaml"
    set path to fixture_dir + "/" + fixture_name
    set backup_path to path + ".backup"
    set sentinel to path + ".yq.tmp.sentinel.0"
    set badpath to fixture_dir + "/app_yq_" + text.replace(uuid.generate(), "-", "") + "_inplace_unit_bad.yaml"
    try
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
        set same to yq_cli.yc_run_command(["-i", ".a = 9", path], "")
        expect same.ok to be yes
        expect same.mutated to be yes
        expect files.read(path) to be "a: 9\nb:\n  c: 3\n"
        files.write(sentinel, "sentinel")
        set raced to yq_cli.yc_run_command(["-i", ".a = 10", path], "")
        expect raced.ok to be yes
        expect files.read(path) to be "a: 10\nb:\n  c: 3\n"
        expect files.read(sentinel) to be "sentinel"
        set atomic_listing to path.list(fixture_dir)
        for each atomic_name in atomic_listing
            if text.starts_with(atomic_name, fixture_name + ".yq.tmp.") is yes then
                expect atomic_name to be fixture_name + ".yq.tmp.sentinel.0"
            end
        end
        files.delete(sentinel)
        set before to files.read(path)
        set empty_suffix to yq_cli.yc_run_command(["-i", "--backup", "--backup-suffix=", ".a = 99", path], "")
        expect empty_suffix.ok to be no
        expect empty_suffix.status to be 2
        expect files.read(path) to be before
        set colliding_suffix to yq_cli.yc_run_command(["-i", "--backup", "--backup-suffix=.yq.tmp", ".a = 99", path], "")
        expect colliding_suffix.ok to be no
        expect files.read(path) to be before
        set path_suffix to yq_cli.yc_run_command(["-i", "--backup", "--backup-suffix=bad/suffix", ".a = 99", path], "")
        expect path_suffix.ok to be no
        expect files.read(path) to be before
        files.write(badpath, "a:\n   b: 1\n  c: 2\n")
        set bad_before to files.read(badpath)
        set failed to yq_cli.yc_run_command(["-i", ".a = 1", badpath], "")
        expect failed.ok to be no
        expect failed.status to be 5
        expect files.read(badpath) to be bad_before
        set stdin_edit to yq_cli.yc_run_command(["-i", ".a = 1", "-"], "a: 1\n")
        expect stdin_edit.status to be 2
        files.delete(path)
        files.delete(backup_path)
        files.delete(badpath)
    finally
        if files.exists(path) is yes then
            files.delete(path)
        end
        if files.exists(backup_path) is yes then
            files.delete(backup_path)
        end
        if files.exists(sentinel) is yes then
            files.delete(sentinel)
        end
        if files.exists(badpath) is yes then
            files.delete(badpath)
        end
    end
end

test "app-yq: library helpers evaluate text and documents"
    import yq_cli
    set text_result to yq_cli.yq_run_text(".a.b", "a:\n  b: 3\n", "yaml", nothing)
    expect text_result.ok to be yes
    expect text_result.values to be [3]
    set xml_result to yq_cli.yq_run_text(".root.name", "<root><name>Alice</name></root>", "xml", nothing)
    expect xml_result.ok to be no
    expect xml_result.values to be ["Alice"]
    expect text.contains(xml_result.message, "XML output requires a record") to be yes
    set xml_record_result to yq_cli.yq_run_text(".root", "<root><name>Alice</name></root>", "xml", nothing)
    expect xml_record_result.ok to be yes
    expect text.contains(xml_record_result.output, "<name>Alice</name>") to be yes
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

test "app-yq: duplicate YAML keys, duplicate XML attributes and invalid names are rejected"
    import yq_yaml
    import yq_xml
    set dup_yaml to yq_yaml.yy_parse_documents("a: 1\na: 2\n")
    expect dup_yaml.ok to be no
    expect text.contains(dup_yaml.errors[0].message, "duplicate") to be yes
    set dup_flow to yq_yaml.yy_parse_documents("x: {a: 1, a: 2}\n")
    expect dup_flow.ok to be no
    expect text.contains(dup_flow.errors[0].message, "duplicate") to be yes
    set dup_xml to yq_xml.xx_parse_documents("<a x=\"1\" x=\"2\"/>")
    expect dup_xml.ok to be no
    expect text.contains(dup_xml.errors[0].message, "duplicate") to be yes
    set bad_attr_name to yq_xml.xx_parse_documents("<a 1b=\"x\"/>")
    expect bad_attr_name.ok to be no
    set bad_elem_name to yq_xml.xx_parse_documents("<1a/>")
    expect bad_elem_name.ok to be no
    set empty_entity to yq_xml.xx_parse_documents("<a>&#;</a>")
    expect empty_entity.ok to be no
    set empty_hex_entity to yq_xml.xx_parse_documents("<a>&#x;</a>")
    expect empty_hex_entity.ok to be no
    set surrogate_entity to yq_xml.xx_parse_documents("<a>&#xD800;</a>")
    expect surrogate_entity.ok to be no
    set huge_entity to yq_xml.xx_parse_documents("<a>&#x110000;</a>")
    expect huge_entity.ok to be no
    set valid_entity to yq_xml.xx_parse_documents("<a>&#65;&#x1F600;</a>")
    expect valid_entity.ok to be yes
    expect length(valid_entity.docs[0].a) to be 2
end

test "app-yq: YAML anchors, aliases and unicode escapes are strict"
    import yq_yaml
    set anchored to yq_yaml.yy_parse_documents("a: &shared 7\nb: *shared\n")
    expect anchored.ok to be yes
    expect anchored.docs[0].a to be 7
    expect anchored.docs[0].b to be 7
    set bad_anchor to yq_yaml.yy_parse_documents("a: &\n")
    expect bad_anchor.ok to be no
    set unknown_alias to yq_yaml.yy_parse_documents("a: *missing\n")
    expect unknown_alias.ok to be no
    expect text.contains(unknown_alias.errors[0].message, "alias") to be yes
    set pair to yq_yaml.yy_parse_documents("e: \"\\uD83D\\uDE00\"\n")
    expect pair.ok to be yes
    expect length(pair.docs[0].e) to be 1
    set lone to yq_yaml.yy_parse_documents("e: \"\\uDE00\"\n")
    expect lone.ok to be no
    set bad_hex to yq_yaml.yy_parse_documents("e: \"\\u12G4\"\n")
    expect bad_hex.ok to be no
    set bf to yq_yaml.yy_parse_documents("b: \"\\b\"\nf: \"\\f\"\n")
    expect bf.ok to be yes
    expect bf.docs[0].b to be bytes.text([8])
    expect bf.docs[0].f to be bytes.text([12])
    set quoted_b to yq_yaml.yy_quote_text(bytes.text([8]))
    set quoted_f to yq_yaml.yy_quote_text(bytes.text([12]))
    expect text.contains(quoted_b, "\\b") to be yes
    expect text.contains(quoted_f, "\\f") to be yes
    set back_b to yq_yaml.yy_parse_documents("k: " + quoted_b + "\n")
    expect back_b.ok to be yes
    expect back_b.docs[0].k to be bytes.text([8])
    set back_f to yq_yaml.yy_parse_documents("k: " + quoted_f + "\n")
    expect back_f.ok to be yes
    expect back_f.docs[0].k to be bytes.text([12])
end

test "app-yq: XML mixed content order is preserved and serialization validates names"
    import yq_xml
    set mixed to yq_xml.xx_parse_documents("<p>a<b/>c</p>")
    expect mixed.ok to be yes
    set pval to mixed.docs[0].p
    set nodes to collections.field(pval, "+nodes")
    expect length(nodes) to be 3
    expect nodes[0].kind to be "text"
    expect nodes[0].value to be "a"
    expect nodes[1].kind to be "elem"
    expect nodes[2].kind to be "text"
    expect nodes[2].value to be "c"
    set emitted to yq_xml.xx_stringify_checked(mixed.docs[0])
    expect emitted.ok to be yes
    expect text.contains(emitted.output, "<p>a<b></b>c</p>") to be yes
    set bad_elem_rec to collections.namedtuple(["bad><x"], ["1"])
    set bad_elem to yq_xml.xx_stringify_checked({root: bad_elem_rec})
    expect bad_elem.ok to be no
    set bad_lead_rec to collections.namedtuple(["1root"], ["x"])
    set bad_lead to yq_xml.xx_stringify_checked({root: bad_lead_rec})
    expect bad_lead.ok to be no
    set bad_attr_rec to collections.namedtuple(["+@a\" onload=\"x"], ["1"])
    set bad_attr to yq_xml.xx_stringify_checked({root: bad_attr_rec})
    expect bad_attr.ok to be no
    set good to yq_xml.xx_stringify_checked({root: {item: "safe & <ok>"}})
    expect good.ok to be yes
    expect text.contains(good.output, "safe &amp; &lt;ok&gt;") to be yes
    set mixed_bad_rec to collections.namedtuple(["+content", "+nodes"], ["x", [{kind: "elem", name: "bad name", value: "1"}]])
    set cli_bad to yq_xml.xx_stringify_checked({root: mixed_bad_rec})
    expect cli_bad.ok to be no
    set nodes_child_rec to collections.namedtuple(["+nodes", "child"], [[], "x"])
    set nodes_child to yq_xml.xx_stringify_checked({root: nodes_child_rec})
    expect nodes_child.ok to be no
    expect text.contains(nodes_child.message, "+nodes") to be yes
end

test "app-yq: jq compatibility handles flatten, values, nan, has and tonumber"
    import jq_cli
    set flat to jq_cli.run_filter("flatten", [1, [2, [3, [4]]]])
    expect flat.ok to be yes
    expect flat.values[0] to be [1, 2, 3, 4]
    set vals_null to jq_cli.run_filter("values", nothing)
    expect vals_null.ok to be yes
    expect length(vals_null.values) to be 0
    set vals_num to jq_cli.run_filter("values", 1)
    expect vals_num.ok to be yes
    expect vals_num.values to be [1]
    set nan_res to jq_cli.run_filter("nan", nothing)
    expect nan_res.ok to be no
    set has_frac to jq_cli.run_filter("has(1.5)", [1, 2])
    expect has_frac.ok to be yes
    expect has_frac.values to be [no]
    set has_int to jq_cli.run_filter("has(1)", [1, 2])
    expect has_int.values to be [yes]
    set num_ok to jq_cli.run_filter("tonumber", "12.5")
    expect num_ok.ok to be yes
    expect num_ok.values to be [12.5]
    set num_hex to jq_cli.run_filter("tonumber", "0x10")
    expect num_hex.ok to be no
    set num_lead to jq_cli.run_filter("tonumber", "01")
    expect num_lead.ok to be no
    set num_exp to jq_cli.run_filter("tonumber", "1e")
    expect num_exp.ok to be no
    set num_nan to jq_cli.run_filter("tonumber", "NaN")
    expect num_nan.ok to be no
    set digit_chunk to "9"
    set di to 0
    while di < 24
        set digit_chunk to digit_chunk + digit_chunk
        set di to di + 1
    end
    expect length(digit_chunk) to be 16777216
    set huge_num to jq_cli.run_filter("tonumber", digit_chunk)
    expect huge_num.ok to be no
    expect text.contains(huge_num.message, "exceed") to be yes
end

test "app-yq: object construction explosion is bounded"
    import jq_cli
    set filter to "{a:(1,2),b:(1,2),c:(1,2),d:(1,2),e:(1,2),f:(1,2),g:(1,2),h:(1,2),i:(1,2),j:(1,2),k:(1,2),l:(1,2),m:(1,2),n:(1,2)}"
    set exploded to jq_cli.run_filter(filter, nothing)
    expect exploded.ok to be no
    expect text.contains(exploded.message, "object construction produced too many values") to be yes
end

test "app-yq: numeric CLI options and input limits are validated"
    import yq_cli
    import jq_cli
    set bad_short to yq_cli.yc_run_command(["-I", "abc", ".a", "-"], "a: 1\n")
    expect bad_short.ok to be no
    expect bad_short.status to be 2
    set bad_long to yq_cli.yc_run_command(["--indent=xx", ".a", "-"], "a: 1\n")
    expect bad_long.ok to be no
    expect bad_long.status to be 2
    set bad_eq to yq_cli.yc_run_command(["-I=12x", ".a", "-"], "a: 1\n")
    expect bad_eq.ok to be no
    set too_big to yq_cli.yc_run_command(["-I", "65", ".a", "-"], "a: 1\n")
    expect too_big.ok to be no
    expect too_big.status to be 2
    set char_err to yq_cli.yc_collect_inputs([], "abcd", {max_input_chars: 3, max_input_bytes: 100})
    expect length(char_err.errors) to be 1
    expect text.contains(char_err.errors[0].message, "characters") to be yes
    set byte_err to yq_cli.yc_collect_inputs([], "\u00e9\u00e9\u00e9", {max_input_chars: 100, max_input_bytes: 4})
    expect length(byte_err.errors) to be 1
    expect text.contains(byte_err.errors[0].message, "bytes") to be yes
    set opts to jq_cli.cli_default_options()
    set opts.max_input_bytes to 2
    set raw_limit to jq_cli.cli_run_bytes(".", [1, 2, 3], opts)
    expect raw_limit.ok to be no
    expect text.contains(raw_limit.message, "bytes") to be yes
end

test "app-yq: engine paths, arithmetic and multiple deletion are bounded and correct"
    import yq_engine
    set doc to {list: [0, 1, 2, 3], s: "a", n: 5}
    set two_del to yq_engine.ye_eval_expression("del(.list[0], .list[1])", doc)
    expect two_del.ok to be yes
    expect two_del.values[0].list to be [2, 3]
    set all_del to yq_engine.ye_eval_expression("del(.list[])", doc)
    expect all_del.ok to be yes
    expect all_del.values[0].list to be []
    set huge_index to yq_engine.ye_eval_expression(".a[1000000000000] = 1", {})
    expect huge_index.ok to be no
    set long_path to yq_engine.ye_repeat(".a", 2100) + " = 1"
    set chars_path to yq_engine.ye_eval_expression(long_path, {})
    expect chars_path.ok to be no
    set many_segs to yq_engine.ye_repeat(".a", 150) + " = 1"
    set segs_path to yq_engine.ye_eval_expression(many_segs, {})
    expect segs_path.ok to be no
    set big_repeat to yq_engine.ye_eval_expression(".s *= 1000000000", doc)
    expect big_repeat.ok to be no
    set neg_repeat to yq_engine.ye_eval_expression(".s *= -1", doc)
    expect neg_repeat.ok to be no
    set frac_repeat to yq_engine.ye_eval_expression(".s *= 1.5", doc)
    expect frac_repeat.ok to be no
    set good_repeat to yq_engine.ye_eval_expression(".s *= 3", doc)
    expect good_repeat.ok to be yes
    expect good_repeat.values[0].s to be "aaa"
    set div_zero to yq_engine.ye_eval_expression(".n /= 0", doc)
    expect div_zero.ok to be no
    set type_mismatch to yq_engine.ye_eval_expression(".s += 1", doc)
    expect type_mismatch.ok to be no
end

test "app-yq: parser and evaluator state resets after failures"
    import yq_yaml
    import yq_xml
    import jq_cli
    set bad_y to yq_yaml.yy_parse_documents("a:\n   b: 1\n  c: 2\n")
    expect bad_y.ok to be no
    set good_y to yq_yaml.yy_parse_documents("a: 1\n")
    expect good_y.ok to be yes
    expect good_y.docs[0].a to be 1
    set bad_x to yq_xml.xx_parse_documents("<a><b></a>")
    expect bad_x.ok to be no
    set good_x to yq_xml.xx_parse_documents("<a><b>1</b></a>")
    expect good_x.ok to be yes
    expect good_x.docs[0].a.b to be "1"
    set bad_jq to jq_cli.run_filter(".[", [])
    expect bad_jq.ok to be no
    set good_jq to jq_cli.run_filter(".[0]", [7])
    expect good_jq.ok to be yes
    expect good_jq.values to be [7]
    set bad_eval to jq_cli.run_filter(".[0]", {a: 1})
    expect bad_eval.ok to be no
    set good_eval to jq_cli.run_filter(".[0]", [8])
    expect good_eval.ok to be yes
    expect good_eval.values to be [8]
end

test "app-yq: XML output failures are not silently converted to YAML"
    import yq_cli
    set result to yq_cli.yc_run_command(["-o=xml", ".root = {\"bad name\": 1}", "-"], "<root/>")
    expect result.ok to be no
    expect text.contains(result.message, "element name") to be yes
    expect text.contains(result.output, "bad name:") to be no
end

test "app-yq: YAML anchor state is isolated across documents, calls and failures"
    import yq_yaml
    set defined to yq_yaml.yy_parse_documents("a: &shared 1\n")
    expect defined.ok to be yes
    set cross_call to yq_yaml.yy_parse_documents("b: *shared\n")
    expect cross_call.ok to be no
    expect text.contains(cross_call.errors[0].message, "alias") to be yes
    set cross_doc to yq_yaml.yy_parse_documents("---\na: &doc_anchor 2\n---\nb: *doc_anchor\n")
    expect cross_doc.ok to be no
    expect text.contains(cross_doc.errors[0].message, "alias") to be yes
    set failed to yq_yaml.yy_parse_documents("a: &leaked 3\nb: *missing\n")
    expect failed.ok to be no
    set after_fail to yq_yaml.yy_parse_documents("c: *leaked\n")
    expect after_fail.ok to be no
    set same_doc to yq_yaml.yy_parse_documents("a: &okay 4\nb: *okay\n")
    expect same_doc.ok to be yes
    expect same_doc.docs[0].b to be 4
end

test "app-yq: wide YAML maps and XML attributes/children are breadth bounded"
    import yq_yaml
    import yq_xml
    set lines to []
    set i to 0
    while i < 1100
        set lines to push(lines, "k" + to_text(i) + ": " + to_text(i))
        set i to i + 1
    end
    set wide_yaml to yq_yaml.yy_parse_documents(text.join(lines, "\n") + "\n")
    expect wide_yaml.ok to be no
    expect text.contains(wide_yaml.errors[0].message, "mapping exceeds") to be yes
    set narrow_lines to []
    set i to 0
    while i < 50
        set narrow_lines to push(narrow_lines, "k" + to_text(i) + ": " + to_text(i))
        set i to i + 1
    end
    set narrow to yq_yaml.yy_parse_documents(text.join(narrow_lines, "\n") + "\n")
    expect narrow.ok to be yes
    expect narrow.docs[0].k49 to be 49
    set attr_parts to ["<a"]
    set i to 0
    while i < 1100
        set attr_parts to push(attr_parts, " a" + to_text(i) + "=\"v\"")
        set i to i + 1
    end
    set attr_parts to push(attr_parts, "/>")
    set wide_attrs to yq_xml.xx_parse_documents(text.join(attr_parts, ""))
    expect wide_attrs.ok to be no
    expect text.contains(wide_attrs.errors[0].message, "attributes") to be yes
    set child_parts to ["<a>"]
    set i to 0
    while i < 1100
        set child_parts to push(child_parts, "<c" + to_text(i) + "/>")
        set i to i + 1
    end
    set child_parts to push(child_parts, "</a>")
    set wide_children to yq_xml.xx_parse_documents(text.join(child_parts, ""))
    expect wide_children.ok to be no
    expect text.contains(wide_children.errors[0].message, "child elements") to be yes
end

test "app-yq: path resolution frontier is linear and state-bounded"
    import yq_engine
    set row to []
    set j to 0
    while j < 400
        set row to push(row, j)
        set j to j + 1
    end
    set matrix to []
    set i to 0
    while i < 400
        set matrix to push(matrix, row)
        set i to i + 1
    end
    set doc to {a: matrix}
    set wide to yq_engine.ye_eval_expression(".a[][]", doc)
    expect wide.ok to be no
    expect text.contains(wide.message, "state limit") to be yes
    set small to yq_engine.ye_eval_expression(".a[0][1]", doc)
    expect small.ok to be yes
    expect small.values to be [1]
end

test "app-yq: arithmetic overflow, numeric literals and list subtraction are guarded"
    import yq_engine
    import jq_cli
    import jq_filter
    import yq_yaml
    import jq_core
    set huge to yq_engine.ye_eval_expression(".n = 1e308", {})
    expect huge.ok to be yes
    set overflow to yq_engine.ye_eval_expression(".n *= 10", huge.values[0])
    expect overflow.ok to be no
    expect text.contains(overflow.message, "out of range") to be yes
    set overflow2 to yq_engine.ye_eval_expression(".n += 1e308", huge.values[0])
    expect overflow2.ok to be no
    set lit_bad to jq_filter.jq_parse_filter("1e9999")
    expect lit_bad.ok to be no
    set yaml_bad to yq_yaml.yy_parse_documents("a: 1e9999\n")
    expect yaml_bad.ok to be no
    set yaml_long to yq_yaml.yy_parse_documents("a: " + yq_engine.ye_repeat("9", 250) + "\n")
    expect yaml_long.ok to be no
    set left to []
    set i to 0
    while i < 1100
        set left to push(left, i)
        set i to i + 1
    end
    set right to []
    set i to 0
    while i < 600
        set right to push(right, i)
        set i to i + 1
    end
    set sub_bad to yq_engine.ye_eval_expression(".a -= .b", {a: left, b: right})
    expect sub_bad.ok to be no
    expect text.contains(sub_bad.message, "list subtraction") to be yes
end

test "app-yq: reverse and repeated XML text scale linearly"
    import jq_cli
    import yq_engine
    import yq_xml
    set big to yq_engine.ye_repeat("ab", 50000)
    set reversed to jq_cli.run_filter("reverse", big)
    expect reversed.ok to be yes
    expect length(reversed.values[0]) to be 100000
    expect text.starts_with(reversed.values[0], "baba") to be yes
    set parts to ["<a>"]
    set i to 0
    while i < 3000
        set parts to push(parts, "<![CDATA[x]]>")
        set i to i + 1
    end
    set parts to push(parts, "</a>")
    set xml_text to text.join(parts, "")
    set parsed to yq_xml.xx_parse_documents(xml_text)
    expect parsed.ok to be yes
    expect length(parsed.docs[0].a) to be 3000
end

test "app-yq: huge plain YAML text validates without repeated byte-list allocation"
    import yq_yaml
    set chunk to "a"
    set bi to 0
    while bi < 24
        set chunk to chunk + chunk
        set bi to bi + 1
    end
    expect length(chunk) to be 16777216
    set body_len to 16777216 - 4
    set body to text.slice(chunk, 0, body_len)
    set huge_yaml to "a: " + body + "\n"
    expect length(huge_yaml) to be 16777216
    set parsed to yq_yaml.yy_parse_documents(huge_yaml)
    expect parsed.ok to be yes
    expect length(parsed.docs[0].a) to be body_len
end

test "app-yq: huge plain XML text and attributes decode without entity allocation blowup"
    import yq_xml
    set chunk to "a"
    set bi to 0
    while bi < 24
        set chunk to chunk + chunk
        set bi to bi + 1
    end
    expect length(chunk) to be 16777216
    set text_body_len to 16777216 - 7
    set text_body to text.slice(chunk, 0, text_body_len)
    set huge_xml to "<a>" + text_body + "</a>"
    expect length(huge_xml) to be 16777216
    set parsed_text to yq_xml.xx_parse_documents(huge_xml)
    expect parsed_text.ok to be yes
    expect length(parsed_text.docs[0].a) to be text_body_len
    set attr_body_len to 16777216 - 9
    set attr_body to text.slice(chunk, 0, attr_body_len)
    set huge_attr_xml to "<a v=\"" + attr_body + "\"/>"
    expect length(huge_attr_xml) to be 16777216
    set parsed_attr to yq_xml.xx_parse_documents(huge_attr_xml)
    expect parsed_attr.ok to be yes
    set attr_value to collections.field(parsed_attr.docs[0].a, "+@v")
    expect length(attr_value) to be attr_body_len
end

test "app-yq: JSON BOM input and surrogate escapes are handled consistently"
    import jq_cli
    import yq_cli
    import jq_core
    set bom to bytes.text([239, 187, 191])
    set json_text to bom + "{\"a\": 1}\n"
    set stream to jq_cli.run_stream(".a", json_text)
    expect stream.ok to be yes
    expect stream.values to be [1]
    set run_json_res to jq_cli.run_json(".a", bom + "{\"a\": 2}")
    expect run_json_res.ok to be yes
    expect run_json_res.values to be [2]
    set engine_res to yq_cli.yc_run_command(["--input-format=json", ".a", "-"], json_text)
    expect engine_res.ok to be yes
    expect engine_res.output to be "1"
    set auto_json to bom + "{\"b\": [10, 20]}\n"
    set engine_auto to yq_cli.yc_run_command([".b[1]", "-"], auto_json)
    expect engine_auto.ok to be yes
    expect engine_auto.options.input_format to be ""
    expect engine_auto.output to be "20"
    set nd to jq_core.jq_parse_ndjson(bom + "{\"a\": 3}\n")
    expect nd.ok to be yes
    expect nd.values[0].a to be 3
    set pair to jq_core.jq_parse_json("\"\\uD83D\\uDE00\"")
    expect pair.ok to be yes
    set lone_high to jq_core.jq_parse_json("\"\\uD800\"")
    expect lone_high.ok to be no
    expect text.contains(lone_high.message, "surrogate") to be yes
    set lone_low to jq_core.jq_parse_json("\"\\uDC00\"")
    expect lone_low.ok to be no
    set filter_lone to jq_cli.run_filter("\"\\uD800\"", nothing)
    expect filter_lone.ok to be no
end

test "app-yq: string split, join, list concat and repeat helpers are bounded"
    import yq_engine
    import jq_cli
    import jq_eval
    set big to yq_engine.ye_repeat("aa", 50001)
    expect length(big) to be 100002
    set yq_split to yq_engine.ye_split_bounded(big, "a")
    expect yq_split.ok to be no
    expect text.contains(yq_split.message, "split") to be yes
    set yq_empty_split to yq_engine.ye_split_bounded(big, "")
    expect yq_empty_split.ok to be no
    set yq_expr_split to yq_engine.ye_combine("/", big, "a")
    expect yq_expr_split.ok to be no
    expect text.contains(yq_expr_split.message, "split") to be yes
    set jq_split to jq_cli.run_filter("split(\"a\")", big)
    expect jq_split.ok to be no
    expect text.contains(jq_split.message, "split") to be yes
    set jq_empty_split to jq_cli.run_filter("split(\"\")", big)
    expect jq_empty_split.ok to be no
    set widish to []
    set i to 0
    while i < 50001
        set widish to push(widish, i)
        set i to i + 1
    end
    set yq_list_add to yq_engine.ye_eval_expression(".a + .a", {a: widish})
    expect yq_list_add.ok to be no
    expect text.contains(yq_list_add.message, "list result exceeds") to be yes
    set yq_direct_add to yq_engine.ye_combine("+", widish, widish)
    expect yq_direct_add.ok to be no
    expect text.contains(yq_direct_add.message, "list result exceeds") to be yes
    set jq_list_add to jq_cli.run_filter(". + .", widish)
    expect jq_list_add.ok to be no
    expect text.contains(jq_list_add.message, "list result exceeds") to be yes
    set piece to yq_engine.ye_repeat("aaaaaaaaaa", 60000)
    expect length(piece) to be 600000
    set jq_string_add to jq_cli.run_filter(". + .", piece)
    expect jq_string_add.ok to be no
    expect text.contains(jq_string_add.message, "string result exceeds") to be yes
    set jq_join_big to jq_cli.run_filter("join(\",\")", [piece, piece])
    expect jq_join_big.ok to be no
    expect text.contains(jq_join_big.message, "join result exceeds") to be yes
    expect yq_engine.ye_repeat("x", 1000000000) to be ""
    expect yq_engine.ye_repeat("xx", 600000) to be ""
    expect yq_engine.ye_repeat("x", -1) to be ""
    expect yq_engine.ye_repeat("x", 1.5) to be ""
    expect length(yq_engine.ye_repeat("x", 100000)) to be 100000
end

test "app-yq: in-place backup collisions are rejected transactionally"
    import yq_cli
    import uuid
    set fixture_dir to "tests/fixtures/tmp"
    set run_id to text.replace(uuid.generate(), "-", "")
    set base to fixture_dir + "/app_yq_" + run_id + "_inplace_collision_a.yaml"
    set sibling to base + ".bak"
    set existing to fixture_dir + "/app_yq_" + run_id + "_inplace_existing.yaml"
    set existing_backup to existing + ".bak"
    set tx_good to fixture_dir + "/app_yq_" + run_id + "_inplace_tx_good.yaml"
    set tx_bad to fixture_dir + "/app_yq_" + run_id + "_inplace_tx_bad.yaml"
    set dup to fixture_dir + "/app_yq_" + run_id + "_inplace_dup.yaml"
    try
        files.write(base, "a: 1\n")
        files.write(sibling, "a: 2\n")
        set collision to yq_cli.yc_run_command(["-i", "--backup", ".a = 9", base, sibling], "")
        expect collision.ok to be no
        expect text.contains(collision.message, "backup") to be yes
        expect files.read(base) to be "a: 1\n"
        expect files.read(sibling) to be "a: 2\n"
        files.delete(base)
        files.delete(sibling)
        files.write(existing, "a: 1\n")
        files.write(existing_backup, "sentinel\n")
        set preexisting to yq_cli.yc_run_command(["-i", "--backup", ".a = 7", existing], "")
        expect preexisting.ok to be no
        expect text.contains(preexisting.message, "backup") to be yes
        expect files.read(existing) to be "a: 1\n"
        expect files.read(existing_backup) to be "sentinel\n"
        files.delete(existing)
        files.delete(existing_backup)
        files.write(tx_good, "a: 1\n")
        files.write(tx_bad, "a:\n   b: 1\n  c: 2\n")
        set tx_result to yq_cli.yc_run_command(["-i", ".a = 8", tx_good, tx_bad], "")
        expect tx_result.ok to be no
        expect files.read(tx_good) to be "a: 1\n"
        expect files.read(tx_bad) to be "a:\n   b: 1\n  c: 2\n"
        files.delete(tx_good)
        files.delete(tx_bad)
        files.write(dup, "a: 1\n")
        set dup_result to yq_cli.yc_run_command(["-i", "--backup", ".a = 6", dup, dup], "")
        expect dup_result.ok to be no
        expect text.contains(dup_result.message, "backup") to be yes
        expect files.read(dup) to be "a: 1\n"
        files.delete(dup)
    finally
        if files.exists(base) is yes then
            files.delete(base)
        end
        if files.exists(sibling) is yes then
            files.delete(sibling)
        end
        if files.exists(existing) is yes then
            files.delete(existing)
        end
        if files.exists(existing_backup) is yes then
            files.delete(existing_backup)
        end
        if files.exists(tx_good) is yes then
            files.delete(tx_good)
        end
        if files.exists(tx_bad) is yes then
            files.delete(tx_bad)
        end
        if files.exists(dup) is yes then
            files.delete(dup)
        end
        if files.exists(tx_good + ".bak") is yes then
            files.delete(tx_good + ".bak")
        end
        if files.exists(tx_bad + ".bak") is yes then
            files.delete(tx_bad + ".bak")
        end
        if files.exists(dup + ".bak") is yes then
            files.delete(dup + ".bak")
        end
    end
end

test "app-yq: in-place temp namespace collisions are preserved and atomic writes leave no leftovers"
    import yq_cli
    import uuid
    set fixture_dir to "tests/fixtures/tmp"
    set fixture_name to "app_yq_" + text.replace(uuid.generate(), "-", "") + "_inplace_noatomic.yaml"
    set path to fixture_dir + "/" + fixture_name
    set backup to path + ".bak"
    set collider to path + ".yq.tmp.fixedtoken.0"
    try
        files.write(path, "a: 1\n")
        set direct to yq_cli.yc_run_command(["-i", "--no-atomic", ".a = 4", path], "")
        expect direct.ok to be yes
        expect direct.mutated to be yes
        expect files.read(path) to be "a: 4\n"
        // A real candidate-shaped name must not be confused with our temp file.
        files.write(collider, "keep")
        set atomic_run to yq_cli.yc_run_command(["-i", ".a = 6", path], "")
        expect atomic_run.ok to be yes
        expect files.read(path) to be "a: 6\n"
        expect files.read(collider) to be "keep"
        set listing to path.list(fixture_dir)
        for each name in listing
            if text.starts_with(name, fixture_name + ".yq.tmp.") is yes then
                expect name to be fixture_name + ".yq.tmp.fixedtoken.0"
            end
        end
        files.delete(collider)
        set with_backup to yq_cli.yc_run_command(["-i", "--no-atomic", "--backup", ".a = 5", path], "")
        expect with_backup.ok to be yes
        expect files.read(path) to be "a: 5\n"
        expect files.read(backup) to be "a: 6\n"
        files.delete(path)
        files.delete(backup)
    finally
        if files.exists(path) is yes then
            files.delete(path)
        end
        if files.exists(backup) is yes then
            files.delete(backup)
        end
        if files.exists(collider) is yes then
            files.delete(collider)
        end
    end
end

test "app-yq: oversized real files are rejected from metadata before reading"
    import yq_cli
    import jq_cli
    import uuid
    set path to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_oversize_unit.yaml"
    try
        files.write(path, "12345")
        set yq_result to yq_cli.yc_collect_inputs([path], "", {max_input_chars: 100, max_input_bytes: 4})
        expect length(yq_result.inputs) to be 0
        expect length(yq_result.errors) to be 1
        expect text.contains(yq_result.errors[0].message, "larger than 4 bytes") to be yes
        set jq_opts to jq_cli.cli_default_options()
        set jq_opts.max_input_chars to 100
        set jq_opts.max_input_bytes to 4
        set jq_result to jq_cli.cli_collect_inputs([path], "", jq_opts)
        expect length(jq_result.texts) to be 0
        expect length(jq_result.errors) to be 1
        expect text.contains(jq_result.errors[0].message, "larger than 4 bytes") to be yes
        files.delete(path)
    finally
        if files.exists(path) is yes then
            files.delete(path)
        end
    end
end

test "app-yq: XML serialization rejects malformed QNames and validates control characters"
    import yq_xml
    set q1 to collections.namedtuple(["a:b:c"], ["x"])
    set bad1 to yq_xml.xx_stringify_checked({root: q1})
    expect bad1.ok to be no
    expect text.contains(bad1.message, "element name") to be yes
    set q2 to collections.namedtuple(["a:"], ["x"])
    set bad2 to yq_xml.xx_stringify_checked({root: q2})
    expect bad2.ok to be no
    set q3 to collections.namedtuple(["a::b"], ["x"])
    set bad3 to yq_xml.xx_stringify_checked({root: q3})
    expect bad3.ok to be no
    set q4 to collections.namedtuple(["a:1"], ["x"])
    set bad4 to yq_xml.xx_stringify_checked({root: q4})
    expect bad4.ok to be no
    set attr_bad to collections.namedtuple(["+@a:b:c"], ["x"])
    set bad_attr to yq_xml.xx_stringify_checked({root: attr_bad})
    expect bad_attr.ok to be no
    expect text.contains(bad_attr.message, "attribute name") to be yes
    set good_qname to collections.namedtuple(["p:item"], ["x"])
    set good_attr_rec to collections.namedtuple(["+@xml:lang"], ["en"])
    set good_qname_rec to collections.namedtuple(["p:item", "+@xml:lang"], ["x", "en"])
    set valid_qname to yq_xml.xx_stringify_checked({root: good_qname_rec})
    expect valid_qname.ok to be yes
    set cr to bytes.text([13])
    set ctrl to bytes.text([1])
    set nonchar to bytes.text([239, 191, 191])
    set cr_attr_rec to collections.namedtuple(["+@x"], ["a" + cr + "b"])
    set cr_elem to yq_xml.xx_stringify_checked({root: {item: "a" + cr + "b"}})
    expect cr_elem.ok to be yes
    expect text.contains(cr_elem.output, "&#13;") to be yes
    set reparsed to yq_xml.xx_parse_documents(cr_elem.output)
    expect reparsed.ok to be yes
    expect reparsed.docs[0].root.item to be "a" + cr + "b"
    set cr_attr to yq_xml.xx_stringify_checked({root: cr_attr_rec})
    expect cr_attr.ok to be yes
    expect text.contains(cr_attr.output, "&#13;") to be yes
    set reparsed_attr to yq_xml.xx_parse_documents(cr_attr.output)
    expect reparsed_attr.ok to be yes
    expect collections.field(reparsed_attr.docs[0].root, "+@x") to be "a" + cr + "b"
    set bad_ctrl to yq_xml.xx_stringify_checked({root: {item: "a" + ctrl + "b"}})
    expect bad_ctrl.ok to be no
    expect text.contains(bad_ctrl.message, "control") to be yes
    set bad_ctrl_attr_rec to collections.namedtuple(["+@x"], ["a" + ctrl + "b"])
    set bad_ctrl_attr to yq_xml.xx_stringify_checked({root: bad_ctrl_attr_rec})
    expect bad_ctrl_attr.ok to be no
    set bad_nonchar to yq_xml.xx_stringify_checked({root: {item: "a" + nonchar + "b"}})
    expect bad_nonchar.ok to be no
    set bad_nonchar_parse to yq_xml.xx_parse_documents("<a>" + nonchar + "</a>")
    expect bad_nonchar_parse.ok to be no
    set raw_lt_double to yq_xml.xx_parse_documents("<a x=\"<\"/>")
    expect raw_lt_double.ok to be no
    set raw_lt_single to yq_xml.xx_parse_documents("<a x='<'/>")
    expect raw_lt_single.ok to be no
    set raw_lt_mid to yq_xml.xx_parse_documents("<a x=\"a<b\"/>")
    expect raw_lt_mid.ok to be no
end

test "app-yq: XML child flooding, UTF-8 validation and invalid inputs are rejected"
    import yq_xml
    import yq_cli
    set flood_parts to ["<a>"]
    set flood_i to 0
    while flood_i < 1025
        set flood_parts to push(flood_parts, "<c/>")
        set flood_i to flood_i + 1
    end
    set flood_parts to push(flood_parts, "</a>")
    set flood to yq_xml.xx_parse_documents(text.join(flood_parts, ""))
    expect flood.ok to be no
    expect text.contains(flood.errors[0].message, "child elements") to be yes
    set boundary_parts to ["<a>"]
    set boundary_i to 0
    while boundary_i < 1024
        set boundary_parts to push(boundary_parts, "<c/>")
        set boundary_i to boundary_i + 1
    end
    set boundary_parts to push(boundary_parts, "</a>")
    set boundary to yq_xml.xx_parse_documents(text.join(boundary_parts, ""))
    expect boundary.ok to be yes
    expect length(boundary.docs[0].a.c) to be 1024
    set many to []
    set many_i to 0
    while many_i < 1025
        set many to push(many, "x")
        set many_i to many_i + 1
    end
    set ser_flood to yq_xml.xx_stringify_checked({root: {item: many}})
    expect ser_flood.ok to be no
    expect text.contains(ser_flood.message, "child elements") to be yes
    import jq_cli
    set bad_byte_run to jq_cli.cli_run_bytes(".", [255, 254], jq_cli.cli_default_options())
    expect bad_byte_run.ok to be no
    expect text.contains(bad_byte_run.message, "UTF-8") to be yes
    set truncated_run to jq_cli.cli_run_bytes(".", [226, 130], jq_cli.cli_default_options())
    expect truncated_run.ok to be no
    expect text.contains(truncated_run.message, "UTF-8") to be yes
end

test "app-yq: YAML parser rejects unsafe characters and serializer escapes them"
    import yq_yaml
    set ctrl to bytes.text([1])
    set del to bytes.text([127])
    set c1 to bytes.text([194, 128])
    set bidi to bytes.text([226, 128, 174])
    set zwsp to bytes.text([226, 128, 139])
    set bom_mid to bytes.text([239, 187, 191])
    set nonchar to bytes.text([239, 191, 190])
    set bad_chars to [ctrl, del, c1, bidi, zwsp, bom_mid, nonchar]
    for each bad_ch in bad_chars
        set bad_parse to yq_yaml.yy_parse_documents("k: a" + bad_ch + "b\n")
        expect bad_parse.ok to be no
        expect text.contains(bad_parse.errors[0].message, "forbidden") to be yes
        set value to "pre" + bad_ch + "post"
        set emitted_checked to yq_yaml.yy_stringify_checked({k: value})
        expect emitted_checked.ok to be no
        expect emitted_checked.output to be ""
        expect text.contains(emitted_checked.message, "cannot serialize") to be yes
        set emitted to yq_yaml.yy_stringify_documents([{k: value}])
        expect emitted to be ""
    end
    set escaped_forbidden to ["k: \"\\u0001\"\n", "k: \"\\u007f\"\n", "k: \"\\u0080\"\n", "k: \"\\u202e\"\n", "k: \"\\ufffe\"\n"]
    for each escaped_text in escaped_forbidden
        set escaped_parse to yq_yaml.yy_parse_documents(escaped_text)
        expect escaped_parse.ok to be no
        expect text.contains(escaped_parse.errors[0].message, "forbidden") to be yes
    end
    set bom_leading to bytes.text([239, 187, 191]) + "a: 1\n"
    set bom_ok to yq_yaml.yy_parse_documents(bom_leading)
    expect bom_ok.ok to be yes
    expect bom_ok.docs[0].a to be 1
    set quoted_multi to {k: "line1" + ctrl + "\nline2"}
    set quoted_checked to yq_yaml.yy_stringify_checked(quoted_multi)
    expect quoted_checked.ok to be no
    expect quoted_checked.output to be ""
    expect text.contains(quoted_checked.message, "cannot serialize") to be yes
    set quoted_out to yq_yaml.yy_stringify_documents([quoted_multi])
    expect quoted_out to be ""
    set safe_multi to {k: "line1\nline2"}
    set safe_checked to yq_yaml.yy_stringify_checked(safe_multi)
    expect safe_checked.ok to be yes
    set safe_back to yq_yaml.yy_parse_documents(safe_checked.output + "\n")
    expect safe_back.ok to be yes
    expect safe_back.docs[0].k to be "line1\nline2"
end

test "app-yq: YAML multiline trailing newlines and serializer depth failures are safe"
    import yq_yaml
    import yq_cli
    set multiline_values to ["a\nb", "a\n", "a\n\n", "\n", "\n\n", "\n\n\n", "a\n\nb", "a\n\nb\n", "x\n\n\ny"]
    for each multiline_value in multiline_values
        set map_out to yq_yaml.yy_stringify_documents([{k: multiline_value}])
        set map_parsed to yq_yaml.yy_parse_documents(map_out)
        expect map_parsed.ok to be yes
        expect map_parsed.docs[0].k to be multiline_value
        set list_out to yq_yaml.yy_stringify_documents([[multiline_value]])
        set list_parsed to yq_yaml.yy_parse_documents(list_out)
        expect list_parsed.ok to be yes
        expect list_parsed.docs[0][0] to be multiline_value
        set root_out to yq_yaml.yy_stringify_documents([multiline_value])
        set root_parsed to yq_yaml.yy_parse_documents(root_out)
        expect root_parsed.ok to be yes
        expect root_parsed.docs[0] to be multiline_value
    end
    set deep to "leaf"
    set deep_i to 0
    while deep_i < 520
        set deep to [deep]
        set deep_i to deep_i + 1
    end
    set deep_checked to yq_yaml.yy_stringify_checked(deep)
    expect deep_checked.ok to be no
    expect deep_checked.output to be ""
    expect text.contains(deep_checked.message, "nesting depth") to be yes
    expect yq_yaml.yy_stringify(deep) to be ""
    set deep_docs to yq_yaml.yy_stringify_documents_checked([deep])
    expect deep_docs.ok to be no
    expect deep_docs.output to be ""
    expect yq_yaml.yy_stringify_documents([deep]) to be ""
    set rendered to yq_cli.yc_render([deep], "yaml", yq_cli.yc_default_options())
    expect rendered.ok to be no
    expect text.contains(rendered.errors[0].message, "nesting depth") to be yes
    set shallow to "leaf"
    set shallow_i to 0
    while shallow_i < 8
        set shallow to {next: shallow}
        set shallow_i to shallow_i + 1
    end
    set shallow_checked to yq_yaml.yy_stringify_checked(shallow)
    expect shallow_checked.ok to be yes
end

test "app-yq: symlink and non-regular paths are rejected and backups are atomic"
    import yq_cli
    import files
    import uuid
    set defaults to yq_cli.yc_default_options()
    set symlink_read to yq_cli.yc_collect_inputs(["modules"], "", defaults)
    expect length(symlink_read.inputs) to be 0
    expect length(symlink_read.errors) to be 1
    expect text.contains(symlink_read.errors[0].message, "symlink or non-regular") to be yes
    set dir_read to yq_cli.yc_collect_inputs(["tests/fixtures"], "", defaults)
    expect length(dir_read.inputs) to be 0
    expect text.contains(dir_read.errors[0].message, "symlink or non-regular") to be yes
    set symlink_target to yq_cli.yc_target_open("modules")
    expect symlink_target.ok to be no
    expect text.contains(symlink_target.message, "symlink or non-regular") to be yes
    set symlink_write to yq_cli.yc_write_inplace("modules", "a: 1\n", "a: 2\n", defaults)
    expect symlink_write.ok to be no
    expect text.contains(symlink_write.message, "symlink or non-regular") to be yes
    set dir_write to yq_cli.yc_write_inplace("tests/fixtures", "a: 1\n", "a: 2\n", defaults)
    expect dir_write.ok to be no
    expect text.contains(dir_write.message, "symlink or non-regular") to be yes
    set fixture_dir to "tests/fixtures/tmp"
    set fixture_name to "app_yq_" + text.replace(uuid.generate(), "-", "") + "_inplace_direct_backup.yaml"
    set target to fixture_dir + "/" + fixture_name
    set backup to target + ".bak"
    try
        files.write(target, "a: 1\n")
        files.write(backup, "sentinel\n")
        set opts to {backup: yes, backup_suffix: ".bak", atomic: yes}
        set preserved to yq_cli.yc_write_inplace(target, "a: 1\n", "a: 2\n", opts)
        expect preserved.ok to be no
        expect text.contains(preserved.message, "backup") to be yes
        expect files.read(target) to be "a: 1\n"
        expect files.read(backup) to be "sentinel\n"
        files.delete(backup)
        set created to yq_cli.yc_write_inplace(target, "a: 1\n", "a: 2\n", opts)
        expect created.ok to be yes
        expect created.changed to be yes
        expect created.backup_created to be yes
        expect created.backup_path to be backup
        expect files.read(target) to be "a: 2\n"
        expect files.read(backup) to be "a: 1\n"
        set second to yq_cli.yc_write_inplace(target, "a: 2\n", "a: 3\n", opts)
        expect second.ok to be no
        expect files.read(target) to be "a: 2\n"
        expect files.read(backup) to be "a: 1\n"
        set fixtures_listing to path.list(fixture_dir)
        for each fixture_entry in fixtures_listing
            expect text.starts_with(fixture_entry, fixture_name + ".yq.tmp.") to be no
        end
        files.delete(target)
        files.delete(backup)
    finally
        if files.exists(target) is yes then
            files.delete(target)
        end
        if files.exists(backup) is yes then
            files.delete(backup)
        end
    end
end


test "app-yq: duplicate JSON object keys are rejected consistently"
    import jq_core
    import jq_cli
    set dup to jq_core.jq_parse_json("{\"a\": 1, \"a\": 2}")
    expect dup.ok to be no
    expect text.contains(dup.message, "duplicate") to be yes
    set escaped_dup to jq_core.jq_parse_json("{\"a\": 1, \"\\u0061\": 2}")
    expect escaped_dup.ok to be no
    expect text.contains(escaped_dup.message, "duplicate") to be yes
    set nested_ok to jq_core.jq_parse_json("{\"a\": 1, \"b\": {\"c\": 2}}")
    expect nested_ok.ok to be yes
    set stream_dup to jq_core.jq_parse_stream("{\"a\": 1}\n{\"a\": 1, \"a\": 2}")
    expect stream_dup.ok to be no
    expect text.contains(stream_dup.errors[0].message, "duplicate") to be yes
    set nd_dup to jq_core.jq_parse_ndjson("{\"a\": 1}\n{\"a\": 1, \"a\": 2}\n")
    expect nd_dup.ok to be no
    expect text.contains(nd_dup.errors[0].message, "duplicate") to be yes
    set cli_dup to jq_cli.run_stream(".", "{\"a\": 1, \"a\": 2}")
    expect cli_dup.ok to be no
    expect text.contains(cli_dup.message, "duplicate") to be yes
end

test "app-yq: bounded stream readers reject oversized input incrementally"
    import yq_cli
    import jq_cli
    import files
    import uuid
    set stream_path to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_stdin_stream_limit.txt"
    try
        files.write(stream_path, "ab\ncd\nef\n")
        set h1 to files.open_lines(stream_path)
        set char_res to yq_cli.yc_read_stream_limits(h1, 5, 100)
        files.close(h1)
        expect char_res.ok to be no
        expect text.contains(char_res.message, "characters") to be yes
        set h2 to files.open_lines(stream_path)
        set byte_res to yq_cli.yc_read_stream_limits(h2, 100, 5)
        files.close(h2)
        expect byte_res.ok to be no
        expect text.contains(byte_res.message, "bytes") to be yes
        set h3 to files.open_lines(stream_path)
        set jq_char_res to jq_cli.cli_read_stream_limits(h3, 5, 100)
        files.close(h3)
        expect jq_char_res.ok to be no
        expect text.contains(jq_char_res.message, "characters") to be yes
        set h4 to files.open_lines(stream_path)
        set jq_byte_res to jq_cli.cli_read_stream_limits(h4, 100, 5)
        files.close(h4)
        expect jq_byte_res.ok to be no
        expect text.contains(jq_byte_res.message, "bytes") to be yes
        set h5 to files.open_lines(stream_path)
        set good_res to yq_cli.yc_read_stream_limits(h5, 20, 20)
        files.close(h5)
        expect good_res.ok to be yes
        expect good_res.text to be "ab\ncd\nef\n"
        set h6 to files.open_lines(stream_path)
        set good_jq to jq_cli.cli_read_stream_limits(h6, 20, 20)
        files.close(h6)
        expect good_jq.ok to be yes
        expect good_jq.text to be "ab\ncd\nef\n"
        files.delete(stream_path)
    finally
        if files.exists(stream_path) is yes then
            files.delete(stream_path)
        end
    end
end

test "app-yq: YAML flow sequence flooding and line limits are bounded"
    import yq_yaml
    set flow_parts to ["a: ["]
    set flow_i to 0
    while flow_i < 10001
        set flow_parts to push(flow_parts, "1,")
        set flow_i to flow_i + 1
    end
    set flow_parts to push(flow_parts, "1]\n")
    set flooded to yq_yaml.yy_parse_documents(text.join(flow_parts, ""))
    expect flooded.ok to be no
    expect text.contains(flooded.errors[0].message, "flow sequence exceeds") to be yes
    set line_parts to []
    set line_i to 0
    while line_i < 20001
        set line_parts to push(line_parts, "- x")
        set line_i to line_i + 1
    end
    set lines_bad to yq_yaml.yy_parse_documents(text.join(line_parts, "\n") + "\n")
    expect lines_bad.ok to be no
    expect text.contains(lines_bad.message, "lines") to be yes
end

test "app-yq: numeric precision and token length are bounded consistently"
    import jq_core
    import jq_filter
    import yq_yaml
    import yq_engine
    set long_num to yq_engine.ye_repeat("9", 600)
    set json_prec to jq_core.jq_parse_json("{\"n\": 9007199254740993}")
    expect json_prec.ok to be no
    expect text.contains(json_prec.message, "precision") to be yes
    set json_long to jq_core.jq_parse_json(long_num)
    expect json_long.ok to be no
    expect text.contains(json_long.message, "too long") to be yes
    set json_ok to jq_core.jq_parse_json("{\"n\": 123456789012345}")
    expect json_ok.ok to be yes
    expect json_ok.value.n to be 123456789012345
    set yaml_prec to yq_yaml.yy_parse_documents("a: 9007199254740993\n")
    expect yaml_prec.ok to be no
    expect text.contains(yaml_prec.message, "precision") to be yes
    set yaml_long to yq_yaml.yy_parse_documents("a: " + long_num + "\n")
    expect yaml_long.ok to be no
    expect text.contains(yaml_long.message, "too long") to be yes
    set yaml_ok to yq_yaml.yy_parse_documents("a: 12345\n")
    expect yaml_ok.ok to be yes
    expect yaml_ok.docs[0].a to be 12345
    set filter_long to jq_filter.jq_parse_filter(long_num)
    expect filter_long.ok to be no
    expect text.contains(filter_long.message, "too long") to be yes
    set filter_prec to jq_filter.jq_parse_filter("9007199254740993")
    expect filter_prec.ok to be no
    expect text.contains(filter_prec.message, "precision") to be yes
end

test "app-yq: builtin loops and step budgets are enforced"
    import jq_eval
    import jq_filter
    set ctx1 to jq_eval.ev_new_ctx()
    set item_err to jq_eval.ev_item_charge(ctx1, 100001)
    expect text.contains(item_err, "items") to be yes
    set ctx1b to jq_eval.ev_new_ctx()
    set char_err to jq_eval.ev_text_charge(ctx1b, 1000001)
    expect text.contains(char_err, "characters") to be yes
    set ctx1c to jq_eval.ev_new_ctx()
    expect jq_eval.ev_text_charge(ctx1c, 150000) to be ""
    set ctx2 to jq_eval.ev_new_ctx()
    set step_err to jq_eval.ev_builtin_charge(ctx2, 250001)
    expect text.contains(step_err, "step") to be yes
    set compiled to jq_filter.jq_parse_filter("contains([0,0,0])")
    expect compiled.ok to be yes
    set ctx3 to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx3, 249990)
    set guarded to jq_eval.ev_node(compiled.ast, [1, 1, 1, 1], [], 0, ctx3)
    expect guarded.ok to be no
    expect text.contains(guarded.message, "step") to be yes
    set ctx4 to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx4, 249998)
    set join_charge to jq_eval.ev_builtin_arg("join", ",", ["a", "b", "c"], 0, ctx4)
    expect join_charge.ok to be no
    expect text.contains(join_charge.message, "step") to be yes
    set ctx5 to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx5, 249998)
    set contains_charge to jq_eval.ev_builtin_arg("contains", [0], [[1], [2]], 0, ctx5)
    expect contains_charge.ok to be no
    expect text.contains(contains_charge.message, "step") to be yes
end

test "app-yq: XML escapes CDATA terminators and attribute whitespace losslessly"
    import yq_xml
    import jq_core
    set text_ser to yq_xml.xx_stringify_checked({root: {item: "a]]>b"}})
    expect text_ser.ok to be yes
    expect text.contains(text_ser.output, "]]&gt;") to be yes
    expect text.contains(text_ser.output, "]]>") to be no
    set text_back to yq_xml.xx_parse_documents(text_ser.output)
    expect text_back.ok to be yes
    expect text_back.docs[0].root.item to be "a]]>b"
    set attr_val to "line1\nline2\ttab"
    set attr_rec to collections.namedtuple(["+@x"], [attr_val])
    set attr_ser to yq_xml.xx_stringify_checked({root: attr_rec})
    expect attr_ser.ok to be yes
    expect text.contains(attr_ser.output, "&#10;") to be yes
    expect text.contains(attr_ser.output, "&#9;") to be yes
    set attr_back to yq_xml.xx_parse_documents(attr_ser.output)
    expect attr_back.ok to be yes
    expect collections.field(attr_back.docs[0].root, "+@x") to be attr_val
    set many_groups to []
    set group_items to []
    set gi to 0
    while gi < 1000
        set group_items to push(group_items, "x")
        set gi to gi + 1
    end
    set gg to 0
    while gg < 9
        set many_groups to push(many_groups, {h: group_items})
        set gg to gg + 1
    end
    set crowded to yq_xml.xx_stringify_checked({root: {g: many_groups}})
    expect crowded.ok to be no
    expect text.contains(crowded.message, "nodes") to be yes
    set big_text to "a"
    set bi to 0
    while bi < 22
        set big_text to big_text + big_text
        set bi to bi + 1
    end
    set huge_out to yq_xml.xx_stringify_checked({root: {item: big_text}})
    expect huge_out.ok to be no
    expect text.contains(huge_out.message, "output exceeds") to be yes
end

test "app-yq: ASCII case builtins leave non-ASCII characters unchanged"
    import jq_cli
    set down to jq_cli.run_filter("ascii_downcase", "ÄBC")
    expect down.ok to be yes
    expect down.values[0] to be "Äbc"
    set up to jq_cli.run_filter("ascii_upcase", "äbc")
    expect up.ok to be yes
    expect up.values[0] to be "äBC"
    set sharp to jq_cli.run_filter("ascii_upcase", "straße")
    expect sharp.ok to be yes
    expect sharp.values[0] to be "STRAßE"
end

test "app-yq: parser and evaluator contexts isolate interleaved fibers"
    import yq_yaml
    import jq_eval
    import yq_xml
    import yq_engine
    import yq_ctx_workers
    set ch_y to new channel(4)
    set y1 to yq_yaml.yy_new_ctx()
    set y2 to yq_yaml.yy_new_ctx()
    yq_yaml.yy_serialize_set_error(y1, "first")
    expect yq_yaml.yy_serialize_get_error(y2) to be ""
    set fy1 to spawn yq_ctx_workers.yq_ctx_worker_yaml(y1, "a", ch_y)
    set fy2 to spawn yq_ctx_workers.yq_ctx_worker_yaml(y2, "b", ch_y)
    fiber.resume(fy1)
    fiber.resume(fy2)
    fiber.resume(fy1)
    fiber.resume(fy2)
    fiber.resume(fy1)
    fiber.resume(fy2)
    set yr1 to channel.receive(ch_y)
    set yr2 to channel.receive(ch_y)
    expect yr1 to be ["a-1", "a-2"]
    expect yr2 to be ["b-1", "b-2"]
    expect yq_yaml.yy_serialize_get_error(y1) to be "first"
    expect yq_yaml.yy_serialize_get_error(y2) to be ""
    set ch_e to new channel(4)
    set e1 to jq_eval.ev_new_ctx()
    set e2 to jq_eval.ev_new_ctx()
    set fe1 to spawn yq_ctx_workers.yq_ctx_worker_eval(e1, "a", ch_e)
    set fe2 to spawn yq_ctx_workers.yq_ctx_worker_eval(e2, "b", ch_e)
    fiber.resume(fe1)
    fiber.resume(fe2)
    fiber.resume(fe1)
    fiber.resume(fe2)
    fiber.resume(fe1)
    fiber.resume(fe2)
    set er1 to channel.receive(ch_e)
    set er2 to channel.receive(ch_e)
    expect er1 to be [yes, 5, 8, "a-1"]
    expect er2 to be [yes, 5, 8, "b-1"]
    set ch_x to new channel(4)
    set x1 to yq_xml.xx_new_ctx()
    set x2 to yq_xml.xx_new_ctx()
    set fx1 to spawn yq_ctx_workers.yq_ctx_worker_xml(x1, "a", ch_x)
    set fx2 to spawn yq_ctx_workers.yq_ctx_worker_xml(x2, "b", ch_x)
    fiber.resume(fx1)
    fiber.resume(fx2)
    fiber.resume(fx1)
    fiber.resume(fx2)
    fiber.resume(fx1)
    fiber.resume(fx2)
    set xr1 to channel.receive(ch_x)
    set xr2 to channel.receive(ch_x)
    expect xr1 to be ["a-1", "a-2"]
    expect xr2 to be ["b-1", "b-2"]
    set ch_g to new channel(4)
    set g1 to yq_engine.ye_new_ctx()
    set g2 to yq_engine.ye_new_ctx()
    set fg1 to spawn yq_ctx_workers.yq_ctx_worker_engine(g1, "a", ch_g)
    set fg2 to spawn yq_ctx_workers.yq_ctx_worker_engine(g2, "b", ch_g)
    fiber.resume(fg1)
    fiber.resume(fg2)
    fiber.resume(fg1)
    fiber.resume(fg2)
    fiber.resume(fg1)
    fiber.resume(fg2)
    set gr1 to channel.receive(ch_g)
    set gr2 to channel.receive(ch_g)
    expect gr1 to be ["a-1", "a-2"]
    expect gr2 to be ["b-1", "b-2"]
    set p1 to yq_yaml.yy_parse_documents("a: 1\n")
    set p2 to yq_xml.xx_parse_documents("<r><v>2</v></r>")
    expect p1.ok to be yes
    expect p2.ok to be yes
    expect p1.docs[0].a to be 1
    expect p2.docs[0].r.v to be "2"
end

test "app-yq: auto-detected YAML flow collections fall back from JSON sniffing"
    import yq_engine
    import yq_cli
    set mapping to yq_engine.ye_parse_text("{a: 1, b: [x, y]}", "", "<stdin>")
    expect mapping.ok to be yes
    expect mapping.format to be "yaml"
    expect mapping.docs[0].a to be 1
    expect mapping.docs[0].b to be ["x", "y"]
    set seq to yq_engine.ye_parse_text("[a, b]", "", "<stdin>")
    expect seq.ok to be yes
    expect seq.format to be "yaml"
    expect seq.docs[0] to be ["a", "b"]
    expect yq_engine.ye_detect_format("", "{a: 1}") to be "yaml"
    expect yq_engine.ye_detect_format("", "{\"a\": 1}") to be "json"
    set explicit to yq_engine.ye_parse_text("{a: 1}", "json", "x.json")
    expect explicit.ok to be no
    expect explicit.format to be "json"
    set cli_flow to yq_cli.yc_run_command([".a", "-"], "{a: 1}\n")
    expect cli_flow.ok to be yes
    expect cli_flow.output to be "1"
end

test "app-yq: aggregate input file and byte budgets are enforced"
    import yq_cli
    import uuid
    set budget_id to text.replace(uuid.generate(), "-", "")
    set p1 to "tests/fixtures/tmp/app_yq_" + budget_id + "_budget_one.yaml"
    set p2 to "tests/fixtures/tmp/app_yq_" + budget_id + "_budget_two.yaml"
    try
        files.write(p1, "a: 1\n")
        files.write(p2, "b: 2\n")
        set too_many to yq_cli.yc_collect_inputs([p1, p2], "", {max_input_chars: 100, max_input_bytes: 100, max_total_input_chars: 100, max_total_input_bytes: 100, max_input_files: 1})
        expect length(too_many.errors) to be 1
        expect text.contains(too_many.errors[0].message, "too many input files") to be yes
        set total_bytes to yq_cli.yc_collect_inputs([p1, p2], "", {max_input_chars: 100, max_input_bytes: 100, max_total_input_chars: 100, max_total_input_bytes: 8})
        expect length(total_bytes.inputs) to be 1
        expect length(total_bytes.errors) to be 1
        expect text.contains(total_bytes.errors[0].message, "total input") to be yes
        expect text.contains(total_bytes.errors[0].message, "bytes") to be yes
        set total_chars to yq_cli.yc_collect_inputs([], "abcdef", {max_input_chars: 100, max_input_bytes: 100, max_total_input_chars: 3, max_total_input_bytes: 100})
        expect length(total_chars.inputs) to be 0
        expect length(total_chars.errors) to be 1
        expect text.contains(total_chars.errors[0].message, "total input") to be yes
        files.delete(p1)
        files.delete(p2)
    finally
        if files.exists(p1) is yes then
            files.delete(p1)
        end
        if files.exists(p2) is yes then
            files.delete(p2)
        end
    end
end

test "app-yq: stream readers preserve exact bytes and reject on exact limits"
    import yq_cli
    import jq_cli
    import files
    import uuid
    set stream_path to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_stream_exact.txt"
    try
        files.write(stream_path, "abc")
        set h1 to files.open_lines(stream_path)
        set exact to yq_cli.yc_read_stream_limits(h1, 3, 3)
        files.close(h1)
        expect exact.ok to be yes
        expect exact.text to be "abc"
        set h2 to files.open_lines(stream_path)
        set too_small to yq_cli.yc_read_stream_limits(h2, 4, 2)
        files.close(h2)
        expect too_small.ok to be no
        expect text.contains(too_small.message, "bytes") to be yes
        set h3 to files.open_lines(stream_path)
        set jq_exact to jq_cli.cli_read_stream_limits(h3, 3, 3)
        files.close(h3)
        expect jq_exact.ok to be yes
        expect jq_exact.text to be "abc"
        files.write(stream_path, "a\r\nb")
        set h4 to files.open_lines(stream_path)
        set crlf to yq_cli.yc_read_stream_limits(h4, 10, 10)
        files.close(h4)
        expect crlf.ok to be yes
        expect crlf.text to be "a\r\nb"
        files.write(stream_path, "aé")
        set h5 to files.open_lines(stream_path)
        set utf8_exact to yq_cli.yc_read_stream_limits(h5, 2, 3)
        files.close(h5)
        expect utf8_exact.ok to be yes
        expect utf8_exact.text to be "aé"
        set h6 to files.open_lines(stream_path)
        set utf8_chars to yq_cli.yc_read_stream_limits(h6, 1, 3)
        files.close(h6)
        expect utf8_chars.ok to be no
        set h7 to files.open_lines(stream_path)
        set utf8_bytes to jq_cli.cli_read_stream_limits(h7, 2, 2)
        files.close(h7)
        expect utf8_bytes.ok to be no
        files.delete(stream_path)
    finally
        if files.exists(stream_path) is yes then
            files.delete(stream_path)
        end
    end
end

test "app-yq: negative array indexes reject out-of-bounds assignment and deletion"
    import yq_engine
    set good to yq_engine.ye_eval_expression(".a[-1] = 9", {a: [1, 2, 3]})
    expect good.ok to be yes
    expect good.values[0].a to be [1, 2, 9]
    set bad to yq_engine.ye_eval_expression(".a[-5] = 9", {a: [1, 2, 3]})
    expect bad.ok to be no
    expect text.contains(bad.message, "negative") to be yes
    set empty_bad to yq_engine.ye_eval_expression(".a[-1] = 9", {a: []})
    expect empty_bad.ok to be no
    set lookup to yq_engine.ye_eval_expression(".a[-5]", {a: [1, 2, 3]})
    expect lookup.ok to be yes
    expect lookup.values to be [nothing]
    set deleted to yq_engine.ye_eval_expression("del(.a[-1])", {a: [1, 2, 3]})
    expect deleted.ok to be yes
    expect deleted.values[0].a to be [1, 2]
    set del_bad to yq_engine.ye_eval_expression("del(.a[-5])", {a: [1, 2, 3]})
    expect del_bad.ok to be yes
    expect del_bad.values[0].a to be [1, 2, 3]
    set upd to yq_engine.ye_eval_expression(".a[-1] |= . + 1", {a: [1, 2, 3]})
    expect upd.ok to be yes
    expect upd.values[0].a to be [1, 2, 4]
    set upd_bad to yq_engine.ye_eval_expression(".a[-5] |= . + 1", {a: [1, 2, 3]})
    expect upd_bad.ok to be no
    set plus_bad to yq_engine.ye_eval_expression(".a[-5] += 1", {a: [1, 2, 3]})
    expect plus_bad.ok to be no
end

test "app-yq: boolean options reject attached values"
    import yq_cli
    for each arg in ["--backup=yes", "--in-place=1", "--json-output=true", "--atomic=no", "--slurp=yes"]
        set res to yq_cli.yc_run_command([arg, ".a", "-"], "a: 1\n")
        expect res.ok to be no
        expect res.status to be 2
        expect text.contains(res.message, "does not take a value") to be yes
    end
    set eq_ok to yq_cli.yc_run_command(["--output-format=json", ".a", "-"], "a: 1\n")
    expect eq_ok.ok to be yes
end

test "app-yq: XML mixed-content mutations stay synchronized with nodes"
    import yq_xml
    import yq_engine
    set parsed to yq_xml.xx_parse_documents("<p>a<b/>c</p>")
    expect parsed.ok to be yes
    set updated to yq_engine.ye_eval_expression(".p.b = \"x\"", parsed.docs[0])
    expect updated.ok to be yes
    set emitted to yq_xml.xx_stringify_checked(updated.values[0])
    expect emitted.ok to be yes
    expect text.contains(emitted.output, "<p>a<b>x</b>c</p>") to be yes
    set nested to yq_engine.ye_eval_expression(".p.b.x = 2", parsed.docs[0])
    set nested_emitted to yq_xml.xx_stringify_checked(nested.values[0])
    expect nested_emitted.ok to be yes
    expect text.contains(nested_emitted.output, "<p>a<b><x>2</x></b>c</p>") to be yes
    set removed to yq_engine.ye_eval_expression("del(.p.b)", parsed.docs[0])
    set removed_emitted to yq_xml.xx_stringify_checked(removed.values[0])
    expect removed_emitted.ok to be yes
    expect text.contains(removed_emitted.output, "<p>ac</p>") to be yes
    set added to yq_engine.ye_eval_expression(".p.z = \"d\"", parsed.docs[0])
    set added_emitted to yq_xml.xx_stringify_checked(added.values[0])
    expect added_emitted.ok to be yes
    expect text.contains(added_emitted.output, "<z>d</z>") to be yes
    set nested_doc to yq_xml.xx_parse_documents("<p>a<b><x>1</x></b>c</p>")
    expect nested_doc.ok to be yes
    set nested_del to yq_engine.ye_eval_expression("del(.p.b.x)", nested_doc.docs[0])
    set nested_del_emitted to yq_xml.xx_stringify_checked(nested_del.values[0])
    expect nested_del_emitted.ok to be yes
    expect text.contains(nested_del_emitted.output, "<p>a<b></b>c</p>") to be yes
end

test "app-yq: YAML serializer escapes quotes linearly and enforces byte output budget"
    import yq_yaml
    set raw to "a\"b\\c\n\té"
    set quoted to yq_yaml.yy_quote_text(raw)
    expect text.starts_with(quoted, "\"") to be yes
    expect text.ends_with(quoted, "\"") to be yes
    expect text.contains(quoted, "\\\"") to be yes
    expect text.contains(quoted, "\\\\") to be yes
    expect text.contains(quoted, "\\n") to be yes
    expect text.contains(quoted, "\\t") to be yes
    expect text.contains(quoted, "é") to be yes
    set parsed_quote to yq_yaml.yy_parse_documents("k: " + quoted + "\n")
    expect parsed_quote.ok to be yes
    expect parsed_quote.docs[0].k to be raw
    set multiline to "line1\nline2\n\n"
    set rendered_ml to yq_yaml.yy_stringify_checked(multiline)
    expect rendered_ml.ok to be yes
    set parsed_ml to yq_yaml.yy_parse_documents(rendered_ml.output + "\n")
    expect parsed_ml.ok to be yes
    expect parsed_ml.docs[0] to be multiline
    set chunk to yq_yaml.yy_repeat("a", 900000)
    set huge to yq_yaml.yy_stringify_checked([chunk, chunk, chunk, chunk, chunk])
    expect huge.ok to be no
    expect text.contains(huge.message, "output exceeds") to be yes
    set huge_multi to yq_yaml.yy_stringify_documents_checked([{k: chunk}, {k: chunk}, {k: chunk}, {k: chunk}, {k: chunk}])
    expect huge_multi.ok to be no
end

test "app-yq: repeated failed in-place operations do not exhaust descriptors"
    import yq_cli
    import uuid
    set path to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_fd_cleanup.yaml"
    set backup to path + ".bak"
    try
        files.write(path, "a: 1\n")
        files.write(backup, "occupied\n")
        set i to 0
        while i < 32
            set failed_backup to yq_cli.yc_run_command(["-i", "--backup", ".a = 3", path], "")
            expect failed_backup.ok to be no
            set bad_suffix to yq_cli.yc_run_command(["-i", "--backup", "--backup-suffix=.yq.tmp", ".a = 2", path], "")
            expect bad_suffix.ok to be no
            set bad_yaml to yq_cli.yc_run_command(["-i", ".a = 2", path], "")
            expect bad_yaml.ok to be yes
            set i to i + 1
        end
        set final to yq_cli.yc_run_command(["-i", ".a = 4", path], "")
        expect final.ok to be yes
        expect files.read(path) to be "a: 4\n"
        expect files.read(backup) to be "occupied\n"
        files.delete(path)
        files.delete(backup)
    finally
        if files.exists(path) is yes then
            files.delete(path)
        end
        if files.exists(backup) is yes then
            files.delete(backup)
        end
    end
end

test "app-yq: numeric arithmetic rejects non-finite results"
    import yq_engine
    import jq_cli
    expect yq_engine.ye_number_ok(42) to be yes
    expect yq_engine.ye_number_ok(1.5) to be yes
    expect yq_engine.ye_number_ok("42") to be no
    expect yq_engine.ye_number_ok(nothing) to be no
    set div_zero to yq_engine.ye_checked_arith("/", 1, 0)
    expect div_zero.ok to be no
    expect text.contains(div_zero.message, "division by zero") to be yes
    set overflowed to yq_engine.ye_checked_arith("*", 1.0e308, 10.0)
    expect overflowed.ok to be no
    set nan_run to jq_cli.run_filter("nan", nothing)
    expect nan_run.ok to be no
end

test "app-yq: YAML alias expansion is node-bounded and detached"
    import yq_yaml
    import yq_engine
    set anchored to yq_yaml.yy_parse_documents("a: &a {x: 1}\nb: *a\n")
    expect anchored.ok to be yes
    set mutated to yq_engine.ye_eval_expression(".b.x = 9", anchored.docs[0])
    expect mutated.ok to be yes
    expect mutated.values[0].a.x to be 1
    expect mutated.values[0].b.x to be 9
    set alias_bomb to "a0: &a0 [1,1,1,1,1,1,1,1,1,1]\n"
    set ab_i to 1
    while ab_i <= 4
        set ab_prev to "a" + to_text(ab_i - 1)
        set ab_refs to yq_yaml.yy_repeat("*" + ab_prev + ",", 9) + "*" + ab_prev
        set alias_bomb to alias_bomb + "a" + to_text(ab_i) + ": &a" + to_text(ab_i) + " [" + ab_refs + "]\n"
        set ab_i to ab_i + 1
    end
    set bomb_parse to yq_yaml.yy_parse_documents(alias_bomb)
    expect bomb_parse.ok to be no
    expect text.contains(bomb_parse.errors[0].message, "alias") to be yes
end

test "app-yq: backup suffixes reject unicode format and noncharacter controls"
    import yq_cli
    import files
    set bad_suffixes to [bytes.text([1]), bytes.text([127]), bytes.text([194, 128]), bytes.text([226, 128, 174]), bytes.text([226, 128, 139]), bytes.text([239, 187, 191]), bytes.text([239, 191, 190])]
    for each bad_suffix in bad_suffixes
        set se to yq_cli.yc_backup_suffix_error(bad_suffix)
        expect text.contains(se, "backup suffix") to be yes
    end
    expect yq_cli.yc_backup_suffix_error(".bak") to be ""
    import uuid
    set path to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_backup_unicode_suffix.yaml"
    try
        files.write(path, "a: 1\n")
        set bidi to bytes.text([226, 128, 174])
        set res to yq_cli.yc_run_command(["-i", "--backup", "--backup-suffix=" + bidi, ".a = 2", path], "")
        expect res.ok to be no
        expect text.contains(res.errors[0].message, "backup") to be yes
        expect files.read(path) to be "a: 1\n"
        expect files.exists(path + bidi) to be no
        files.delete(path)
    finally
        if files.exists(path) is yes then
            files.delete(path)
        end
    end
end

test "app-yq: tojson results are bounded and charged"
    import jq_cli
    import jq_eval
    import yq_engine
    import yq_yaml
    set big_text to yq_yaml.yy_repeat("a", 1000000)
    expect length(big_text) to be 1000000
    set huge_json to jq_cli.run_filter("tojson", big_text)
    expect huge_json.ok to be no
    expect text.contains(huge_json.message, "tojson result exceeds") to be yes
    set pipe_text to yq_engine.ye_repeat("aa", 100000)
    expect length(pipe_text) to be 200000
    set pipeline_json to jq_cli.run_filter("tojson | tojson | tojson | tojson", pipe_text)
    expect pipeline_json.ok to be no
    expect text.contains(pipeline_json.message, "exceed") to be yes
    set normal_json to jq_cli.run_filter("tojson", "a\nb")
    expect normal_json.ok to be yes
    expect normal_json.values[0] to be "\"a\\nb\""
    set ctx to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx, 249995)
    set charged to jq_eval.ev_builtin_noarg("tojson", "abcdef", 0, ctx)
    expect charged.ok to be no
    expect text.contains(charged.message, "step") to be yes
end

test "app-yq: YAML serializer quotes trailing colons and document markers"
    import yq_yaml
    import jq_core
    import yq_cli
    set markers to ["a:", ":", "...", "... tail", "---", "--- tail", "a: b", "a #b"]
    for each marker in markers
        set root_out to yq_yaml.yy_stringify_documents([marker])
        set root_parsed to yq_yaml.yy_parse_documents(root_out)
        expect root_parsed.ok to be yes
        expect root_parsed.docs[0] to be marker
        set map_out to yq_yaml.yy_stringify_documents([{k: marker}])
        set map_parsed to yq_yaml.yy_parse_documents(map_out)
        expect map_parsed.ok to be yes
        expect map_parsed.docs[0].k to be marker
        set list_out to yq_yaml.yy_stringify_documents([[marker]])
        set list_parsed to yq_yaml.yy_parse_documents(list_out)
        expect list_parsed.ok to be yes
        expect list_parsed.docs[0][0] to be marker
        set cli_out to yq_cli.yc_run_command(["-o=yaml", ".", "-"], "v: " + yq_yaml.yy_quote_text(marker) + "\n")
        expect cli_out.ok to be yes
        set cli_parsed to yq_yaml.yy_parse_documents(cli_out.output)
        expect cli_parsed.ok to be yes
        expect cli_parsed.docs[0].v to be marker
    end
    set special_obj to jq_core.jq_parse_json("{\"a:\": \"...\", \"...\": \"a:\"}")
    expect special_obj.ok to be yes
    set key_out to yq_yaml.yy_stringify_documents([special_obj.value])
    set key_parsed to yq_yaml.yy_parse_documents(key_out)
    expect key_parsed.ok to be yes
    expect collections.field(key_parsed.docs[0], "a:") to be "..."
    expect collections.field(key_parsed.docs[0], "...") to be "a:"
end

test "app-yq: in-place writes reject stale content and backups capture original bytes"
    import yq_cli
    import uuid
    set target to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_stale_content.yaml"
    set backup to target + ".bak"
    try
        files.write(target, "a: 9\n")
        set opts to {backup: yes, backup_suffix: ".bak", atomic: yes}
        set stale_direct to yq_cli.yc_write_inplace(target, "a: 1\n", "a: 2\n", opts)
        expect stale_direct.ok to be no
        expect text.contains(stale_direct.message, "content changed") to be yes
        expect stale_direct.changed to be no
        expect files.read(target) to be "a: 9\n"
        expect files.exists(backup) to be no
        set stale_noatomic to yq_cli.yc_write_inplace(target, "a: 1\n", "a: 2\n", {backup: no, atomic: no})
        expect stale_noatomic.ok to be no
        expect files.read(target) to be "a: 9\n"
        set opts2 to yq_cli.yc_default_options()
        set stale_run to yq_cli.yc_run_inplace(".a = 2", [{name: target, text: "a: 1\n"}], opts2)
        expect stale_run.ok to be no
        expect stale_run.mutated to be no
        expect text.contains(stale_run.message, "content changed") to be yes
        expect files.read(target) to be "a: 9\n"
        files.write(target, "a: 1\n")
        set good_run to yq_cli.yc_run_inplace(".a = 2", [{name: target, text: "a: 1\n"}], opts2)
        expect good_run.ok to be yes
        expect good_run.mutated to be yes
        expect files.read(target) to be "a: 2\n"
        set opts3 to yq_cli.yc_default_options()
        set opts3.backup to yes
        set backed to yq_cli.yc_write_inplace(target, "a: 2\n", "a: 3\n", opts3)
        expect backed.ok to be yes
        expect files.read(target) to be "a: 3\n"
        expect files.read(backup) to be "a: 2\n"
        files.delete(target)
        files.delete(backup)
    finally
        if files.exists(target) is yes then
            files.delete(target)
        end
        if files.exists(backup) is yes then
            files.delete(backup)
        end
    end
end

test "app-yq: failed multi-file in-place rollback clears mutated status"
    import yq_cli
    import uuid
    set rollback_id to text.replace(uuid.generate(), "-", "")
    set first to "tests/fixtures/tmp/app_yq_" + rollback_id + "_rollback_first.yaml"
    set second to "tests/fixtures/tmp/app_yq_" + rollback_id + "_rollback_second.yaml"
    set first_backup to first + ".bak"
    try
        files.write(first, "a: 1\n")
        files.write(second, "a: 2\n")
        set opts to yq_cli.yc_default_options()
        set opts.backup to yes
        set rollback to yq_cli.yc_run_inplace(".a = 8", [{name: first, text: "a: 1\n"}, {name: second, text: "a: 99\n"}], opts)
        expect rollback.ok to be no
        expect rollback.mutated to be no
        expect files.read(first) to be "a: 1\n"
        expect files.read(second) to be "a: 2\n"
        expect files.exists(first_backup) to be no
        files.delete(first)
        files.delete(second)
    finally
        if files.exists(first) is yes then
            files.delete(first)
        end
        if files.exists(second) is yes then
            files.delete(second)
        end
        if files.exists(first_backup) is yes then
            files.delete(first_backup)
        end
        if files.exists(second + ".bak") is yes then
            files.delete(second + ".bak")
        end
    end
end

test "app-yq: evaluator context pool leases survive concurrent fibers and failures"
    import jq_eval
    import jq_filter
    import yq_ctx_workers
    set ctx to jq_eval.ev_new_ctx()
    set loaded to jq_eval.ev_ctx_load(ctx)
    expect loaded.steps to be 0
    set stored to jq_eval.ev_ctx_store(ctx, {frames: [], steps: 7})
    expect stored.steps to be 7
    set reloaded to jq_eval.ev_ctx_load(ctx)
    expect reloaded.steps to be 7
    jq_eval.ev_ctx_store(ctx, reloaded)
    expect jq_eval.ev_charge(ctx, 2) to be yes
    set after to jq_eval.ev_ctx_load(ctx)
    expect after.steps to be 9
    jq_eval.ev_ctx_store(ctx, after)
    // Lease every pooled context at once so a leak or reduced pool capacity
    // fails this test rather than silently shrinking concurrency.
    set held to []
    set hi to 0
    while hi < 24
        set held_ctx to jq_eval.ev_pool_acquire()
        jq_eval.ev_ctx_reset(held_ctx)
        jq_eval.ev_charge(held_ctx, hi + 1)
        set held_state to jq_eval.ev_ctx_load(held_ctx)
        expect held_state.steps to be hi + 1
        jq_eval.ev_ctx_store(held_ctx, held_state)
        set held to push(held, held_ctx)
        set hi to hi + 1
    end
    for each release_ctx in held
        jq_eval.ev_pool_release(release_ctx)
    end
    // Two fibers hold pooled leases across yields without sharing state.
    set ch_pool to new channel(8)
    set pf1 to spawn yq_ctx_workers.yq_ctx_worker_eval_pool("pool-a", ch_pool)
    set pf2 to spawn yq_ctx_workers.yq_ctx_worker_eval_pool("pool-b", ch_pool)
    fiber.resume(pf1)
    fiber.resume(pf2)
    fiber.resume(pf1)
    fiber.resume(pf2)
    set pr1 to channel.receive(ch_pool)
    set pr2 to channel.receive(ch_pool)
    expect pr1 to be ["pool-a", yes, 5]
    expect pr2 to be ["pool-b", yes, 5]
    // Repeated evaluation failures and contains failures must release leases.
    set compiled_err to jq_filter.jq_parse_filter("error(\"pool failure\")")
    expect compiled_err.ok to be yes
    set fi to 0
    while fi < 40
        set failed_eval to jq_eval.evaluate(compiled_err.ast, 0)
        expect failed_eval.ok to be no
        set fi to fi + 1
    end
    set deep_a to 1
    set deep_b to 1
    set di to 0
    while di < 520
        set deep_a to [deep_a]
        set deep_b to [deep_b]
        set di to di + 1
    end
    set ci to 0
    while ci < 30
        set deep_failed to jq_eval.ev_contains_deep(deep_a, deep_b)
        expect deep_failed.ok to be no
        expect text.contains(deep_failed.message, "depth") to be yes
        set ci to ci + 1
    end
    // The pool still has all 24 leases after failures and fiber concurrency.
    set held_again to []
    set hi2 to 0
    while hi2 < 24
        set again_ctx to jq_eval.ev_pool_acquire()
        set held_again to push(held_again, again_ctx)
        set hi2 to hi2 + 1
    end
    for each release_again in held_again
        jq_eval.ev_pool_release(release_again)
    end
end

test "app-yq: ASCII case conversion is linear on large strings and chargeable"
    import jq_eval
    import yq_yaml
    set lower_src to yq_yaml.yy_repeat("aB", 50000)
    expect length(lower_src) to be 100000
    set upper_res to jq_eval.ev_ascii_case(lower_src, yes)
    expect length(upper_res) to be 100000
    expect text.slice(upper_res, 0, 4) to be "ABAB"
    set lower_res to jq_eval.ev_ascii_case(upper_res, no)
    expect lower_res to be yq_yaml.yy_repeat("ab", 50000)
    set ctx to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx, 249991)
    set charged to jq_eval.ev_builtin_noarg("ascii_upcase", "abcdefghij", 0, ctx)
    expect charged.ok to be no
    expect text.contains(charged.message, "step") to be yes
    set huge to yq_yaml.yy_repeat("a", 1000001)
    set ctx2 to jq_eval.ev_new_ctx()
    set too_big to jq_eval.ev_builtin_noarg("ascii_downcase", huge, 0, ctx2)
    expect too_big.ok to be no
    expect text.contains(too_big.message, "characters") to be yes
end

test "app-yq: fromjson is bounded by input size and step budget"
    import jq_eval
    import yq_yaml
    set ctx to jq_eval.ev_new_ctx()
    set ok_res to jq_eval.ev_builtin_noarg("fromjson", "[1,2]", 0, ctx)
    expect ok_res.ok to be yes
    expect ok_res.values[0] to be [1, 2]
    set ctx2 to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx2, 249998)
    set step_res to jq_eval.ev_builtin_noarg("fromjson", "[1,2]", 0, ctx2)
    expect step_res.ok to be no
    expect text.contains(step_res.message, "step") to be yes
    set huge to yq_yaml.yy_repeat("1", 1000001)
    set ctx3 to jq_eval.ev_new_ctx()
    set size_res to jq_eval.ev_builtin_noarg("fromjson", huge, 0, ctx3)
    expect size_res.ok to be no
    expect text.contains(size_res.message, "characters") to be yes
end

test "app-yq: textual contains charges haystack and needle work"
    import jq_eval
    import yq_yaml
    set ctx to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx, 249995)
    set charged to jq_eval.ev_builtin_arg("contains", "b", "abcdefghij", 0, ctx)
    expect charged.ok to be no
    expect text.contains(charged.message, "step") to be yes
    set huge to yq_yaml.yy_repeat("a", 1000001)
    set ctx2 to jq_eval.ev_new_ctx()
    set too_big to jq_eval.ev_builtin_arg("contains", "b", huge, 0, ctx2)
    expect too_big.ok to be no
    expect text.contains(too_big.message, "characters") to be yes
    set ctx3 to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx3, 249990)
    set deep_charged to jq_eval.ev_contains_deep_checked("abcdefghij", "b", ctx3, 0)
    expect deep_charged.ok to be no
    expect text.contains(deep_charged.message, "step") to be yes
    set ctx4 to jq_eval.ev_new_ctx()
    set normal to jq_eval.ev_builtin_arg("contains", "bc", "abcd", 0, ctx4)
    expect normal.ok to be yes
    expect normal.values[0] to be yes
end

test "app-yq: wide-object field, has, set and contains scans charge their key work"
    import jq_eval
    import jq_filter
    set wide_names to []
    set wide_values to []
    set wi to 0
    while wi < 1024
        set wide_names to push(wide_names, "k" + to_text(wi))
        set wide_values to push(wide_values, wi)
        set wi to wi + 1
    end
    set wide to collections.namedtuple(wide_names, wide_values)
    set ctx_ok to jq_eval.ev_new_ctx()
    set field_ok to jq_eval.ev_field_value_ctx(wide, "k1023", 0, ctx_ok)
    expect field_ok.ok to be yes
    expect field_ok.values to be [1023]
    set field_state to jq_eval.ev_ctx_load(ctx_ok)
    expect field_state.steps >= 1024 to be yes
    set ctx_step to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx_step, 249000)
    set field_step to jq_eval.ev_field_value_ctx(wide, "k1023", 0, ctx_step)
    expect field_step.ok to be no
    expect text.contains(field_step.message, "step") to be yes
    set compiled_field to jq_filter.jq_parse_filter(".k1023")
    expect compiled_field.ok to be yes
    set ctx_node to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx_node, 249500)
    set node_step to jq_eval.ev_node(compiled_field.ast, wide, [], 0, ctx_node)
    expect node_step.ok to be no
    expect text.contains(node_step.message, "step") to be yes
    set ctx_has to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx_has, 249500)
    set has_step to jq_eval.ev_builtin_arg("has", "k1023", wide, 0, ctx_has)
    expect has_step.ok to be no
    expect text.contains(has_step.message, "step") to be yes
    set ctx_set to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx_set, 249000)
    set set_step to jq_eval.ev_obj_set_checked_ctx(wide, "k1023", 7, ctx_set)
    expect set_step.ok to be no
    expect text.contains(set_step.message, "step") to be yes
    set wide_wanted_names to []
    set wide_wanted_values to []
    set wwi to 0
    while wwi < 300
        set wide_wanted_names to push(wide_wanted_names, "k" + to_text(wwi))
        set wide_wanted_values to push(wide_wanted_values, wwi)
        set wwi to wwi + 1
    end
    set wide_wanted to collections.namedtuple(wide_wanted_names, wide_wanted_values)
    set ctx_contains to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx_contains, 200000)
    set wide_contains to jq_eval.ev_builtin_arg("contains", wide_wanted, wide, 0, ctx_contains)
    expect wide_contains.ok to be no
    expect text.contains(wide_contains.message, "step") to be yes
    set ctx_contains_ok to jq_eval.ev_new_ctx()
    set small_wanted to collections.namedtuple(["k1023"], [1023])
    set contains_ok to jq_eval.ev_builtin_arg("contains", small_wanted, wide, 0, ctx_contains_ok)
    expect contains_ok.ok to be yes
    expect contains_ok.values[0] to be yes
end

test "app-yq: comparator and sort work are depth and step bounded"
    import jq_eval
    set ctx to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx, 249999)
    set cmp_step to jq_eval.ev_less_checked([1, 2], [1, 3], ctx, 0)
    expect cmp_step.ok to be no
    expect text.contains(cmp_step.message, "step") to be yes
    set deep_a to 0
    set deep_b to 1
    set di to 0
    while di < 520
        set deep_a to [deep_a]
        set deep_b to [deep_b]
        set di to di + 1
    end
    set ctx2 to jq_eval.ev_new_ctx()
    set deep_cmp to jq_eval.ev_less_checked(deep_a, deep_b, ctx2, 0)
    expect deep_cmp.ok to be no
    expect text.contains(deep_cmp.message, "depth") to be yes
    set ctx3 to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx3, 249995)
    set sort_res to jq_eval.ev_builtin_noarg("sort", [[1, 1, 1, 1, 1], [1, 1, 1, 1, 2]], 0, ctx3)
    expect sort_res.ok to be no
    expect text.contains(sort_res.message, "step") to be yes
    set ctx4 to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx4, 249995)
    set min_res to jq_eval.ev_builtin_noarg("min", [[1, 1, 1, 1, 1], [1, 1, 1, 1, 2]], 0, ctx4)
    expect min_res.ok to be no
    expect text.contains(min_res.message, "step") to be yes
    set ctx5 to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx5, 249995)
    set max_res to jq_eval.ev_builtin_noarg("max", [[1, 1, 1, 1, 1], [1, 1, 1, 1, 2]], 0, ctx5)
    expect max_res.ok to be no
    expect text.contains(max_res.message, "step") to be yes
    set ctx6 to jq_eval.ev_new_ctx()
    set sort_ok to jq_eval.ev_builtin_noarg("sort", [3, 1, 2], 0, ctx6)
    expect sort_ok.ok to be yes
    expect sort_ok.values[0] to be [1, 2, 3]
end

test "app-yq: numeric tokens reject underflow rounding and accept canonical forms"
    import jq_core
    import yq_yaml
    import jq_cli
    set bad_tokens to ["1e-400", "1e-324", "1e-310", "5e-324", "9007199254740993", "1e309"]
    for each bad_token in bad_tokens
        set jq_bad to jq_core.jq_parse_json(bad_token)
        expect jq_bad.ok to be no
        set yaml_bad to yq_yaml.yy_parse_documents("k: " + bad_token + "\n")
        expect yaml_bad.ok to be no
        set filter_bad to jq_cli.run_filter(bad_token, nothing)
        expect filter_bad.ok to be no
    end
    set good_tokens to ["0", "-0", "1.0", "1.50", "1e2", "0.1", "1e-10", "1.7e308", "1000000000000000", "9007199254740991", "9007199254740992", "1.2345678901234567", "0.30000000000000004"]
    for each good_token in good_tokens
        set jq_good to jq_core.jq_parse_json(good_token)
        expect jq_good.ok to be yes
        set yaml_good to yq_yaml.yy_parse_documents("k: " + good_token + "\n")
        expect yaml_good.ok to be yes
    end
end

test "app-yq: XML applies unified Unicode format control policy"
    import yq_xml
    set format_controls to [bytes.text([226, 128, 174]), bytes.text([226, 128, 139]), bytes.text([226, 128, 168]), bytes.text([239, 187, 191]), bytes.text([194, 173]), bytes.text([239, 191, 190])]
    for each fc in format_controls
        set parse_bad to yq_xml.xx_parse_documents("<a>x" + fc + "y</a>")
        expect parse_bad.ok to be no
        expect text.contains(parse_bad.errors[0].message, "forbidden") to be yes
        set attr_rec to collections.namedtuple(["+@v"], ["x" + fc + "y"])
        set ser_bad to yq_xml.xx_stringify_checked({a: {item: "x" + fc + "y"}})
        expect ser_bad.ok to be no
        set ser_attr_bad to yq_xml.xx_stringify_checked({a: attr_rec})
        expect ser_attr_bad.ok to be no
    end
end

test "app-yq: wide duplicate JSON and XML scans remain indexed"
    import jq_core
    import yq_xml
    set json_parts to ["{"]
    set ji to 0
    while ji < 900
        if ji > 0 then
            set json_parts to push(json_parts, ",")
        end
        set json_parts to push(json_parts, "\"k" + to_text(ji) + "\": " + to_text(ji))
        set ji to ji + 1
    end
    set json_parts to push(json_parts, ",\"k450\": 1}")
    set json_dup to jq_core.jq_parse_json(text.join(json_parts, ""))
    expect json_dup.ok to be no
    expect text.contains(json_dup.message, "duplicate") to be yes
    set attr_parts to ["<a"]
    set ai to 0
    while ai < 900
        set attr_parts to push(attr_parts, " a" + to_text(ai) + "=\"0\"")
        set ai to ai + 1
    end
    set attr_parts to push(attr_parts, " a450=\"1\"/>")
    set attr_dup to yq_xml.xx_parse_documents(text.join(attr_parts, ""))
    expect attr_dup.ok to be no
    expect text.contains(attr_dup.errors[0].message, "duplicate attribute") to be yes
    set child_parts to ["<a>"]
    set ci to 0
    while ci < 900
        set child_parts to push(child_parts, "<c" + to_text(ci) + "/>")
        set ci to ci + 1
    end
    set child_parts to push(child_parts, "<c450>later</c450></a>")
    set child_ok to yq_xml.xx_parse_documents(text.join(child_parts, ""))
    expect child_ok.ok to be yes
    expect length(child_ok.docs[0].a.c450) to be 2
    expect child_ok.docs[0].a.c450[1] to be "later"
end

test "app-yq: checked evaluator helpers charge caller context"
    import jq_eval
    set ctx to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx, 249999)
    set eq_charged to jq_eval.ev_binary_ctx("==", 1, 1, ctx)
    expect eq_charged.ok to be no
    expect text.contains(eq_charged.message, "step") to be yes
    set ctx2 to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx2, 249999)
    set merge_charged to jq_eval.ev_merge_values_ctx([1], [2], ctx2)
    expect merge_charged.ok to be no
    expect text.contains(merge_charged.message, "step") to be yes
    set ctx3 to jq_eval.ev_new_ctx()
    set merge_ok to jq_eval.ev_merge_values_ctx([1, 3], [2, 4], ctx3)
    expect merge_ok.ok to be yes
    expect merge_ok.values to be [1, 2, 3, 4]
    set sort_limit to jq_eval.ev_sort_values_checked([1], 0)
    expect sort_limit.ok to be no
    set unique_limit to jq_eval.ev_unique_values_checked([1, 1], 1)
    expect unique_limit.ok to be no
end

test "app-yq: non-regular and symlink stream inputs stay incrementally bounded"
    import yq_cli
    import jq_cli
    import files
    set symlink_path to "tests/fixtures/symlink_target.yaml"
    set h1 to files.open_lines(symlink_path)
    set yq_sym to yq_cli.yc_read_stream_limits(h1, 5, 100)
    files.close(h1)
    expect yq_sym.ok to be no
    expect text.contains(yq_sym.message, "characters") to be yes
    set h2 to files.open_lines(symlink_path)
    set jq_sym to jq_cli.cli_read_stream_limits(h2, 100, 5)
    files.close(h2)
    expect jq_sym.ok to be no
    expect text.contains(jq_sym.message, "bytes") to be yes
    set h3 to files.open_lines("/dev/null")
    set yq_devnull to yq_cli.yc_read_stream_limits(h3, 5, 5)
    files.close(h3)
    expect yq_devnull.ok to be yes
    expect yq_devnull.text to be ""
    set h4 to files.open_lines("/dev/null")
    set jq_devnull to jq_cli.cli_read_stream_limits(h4, 5, 5)
    files.close(h4)
    expect jq_devnull.ok to be yes
    expect jq_devnull.text to be ""
end

test "app-yq: in-place input collection errors abort before any mutation or backup"
    import yq_cli
    import uuid
    set fixture_dir to "tests/fixtures/tmp"
    set run_id to text.replace(uuid.generate(), "-", "")
    set good to fixture_dir + "/app_yq_" + run_id + "_collect_good.yaml"
    set missing to fixture_dir + "/app_yq_" + run_id + "_collect_missing.yaml"
    set backup to good + ".bak"
    try
        files.write(good, "a: 1\n")
        set missing_result to yq_cli.yc_run_command(["-i", "--backup", ".a = 9", good, missing], "")
        expect missing_result.ok to be no
        expect missing_result.status to be 5
        expect missing_result.mutated to be no
        expect files.read(good) to be "a: 1\n"
        expect files.exists(backup) to be no
        expect files.exists(missing) to be no
        set symlink_result to yq_cli.yc_run_command(["-i", "--backup", ".a = 9", good, "modules"], "")
        expect symlink_result.ok to be no
        expect symlink_result.status to be 5
        expect symlink_result.mutated to be no
        expect files.read(good) to be "a: 1\n"
        expect files.exists(backup) to be no
        files.delete(good)
    finally
        if files.exists(good) is yes then
            files.delete(good)
        end
        if files.exists(backup) is yes then
            files.delete(backup)
        end
        if files.exists(missing) is yes then
            files.delete(missing)
        end
    end
end

test "app-yq: adversarial rename and symlink swaps fail closed"
    import yq_cli
    import uuid
    set fixture_dir to "tests/fixtures/tmp"
    set run_id to text.replace(uuid.generate(), "-", "")
    set target to fixture_dir + "/app_yq_" + run_id + "_race_target.yaml"
    set other to fixture_dir + "/app_yq_" + run_id + "_race_other.yaml"
    set moved to target + ".moved"
    set replacement to fixture_dir + "/app_yq_" + run_id + "_race_replacement.yaml"
    set backup to target + ".bak"
    set symlink_fixture to "tests/fixtures/symlink_target.yaml"
    files.write(target, "a: 1\n")
    files.write(other, "a: 2\n")
    try
        set defaults to yq_cli.yc_default_options()
        // A renamed replacement at the original path is detected as stale content.
        files.rename(target, moved)
        files.rename(other, target)
        set stale_read to yq_cli.yc_run_command([".a", target], "")
        set stale_write to yq_cli.yc_write_inplace(target, "a: 1\n", "a: 3\n", defaults)
        set stale_target_text to files.read(target)
        files.rename(target, other)
        files.rename(moved, target)
        expect stale_read.ok to be yes
        expect stale_read.output to be "2"
        expect stale_write.ok to be no
        expect text.contains(stale_write.message, "content changed") to be yes
        expect stale_target_text to be "a: 2\n"
        expect files.read(target) to be "a: 1\n"
        expect files.read(other) to be "a: 2\n"
        // A symlink swapped into the target path is rejected without following it.
        files.rename(target, moved)
        files.rename(symlink_fixture, target)
        set symlink_swap to yq_cli.yc_run_command([".a", target], "")
        files.rename(target, symlink_fixture)
        files.rename(moved, target)
        expect symlink_swap.ok to be no
        expect text.contains(symlink_swap.message, "symlink or non-regular") to be yes
        expect files.read(target) to be "a: 1\n"
        files.write(replacement, "a: 99\n")
        // Committing or directly writing a replacement is rejected as stale too.
        files.rename(target, moved)
        files.rename(replacement, target)
        set opts to yq_cli.yc_default_options()
        set opts.backup to yes
        set commit_swap to yq_cli.yc_write_inplace(target, "a: 1\n", "a: 3\n", opts)
        set direct_opts to yq_cli.yc_default_options()
        set direct_opts.backup to yes
        set direct_opts.atomic to no
        set direct_swap to yq_cli.yc_write_inplace(target, "a: 1\n", "a: 4\n", direct_opts)
        set swapped_target_text to files.read(target)
        set backup_present to files.exists(backup)
        files.rename(target, replacement)
        files.rename(moved, target)
        expect commit_swap.ok to be no
        expect commit_swap.changed to be no
        expect text.contains(commit_swap.message, "content changed") to be yes
        expect direct_swap.ok to be no
        expect direct_swap.changed to be no
        expect text.contains(direct_swap.message, "content changed") to be yes
        expect swapped_target_text to be "a: 99\n"
        expect backup_present to be no
        expect files.read(target) to be "a: 1\n"
        expect files.read(replacement) to be "a: 99\n"
    finally
        // Restore the shared symlink fixture if the test failed mid-swap.
        if files.exists(symlink_fixture) is no then
            if files.exists(target) is yes then
                files.rename(target, symlink_fixture)
            end
        end
        if files.exists(target) is yes then
            files.delete(target)
        end
        if files.exists(other) is yes then
            files.delete(other)
        end
        if files.exists(moved) is yes then
            files.delete(moved)
        end
        if files.exists(replacement) is yes then
            files.delete(replacement)
        end
        if files.exists(backup) is yes then
            files.delete(backup)
        end
    end
end

test "app-yq: XML numeric character references enforce Unicode policy"
    import yq_xml
    set bad_refs to ["&#x85;", "&#133;", "&#x202E;", "&#x7f;", "&#xFFFE;", "&#x1FFFE;", "&#xD800;", "&#0;"]
    for each bad_ref in bad_refs
        set bad_parse to yq_xml.xx_parse_documents("<a>x" + bad_ref + "y</a>")
        expect bad_parse.ok to be no
        expect text.contains(bad_parse.errors[0].message, "invalid numeric XML entity") to be yes
    end
    set good_refs to yq_xml.xx_parse_documents("<a>&#x41;&#66;&#x20AC;</a>")
    expect good_refs.ok to be yes
    expect good_refs.docs[0].a to be "AB€"
end

test "app-yq: XML serializer nesting depth and frame push failures fail closed"
    import yq_xml
    set deep to "leaf"
    set deep_i to 0
    while deep_i < 140
        set deep to {a: deep}
        set deep_i to deep_i + 1
    end
    set deep_ser to yq_xml.xx_stringify_checked({root: deep})
    expect deep_ser.ok to be no
    expect deep_ser.output to be ""
    expect text.contains(deep_ser.message, "nesting") to be yes
    set ctx to yq_xml.xx_new_ctx()
    set fill_i to 0
    while fill_i < 1024
        expect yq_xml.xx_push(ctx, {}) to be yes
        set fill_i to fill_i + 1
    end
    expect yq_xml.xx_push(ctx, {}) to be no
    set partial to yq_xml.xx_emit_element("root", {item: "x"}, 0, [], ctx)
    expect text.contains(yq_xml.xx_output_error(ctx), "serializer nesting") to be yes
    set after_ok to yq_xml.xx_stringify_checked({root: {item: "ok"}})
    expect after_ok.ok to be yes
    expect text.contains(after_ok.output, "<item>ok</item>") to be yes
end

test "app-yq: XML mixed-content node sync handles list shrink and growth"
    import yq_xml
    import yq_engine
    set single to yq_xml.xx_parse_documents("<p>a<b>1</b>c</p>")
    expect single.ok to be yes
    set grown to yq_engine.ye_eval_expression(".p.b = [\"x\", \"y\", \"z\"]", single.docs[0])
    expect grown.ok to be yes
    set grown_xml to yq_xml.xx_stringify_checked(grown.values[0])
    expect grown_xml.ok to be yes
    expect text.contains(grown_xml.output, "<p>a<b>x</b><b>y</b><b>z</b>c</p>") to be yes
    set repeated to yq_xml.xx_parse_documents("<p>a<b>1</b><b>2</b><b>3</b>c</p>")
    expect repeated.ok to be yes
    set shrunk to yq_engine.ye_eval_expression(".p.b = [\"u\"]", repeated.docs[0])
    expect shrunk.ok to be yes
    set shrunk_xml to yq_xml.xx_stringify_checked(shrunk.values[0])
    expect shrunk_xml.ok to be yes
    expect text.contains(shrunk_xml.output, "<p>a<b>u</b>c</p>") to be yes
    set scalar to yq_engine.ye_eval_expression(".p.b = \"only\"", repeated.docs[0])
    expect scalar.ok to be yes
    set scalar_xml to yq_xml.xx_stringify_checked(scalar.values[0])
    expect scalar_xml.ok to be yes
    expect text.contains(scalar_xml.output, "<p>a<b>only</b>c</p>") to be yes
end

test "app-yq: chained arithmetic accepts exact and representable computed numbers"
    import yq_engine
    set precise to yq_engine.ye_eval_expression(".n + 1", {n: 1000000000000000})
    expect precise.ok to be yes
    expect precise.values[0] to be 1000000000000001
    set chain to yq_engine.ye_eval_expression(".n + 1 + 1", {n: 1000000000000000})
    expect chain.ok to be yes
    expect chain.values[0] to be 1000000000000002
    set double_sum to yq_engine.ye_eval_expression(".a + .b", {a: 0.1, b: 0.2})
    expect double_sum.ok to be yes
    expect double_sum.values[0] to be 0.30000000000000004
    set exact to yq_engine.ye_eval_expression(".n + 1", {n: 42})
    expect exact.ok to be yes
    expect exact.values[0] to be 43
end

test "app-yq: evaluator wrapper errors propagate instead of empty results"
    import jq_eval
    set bad_sort to jq_eval.ev_sort_values("not-a-list")
    expect bad_sort.ok to be no
    expect text.contains(bad_sort.message, "array") to be yes
    set bad_sort_pairs to jq_eval.ev_sort_pairs("not-a-list")
    expect bad_sort_pairs.ok to be no
    set bad_unique to jq_eval.ev_unique_values("not-a-list")
    expect bad_unique.ok to be no
    set ctx to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx, 249999)
    set merge_pair_err to jq_eval.ev_merge_pairs_ctx([{key: "a"}], [{key: "b"}], ctx)
    expect merge_pair_err.ok to be no
    expect text.contains(merge_pair_err.message, "step") to be yes
    set ctx2 to jq_eval.ev_new_ctx()
    jq_eval.ev_charge(ctx2, 249999)
    set sort_pair_err to jq_eval.ev_sort_pairs_ctx([{key: "a"}, {key: "b"}], ctx2)
    expect sort_pair_err.ok to be no
    expect text.contains(sort_pair_err.message, "step") to be yes
    set deep_a to 1
    set deep_b to 1
    set di to 0
    while di < 520
        set deep_a to [deep_a]
        set deep_b to [deep_b]
        set di to di + 1
    end
    set deep_contains to jq_eval.ev_contains_deep(deep_a, deep_b)
    expect deep_contains.ok to be no
    expect text.contains(deep_contains.message, "depth") to be yes
    set normal_contains to jq_eval.ev_contains_deep(["abc", "def"], ["abc"])
    expect normal_contains.ok to be yes
    expect normal_contains.value to be yes
end

test "app-yq: YAML serializer distinguishes private use characters from noncharacters"
    import yq_yaml
    expect yq_yaml.yy_is_noncharacter(57344) to be no
    expect yq_yaml.yy_is_noncharacter(61440) to be no
    expect yq_yaml.yy_is_noncharacter(63743) to be no
    expect yq_yaml.yy_is_noncharacter(64976) to be yes
    expect yq_yaml.yy_is_noncharacter(65007) to be yes
    expect yq_yaml.yy_is_noncharacter(65534) to be yes
    expect yq_yaml.yy_is_noncharacter(65535) to be yes
    expect yq_yaml.yy_is_noncharacter(131070) to be yes
    expect yq_yaml.yy_is_noncharacter(1114111) to be yes
    set pua_f000 to bytes.text([239, 128, 128])
    set pua_e000 to bytes.text([238, 128, 128])
    set parsed_pua to yq_yaml.yy_parse_documents("a: " + pua_f000 + "\nb: " + pua_e000 + "\n")
    expect parsed_pua.ok to be yes
    expect parsed_pua.docs[0].a to be pua_f000
    expect parsed_pua.docs[0].b to be pua_e000
    set escaped_pua to yq_yaml.yy_parse_documents("a: \"\\uF000\"\nb: \"\\uF8FF\"\n")
    expect escaped_pua.ok to be yes
    set round_checked to yq_yaml.yy_stringify_checked({a: pua_f000, b: "plain"})
    expect round_checked.ok to be yes
    set round_parsed to yq_yaml.yy_parse_documents(round_checked.output + "\n")
    expect round_parsed.ok to be yes
    expect round_parsed.docs[0].a to be pua_f000
    set escaped_nonchar to yq_yaml.yy_parse_documents("a: \"\\uFDD0\"\n")
    expect escaped_nonchar.ok to be no
    set escaped_ffff to yq_yaml.yy_parse_documents("a: \"\\uFFFF\"\n")
    expect escaped_ffff.ok to be no
end

test "app-yq: custom limits clamp invalid values and global budgets apply"
    import yq_cli
    import jq_cli
    set opts to yq_cli.yc_default_options()
    set opts.max_input_chars to -5
    set opts.max_input_bytes to 0
    set opts.max_total_input_chars to 1.5
    set opts.max_input_files to 1.0e308
    set collected to yq_cli.yc_collect_inputs([], "abcd", opts)
    expect length(collected.inputs) to be 1
    expect length(collected.errors) to be 0
    set jopts to jq_cli.cli_default_options()
    set jopts.max_input_bytes to -3
    set jopts.max_input_chars to 0
    set jopts.max_raw_records to 1.0e308
    set valid_bytes to jq_cli.cli_run_bytes(".", [49, 50], jopts)
    expect valid_bytes.ok to be yes
    set raw_opts to jq_cli.cli_default_options()
    set raw_opts.raw_input to yes
    set raw_opts.max_raw_records to 3
    set raw_many to jq_cli.cli_ingest_text("a\nb\nc\nd\n", "<raw>", raw_opts)
    expect length(raw_many.records) to be 0
    expect length(raw_many.errors) to be 1
    expect text.contains(raw_many.errors[0].message, "more than 3 records") to be yes
    set raw_ok to jq_cli.cli_ingest_text("a\nb\nc\n", "<raw>", raw_opts)
    expect length(raw_ok.records) to be 3
    set raw_byte_opts to jq_cli.cli_default_options()
    set raw_byte_opts.raw_input to yes
    set raw_byte_opts.max_input_bytes to 4
    set raw_bytes to jq_cli.cli_ingest_text("éé\n", "<raw>", raw_byte_opts)
    expect length(raw_bytes.records) to be 0
    expect text.contains(raw_bytes.errors[0].message, "bytes") to be yes
    set total_opts to jq_cli.cli_default_options()
    set total_opts.raw_input to yes
    set total_opts.max_total_input_chars to 6
    set total_texts to jq_cli.cli_ingest_texts([{name: "a", text: "abc\n"}, {name: "b", text: "def\n"}], total_opts)
    expect length(total_texts.errors) to be 1
    expect text.contains(total_texts.errors[0].message, "total input") to be yes
    expect text.contains(total_texts.errors[0].message, "characters") to be yes
    set total_opts.max_total_input_chars to 100
    set total_opts.max_total_input_bytes to 5
    set total_bytes2 to jq_cli.cli_ingest_texts([{name: "a", text: "abc\n"}, {name: "b", text: "def\n"}], total_opts)
    expect length(total_bytes2.errors) to be 1
    expect text.contains(total_bytes2.errors[0].message, "bytes") to be yes
    set total_opts.max_total_input_bytes to 100
    set total_opts.max_input_files to 1
    set too_many_files to jq_cli.cli_ingest_texts([{name: "a", text: "a\n"}, {name: "b", text: "b\n"}], total_opts)
    expect length(too_many_files.errors) to be 1
    expect text.contains(too_many_files.errors[0].message, "too many input files") to be yes
    set collect_opts to jq_cli.cli_default_options()
    set collect_opts.max_input_files to 1
    set file_cap to jq_cli.cli_collect_inputs(["a", "b"], "", collect_opts)
    expect length(file_cap.texts) to be 0
    expect text.contains(file_cap.errors[0].message, "too many input files") to be yes
    set render_opts to yq_cli.yc_default_options()
    set render_opts.max_output_bytes to 10
    set render_bad to yq_cli.yc_render(["aaaaaaaa", "bbbb"], "yaml", render_opts)
    expect render_bad.ok to be no
    expect text.contains(render_bad.errors[0].message, "output exceeds") to be yes
    set render_incremental to yq_cli.yc_default_options()
    set render_incremental.max_output_bytes to 15
    set render_over to yq_cli.yc_render(["aaaa", "bbbb", "cccc"], "json", render_incremental)
    expect render_over.ok to be no
    expect text.contains(render_over.errors[0].message, "output exceeds") to be yes
    set render_ok to yq_cli.yc_render(["aaaa", "bbbb"], "json", render_incremental)
    expect render_ok.ok to be yes
    set raw_render_opts to yq_cli.yc_default_options()
    set raw_render_opts.raw_output to yes
    set raw_render_opts.max_output_bytes to 5
    set raw_over to yq_cli.yc_render(["abc", "def"], "yaml", raw_render_opts)
    expect raw_over.ok to be no
    expect text.contains(raw_over.errors[0].message, "output exceeds") to be yes
    set docs_opts to yq_cli.yc_default_options()
    set docs_opts.max_documents to 1
    set docs_over to yq_cli.yc_run_docs(".", [{a: 1}, {a: 2}], docs_opts)
    expect docs_over.ok to be no
    expect text.contains(docs_over.errors[0].message, "documents") to be yes
end

test "app-yq: pinned in-place reads are bounded by metadata"
    import yq_cli
    import jq_core
    import uuid
    set path to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_pinned_read.yaml"
    files.write(path, "a: 1\n")
    set pin to jq_core.jq_pinned_open(path)
    expect pin.ok to be yes
    try
        set read_ok to yq_cli.yc_pinned_read_text(pin)
        expect read_ok.ok to be yes
        expect read_ok.text to be "a: 1\n"
        set fake_too_large to {ok: yes, fd_path: pin.fd_path, real: pin.real, size: 16777217}
        set too_large to yq_cli.yc_pinned_read_text(fake_too_large)
        expect too_large.ok to be no
        expect text.contains(too_large.message, "larger than") to be yes
    finally
        jq_core.jq_pinned_close(pin)
        if files.exists(path) is yes then
            files.delete(path)
        end
    end
end

test "app-yq: XML rejects DOCTYPE/XXE and enforces BOM and Unicode policy consistently"
    import yq_xml
    import yq_yaml
    import jq_core
    import jq_cli
    set bom to bytes.text([239, 187, 191])
    set bidi to bytes.text([226, 128, 174])
    set zwsp to bytes.text([226, 128, 139])
    set soft_hyphen to bytes.text([194, 173])
    set nel to bytes.text([194, 133])
    set nonchar to bytes.text([239, 191, 190])
    set decl_bom to yq_xml.xx_parse_documents(bom + "<?xml version=\"1.0\"?><root><a>1</a></root>")
    expect decl_bom.ok to be yes
    expect decl_bom.docs[0].root.a to be "1"
    set root_bom to yq_xml.xx_parse_documents(bom + "<root>x</root>")
    expect root_bom.ok to be yes
    expect root_bom.docs[0].root to be "x"
    set double_bom to yq_xml.xx_parse_documents(bom + bom + "<root/>")
    expect double_bom.ok to be no
    expect text.contains(double_bom.errors[0].message, "forbidden") to be yes
    set mid_bom to yq_xml.xx_parse_documents("<a>x" + bom + "y</a>")
    expect mid_bom.ok to be no
    expect text.contains(mid_bom.errors[0].message, "forbidden") to be yes
    set hostile_chars to [bidi, zwsp, soft_hyphen, nel, nonchar]
    for each hostile in hostile_chars
        set parse_bad to yq_xml.xx_parse_documents("<a>x" + hostile + "y</a>")
        expect parse_bad.ok to be no
        expect text.contains(parse_bad.errors[0].message, "forbidden") to be yes
        set attr_rec to collections.namedtuple(["+@v"], ["x" + hostile + "y"])
        set attr_bad to yq_xml.xx_parse_documents("<a v=\"x" + hostile + "y\"/>")
        expect attr_bad.ok to be no
        set ser_bad to yq_xml.xx_stringify_checked({a: {item: "x" + hostile + "y"}})
        expect ser_bad.ok to be no
        set ser_attr_bad to yq_xml.xx_stringify_checked({a: attr_rec})
        expect ser_attr_bad.ok to be no
    end
    // Hostile bidi must not survive through numeric character references either.
    set bad_ref to yq_xml.xx_parse_documents("<a>&#x202E;</a>")
    expect bad_ref.ok to be no
    expect text.contains(bad_ref.errors[0].message, "entity") to be yes
    // CRLF and lone CR are normalized to LF before parsing, matching YAML.
    set norm_xml to yq_xml.xx_parse_documents("<a>line1\r\nline2\rline3</a>")
    expect norm_xml.ok to be yes
    expect norm_xml.docs[0].a to be "line1\nline2\nline3"
    set norm_yaml to yq_yaml.yy_parse_documents("a: |\r\n  one\r\n  two\r\n")
    expect norm_yaml.ok to be yes
    expect text.contains(norm_yaml.docs[0].a, "one\ntwo") to be yes
    // DOCTYPE/DTD, internal billion-laughs entities and external entities are rejected.
    set doctypes to [
        "<!DOCTYPE root [<!ENTITY x \"y\">]><root>&x;</root>",
        "<!DOCTYPE lolz [<!ENTITY lol \"lol\"><!ENTITY lol1 \"&lol;&lol;&lol;&lol;&lol;\"><!ENTITY lol2 \"&lol1;&lol1;&lol1;&lol1;&lol1;\">]><lolz>&lol2;</lolz>",
        "<!DOCTYPE root SYSTEM \"file:///etc/passwd\"><root/>",
        "<!DOCTYPE root PUBLIC \"-//X//EN\" \"http://example.invalid/evil.dtd\"><root/>",
        "<!doctype root [<!ENTITY xxe SYSTEM \"file:///etc/passwd\">]><root>&xxe;</root>",
        "<!ENTITY x \"y\">"
    ]
    for each dt in doctypes
        set dt_parse to yq_xml.xx_parse_documents(dt)
        expect dt_parse.ok to be no
        expect text.contains(dt_parse.errors[0].message, "not supported") to be yes
    end
    set ext_ref to yq_xml.xx_parse_documents("<root>&xxe;</root>")
    expect ext_ref.ok to be no
    expect text.contains(ext_ref.errors[0].message, "entity") to be yes
    // JSON intentionally keeps RFC/jq behavior while XML/YAML enforce strict policy.
    set json_bidi to jq_core.jq_parse_json("\"x" + bidi + "y\"")
    expect json_bidi.ok to be yes
    expect json_bidi.value to be "x" + bidi + "y"
    set json_render to jq_cli.run_filter(".", "x" + bidi + "y")
    expect json_render.ok to be yes
    expect json_render.values[0] to be "x" + bidi + "y"
    set json_cli_out to jq_cli.cli_run_command([".", "-"], "\"x" + bidi + "y\"")
    expect json_cli_out.ok to be yes
    expect json_cli_out.output to be "\"x" + bidi + "y\""
    set json_cli_raw to jq_cli.cli_run_command(["-r", ".", "-"], "\"x" + bidi + "y\"")
    expect json_cli_raw.ok to be yes
    expect json_cli_raw.output to be "x" + bidi + "y"
end

test "app-yq: raw input CLI handles empty, CRLF, lone CR, missing newline, controls and caps"
    import jq_cli
    set empty to jq_cli.cli_run_command(["-R", ".", "-"], "")
    expect empty.ok to be yes
    expect length(empty.records) to be 0
    expect length(empty.values) to be 0
    expect empty.output to be ""
    expect empty.has_output to be no
    set empty_slurp to jq_cli.cli_run_command(["-R", "-s", ".", "-"], "")
    expect empty_slurp.ok to be yes
    expect empty_slurp.values to be [[]]
    set one_nl to jq_cli.cli_run_command(["-R", ".", "-"], "\n")
    expect length(one_nl.records) to be 1
    expect one_nl.values to be [""]
    expect one_nl.lines to be ["\"\""]
    set crlf to jq_cli.cli_run_command(["-R", ".", "-"], "a\r\nb\r\n")
    expect crlf.ok to be yes
    // jq -R strips only the terminating \\n; CR is preserved verbatim.
    expect crlf.values to be ["a\r", "b\r"]
    expect crlf.lines to be ["\"a\\r\"", "\"b\\r\""]
    set lone_cr to jq_cli.cli_run_command(["-R", ".", "-"], "a\rb")
    expect lone_cr.values to be ["a\rb"]
    expect length(lone_cr.records) to be 1
    set no_trailing_nl to jq_cli.cli_run_command(["-R", ".", "-"], "first\nsecond")
    expect no_trailing_nl.values to be ["first", "second"]
    expect length(no_trailing_nl.records) to be 2
    set nul to bytes.text([0])
    set ctrl to bytes.text([1])
    set controls to jq_cli.cli_run_command(["-R", ".", "-"], "a" + nul + ctrl + "b\n")
    expect controls.ok to be yes
    expect controls.values to be ["a" + nul + ctrl + "b"]
    expect controls.output to be "\"a\\u0000\\u0001b\""
    set raw_out to jq_cli.cli_run_command(["-R", "-r", ".", "-"], "line" + ctrl + "end\n")
    expect raw_out.ok to be yes
    expect raw_out.output to be "line" + ctrl + "end"
    // Record cap exact boundary and off-by-one rejection.
    set opts to jq_cli.cli_default_options()
    set opts.raw_input to yes
    set opts.max_raw_records to 2
    set at_cap to jq_cli.cli_ingest_text("a\nb\n", "<raw>", opts)
    expect length(at_cap.records) to be 2
    expect length(at_cap.errors) to be 0
    set over_cap to jq_cli.cli_ingest_text("a\nb\nc\n", "<raw>", opts)
    expect length(over_cap.records) to be 0
    expect length(over_cap.errors) to be 1
    expect text.contains(over_cap.errors[0].message, "more than 2 records") to be yes
    set single_cap to jq_cli.cli_ingest_text("\n", "<raw>", opts)
    expect length(single_cap.records) to be 1
    set empty_cap to jq_cli.cli_ingest_text("", "<raw>", opts)
    expect length(empty_cap.records) to be 0
end

test "app-yq: JSON/filter recursion depth boundaries and duplicate/NaN tokens are bounded"
    import jq_core
    import jq_filter
    import jq_cli
    import yq_yaml
    import yq_cli
    set json_ok to "1"
    set jd to 0
    while jd < 127
        set json_ok to "[" + json_ok + "]"
        set jd to jd + 1
    end
    set ok_parse to jq_core.jq_parse_json(json_ok)
    expect ok_parse.ok to be yes
    set deep_json_out to yq_cli.yc_render([ok_parse.value], "json", yq_cli.yc_default_options())
    expect deep_json_out.ok to be yes
    expect length(deep_json_out.output) to be 2 * 127 + 1
    set json_bad to "[" + json_ok + "]"
    set bad_parse to jq_core.jq_parse_json(json_bad)
    expect bad_parse.ok to be no
    expect text.contains(bad_parse.message, "depth") to be yes
    set filter_ok to "."
    set fi to 0
    while fi < 32
        set filter_ok to "(" + filter_ok + ")"
        set fi to fi + 1
    end
    set fp_ok to jq_filter.jq_parse_filter(filter_ok)
    expect fp_ok.ok to be yes
    set filter_bad to "(" + filter_ok + ")"
    set fp_bad to jq_filter.jq_parse_filter(filter_bad)
    expect fp_bad.ok to be no
    expect text.contains(fp_bad.message, "depth") to be yes
    // Trailing tokens and non-JSON numeric names must not be silently accepted.
    for each bad_json in ["1 2", "true false", "{\"a\": 1} tail", "[1] []", "NaN", "Infinity", "-Infinity"]
        set bt to jq_core.jq_parse_json(bad_json)
        expect bt.ok to be no
    end
    // NaN/Infinity are not JSON tokens, but "NaN" as a string key and YAML scalar text are valid.
    for each nan_token in ["NaN", "Infinity", "-Infinity", "nan", "inf"]
        set nt to jq_core.jq_parse_json(nan_token)
        expect nt.ok to be no
        set yt to yq_yaml.yy_parse_documents("k: " + nan_token + "\n")
        expect yt.ok to be yes
        expect yt.docs[0].k to be nan_token
    end
    set nan_key to jq_core.jq_parse_json("{\"NaN\": 1, \"Infinity\": 2}")
    expect nan_key.ok to be yes
    expect collections.field(nan_key.value, "NaN") to be 1
    expect collections.field(nan_key.value, "Infinity") to be 2
    set dup_nan_key to jq_core.jq_parse_json("{\"NaN\": 1, \"NaN\": 2}")
    expect dup_nan_key.ok to be no
    expect text.contains(dup_nan_key.message, "duplicate") to be yes
    // YAML .nan/.inf stay quoted strings on round-trip rather than numbers.
    set yaml_special to yq_yaml.yy_stringify_checked({a: "NaN", b: ".inf", c: ".nan"})
    expect yaml_special.ok to be yes
    set yaml_special_back to yq_yaml.yy_parse_documents(yaml_special.output + "\n")
    expect yaml_special_back.ok to be yes
    expect yaml_special_back.docs[0].a to be "NaN"
    expect yaml_special_back.docs[0].b to be ".inf"
    expect yaml_special_back.docs[0].c to be ".nan"
end

test "app-yq: YAML scalar injection round-trips and UTF-8 indexing stay codepoint-safe"
    import yq_yaml
    import jq_cli
    import yq_engine
    set tricky to ["", "true", "false", "null", "~", "yes", "no", "on", "off", "123", "1.50", "1e2", "2024-01-01", "12:30:45", "NaN", ".inf", "- item", "?", "? item", "a: b", "a : b", "a: b: c", "a#b", "# comment", "#leading", "---", "...", "key:\n  nested: 1", "  leading", "trailing  ", "\"quoted\"", "'single'", "a\\b", "!tag", "&anchor", "*alias", "@x", "`x", "%x", "line1\nline2", "a\tb", "a\r\nb"]
    for each scalar in tricky
        set emitted to yq_yaml.yy_stringify_checked({k: scalar})
        expect emitted.ok to be yes
        set parsed to yq_yaml.yy_parse_documents(emitted.output + "\n")
        expect parsed.ok to be yes
        expect collections.field(parsed.docs[0], "k") to be scalar
    end
    set key_tricky to ["a: b", "- x", "#k", "---", "true", "null", "line\nbreak", "a\tb"]
    for each key in key_tricky
        set doc to collections.namedtuple([key], ["v"])
        set emitted_key to yq_yaml.yy_stringify_checked(doc)
        expect emitted_key.ok to be yes
        set parsed_key to yq_yaml.yy_parse_documents(emitted_key.output + "\n")
        expect parsed_key.ok to be yes
        expect collections.field(parsed_key.docs[0], key) to be "v"
    end
    set utf8_text to "aé中😀z"
    expect length(utf8_text) to be 5
    expect jq_cli.run_filter("length", utf8_text).values to be [5]
    expect jq_cli.run_filter(".[1:3]", utf8_text).values to be ["é中"]
    expect jq_cli.run_filter(".[-2:]", utf8_text).values to be ["😀z"]
    expect jq_cli.run_filter("reverse", utf8_text).values to be ["z😀中éa"]
    expect jq_cli.run_filter("split(\"\") | length", utf8_text).values to be [5]
    expect jq_cli.run_filter("split(\"\")", utf8_text).values to be [["a", "é", "中", "😀", "z"]]
    expect yq_engine.ye_split_bounded(utf8_text, "").value to be ["a", "é", "中", "😀", "z"]
    expect jq_cli.run_filter(".[100:200]", utf8_text).values to be [""]
    expect jq_cli.run_filter(".[-100:2]", utf8_text).values to be ["aé"]
    expect jq_cli.run_filter("split(\"😀\")", "a😀b😀c").values to be [["a", "b", "c"]]
    expect jq_cli.run_filter("join(\"😀\")", ["a", "b"]).values to be ["a😀b"]
    // Combining sequences are indexed by codepoint, not grapheme cluster.
    set combining to "e" + bytes.text([204, 129])
    expect length(combining) to be 2
    expect jq_cli.run_filter("length", combining).values to be [2]
    expect jq_cli.run_filter(".[1:2]", combining).values to be [bytes.text([204, 129])]
    expect jq_cli.run_filter("reverse", combining).values to be [bytes.text([204, 129]) + "e"]
    // NUL and BOM inside strings remain codepoint-addressable.
    set bom_char to bytes.text([239, 187, 191])
    set embedded to "a" + bom_char + bytes.text([0]) + "z"
    expect jq_cli.run_filter("length", embedded).values to be [4]
    expect jq_cli.run_filter(".[1:2]", embedded).values to be [bom_char]
    expect jq_cli.run_filter(".[2:3]", embedded).values to be [bytes.text([0])]
    set emitted_utf8 to yq_yaml.yy_stringify_checked({k: utf8_text})
    expect emitted_utf8.ok to be yes
    set back_utf8 to yq_yaml.yy_parse_documents(emitted_utf8.output + "\n")
    expect back_utf8.ok to be yes
    expect back_utf8.docs[0].k to be utf8_text
end

test "app-yq: numeric precision boundaries reject unsafe digits consistently"
    import jq_core
    import jq_filter
    import yq_yaml
    import jq_cli
    import yq_engine
    set good_nums to ["0", "-0", "900719925474099", "999999999999999", "-999999999999999", "1e308", "1e-307", "123456789012345", "1000000000000000", "9007199254740991", "9007199254740992", "-9007199254740992", "1.2345678901234567", "123456789012345.0", "0.30000000000000004"]
    for each good_num in good_nums
        set jp to jq_core.jq_parse_json(good_num)
        expect jp.ok to be yes
        set yp to yq_yaml.yy_parse_documents("k: " + good_num + "\n")
        expect yp.ok to be yes
        set fp to jq_cli.run_filter(good_num, nothing)
        expect fp.ok to be yes
    end
    set bad_nums to ["9007199254740993", "-9007199254740993", "1e309", "-1e309", "1e-324", "1e-400"]
    for each bad_num in bad_nums
        set jb to jq_core.jq_parse_json(bad_num)
        expect jb.ok to be no
        set yb to yq_yaml.yy_parse_documents("k: " + bad_num + "\n")
        expect yb.ok to be no
        set fb to jq_cli.run_filter(bad_num, nothing)
        expect fb.ok to be no
    end
    set yaml_bad_overflow to yq_yaml.yy_parse_documents("k: 1e309\n")
    expect yaml_bad_overflow.ok to be no
    set yaml_good_neg to yq_yaml.yy_parse_documents("k: -1.5e-10\n")
    expect yaml_good_neg.ok to be yes
    // Signed zero parses without inventing a non-zero sign or value.
    set neg_zero_json to jq_core.jq_parse_json("-0")
    expect neg_zero_json.ok to be yes
    expect neg_zero_json.value to be 0
    set neg_zero_yaml to yq_yaml.yy_parse_documents("k: -0\n")
    expect neg_zero_yaml.ok to be yes
    expect neg_zero_yaml.docs[0].k to be 0
    // Largest fully identified integer survives YAML/JSON round-trip text unchanged.
    set safe_back to yq_yaml.yy_stringify_checked({id: 900719925474099})
    expect safe_back.ok to be yes
    set safe_reparse to yq_yaml.yy_parse_documents(safe_back.output + "\n")
    expect safe_reparse.ok to be yes
    expect safe_reparse.docs[0].id to be 900719925474099
    expect jq_core.jq_parse_json("{\"id\": 900719925474099}").value.id to be 900719925474099
    // Large index and arithmetic updates reject precision-losing literals.
    set bad_index to yq_engine.ye_eval_expression(".a[9007199254740993] = 1", {})
    expect bad_index.ok to be no
    set bad_add to yq_engine.ye_eval_expression(".n += 9007199254740993", {n: 1})
    expect bad_add.ok to be no
    set bad_sub to yq_engine.ye_eval_expression(".n -= 9007199254740993", {n: 1})
    expect bad_sub.ok to be no
end

test "app-yq: atomic in-place safety status reports core durability and mode limits"
    import yq_cli
    import path
    import files
    import uuid
    set status to yq_cli.yc_write_safety_status()
    expect status.ok to be yes
    expect status.atomic_temp_rename to be yes
    expect status.unique_exclusive_temp to be yes
    expect status.symlink_and_nonregular_rejected to be yes
    expect status.stale_content_revalidation to be yes
    expect status.backup_transactional_rollback to be yes
    expect status.mode_seeded_by_copy to be yes
    expect status.fsync_available to be no
    expect status.chmod_available to be no
    expect status.mode_metadata_available to be no
    expect status.durable_to_power_loss to be no
    expect status.residual_toctou_window to be yes
    expect length(status.core_blockers) to be 3
    set path to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_safety_status.yaml"
    try
        files.write(path, "a: 1\n")
        set st to path.lstat(path)
        expect st.kind to be "file"
        expect st.size to be 5
        expect st.is_symlink to be no
        // Redblue lstat exposes only kind/size/is_symlink; mode is not available.
        expect keys(st) to be ["kind", "size", "is_symlink"]
        set opts to yq_cli.yc_default_options()
        set opts.backup to yes
        set written to yq_cli.yc_write_inplace(path, "a: 1\n", "a: 2\n", opts)
        expect written.ok to be yes
        expect files.read(path) to be "a: 2\n"
        expect files.read(path + ".bak") to be "a: 1\n"
        set listing to path.list("tests/fixtures/tmp")
        for each name in listing
            if text.starts_with(name, "tests/fixtures/tmp/app_yq_") is yes then
                expect text.contains(name, "_safety_status.yaml.yq.tmp.") to be no
            end
        end
        files.delete(path)
        files.delete(path + ".bak")
    finally
        if files.exists(path) is yes then
            files.delete(path)
        end
        if files.exists(path + ".bak") is yes then
            files.delete(path + ".bak")
        end
    end
end

test "app-yq: in-place refuses no-result, missing-path and empty-output rewrites"
    import yq_cli
    import uuid
    set guard_dir to "tests/fixtures/tmp"
    set guard_id to text.replace(uuid.generate(), "-", "")
    set guard_one to guard_dir + "/app_yq_" + guard_id + "_guard_one.yaml"
    set guard_two to guard_dir + "/app_yq_" + guard_id + "_guard_two.yaml"
    try
        files.write(guard_one, "a: 1\n")
        files.write(guard_two, "b: 2\n")
        set empty_query to yq_cli.yc_run_command(["-i", "empty", guard_one], "")
        expect empty_query.ok to be no
        expect empty_query.status to be 5
        expect empty_query.mutated to be no
        expect files.read(guard_one) to be "a: 1\n"
        set missing_query to yq_cli.yc_run_command(["-i", ".missing", guard_one], "")
        expect missing_query.ok to be no
        expect missing_query.status to be 5
        expect missing_query.mutated to be no
        expect text.contains(missing_query.message, "missing path") to be yes
        expect files.read(guard_one) to be "a: 1\n"
        set batch_noop to yq_cli.yc_run_command(["-i", "empty", guard_one, guard_two], "")
        expect batch_noop.ok to be no
        expect batch_noop.mutated to be no
        expect files.read(guard_one) to be "a: 1\n"
        expect files.read(guard_two) to be "b: 2\n"
        set batch_missing to yq_cli.yc_run_command(["-i", ".absent", guard_one, guard_two], "")
        expect batch_missing.ok to be no
        expect batch_missing.mutated to be no
        expect files.read(guard_one) to be "a: 1\n"
        expect files.read(guard_two) to be "b: 2\n"
        set valid_edit to yq_cli.yc_run_command(["-i", ".a = 3", guard_one], "")
        expect valid_edit.ok to be yes
        expect valid_edit.mutated to be yes
        expect files.read(guard_one) to be "a: 3\n"
        files.delete(guard_one)
        files.delete(guard_two)
    finally
        if files.exists(guard_one) is yes then
            files.delete(guard_one)
        end
        if files.exists(guard_two) is yes then
            files.delete(guard_two)
        end
    end
end

test "app-yq: stream reader preserves exact trailing newlines, blank lines and CRLF"
    import yq_cli
    import jq_cli
    import uuid
    set exact_path to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_stream_exact_newlines.txt"
    set samples to ["abc", "abc\n", "abc\n\n\n", "a\r\nb\r\n", "\r\n", "line\r\n\r\n", "x\ny\n"]
    try
        for each sample in samples
            files.write(exact_path, sample)
            set h1 to files.open_lines(exact_path)
            set yq_read to yq_cli.yc_read_stream_limits(h1, 100, 100)
            files.close(h1)
            expect yq_read.ok to be yes
            expect yq_read.text to be sample
            set h2 to files.open_lines(exact_path)
            set jq_read to jq_cli.cli_read_stream_limits(h2, 100, 100)
            files.close(h2)
            expect jq_read.ok to be yes
            expect jq_read.text to be sample
        end
        files.delete(exact_path)
    finally
        if files.exists(exact_path) is yes then
            files.delete(exact_path)
        end
    end
end

test "app-yq: XML rejects raw CDATA terminator and misplaced declarations"
    import yq_xml
    set raw_end to yq_xml.xx_parse_documents("<a>x]]>y</a>")
    expect raw_end.ok to be no
    expect text.contains(raw_end.message, "]]>") to be yes
    set cdata_ok to yq_xml.xx_parse_documents("<a><![CDATA[x]]]]><![CDATA[>y]]></a>")
    expect cdata_ok.ok to be yes
    set decl_ok to yq_xml.xx_parse_documents("<?xml version=\"1.0\"?><a/>")
    expect decl_ok.ok to be yes
    set decl_after_space to yq_xml.xx_parse_documents(" \n<?xml version=\"1.0\"?><a/>")
    expect decl_after_space.ok to be no
    set decl_twice to yq_xml.xx_parse_documents("<?xml version=\"1.0\"?><?xml version=\"1.0\"?><a/>")
    expect decl_twice.ok to be no
    set decl_comment_first to yq_xml.xx_parse_documents("<!-- c --><?xml version=\"1.0\"?><a/>")
    expect decl_comment_first.ok to be no
    set decl_in_child to yq_xml.xx_parse_documents("<a><?xml version=\"1.0\"?></a>")
    expect decl_in_child.ok to be no
    set decl_after_root to yq_xml.xx_parse_documents("<a/><?xml version=\"1.0\"?>")
    expect decl_after_root.ok to be no
    set pi_ok to yq_xml.xx_parse_documents("<?app target?><a><?pi x?></a><!-- tail -->")
    expect pi_ok.ok to be yes
    set pi_case_bad to yq_xml.xx_parse_documents("<?XML version=\"1.0\"?><a/>")
    expect pi_case_bad.ok to be no
end

test "app-yq: XML rejects combining +content with child elements"
    import yq_xml
    set bad_rec to collections.namedtuple(["child", "+content"], ["x", "text"])
    set bad to yq_xml.xx_stringify_checked({root: bad_rec})
    expect bad.ok to be no
    expect text.contains(bad.message, "+content") to be yes
    set bad_nodes_rec to collections.namedtuple(["child", "+nodes"], ["x", []])
    set bad_nodes to yq_xml.xx_stringify_checked({root: bad_nodes_rec})
    expect bad_nodes.ok to be no
    expect text.contains(bad_nodes.message, "+nodes") to be yes
    set parsed_nodes to yq_xml.xx_parse_documents("<p>a<b>x</b>c</p>")
    expect parsed_nodes.ok to be yes
    set nodes to collections.field(parsed_nodes.docs[0].p, "+nodes")
    expect length(nodes) to be 3
    set roundtrip to yq_xml.xx_stringify_checked(parsed_nodes.docs[0])
    expect roundtrip.ok to be yes
    expect text.contains(roundtrip.output, "<p>a<b>x</b>c</p>") to be yes
end

test "app-yq: XML rejects attribute whitespace omissions and preserves mixed whitespace"
    import yq_xml
    set bad_double to yq_xml.xx_parse_documents("<a x=\"1\"y=\"2\"/>")
    expect bad_double.ok to be no
    expect text.contains(bad_double.errors[0].message, "whitespace") to be yes
    set bad_open to yq_xml.xx_parse_documents("<a x=\"1\"y=\"2\"></a>")
    expect bad_open.ok to be no
    set bad_single to yq_xml.xx_parse_documents("<a x='1'y='2'/>")
    expect bad_single.ok to be no
    expect text.contains(bad_single.errors[0].message, "whitespace") to be yes
    set valid to yq_xml.xx_parse_documents("<a x=\"1\" y='2'/>")
    expect valid.ok to be yes
    expect collections.field(valid.docs[0].a, "+@x") to be "1"
    expect collections.field(valid.docs[0].a, "+@y") to be "2"
    set mixed to yq_xml.xx_parse_documents("<p><b/> <c/></p>")
    expect mixed.ok to be yes
    set mixed_nodes to collections.field(mixed.docs[0].p, "+nodes")
    expect length(mixed_nodes) to be 3
    expect mixed_nodes[1].kind to be "text"
    expect mixed_nodes[1].value to be " "
    set mixed_out to yq_xml.xx_stringify_checked(mixed.docs[0])
    expect mixed_out.ok to be yes
    expect mixed_out.output to be "<p><b></b> <c></c></p>\n"
    set mixed_again to yq_xml.xx_parse_documents(mixed_out.output)
    expect mixed_again.ok to be yes
    set mixed_again_nodes to collections.field(mixed_again.docs[0].p, "+nodes")
    expect mixed_again_nodes[1].value to be " "
    set padded_mixed to yq_xml.xx_parse_documents("<p> <b/> <c/> </p>")
    expect padded_mixed.ok to be yes
    set padded_out to yq_xml.xx_stringify_checked(padded_mixed.docs[0])
    expect padded_out.ok to be yes
    expect padded_out.output to be "<p> <b></b> <c></c> </p>\n"
    set space_only to yq_xml.xx_parse_documents("<p>   </p>")
    expect space_only.ok to be yes
    expect space_only.docs[0].p to be "   "
    set space_out to yq_xml.xx_stringify_checked(space_only.docs[0])
    expect space_out.ok to be yes
    expect space_out.output to be "<p>   </p>\n"
    set padded_text to yq_xml.xx_parse_documents("<p> hi </p>")
    expect padded_text.ok to be yes
    expect padded_text.docs[0].p to be " hi "
    set padded_text_out to yq_xml.xx_stringify_checked(padded_text.docs[0])
    expect padded_text_out.ok to be yes
    expect padded_text_out.output to be "<p> hi </p>\n"
end

test "app-yq: stream fallback rejects oversized symlinked backing files from metadata"
    import yq_cli
    import jq_cli
    import files
    set symlink_path to "tests/fixtures/symlink_target.yaml"
    set h1 to files.open_lines(symlink_path)
    set yq_bytes to yq_cli.yc_read_stream_limits(h1, 1000, 4)
    files.close(h1)
    expect yq_bytes.ok to be no
    expect text.contains(yq_bytes.message, "bytes") to be yes
    set h2 to files.open_lines(symlink_path)
    set jq_bytes to jq_cli.cli_read_stream_limits(h2, 1000, 4)
    files.close(h2)
    expect jq_bytes.ok to be no
    expect text.contains(jq_bytes.message, "bytes") to be yes
    set h3 to files.open_lines(symlink_path)
    set yq_chars to yq_cli.yc_read_stream_limits(h3, 3, 1000)
    files.close(h3)
    expect yq_chars.ok to be no
    expect text.contains(yq_chars.message, "characters") to be yes
    set h4 to files.open_lines(symlink_path)
    set jq_chars to jq_cli.cli_read_stream_limits(h4, 3, 1000)
    files.close(h4)
    expect jq_chars.ok to be no
    expect text.contains(jq_chars.message, "characters") to be yes
end

test "app-yq: crash leftovers and backup collisions stay transactional"
    import yq_cli
    import jq_core
    import uuid
    set crash_id to text.replace(uuid.generate(), "-", "")
    set target to "tests/fixtures/tmp/app_yq_" + crash_id + "_crash_target.yaml"
    set backup to target + ".bak"
    set staged to target + ".yq.tmp.crashleftover.0"
    try
        files.write(target, "a: 1\n")
        // Simulate a crash that left a truncated staging sibling behind.
        files.write(staged, "a: truncated")
        set opts to yq_cli.yc_default_options()
        set opts.backup to yes
        set written to yq_cli.yc_run_command(["-i", "--backup", ".a = 2", target], "")
        expect written.ok to be yes
        expect written.mutated to be yes
        expect files.read(target) to be "a: 2\n"
        expect files.read(backup) to be "a: 1\n"
        expect files.read(staged) to be "a: truncated"
        // A hard-linked/aliased input path still collides with the backup
        // destination via canonical identity rather than lexical equality.
        set alias_path to "tests/fixtures/tmp/./" + "app_yq_" + crash_id + "_crash_target.yaml.bak"
        set collides to yq_cli.yc_backup_path_collides(alias_path, [{name: backup, text: "a: 1\n"}])
        expect collides to be yes
        set direct_collision to yq_cli.yc_write_inplace(target, "a: 2\n", "a: 3\n", opts)
        expect direct_collision.ok to be no
        expect text.contains(direct_collision.message, "backup") to be yes
        expect files.read(target) to be "a: 2\n"
        expect files.read(backup) to be "a: 1\n"
        set retry to yq_cli.yc_run_command(["-i", ".a = 4", target], "")
        expect retry.ok to be yes
        expect files.read(target) to be "a: 4\n"
        expect files.exists(staged) to be yes
        files.delete(staged)
        files.delete(target)
        files.delete(backup)
    finally
        if files.exists(staged) is yes then
            files.delete(staged)
        end
        if files.exists(target) is yes then
            files.delete(target)
        end
        if files.exists(backup) is yes then
            files.delete(backup)
        end
    end
end

test "app-yq: numeric boundary acceptance covers JSON, YAML, filter and arithmetic"
    import jq_core
    import jq_cli
    import yq_yaml
    import yq_engine
    set exact_int to 1000000000000000
    set json_big to jq_core.jq_parse_json("[1000000000000000, 9007199254740991, 9007199254740992]")
    expect json_big.ok to be yes
    expect json_big.value[0] to be exact_int
    expect json_big.value[1] to be 9007199254740991
    expect json_big.value[2] to be 9007199254740992
    set yaml_big to yq_yaml.yy_parse_documents("a: 1000000000000000\nb: 9007199254740991\nc: 9007199254740992\nd: 1.2345678901234567\n")
    expect yaml_big.ok to be yes
    expect yaml_big.docs[0].a to be exact_int
    expect yaml_big.docs[0].b to be 9007199254740991
    expect yaml_big.docs[0].c to be 9007199254740992
    expect yaml_big.docs[0].d to be 1.2345678901234567
    set filter_big to jq_cli.run_filter("1000000000000000 + 1", nothing)
    expect filter_big.ok to be yes
    expect filter_big.values[0] to be 1000000000000001
    set arith_double to yq_engine.ye_eval_expression(".a + .b", {a: 1.0000000000000002, b: 0.0000000000000002})
    expect arith_double.ok to be yes
    expect arith_double.values[0] to be 1.0000000000000004
    set rounded to jq_core.jq_parse_json("9007199254740993")
    expect rounded.ok to be no
    expect text.contains(rounded.message, "precision") to be yes
    set rounded_neg to yq_yaml.yy_parse_documents("a: -9007199254740993\n")
    expect rounded_neg.ok to be no
    expect text.contains(rounded_neg.message, "precision") to be yes
end

test "app-yq: XML repeated entities and mixed text nodes scan linearly"
    import yq_xml
    set parts to ["<root a=\""]
    set i to 0
    while i < 20000
        set parts to push(parts, "&amp;")
        set i to i + 1
    end
    set parts to push(parts, "\">")
    set i to 0
    while i < 1000
        set parts to push(parts, "<b>x&#65;y</b>")
        set i to i + 1
    end
    set i to 0
    while i < 40000
        set parts to push(parts, "&amp;")
        set i to i + 1
    end
    set parts to push(parts, "</root>")
    set xml_text to text.join(parts, "")
    set started to time.now()
    set started_ns to started.seconds * 1000000000 + started.nanoseconds
    set parsed to yq_xml.xx_parse_documents(xml_text)
    set ended to time.now()
    set ended_ns to ended.seconds * 1000000000 + ended.nanoseconds
    set elapsed_ms to (ended_ns - started_ns) / 1000000
    expect parsed.ok to be yes
    expect elapsed_ms < 5000 to be yes
    set root_rec to parsed.docs[0].root
    expect length(collections.field(root_rec, "+@a")) to be 20000
    expect length(root_rec.b) to be 1000
    expect root_rec.b[0] to be "xAy"
    set mixed_nodes to collections.field(root_rec, "+nodes")
    expect length(mixed_nodes) to be 1001
    set tail_text to mixed_nodes[1000].value
    expect length(tail_text) to be 40000
    expect text.starts_with(tail_text, "&&&") to be yes
end

test "app-yq: regular-file stream reader preserves exact YAML block scalars and caps oversized lines"
    import yq_cli
    import yq_yaml
    import yq_engine
    import jq_core
    import files
    import uuid
    set fallback_path to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_pipe_fallback.txt"
    set raw_yaml to "a: |+\n  line one\n  line two\n\n"
    try
        files.write(fallback_path, raw_yaml)
        set h1 to files.open_lines(fallback_path)
        set exact_fallback to jq_core.jq_read_stream_exact_limits(h1, 1000, 1000)
        files.close(h1)
        expect exact_fallback.ok to be yes
        expect exact_fallback.text is raw_yaml to be yes
        set piped_parse to yq_yaml.yy_parse_documents(exact_fallback.text)
        set file_parse to yq_yaml.yy_parse_documents(files.read(fallback_path))
        expect piped_parse.ok to be yes
        expect file_parse.ok to be yes
        expect piped_parse.docs[0].a is file_parse.docs[0].a to be yes
        expect text.ends_with(piped_parse.docs[0].a, "\n") to be yes
        // A single oversized physical line is rejected by both caps on the
        // pinned regular-file path.
        files.write(fallback_path, "a: " + yq_engine.ye_repeat("x", 2000))
        set h2 to files.open_lines(fallback_path)
        set too_many_chars to jq_core.jq_read_stream_exact_limits(h2, 100, 100000)
        files.close(h2)
        expect too_many_chars.ok to be no
        expect text.contains(too_many_chars.message, "characters") to be yes
        set h3 to files.open_lines(fallback_path)
        set too_many_bytes to jq_core.jq_read_stream_exact_limits(h3, 100000, 100)
        files.close(h3)
        expect too_many_bytes.ok to be no
        expect text.contains(too_many_bytes.message, "bytes") to be yes
        files.delete(fallback_path)
    finally
        if files.exists(fallback_path) is yes then
            files.delete(fallback_path)
        end
    end
end

test "app-yq: rollback verifies pinned committed inode and preserves swapped replacements"
    import yq_cli
    import files
    import uuid
    set rollback_id to text.replace(uuid.generate(), "-", "")
    set target to "tests/fixtures/tmp/app_yq_" + rollback_id + "_identity_target.yaml"
    set moved to target + ".moved"
    set replacement to "tests/fixtures/tmp/app_yq_" + rollback_id + "_identity_replacement.yaml"
    set backup to target + ".bak"
    try
        set opts to yq_cli.yc_default_options()
        // A normal rollback still restores the original content through the pin.
        files.write(target, "a: 1\n")
        set normal_write to yq_cli.yc_write_inplace_tracked(target, "a: 1\n", "a: 8\n", opts)
        expect normal_write.ok to be yes
        expect files.read(target) to be "a: 8\n"
        set normal_done to [{name: target, original: "a: 1\n", backup_created: no, backup_path: "", identity_pin: normal_write.identity_pin, identity_fd_path: normal_write.identity_fd_path}]
        set normal_errors to yq_cli.yc_rollback_committed(normal_done)
        expect length(normal_errors) to be 0
        expect files.read(target) to be "a: 1\n"
        // During a batch rollback, swapping a replacement into the committed
        // path must fail closed without overwriting the replacement and must
        // retain the backup for manual recovery.
        set tracked_write to yq_cli.yc_write_inplace_tracked(target, "a: 1\n", "a: 8\n", opts)
        expect tracked_write.ok to be yes
        files.write(backup, "a: 1\n")
        files.write(replacement, "a: 99\n")
        set swapped_done to [{name: target, original: "a: 1\n", backup_created: yes, backup_path: backup, identity_pin: tracked_write.identity_pin, identity_fd_path: tracked_write.identity_fd_path}]
        files.rename(target, moved)
        files.rename(replacement, target)
        set swapped_errors to yq_cli.yc_rollback_committed(swapped_done)
        expect length(swapped_errors) to be 1
        expect text.contains(swapped_errors[0].message, "backup preserved") to be yes
        expect files.read(target) to be "a: 99\n"
        expect files.read(moved) to be "a: 8\n"
        expect files.read(backup) to be "a: 1\n"
        files.delete(target)
        files.delete(moved)
        files.delete(backup)
    finally
        if files.exists(target) is yes then
            files.delete(target)
        end
        if files.exists(moved) is yes then
            files.delete(moved)
        end
        if files.exists(replacement) is yes then
            files.delete(replacement)
        end
        if files.exists(backup) is yes then
            files.delete(backup)
        end
    end
end

test "app-yq: nested flow scanning stays linear and depth-bounded"
    import yq_yaml
    import yq_engine
    set nested_text to "a: " + yq_engine.ye_repeat("[", 129) + "1" + yq_engine.ye_repeat("]", 129) + "\n"
    set nested to yq_yaml.yy_parse_documents(nested_text)
    expect nested.ok to be no
    expect text.contains(nested.errors[0].message, "nesting") to be yes
    set padded to "a: " + yq_engine.ye_repeat("[", 129) + yq_engine.ye_repeat("1,", 10001) + "1" + yq_engine.ye_repeat("]", 129) + "\n"
    set padded_parse to yq_yaml.yy_parse_documents(padded)
    expect padded_parse.ok to be no
    expect text.contains(padded_parse.errors[0].message, "nesting") to be yes
end

test "app-yq: in-place aggregate value and output budgets abort before mutation"
    import yq_cli
    import uuid
    set fixture_dir to "tests/fixtures/tmp"
    set run_id to text.replace(uuid.generate(), "-", "")
    set first to fixture_dir + "/app_yq_" + run_id + "_agg_first.yaml"
    set second to fixture_dir + "/app_yq_" + run_id + "_agg_second.yaml"
    try
        files.write(first, "a: 1\n")
        files.write(second, "a: 1\n")
        set vopts to yq_cli.yc_default_options()
        set vopts.max_total_values to 2
        set vres to yq_cli.yc_run_inplace("range(0; 3)", [{name: first, text: "a: 1\n"}, {name: second, text: "a: 1\n"}], vopts)
        expect vres.ok to be no
        expect vres.mutated to be no
        expect text.contains(vres.message, "values") to be yes
        expect files.read(first) to be "a: 1\n"
        expect files.read(second) to be "a: 1\n"
        set oopts to yq_cli.yc_default_options()
        set oopts.max_total_output_bytes to 7
        set ores to yq_cli.yc_run_inplace(".a = 2", [{name: first, text: "a: 1\n"}, {name: second, text: "a: 1\n"}], oopts)
        expect ores.ok to be no
        expect ores.mutated to be no
        expect text.contains(ores.message, "output") to be yes
        expect files.read(first) to be "a: 1\n"
        expect files.read(second) to be "a: 1\n"
        files.delete(first)
        files.delete(second)
    finally
        if files.exists(first) is yes then
            files.delete(first)
        end
        if files.exists(second) is yes then
            files.delete(second)
        end
    end
end

test "app-yq: descriptor binding rejects ambiguous aliases and tracks new handles"
    import yq_cli
    import jq_core
    import uuid
    set path to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_fd_owner.yaml"
    try
        files.write(path, "a: 1\n")
        set alias_one to files.open_lines(path)
        set alias_two to files.open_lines(path)
        set ambiguous to jq_core.jq_handle_fd_path(alias_one, path)
        expect ambiguous.fd_path to be nothing
        expect text.contains(ambiguous.message, "ambiguous") to be yes
        set pin to jq_core.jq_pinned_open(path)
        expect pin.ok to be yes
        files.close(alias_one)
        files.close(alias_two)
        set read_after_close to yq_cli.yc_pinned_read_text(pin)
        expect read_after_close.ok to be yes
        expect read_after_close.text to be "a: 1\n"
        jq_core.jq_pinned_close(pin)
        files.delete(path)
    finally
        if files.exists(path) is yes then
            files.delete(path)
        end
    end
end

test "app-yq: pinned deletes and rollback backups reject swapped replacements"
    import yq_cli
    import jq_core
    import uuid
    set fixture_dir to "tests/fixtures/tmp"
    set run_id to text.replace(uuid.generate(), "-", "")
    set target to fixture_dir + "/app_yq_" + run_id + "_del_target.yaml"
    set moved to target + ".moved"
    set replacement to fixture_dir + "/app_yq_" + run_id + "_del_replacement.yaml"
    set backup to target + ".bak"
    try
        files.write(target, "a: 1\n")
        set pin to jq_core.jq_pinned_open(target)
        expect pin.ok to be yes
        files.rename(target, moved)
        files.write(replacement, "a: 99\n")
        files.rename(replacement, target)
        set delete_swapped to yq_cli.yc_anchored_delete_pinned(target, pin)
        expect delete_swapped to be no
        expect files.read(target) to be "a: 99\n"
        expect files.read(moved) to be "a: 1\n"
        jq_core.jq_pinned_close(pin)
        files.delete(target)
        files.delete(moved)
        // Rollback with a pinned backup must not delete a replacement swapped
        // into the backup path while restoring the committed target.
        files.write(target, "a: 1\n")
        set opts to yq_cli.yc_default_options()
        set opts.backup to yes
        set committed to yq_cli.yc_write_inplace_tracked(target, "a: 1\n", "a: 8\n", opts)
        expect committed.ok to be yes
        expect is_record(committed.backup_pin) to be yes
        set saved_backup to target + ".saved"
        files.rename(backup, saved_backup)
        files.write(replacement, "a: 77\n")
        files.rename(replacement, backup)
        set done to [{name: target, original: "a: 1\n", backup_created: yes, backup_path: backup, backup_pin: committed.backup_pin, identity_pin: committed.identity_pin, identity_fd_path: committed.identity_fd_path}]
        set errors to yq_cli.yc_rollback_committed(done)
        expect length(errors) to be 0
        expect files.read(target) to be "a: 1\n"
        expect files.read(backup) to be "a: 77\n"
        expect files.read(saved_backup) to be "a: 1\n"
        set plain_delete to yq_cli.yc_anchored_delete(saved_backup)
        expect plain_delete to be yes
        files.delete(target)
        files.delete(backup)
    finally
        if files.exists(target) is yes then
            files.delete(target)
        end
        if files.exists(moved) is yes then
            files.delete(moved)
        end
        if files.exists(replacement) is yes then
            files.delete(replacement)
        end
        if files.exists(backup) is yes then
            files.delete(backup)
        end
        if files.exists(target + ".saved") is yes then
            files.delete(target + ".saved")
        end
    end
end

test "app-yq: inferred XML scalar failures surface through yq_run_text"
    import yq_cli
    set scalar_xml to yq_cli.yq_run_text(".root.name", "<root><name>Alice</name></root>", "xml", nothing)
    expect scalar_xml.ok to be no
    expect scalar_xml.errors is not [] to be yes
    expect text.contains(scalar_xml.message, "XML output requires a record") to be yes
    set empty_xml to yq_cli.yq_run_text("empty", "<root><name>Alice</name></root>", "xml", nothing)
    expect empty_xml.ok to be yes
    expect empty_xml.output to be ""
    set explicit_yaml to yq_cli.yq_run_text(".root.name", "<root><name>Alice</name></root>", "xml", {output_format: "yaml"})
    expect explicit_yaml.ok to be yes
    expect text.contains(explicit_yaml.output, "Alice") to be yes
end

test "app-yq: --inplace rejects --null-input before touching files"
    import yq_cli
    import files
    import uuid
    set path to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_inplace_null.yaml"
    try
        files.write(path, "a: 1\n")
        set result to yq_cli.yc_run_command(["-i", "-n", ".a = 9", path], "")
        expect result.ok to be no
        expect result.status to be 2
        expect result.exit_status to be 2
        expect text.contains(result.message, "null-input") to be yes
        expect files.read(path) to be "a: 1\n"
        set alias_result to yq_cli.yc_run_command(["--inplace", "--null-input", ".a = 9", path], "")
        expect alias_result.ok to be no
        expect alias_result.status to be 2
        expect files.read(path) to be "a: 1\n"
    finally
        if files.exists(path) is yes then
            files.delete(path)
        end
    end
end

test "app-yq: non-regular stream ingestion stays bounded and rejects invalid limits"
    import yq_cli
    import jq_core
    import files
    set h0 to files.open_lines("/dev/null")
    set null_stream to jq_core.jq_read_stream_exact_limits(h0, 5, 5)
    files.close(h0)
    expect null_stream.ok to be yes
    expect null_stream.text to be ""
    set h1 to files.open_lines("/dev/null")
    set null_yq to yq_cli.yc_read_stream_limits(h1, 5, 5)
    files.close(h1)
    expect null_yq.ok to be yes
    expect null_yq.text to be ""
    set h2 to files.open_lines("tests/fixtures/symlink_target.yaml")
    set sym_exact to jq_core.jq_read_stream_exact_limits(h2, 1000, 1000)
    files.close(h2)
    expect sym_exact.ok to be yes
    expect text.contains(sym_exact.text, "x: 1") to be yes
    set h3 to files.open_lines("tests/fixtures/symlink_target.yaml")
    set sym_limits to jq_core.jq_read_stream_exact_limits(h3, 1000, 4)
    files.close(h3)
    expect sym_limits.ok to be no
    expect text.contains(sym_limits.message, "bytes") to be yes
    set h4 to files.open_lines("/dev/null")
    set bad_limit to jq_core.jq_read_stream_exact_limits(h4, -1, 5)
    files.close(h4)
    expect bad_limit.ok to be no
    expect text.contains(bad_limit.message, "invalid stream limit") to be yes
end

test "app-yq: XML enforces document-wide attribute and entity budgets"
    import yq_xml
    set attr_parts to ["<r>"]
    set e to 0
    while e < 17
        set child_parts to ["<c" + to_text(e)]
        set a to 0
        while a < 1000
            set child_parts to push(child_parts, " a" + to_text(a) + "=\"v\"")
            set a to a + 1
        end
        set child_parts to push(child_parts, "/>")
        set attr_parts to push(attr_parts, text.join(child_parts, ""))
        set e to e + 1
    end
    set attr_parts to push(attr_parts, "</r>")
    set dense_attrs to yq_xml.xx_parse_documents(text.join(attr_parts, ""))
    expect dense_attrs.ok to be no
    expect text.contains(dense_attrs.errors[0].message, "attributes") to be yes
    set amp_chunk to "&"
    set bi to 0
    while bi < 18
        set amp_chunk to amp_chunk + amp_chunk
        set bi to bi + 1
    end
    expect length(amp_chunk) to be 262144
    set dense_amp to yq_xml.xx_decode_entities(amp_chunk, 0, nothing)
    expect dense_amp.ok to be no
    expect text.contains(dense_amp.message, "entities") to be yes
    set entity_attr to yq_xml.xx_repeat("&amp;", 60000)
    set two_attr_xml to "<r a=\"" + entity_attr + "\" b=\"" + entity_attr + "\"/>"
    set over_entities to yq_xml.xx_parse_documents(two_attr_xml)
    expect over_entities.ok to be no
    expect text.contains(over_entities.errors[0].message, "entities") to be yes
end

test "app-yq: whole-input UTF-8 validation is chunked across CLI and engine paths"
    import jq_core
    import yq_cli
    import yq_engine
    import yq_yaml
    set unit to "a"
    set ui to 0
    while ui < 24
        set unit to unit + unit
        set ui to ui + 1
    end
    expect length(unit) to be 16777216
    set body to text.slice(unit, 0, 16777212)
    set huge_yaml to "a: " + body + "\n"
    expect length(huge_yaml) to be 16777216
    expect jq_core.jq_utf8_error(huge_yaml, "input") to be ""
    expect jq_core.jq_text_bytes(huge_yaml) to be 16777216
    expect jq_core.jq_utf8_byte_length(huge_yaml) to be 16777216
    expect yq_cli.yc_input_limit_message(huge_yaml, "huge.yaml", nothing) to be ""
    set parsed to yq_engine.ye_parse_text(huge_yaml, "yaml", "huge.yaml")
    expect parsed.ok to be yes
    expect parsed.format to be "yaml"
    expect length(parsed.docs[0].a) to be 16777212
    set multibyte to yq_engine.ye_repeat("\u00e9", 20000)
    expect jq_core.jq_text_bytes(multibyte) to be 40000
    expect jq_core.jq_utf8_error(multibyte, "input") to be ""
    expect jq_core.jq_utf8_byte_length(multibyte) to be 40000
end

test "app-yq: assignment rejects index boundaries and non-container targets"
    import yq_engine
    set doc to {a: [1, 2], s: "text", n: 5}
    set too_big to yq_engine.ye_eval_expression(".a[10001] = 1", doc)
    expect too_big.ok to be no
    expect text.contains(too_big.message, "index") to be yes
    set too_negative to yq_engine.ye_eval_expression(".a[-10000] = 1", doc)
    expect too_negative.ok to be no
    expect text.contains(too_negative.message, "negative") to be yes
    set near_negative to yq_engine.ye_eval_expression(".a[-3] = 1", doc)
    expect near_negative.ok to be no
    set append_ok to yq_engine.ye_eval_expression(".a[2] = 9", doc)
    expect append_ok.ok to be yes
    expect append_ok.values[0].a to be [1, 2, 9]
    set root_scalar to yq_engine.ye_eval_expression(".x = 1", "hello")
    expect root_scalar.ok to be no
    expect text.contains(root_scalar.message, "cannot assign") to be yes
    set record_scalar to yq_engine.ye_eval_expression(".s.x = 1", doc)
    expect record_scalar.ok to be no
    expect text.contains(record_scalar.message, "cannot assign") to be yes
    set list_scalar to yq_engine.ye_eval_expression(".s[0] = 1", doc)
    expect list_scalar.ok to be no
    expect text.contains(list_scalar.message, "cannot index") to be yes
    set scalar_to_list to yq_engine.ye_eval_expression(".s[0] = 1", {s: 5})
    expect scalar_to_list.ok to be no
    set create_ok to yq_engine.ye_eval_expression(".missing.deep = 4", doc)
    expect create_ok.ok to be yes
    expect create_ok.values[0].missing.deep to be 4
end

test "app-yq: atomic rewrites rotate inodes and report filesystem race and durability limits"
    import yq_cli
    import jq_core
    import files
    import uuid
    set target to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_durable_target.yaml"
    set moved to target + ".moved"
    set replacement to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_durable_replacement.yaml"
    try
        files.write(target, "a: 1\n")
        set old_pin to jq_core.jq_pinned_open(target)
        expect old_pin.ok to be yes
        set opts to yq_cli.yc_default_options()
        set written to yq_cli.yc_write_inplace(target, "a: 1\n", "a: 2\n", opts)
        expect written.ok to be yes
        expect files.read(target) to be "a: 2\n"
        // Atomic temp-file rename publishes a new inode; the pinned old
        // descriptor still reads the prior content and never aliases the target.
        expect jq_core.jq_path_same_file(old_pin.fd_path, target) to be no
        jq_core.jq_pinned_close(old_pin)
        set stale to yq_cli.yc_write_inplace(target, "a: 1\n", "a: 3\n", opts)
        expect stale.ok to be no
        expect text.contains(stale.message, "content changed") to be yes
        expect files.read(target) to be "a: 2\n"
        // A symlink leaf is rejected rather than followed or deleted.
        set symlink_path to "tests/fixtures/symlink_target.yaml"
        set symlink_delete to yq_cli.yc_anchored_delete(symlink_path)
        expect symlink_delete to be no
        expect files.exists(symlink_path) to be yes
        expect text.contains(files.read(symlink_path), "a: 1") to be yes
        // Swapping a replacement into a pinned path before deletion leaves the
        // replacement untouched and preserves the moved original.
        set pin2 to jq_core.jq_pinned_open(target)
        expect pin2.ok to be yes
        files.rename(target, moved)
        files.write(replacement, "a: 99\n")
        files.rename(replacement, target)
        set swapped_delete to yq_cli.yc_anchored_delete_pinned(target, pin2)
        expect swapped_delete to be no
        expect files.read(target) to be "a: 99\n"
        expect files.read(moved) to be "a: 2\n"
        jq_core.jq_pinned_close(pin2)
        set status to yq_cli.yc_write_safety_status()
        expect status.durable_to_power_loss to be no
        expect status.fsync_available to be no
        expect status.residual_toctou_window to be yes
        expect text.contains(text.join(status.core_blockers, ","), "fsync") to be yes
        files.delete(target)
        files.delete(moved)
    finally
        if files.exists(target) is yes then
            files.delete(target)
        end
        if files.exists(moved) is yes then
            files.delete(moved)
        end
        if files.exists(replacement) is yes then
            files.delete(replacement)
        end
    end
end

test "app-yq: temp leaf mutation and replacement are rejected before commit"
    import yq_cli
    import jq_core
    import files
    import uuid
    set run_id to text.replace(uuid.generate(), "-", "")
    set target to "tests/fixtures/tmp/app_yq_" + run_id + "_templeaf_target.yaml"
    set temp to "tests/fixtures/tmp/app_yq_" + run_id + "_templeaf_staged.yaml"
    set moved to temp + ".moved"
    set replacement to "tests/fixtures/tmp/app_yq_" + run_id + "_templeaf_replacement.yaml"
    set pin to nothing
    try
        files.write(target, "a: 1\n")
        files.write(temp, "a: 2\n")
        set pin to jq_core.jq_pinned_open(temp)
        expect pin.ok to be yes
        set verified to yq_cli.yc_commit_verify_temp(temp, pin, "a: 2\n")
        expect verified.ok to be yes
        // Same-inode mutation after staging is detected by full readback
        // (same size so this exercises the content comparison, not size).
        files.write(temp, "a: 3\n")
        set mutated to yq_cli.yc_commit_verify_temp(temp, pin, "a: 2\n")
        expect mutated.ok to be no
        expect text.contains(mutated.message, "content changed") to be yes
        files.write(temp, "a: 2\n")
        set restored_verify to yq_cli.yc_commit_verify_temp(temp, pin, "a: 2\n")
        expect restored_verify.ok to be yes
        // Replacing the leaf with another regular file (even identical bytes)
        // is rejected because it is no longer the pinned staging inode.
        files.rename(temp, moved)
        files.write(replacement, "a: 2\n")
        files.rename(replacement, temp)
        set swapped to yq_cli.yc_commit_verify_temp(temp, pin, "a: 2\n")
        expect swapped.ok to be no
        expect text.contains(swapped.message, "changed identity") to be yes
        expect files.read(target) to be "a: 1\n"
        jq_core.jq_pinned_close(pin)
        set pin to nothing
        // A symlink leaf that resolves to the pinned inode still fails the
        // regular/non-symlink lstat gate even though same_file would be true.
        set sym_pin to jq_core.jq_pinned_open("tests/fixtures/merge_a.yaml")
        expect sym_pin.ok to be yes
        set sym_result to yq_cli.yc_commit_verify_temp("tests/fixtures/symlink_target.yaml", sym_pin, files.read("tests/fixtures/merge_a.yaml"))
        expect sym_result.ok to be no
        expect text.contains(sym_result.message, "symlink") to be yes
        jq_core.jq_pinned_close(sym_pin)
    finally
        if is_record(pin) then
            jq_core.jq_pinned_close(pin)
        end
        if files.exists(temp) is yes then
            files.delete(temp)
        end
        if files.exists(moved) is yes then
            files.delete(moved)
        end
        if files.exists(replacement) is yes then
            files.delete(replacement)
        end
        if files.exists(target) is yes then
            files.delete(target)
        end
    end
end

test "app-yq: duplicate and aliased in-place targets abort before mutation"
    import yq_cli
    import files
    import uuid
    set run_id to text.replace(uuid.generate(), "-", "")
    set target to "tests/fixtures/tmp/app_yq_" + run_id + "_duplicate_target.yaml"
    set alias_path to "tests/fixtures/tmp/./app_yq_" + run_id + "_duplicate_target.yaml"
    try
        files.write(target, "a: 1\n")
        set repeated to yq_cli.yc_run_command(["-i", ".a = 9", target, target], "")
        expect repeated.ok to be no
        expect text.contains(repeated.message, "duplicate") to be yes
        expect files.read(target) to be "a: 1\n"
        set aliased to yq_cli.yc_run_command(["-i", ".a = 9", target, alias_path], "")
        expect aliased.ok to be no
        expect text.contains(aliased.message, "duplicate") to be yes
        expect files.read(target) to be "a: 1\n"
    finally
        if files.exists(target) is yes then
            files.delete(target)
        end
    end
end

test "app-yq: stream readers pin handles against swaps and preserve lone CR"
    import yq_cli
    import jq_cli
    import files
    import uuid
    set run_id to text.replace(uuid.generate(), "-", "")
    set path to "tests/fixtures/tmp/app_yq_" + run_id + "_stream_pin.txt"
    set moved to path + ".moved"
    set samples to ["abc", "abc\n", "a\r\nb\r\n", "a\rb\r", "a: |+\n  block\n\n"]
    try
        for each sample in samples
            files.write(path, sample)
            set h1 to files.open_lines(path)
            set yq_read to yq_cli.yc_read_stream_limits(h1, 1000, 1000)
            files.close(h1)
            expect yq_read.ok to be yes
            expect yq_read.text is sample to be yes
            set h2 to files.open_lines(path)
            set jq_read to jq_cli.cli_read_stream_limits(h2, 1000, 1000)
            files.close(h2)
            expect jq_read.ok to be yes
            expect jq_read.text is sample to be yes
        end
        // A path swap after handle open must not redirect the read.
        files.write(path, "a: 1\n")
        set h3 to files.open_lines(path)
        files.rename(path, moved)
        files.write(path, "a: 2\n")
        set yq_swapped to yq_cli.yc_read_stream_limits(h3, 100, 100)
        files.close(h3)
        expect yq_swapped.ok to be no
        expect text.contains(yq_swapped.message, "descriptor") to be yes
        set h4 to files.open_lines(path)
        set jq_swapped to jq_cli.cli_read_stream_limits(h4, 100, 100)
        files.close(h4)
        expect jq_swapped.ok to be yes
        expect jq_swapped.text to be "a: 2\n"
        files.delete(path)
        files.delete(moved)
    finally
        if files.exists(path) is yes then
            files.delete(path)
        end
        if files.exists(moved) is yes then
            files.delete(moved)
        end
    end
end

test "app-yq: XML attribute names, per-element counts and total attribute budgets"
    import yq_xml
    import yq_yaml
    import collections
    set ctx to yq_xml.xx_new_ctx()
    set pre_ok to yq_xml.xx_output_charge(ctx, 4194304 - 14)
    expect pre_ok to be yes
    set attr_rec to collections.namedtuple(["+@abcd"], ["v"])
    set attr_err to yq_xml.xx_validate_tree("r", attr_rec, 0, ctx)
    expect attr_err is not "" to be yes
    expect text.contains(attr_err, "XML output exceeds") to be yes
    set names to []
    set vals to []
    set i to 0
    while i < 1025
        set names to push(names, "+@a" + to_text(i))
        set vals to push(vals, "v")
        set i to i + 1
    end
    set wide_attr_rec to collections.namedtuple(names, vals)
    set wide_root to yq_yaml.yy_obj_set({}, "root", wide_attr_rec)
    set wide_attrs to yq_xml.xx_stringify_checked(wide_root)
    expect wide_attrs.ok to be no
    expect text.contains(wide_attrs.message, "attributes") to be yes
    set child_names to []
    set child_vals to []
    set c to 0
    while c < 17
        set a_names to []
        set a_vals to []
        set a to 0
        while a < 1000
            set a_names to push(a_names, "+@a" + to_text(a))
            set a_vals to push(a_vals, "v")
            set a to a + 1
        end
        set child_rec to collections.namedtuple(a_names, a_vals)
        set child_names to push(child_names, "c" + to_text(c))
        set child_vals to push(child_vals, child_rec)
        set c to c + 1
    end
    set dense_root_rec to collections.namedtuple(child_names, child_vals)
    set dense_root to yq_yaml.yy_obj_set({}, "root", dense_root_rec)
    set over_total to yq_xml.xx_stringify_checked(dense_root)
    expect over_total.ok to be no
    expect text.contains(over_total.message, "attributes") to be yes
end

test "app-yq: metadata safety status reports ownership and extended-metadata limits"
    import yq_cli
    import jq_core
    import files
    import path
    import uuid
    set status to yq_cli.yc_write_safety_status()
    expect status.ok to be yes
    expect status.mode_seeded_by_copy to be yes
    expect status.ownership_metadata_available to be no
    expect status.ownership_preserved to be no
    expect status.acl_preservation_available to be no
    expect status.xattr_preservation_available to be no
    expect status.selinux_label_preservation_available to be no
    expect status.metadata_fail_closed_available to be no
    expect length(status.core_blockers) to be 3
    expect length(status.metadata_blockers) to be 3
    set blockers to text.join(status.metadata_blockers, ",")
    expect text.contains(blockers, "uid") to be yes
    expect text.contains(blockers, "ACL") to be yes
    expect text.contains(blockers, "xattr") to be yes
    expect text.contains(blockers, "SELinux") to be yes
    set target to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_meta_status.yaml"
    try
        files.write(target, "a: 1\n")
        set pre to path.lstat(target)
        // Core lstat exposes only kind/size/is_symlink; ownership, mode, ACLs,
        // xattrs and SELinux labels are unavailable for preservation checks.
        expect keys(pre) to be ["kind", "size", "is_symlink"]
        set pre_pin to jq_core.jq_pinned_open(target)
        expect pre_pin.ok to be yes
        set opts to yq_cli.yc_default_options()
        set written to yq_cli.yc_write_inplace(target, "a: 1\n", "a: 2\n", opts)
        expect written.ok to be yes
        expect files.read(target) to be "a: 2\n"
        // Replacement publishes a new inode, confirming the copied mode cannot
        // be used as evidence that ownership or extended metadata survived.
        expect jq_core.jq_path_same_file(pre_pin.fd_path, target) to be no
        jq_core.jq_pinned_close(pre_pin)
        files.delete(target)
    finally
        if files.exists(target) is yes then
            files.delete(target)
        end
    end
end

test "app-yq: YAML quoted scalars decode and encode in chunks with output caps"
    import yq_yaml
    import bytes
    set raw to "a\"b\\c\n\t\r" + bytes.text([8]) + bytes.text([12]) + "é😀"
    set quoted to yq_yaml.yy_quote_text(raw)
    expect text.starts_with(quoted, "\"") to be yes
    expect text.ends_with(quoted, "\"") to be yes
    expect text.contains(quoted, "\\\"") to be yes
    expect text.contains(quoted, "\\\\") to be yes
    expect text.contains(quoted, "\\n") to be yes
    expect text.contains(quoted, "\\t") to be yes
    expect text.contains(quoted, "\\r") to be yes
    expect text.contains(quoted, "\\b") to be yes
    expect text.contains(quoted, "\\f") to be yes
    expect text.contains(quoted, "é😀") to be yes
    set ctrl_quoted to yq_yaml.yy_quote_text(bytes.text([1]) + bytes.text([127]))
    expect text.contains(ctrl_quoted, "\\u0001") to be yes
    expect text.contains(ctrl_quoted, "\\u007f") to be yes
    set quoted_parse to yq_yaml.yy_parse_documents("k: " + yq_yaml.yy_quote_text("a\"b\\c\n\té😀") + "\n")
    expect quoted_parse.ok to be yes
    expect quoted_parse.docs[0].k to be "a\"b\\c\n\té😀"
    set decoded_pair to yq_yaml.yy_decode_double("\"\\u00e9\\uD83D\\uDE00\"", 0)
    expect decoded_pair.ok to be yes
    expect decoded_pair.text to be "é😀"
    set encoded_double to "\"\\u00e9\\uD83D\\uDE00\""
    expect decoded_pair.next to be length(encoded_double)
    set big_plain to yq_yaml.yy_repeat("ab", 20000)
    set big_double to "\"" + big_plain + "\""
    set decoded_big to yq_yaml.yy_decode_double(big_double, 0)
    expect decoded_big.ok to be yes
    expect decoded_big.text to be big_plain
    expect decoded_big.next to be length(big_double)
    set big_single to "'" + big_plain + "'"
    set decoded_single to yq_yaml.yy_decode_single(big_single, 0)
    expect decoded_single.ok to be yes
    expect decoded_single.text to be big_plain
    expect decoded_single.next to be length(big_single)
    set single_escape to yq_yaml.yy_decode_single("'a''b'", 0)
    expect single_escape.ok to be yes
    expect single_escape.text to be "a'b"
    set slash_escape to yq_yaml.yy_decode_double("\"a\\/b\"", 0)
    expect slash_escape.ok to be yes
    expect slash_escape.text to be "a/b"
    set trunc_surrogate to yq_yaml.yy_decode_double("\"\\uD83D\"", 0)
    expect trunc_surrogate.ok to be no
    expect text.contains(trunc_surrogate.message, "surrogate") to be yes
    set quote_wall to yq_yaml.yy_repeat("\"", 2097200)
    set quote_cap to yq_yaml.yy_quote_text_checked(quote_wall)
    expect quote_cap.ok to be no
    expect quote_cap.text to be ""
    expect text.contains(quote_cap.message, "output exceeds") to be yes
    expect yq_yaml.yy_quote_text(quote_wall) to be ""
    set cap_doc to yq_yaml.yy_stringify_checked({k: quote_wall})
    expect cap_doc.ok to be no
    expect text.contains(cap_doc.message, "output exceeds") to be yes
    set ctrl_wall to yq_yaml.yy_repeat(bytes.text([1]), 700000)
    set ctrl_cap to yq_yaml.yy_quote_text_checked(ctrl_wall)
    expect ctrl_cap.ok to be no
    expect text.contains(ctrl_cap.message, "output exceeds") to be yes
end

test "app-yq: malformed UTF-8 bytes are rejected deterministically across YAML paths"
    import yq_yaml
    import jq_core
    import jq_cli
    import yq_cli
    import bytes
    import files
    import uuid
    set malformed_cases to [[195], [128], [149], [244], [240, 159, 146], [245, 128, 128, 128], [192, 128], [237, 160, 128], [224, 159, 191]]
    set malformed_path to "tests/fixtures/tmp/app_yq_" + text.replace(uuid.generate(), "-", "") + "_malformed_utf8.yaml"
    try
        for each raw in malformed_cases
            set step to yq_yaml.yy_utf8_step(raw, 0, length(raw))
            expect step.ok to be no
            set became_text to no
            try
                set bad_text_value to bytes.text(raw)
                set became_text to yes
            catch error
                set became_text to no
            end
            if became_text is yes then
                set bad_quoted to yq_yaml.yy_quote_text_checked(bad_text_value)
                expect bad_quoted.ok to be no
            end
            set byte_parse to jq_core.jq_parse_bytes(raw)
            expect byte_parse.ok to be no
            expect text.contains(byte_parse.message, "UTF-8") to be yes
            set byte_run to jq_cli.cli_run_bytes(".", raw, jq_cli.cli_default_options())
            expect byte_run.ok to be no
            expect text.contains(byte_run.message, "UTF-8") to be yes
            bytes.write(malformed_path, raw)
            set yaml_bad to yq_cli.yc_run_command([".", malformed_path], "")
            expect yaml_bad.ok to be no
            expect text.contains(yaml_bad.message, "UTF-8") to be yes
        end
    finally
        if files.exists(malformed_path) is yes then
            files.delete(malformed_path)
        end
    end
end

test "app-yq: filter parser rejects left-deep AST chains beyond depth budget"
    import jq_filter
    set chains to [["1", " + 1"], ["1", ", 1"], ["true", " and true"], ["false", " or false"], ["null", " // 1"]]
    for each chain in chains
        set chain_parts to [chain[0]]
        set chain_i to 0
        while chain_i < 1000
            set chain_parts to push(chain_parts, chain[1])
            set chain_i to chain_i + 1
        end
        set deep_expr to text.join(chain_parts, "")
        set deep_res to jq_filter.jq_parse_filter(deep_expr)
        expect deep_res.ok to be no
        expect text.contains(deep_res.message, "depth") to be yes
    end
    set small_parts to ["1"]
    set small_i to 0
    while small_i < 100
        set small_parts to push(small_parts, " + 1")
        set small_i to small_i + 1
    end
    set small_res to jq_filter.jq_parse_filter(text.join(small_parts, ""))
    expect small_res.ok to be yes
    // Mixed precedence can exceed the total AST depth budget even while each
    // individual left-assoc loop stays below FILTER_MAX_AST_DEPTH.
    set mixed_parts to ["1"]
    set mixed_i to 0
    while mixed_i < 140
        set mixed_parts to push(mixed_parts, " * 1")
        set mixed_i to mixed_i + 1
    end
    set mixed_i to 0
    while mixed_i < 130
        set mixed_parts to push(mixed_parts, " + 1")
        set mixed_i to mixed_i + 1
    end
    set mixed_res to jq_filter.jq_parse_filter(text.join(mixed_parts, ""))
    expect mixed_res.ok to be no
    expect text.contains(mixed_res.message, "depth") to be yes
end

test "app-yq: path slice endpoints enforce index bounds like direct indexes"
    import yq_engine
    set doc to {a: [0, 1, 2, 3, 4]}
    set direct_big to yq_engine.ye_eval_expression(".a[10001]", doc)
    expect direct_big.ok to be no
    expect text.contains(direct_big.message, "path index exceeds") to be yes
    set bad_slices to [".a[10001:2]", ".a[0:10001]", ".a[-10001:2]", ".a[0:-10001]", ".a[9999999999:]", ".a[:9999999999]"]
    for each bad_expr in bad_slices
        set bad_slice to yq_engine.ye_eval_expression(bad_expr, doc)
        expect bad_slice.ok to be no
        expect text.contains(bad_slice.message, "path index exceeds") to be yes
    end
    set boundary_hi to yq_engine.ye_parse_path(".a[10000:]")
    expect boundary_hi.ok to be yes
    expect boundary_hi.segs[1].start to be 10000
    set boundary_full to yq_engine.ye_eval_expression(".a[:10000]", doc)
    expect boundary_full.ok to be yes
    expect boundary_full.values to be [0, 1, 2, 3, 4]
    set boundary_low to yq_engine.ye_eval_expression(".a[-10000:]", doc)
    expect boundary_low.ok to be yes
    expect boundary_low.values to be [0, 1, 2, 3, 4]
end
