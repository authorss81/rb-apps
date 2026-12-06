test "streaming content-length body assembles text across chunks"
    import ExpressBody
    set request to {
        method: "POST",
        path: "/upload",
        headers: [
            {name: "Content-Type", value: "text/plain; charset=utf-8"},
            {name: "Content-Length", value: "11"}
        ],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: []
    }
    set state to ExpressBody.begin_body(ExpressBody.new_body_parser("auto", {}), request)
    expect state.framing to be "length"
    expect state.mode to be "text"
    expect state.remaining to be 11
    set first to ExpressBody.feed_body(state, "hello ")
    expect first.complete to be no
    expect first.need_more to be yes
    expect first.state.remaining to be 5
    set second to ExpressBody.feed_body(first.state, "world and more")
    expect second.complete to be yes
    expect second.state.body to be "hello world"
    expect second.state.leftover to be " and more"
    set finished to ExpressBody.finish_body(second.state)
    expect finished.done to be yes
    expect finished.value to be "hello world"
end

test "parse_body parses json split across chunks and records raw body"
    import ExpressBody
    set request to {
        method: "POST",
        path: "/echo",
        headers: [{name: "content-type", value: "application/json; charset=UTF-8"}],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: []
    }
    set result to ExpressBody.parse_body(request, ["{\"name\":", "\"redblue\",\"tags\":[\"a\",\"b\"]}"], ExpressBody.new_body_parser("auto", {}))
    expect result.ok to be yes
    expect result.complete to be yes
    expect result.value.name to be "redblue"
    expect result.value.tags[1] to be "b"
    expect result.request.body_mode to be "json"
    expect result.request.raw_body to be "{\"name\":\"redblue\",\"tags\":[\"a\",\"b\"]}"
    expect result.consumed to be length(result.request.raw_body)
end

test "chunked parser is incremental and exposes trailers plus leftover"
    import ExpressBody
    set request to {
        method: "POST",
        path: "/chunked",
        headers: [
            {name: "Content-Type", value: "text/plain"},
            {name: "Transfer-Encoding", value: "chunked"}
        ],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: []
    }
    set state to ExpressBody.begin_body(ExpressBody.new_body_parser("auto", {}), request)
    expect state.framing to be "chunked"
    set chunks to ["4\r\nWi", "ki\r\n5\r\nped", "ia\r\n0\r\nX-Trace: abc\r\n", "\r\nEXTRA"]
    for each chunk in chunks
        set fed to ExpressBody.feed_body(state, chunk)
        set state to fed.state
    end
    expect state.done to be yes
    expect state.body to be "Wikipedia"
    expect state.leftover to be "EXTRA"
    expect length(state.trailers) to be 1
    expect state.trailers[0].name to be "X-Trace"
    expect state.trailers[0].value to be "abc"
    set finished to ExpressBody.finish_body(state)
    expect finished.value to be "Wikipedia"
end

test "body parser rejects malformed framing limits and charsets"
    import ExpressBody
    set parser to ExpressBody.new_body_parser("auto", {limit: 4})
    set too_long to {method: "POST", headers: [{name: "content-length", value: "9"}], body: nothing, raw_body: ""}
    set too_long_state to ExpressBody.begin_body(parser, too_long)
    expect too_long_state.error.status to be 413
    expect too_long_state.error.code to be "payload_too_large"

    set bad_length to {method: "POST", headers: [{name: "content-length", value: "abc"}], body: nothing, raw_body: ""}
    expect ExpressBody.begin_body(parser, bad_length).error.code to be "invalid_content_length"

    set negative_length to {method: "POST", headers: [{name: "content-length", value: "-1"}], body: nothing, raw_body: ""}
    expect ExpressBody.begin_body(parser, negative_length).error.code to be "invalid_content_length"

    set bad_transfer to {method: "POST", headers: [{name: "transfer-encoding", value: "gzip"}], body: nothing, raw_body: ""}
    expect ExpressBody.begin_body(parser, bad_transfer).error.code to be "unsupported_transfer_encoding"

    set bad_charset to {method: "POST", headers: [{name: "content-type", value: "text/plain; charset=iso-8859-1"}], body: nothing, raw_body: ""}
    expect ExpressBody.begin_body(parser, bad_charset).error.status to be 415

    set chunked to {method: "POST", headers: [{name: "transfer-encoding", value: "chunked"}], body: nothing, raw_body: ""}
    set size_state to ExpressBody.begin_body(parser, chunked)
    set bad_size to ExpressBody.feed_body(size_state, "zz\r\n")
    expect bad_size.state.error.code to be "invalid_chunk_size"

    set term_state to ExpressBody.begin_body(parser, chunked)
    set bad_term to ExpressBody.feed_body(term_state, "4\r\nWikiX")
    expect bad_term.state.error.code to be "invalid_chunk_terminator"

    set growing to ExpressBody.begin_body(ExpressBody.new_body_parser("auto", {limit: 5}), chunked)
    set grown to ExpressBody.feed_body(growing, "6\r\nabcdef\r\n0\r\n\r\n")
    expect grown.state.error.code to be "payload_too_large"
end

test "json body validation handles strict mode empty bodies and type filters"
    import ExpressBody
    set bad_json to ExpressBody.parse_body({method: "POST", headers: [{name: "content-type", value: "application/json"}], body: nothing, raw_body: ""}, ["{bad"], ExpressBody.new_body_parser("auto", {}))
    expect bad_json.ok to be no
    expect bad_json.error.status to be 400
    expect bad_json.error.code to be "invalid_json"

    set primitive to ExpressBody.parse_body({method: "POST", headers: [{name: "content-type", value: "application/json"}], body: nothing, raw_body: ""}, ["42"], ExpressBody.new_body_parser("auto", {}))
    expect primitive.ok to be no
    expect primitive.error.code to be "invalid_json"

    set lenient to ExpressBody.parse_body({method: "POST", headers: [{name: "content-type", value: "application/json"}], body: nothing, raw_body: ""}, ["42"], ExpressBody.new_body_parser("auto", {strict: no}))
    expect lenient.ok to be yes
    expect lenient.value to be 42

    set empty to ExpressBody.parse_body({method: "POST", headers: [{name: "content-type", value: "application/json"}], body: nothing, raw_body: ""}, [], ExpressBody.new_body_parser("auto", {}))
    expect empty.ok to be yes
    expect is_record(empty.value) to be yes
    expect json.stringify(empty.value) to be "{}"

    set filtered to ExpressBody.parse_body({method: "POST", headers: [{name: "content-type", value: "application/json"}], body: nothing, raw_body: ""}, ["{}"], ExpressBody.new_body_parser("urlencoded", {}))
    expect filtered.ok to be yes
    expect filtered.request.body_mode to be "skip"
    expect filtered.value to be "{}"
end

test "urlencoded parser supports nested bracket paths and arrays"
    import ExpressBody
    set parser to ExpressBody.new_body_parser("auto", {extended: yes})
    set request to {method: "POST", headers: [{name: "content-type", value: "application/x-www-form-urlencoded"}], body: nothing, raw_body: ""}
    set result to ExpressBody.parse_body(request, ["user[name]=ada&user[roles][0]=admin&user[roles][1]=author&active=yes"], parser)
    expect result.ok to be yes
    expect result.value.user.name to be "ada"
    expect result.value.user.roles[0] to be "admin"
    expect result.value.user.roles[1] to be "author"
    expect result.value.active to be "yes"

    set flat to ExpressBody.parse_body(request, ["a=1&b=two"], ExpressBody.new_body_parser("auto", {}))
    expect flat.ok to be yes
    expect flat.value.a to be "1"
    expect flat.value.b to be "two"
end

test "body middleware parses the request then calls next"
    import ExpressBody
    set called to no
    set seen to nothing
    set next to to(bm_signal)
        set called to yes
        if is_record(bm_signal) then
            set seen to bm_signal.request
        end
        give back nothing
    end
    set middleware to ExpressBody.middleware("json", {limit: 128})
    set request to {method: "POST", headers: [{name: "content-type", value: "application/json"}], body: nothing, raw_body: "", body_chunks: ["{\"ok\":true}"]}
    set result to middleware(request, nothing, next)
    expect called to be yes
    expect is_record(seen) to be yes
    expect seen.body.ok to be yes
    expect seen.body_mode to be "json"
    expect result is nothing to be yes
    set failing to ExpressBody.middleware("json", {})
    set bad_request to {method: "POST", headers: [{name: "content-type", value: "application/json"}], body: nothing, raw_body: "", body_chunks: ["{bad"]}
    set failed to failing(bad_request, nothing, next)
    expect failed.ok to be no
    expect failed.error.code to be "invalid_json"
end

test "body and cors middleware enrich the request for downstream routes"
    import RbExpress
    import ExpressBody
    import ExpressCors
    import ExpressHttp
    set inspect_handler to to(ir_request, ir_params)
        give back ExpressHttp.json_response(200, {
            body: ir_request.body,
            mode: ir_request.body_mode,
            cors: ir_request.cors_allowed
        }, [])
    end
    set app to RbExpress.new_app({})
    set app to RbExpress.use(app, ExpressBody.middleware("auto", {limit: 1024}))
    set app to RbExpress.use(app, ExpressCors.middleware({origin: "*"}))
    set app to RbExpress.post(app, "/inspect", inspect_handler)
    set response to RbExpress.run_app(app, {
        method: "POST",
        path: "/inspect",
        headers: [
            {name: "Content-Type", value: "application/json"},
            {name: "Origin", value: "https://app.example"}
        ],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: ["{\"n\":", "1}"]
    })
    expect response.status to be 200
    set parsed to json.parse(response.body)
    expect parsed.body.n to be 1
    expect parsed.mode to be "json"
    expect parsed.cors to be yes
end

test "cors defaults and ordinary request headers"
    import ExpressCors
    import ExpressHttp
    set options to ExpressCors.normalize({})
    expect options.origin to be "*"
    expect options.credentials to be no
    expect options.options_success_status to be 204
    expect contains(options.methods, "GET") to be yes

    set request to {method: "GET", path: "/", headers: [{name: "Origin", value: "https://app.example"}]}
    set result to ExpressCors.handle(options, request)
    expect result.ok to be yes
    expect result.preflight to be no
    expect result.allowed to be yes
    expect ExpressHttp.header_get(result.headers, "access-control-allow-origin") to be "*"

    set with_credentials to ExpressCors.normalize({origin: "*", credentials: yes, exposed_headers: "X-Total, X-Page"})
    set cred_result to ExpressCors.handle(with_credentials, request)
    expect ExpressHttp.header_get(cred_result.headers, "access-control-allow-origin") to be "https://app.example"
    expect ExpressHttp.header_get(cred_result.headers, "access-control-allow-credentials") to be "true"
    expect ExpressHttp.header_get(cred_result.headers, "access-control-expose-headers") to be "X-Total, X-Page"
    expect ExpressHttp.header_get(cred_result.headers, "vary") to be "Origin"
end

