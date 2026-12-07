test "probe scan"
    import jq_core
    set s to jq_core.jq_scan_value("[1]", 0, 1)
    console.error("scan=" + to_text(s))
    set s2 to jq_core.jq_scan_value("[1,2]", 0, 1)
    console.error("scan2=" + to_text(s2))
    set a to jq_core.jq_parse_json_value("[1]", 0)
    console.error("parse=" + to_text(a))
end
