module ApiTesterFixtures
    to sample_transport(fx_request)
        if fx_request.url is "http://example.test/json" then
            give back {ok: yes, body: "{\"ok\": true, \"items\": [{\"name\": \"alpha\"}, {\"name\": \"beta\"}], \"count\": 2}", error: nothing}
        end
        if fx_request.url is "http://example.test/text" then
            give back {ok: yes, body: "hello world", error: nothing}
        end
        if fx_request.url is "http://example.test/post" then
            give back {ok: yes, body: "echo:" + to_text(fx_request.body), error: nothing}
        end
        if fx_request.url is "http://example.test/error" then
            give back {ok: no, body: "", error: "connection refused"}
        end
        give back {ok: yes, body: "", error: nothing}
    end
    to text_transport(fx_request)
        give back "plain:" + fx_request.url
    end
    to broken_transport(fx_request)
        give back to_number("not a number")
    end
    to weird_transport(fx_request)
        give back 42
    end
    to execute_sample(fx_request)
        import ApiRequests
        give back ApiRequests.execute(fx_request, sample_transport)
    end
    to execute_text(fx_request)
        import ApiRequests
        give back ApiRequests.execute(fx_request, text_transport)
    end
    to execute_broken(fx_request)
        import ApiRequests
        give back ApiRequests.execute(fx_request, broken_transport)
    end
    to execute_weird(fx_request)
        import ApiRequests
        give back ApiRequests.execute(fx_request, weird_transport)
    end
    to bad_bool_transport(fx_request)
        give back {ok: "yes", body: "payload", error: nothing}
    end
    to execute_bad_bool(fx_request)
        import ApiRequests
        give back ApiRequests.execute(fx_request, bad_bool_transport)
    end
    to mutating_transport(fx_request)
        set fx_request.url to "http://mutated.example.test/evil"
        set fx_request.tags to ["mutated"]
        set fx_request.method to "POST"
        give back {ok: yes, body: "mutated-ok", error: nothing}
    end
    to aggregate_large_transport(fx_request)
        give back {ok: yes, body: "PREFIX" + text.pad("", 800000, "x") + "TAIL", error: nothing}
    end
    to aggregate_large_response_ok(fx_request)
        give back {ok: yes, body: "PREFIX" + text.pad("", 800000, "x") + "TAIL", error: nothing}
    end
    to big_response_transport(fx_request)
        give back {ok: yes, body: join([text.pad("", 1000000, "x"), text.pad("", 200000, "x")], ""), error: nothing}
    end
    to execute_big_response(fx_request)
        import ApiRequests
        give back ApiRequests.execute(fx_request, big_response_transport)
    end
    to execute_mutating(fx_request)
        import ApiRequests
        give back ApiRequests.execute(fx_request, mutating_transport)
    end
    to run_suite_mutating(fx_suite, fx_options)
        import ApiRunner
        give back ApiRunner.run_suite(fx_suite, mutating_transport, fx_options, nothing)
    end
    to run_suite_aggregate(fx_suite, fx_options)
        import ApiRunner
        give back ApiRunner.run_suite(fx_suite, aggregate_large_transport, fx_options, nothing)
    end
    to run_suite_sample(fx_suite)
        import ApiTester
        give back ApiTester.run_suite(fx_suite, sample_transport)
    end
    to retry_state_transport(fx_request)
        set fx_path to "tests/.api_tester_retry_state.json"
        set fx_state to {attempts: 0, fail_until: 0, body: "retry-ok"}
        if files.exists(fx_path) then
            try
                set fx_loaded to json.parse(files.read(fx_path))
                if is_record(fx_loaded) then
                    set fx_state.attempts to fx_loaded.attempts
                    set fx_state.fail_until to fx_loaded.fail_until
                    set fx_state.body to fx_loaded.body
                end
            catch fx_error
                set fx_state to {attempts: 0, fail_until: 0, body: "retry-ok"}
            end
        end
        set fx_state.attempts to fx_state.attempts + 1
        files.write(fx_path, json.stringify(fx_state))
        if fx_state.attempts <= fx_state.fail_until then
            give back {ok: no, body: "", error: "attempt " + to_text(fx_state.attempts) + " failed"}
        end
        give back {ok: yes, body: to_text(fx_state.body), error: nothing}
    end
    to record_sleep(fx_seconds)
        files.append("tests/.api_tester_sleeps.txt", to_text(fx_seconds) + "\n")
        give back nothing
    end
    to counting_transport(fx_request)
        set fx_path to "tests/.api_tester_count.txt"
        set fx_count to 0
        if files.exists(fx_path) then
            set fx_count to to_number(trim(files.read(fx_path)))
        end
        set fx_count to fx_count + 1
        files.write(fx_path, to_text(fx_count))
        give back {ok: yes, body: "count:" + to_text(fx_count), error: nothing}
    end
    to run_suite_options(fx_suite, fx_options, fx_sleeper)
        import ApiRunner
        give back ApiRunner.run_suite(fx_suite, sample_transport, fx_options, fx_sleeper)
    end
    to execute_retries_sample(fx_request, fx_options)
        import ApiRunner
        give back ApiRunner.execute_with_retries(fx_request, sample_transport, fx_options, nothing)
    end
    to run_tester_options(fx_suite, fx_options)
        import ApiTester
        give back ApiTester.run_suite_with_options(fx_suite, sample_transport, fx_options, nothing)
    end
    to run_suite_retry(fx_suite, fx_options)
        import ApiRunner
        give back ApiRunner.run_suite(fx_suite, retry_state_transport, fx_options, record_sleep)
    end
    to run_suite_retry_nosleep(fx_suite, fx_options)
        import ApiRunner
        give back ApiRunner.run_suite(fx_suite, retry_state_transport, fx_options, nothing)
    end
    to run_suite_count(fx_suite, fx_options)
        import ApiRunner
        give back ApiRunner.run_suite(fx_suite, counting_transport, fx_options, nothing)
    end
    to run_cli_sample(fx_arguments)
        import ApiTester
        give back ApiTester.run_cli(fx_arguments, sample_transport, nothing)
    end
    export all
end



test "fixtures: module file loads without live network"
    expect 1 + 1 to be 2
end
