test "probe lex parse"
    import jq_filter
    set l to jq_filter.jq_lex(".foo | map(.bar) | select(.x > 2)")
    console.error("lex ok=" + to_text(l.ok) + " n=" + to_text(length(l.tokens)) + " msg=" + l.message)
    set p to jq_filter.jq_parse_filter(".foo | map(.bar) | select(.x > 2)")
    console.error("parse ok=" + to_text(p.ok) + " msg=" + p.message + " ast=" + to_text(p.ast))
    set p2 to jq_filter.jq_parse_filter(".[] as $x | {a: $x, b: (.x // 0)}")
    console.error("parse2 ok=" + to_text(p2.ok) + " msg=" + p2.message + " ast=" + to_text(p2.ast))
    set p3 to jq_filter.jq_parse_filter("reduce .[] as $x (0; . + $x)")
    console.error("parse3 ok=" + to_text(p3.ok) + " msg=" + p3.message + " ast=" + to_text(p3.ast))
    set p4 to jq_filter.jq_parse_filter("if .a then 1 elif .b then 2 else 3 end")
    console.error("parse4 ok=" + to_text(p4.ok) + " msg=" + p4.message + " ast=" + to_text(p4.ast))
end
