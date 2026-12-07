test "probe stream one"
    import jq_core
    console.error("x1")
    set a to jq_core.jq_parse_stream("[1]")
    console.error("x2 " + to_text(a.ok) + " v=" + to_text(length(a.values)) + " e=" + to_text(a.errors))
    expect a.ok to be yes
end