test "cors origin lists and enforcement return structured errors"
    import ExpressCors
    import ExpressHttp
    set options to ExpressCors.normalize({origin: ["https://good.example"], credentials: yes, enforce: yes})
    set good to ExpressCors.handle(options, {method: "GET", path: "/", headers: [{name: "Origin", value: "https://good.example"}]})
    expect good.allowed to be yes
    expect ExpressHttp.header_get(good.headers, "access-control-allow-origin") to be "https://good.example"

    set bad to ExpressCors.handle(options, {method: "GET", path: "/", headers: [{name: "Origin", value: "https://bad.example"}]})
    expect bad.ok to be no
    expect bad.error.status to be 403
    expect bad.error.code to be "cors_origin_not_allowed"

    set lenient to ExpressCors.normalize({origin: ["https://good.example"]})
    set lenient_bad to ExpressCors.handle(lenient, {method: "GET", path: "/", headers: [{name: "Origin", value: "https://bad.example"}]})
    expect lenient_bad.ok to be yes
    expect lenient_bad.allowed to be no
    expect ExpressHttp.header_get(lenient_bad.headers, "access-control-allow-origin") is nothing to be yes
end

test "cors preflight emits allow methods headers max age and vary"
    import ExpressCors
    import ExpressHttp
    set options to ExpressCors.normalize({
        origin: "*",
        methods: "GET,POST",
        allowed_headers: "content-type,x-token",
        max_age: 600,
        options_success_status: 200,
        enforce: yes
    })
    set request to {
        method: "OPTIONS",
        path: "/items",
        headers: [
            {name: "Origin", value: "https://app.example"},
            {name: "Access-Control-Request-Method", value: "POST"},
            {name: "Access-Control-Request-Headers", value: "content-type"}
        ]
    }
    set result to ExpressCors.handle(options, request)
    expect result.preflight to be yes
    expect result.response.status to be 200
    expect result.response.body to be ""
    expect ExpressHttp.header_get(result.response.headers, "content-length") to be "0"
    expect ExpressHttp.header_get(result.response.headers, "access-control-allow-origin") to be "*"
    expect ExpressHttp.header_get(result.response.headers, "access-control-allow-methods") to be "GET,POST"
    expect ExpressHttp.header_get(result.response.headers, "access-control-allow-headers") to be "content-type,x-token"
    expect ExpressHttp.header_get(result.response.headers, "access-control-max-age") to be "600"
    expect length(ExpressHttp.header_get_all(result.response.headers, "vary")) to be 2

    set bad_method to ExpressCors.handle(options, {
        method: "OPTIONS",
        path: "/items",
        headers: [
            {name: "Origin", value: "https://app.example"},
            {name: "Access-Control-Request-Method", value: "DELETE"}
        ]
    })
    expect bad_method.error.code to be "cors_method_not_allowed"

    set bad_header to ExpressCors.handle(options, {
        method: "OPTIONS",
        path: "/items",
        headers: [
            {name: "Origin", value: "https://app.example"},
            {name: "Access-Control-Request-Method", value: "POST"},
            {name: "Access-Control-Request-Headers", value: "x-bad"}
        ]
    })
    expect bad_header.error.code to be "cors_header_not_allowed"

    set echo_headers to ExpressCors.normalize({origin: "*", methods: "POST"})
    set echoed to ExpressCors.handle(echo_headers, {
        method: "OPTIONS",
        path: "/items",
        headers: [
            {name: "Origin", value: "https://app.example"},
            {name: "Access-Control-Request-Method", value: "POST"},
            {name: "Access-Control-Request-Headers", value: "x-custom"}
        ]
    })
    expect ExpressHttp.header_get(echoed.response.headers, "access-control-allow-headers") to be "x-custom"
end

test "cors apply and middleware integrate with responses"
    import ExpressCors
    import ExpressHttp
    set options to ExpressCors.normalize({origin: "*"})
    set response to ExpressHttp.make_response(201, ExpressHttp.header_add([], "X-Id", "7"), "created")
    set applied to ExpressCors.apply(options, {method: "GET", path: "/", headers: [{name: "Origin", value: "https://app.example"}]}, response)
    expect applied.status to be 201
    expect applied.body to be "created"
    expect ExpressHttp.header_get(applied.headers, "x-id") to be "7"
    expect ExpressHttp.header_get(applied.headers, "access-control-allow-origin") to be "*"

    set preflight to ExpressCors.apply(options, {
        method: "OPTIONS",
        path: "/",
        headers: [
            {name: "Origin", value: "https://app.example"},
            {name: "Access-Control-Request-Method", value: "GET"}
        ]
    }, response)
    expect preflight.status to be 204

    set enforced to ExpressCors.normalize({origin: ["https://good.example"], enforce: yes})
    set rejected to ExpressCors.apply(enforced, {method: "GET", path: "/", headers: [{name: "Origin", value: "https://bad.example"}]}, response)
    expect rejected.status to be 403
    expect rejected.error.code to be "cors_origin_not_allowed"

    set called to no
    set seen to nothing
    set next to to(cm_signal)
        set called to yes
        if is_record(cm_signal) then
            set seen to cm_signal.request
        end
        give back nothing
    end
    set middleware to ExpressCors.middleware({origin: "*"})
    set request to {method: "GET", path: "/", headers: [{name: "Origin", value: "https://app.example"}]}
    set result to middleware(request, nothing, next)
    expect called to be yes
    expect is_record(seen) to be yes
    expect seen.cors_allowed to be yes
    expect is_list(seen.cors_headers) to be yes
    expect result is nothing to be yes
end

test "structured errors normalize statuses codes and messages"
    import ExpressErrors
    set not_found to ExpressErrors.http_error(404, nothing, nothing, nothing)
    expect not_found.status to be 404
    expect not_found.status_text to be "Not Found"
    expect not_found.message to be "Not Found"
    expect not_found.code to be "not_found"
    expect not_found.expose to be yes

    set custom to ExpressErrors.http_error(418, "I am a teapot", "teapot", {path: "/x"})
    expect custom.code to be "teapot"
    expect custom.details.path to be "/x"

    expect ExpressErrors.code_for_status(400) to be "bad_request"
    expect ExpressErrors.code_for_status(413) to be "payload_too_large"
    expect ExpressErrors.code_for_status(415) to be "unsupported_media_type"
    expect ExpressErrors.code_for_status(503) to be "service_unavailable"

    set text_error to ExpressErrors.normalize("boom", 500)
    expect text_error.status to be 500
    expect text_error.message to be "boom"
    expect text_error.code to be "internal_error"

    set code_error to ExpressErrors.normalize({statusCode: 422, message: "bad input"}, 500)
    expect code_error.status to be 422
    expect code_error.code to be "unprocessable_entity"

    set partial to ExpressErrors.normalize({status: 409}, 500)
    expect partial.status to be 409
    expect partial.message to be "Conflict"
    expect partial.code to be "conflict"

    set bare to ExpressErrors.normalize({status: 400, message: "bad input"}, 500)
    expect bare.status_text to be "Bad Request"
    expect bare.code to be "bad_request"
    expect bare.expose to be yes

    expect ExpressErrors.from_message("Widget not found").status to be 404
    expect ExpressErrors.from_message("Invalid widget").status to be 400
    expect ExpressErrors.from_message("kaboom").status to be 500
    expect ExpressErrors.is_http_error(not_found) to be yes
    expect ExpressErrors.is_http_error({message: "no status"}) to be no
end

test "error responses include details request ids and helper headers"
    import ExpressErrors
    import ExpressHttp
    set error to ExpressErrors.http_error(422, "Bad record", "invalid_record", {field: "name"})
    set body to ExpressErrors.error_body(error, {headers: [{name: "X-Request-Id", value: "req-123"}]})
    expect body.error.code to be "invalid_record"
    expect body.error.details.field to be "name"
    expect body.error.request_id to be "req-123"

    set response to ExpressErrors.error_response(error, {request_id: "direct-id", headers: []})
    expect response.status to be 422
    expect response.error.code to be "invalid_record"
    expect ExpressHttp.header_get(response.headers, "content-type") to be "application/json; charset=utf-8"
    set parsed to json.parse(response.body)
    expect parsed.error.request_id to be "direct-id"

    set with_headers to ExpressErrors.with_headers(error, [{name: "X-Extra", value: "1"}])
    expect ExpressHttp.header_get(with_headers.headers, "x-extra") to be "1"

    set missing to ExpressErrors.not_found({headers: []})
    expect missing.status to be 404
    set not_allowed to ExpressErrors.method_not_allowed({headers: []}, ["GET", "POST"])
    expect not_allowed.status to be 405
    expect ExpressHttp.header_get(not_allowed.headers, "allow") to be "GET, POST"
    set bad to ExpressErrors.bad_request("bad thing", nothing)
    expect bad.status to be 400
    expect ExpressErrors.payload_too_large(10).status to be 413
    expect ExpressErrors.unsupported_media_type("x/y").status to be 415
    expect ExpressErrors.internal_error("kaboom").status to be 500
    set final to ExpressErrors.final_handler(error, {headers: []}, nothing)
    expect final.status to be 422
end

test "express routes match params wildcards and methods"
    import RbExpress
    import ExpressHttp
    set handler to to(rt_request, rt_params)
        give back ExpressHttp.json_response(200, {ok: yes}, [])
    end
    set app to RbExpress.new_app({})
    set app to RbExpress.get(app, "/users/:id", handler)
    set app to RbExpress.get(app, "/files/*rest", handler)
    set app to RbExpress.post(app, "/users", handler)
    set app to RbExpress.any(app, "/anything", handler)

    set user to RbExpress.match_route(app, "GET", "/users/42")
    expect user.ok to be yes
    expect user.params[0].name to be "id"
    expect user.params[0].value to be "42"

    set wild to RbExpress.match_route(app, "GET", "/files/a/b/c.txt")
    expect wild.ok to be yes
    expect wild.params[0].name to be "rest"
    expect wild.params[0].value to be "a/b/c.txt"

    set head to RbExpress.match_route(app, "HEAD", "/users/42")
    expect head.ok to be yes

    set wrong to RbExpress.match_route(app, "DELETE", "/users/42")
    expect wrong.ok to be no
    expect contains(wrong.allowed, "GET") to be yes

    set anything to RbExpress.match_route(app, "PATCH", "/anything")
    expect anything.ok to be yes
end

