test "probe arr via api"
    import jq_core
    set a to jq_core.jq_parse_json("[1]")
    console.error("json=" + to_text(a))
    set b to jq_core.jq_parse_json_value("[1]", 0)
    console.error("val=" + to_text(b))
    set c to jq_core.jq_parse_json("[1,2]")
    console.error("json2=" + to_text(c))
end
