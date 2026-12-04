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
    to run_suite_sample(fx_suite)
        import ApiTester
        give back ApiTester.run_suite(fx_suite, sample_transport)
    end
    export all
end
