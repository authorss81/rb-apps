test "probe obj"
    import jq_core
    set a to jq_core.jq_parse_json("{\"a\":1}")
    console.error("obj=" + to_text(a))
end
