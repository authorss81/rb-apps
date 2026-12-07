test "probe json"
    import jq_core
    set a to jq_core.jq_parse_json("[1, 2]")
    expect a.ok to be yes
    expect a.value to be [1, 2]
    set b to jq_core.jq_parse_json("[1,2,]")
    expect b.ok to be no
    expect text.contains(b.message, "trailing comma") to be yes
    expect text.contains(b.message, "byte") to be yes
    set c to jq_core.jq_parse_json("{\"a\": 1}\n{\"a\": 2}")
    expect c.ok to be no
    set d to jq_core.jq_parse_stream("{\"a\": 1}\n{\"a\": 2}\n")
    expect d.ok to be yes
    expect length(d.values) to be 2
    expect length(d.errors) to be 0
    set e to jq_core.jq_parse_stream("{\"a\": 1}\nbad\n{\"a\": 3}\n")
    expect length(e.values) to be 2
    expect length(e.errors) to be 1
    expect e.values[1].a to be 3
    set f to jq_core.jq_parse_ndjson("1\n2\nbad\n4\n")
    expect length(f.values) to be 3
    expect length(f.errors) to be 1
    set g to jq_core.jq_parse_bytes([255, 254, 65])
    expect g.ok to be no
    expect text.contains(g.message, "UTF-8") to be yes
    set h to jq_core.jq_parse_bytes([104, 105])
    expect h.ok to be yes
    expect h.text to be "hi"
    set deep to jq_core.jq_parse_json(jq_core.jq_repeat_text("[", 200) + jq_core.jq_repeat_text("]", 200))
    expect deep.ok to be no
    expect text.contains(deep.message, "depth") to be yes
end
