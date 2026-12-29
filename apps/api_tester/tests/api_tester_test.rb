test "requests: normalize_method defaults and uppercases"
    import ApiRequests
    expect ApiRequests.normalize_method(nothing) to be "GET"
    expect ApiRequests.normalize_method("") to be "GET"
    expect ApiRequests.normalize_method(" post ") to be "POST"
    expect ApiRequests.normalize_method("Get") to be "GET"
end
test "requests: normalize_body keeps text and serializes structured values"
    import ApiRequests
    expect ApiRequests.normalize_body(nothing) is nothing to be yes
    expect ApiRequests.normalize_body("hi") to be "hi"
    expect ApiRequests.normalize_body({a: 1}) to be "{\"a\": 1}"
    expect ApiRequests.normalize_body([1, 2]) to be "[1, 2]"
    expect ApiRequests.normalize_body(7) to be "7"
end
test "requests: parse_request accepts a URL shorthand"
    import ApiRequests
    set parsed to ApiRequests.parse_request("http://example.test/text", 1)
    expect parsed.ok to be yes
    expect parsed.request.method to be "GET"
    expect parsed.request.url to be "http://example.test/text"
    expect parsed.request.name to be "GET http://example.test/text"
    expect parsed.request.body is nothing to be yes
    expect parsed.request.assertions to be []
end
test "requests: parse_request defaults a record to GET and keeps assertions"
    import ApiRequests
    set specs to [{path: "body", operator: "contains", value: "hello"}]
    set parsed to ApiRequests.parse_request({url: "http://example.test/text", assertions: specs}, 2)
    expect parsed.ok to be yes
    expect parsed.request.method to be "GET"
    expect parsed.request.name to be "GET http://example.test/text"
    expect parsed.request.assertions to be specs
end
test "requests: parse_request serializes a POST body"
    import ApiRequests
    set parsed to ApiRequests.parse_request({name: "send", method: "post", url: "http://example.test/post", body: {a: 1}}, 1)
    expect parsed.ok to be yes
    expect parsed.request.name to be "send"
    expect parsed.request.method to be "POST"
    expect parsed.request.body to be "{\"a\": 1}"
    set empty to ApiRequests.parse_request({method: "POST", url: "http://example.test/post"}, 1)
    expect empty.request.body to be ""
