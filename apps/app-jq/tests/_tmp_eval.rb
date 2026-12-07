test "eval basics"
    import jq_filter
    import jq_eval
    set e1 to jq_eval.evaluate(jq_filter.jq_parse_filter(".a").ast, {a: 1})
    expect e1.ok to be yes
    expect e1.values to be [1]
    set e2 to jq_eval.evaluate(jq_filter.jq_parse_filter(".a.b").ast, {a: {b: 2}})
    expect e2.values to be [2]
    set e3 to jq_eval.evaluate(jq_filter.jq_parse_filter(".missing").ast, {a: 1})
    expect e3.values to be [nothing]
    set e4 to jq_eval.evaluate(jq_filter.jq_parse_filter(".a[1]").ast, {a: [10, 20, 30]})
    expect e4.values to be [20]
    set e5 to jq_eval.evaluate(jq_filter.jq_parse_filter(".[-1]").ast, [10, 20, 30])
    expect e5.values to be [30]
    set e6 to jq_eval.evaluate(jq_filter.jq_parse_filter(".[1:3]").ast, [0, 1, 2, 3])
    expect e6.values to be [[1, 2]]
    set e7 to jq_eval.evaluate(jq_filter.jq_parse_filter(".[]").ast, [1, 2, 3])
    expect e7.values to be [1, 2, 3]
    set e8 to jq_eval.evaluate(jq_filter.jq_parse_filter(".a // 9").ast, {a: nothing})
    expect e8.values to be [9]
    set e9 to jq_eval.evaluate(jq_filter.jq_parse_filter(".a?").ast, 5)
    expect e9.values to be []
end

test "eval constructs and control"
    import jq_filter
    import jq_eval
    set e1 to jq_eval.evaluate(jq_filter.jq_parse_filter(".[] | . + 1").ast, [1, 2, 3])
    expect e1.values to be [2, 3, 4]
    set e2 to jq_eval.evaluate(jq_filter.jq_parse_filter("[.[] | . * 2]").ast, [1, 2, 3])
    expect e2.values to be [[2, 4, 6]]
    set e3 to jq_eval.evaluate(jq_filter.jq_parse_filter("map(.x)").ast, [{x: 1}, {x: 2}])
    expect e3.values to be [[1, 2]]
    set e4 to jq_eval.evaluate(jq_filter.jq_parse_filter("map(select(.x > 1))").ast, [{x: 1}, {x: 2}])
    expect e4.values to be [[{x: 2}]]
    set e5 to jq_eval.evaluate(jq_filter.jq_parse_filter("reduce .[] as $x (0; . + $x)").ast, [1, 2, 3])
    expect e5.values to be [6]
    set e6 to jq_eval.evaluate(jq_filter.jq_parse_filter(".[] as $x | {v: $x}").ast, [1, 2])
    expect e6.values to be [{v: 1}, {v: 2}]
    set e7 to jq_eval.evaluate(jq_filter.jq_parse_filter("if .a > 1 then \"big\" else \"small\" end").ast, {a: 2})
    expect e7.values to be ["big"]
    set e8 to jq_eval.evaluate(jq_filter.jq_parse_filter("try .a catch .").ast, 5)
    expect e8.values to be [contains(e8.values[0], "cannot index")] 
end

test "eval builtins"
    import jq_filter
    import jq_eval
    set e1 to jq_eval.evaluate(jq_filter.jq_parse_filter("length").ast, {a: 1, b: 2})
    expect e1.values to be [2]
    set e2 to jq_eval.evaluate(jq_filter.jq_parse_filter("keys").ast, {b: 1, a: 2})
    expect e2.values to be [["a", "b"]]
    set e3 to jq_eval.evaluate(jq_filter.jq_parse_filter("add").ast, [1, 2, 3])
    expect e3.values to be [6]
    set e4 to jq_eval.evaluate(jq_filter.jq_parse_filter("sort").ast, [3, 1, 2])
    expect e4.values to be [[1, 2, 3]]
    set e5 to jq_eval.evaluate(jq_filter.jq_parse_filter("unique").ast, [3, 1, 2, 1])
    expect e5.values to be [[1, 2, 3]]
    set e6 to jq_eval.evaluate(jq_filter.jq_parse_filter("has(\"a\")").ast, {a: 1})
    expect e6.values to be [yes]
    set e7 to jq_eval.evaluate(jq_filter.jq_parse_filter("split(\",\")").ast, "a,b")
    expect e7.values to be [["a", "b"]]
    set e8 to jq_eval.evaluate(jq_filter.jq_parse_filter("join(\"-\")").ast, ["a", "b"])
    expect e8.values to be ["a-b"]
    set e9 to jq_eval.evaluate(jq_filter.jq_parse_filter("to_entries").ast, {a: 1})
    expect e9.values to be [[{key: "a", value: 1}]]
    set e10 to jq_eval.evaluate(jq_filter.jq_parse_filter("from_entries").ast, [{key: "a", value: 1}])
    expect e10.values to be [{a: 1}]
    set e11 to jq_eval.evaluate(jq_filter.jq_parse_filter("range(1; 4)").ast, nothing)
    expect e11.values to be [1, 2, 3]
    set e12 to jq_eval.evaluate(jq_filter.jq_parse_filter("map_values(. + 1)").ast, {a: 1, b: 2})
    expect e12.values to be [{a: 2, b: 3}]
    set e13 to jq_eval.evaluate(jq_filter.jq_parse_filter("any(. > 2)").ast, [1, 2, 3])
    expect e13.values to be [yes]
    set e14 to jq_eval.evaluate(jq_filter.jq_parse_filter("all(. > 0)").ast, [1, 2, 3])
    expect e14.values to be [yes]
    set e15 to jq_eval.evaluate(jq_filter.jq_parse_filter("sort_by(.x)").ast, [{x: 2}, {x: 1}])
    expect e15.values to be [[{x: 1}, {x: 2}]]
    set e16 to jq_eval.evaluate(jq_filter.jq_parse_filter("flatten").ast, [[1, 2], [3]])
    expect e16.values to be [[1, 2, 3]]
end
