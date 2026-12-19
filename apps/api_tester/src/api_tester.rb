import ApiRequests
import ApiAssertions
import ApiFormat
import ApiRunner
import ApiState
module ApiTester
    constant API_TESTER_VERSION to "0.2.0"
    to live_transport(lt_request)
        import ApiRequests
        give back ApiRequests.default_transport(lt_request)
    end
    to sleep_for(sf_seconds)
        if is_number(sf_seconds) then
            if sf_seconds > 0 then
                time.sleep(sf_seconds)
            end
        end
        give back nothing
    end
    to diagnostic_text(dt_text)
        import ApiFormat
        give back ApiFormat.sanitize_text(to_text(dt_text))
    end
    to run_suite(rs_suite, rs_transport)
        import ApiRunner
        give back ApiRunner.run_suite(rs_suite, rs_transport, {}, nothing)
    end
    to run_suite_with_options(rso_suite, rso_transport, rso_options, rso_sleeper)
        import ApiRunner
        give back ApiRunner.run_suite(rso_suite, rso_transport, rso_options, rso_sleeper)
    end
    to usage()
        set us_lines to ["api_tester - run HTTP requests, format responses and check assertions", "", "Usage:", "  rb run src/api_tester.rb <suite.json> [options]", "  rb run src/api_tester.rb --url URL [options]", "", "Options:", "  --url URL              request a single URL with GET", "  --method METHOD        GET or POST (default GET)", "  --data BODY, -d BODY   request body for POST", "  --assert PATH OP VALUE add an assertion; repeatable", "  --json                 print the report as JSON", "  --format FORMAT        text, json, tap or junit (default text)", "  --output PATH, -o PATH write output (report or action) to PATH", "  --history PATH         append this run to a checksummed history", "  --history-limit N      keep the newest N history entries (default 200)", "  --repair-history       drop corrupt history lines before appending", "  --history-clear        remove all history entries and the backup copy", "  --history-summary      print history statistics without running", "  --history-export       export history entries as JSONL (or JSON with --format json)", "  --history-verify       check history checksums and size limits without writing", "  --history-import PATH  merge exported (JSONL or JSON array) entries into history", "  --baseline PATH        compare this run with a saved baseline", "  --update-baseline      save this run as the baseline after comparing",
        "  --redact-urls          hide URL credentials, query values and fragments", "  --fail-on-regression   fail when --baseline reports a regression", "  --fail-on-baseline-change  fail when --baseline gains, loses or fixes requests", "  --retries N, --retry N retry failed requests up to N times", "  --retry-delay SECONDS  delay between retries (default 0)", "  --concurrency N, --workers N  bound the request batch size (default 1)", "  --max-requests N       run at most N selected requests", "  --filter TEXT          only run requests matching name or URL", "  --tag TAG              only run requests with this tag", "  --fail-fast            stop after the first failing request", "  --max-failures N       stop after N failed requests (default unlimited)", "  --fail-empty           fail when no requests are selected", "  --dry-run              list the execution plan without requests", "  --list                 list suite requests without running", "  --quiet                print only the final result line", "  --version, -V          show the version", "  --help, -h             show this help", "", "Suite files are JSON objects with a name and a requests list.", "Each request has name, method, url, body, tags, retries, retry_delay", "and assertions fields.", "Assertion paths may be body, json, json.items[0].name or body.length.", "Operators include equals, not equals, contains, starts with, ends with,", "matches, not matches, in, not in, greater than, less than, length equals,", "empty, exists, type is and json equals.", "", "The Redblue network API returns only the response body, so status codes", "and headers cannot be inspected; see docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md."]
        give back join(us_lines, "\n")
    end
    to parse_count(pc_value, pc_name, pc_min, pc_max)
        if is_text(pc_value) is no then
            give back {ok: no, value: 0, error: pc_name + " must be a whole number."}
        end
        set pc_clean to trim(pc_value)
        if regex.is_match(pc_clean, "^[0-9]+$") is no then
            give back {ok: no, value: 0, error: pc_name + " must be a whole number."}
        end
        set pc_number to nothing
        try
            set pc_number to to_number(pc_clean)
        catch pc_error
            give back {ok: no, value: 0, error: pc_name + " must be a whole number."}
        end
        if pc_number < pc_min or pc_number > pc_max then
            give back {ok: no, value: 0, error: pc_name + " must be between " + to_text(pc_min) + " and " + to_text(pc_max) + "."}
        end
        give back {ok: yes, value: pc_number, error: nothing}
    end
    to parse_decimal(pd_value, pd_name, pd_min, pd_max)
        if is_text(pd_value) is no then
            give back {ok: no, value: 0, error: pd_name + " must be a number."}
        end
        set pd_clean to trim(pd_value)
        if regex.is_match(pd_clean, "^[0-9]+(\\.[0-9]+)?$") is no then
            give back {ok: no, value: 0, error: pd_name + " must be a number."}
        end
        set pd_number to nothing
        try
            set pd_number to to_number(pd_clean)
        catch pd_error
            give back {ok: no, value: 0, error: pd_name + " must be a number."}
        end
        if pd_number < pd_min or pd_number > pd_max then
            give back {ok: no, value: 0, error: pd_name + " must be between " + to_text(pd_min) + " and " + to_text(pd_max) + "."}
        end
        give back {ok: yes, value: pd_number, error: nothing}
    end
    to valid_format(vf_value)
        set vf_text to lowercase(trim(to_text(vf_value)))
        if vf_text is "text" or vf_text is "json" or vf_text is "tap" or vf_text is "junit" then
            give back yes
        end
        give back no
    end
    to parse_arguments(pa_arguments)
        if is_list(pa_arguments) is no then
            set pa_arguments to []
        end
        set pa_result to {suite_path: nothing, url: nothing, method: "GET", method_set: no, data: nothing, data_set: no, assertions: [], json: no, help: no, version: no, output: nothing, format: "text", history: nothing, history_limit: 200, history_limit_set: no, repair_history: no, history_clear: no, history_summary: no, history_export: no, history_verify: no, history_import: nothing, baseline: nothing, update_baseline: no, fail_on_regression: no, fail_on_baseline_change: no, redact_urls: no, retries: 0, retry_delay: 0, concurrency: 1, fail_fast: no, fail_empty: no, dry_run: no, filter: "", tag: "", max_requests: 0, max_failures: 0, list: no, quiet: no, error: nothing}
        set pa_assertions to []
        set pa_i to 0
        set pa_end_options to no
        while pa_i < length(pa_arguments)
            set pa_arg to pa_arguments[pa_i]
            if is_text(pa_arg) is no then
                set pa_result.error to "Unexpected argument: " + to_text(pa_arg)
                give back pa_result
            end
            if pa_end_options is yes then
                if pa_result.suite_path is nothing then
                    set pa_result.suite_path to pa_arg
                    set pa_i to pa_i + 1
                else
                    set pa_result.error to "Unexpected argument: " + pa_arg
                    give back pa_result
                end
            else if pa_arg is "--" then
                set pa_end_options to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--help" or pa_arg is "-h" then
                set pa_result.help to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--version" or pa_arg is "-V" then
                set pa_result.version to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--json" then
                set pa_result.json to yes
                set pa_result.format to "json"
                set pa_i to pa_i + 1
            else if pa_arg is "--quiet" then
                set pa_result.quiet to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--list" then
                set pa_result.list to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--fail-fast" then
                set pa_result.fail_fast to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--max-failures" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--max-failures needs a value."
                    give back pa_result
                end
                set pa_parsed to parse_count(pa_arguments[pa_i], "max failures", 1, 100000)
                if pa_parsed.ok is no then
                    set pa_result.error to pa_parsed.error
                    give back pa_result
                end
                set pa_result.max_failures to pa_parsed.value
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--max-failures=") then
                set pa_parsed to parse_count(text.slice(pa_arg, 15, length(pa_arg) - 15), "max failures", 1, 100000)
                if pa_parsed.ok is no then
                    set pa_result.error to pa_parsed.error
                    give back pa_result
                end
                set pa_result.max_failures to pa_parsed.value
                set pa_i to pa_i + 1
            else if pa_arg is "--fail-empty" or pa_arg is "--fail-on-empty" then
                set pa_result.fail_empty to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--fail-on-regression" or pa_arg is "--fail-regressions" then
                set pa_result.fail_on_regression to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--fail-on-baseline-change" or pa_arg is "--strict-baseline" then
                set pa_result.fail_on_baseline_change to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--history-clear" or pa_arg is "--clear-history" then
                set pa_result.history_clear to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--repair-history" then
                set pa_result.repair_history to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--history-summary" or pa_arg is "--history-report" then
                set pa_result.history_summary to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--history-export" or pa_arg is "--export-history" then
                set pa_result.history_export to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--history-verify" or pa_arg is "--verify-history" then
                set pa_result.history_verify to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--history-import" or pa_arg is "--import-history" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--history-import needs a value."
                    give back pa_result
                end
                set pa_result.history_import to pa_arguments[pa_i]
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--history-import=") then
                set pa_result.history_import to text.slice(pa_arg, 17, length(pa_arg) - 17)
                set pa_i to pa_i + 1
            else if pa_arg is "--dry-run" then
                set pa_result.dry_run to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--update-baseline" then
                set pa_result.update_baseline to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--redact-urls" or pa_arg is "--redact" then
                set pa_result.redact_urls to yes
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
                set pa_result.method_set to yes
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--method=") then
                set pa_result.method to text.slice(pa_arg, 9, length(pa_arg) - 9)
                set pa_result.method_set to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--data" or pa_arg is "-d" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--data needs a value."
                    give back pa_result
                end
                set pa_result.data to pa_arguments[pa_i]
                set pa_result.data_set to yes
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--data=") then
                set pa_result.data to text.slice(pa_arg, 7, length(pa_arg) - 7)
                set pa_result.data_set to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--assert" then
                if pa_i + 3 >= length(pa_arguments) then
                    set pa_result.error to "--assert needs a path, an operator and a value."
                    give back pa_result
                end
                append("pa_assertions", {path: pa_arguments[pa_i + 1], operator: pa_arguments[pa_i + 2], value: pa_arguments[pa_i + 3]})
                set pa_i to pa_i + 4
            else if pa_arg is "--format" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--format needs a value."
                    give back pa_result
                end
                if valid_format(pa_arguments[pa_i]) is no then
                    set pa_result.error to "--format must be text, json, tap or junit."
                    give back pa_result
                end
                set pa_result.format to lowercase(trim(pa_arguments[pa_i]))
                set pa_result.json to no
                if pa_result.format is "json" then
                    set pa_result.json to yes
                end
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--format=") then
                set pa_format_value to text.slice(pa_arg, 9, length(pa_arg) - 9)
                if valid_format(pa_format_value) is no then
                    set pa_result.error to "--format must be text, json, tap or junit."
                    give back pa_result
                end
                set pa_result.format to lowercase(trim(pa_format_value))
                set pa_result.json to no
                if pa_result.format is "json" then
                    set pa_result.json to yes
                end
                set pa_i to pa_i + 1
            else if pa_arg is "--output" or pa_arg is "-o" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--output needs a value."
                    give back pa_result
                end
                set pa_result.output to pa_arguments[pa_i]
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--output=") then
                set pa_result.output to text.slice(pa_arg, 9, length(pa_arg) - 9)
                set pa_i to pa_i + 1
            else if pa_arg is "--history" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--history needs a value."
                    give back pa_result
                end
                set pa_result.history to pa_arguments[pa_i]
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--history=") then
                set pa_result.history to text.slice(pa_arg, 10, length(pa_arg) - 10)
                set pa_i to pa_i + 1
            else if pa_arg is "--history-limit" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--history-limit needs a value."
                    give back pa_result
                end
                set pa_parsed to parse_count(pa_arguments[pa_i], "history limit", 1, 5000)
                if pa_parsed.ok is no then
                    set pa_result.error to pa_parsed.error
                    give back pa_result
                end
                set pa_result.history_limit to pa_parsed.value
                set pa_result.history_limit_set to yes
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--history-limit=") then
                set pa_parsed to parse_count(text.slice(pa_arg, 16, length(pa_arg) - 16), "history limit", 1, 5000)
                if pa_parsed.ok is no then
                    set pa_result.error to pa_parsed.error
                    give back pa_result
                end
                set pa_result.history_limit to pa_parsed.value
                set pa_result.history_limit_set to yes
                set pa_i to pa_i + 1
            else if pa_arg is "--baseline" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--baseline needs a value."
                    give back pa_result
                end
                set pa_result.baseline to pa_arguments[pa_i]
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--baseline=") then
                set pa_result.baseline to text.slice(pa_arg, 11, length(pa_arg) - 11)
                set pa_i to pa_i + 1
            else if pa_arg is "--retries" or pa_arg is "--retry" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--retries needs a value."
                    give back pa_result
                end
                set pa_parsed to parse_count(pa_arguments[pa_i], "retries", 0, 10)
                if pa_parsed.ok is no then
                    set pa_result.error to pa_parsed.error
                    give back pa_result
                end
                set pa_result.retries to pa_parsed.value
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--retries=") then
                set pa_parsed to parse_count(text.slice(pa_arg, 10, length(pa_arg) - 10), "retries", 0, 10)
                if pa_parsed.ok is no then
                    set pa_result.error to pa_parsed.error
                    give back pa_result
                end
                set pa_result.retries to pa_parsed.value
                set pa_i to pa_i + 1
            else if pa_arg is "--retry-delay" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--retry-delay needs a value."
                    give back pa_result
                end
                set pa_parsed to parse_decimal(pa_arguments[pa_i], "retry delay", 0, 60)
                if pa_parsed.ok is no then
                    set pa_result.error to pa_parsed.error
                    give back pa_result
                end
                set pa_result.retry_delay to pa_parsed.value
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--retry-delay=") then
                set pa_parsed to parse_decimal(text.slice(pa_arg, 14, length(pa_arg) - 14), "retry delay", 0, 60)
                if pa_parsed.ok is no then
                    set pa_result.error to pa_parsed.error
                    give back pa_result
                end
                set pa_result.retry_delay to pa_parsed.value
                set pa_i to pa_i + 1
            else if pa_arg is "--concurrency" or pa_arg is "--workers" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--concurrency needs a value."
                    give back pa_result
                end
                set pa_parsed to parse_count(pa_arguments[pa_i], "concurrency", 1, 64)
                if pa_parsed.ok is no then
                    set pa_result.error to pa_parsed.error
                    give back pa_result
                end
                set pa_result.concurrency to pa_parsed.value
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--concurrency=") then
                set pa_parsed to parse_count(text.slice(pa_arg, 14, length(pa_arg) - 14), "concurrency", 1, 64)
                if pa_parsed.ok is no then
                    set pa_result.error to pa_parsed.error
                    give back pa_result
                end
                set pa_result.concurrency to pa_parsed.value
                set pa_i to pa_i + 1
            else if pa_arg is "--max-requests" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--max-requests needs a value."
                    give back pa_result
                end
                set pa_parsed to parse_count(pa_arguments[pa_i], "max requests", 1, 100000)
                if pa_parsed.ok is no then
                    set pa_result.error to pa_parsed.error
                    give back pa_result
                end
                set pa_result.max_requests to pa_parsed.value
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--max-requests=") then
                set pa_parsed to parse_count(text.slice(pa_arg, 15, length(pa_arg) - 15), "max requests", 1, 100000)
                if pa_parsed.ok is no then
                    set pa_result.error to pa_parsed.error
                    give back pa_result
                end
                set pa_result.max_requests to pa_parsed.value
                set pa_i to pa_i + 1
            else if pa_arg is "--filter" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--filter needs a value."
                    give back pa_result
                end
                set pa_result.filter to pa_arguments[pa_i]
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--filter=") then
                set pa_result.filter to text.slice(pa_arg, 9, length(pa_arg) - 9)
                set pa_i to pa_i + 1
            else if pa_arg is "--tag" then
                set pa_i to pa_i + 1
                if pa_i >= length(pa_arguments) then
                    set pa_result.error to "--tag needs a value."
                    give back pa_result
                end
                set pa_result.tag to pa_arguments[pa_i]
                set pa_i to pa_i + 1
            else if starts_with(pa_arg, "--tag=") then
                set pa_result.tag to text.slice(pa_arg, 6, length(pa_arg) - 6)
                set pa_i to pa_i + 1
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
        if pa_result.version is yes then
            give back pa_result
        end
        if pa_result.update_baseline is yes and pa_result.baseline is nothing then
            set pa_result.error to "--update-baseline needs --baseline."
            give back pa_result
        end
        if pa_result.repair_history is yes and pa_result.history is nothing then
            set pa_result.error to "--repair-history needs --history."
            give back pa_result
        end
        if pa_result.history_clear is yes and pa_result.history is nothing then
            set pa_result.error to "--history-clear needs --history."
            give back pa_result
        end
        if pa_result.history_clear is yes and pa_result.repair_history is yes then
            set pa_result.error to "use either --history-clear or --repair-history, not both."
            give back pa_result
        end
        if pa_result.history_clear is yes and pa_result.history_summary is yes then
            set pa_result.error to "use --history-clear without --history-summary."
            give back pa_result
        end
        if pa_result.history_clear is yes and (pa_result.suite_path is not nothing or pa_result.url is not nothing) then
            set pa_result.error to "use --history-clear without a suite file or --url."
            give back pa_result
        end
        if pa_result.fail_on_regression is yes and pa_result.baseline is nothing then
            set pa_result.error to "--fail-on-regression needs --baseline."
            give back pa_result
        end
        if pa_result.fail_on_baseline_change is yes and pa_result.baseline is nothing then
            set pa_result.error to "--fail-on-baseline-change needs --baseline."
            give back pa_result
        end
        if pa_result.history_limit_set is yes and pa_result.history is nothing then
            set pa_result.error to "--history-limit needs --history."
            give back pa_result
        end
        if pa_result.history_summary is yes and pa_result.history is nothing then
            set pa_result.error to "--history-summary needs --history."
            give back pa_result
        end
        if pa_result.history_summary is yes and (pa_result.suite_path is not nothing or pa_result.url is not nothing) then
            set pa_result.error to "use --history-summary without a suite file or --url."
            give back pa_result
        end
        if pa_result.history_export is yes and pa_result.history is nothing then
            set pa_result.error to "--history-export needs --history."
            give back pa_result
        end
        if pa_result.history_verify is yes and pa_result.history is nothing then
            set pa_result.error to "--history-verify needs --history."
            give back pa_result
        end
        if pa_result.history_export is yes and (pa_result.suite_path is not nothing or pa_result.url is not nothing) then
            set pa_result.error to "use --history-export without a suite file or --url."
            give back pa_result
        end
        if pa_result.history_verify is yes and (pa_result.suite_path is not nothing or pa_result.url is not nothing) then
            set pa_result.error to "use --history-verify without a suite file or --url."
            give back pa_result
        end
        if pa_result.history_export is yes and (pa_result.history_summary is yes or pa_result.history_clear is yes or pa_result.repair_history is yes or pa_result.history_verify is yes or pa_result.history_import is not nothing) then
            set pa_result.error to "use --history-export as the only history action."
            give back pa_result
        end
        if pa_result.history_verify is yes and (pa_result.history_summary is yes or pa_result.history_clear is yes or pa_result.repair_history is yes or pa_result.history_import is not nothing) then
            set pa_result.error to "use --history-verify as the only history action."
            give back pa_result
        end
        if pa_result.history_import is not nothing then
            if pa_result.history is nothing then
                set pa_result.error to "--history-import needs --history."
                give back pa_result
            end
            if pa_result.suite_path is not nothing or pa_result.url is not nothing then
                set pa_result.error to "use --history-import without a suite file or --url."
                give back pa_result
            end
            if pa_result.history_summary is yes or pa_result.history_clear is yes or pa_result.repair_history is yes then
                set pa_result.error to "use --history-import as the only history action."
                give back pa_result
            end
            if trim(to_text(pa_result.history_import)) is "" then
                set pa_result.error to "--history-import needs a non-empty path."
                give back pa_result
            end
        end
        if pa_result.output is not nothing then
            if trim(to_text(pa_result.output)) is "" then
                set pa_result.error to "--output needs a non-empty path."
                give back pa_result
            end
        end
        if pa_result.history is not nothing then
            if trim(to_text(pa_result.history)) is "" then
                set pa_result.error to "--history needs a non-empty path."
                give back pa_result
            end
        end
        if pa_result.baseline is not nothing then
            if trim(to_text(pa_result.baseline)) is "" then
                set pa_result.error to "--baseline needs a non-empty path."
                give back pa_result
            end
        end
        set pa_repair_only to no
        if pa_result.repair_history is yes and pa_result.history is not nothing and pa_result.suite_path is nothing and pa_result.url is nothing and pa_result.history_summary is no and pa_result.history_export is no and pa_result.history_verify is no and pa_result.history_import is nothing then
            set pa_repair_only to yes
        end
        if pa_result.suite_path is nothing and pa_result.url is nothing and pa_result.history_summary is no and pa_repair_only is no and pa_result.history_clear is no and pa_result.history_export is no and pa_result.history_verify is no and pa_result.history_import is nothing then
            set pa_result.error to "provide a suite file or --url."
            give back pa_result
        end
        if pa_result.suite_path is not nothing and pa_result.url is not nothing then
            set pa_result.error to "use either a suite file or --url, not both."
            give back pa_result
        end
        if pa_result.suite_path is not nothing then
            if length(pa_result.assertions) > 0 then
                set pa_result.error to "use --assert only with --url."
                give back pa_result
            end
            if pa_result.method_set is yes then
                set pa_result.error to "use --method only with --url."
                give back pa_result
            end
            if pa_result.data_set is yes then
                set pa_result.error to "use --data only with --url."
                give back pa_result
            end
        end
        if pa_result.format is "json" then
            set pa_result.json to yes
        end
        give back pa_result
    end
    to warnings_add(wa_list, wa_item)
        set wa_out to []
        if is_list(wa_list) then
            for each wa_existing in wa_list
                append("wa_out", wa_existing)
            end
        end
        append("wa_out", wa_item)
        give back wa_out
    end
    to action_output(ao_result, ao_path, ao_text)
        import ApiState
        if ao_path is nothing then
            give back ao_result
        end
        set ao_content to to_text(ao_text)
        if ends_with(ao_content, "\n") is no then
            set ao_content to ao_content + "\n"
        end
        set ao_written to ApiState.atomic_write(ao_path, ao_content, "output")
        set ao_result.output_path to ao_path
        set ao_result.output_saved to no
        if ao_written.ok is yes then
            set ao_result.output_saved to yes
        else
            set ao_result.ok to no
            set ao_result.error to ao_written.error
            set ao_result.warnings to warnings_add(ao_result.warnings, to_text(ao_written.error))
        end
        give back ao_result
    end
    to format_result(fr_report, fr_format, fr_quiet, fr_comparison)
        import ApiFormat
        if fr_format is "json" then
            give back json.stringify(fr_report)
        end
        if fr_format is "tap" then
            give back ApiFormat.format_tap(fr_report)
        end
        if fr_format is "junit" then
            give back ApiFormat.format_junit(fr_report)
        end
        if fr_quiet is yes then
            if is_record(fr_report) then
                if fr_report.ok is yes then
                    give back "Result: PASS"
                end
            end
            give back "Result: FAIL"
        end
        set fr_text to ApiFormat.format_report(fr_report)
        if fr_comparison is not nothing then
            if is_record(fr_comparison) then
                if fr_comparison.ok is yes then
                    set fr_text to fr_text + "\n\n" + ApiFormat.format_comparison(fr_comparison)
                end
            end
        end
        give back fr_text
    end
    to path_alias_add(paa_list, paa_label, paa_path)
        set paa_out to []
        if is_list(paa_list) then
            for each paa_existing in paa_list
                append("paa_out", paa_existing)
            end
        end
        if is_text(paa_path) is no then
            give back paa_out
        end
        if trim(paa_path) is "" then
            give back paa_out
        end
        append("paa_out", {label: paa_label, path: trim(paa_path)})
        give back paa_out
    end
    to path_alias_error(pae_parsed)
        import ApiState
        set pae_paths to []
        set pae_paths to path_alias_add(pae_paths, "suite input", pae_parsed.suite_path)
        set pae_paths to path_alias_add(pae_paths, "--output", pae_parsed.output)
        set pae_paths to path_alias_add(pae_paths, "--history", pae_parsed.history)
        set pae_paths to path_alias_add(pae_paths, "--history-import source", pae_parsed.history_import)
        set pae_paths to path_alias_add(pae_paths, "--baseline", pae_parsed.baseline)
        if pae_parsed.output is not nothing then
            set pae_paths to path_alias_add(pae_paths, "--output backup", pae_parsed.output + ".bak")
            set pae_paths to path_alias_add(pae_paths, "--output temporary", pae_parsed.output + ".tmp")
        end
        if pae_parsed.history is not nothing then
            set pae_paths to path_alias_add(pae_paths, "--history backup", pae_parsed.history + ".bak")
            set pae_paths to path_alias_add(pae_paths, "--history temporary", pae_parsed.history + ".tmp")
            set pae_paths to path_alias_add(pae_paths, "--history lock", pae_parsed.history + ".lock")
            set pae_paths to path_alias_add(pae_paths, "--history lock backup", pae_parsed.history + ".lock.bak")
            set pae_paths to path_alias_add(pae_paths, "--history lock temporary", pae_parsed.history + ".lock.tmp")
        end
        if pae_parsed.baseline is not nothing then
            set pae_paths to path_alias_add(pae_paths, "--baseline backup", pae_parsed.baseline + ".bak")
            set pae_paths to path_alias_add(pae_paths, "--baseline temporary", pae_parsed.baseline + ".tmp")
        end
        set pae_i to 0
        while pae_i < length(pae_paths)
            set pae_j to pae_i + 1
            while pae_j < length(pae_paths)
                if ApiState.paths_alias(pae_paths[pae_i].path, pae_paths[pae_j].path) is yes then
                    give back "paths must be distinct: " + pae_paths[pae_i].label + " and " + pae_paths[pae_j].label + " refer to the same file."
                end
                set pae_j to pae_j + 1
            end
            set pae_i to pae_i + 1
        end
        give back nothing
    end
    to run_cli(rc_arguments, rc_transport, rc_sleeper)
        import ApiRequests
        import ApiFormat
        import ApiRunner
        import ApiState
        if is_list(rc_arguments) is no then
            set rc_arguments to []
        end
        set rc_result to {ok: no, action: "none", text: nothing, report: nothing, error: nothing, warnings: [], comparison: nothing, output_path: nothing, output_saved: no, history_path: nothing, history_appended: no, history_repaired: 0, history_repair: nothing, history_cleared: 0, history_clear: nothing, history_summary: nothing, history_export: nothing, history_verify: nothing, history_import: nothing, baseline_path: nothing, baseline_saved: no, baseline_recovery: nothing, regressed: no}
        set rc_parsed to parse_arguments(rc_arguments)
        if rc_parsed.help is yes then
            set rc_result.ok to yes
            set rc_result.action to "help"
            set rc_result.text to usage()
            give back rc_result
        end
        if rc_parsed.version is yes then
            set rc_result.ok to yes
            set rc_result.action to "version"
            set rc_result.text to "api_tester " + API_TESTER_VERSION
            give back rc_result
        end
        if rc_parsed.error is not nothing then
            set rc_result.error to rc_parsed.error
            give back rc_result
        end
        set rc_alias_error to path_alias_error(rc_parsed)
        if rc_alias_error is not nothing then
            set rc_result.error to rc_alias_error
            give back rc_result
        end
        if rc_parsed.history_clear is yes then
            set rc_cleared to ApiState.clear_history(rc_parsed.history)
            set rc_result.history_clear to rc_cleared
            set rc_result.history_path to rc_parsed.history
            set rc_result.history_cleared to rc_cleared.cleared
            if rc_cleared.ok is no then
                set rc_result.error to rc_cleared.error
                give back rc_result
            end
            set rc_result.ok to yes
            set rc_result.action to "clear-history"
            if rc_parsed.format is "json" then
                set rc_result.text to json.stringify(rc_cleared)
            else
                set rc_result.text to "History cleared: " + to_text(rc_cleared.cleared) + " entries removed"
            end
            set rc_result to action_output(rc_result, rc_parsed.output, rc_result.text)
            give back rc_result
        end
        if rc_parsed.history_summary is yes then
            if rc_parsed.repair_history is yes then
                set rc_summary_repair to ApiState.repair_history(rc_parsed.history)
                set rc_result.history_repair to rc_summary_repair
                if rc_summary_repair.ok is no then
                    set rc_result.error to rc_summary_repair.error
                    give back rc_result
                end
                set rc_result.history_repaired to rc_summary_repair.repaired
            end
            set rc_history_loaded to ApiState.load_history(rc_parsed.history)
            if rc_history_loaded.ok is no then
                set rc_result.error to rc_history_loaded.error
                give back rc_result
            end
            set rc_summary_entries to rc_history_loaded.entries
            set rc_summary_total to length(rc_summary_entries)
            set rc_summary_limit to 0
            if rc_parsed.history_limit_set is yes then
                set rc_summary_limit to rc_parsed.history_limit
                if length(rc_summary_entries) > rc_summary_limit then
                    set rc_summary_entries to ApiState.as_list_slice(rc_summary_entries, length(rc_summary_entries) - rc_summary_limit, rc_summary_limit)
                end
            end
            set rc_summary to ApiState.history_summary(rc_summary_entries)
            set rc_summary.total_entries to rc_summary_total
            set rc_summary.summarized_entries to length(rc_summary_entries)
            set rc_summary.limit to rc_summary_limit
            if rc_parsed.redact_urls is yes then
                set rc_summary to ApiState.redact_history_summary(rc_summary)
            end
            set rc_result.ok to yes
            set rc_result.action to "history"
            set rc_result.history_path to rc_parsed.history
            set rc_result.history_summary to rc_summary
            if rc_parsed.format is "json" then
                set rc_result.text to json.stringify(rc_summary)
            else
                set rc_result.text to ApiFormat.format_history_summary(rc_summary)
            end
            set rc_result to action_output(rc_result, rc_parsed.output, rc_result.text)
            give back rc_result
        end
        if rc_parsed.history_export is yes then
            set rc_export_loaded to ApiState.load_history(rc_parsed.history)
            if rc_export_loaded.ok is no then
                set rc_result.error to rc_export_loaded.error
                give back rc_result
            end
            set rc_export_entries to rc_export_loaded.entries
            set rc_export_total to length(rc_export_entries)
            set rc_export_limit to 0
            if rc_parsed.history_limit_set is yes then
                set rc_export_limit to rc_parsed.history_limit
                if length(rc_export_entries) > rc_export_limit then
                    set rc_export_entries to ApiState.as_list_slice(rc_export_entries, length(rc_export_entries) - rc_export_limit, rc_export_limit)
                end
            end
            if rc_parsed.redact_urls is yes then
                set rc_export_safe to []
                for each rc_export_entry in rc_export_entries
                    append("rc_export_safe", ApiState.redact_history_entry(rc_export_entry))
                end
                set rc_export_entries to rc_export_safe
            end
            set rc_export to {format: "jsonl", total_entries: rc_export_total, exported_entries: length(rc_export_entries), limit: rc_export_limit}
            if rc_parsed.format is "json" then
                set rc_export.format to "json"
                set rc_result.text to json.stringify(rc_export_entries)
            else
                set rc_export_lines to []
                for each rc_export_entry in rc_export_entries
                    append("rc_export_lines", ApiState.encode_history_line(rc_export_entry))
                end
                if length(rc_export_lines) is 0 then
                    set rc_result.text to ""
                else
                    set rc_result.text to join(rc_export_lines, "\n") + "\n"
                end
            end
            set rc_result.ok to yes
            set rc_result.action to "export-history"
            set rc_result.history_path to rc_parsed.history
            set rc_result.history_export to rc_export
            set rc_result to action_output(rc_result, rc_parsed.output, rc_result.text)
            give back rc_result
        end
        if rc_parsed.history_verify is yes then
            set rc_verified to ApiState.verify_history(rc_parsed.history)
            set rc_result.history_verify to rc_verified
            set rc_result.history_path to rc_parsed.history
            if rc_parsed.format is "json" then
                set rc_result.text to json.stringify(rc_verified)
            else
                set rc_result.text to ApiFormat.format_history_verification(rc_verified)
            end
            set rc_result.action to "verify-history"
            set rc_result.ok to rc_verified.ok
            set rc_result to action_output(rc_result, rc_parsed.output, rc_result.text)
            give back rc_result
        end
        if rc_parsed.history_import is not nothing then
            set rc_imported to ApiState.import_history(rc_parsed.history, rc_parsed.history_import, rc_parsed.history_limit)
            set rc_result.history_import to rc_imported
            set rc_result.history_path to rc_parsed.history
            if rc_imported.ok is no then
                set rc_result.error to rc_imported.error
                give back rc_result
            end
            set rc_result.ok to yes
            set rc_result.action to "import-history"
            if rc_parsed.format is "json" then
                set rc_result.text to json.stringify(rc_imported)
            else
                set rc_result.text to "History imported: " + to_text(rc_imported.imported) + " entries (" + to_text(rc_imported.invalid) + " skipped, " + to_text(rc_imported.count) + " total, " + to_text(rc_imported.dropped) + " dropped)"
            end
            set rc_result to action_output(rc_result, rc_parsed.output, rc_result.text)
            give back rc_result
        end
        if rc_parsed.repair_history is yes and rc_parsed.suite_path is nothing and rc_parsed.url is nothing and rc_parsed.history_summary is no then
            set rc_repair_only to ApiState.repair_history(rc_parsed.history)
            set rc_result.history_repair to rc_repair_only
            set rc_result.history_path to rc_parsed.history
            if rc_repair_only.ok is no then
                set rc_result.error to rc_repair_only.error
                give back rc_result
            end
            set rc_result.history_repaired to rc_repair_only.repaired
            set rc_result.ok to yes
            set rc_result.action to "repair-history"
            if rc_parsed.format is "json" then
                set rc_result.text to json.stringify(rc_repair_only)
            else
                set rc_result.text to "History repaired: " + to_text(rc_repair_only.valid) + " valid entries, " + to_text(rc_repair_only.repaired) + " removed"
            end
            set rc_result to action_output(rc_result, rc_parsed.output, rc_result.text)
            give back rc_result
        end
        set rc_built to nothing
        if rc_parsed.suite_path is not nothing then
            set rc_built to ApiRequests.load_suite_limited(rc_parsed.suite_path, rc_parsed.max_requests, rc_parsed.filter, rc_parsed.tag)
        else
            set rc_raw to {name: "direct request", method: rc_parsed.method, url: rc_parsed.url, body: rc_parsed.data, assertions: rc_parsed.assertions}
            set rc_built to ApiRequests.parse_suite(rc_raw)
        end
        if rc_built.ok is no then
            set rc_result.error to rc_built.error
            give back rc_result
        end
        set rc_suite to rc_built.suite
        if rc_parsed.list is yes then
            set rc_result.ok to yes
            set rc_result.action to "list"
            set rc_list_suite to rc_suite
            if rc_parsed.redact_urls is yes then
                set rc_list_suite to ApiState.redact_suite(rc_suite)
            end
            if rc_parsed.format is "json" then
                set rc_result.text to json.stringify(rc_list_suite)
            else
                set rc_result.text to ApiFormat.format_list(rc_list_suite)
            end
            set rc_result to action_output(rc_result, rc_parsed.output, rc_result.text)
            give back rc_result
        end
        set rc_baseline_report to nothing
        if rc_parsed.baseline is not nothing then
            set rc_recovered to ApiState.recover_report(rc_parsed.baseline)
            set rc_result.baseline_recovery to rc_recovered
            set rc_result.baseline_path to rc_parsed.baseline
            if rc_recovered.ok is yes then
                set rc_baseline_report to rc_recovered.report
                if rc_parsed.redact_urls is yes then
                    set rc_baseline_report to ApiState.redact_report(rc_baseline_report)
                end
                if rc_recovered.error is not nothing then
                    set rc_result.warnings to warnings_add(rc_result.warnings, to_text(rc_recovered.error))
                end
            else if rc_parsed.update_baseline is no then
                set rc_result.error to rc_recovered.error
                give back rc_result
            end
        end
        set rc_options to {retries: rc_parsed.retries, retry_delay: rc_parsed.retry_delay, concurrency: rc_parsed.concurrency, fail_fast: rc_parsed.fail_fast, max_failures: rc_parsed.max_failures, fail_empty: rc_parsed.fail_empty, dry_run: rc_parsed.dry_run, filter: rc_parsed.filter, tag: rc_parsed.tag, max_requests: rc_parsed.max_requests}
        set rc_report to ApiRunner.run_suite(rc_suite, rc_transport, rc_options, rc_sleeper)
        if rc_report.error is not nothing then
            set rc_result.error to rc_report.error
            set rc_result.report to rc_report
            give back rc_result
        end
        if rc_parsed.redact_urls is yes then
            set rc_report to ApiState.redact_report(rc_report)
        end
        set rc_result.report to rc_report
        set rc_comparison to nothing
        set rc_persist_errors to []
        if rc_baseline_report is not nothing then
            set rc_comparison to ApiState.compare_reports(rc_baseline_report, rc_report)
            set rc_result.comparison to rc_comparison
            if rc_comparison.ok is yes then
                set rc_result.regressed to rc_comparison.regressed
                set rc_report.comparison to rc_comparison
                set rc_report.regressed to rc_comparison.regressed
            else
                set rc_result.warnings to warnings_add(rc_result.warnings, to_text(rc_comparison.error))
            end
        end
        if rc_parsed.update_baseline is yes then
            set rc_saved_baseline to ApiState.save_baseline(rc_parsed.baseline, rc_report)
            set rc_result.baseline_path to rc_parsed.baseline
            if rc_saved_baseline.ok is yes then
                set rc_result.baseline_saved to yes
            else
                set rc_result.warnings to warnings_add(rc_result.warnings, to_text(rc_saved_baseline.error))
                append("rc_persist_errors", to_text(rc_saved_baseline.error))
            end
        end
        if rc_parsed.history is not nothing then
            set rc_result.history_path to rc_parsed.history
            if rc_parsed.repair_history is yes then
                set rc_repair to ApiState.repair_history(rc_parsed.history)
                set rc_result.history_repair to rc_repair
                if rc_repair.ok is yes then
                    set rc_result.history_repaired to rc_repair.repaired
                else
                    set rc_result.warnings to warnings_add(rc_result.warnings, to_text(rc_repair.error))
                    append("rc_persist_errors", to_text(rc_repair.error))
                end
            end
            set rc_entry to ApiState.history_entry(rc_report, time.now().seconds)
            set rc_history to ApiState.append_history(rc_parsed.history, rc_entry, rc_parsed.history_limit)
            if rc_history.ok is yes then
                set rc_result.history_appended to yes
                if rc_history.repaired > 0 then
                    set rc_result.history_repaired to rc_result.history_repaired + rc_history.repaired
                end
            else
                set rc_result.warnings to warnings_add(rc_result.warnings, to_text(rc_history.error))
                append("rc_persist_errors", to_text(rc_history.error))
            end
        end
        set rc_result.action to "run"
        set rc_result.text to format_result(rc_report, rc_parsed.format, rc_parsed.quiet, rc_comparison)
        if rc_parsed.output is not nothing then
            set rc_written to ApiState.write_report(rc_parsed.output, rc_report, rc_parsed.format)
            set rc_result.output_path to rc_parsed.output
            if rc_written.ok is yes then
                set rc_result.output_saved to yes
            else
                set rc_result.warnings to warnings_add(rc_result.warnings, to_text(rc_written.error))
                append("rc_persist_errors", to_text(rc_written.error))
            end
        end
        if length(rc_persist_errors) > 0 then
            set rc_result.ok to no
            set rc_result.error to join(rc_persist_errors, " ")
        else
            set rc_result.ok to rc_report.ok
            if rc_parsed.fail_on_regression is yes and rc_result.regressed is yes then
                set rc_result.ok to no
            end
            if rc_parsed.fail_on_baseline_change is yes and rc_result.comparison is not nothing then
                if rc_result.comparison.ok is yes and rc_result.comparison.changed is yes then
                    set rc_result.ok to no
                end
            end
        end
        give back rc_result
    end
    to main(ma_arguments)
        import ApiState
        set ma_result to run_cli(ma_arguments, live_transport, sleep_for)
        for each ma_warning in ma_result.warnings
            console.error("Warning: " + diagnostic_text(ma_warning))
        end
        if ma_result.text is not nothing then
            say ma_result.text
        end
        if ma_result.error is not nothing then
            console.error("Error: " + diagnostic_text(ma_result.error))
            console.error(usage())
        end
        give back nothing
    end
    export all
end
ApiTester.main(sys.argv())
