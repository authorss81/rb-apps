// Test-only fixture transport for app-k9s. The app itself never imports this
// module; the test suite uses it to exercise the live API code path without a
// cluster or network access.
module K9sFixtures
    to transport(url)
        if text.contains(url, "metrics.k8s.io") then
            give back {ok: yes, body: "{\"items\":[{\"metadata\":{\"name\":\"web-0\",\"namespace\":\"default\"},\"containers\":[{\"name\":\"web\",\"usage\":{\"cpu\":\"10m\",\"memory\":\"1Mi\"}}]}]}", error: ""}
        end
        if text.contains(url, "/log?") then
            give back {ok: yes, body: "2026-01-02T00:00:00Z INFO from-api\n", error: ""}
        end
        give back {ok: yes, body: "{\"items\":[{\"metadata\":{\"name\":\"web-0\",\"namespace\":\"default\",\"creationTimestamp\":\"2026-01-02T00:00:00Z\"},\"spec\":{\"containers\":[{\"name\":\"web\",\"image\":\"nginx\"}]},\"status\":{\"phase\":\"Running\",\"containerStatuses\":[{\"name\":\"web\",\"ready\":true,\"restartCount\":0}]}}]}", error: ""}
    end
    to load_api(options, resolved, now)
        import app_k9s_core
        give back app_k9s_core.load_api_data(options, resolved, transport, now)
    end
    to load_log(options, resolved, namespace, pod, container)
        import app_k9s_core
        give back app_k9s_core.load_pod_log(options, resolved, namespace, pod, container, transport)
    end
    to transport_paged(url)
        if text.contains(url, "continue=cursor-2") then
            give back {ok: yes, body: "{\"items\":[{\"metadata\":{\"name\":\"page-2\",\"namespace\":\"default\"},\"spec\":{\"containers\":[{\"name\":\"c\",\"image\":\"img\"}]},\"status\":{\"phase\":\"Running\"}}]}", error: ""}
        end
        give back {ok: yes, body: "{\"items\":[{\"metadata\":{\"name\":\"page-1\",\"namespace\":\"default\"},\"spec\":{\"containers\":[{\"name\":\"c\",\"image\":\"img\"}]},\"status\":{\"phase\":\"Running\"}}],\"metadata\":{\"continue\":\"cursor-2\"}}", error: ""}
    end
    to fetch_pages(url, namespace, limit, now)
        import app_k9s_core
        give back app_k9s_core.fetch_pod_pages(url, namespace, limit, transport_paged, now)
    end
    to fetch(url)
        import app_k9s_core
        give back app_k9s_core.fetch_json(url, transport)
    end
    to load_app(options, now)
        import app_k9s_core
        give back app_k9s_core.load_app_data(options, transport, now)
    end
    export all
end
