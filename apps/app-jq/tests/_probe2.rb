test "probe stream"
    import jq_core
    console.error("s1")
    set d to jq_core.jq_parse_stream("{\"a\": 1}\n{\"a\": 2}\n")
    console.error("d=" + to_text(d.ok) + " " + to_text(length(d.values)) + " " + to_text(length(d.errors)))
    expect d.ok to be yes
    console.error("s2")
    set e to jq_core.jq_parse_stream("{\"a\": 1}\nbad\n{\"a\": 3}\n")
    console.error("e=" + to_text(d.ok) + " " + to_text(length(e.values)) + " " + to_text(length(e.errors)))
    expect length(e.values) to be 2
end
test "probe ndjson"
    import jq_core
    console.error("n1")
    set f to jq_core.jq_parse_ndjson("1\n2\nbad\n4\n")
    console.error("f=" + to_text(length(f.values)) + " " + to_text(length(f.errors)))
    expect length(f.values) to be 3
end
test "probe deep"
    import jq_core
    console.error("deep1")
    set raw to jq_core.jq_repeat_text("[", 200) + jq_core.jq_repeat_text("]", 200)
    set deep to jq_core.jq_parse_json(raw)
    console.error("deep=" + to_text(deep.ok) + " " + deep.message)
    expect deep.ok to be no
end