test "express runs routes and renders structured 404 and 405 errors"
    import RbExpress
    import ExpressHttp
    set index_handler to to(ih_request, ih_params)
        give back ExpressHttp.json_response(200, {service: "rb-express"}, [])
    end
    set hello_handler to to(hh_request, hh_params)
        give back ExpressHttp.json_response(200, {message: "Hello, " + ExpressHttp.query_value(hh_params, "name") + "!"}, [])
    end
    set app to RbExpress.new_app({})
    set app to RbExpress.get(app, "/", index_handler)
    set app to RbExpress.get(app, "/hello/:name", hello_handler)
    set app to RbExpress.post(app, "/items", index_handler)

    set home to RbExpress.run_app(app, {method: "GET", path: "/", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect home.status to be 200
    expect json.parse(home.body).service to be "rb-express"

    set hello to RbExpress.run_app(app, {method: "GET", path: "/hello/ada", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect hello.status to be 200
    expect json.parse(hello.body).message to be "Hello, ada!"

    set missing to RbExpress.run_app(app, {method: "GET", path: "/nope", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect missing.status to be 404
    expect missing.error.code to be "not_found"
    expect json.parse(missing.body).error.code to be "not_found"

    set wrong_method to RbExpress.run_app(app, {method: "DELETE", path: "/items", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect wrong_method.status to be 405
    expect wrong_method.error.code to be "method_not_allowed"
    expect ExpressHttp.header_get(wrong_method.headers, "allow") to be "POST"

    set thrown to RbExpress.run_app(app, {method: "GET", path: "/boom", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect thrown.status to be 404
end

test "express middleware chains in order and can short-circuit"
    import RbExpress
    import ExpressHttp
    set trace to []
    set trace_a to to(ta_request, ta_response, ta_next)
        set trace to push(trace, "a")
        give back ta_next(nothing)
    end
    set trace_b to to(tb_request, tb_response, tb_next)
        set trace to push(trace, "b")
        give back tb_next(nothing)
    end
    set trace_handler to to(th_request, th_params)
        give back ExpressHttp.json_response(200, {trace: trace}, [])
    end
    set app to RbExpress.new_app({})
    set app to RbExpress.use(app, trace_a)
    set app to RbExpress.use(app, trace_b)
    set app to RbExpress.get(app, "/", trace_handler)
    set response to RbExpress.run_app(app, {method: "GET", path: "/", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    set parsed to json.parse(response.body)
    expect parsed.trace[0] to be "a"
    expect parsed.trace[1] to be "b"

    set short_circuit to to(sc_request, sc_response, sc_next)
        give back ExpressHttp.json_response(202, {short: yes}, [])
    end
    set fallback_handler to to(fb_request, fb_params)
        give back ExpressHttp.json_response(200, {fallback: yes}, [])
    end
    set short_app to RbExpress.new_app({})
    set short_app to RbExpress.use(short_app, short_circuit)
    set short_app to RbExpress.get(short_app, "/", fallback_handler)
    set short_response to RbExpress.run_app(short_app, {method: "GET", path: "/", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect short_response.status to be 202
    expect json.parse(short_response.body).short to be yes
end

test "express error middleware transforms structured failures"
    import RbExpress
    import ExpressHttp
    set error_middleware to to(em_error, em_request, em_response, em_next)
        set em_headers to ExpressHttp.header_add([], "X-Error-Handled", "yes")
        give back ExpressHttp.json_response(em_error.status, {
            error: {code: em_error.code, message: em_error.message}
        }, em_headers)
    end
    set app to RbExpress.new_app({})
    set app to RbExpress.use_error(app, error_middleware)
    set response to RbExpress.run_app(app, {method: "GET", path: "/missing", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect response.status to be 404
    expect ExpressHttp.header_get(response.headers, "x-error-handled") to be "yes"
    expect json.parse(response.body).error.code to be "not_found"

    set throwing_handler to to(thr_request, thr_params)
        set thr_missing to nothing
        give back thr_missing.value
    end
    set throwing to RbExpress.new_app({})
    set throwing to RbExpress.get(throwing, "/boom", throwing_handler)
    set thrown to RbExpress.run_app(throwing, {method: "GET", path: "/boom", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect thrown.status to be 500
    expect thrown.error.code to be "internal_error"
end

test "express integrates streaming body parsing and cors"
    import RbExpress
    import ExpressHttp
    set echo_handler to to(eh_request, eh_params)
        give back ExpressHttp.json_response(200, {
            body: eh_request.body,
            raw: eh_request.raw_body,
            mode: eh_request.body_mode
        }, [])
    end
    set app to RbExpress.new_app({})
    set app to RbExpress.enable_body_parser(app, "auto", {limit: 64})
    set app to RbExpress.enable_cors(app, {origin: "*"})
    set app to RbExpress.post(app, "/echo", echo_handler)

    set request to {
        method: "POST",
        path: "/echo",
        headers: [
            {name: "Origin", value: "https://app.example"},
            {name: "Content-Type", value: "application/json"}
        ],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: ["{\"name\":", "\"ada\"}"]
    }
    set response to RbExpress.run_app(app, request)
    expect response.status to be 200
    expect ExpressHttp.header_get(response.headers, "access-control-allow-origin") to be "*"
    set parsed to json.parse(response.body)
    expect parsed.mode to be "json"
    expect parsed.body.name to be "ada"

    set bad to RbExpress.run_app(app, {
        method: "POST",
        path: "/echo",
        headers: [{name: "Content-Type", value: "application/json"}],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: ["{bad"]
    })
    expect bad.status to be 400
    expect bad.error.code to be "invalid_json"

    set large_body to ""
    set index to 0
    while index < 70
        set large_body to large_body + "a"
        set index to index + 1
    end
    set large to RbExpress.run_app(app, {
        method: "POST",
        path: "/echo",
        headers: [{name: "Content-Type", value: "text/plain"}, {name: "Content-Length", value: "70"}],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: [large_body]
    })
    expect large.status to be 413
    expect large.error.code to be "payload_too_large"

    set preflight to RbExpress.run_app(app, {
        method: "OPTIONS",
        path: "/echo",
        headers: [
            {name: "Origin", value: "https://app.example"},
            {name: "Access-Control-Request-Method", value: "POST"}
        ],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: []
    })
    expect preflight.status to be 204
end

test "raw http handler parses requests pipelines responses and serializes head"
    import RbExpress
    import ExpressHttp
    set app to RbExpress.demo_app(0)
    set raw to "GET /health HTTP/1.1\r\nHost: x\r\n\r\n"
    set result to RbExpress.handle_raw(app, raw)
    expect result.ok to be yes
    expect result.need_more to be no
    expect result.response.status to be 200
    expect starts_with(result.output, "HTTP/1.1 200 OK\r\n") to be yes
    expect result.consumed to be length(raw)

    set incomplete to RbExpress.handle_raw(app, "GET /health HTTP/1.1\r\nHost: x\r\n")
    expect incomplete.ok to be no
    expect incomplete.need_more to be yes

    set malformed to RbExpress.handle_raw(app, "BOGUS\r\n\r\n")
    expect malformed.ok to be no
    expect malformed.response.status to be 400
    expect starts_with(malformed.output, "HTTP/1.1 400 Bad Request\r\n") to be yes

    set two to raw + raw
    set served to RbExpress.serve_text(two, app)
    expect served.count to be 2
    expect length(served.errors) to be 0
    set first_health to text.index_of(served.output, "HTTP/1.1 200 OK")
    expect first_health is not nothing to be yes

    set head_raw to "HEAD /health HTTP/1.1\r\nHost: x\r\n\r\n"
    set head_result to RbExpress.handle_raw(app, head_raw)
    set head_output to head_result.output
    set split_at to text.index_of(head_output, "\r\n\r\n")
    expect split_at is not nothing to be yes
    set head_body to text.slice(head_output, split_at + 4, length(head_output) - split_at - 4)
    expect head_body to be ""
    expect contains(head_output, "Content-Length:") to be yes
end

test "response serialization handles head no-content and redirects"
    import ExpressHttp
    set response to ExpressHttp.make_response(200, ExpressHttp.header_add([], "Content-Type", "text/plain"), "hello")
    set get_output to ExpressHttp.serialize_response(response, "GET")
    expect ends_with(get_output, "hello") to be yes
    set head_output to ExpressHttp.serialize_response(response, "HEAD")
    expect ends_with(head_output, "\r\n\r\n") to be yes
    expect contains(head_output, "hello") to be no
    expect contains(head_output, "Content-Length: 5") to be yes

    set empty to ExpressHttp.make_response(204, [], "ignored")
    set empty_output to ExpressHttp.serialize_response(empty, "GET")
    expect ends_with(empty_output, "\r\n\r\n") to be yes
    expect contains(empty_output, "ignored") to be no

    set redirect to ExpressHttp.redirect_response(302, "/login")
    expect ExpressHttp.header_get(redirect.headers, "location") to be "/login"
    expect ExpressHttp.reason_phrase(302) to be "Found"
end

test "cli help request replay and argument validation"
    import RbExpress
    set help to RbExpress.run_command(["--help"])
    expect help.ok to be yes
    expect contains(help.output, "--request FILE") to be yes
    expect contains(help.output, "--serve") to be yes
    expect contains(help.output, "POST /echo") to be yes
    expect RbExpress.run_command(["nope"]).ok to be no
    expect RbExpress.run_command(["--request"]).ok to be no
    expect RbExpress.run_command(["--request", "tests/.missing_request.txt"]).ok to be no

    set path to "tests/.rb_express_request.txt"
    files.write(path, "GET /health HTTP/1.1\r\nHost: x\r\n\r\n")
    set replay to RbExpress.run_command(["--request", path])
    expect replay.ok to be yes
    expect starts_with(replay.output, "HTTP/1.1 200 OK\r\n") to be yes
    files.delete(path)
    expect contains(RbExpress.usage(0), "rb-express") to be yes
end

test "demo app exposes documented routes and error behavior"
    import RbExpress
    set app to RbExpress.demo_app(0)
    set index to RbExpress.run_app(app, {method: "GET", path: "/", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect index.status to be 200
    expect json.parse(index.body).service to be "rb-express"

    set health to RbExpress.run_app(app, {method: "GET", path: "/health", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect json.parse(health.body).ok to be yes

    set hello to RbExpress.run_app(app, {method: "GET", path: "/hello/ada", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect json.parse(hello.body).message to be "Hello, ada!"

    set echo to RbExpress.run_app(app, {
        method: "POST",
        path: "/echo",
        headers: [{name: "Content-Type", value: "application/json"}],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: ["{\"hello\":\"you\"}"]
    })
    expect json.parse(echo.body).body.hello to be "you"

    set boom to RbExpress.run_app(app, {method: "GET", path: "/boom", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect boom.status to be 418
    expect boom.error.code to be "teapot"
end

test "chunked parser advances when chunks split at every byte boundary"
    import ExpressBody
    set wire to "4\r\nWiki\r\n5\r\npedia\r\n0\r\nX-Trace: one\r\n\r\nEXTRA"
    set request to {
        method: "POST",
        path: "/chunked",
        headers: [{name: "Transfer-Encoding", value: "chunked"}],
        body: nothing,
        raw_body: "",
        body_chunks: []
    }
    set state to ExpressBody.begin_body(ExpressBody.new_body_parser("auto", {}), request)
    set offset to 0
    while offset < length(wire)
        set fed to ExpressBody.feed_body(state, text.slice(wire, offset, 1))
        set state to fed.state
        set offset to offset + 1
    end
    expect state.done to be yes
    expect state.body to be "Wikipedia"
    expect state.leftover to be "EXTRA"
    expect state.trailers[0].name to be "X-Trace"
    expect state.trailers[0].value to be "one"
end

test "cors preflight enforces origins while allowing requests without origin"
    import ExpressCors
    set options to ExpressCors.normalize({origin: ["https://good.example"], methods: "GET,POST", enforce: yes})
    set rejected to ExpressCors.handle(options, {
        method: "OPTIONS",
        path: "/items",
        headers: [
            {name: "Origin", value: "https://bad.example"},
            {name: "Access-Control-Request-Method", value: "POST"}
        ]
    })
    expect rejected.ok to be no
    expect rejected.error.status to be 403
    expect rejected.error.code to be "cors_origin_not_allowed"

    set accepted to ExpressCors.handle(options, {
        method: "OPTIONS",
        path: "/items",
        headers: [
            {name: "Origin", value: "https://good.example"},
            {name: "Access-Control-Request-Method", value: "POST"}
        ]
    })
    expect accepted.ok to be yes
    expect accepted.response.status to be 204

    set same_origin to ExpressCors.handle(options, {method: "GET", path: "/items", headers: []})
    expect same_origin.ok to be yes
    expect same_origin.allowed to be no
end

test "urlencoded parser appends duplicate keys and empty bracket arrays"
    import ExpressBody
    set parser to ExpressBody.new_body_parser("auto", {extended: yes})
    set request to {method: "POST", headers: [{name: "content-type", value: "application/x-www-form-urlencoded"}], body: nothing, raw_body: ""}

    set duplicate to ExpressBody.parse_body(request, ["a=1&a=2&a=3"], parser)
    expect duplicate.ok to be yes
    expect is_list(duplicate.value.a) to be yes
    expect duplicate.value.a[0] to be "1"
    expect duplicate.value.a[2] to be "3"

    set empty to ExpressBody.parse_body(request, ["tags[]=x&tags[]=y"], parser)
    expect empty.ok to be yes
    expect empty.value.tags[0] to be "x"
    expect empty.value.tags[1] to be "y"

    set mixed to ExpressBody.parse_body(request, ["items[0]=a&items[]=b"], parser)
    expect mixed.value.items[0] to be "a"
    expect mixed.value.items[1] to be "b"

    set nested to ExpressBody.parse_body(request, ["user[name]=ada&user[roles][]=admin&user[roles][]=author"], parser)
    expect nested.value.user.name to be "ada"
    expect nested.value.user.roles[0] to be "admin"
    expect nested.value.user.roles[1] to be "author"
end

test "body parser rejects smuggling-style duplicate and conflicting framing headers"
    import ExpressBody
    set parser to ExpressBody.new_body_parser("auto", {})
    set base to {method: "POST", body: nothing, raw_body: ""}

    set same_headers to base
    set same_headers.headers to [
        {name: "Content-Length", value: "5"},
        {name: "Content-Length", value: "5"}
    ]
    set same to ExpressBody.parse_body(same_headers, ["hello"], parser)
    expect same.ok to be yes
    expect same.value to be "hello"

    set comma_same to base
    set comma_same.headers to [{name: "content-length", value: "5, 5"}]
    set comma_result to ExpressBody.parse_body(comma_same, ["hello"], parser)
    expect comma_result.ok to be yes
    expect comma_result.value to be "hello"

    set differing to base
    set differing.headers to [
        {name: "content-length", value: "5"},
        {name: "content-length", value: "6"}
    ]
    expect ExpressBody.parse_body(differing, ["hello"], parser).error.code to be "invalid_content_length"

    set comma_differing to base
    set comma_differing.headers to [{name: "content-length", value: "5, 6"}]
    expect ExpressBody.parse_body(comma_differing, ["hello"], parser).error.code to be "invalid_content_length"

    set empty_length to base
    set empty_length.headers to [{name: "content-length", value: ""}]
    expect ExpressBody.parse_body(empty_length, [], parser).error.code to be "invalid_content_length"

    set conflicting to base
    set conflicting.headers to [
        {name: "Content-Length", value: "5"},
        {name: "Transfer-Encoding", value: "chunked"}
    ]
    expect ExpressBody.parse_body(conflicting, ["5\r\nhello\r\n0\r\n\r\n"], parser).error.code to be "conflicting_framing"

    set stacked to base
    set stacked.headers to [{name: "transfer-encoding", value: "gzip, chunked"}]
    expect ExpressBody.parse_body(stacked, ["0\r\n\r\n"], parser).error.code to be "unsupported_transfer_encoding"

    set repeated to base
    set repeated.headers to [{name: "transfer-encoding", value: "chunked, chunked"}]
    expect ExpressBody.parse_body(repeated, ["0\r\n\r\n"], parser).error.code to be "invalid_transfer_encoding"
end

test "urlencoded parser enforces parameter limits and nesting depth"
    import ExpressBody
    set request to {method: "POST", headers: [{name: "content-type", value: "application/x-www-form-urlencoded"}], body: nothing, raw_body: ""}

    set limited to ExpressBody.new_body_parser("auto", {extended: yes, parameter_limit: 2})
    set within to ExpressBody.parse_body(request, ["a=1&b=2"], limited)
    expect within.ok to be yes
    expect within.value.b to be "2"

    set overflow to ExpressBody.parse_body(request, ["a=1&b=2&c=3"], limited)
    expect overflow.ok to be no
    expect overflow.error.status to be 400
    expect overflow.error.code to be "invalid_urlencoded"
    expect overflow.error.details.reason to be "too many parameters"

    set deep_key to "root"
    set depth to 0
    while depth < 33
        set deep_key to deep_key + "[x]"
        set depth to depth + 1
    end
    set deep to ExpressBody.parse_body(request, [deep_key + "=1"], ExpressBody.new_body_parser("auto", {extended: yes}))
    expect deep.ok to be no
    expect deep.error.code to be "invalid_urlencoded"
    expect deep.error.details.reason to be "parameter nesting too deep"
end

test "cors preflight_continue forwards preflight requests to downstream middleware"
    import ExpressCors
    import ExpressHttp
    set called to no
    set seen to nothing
    set next to to(pc_signal)
        set called to yes
        if is_record(pc_signal) then
            set seen to pc_signal
        end
        give back nothing
    end
    set middleware to ExpressCors.middleware({origin: "*", preflight_continue: yes})
    set request to {
        method: "OPTIONS",
        path: "/items",
        headers: [
            {name: "Origin", value: "https://app.example"},
            {name: "Access-Control-Request-Method", value: "GET"}
        ]
    }
    set result to middleware(request, nothing, next)
    expect result is nothing to be yes
    expect called to be yes
    expect is_record(seen) to be yes
    expect seen.preflight to be yes
    expect seen.cors_allowed to be yes
    expect ExpressHttp.header_get(seen.cors_headers, "access-control-allow-origin") to be "*"

    set handled to ExpressHttp.make_response(204, ExpressHttp.header_add([], "X-Handled", "yes"), "")
    set applied to ExpressCors.apply({origin: "*", preflight_continue: yes}, request, handled)
    expect applied.status to be 204
    expect ExpressHttp.header_get(applied.headers, "x-handled") to be "yes"
    expect ExpressHttp.header_get(applied.headers, "access-control-allow-origin") to be "*"

    set strict to ExpressCors.middleware({origin: ["https://good.example"], enforce: yes, preflight_continue: yes})
    set rejected to strict({
        method: "OPTIONS",
        path: "/items",
        headers: [
            {name: "Origin", value: "https://bad.example"},
            {name: "Access-Control-Request-Method", value: "GET"}
        ]
    }, nothing, next)
    expect rejected.ok to be no
    expect rejected.error.code to be "cors_origin_not_allowed"
end

test "error responses hide unexposed details and tolerate missing errors"
    import ExpressErrors
    import ExpressHttp
    set hidden to ExpressErrors.http_error(500, "database secret", "internal_error", {host: "db-1"})
    expect hidden.expose to be no
    set hidden_body to ExpressErrors.error_body(hidden, {headers: []})
    expect hidden_body.error.message to be "Internal Server Error"
    expect hidden_body.error.details is nothing to be yes

    set public_error to ExpressErrors.http_error(400, "bad field", "bad_request", {field: "name"})
    set public_body to ExpressErrors.error_body(public_error, {headers: []})
    expect public_body.error.message to be "bad field"
    expect public_body.error.details.field to be "name"

    set safe to ExpressErrors.error_response(nothing, {headers: []})
    expect safe.status to be 500
    expect json.parse(safe.body).error.code to be "internal_error"

    set merged to ExpressErrors.with_headers(nothing, [{name: "X-Safe", value: "1"}])
    expect ExpressHttp.header_get(merged.headers, "x-safe") to be "1"

    set with_id to ExpressErrors.error_response(ExpressErrors.http_error(400, "bad", "bad_request", nothing), {headers: [{name: "X-Request-Id", value: "req-9"}]})
    expect ExpressHttp.header_get(with_id.headers, "x-request-id") to be "req-9"
    expect json.parse(with_id.body).error.request_id to be "req-9"

    expect ExpressErrors.http_error(999, "bad", "odd", nothing).status to be 500
    expect ExpressErrors.http_error(200.5, "bad", "odd", nothing).status to be 500
end

test "body parser verify hook can reject bodies before parsing"
    import ExpressBody
    set guard to to(vr_request, vr_body)
        if contains(vr_body, "blocked") then
            give back {ok: no, message: "blocked content"}
        end
        give back yes
    end
    set parser to ExpressBody.new_body_parser("auto", {verify: guard})
    set request to {method: "POST", headers: [{name: "content-type", value: "text/plain"}], body: nothing, raw_body: ""}

    set good to ExpressBody.parse_body(request, ["hello"], parser)
    expect good.ok to be yes
    expect good.value to be "hello"

    set bad to ExpressBody.parse_body(request, ["blocked"], parser)
    expect bad.ok to be no
    expect bad.error.status to be 400
    expect bad.error.code to be "verify_failed"
    expect bad.error.details.reason to be "blocked content"

    set throwing to to(vt_request, vt_body)
        set vt_missing to nothing
        give back vt_missing.value
    end
    set throwing_parser to ExpressBody.new_body_parser("auto", {verify: throwing})
    set thrown to ExpressBody.parse_body(request, ["anything"], throwing_parser)
    expect thrown.ok to be no
    expect thrown.error.code to be "verify_failed"
end

test "http parser validates header names and serialization strips line breaks"
    import ExpressHttp
    set bad_header to ExpressHttp.parse_head("GET / HTTP/1.1\r\nHost: x\r\nBad Header: x\r\n\r\n")
    expect bad_header.ok to be no
    expect bad_header.message to be "invalid header name"

    set good_header to ExpressHttp.parse_head("GET / HTTP/1.1\r\nHost: x\r\nX-Ok: value\r\n\r\n")
    expect good_header.ok to be yes
    expect ExpressHttp.header_get(good_header.request.headers, "x-ok") to be "value"

    set many_headers to ExpressHttp.parse_head("GET / HTTP/1.1\r\nHost: x\r\nX-A: 1\r\nX-B: 2\r\nX-C: 3\r\n\r\n")
    expect many_headers.ok to be yes
    expect length(many_headers.request.headers) to be 4
    expect ExpressHttp.header_get(many_headers.request.headers, "x-c") to be "3"

    set folded to ExpressHttp.parse_head("GET / HTTP/1.1\r\nHost: x\r\nX-Ok: value\r\n continued\r\n\r\n")
    expect folded.ok to be no
    expect folded.message to be "obsolete line folding not allowed"

    set unsafe to ExpressHttp.make_response(200, ExpressHttp.header_add([], "X-Test", "line1\r\nInjected: yes"), "ok")
    set serialized to ExpressHttp.serialize_response(unsafe, "GET")
    expect contains(serialized, "\r\nInjected:") to be no
    expect contains(serialized, "X-Test: line1  Injected: yes") to be yes

    set extension_method to ExpressHttp.parse_request_line("M-SEARCH / HTTP/1.1")
    expect extension_method.ok to be yes
    expect extension_method.method to be "M-SEARCH"
end

test "express all alias matches every method"
    import RbExpress
    import ExpressHttp
    set handler to to(al_request, al_params)
        give back ExpressHttp.json_response(200, {method: al_request.method}, [])
    end
    set app to RbExpress.new_app({})
    set app to RbExpress.all(app, "/anything", handler)
    set response to RbExpress.run_app(app, {method: "PATCH", path: "/anything", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect response.status to be 200
    expect json.parse(response.body).method to be "PATCH"
end

test "response serialization sanitizes reason and omits forbidden content length"
    import ExpressHttp
    set split_response to ExpressHttp.make_response(200, [], "ok")
    set split_response.reason to "OK\r\nInjected: yes"
    set split_output to ExpressHttp.serialize_response(split_response, "GET")
    expect contains(split_output, "\r\nInjected:") to be no
    expect starts_with(split_output, "HTTP/1.1 200 OK") to be yes

    set invalid_status to ExpressHttp.make_response(999, [], "ignored")
    set invalid_output to ExpressHttp.serialize_response(invalid_status, "GET")
    expect starts_with(invalid_output, "HTTP/1.1 500 ") to be yes
    expect contains(invalid_output, "999") to be no

    set fractional_status to ExpressHttp.make_response(200.5, [], "ignored")
    set fractional_output to ExpressHttp.serialize_response(fractional_status, "GET")
    expect starts_with(fractional_output, "HTTP/1.1 500 ") to be yes
    expect contains(fractional_output, "200.5") to be no

    set no_content to ExpressHttp.make_response(204, [], "ignored")
    set no_content_output to ExpressHttp.serialize_response(no_content, "GET")
    expect contains(no_content_output, "Content-Length") to be no
    expect contains(no_content_output, "ignored") to be no
    expect ends_with(no_content_output, "\r\n\r\n") to be yes

    set explicit_nc to ExpressHttp.make_response(204, ExpressHttp.header_add([], "Content-Length", "7"), "ignored")
    set explicit_nc_output to ExpressHttp.serialize_response(explicit_nc, "GET")
    expect contains(explicit_nc_output, "Content-Length") to be no

    set informational to ExpressHttp.make_response(103, [], "ignored")
    set informational_output to ExpressHttp.serialize_response(informational, "GET")
    expect contains(informational_output, "Content-Length") to be no
    expect contains(informational_output, "ignored") to be no

    set not_modified to ExpressHttp.make_response(304, [], "ignored")
    set not_modified_output to ExpressHttp.serialize_response(not_modified, "GET")
    expect contains(not_modified_output, "Content-Length") to be no
    expect contains(not_modified_output, "ignored") to be no

    set head_response to ExpressHttp.make_response(200, [], "hello")
    set head_output to ExpressHttp.serialize_response(head_response, "HEAD")
    expect contains(head_output, "Content-Length: 5") to be yes
end

test "framing rejects signed decimal exponent lengths and whitespace before colon"
    import ExpressBody
    import ExpressHttp
    set parser to ExpressBody.new_body_parser("auto", {})
    for each bad_length in ["+5", "5.0", "5e0", "-1", "5x"]
        set bad_request to {method: "POST", body: nothing, raw_body: ""}
        set bad_request.headers to [{name: "Content-Length", value: bad_length}]
        set bad_result to ExpressBody.parse_body(bad_request, ["hello"], parser)
        expect bad_result.ok to be no
        expect bad_result.error.code to be "invalid_content_length"

        set bad_raw to "POST / HTTP/1.1\r\nHost: x\r\nContent-Length: " + bad_length + "\r\n\r\nhello"
        set bad_parsed to ExpressHttp.parse_request(bad_raw)
        expect bad_parsed.ok to be no
        expect bad_parsed.message to be "invalid content-length"
    end

    set good_request to {method: "POST", body: nothing, raw_body: ""}
    set good_request.headers to [{name: "Content-Length", value: " 5 "}]
    set good_result to ExpressBody.parse_body(good_request, ["hello"], parser)
    expect good_result.ok to be yes
    expect good_result.value to be "hello"

    set space_header to ExpressHttp.parse_head("POST / HTTP/1.1\r\nHost: x\r\nContent-Length : 5\r\n\r\nhello")
    expect space_header.ok to be no
    expect space_header.message to be "invalid header name"

    set tab_header to ExpressHttp.parse_head("POST / HTTP/1.1\r\nHost: x\r\nContent-Length\t: 5\r\n\r\nhello")
    expect tab_header.ok to be no
    expect tab_header.message to be "invalid header name"

    set space_raw to ExpressHttp.parse_request("POST / HTTP/1.1\r\nHost: x\r\nContent-Length : 5\r\n\r\nhello")
    expect space_raw.ok to be no
    expect space_raw.message to be "invalid header name"
end

test "cli request replay prints application error responses"
    import RbExpress
    set missing_path to "tests/.rb_express_missing.txt"
    files.write(missing_path, "GET /missing HTTP/1.1\r\nHost: x\r\n\r\n")
    set missing to RbExpress.run_command(["--request", missing_path])
    expect missing.ok to be yes
    expect contains(missing.output, "HTTP/1.1 404 Not Found") to be yes
    expect missing.message to be "Not Found"
    files.delete(missing_path)

    set boom_path to "tests/.rb_express_boom.txt"
    files.write(boom_path, "GET /boom HTTP/1.1\r\nHost: x\r\n\r\n")
    set boom to RbExpress.run_command(["--request", boom_path])
    expect boom.ok to be yes
    expect contains(boom.output, "HTTP/1.1 418") to be yes
    expect boom.message to be "I am a teapot"
    files.delete(boom_path)
end

test "error normalization rejects invalid statuses and silent failures"
    import ExpressErrors
    import ExpressHttp
    import RbExpress
    set out_of_range to ExpressErrors.normalize({status: 999, message: "x"}, 500)
    expect out_of_range.status to be 500
    expect out_of_range.status_text to be "Internal Server Error"
    expect out_of_range.code to be "internal_error"
    expect out_of_range.expose to be no

    set fractional to ExpressErrors.normalize({status: 200.5, message: "x"}, 500)
    expect fractional.status to be 500
    expect fractional.status_text to be "Internal Server Error"
    expect fractional.code to be "internal_error"

    set valid to ExpressErrors.normalize({status: 418, message: "tea"}, 500)
    expect valid.status to be 418
    expect valid.status_text to be "I'm a Teapot"

    set failing_handler to to(efail_request, efail_params)
        give back {ok: no}
    end
    set route_app to RbExpress.new_app({})
    set route_app to RbExpress.get(route_app, "/fail", failing_handler)
    set route_response to RbExpress.run_app(route_app, {method: "GET", path: "/fail", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect route_response.status to be 500
    expect route_response.error.code to be "internal_error"

    set failing_middleware to to(emw_request, emw_response, emw_next)
        give back {ok: no}
    end
    set middleware_app to RbExpress.new_app({})
    set middleware_app to RbExpress.use(middleware_app, failing_middleware)
    set middleware_app to RbExpress.get(middleware_app, "/", failing_handler)
    set middleware_response to RbExpress.run_app(middleware_app, {method: "GET", path: "/", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect middleware_response.status to be 500
    expect middleware_response.error.code to be "internal_error"

    set failing_error_middleware to to(eemw_error, eemw_request, eemw_response, eemw_next)
        give back {ok: no}
    end
    set error_app to RbExpress.new_app({})
    set error_app to RbExpress.use_error(error_app, failing_error_middleware)
    set error_response to RbExpress.run_app(error_app, {method: "GET", path: "/missing", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect error_response.status to be 500
    expect error_response.error.code to be "internal_error"
end

test "urlencoded parser preserves sparse array indexes independently of order"
    import ExpressBody
    set parser to ExpressBody.new_body_parser("auto", {extended: yes})
    set request to {method: "POST", headers: [{name: "content-type", value: "application/x-www-form-urlencoded"}], body: nothing, raw_body: ""}

    set forward to ExpressBody.parse_body(request, ["items[0]=a&items[2]=c"], parser)
    expect forward.ok to be yes
    expect length(forward.value.items) to be 3
    expect forward.value.items[0] to be "a"
    expect forward.value.items[1] is nothing to be yes
    expect forward.value.items[2] to be "c"
    expect json.stringify(forward.value.items) to be "[\"a\", null, \"c\"]"

    set reverse to ExpressBody.parse_body(request, ["items[2]=c&items[0]=a"], parser)
    expect reverse.ok to be yes
    expect length(reverse.value.items) to be 3
    expect reverse.value.items[0] to be "a"
    expect reverse.value.items[1] is nothing to be yes
    expect reverse.value.items[2] to be "c"
    expect json.stringify(reverse.value.items) to be json.stringify(forward.value.items)

    set nested to ExpressBody.parse_body(request, ["user[roles][1]=author&user[roles][0]=admin"], parser)
    expect nested.ok to be yes
    expect nested.value.user.roles[0] to be "admin"
    expect nested.value.user.roles[1] to be "author"
    expect json.stringify(nested.value.user.roles) to be "[\"admin\", \"author\"]"

    set with_empty to ExpressBody.parse_body(request, ["items[0]=a&items[]=b&items[3]=d"], parser)
    expect with_empty.ok to be yes
    expect with_empty.value.items[0] to be "a"
    expect with_empty.value.items[1] to be "b"
    expect with_empty.value.items[2] is nothing to be yes
    expect with_empty.value.items[3] to be "d"
end

test "public http parsing rejects malformed chunk terminators like streaming"
    import ExpressHttp
    import ExpressBody
    set malformed to ExpressHttp.decode_chunked_text("4\r\nWiki\r0\r\n\r\n")
    expect malformed.ok to be no
    expect malformed.message to be "invalid chunk terminator"

    set incomplete to ExpressHttp.decode_chunked_text("4\r\nWiki")
    expect incomplete.ok to be no
    expect incomplete.need_more to be yes

    set incomplete_cr to ExpressHttp.decode_chunked_text("4\r\nWiki\r")
    expect incomplete_cr.ok to be no
    expect incomplete_cr.need_more to be yes

    set raw_bad to "POST / HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n4\r\nWiki\r0\r\n\r\n"
    set parsed_bad to ExpressHttp.parse_request(raw_bad)
    expect parsed_bad.ok to be no
    expect parsed_bad.message to be "invalid chunk terminator"

    set raw_good to "POST / HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n4\r\nWiki\r\n0\r\n\r\n"
    set parsed_good to ExpressHttp.parse_request(raw_good)
    expect parsed_good.ok to be yes
    expect parsed_good.body to be "Wiki"

    set chunked to {method: "POST", headers: [{name: "transfer-encoding", value: "chunked"}], body: nothing, raw_body: ""}
    set state to ExpressBody.begin_body(ExpressBody.new_body_parser("auto", {}), chunked)
    set fed to ExpressBody.feed_body(state, "4\r\nWiki\r0\r\n\r\n")
    expect fed.state.error.code to be "invalid_chunk_terminator"
end

test "run_app defaults missing methods and tolerates absent apps"
    import RbExpress
    set app to RbExpress.new_app({})
    set app to RbExpress.get(app, "/", to(dm_request, dm_params)
        give back {status: 200, headers: [], body: "ok"}
    end)
    set missing_method to RbExpress.run_app(app, {path: "/", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect missing_method.status to be 200
    expect missing_method.body to be "ok"

    set other_method to RbExpress.run_app(app, {method: 7, path: "/", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect other_method.status to be 200

    set direct_match to RbExpress.match_route(app, nothing, "/")
    expect direct_match.ok to be yes

    set no_app to RbExpress.run_app(nothing, {method: "GET", path: "/", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []})
    expect no_app.status to be 404
    expect no_app.error.code to be "not_found"
end

test "header helpers tolerate malformed header records"
    import ExpressHttp
    set headers to [{name: 5, value: "x"}, {value: "y"}, nothing, {name: "X-Ok", value: "1"}]
    expect ExpressHttp.header_get(headers, "X-Ok") to be "1"
    expect ExpressHttp.header_get(headers, 7) is nothing to be yes
    expect length(ExpressHttp.header_get_all(headers, "X-Ok")) to be 1
    expect length(ExpressHttp.header_get_all(headers, 7)) to be 0

    set set_headers to ExpressHttp.header_set(headers, "X-New", "2")
    expect ExpressHttp.header_get(set_headers, "X-New") to be "2"
    expect ExpressHttp.header_get(set_headers, "X-Ok") to be "1"

    set removed to ExpressHttp.header_remove(headers, "X-Ok")
    expect ExpressHttp.header_get(removed, "X-Ok") is nothing to be yes

    set merged to ExpressHttp.header_merge(headers, [{name: "X-Ok", value: "9"}])
    expect ExpressHttp.header_get(merged, "X-Ok") to be "9"
end

test "chunked parser accepts extensions and lf-only framing"
    import ExpressBody
    set request to {method: "POST", headers: [{name: "transfer-encoding", value: "chunked"}], body: nothing, raw_body: ""}
    set result to ExpressBody.parse_body(request, ["4;name=value\r\nWiki\n5\r\npedia\r\n0\r\n\r\n"], ExpressBody.new_body_parser("auto", {}))
    expect result.ok to be yes
    expect result.value to be "Wikipedia"

    set lf to ExpressBody.parse_body(request, ["3\nabc\n0\n\n"], ExpressBody.new_body_parser("auto", {}))
    expect lf.ok to be yes
    expect lf.value to be "abc"
end

test "body parser selects raw and text modes"
    import ExpressBody
    set raw_request to {method: "POST", headers: [{name: "content-type", value: "application/octet-stream"}], body: nothing, raw_body: ""}
    set raw to ExpressBody.parse_body(raw_request, ["A\r\nB"], ExpressBody.new_body_parser("auto", {}))
    expect raw.ok to be yes
    expect raw.request.body_mode to be "raw"
    expect raw.value to be "A\r\nB"

    set text_request to {method: "POST", headers: [{name: "content-type", value: "text/csv; charset=utf-8"}], body: nothing, raw_body: ""}
    set text to ExpressBody.parse_body(text_request, ["a,b\n1,2"], ExpressBody.new_body_parser("auto", {}))
    expect text.ok to be yes
    expect text.request.body_mode to be "text"
    expect text.value to be "a,b\n1,2"

    set skipped to ExpressBody.parse_body(text_request, ["plain"], ExpressBody.new_body_parser("json", {}))
    expect skipped.ok to be yes
    expect skipped.request.body_mode to be "skip"
    expect skipped.value to be "plain"
end

test "public http parser rejects conflicting and duplicate framing"
    import ExpressHttp
    set conflicting to ExpressHttp.parse_request("POST / HTTP/1.1\r\nHost: x\r\nContent-Length: 5\r\nTransfer-Encoding: chunked\r\n\r\n5\r\nhello\r\n0\r\n\r\n")
    expect conflicting.ok to be no
    expect conflicting.message to be "conflicting framing"

    set duplicate to ExpressHttp.parse_request("POST / HTTP/1.1\r\nHost: x\r\nContent-Length: 5\r\nContent-Length: 6\r\n\r\nhello")
    expect duplicate.ok to be no
    expect duplicate.message to be "invalid content-length"

    set same to ExpressHttp.parse_request("POST / HTTP/1.1\r\nHost: x\r\nContent-Length: 5\r\nContent-Length: 5\r\n\r\nhello")
    expect same.ok to be yes
    expect same.body to be "hello"

    set comma_same to ExpressHttp.parse_request("POST / HTTP/1.1\r\nHost: x\r\nContent-Length: 5, 5\r\n\r\nhello")
    expect comma_same.ok to be yes
    expect comma_same.body to be "hello"

    set unsupported to ExpressHttp.parse_request("POST / HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: gzip\r\n\r\n")
    expect unsupported.ok to be no
    expect unsupported.message to be "unsupported transfer-encoding"

    set stacked to ExpressHttp.parse_request("POST / HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked, chunked\r\n\r\n0\r\n\r\n")
    expect stacked.ok to be no
    expect stacked.message to be "invalid transfer-encoding"

    set empty_length to ExpressHttp.parse_request("POST / HTTP/1.1\r\nHost: x\r\nContent-Length: \r\n\r\n")
    expect empty_length.ok to be no
    expect empty_length.message to be "invalid content-length"
end

test "parse_target preserves the original target while decoding the path"
    import ExpressHttp
    set relative to ExpressHttp.parse_target("/a%20b?x=1&y=2")
    expect relative.path to be "/a b"
    expect relative.query to be "x=1&y=2"
    expect relative.target to be "/a%20b?x=1&y=2"
    expect ExpressHttp.query_value(relative.query_params, "y") to be "2"

    set absolute to ExpressHttp.parse_target("https://api.example/users/../me?tab=1")
    expect absolute.path to be "/me"
    expect absolute.target to be "https://api.example/users/../me?tab=1"

    set no_path to ExpressHttp.parse_target("http://example.test")
    expect no_path.path to be "/"
    expect no_path.target to be "http://example.test"

    set no_path_query to ExpressHttp.parse_target("https://example.test?x=1&y=2")
    expect no_path_query.path to be "/"
    expect no_path_query.query to be "x=1&y=2"
    expect no_path_query.target to be "https://example.test?x=1&y=2"
end

test "parse_target handles authority targets with query and fragment before a path"
    import ExpressHttp
    set query_fragment to ExpressHttp.parse_target("https://example.test?x=1&y=2#frag")
    expect query_fragment.path to be "/"
    expect query_fragment.query to be "x=1&y=2"
    expect query_fragment.query_params[0].name to be "x"
    expect query_fragment.target to be "https://example.test?x=1&y=2#frag"

    set fragment_only to ExpressHttp.parse_target("https://example.test#frag")
    expect fragment_only.path to be "/"
    expect fragment_only.query to be ""
    expect fragment_only.target to be "https://example.test#frag"

    set rooted to ExpressHttp.parse_target("http://example.test/a/b?x=1#frag")
    expect rooted.path to be "/a/b"
    expect rooted.query to be "x=1"
    expect rooted.target to be "http://example.test/a/b?x=1#frag"
end

test "length framing counts bytes for multibyte bodies and keeps leftover"
    import ExpressBody
    set request to {
        method: "POST",
        headers: [
            {name: "Content-Type", value: "text/plain; charset=utf-8"},
            {name: "Content-Length", value: "3"}
        ],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: []
    }
    set result to ExpressBody.parse_body(request, ["éxEXTRA"], ExpressBody.new_body_parser("auto", {}))
    expect result.ok to be yes
    expect result.complete to be yes
    expect result.value to be "éx"
    expect result.request.raw_body to be "éx"
    expect result.leftover to be "EXTRA"
    expect result.consumed to be 3
end

test "cors origin predicates combine with lower-case methods and zero max age"
    import ExpressCors
    import ExpressHttp
    set predicate to to(cp_origin)
        give back cp_origin is "https://ok.example"
    end
    set options to ExpressCors.normalize({
        origin: predicate,
        methods: "get, post",
        max_age: 0,
        enforce: yes
    })
    set allowed to ExpressCors.handle(options, {
        method: "OPTIONS",
        path: "/items",
        headers: [
            {name: "Origin", value: "https://ok.example"},
            {name: "Access-Control-Request-Method", value: "POST"}
        ]
    })
    expect allowed.ok to be yes
    expect allowed.allowed to be yes
    expect allowed.preflight to be yes
    expect ExpressHttp.header_get(allowed.response.headers, "access-control-allow-origin") to be "https://ok.example"
    expect ExpressHttp.header_get(allowed.response.headers, "access-control-allow-methods") to be "get, post"
    expect ExpressHttp.header_get(allowed.response.headers, "access-control-max-age") to be "0"

    set rejected to ExpressCors.handle(options, {
        method: "OPTIONS",
        path: "/items",
        headers: [
            {name: "Origin", value: "https://bad.example"},
            {name: "Access-Control-Request-Method", value: "POST"}
        ]
    })
    expect rejected.ok to be no
    expect rejected.error.code to be "cors_origin_not_allowed"
end

test "urlencoded parser bounds numeric indexes and empty bracket arrays"
    import ExpressBody
    set request to {method: "POST", headers: [{name: "content-type", value: "application/x-www-form-urlencoded"}], body: nothing, raw_body: ""}
    set limited to ExpressBody.new_body_parser("auto", {extended: yes, array_limit: 3})

    set at_limit to ExpressBody.parse_body(request, ["items[3]=d"], limited)
    expect at_limit.ok to be yes
    expect length(at_limit.value.items) to be 4
    expect at_limit.value.items[3] to be "d"

    set over to ExpressBody.parse_body(request, ["items[4]=e"], limited)
    expect over.ok to be no
    expect over.error.status to be 400
    expect over.error.code to be "invalid_urlencoded"
    expect over.error.details.reason to be "array index exceeds limit"

    set huge to ExpressBody.parse_body(request, ["items[100000]=x"], ExpressBody.new_body_parser("auto", {extended: yes}))
    expect huge.ok to be no
    expect huge.error.status to be 400
    expect huge.error.code to be "invalid_urlencoded"
    expect huge.error.details.reason to be "array index exceeds limit"

    set empty_limited to ExpressBody.new_body_parser("auto", {extended: yes, array_limit: 1})
    set empty_within to ExpressBody.parse_body(request, ["tags[]=a&tags[]=b"], empty_limited)
    expect empty_within.ok to be yes
    expect length(empty_within.value.tags) to be 2

    set empty_over to ExpressBody.parse_body(request, ["tags[]=a&tags[]=b&tags[]=c"], empty_limited)
    expect empty_over.ok to be no
    expect empty_over.error.code to be "invalid_urlencoded"
    expect empty_over.error.details.reason to be "array index exceeds limit"

    set empty_after_sparse to ExpressBody.parse_body(request, ["items[1]=a&items[]=b"], empty_limited)
    expect empty_after_sparse.ok to be no
    expect empty_after_sparse.error.code to be "invalid_urlencoded"
    expect empty_after_sparse.error.details.reason to be "array index exceeds limit"
end

test "urlencoded parser preserves sparse indexes with bare and duplicate keys"
    import ExpressBody
    set parser to ExpressBody.new_body_parser("auto", {extended: yes})
    set request to {method: "POST", headers: [{name: "content-type", value: "application/x-www-form-urlencoded"}], body: nothing, raw_body: ""}

    set sparse to ExpressBody.parse_body(request, ["items[0]=a&items[2]=c&items=z"], parser)
    expect sparse.ok to be yes
    expect json.stringify(sparse.value.items) to be "[\"a\", null, \"c\", \"z\"]"
    expect sparse.value.items[3] to be "z"

    set conflict to ExpressBody.parse_body(request, ["items=z&items[0]=a&items[2]=c"], parser)
    expect conflict.ok to be no
    expect conflict.error.status to be 400
    expect conflict.error.code to be "invalid_urlencoded"
    expect conflict.error.details.reason to be "object/array conflict"

    set object_conflict to ExpressBody.parse_body(request, ["items[key]=a&items=z"], parser)
    expect object_conflict.ok to be no
    expect object_conflict.error.status to be 400
    expect object_conflict.error.code to be "invalid_urlencoded"
    expect object_conflict.error.details.reason to be "object/array conflict"

    set duplicates to ExpressBody.parse_body(request, ["items[0]=a&items[0]=b"], parser)
    expect duplicates.ok to be yes
    set duplicate_json to json.stringify(duplicates.value)
    expect contains(duplicate_json, "a") to be yes
    expect contains(duplicate_json, "b") to be yes
end

test "raw pipelining keeps character offsets with multibyte length bodies"
    import RbExpress
    set app to RbExpress.demo_app(0)
    set body_request to "POST /echo HTTP/1.1\r\nHost: x\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: 2\r\n\r\né"
    set health_request to "GET /health HTTP/1.1\r\nHost: x\r\n\r\n"
    set combined to body_request + health_request

    set result to RbExpress.handle_raw(app, combined)
    expect result.ok to be yes
    expect result.need_more to be no
    expect result.consumed to be length(body_request)
    expect starts_with(result.output, "HTTP/1.1 200 OK\r\n") to be yes

    set served to RbExpress.serve_text(combined, app)
    expect served.count to be 2
    expect length(served.errors) to be 0
    expect contains(served.output, "Method Not Allowed") to be no
end

test "raw pipelining keeps character offsets with multibyte chunked bodies"
    import RbExpress
    set app to RbExpress.demo_app(0)
    set body_request to "POST /echo HTTP/1.1\r\nHost: x\r\nContent-Type: text/plain; charset=utf-8\r\nTransfer-Encoding: chunked\r\n\r\n2\r\né\r\n0\r\n\r\n"
    set health_request to "GET /health HTTP/1.1\r\nHost: x\r\n\r\n"
    set combined to body_request + health_request

    set result to RbExpress.handle_raw(app, combined)
    expect result.ok to be yes
    expect result.need_more to be no
    expect result.consumed to be length(body_request)

    set served to RbExpress.serve_text(combined, app)
    expect served.count to be 2
    expect length(served.errors) to be 0
    expect contains(served.output, "Method Not Allowed") to be no
end

test "incomplete bodies are rejected by run_app and body middleware"
    import RbExpress
    import ExpressBody
    set app to RbExpress.new_app({})
    set app to RbExpress.enable_body_parser(app, "auto", {})
    set echo_handler to to(ic_request, ic_params)
        give back {status: 200, headers: [], body: "ok"}
    end
    set app to RbExpress.post(app, "/echo", echo_handler)

    set short to RbExpress.run_app(app, {
        method: "POST",
        path: "/echo",
        headers: [{name: "Content-Type", value: "text/plain"}, {name: "Content-Length", value: "5"}],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: ["ab"]
    })
    expect short.status to be 400
    expect short.error.code to be "incomplete_body"

    set missing to RbExpress.run_app(app, {
        method: "POST",
        path: "/echo",
        headers: [{name: "Content-Type", value: "text/plain"}, {name: "Content-Length", value: "5"}],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: []
    })
    expect missing.status to be 400
    expect missing.error.code to be "incomplete_body"

    set missing_chunk to RbExpress.run_app(app, {
        method: "POST",
        path: "/echo",
        headers: [{name: "Content-Type", value: "text/plain"}, {name: "Transfer-Encoding", value: "chunked"}],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: ["4\r\nWiki\r\n"]
    })
    expect missing_chunk.status to be 400
    expect missing_chunk.error.code to be "incomplete_body"

    set missing_trailer to RbExpress.run_app(app, {
        method: "POST",
        path: "/echo",
        headers: [{name: "Content-Type", value: "text/plain"}, {name: "Transfer-Encoding", value: "chunked"}],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: ["4\r\nWiki\r\n0\r\n"]
    })
    expect missing_trailer.status to be 400
    expect missing_trailer.error.code to be "incomplete_body"

    set called to no
    set next to to(ic_signal)
        set called to yes
        give back nothing
    end
    set middleware to ExpressBody.middleware("auto", {})
    set middleware_result to middleware({
        method: "POST",
        headers: [{name: "Content-Type", value: "text/plain"}, {name: "Content-Length", value: "5"}],
        body: nothing,
        raw_body: "",
        body_chunks: ["ab"]
    }, nothing, next)
    expect called to be no
    expect middleware_result.ok to be no
    expect middleware_result.error.status to be 400
    expect middleware_result.error.code to be "incomplete_body"
end

test "chunked parser rejects declared chunk sizes over the remaining budget"
    import ExpressBody
    set request to {
        method: "POST",
        headers: [{name: "Transfer-Encoding", value: "chunked"}],
        body: nothing,
        raw_body: ""
    }
    set parser to ExpressBody.new_body_parser("auto", {limit: 10})
    set state to ExpressBody.begin_body(parser, request)
    set oversized to ExpressBody.feed_body(state, "ffffff\r\nabc")
    expect oversized.ok to be no
    expect oversized.state.error.status to be 413
    expect oversized.state.error.code to be "payload_too_large"
    expect length(oversized.state.body) to be 0

    set growing to ExpressBody.begin_body(parser, request)
    set over_budget to ExpressBody.feed_body(growing, "8\r\nabcdefgh\r\n3\r\nxyz\r\n0\r\n\r\n")
    expect over_budget.ok to be no
    expect over_budget.state.error.status to be 413
    expect over_budget.state.error.code to be "payload_too_large"
    expect length(over_budget.state.body) to be 8
end

test "cors apply preserves existing and multiple vary tokens"
    import ExpressCors
    import ExpressHttp
    set response to ExpressHttp.make_response(200, ExpressHttp.header_add([], "Vary", "Accept-Encoding, Accept-Language"), "ok")
    set options to ExpressCors.normalize({origin: ["https://good.example"], credentials: yes})
    set applied to ExpressCors.apply(options, {
        method: "GET",
        path: "/",
        headers: [{name: "Origin", value: "https://good.example"}]
    }, response)
    set vary_text to lowercase(join(ExpressHttp.header_get_all(applied.headers, "vary"), ","))
    expect contains(vary_text, "accept-encoding") to be yes
    expect contains(vary_text, "accept-language") to be yes
    expect contains(vary_text, "origin") to be yes
    expect ExpressHttp.header_get(applied.headers, "access-control-allow-origin") to be "https://good.example"
    expect ExpressHttp.header_get(applied.headers, "access-control-allow-credentials") to be "true"

    set preflight_options to ExpressCors.normalize({origin: ["https://good.example"], methods: "GET,POST", preflight_continue: yes})
    set preflight_response to ExpressHttp.make_response(200, ExpressHttp.header_add([], "Vary", "Accept-Encoding"), "continued")
    set continued to ExpressCors.apply(preflight_options, {
        method: "OPTIONS",
        path: "/items",
        headers: [
            {name: "Origin", value: "https://good.example"},
            {name: "Access-Control-Request-Method", value: "POST"},
            {name: "Access-Control-Request-Headers", value: "content-type"}
        ]
    }, preflight_response)
    expect continued.status to be 200
    expect continued.body to be "continued"
    set continued_vary to lowercase(join(ExpressHttp.header_get_all(continued.headers, "vary"), ","))
    expect contains(continued_vary, "accept-encoding") to be yes
    expect contains(continued_vary, "origin") to be yes
    expect contains(continued_vary, "access-control-request-method") to be yes
    expect contains(continued_vary, "access-control-request-headers") to be yes
end

test "content-length rejects empty fields and empty comma tokens"
    import ExpressBody
    import ExpressHttp
    set parser to ExpressBody.new_body_parser("auto", {})
    set empty_pair to {
        method: "POST",
        headers: [
            {name: "Content-Length", value: ""},
            {name: "Content-Length", value: "5"}
        ],
        body: nothing,
        raw_body: ""
    }
    set pair_result to ExpressBody.parse_body(empty_pair, ["hello"], parser)
    expect pair_result.ok to be no
    expect pair_result.error.code to be "invalid_content_length"

    for each bad_value in ["5, ", ",5", "5,,5", " , 5"]
        set bad_request to {
            method: "POST",
            headers: [{name: "Content-Length", value: bad_value}],
            body: nothing,
            raw_body: ""
        }
        set bad_result to ExpressBody.parse_body(bad_request, ["hello"], parser)
        expect bad_result.ok to be no
        expect bad_result.error.code to be "invalid_content_length"

        set raw_request to "POST / HTTP/1.1\r\nHost: x\r\nContent-Length: " + bad_value + "\r\n\r\nhello"
        set raw_result to ExpressHttp.parse_request(raw_request)
        expect raw_result.ok to be no
        expect raw_result.message to be "invalid content-length"
    end

    set raw_empty_pair to ExpressHttp.parse_request("POST / HTTP/1.1\r\nHost: x\r\nContent-Length:\r\nContent-Length: 5\r\n\r\nhello")
    expect raw_empty_pair.ok to be no
    expect raw_empty_pair.message to be "invalid content-length"

    set body_empty_pair to ExpressBody.parse_request("POST / HTTP/1.1\r\nHost: x\r\nContent-Length:\r\nContent-Length: 5\r\n\r\nhello", parser)
    expect body_empty_pair.ok to be no
    expect body_empty_pair.error.code to be "invalid_content_length"

    set body_comma_empty to ExpressBody.parse_request("POST / HTTP/1.1\r\nHost: x\r\nContent-Length: 5, \r\n\r\nhello", parser)
    expect body_comma_empty.ok to be no
    expect body_comma_empty.error.code to be "invalid_content_length"

    set comma_same to ExpressBody.parse_body({
        method: "POST",
        headers: [{name: "Content-Length", value: "5, 5"}],
        body: nothing,
        raw_body: ""
    }, ["hello"], parser)
    expect comma_same.ok to be yes
    expect comma_same.value to be "hello"

    set duplicate_same to ExpressBody.parse_body({
        method: "POST",
        headers: [
            {name: "Content-Length", value: "5"},
            {name: "Content-Length", value: "5"}
        ],
        body: nothing,
        raw_body: ""
    }, ["hello"], parser)
    expect duplicate_same.ok to be yes
    expect duplicate_same.value to be "hello"
end

test "thrown handler and middleware exceptions are hidden internal errors"
    import RbExpress
    import ExpressHttp
    set bad_json_handler to to(hex_request, hex_params)
        set hex_value to json.parse("{bad")
        give back ExpressHttp.json_response(200, {ok: yes}, [])
    end
    set route_app to RbExpress.new_app({})
    set route_app to RbExpress.get(route_app, "/bad", bad_json_handler)
    set route_response to RbExpress.run_app(route_app, {
        method: "GET",
        path: "/bad",
        headers: [],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: []
    })
    expect route_response.status to be 500
    expect route_response.error.code to be "internal_error"
    expect route_response.error.expose to be no
    set route_parsed to json.parse(route_response.body)
    expect route_parsed.error.message to be "Internal Server Error"
    expect contains(route_response.body, "RuntimeError") to be no
    expect contains(route_response.body, "Invalid JSON") to be no

    set bad_json_middleware to to(hxm_request, hxm_response, hxm_next)
        set hxm_value to json.parse("{bad")
        give back hxm_next(nothing)
    end
    set ok_handler to to(hxo_request, hxo_params)
        give back ExpressHttp.json_response(200, {ok: yes}, [])
    end
    set middleware_app to RbExpress.new_app({})
    set middleware_app to RbExpress.use(middleware_app, bad_json_middleware)
    set middleware_app to RbExpress.get(middleware_app, "/", ok_handler)
    set middleware_response to RbExpress.run_app(middleware_app, {
        method: "GET",
        path: "/",
        headers: [],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: []
    })
    expect middleware_response.status to be 500
    expect middleware_response.error.code to be "internal_error"
    expect contains(middleware_response.body, "RuntimeError") to be no
    expect contains(middleware_response.body, "Invalid JSON") to be no

    set bad_json_error_middleware to to(hxe_error, hxe_request, hxe_response, hxe_next)
        set hxe_value to json.parse("{bad")
        give back hxe_next(hxe_error)
    end
    set error_app to RbExpress.new_app({})
    set error_app to RbExpress.use_error(error_app, bad_json_error_middleware)
    set error_response to RbExpress.run_app(error_app, {
        method: "GET",
        path: "/missing",
        headers: [],
        body: nothing,
        raw_body: "",
        params: [],
        body_chunks: []
    })
    expect error_response.status to be 500
    expect error_response.error.code to be "internal_error"
    expect contains(error_response.body, "RuntimeError") to be no
    expect contains(error_response.body, "Invalid JSON") to be no
end

test "serve_lines preserves raw CRLF bodies and documents line fallback"
    import RbExpress
    import ExpressHttp
    set raw_handler to to(slh_request, slh_params)
        give back ExpressHttp.make_response(200, [], slh_request.raw_body)
    end
    set app to RbExpress.new_app({})
    set app to RbExpress.post(app, "/raw", raw_handler)

    set crlf_lines to [
        "POST /raw HTTP/1.1\r\n",
        "Host: x\r\n",
        "Content-Type: application/octet-stream\r\n",
        "Content-Length: 4\r\n",
        "\r\n",
        "a\r\n",
        "b\r\n"
    ]
    set crlf_served to RbExpress.serve_lines(crlf_lines, app)
    expect crlf_served.count to be 1
    expect length(crlf_served.errors) to be 0
    expect contains(crlf_served.output, "a\r\nb") to be yes

    set lf_lines to [
        "POST /raw HTTP/1.1",
        "Host: x",
        "Content-Type: application/octet-stream",
        "Content-Length: 4",
        "",
        "a",
        "b"
    ]
    set lf_served to RbExpress.serve_lines(lf_lines, app)
    expect lf_served.count to be 1
    expect length(lf_served.errors) to be 0
    expect contains(lf_served.output, "a\nb\n") to be yes
    expect contains(lf_served.output, "a\r\nb") to be no
end

test "parsers reject byte lengths that split a multibyte character"
    import ExpressBody
    import ExpressHttp
    set parser to ExpressBody.new_body_parser("auto", {})

    set length_request to {
        method: "POST",
        headers: [{name: "Content-Length", value: "1"}],
        body: nothing,
        raw_body: ""
    }
    set length_result to ExpressBody.parse_body(length_request, ["é"], parser)
    expect length_result.ok to be no
    expect length_result.error.status to be 400
    expect length_result.error.code to be "invalid_content_length"

    set raw_length to ExpressHttp.parse_request("POST / HTTP/1.1\r\nHost: x\r\nContent-Length: 1\r\n\r\né")
    expect raw_length.ok to be no
    expect raw_length.message to be "invalid content-length"

    set raw_chunked to ExpressHttp.parse_request("POST / HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n1\r\né\r\n0\r\n\r\n")
    expect raw_chunked.ok to be no
    expect raw_chunked.message to be "invalid chunk data"

    set chunked_request to {
        method: "POST",
        headers: [{name: "Transfer-Encoding", value: "chunked"}],
        body: nothing,
        raw_body: ""
    }
    set chunked_result to ExpressBody.parse_body(chunked_request, ["1\r\né\r\n0\r\n\r\n"], parser)
    expect chunked_result.ok to be no
    expect chunked_result.error.status to be 400
    expect chunked_result.error.code to be "invalid_body_encoding"

    expect ExpressHttp.take_bytes("é", 1) to be ""

    set valid_length to ExpressBody.parse_body({
        method: "POST",
        headers: [{name: "Content-Length", value: "2"}],
        body: nothing,
        raw_body: ""
    }, ["é"], parser)
    expect valid_length.ok to be yes
    expect valid_length.value to be "é"
end

test "response serialization strips conflicting framing and rejects invalid header names"
    import ExpressHttp
    set response to ExpressHttp.make_response(200, [
        {name: "Transfer-Encoding", value: "chunked"},
        {name: "Trailer", value: "X-Checksum"},
        {name: "Connection", value: "close"},
        {name: "Keep-Alive", value: "timeout=5"},
        {name: "Bad Header", value: "ignored"},
        {name: "X\r\nInjected", value: "ignored"}
    ], "hello")
    set output to ExpressHttp.serialize_response(response, "GET")
    expect contains(output, "Transfer-Encoding") to be no
    expect contains(output, "Trailer") to be no
    expect contains(output, "Connection") to be no
    expect contains(output, "Keep-Alive") to be no
    expect contains(output, "Bad Header") to be no
    expect contains(output, "Injected") to be no
    expect contains(output, "Content-Length: 5") to be yes
    expect ends_with(output, "hello") to be yes

    set no_content to ExpressHttp.make_response(204, [{name: "Transfer-Encoding", value: "chunked"}], "ignored")
    set no_content_output to ExpressHttp.serialize_response(no_content, "GET")
    expect contains(no_content_output, "Transfer-Encoding") to be no
    expect contains(no_content_output, "Content-Length") to be no
    expect contains(no_content_output, "ignored") to be no

    set not_modified to ExpressHttp.make_response(304, [{name: "Transfer-Encoding", value: "chunked"}], "ignored")
    set not_modified_output to ExpressHttp.serialize_response(not_modified, "GET")
    expect contains(not_modified_output, "Transfer-Encoding") to be no
    expect contains(not_modified_output, "Content-Length") to be no
    expect contains(not_modified_output, "ignored") to be no

    set informational to ExpressHttp.make_response(103, [{name: "Transfer-Encoding", value: "chunked"}], "ignored")
    set informational_output to ExpressHttp.serialize_response(informational, "GET")
    expect contains(informational_output, "Transfer-Encoding") to be no
    expect contains(informational_output, "Content-Length") to be no
    expect contains(informational_output, "ignored") to be no
end

test "parse_body preserves pipelined bytes after body completion"
    import ExpressBody
    set length_request to {
        method: "POST",
        headers: [{name: "Content-Length", value: "5"}],
        body: nothing,
        raw_body: ""
    }
    set pipelined to "GET /next HTTP/1.1\r\nHost: x\r\n\r\n"
    set length_result to ExpressBody.parse_body(length_request, ["hel", "lo" + pipelined], ExpressBody.new_body_parser("auto", {}))
    expect length_result.ok to be yes
    expect length_result.complete to be yes
    expect length_result.request.raw_body to be "hello"
    expect length_result.leftover to be pipelined
    expect length_result.consumed to be 5

    set chunked_request to {
        method: "POST",
        headers: [{name: "Transfer-Encoding", value: "chunked"}],
        body: nothing,
        raw_body: ""
    }
    set wire to "5\r\nhello\r\n0\r\n\r\n"
    set chunked_result to ExpressBody.parse_body(chunked_request, [wire, pipelined], ExpressBody.new_body_parser("auto", {}))
    expect chunked_result.ok to be yes
    expect chunked_result.complete to be yes
    expect chunked_result.value to be "hello"
    expect chunked_result.leftover to be pipelined
    expect chunked_result.consumed to be length(wire)

    set empty_chunked to ExpressBody.parse_body(chunked_request, ["0\r\n\r\n", "EXTRA"], ExpressBody.new_body_parser("auto", {}))
    expect empty_chunked.ok to be yes
    expect empty_chunked.leftover to be "EXTRA"
    expect empty_chunked.consumed to be 5
end

test "http parser rejects malformed versions and invalid host headers"
    import ExpressHttp
    expect ExpressHttp.parse_request_line("GET / HTTP/1.1x").ok to be no
    expect ExpressHttp.parse_request_line("GET / HTTP/1.").ok to be no
    expect ExpressHttp.parse_request_line("GET / HTTP/1.x").ok to be no
    expect ExpressHttp.parse_request_line("GET / HTTP/1.10").ok to be no
    expect ExpressHttp.parse_request_line("GET / HTTP/1.1").ok to be yes
    expect ExpressHttp.parse_request_line("GET / HTTP/1.0").ok to be yes

    set missing to ExpressHttp.parse_request("GET / HTTP/1.1\r\n\r\n")
    expect missing.ok to be no
    expect missing.status to be 400
    expect missing.message to be "missing host header"

    set duplicate to ExpressHttp.parse_request("GET / HTTP/1.1\r\nHost: a\r\nHost: b\r\n\r\n")
    expect duplicate.ok to be no
    expect duplicate.message to be "duplicate host header"

    set empty_host to ExpressHttp.parse_request("GET / HTTP/1.1\r\nHost:   \r\n\r\n")
    expect empty_host.ok to be no
    expect empty_host.message to be "invalid host header"

    set http10 to ExpressHttp.parse_request("GET / HTTP/1.0\r\n\r\n")
    expect http10.ok to be yes
    expect http10.request.version to be "HTTP/1.0"

    set http10_duplicate to ExpressHttp.parse_request("GET / HTTP/1.0\r\nHost: a\r\nHost: b\r\n\r\n")
    expect http10_duplicate.ok to be no
    expect http10_duplicate.message to be "duplicate host header"

    set valid to ExpressHttp.parse_request("GET / HTTP/1.1\r\nHost: example.test\r\n\r\n")
    expect valid.ok to be yes
end

test "extended reason phrases and 205 bodyless framing"
    import ExpressHttp
    for each code in [203, 205, 207, 226, 303, 305, 402, 412, 416, 417, 418, 426, 428, 431, 451, 511]
        expect ExpressHttp.reason_phrase(code) is not "Unknown" to be yes
    end

    set reset to ExpressHttp.make_response(205, [{name: "Transfer-Encoding", value: "chunked"}], "ignored")
    set reset_output to ExpressHttp.serialize_response(reset, "GET")
    expect starts_with(reset_output, "HTTP/1.1 205 Reset Content\r\n") to be yes
    expect contains(reset_output, "Transfer-Encoding") to be no
    expect contains(reset_output, "Content-Length: 0") to be yes
    expect contains(reset_output, "ignored") to be no
    expect ends_with(reset_output, "\r\n\r\n") to be yes

    set teapot to ExpressHttp.make_response(418, [], "")
    set teapot_output to ExpressHttp.serialize_response(teapot, "GET")
    expect starts_with(teapot_output, "HTTP/1.1 418 I'm a Teapot\r\n") to be yes

    set too_large to ExpressHttp.make_response(431, [], "")
    set too_large_output to ExpressHttp.serialize_response(too_large, "GET")
    expect starts_with(too_large_output, "HTTP/1.1 431 Request Header Fields Too Large\r\n") to be yes
end
