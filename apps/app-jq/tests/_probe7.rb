test "probe collections"
    import jq_core
    set p to json.parse("{\"a b\": 2, \"z\": 3}")
    console.error("json=" + json.stringify(p))
    try
        console.error("field space=" + to_text(collections.field(p, "a b")))
    catch error of Error e
        console.error("field space err=" + e.message)
    end
    console.error("keys=" + to_text(keys(p)))
    console.error("index dyn=" + to_text(p["a b"]))
end
