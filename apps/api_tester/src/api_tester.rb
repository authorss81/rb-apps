import ApiRequests
import ApiAssertions
import ApiFormat
module ApiTester
    to live_transport(lt_request)
        import ApiRequests
        give back ApiRequests.default_transport(lt_request)
    end
    to run_suite(rs_suite, rs_transport)
        import ApiRequests
        import ApiAssertions
        set rs_entries to []
        set rs_total_assertions to 0
        set rs_passed_assertions to 0
        set rs_failed_assertions to 0
        set rs_passed_requests to 0
        set rs_failed_requests to 0
        for each rs_request in rs_suite.requests
            set rs_response to ApiRequests.execute(rs_request, rs_transport)
            set rs_assertion_results to ApiAssertions.run_assertions(rs_response, rs_request.assertions)
            set rs_entry_passed to 0
            set rs_entry_failed to 0
            for each rs_assertion in rs_assertion_results
                set rs_total_assertions to rs_total_assertions + 1
                if rs_assertion.passed is yes then
                    set rs_passed_assertions to rs_passed_assertions + 1
                    set rs_entry_passed to rs_entry_passed + 1
                else
                    set rs_failed_assertions to rs_failed_assertions + 1
                    set rs_entry_failed to rs_entry_failed + 1
                end
            end
            set rs_entry_ok to rs_response.ok
            if rs_entry_failed > 0 then
                set rs_entry_ok to no
            end
            if rs_entry_ok is yes then
                set rs_passed_requests to rs_passed_requests + 1
            else
                set rs_failed_requests to rs_failed_requests + 1
            end
            append("rs_entries", {name: rs_request.name, request: rs_request, response: rs_response, assertions: rs_assertion_results, passed: rs_entry_passed, failed: rs_entry_failed, ok: rs_entry_ok})
        end
        set rs_ok to no
        if rs_failed_requests is 0 then
            set rs_ok to yes
        end
        give back {name: rs_suite.name, requests: rs_entries, total_requests: length(rs_entries), passed_requests: rs_passed_requests, failed_requests: rs_failed_requests, total_assertions: rs_total_assertions, passed_assertions: rs_passed_assertions, failed_assertions: rs_failed_assertions, ok: rs_ok}
    end
    to usage()
        set us_lines to ["api_tester - run HTTP requests, format responses and check assertions", "", "Usage:", "  rb run src/api_tester.rb <suite.json> [--json]", "  rb run src/api_tester.rb --url URL [options]", "", "Options:", "  --url URL              request a single URL with GET", "  --method METHOD        GET or POST (default GET)", "  --data BODY            request body for POST", "  --assert PATH OP VALUE add an assertion; repeatable", "  --json                 print the report as JSON", "  --help                 show this help", "", "Suite files are JSON objects with a name and a requests list.", "Each request has name, method, url, body and assertions fields.", "Assertion paths may be body, json, json.items[0].name or body.length.", "Operators include equals, not equals, contains, starts with, ends with,", "matches, greater than, less than, length equals, empty, exists, type is", "and json equals.", "", "The Redblue network API returns only the response body, so status codes", "and headers cannot be inspected; see docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md."]
        give back join(us_lines, "\n")
    end
    to parse_arguments(pa_arguments)
        set pa_result to {suite_path: nothing, url: nothing, method: "GET", data: nothing, assertions: [], json: no, help: no, error: nothing}
        set pa_assertions to []
        set pa_i to 0
        while pa_i < length(pa_arguments)
            set pa_arg to pa_arguments[pa_i]
            if pa_arg is "--help" or pa_arg is "-h" then
                set pa_result.help to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--json" then
                set pa_result.json to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--url" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--url needs a value."
                    give back pa_result
                end
                set pa_result.url to pa_arguments[pa_i]
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--url=") then
                set pa_result.url to text.slice(pa_arg, 6, length(pa_arg) - 6)
                set pa_i to pa_i + 1
            else if pa_arg is "--method" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--method needs a value."
                    give back pa_result
                end
                set pa_result.method to pa_arguments[pa_i]
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--method=") then
                set pa_result.method to text.slice(pa_arg, 9, length(pa_arg) - 9)
                set pa_i to pa_i + 1
            else if pa_arg is "--data" or pa_arg is "-d" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--data needs a value."
                    give back pa_result
                end
                set pa_result.data to pa_arguments[pa_i]
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--data=") then
                set pa_result.data to text.slice(pa_arg, 7, length(pa_arg) - 7)
                set pa_i to pa_i + 1
            else if pa_arg is "--assert" then
                if pa_i + 3 >= length(pa_arguments) then
                    set pa_result.error to "--assert needs a path, an operator and a value."
                    give back pa_result
                end
                append("pa_assertions", {path: pa_arguments[pa_i + 1], operator: pa_arguments[pa_i + 2], value: pa_arguments[pa_i + 3]})
                set pa_i to pa_i + 4
            else if starts_with(pa_arg, "-") and pa_arg is not "-" then
                set pa_result.error to "Unknown option: " + pa_arg
                give back pa_result
            else if pa_result.suite_path is nothing then
                set pa_result.suite_path to pa_arg
                set pa_i to pa_i + 1
            else
                set pa_result.error to "Unexpected argument: " + pa_arg
                give back pa_result
            end
        end
        set pa_result.assertions to pa_assertions
        if pa_result.help is yes then
            give back pa_result
        end
        if pa_result.suite_path is nothing and pa_result.url is nothing then
            set pa_result.error to "provide a suite file or --url."
            give back pa_result
        end
        if pa_result.suite_path is not nothing and pa_result.url is not nothing then
            set pa_result.error to "use either a suite file or --url, not both."
            give back pa_result
        end
        give back pa_result
    end
    to main(ma_arguments)
        import ApiRequests
        import ApiAssertions
        import ApiFormat
        set ma_parsed to parse_arguments(ma_arguments)
        if ma_parsed.help is yes then
            say usage()
            give back nothing
        end
        if ma_parsed.error is not nothing then
            console.error("Error: " + to_text(ma_parsed.error))
            console.error(usage())
            give back nothing
        end
        set ma_built to nothing
        if ma_parsed.suite_path is not nothing then
            set ma_built to ApiRequests.load_suite(ma_parsed.suite_path)
        else
            set ma_raw to {name: "direct request", method: ma_parsed.method, url: ma_parsed.url, body: ma_parsed.data, assertions: ma_parsed.assertions}
            set ma_built to ApiRequests.parse_suite(ma_raw)
        end
        if ma_built.ok is no then
            console.error("Error: " + to_text(ma_built.error))
            give back nothing
        end
        set ma_report to run_suite(ma_built.suite, live_transport)
        if ma_parsed.json is yes then
            say json.stringify(ma_report)
        else
            say ApiFormat.format_report(ma_report)
        end
        give back nothing
    end
    export all
end
ApiTester.main(sys.argv())
