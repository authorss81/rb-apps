test "ws"
    import jq_core
    console.error("ws [=" + to_text(jq_core.jq_is_ws_char("[")))
    console.error("ws 1=" + to_text(jq_core.jq_is_ws_char("1")))
    console.error("ws sp=" + to_text(jq_core.jq_is_ws_char(" ")))
end
