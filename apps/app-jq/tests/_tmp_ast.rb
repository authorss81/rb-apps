test "ast"
    import jq_filter
    import jq_eval
    set p1 to jq_filter.jq_parse_filter("select(.x > 1)")
    console.error("p1=" + to_text(p1))
    set e1 to jq_eval.evaluate(p1.ast, {x: 2})
    console.error("e1=" + to_text(e1))
    set p2 to jq_filter.jq_parse_filter(".x > 1")
    console.error("p2=" + to_text(p2))
    set e2 to jq_eval.evaluate(p2.ast, {x: 2})
    console.error("e2=" + to_text(e2))
    set p3 to jq_filter.jq_parse_filter("map(select(.x > 1))")
    console.error("p3=" + to_text(p3))
    set e3 to jq_eval.evaluate(p3.ast, [{x: 1}, {x: 2}])
    console.error("e3=" + to_text(e3))
end