end
test "requests: parse_request rejects bad input"
    import ApiRequests
    expect ApiRequests.parse_request(42, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://x", method: "PUT"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "  "}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://x", body: "data"}, 1).ok to be no
    expect ApiRequests.parse_request({url: "http://x", assertions: "no"}, 1).ok to be no
    expect ApiRequests.parse_request("", 1).ok to be no
end
test "requests: parse_suite accepts lists single requests and named suites"
    import ApiRequests
    set from_list to ApiRequests.parse_suite(["http://example.test/text", "http://example.test/json"])
    expect from_list.ok to be yes
    expect from_list.suite.name to be "api_tester"
    expect length(from_list.suite.requests) to be 2
    set from_object to ApiRequests.parse_suite({name: "smoke", requests: [{url: "http://example.test/text"}]})
    expect from_object.ok to be yes
    expect from_object.suite.name to be "smoke"
    expect length(from_object.suite.requests) to be 1
    set from_single to ApiRequests.parse_suite({name: "one", url: "http://example.test/text"})
    expect from_single.ok to be yes
    expect from_single.suite.name to be "one"
    expect length(from_single.suite.requests) to be 1
end
test "requests: parse_suite reports malformed suites"
    import ApiRequests
    expect ApiRequests.parse_suite(nothing).ok to be no
    expect ApiRequests.parse_suite({name: "empty"}).ok to be no
    expect ApiRequests.parse_suite({requests: "no"}).ok to be no
    expect ApiRequests.parse_suite([{url: "http://x", method: "PATCH"}]).ok to be no
end
test "requests: load_suite reads a JSON file and reports failures"
    import ApiRequests
    set path to "tests/.api_tester_load.json"
    set raw to {name: "file suite", requests: [{url: "http://example.test/text", assertions: [{path: "body", operator: "contains", value: "hello"}]}]}
    files.write(path, json.stringify(raw))
    set loaded to ApiRequests.load_suite(path)
    expect loaded.ok to be yes
    expect loaded.suite.name to be "file suite"
    expect length(loaded.suite.requests) to be 1
    expect length(loaded.suite.requests[0].assertions) to be 1
    files.write(path, "{not json")
    expect ApiRequests.load_suite(path).ok to be no
    files.delete(path)
    expect ApiRequests.load_suite(path).ok to be no
end
test "requests: execute wraps transport responses"
    import ApiRequests
    import ApiTesterFixtures
    set request to ApiRequests.parse_request({url: "http://example.test/text"}, 1).request
    set response to ApiTesterFixtures.execute_sample(request)
    expect response.ok to be yes
    expect response.body to be "hello world"
    expect response.request.url to be "http://example.test/text"
    expect response.error is nothing to be yes
    set text_response to ApiTesterFixtures.execute_text(request)
    expect text_response.ok to be yes
    expect text_response.body to be "plain:http://example.test/text"
    set broken to ApiTesterFixtures.execute_broken(request)
    expect broken.ok to be no
    expect length(broken.error) > 0 to be yes
    set weird to ApiTesterFixtures.execute_weird(request)
    expect weird.ok to be no
    expect contains(weird.error, "transport must return") to be yes
end
test "assertions: normalize_operator understands aliases"
    import ApiAssertions
    expect ApiAssertions.normalize_operator(nothing) to be "equals"
    expect ApiAssertions.normalize_operator("==") to be "equals"
    expect ApiAssertions.normalize_operator("is not") to be "not equals"
    expect ApiAssertions.normalize_operator("includes") to be "contains"
    expect ApiAssertions.normalize_operator("prefix") to be "starts with"
    expect ApiAssertions.normalize_operator("regex") to be "matches"
    expect ApiAssertions.normalize_operator(">=") to be "greater or equal"
    expect ApiAssertions.normalize_operator("has length") to be "length equals"
    expect ApiAssertions.normalize_operator("present") to be "not empty"
    expect ApiAssertions.normalize_operator("absent") to be "missing"
    expect ApiAssertions.normalize_operator("boolean") to be "boolean"
end
test "assertions: path_tokens reads dotted and bracketed paths"
    import ApiAssertions
    expect ApiAssertions.path_tokens("json.items[0].name") to be ["json", "items", "0", "name"]
    expect ApiAssertions.path_tokens("body.length") to be ["body", "length"]
    expect ApiAssertions.path_tokens("json[\"first name\"]") to be ["json", "first name"]
    expect ApiAssertions.path_tokens("") to be []
end
test "assertions: resolve reads body JSON fields lists and lengths"
    import ApiAssertions
    set response to {ok: yes, body: "{\"a\": {\"b\": [10, 20]}, \"name\": \"alpha\"}", error: nothing}
    expect ApiAssertions.resolve(response, "body").value to be response.body
    expect ApiAssertions.resolve(response, "json.name").value to be "alpha"
    expect ApiAssertions.resolve(response, "json.a.b[1]").value to be 20
    expect ApiAssertions.resolve(response, "json.a.b[-1]").value to be 20
    expect ApiAssertions.resolve(response, "json.a.b.length").value to be 2
    expect ApiAssertions.resolve(response, "body.length").value to be length(response.body)
    expect ApiAssertions.resolve(response, "a.b.0").value to be 10
    expect ApiAssertions.resolve(response, "json.a.b[9]").ok to be no
    expect ApiAssertions.resolve(response, "json.missing").ok to be no
    set plain to {ok: yes, body: "plain text", error: nothing}
    expect ApiAssertions.resolve(plain, "json.x").ok to be no
    expect ApiAssertions.resolve(plain, "body.length").value to be 10
end
test "assertions: run_assertion checks equality and text operators"
    import ApiAssertions
    set response to {ok: yes, body: "{\"ok\": true, \"name\": \"alpha\", \"items\": [1, 2], \"empty\": \"\"}", error: nothing}
    expect ApiAssertions.run_assertion(response, {path: "json.ok", operator: "equals", value: yes}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.ok", operator: "equals", value: "true"}).passed to be no
    expect ApiAssertions.run_assertion(response, {path: "json.ok", operator: "coerced equals", value: "true"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.name", operator: "not equals", value: "beta"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.name", operator: "contains", value: "lph"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.name", operator: "starts with", value: "al"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.name", operator: "ends with", value: "ha"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.name", operator: "matches", value: "^a[a-z]+a$"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.items", operator: "contains", value: 2}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json", operator: "contains", value: "name"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.empty", operator: "empty"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.name", operator: "not empty"}).passed to be yes
end
test "assertions: run_assertion checks numbers lengths types and paths"
    import ApiAssertions
    set response to {ok: yes, body: "{\"n\": 10, \"items\": [1, 2, 3], \"name\": \"alpha\", \"ok\": true, \"nil\": null}", error: nothing}
    expect ApiAssertions.run_assertion(response, {path: "json.n", operator: "equals", value: "10"}).passed to be no
    expect ApiAssertions.run_assertion(response, {path: "json.n", operator: "coerced equals", value: "10"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.n", operator: "greater than", value: 9}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.n", operator: "less than", value: 11}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.n", operator: "greater or equal", value: 10}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.n", operator: "less or equal", value: 10}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.items", operator: "length equals", value: 3}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.items", operator: "length greater than", value: 2}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.items", operator: "length less than", value: 4}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.name", operator: "length greater or equal", value: 5}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.name", operator: "length less or equal", value: 5}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.name", operator: "type is", value: "string"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.ok", operator: "type is", value: "boolean"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.nil", operator: "type is", value: "null"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.items", operator: "type is", value: "array"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.missing", operator: "missing"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.n", operator: "exists"}).passed to be yes
    expect ApiAssertions.run_assertion(response, {path: "json.items", operator: "json equals", value: "[1, 2, 3]"}).passed to be yes
end
test "assertions: failures explain what went wrong"
    import ApiAssertions
    set response to {ok: yes, body: "{\"n\": 10}", error: nothing}
    set equal to ApiAssertions.run_assertion(response, {path: "json.n", operator: "equals", value: 11})
    expect equal.passed to be no
    expect contains(equal.message, "expected") to be yes
    expect contains(equal.message, "but got") to be yes
    set missing to ApiAssertions.run_assertion(response, {path: "json.nope", operator: "equals", value: 1})
    expect missing.passed to be no
    expect contains(missing.message, "field not found") to be yes
    set bad_op to ApiAssertions.run_assertion(response, {path: "json.n", operator: "wat", value: 1})
    expect bad_op.passed to be no
    expect contains(bad_op.message, "unknown operator") to be yes
    set bad_regex to ApiAssertions.run_assertion(response, {path: "json.n", operator: "matches", value: "["})
    expect bad_regex.passed to be no
    expect contains(bad_regex.message, "invalid regular expression") to be yes
    set bad_json to ApiAssertions.run_assertion({ok: yes, body: "plain", error: nothing}, {path: "json.x", operator: "equals", value: 1})
    expect bad_json.passed to be no
    expect contains(bad_json.message, "not valid JSON") to be yes
end
test "assertions: run_assertions and summary aggregate results"
    import ApiAssertions
    set response to {ok: yes, body: "{\"a\": 1, \"b\": \"two\"}", error: nothing}
    set results to ApiAssertions.run_assertions(response, [{path: "json.a", operator: "equals", value: 1}, {path: "json.b", operator: "equals", value: "two"}, {path: "json.a", operator: "equals", value: 2}])
    expect length(results) to be 3
    set summary to ApiAssertions.summarize(results)
    expect summary.total to be 3
    expect summary.passed to be 2
    expect summary.failed to be 1
    expect ApiAssertions.all_passed(results) to be no
    expect ApiAssertions.all_passed(ApiAssertions.run_assertions(response, [{path: "json.a", operator: "equals", value: 1}])) to be yes
    expect ApiAssertions.run_assertions(response, nothing) to be []
    expect ApiAssertions.run_assertions(response, "no") to be []
end
test "format: pretty_json indents records and lists"
    import ApiFormat
    set value to {ok: yes, items: [{name: "alpha"}], count: 2}
    set expected to "{\n  \"ok\": true,\n  \"items\": [\n    {\n      \"name\": \"alpha\"\n    }\n  ],\n  \"count\": 2\n}"
    expect ApiFormat.pretty_json(value, 0) to be expected
    expect ApiFormat.pretty_json({}, 0) to be "{}"
    expect ApiFormat.pretty_json([], 0) to be "[]"
    expect ApiFormat.pretty_json("x", 0) to be "\"x\""
    expect ApiFormat.pretty_json(3, 0) to be "3"
end
test "format: format_body pretty prints JSON and leaves text alone"
    import ApiFormat
    expect ApiFormat.format_body("{\"a\": 1}") to be "{\n  \"a\": 1\n}"
    expect ApiFormat.format_body("plain text") to be "plain text"
    expect ApiFormat.format_body("") to be ""
    expect ApiFormat.format_body("3") to be "3"
end
test "format: render_value quotes text and serializes records"
    import ApiFormat
    expect ApiFormat.render_value("hi") to be "\"hi\""
    expect ApiFormat.render_value(3) to be "3"
    expect ApiFormat.render_value(yes) to be "true"
    expect ApiFormat.render_value(nothing) to be "null"
    expect ApiFormat.render_value([1, 2]) to be "[1, 2]"
end
test "format: format_report shows requests assertions and summary"
    import ApiFormat
    set report to {name: "demo", requests: [{ok: yes, request: {method: "GET", url: "http://example.test/text", body: nothing}, response: {ok: yes, body: "hello", error: nothing}, assertions: [{path: "body", operator: "contains", expected: "ell", passed: yes, message: ""}]}, {ok: no, request: {method: "GET", url: "http://example.test/bad", body: nothing}, response: {ok: no, body: "", error: "connection refused"}, assertions: [{path: "body", operator: "equals", expected: "ok", passed: no, message: "expected \"ok\" but got \"\""}]}], total_requests: 2, passed_requests: 1, failed_requests: 1, total_assertions: 2, passed_assertions: 1, failed_assertions: 1, ok: no}
    set rendered to ApiFormat.format_report(report)
    expect contains(rendered, "API Tester: demo") to be yes
    expect contains(rendered, "PASS GET http://example.test/text") to be yes
    expect contains(rendered, "FAIL GET http://example.test/bad") to be yes
    expect contains(rendered, "transport error: connection refused") to be yes
    expect contains(rendered, "PASS body contains \"ell\"") to be yes
    expect contains(rendered, "FAIL body equals \"ok\"") to be yes
    expect contains(rendered, "Requests: 1/2 passed") to be yes
    expect contains(rendered, "Assertions: 1/2 passed") to be yes
    expect contains(rendered, "Result: FAIL") to be yes
end
test "tester: parse_arguments reads a suite file and json flag"
    import ApiTester
    set parsed to ApiTester.parse_arguments(["suite.json", "--json"])
    expect parsed.error is nothing to be yes
    expect parsed.suite_path to be "suite.json"
    expect parsed.json to be yes
    expect parsed.help to be no
end
test "tester: parse_arguments reads a direct request and assertions"
    import ApiTester
    set parsed to ApiTester.parse_arguments(["--url", "http://example.test/post", "--method", "POST", "--data", "payload", "--assert", "body", "equals", "echo:payload"])
    expect parsed.error is nothing to be yes
    expect parsed.url to be "http://example.test/post"
    expect parsed.method to be "POST"
    expect parsed.data to be "payload"
    expect length(parsed.assertions) to be 1
    expect parsed.assertions[0].path to be "body"
    expect parsed.assertions[0].operator to be "equals"
    expect parsed.assertions[0].value to be "echo:payload"
    set inline to ApiTester.parse_arguments(["--url=http://example.test/text", "--method=GET"])
    expect inline.url to be "http://example.test/text"
    expect inline.method to be "GET"
end
test "tester: parse_arguments reports help and invalid usage"
    import ApiTester
    expect ApiTester.parse_arguments(["--help"]).help to be yes
    expect ApiTester.parse_arguments([]).error to be "provide a suite file or --url."
    expect ApiTester.parse_arguments(["suite.json", "--url", "http://x"]).error to be "use either a suite file or --url, not both."
    expect contains(ApiTester.parse_arguments(["--url"]).error, "--url needs a value") to be yes
    expect contains(ApiTester.parse_arguments(["--method"]).error, "--method needs a value") to be yes
    expect contains(ApiTester.parse_arguments(["--data"]).error, "--data needs a value") to be yes
    expect contains(ApiTester.parse_arguments(["--assert", "a", "b"]).error, "--assert needs") to be yes
    expect contains(ApiTester.parse_arguments(["--wat"]).error, "Unknown option") to be yes
    expect contains(ApiTester.parse_arguments(["a", "b"]).error, "Unexpected argument") to be yes
end
test "tester: run_suite passes assertions and formats a report"
    import ApiRequests
    import ApiAssertions
    import ApiFormat
    import ApiTester
    import ApiTesterFixtures
    set suite to {name: "demo", requests: [{name: "json", method: "GET", url: "http://example.test/json", body: nothing, assertions: [{path: "json.ok", operator: "equals", value: yes}, {path: "json.items[0].name", operator: "equals", value: "alpha"}, {path: "json.count", operator: "greater than", value: 1}, {path: "json.items", operator: "length equals", value: 2}, {path: "json.items[1].name", operator: "contains", value: "et"}, {path: "json.missing", operator: "missing"}, {path: "json.ok", operator: "type is", value: "boolean"}, {path: "json", operator: "json equals", value: "{\"ok\": true, \"items\": [{\"name\": \"alpha\"}, {\"name\": \"beta\"}], \"count\": 2}"}]}, {name: "post", method: "POST", url: "http://example.test/post", body: "payload", assertions: [{path: "body", operator: "equals", value: "echo:payload"}]}, {name: "text", method: "GET", url: "http://example.test/text", body: nothing, assertions: [{path: "body", operator: "contains", value: "hello"}, {path: "body", operator: "starts with", value: "hello"}, {path: "body", operator: "ends with", value: "world"}, {path: "body", operator: "matches", value: "^hello [a-z]+$"}, {path: "body.length", operator: "equals", value: 11}]}]}
    set report to ApiTesterFixtures.run_suite_sample(suite)
    expect report.ok to be yes
    expect report.total_requests to be 3
    expect report.passed_requests to be 3
    expect report.failed_requests to be 0
    expect report.total_assertions to be 14
    expect report.passed_assertions to be 14
    expect report.failed_assertions to be 0
    set rendered to ApiFormat.format_report(report)
    expect contains(rendered, "Result: PASS") to be yes
    expect contains(rendered, "Requests: 3/3 passed") to be yes
    expect contains(rendered, "Assertions: 14/14 passed") to be yes
end
test "tester: run_suite reports assertion failures and transport errors"
    import ApiRequests
    import ApiAssertions
    import ApiTester
    import ApiTesterFixtures
    set failing to {name: "fail", requests: [{name: "wrong", method: "GET", url: "http://example.test/text", body: nothing, assertions: [{path: "body", operator: "equals", value: "nope"}]}]}
    set report to ApiTesterFixtures.run_suite_sample(failing)
    expect report.ok to be no
    expect report.failed_requests to be 1
    expect report.failed_assertions to be 1
    expect report.requests[0].response.body to be "hello world"
    set broken to {name: "broken", requests: [{name: "error", method: "GET", url: "http://example.test/error", body: nothing, assertions: []}]}
    set broken_report to ApiTesterFixtures.run_suite_sample(broken)
    expect broken_report.ok to be no
    expect broken_report.failed_requests to be 1
    expect broken_report.total_assertions to be 0
    expect broken_report.requests[0].response.error to be "connection refused"
end
test "tester: a suite file runs end to end and produces JSON"
    import ApiRequests
    import ApiAssertions
    import ApiTester
    import ApiTesterFixtures
    set path to "tests/.api_tester_integration.json"
    set raw to {name: "integration", requests: [{name: "text", url: "http://example.test/text", assertions: [{path: "body", operator: "contains", value: "world"}]}, {name: "post", method: "POST", url: "http://example.test/post", body: "payload", assertions: [{path: "body", operator: "equals", value: "echo:payload"}]}]}
    files.write(path, json.stringify(raw))
    set loaded to ApiRequests.load_suite(path)
    expect loaded.ok to be yes
    set report to ApiTesterFixtures.run_suite_sample(loaded.suite)
    expect report.ok to be yes
    expect report.total_requests to be 2
    expect report.total_assertions to be 2
    set encoded to json.stringify(report)
    expect contains(encoded, "\"name\": \"integration\"") to be yes
    expect contains(encoded, "\"ok\": true") to be yes
    files.delete(path)
end
test "tester: usage names every option and the core limitation"
    import ApiTester
    set help to ApiTester.usage()
    expect contains(help, "api_tester") to be yes
    set documented_options to ["--url", "--method", "--data", "-d", "--assert", "--json", "--format", "--output", "-o", "--history", "--baseline", "--update-baseline", "--retries", "--retry", "--retry-delay", "--concurrency", "--workers", "--max-requests", "--filter", "--tag", "--fail-fast", "--dry-run", "--list", "--quiet", "--version", "-V", "--help", "-h", "--"]
    for each documented_option in documented_options
        expect contains(help, documented_option) to be yes
    end
    expect contains(help, "status codes") to be yes
end

test "tester: production runner executes assertions and reports typoed operators"
    import ApiRunner
    import ApiRequests
    import ApiTesterFixtures
    set parsed_suite to ApiRequests.parse_suite({name: "production", requests: [{name: "text", url: "http://example.test/text", assertions: [{path: "body", operator: "contains", value: "world"}]}, {name: "json", url: "http://example.test/json", assertions: [{path: "json.items[0].name", operator: "equals", value: "alpha"}]}]})
    set suite to parsed_suite.suite
    set report to ApiTesterFixtures.run_suite_options(suite, {retries: 0}, nothing)
    expect report.ok to be yes
    expect report.total_requests to be 2
    expect report.total_assertions to be 2
    expect report.passed_assertions to be 2
    set parsed_typoid to ApiRequests.parse_suite({name: "typo", requests: [{name: "text", url: "http://example.test/text", assertions: [{path: "body", operator: "contians", value: "world"}]}]})
    set typoed to parsed_typoid.suite
    set failed to ApiTesterFixtures.run_suite_options(typoed, {retries: 0}, nothing)
    expect failed.ok to be no
    expect failed.failed_assertions to be 1
    expect contains(failed.requests[0].assertions[0].message, "unknown operator") to be yes
end
