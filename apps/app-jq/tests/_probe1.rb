test "probe one"
    import jq_core
    console.error("start")
    set a to jq_core.jq_parse_json("[1, 2]")
    console.error("a ok=" + to_text(a.ok))
    expect a.ok to be yes
end
