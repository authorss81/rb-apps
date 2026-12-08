// app-stern tests: deterministic unit and integration coverage for options,
// pod/watch/log parsing, server-side request parameters, color assignment,
// pod churn, resource-version reconnects, duplicate suppression, multiplexed
// output and graceful cancellation.
test "stern: duration timestamp and encoding helpers"
    import stern_core
    expect stern_core.stern_parse_duration("1h30m") to be 5400
    expect stern_core.stern_parse_duration("45s") to be 45
    expect stern_core.stern_parse_duration("2d") to be 172800
    expect stern_core.stern_parse_duration("500ms") to be 0.5
    expect stern_core.stern_parse_duration("1.5h") to be 5400
    expect stern_core.stern_parse_duration("") is nothing to be yes
    expect stern_core.stern_parse_duration("10x") is nothing to be yes
    expect stern_core.stern_parse_duration("abc") is nothing to be yes
    expect stern_core.stern_parse_timestamp("2026-01-02T03:04:05Z") is nothing to be no
    expect stern_core.stern_parse_timestamp("not-a-time") is nothing to be yes
    expect stern_core.stern_percent_encode("team a/b") to be "team%20a%2Fb"
    expect stern_core.stern_split_csv(" a, b ,,c ") to be ["a", "b", "c"]
    expect stern_core.stern_tail_list([1, 2, 3, 4], 2) to be [3, 4]
    expect stern_core.stern_tail_list([1, 2], 5) to be [1, 2]
    expect stern_core.stern_clamp(9, 1, 5) to be 5
end
test "stern: pods parse metadata labels containers and init containers"
    import stern_core
    import stern_fixtures
    set raw to stern_fixtures.pod_full("web-0", "u1", "prod", ["web", "metrics"], ["init-db"], {app: "web", tier: "frontend"})
    set pod to stern_core.stern_parse_pod(raw)
    expect pod.name to be "web-0"
    expect pod.namespace to be "prod"
    expect pod.uid to be "u1"
    expect pod.identity to be "u1"
    expect pod.containers to be ["web", "metrics"]
    expect pod.init_containers to be ["init-db"]
    expect pod.labels.app to be "web"
    expect pod.phase to be "Running"
    expect pod.present to be yes
    set body to stern_fixtures.pod_list_body([raw], "17")
    set parsed to stern_core.stern_parse_pod_list_body(body)
    expect parsed.ok to be yes
    expect parsed.resource_version to be "17"
    expect length(parsed.pods) to be 1
    expect parsed.pods[0].name to be "web-0"
    set single to stern_core.stern_parse_pod_list_body(json.stringify(raw))
    expect single.ok to be yes
    expect length(single.pods) to be 1
    expect single.resource_version to be "1"
    set broken to stern_core.stern_parse_pod_list_body("{not json")
    expect broken.ok to be no
    expect text.contains(broken.error, "cannot parse") to be yes
end
test "stern: pod queries selectors container filters and namespaces compose"
    import stern_core
    import stern_fixtures
    set pod to stern_core.stern_parse_pod(stern_fixtures.pod_full("web-0", "u1", "prod", ["web", "sidecar"], [], {app: "web", tier: "frontend"}))
    set options to stern_core.stern_default_options()
    set options.namespace to "prod"
    expect stern_core.stern_pod_matches(pod, options) to be yes
    set options.namespace to "dev"
    expect stern_core.stern_pod_matches(pod, options) to be no
    set options.namespace to ""
    set options.all_namespaces to yes
    set options.pod_query to "^web"
    expect stern_core.stern_pod_matches(pod, options) to be yes
    set options.pod_query to "^api"
    expect stern_core.stern_pod_matches(pod, options) to be no
    set options.pod_query to ""
    set options.selectors to ["app=web"]
    expect stern_core.stern_pod_matches(pod, options) to be yes
    set options.selectors to ["app=api"]
    expect stern_core.stern_pod_matches(pod, options) to be no
    set options.selectors to ["app!=api", "tier"]
    expect stern_core.stern_pod_matches(pod, options) to be yes
    set options.selectors to []
    set options.containers to ["sidecar"]
    expect stern_core.stern_container_allowed("sidecar", options) to be yes
    expect stern_core.stern_container_allowed("web", options) to be no
    set options.exclude_containers to ["sidecar"]
    expect stern_core.stern_container_allowed("sidecar", options) to be no
    set options.init_containers to yes
    set init_pod to stern_core.stern_parse_pod(stern_fixtures.pod_full("db-0", "u2", "prod", ["db"], ["init-db"], {}))
    expect stern_core.stern_pod_containers(init_pod, stern_core.stern_default_options()) to be ["db"]
    set with_init to stern_core.stern_default_options()
    set with_init.init_containers to yes
    expect stern_core.stern_pod_containers(init_pod, with_init) to be ["db", "init-db"]
end
test "stern: include and exclude regexes filter lines deterministically"
    import stern_core
    set options to stern_core.stern_default_options()
    expect stern_core.stern_line_matches("ERROR failed", options) to be yes
    set options.includes to ["ERROR", "WARN"]
    expect stern_core.stern_line_matches("ERROR failed", options) to be yes
    expect stern_core.stern_line_matches("WARN slow", options) to be yes
    expect stern_core.stern_line_matches("INFO ready", options) to be no
    set options.excludes to ["healthz", "debug"]
    expect stern_core.stern_line_matches("ERROR healthz failed", options) to be no
    expect stern_core.stern_line_matches("ERROR db failed", options) to be yes
    expect stern_core.stern_regex_ok("[") to be no
    expect stern_core.stern_regex_ok("^web-[0-9]+$") to be yes
end
test "stern: log lines strip RFC3339 timestamps and CRLF"
    import stern_core
    set line to stern_core.stern_parse_log_line("2026-01-02T03:04:05.123456789Z INFO ready\r")
    expect line.timestamp to be "2026-01-02T03:04:05.123456789Z"
    expect line.message to be "INFO ready"
    set offset to stern_core.stern_parse_log_line("2026-01-02T03:04:05+02:00 plain")
    expect offset.timestamp to be "2026-01-02T03:04:05+02:00"
    expect offset.message to be "plain"
    set plain to stern_core.stern_parse_log_line("no timestamp here")
    expect plain.timestamp to be ""
    expect plain.message to be "no timestamp here"
end
test "stern: watch payload parsing accepts NDJSON arrays and reports bad lines"
    import stern_core
    import stern_fixtures
    set pod_a to stern_fixtures.pod("web-0", "u1", "default", ["web"])
    set pod_b to stern_fixtures.pod("web-1", "u2", "default", ["web"])
    set body to stern_fixtures.event_line("ADDED", pod_a, "11") + stern_fixtures.event_line("MODIFIED", pod_b, "12") + "{bad\n"
    set parsed to stern_core.stern_parse_watch_body(body)
    expect length(parsed.events) to be 2
    expect length(parsed.errors) to be 1
    expect parsed.events[0].type to be "ADDED"
    expect parsed.events[0].pod.name to be "web-0"
    expect parsed.events[0].resource_version to be "11"
    expect parsed.events[1].type to be "MODIFIED"
    expect parsed.events[1].pod.name to be "web-1"
    set array_body to "[{\"type\":\"BOOKMARK\",\"object\":{\"metadata\":{\"resourceVersion\":\"20\"}}}]"
    set array_parsed to stern_core.stern_parse_watch_body(array_body)
    expect length(array_parsed.events) to be 1
    expect array_parsed.events[0].type to be "BOOKMARK"
    expect array_parsed.events[0].resource_version to be "20"
    expect stern_core.stern_decode_watch_event({}).ok to be no
end
test "stern: argument parsing accepts stern flags equals forms and clamps"
    import stern_core
    set options to stern_core.stern_parse_args(["-A", "--namespace=team-a", "-l", "app=web", "--container", "api", "--exclude-container=istio", "--include=ERROR", "-e", "healthz", "--since", "1h30m", "--since-time", "2026-01-02T00:00:00Z", "--tail", "-1", "-t", "--color=always", "--output=json", "--max-log-requests", "99999", "--poll-interval", "0.5", "--max-rounds=3", "--cancel-after", "1,2", "web"])
    expect options.all_namespaces to be yes
    expect options.namespace to be "team-a"
    expect options.selectors to be ["app=web"]
    expect options.containers to be ["api"]
    expect options.exclude_containers to be ["istio"]
    expect options.includes to be ["ERROR"]
    expect options.excludes to be ["healthz"]
    expect options.since_seconds to be 5400
    expect options.since_time to be "2026-01-02T00:00:00Z"
    expect options.tail to be -1
    expect options.timestamps to be yes
    expect options.color to be "always"
    expect options.output to be "json"
    expect options.max_log_requests to be 1000
    expect options.poll_interval to be 0.5
    expect options.max_rounds to be 3
    expect options.cancel_after to be [1, 2]
    expect options.pod_query to be "web"
    expect length(options.errors) to be 0
    set once to stern_core.stern_parse_args(["--once"])
    expect once.once to be yes
    expect once.max_rounds to be 1
    set no_follow to stern_core.stern_parse_args(["--no-follow", "--json"])
    expect no_follow.follow to be no
    expect no_follow.output to be "json"
    expect no_follow.max_rounds to be 1
end
test "stern: argument parsing rejects invalid values and unknown options"
    import stern_core
    set invalid to stern_core.stern_parse_args(["--since", "10x", "--since-time", "bad", "--tail", "abc", "--color", "rainbow", "--output", "xml", "--max-log-requests", "x", "--poll-interval", "-1", "--max-rounds", "-2", "--cancel-after", "0", "[", "--include", "[", "--exclude", "("])
    expect length(invalid.errors) > 5 to be yes
    expect invalid.unknown to be []
    set unknown to stern_core.stern_parse_args(["--bogus", "-Q"])
    expect length(unknown.errors) to be 2
    expect unknown.unknown to be ["--bogus", "-Q"]
    set extra to stern_core.stern_parse_args(["one", "two"])
    expect text.contains(extra.errors[0], "unexpected argument") to be yes
    set missing to stern_core.stern_parse_args(["--namespace"])
    expect text.contains(missing.errors[0], "needs a value") to be yes
    set help to stern_core.stern_parse_args(["--help"])
    expect help.help to be yes
    set version to stern_core.stern_parse_args(["-V"])
    expect version.version to be yes
end
test "stern: server requests push namespace selectors since tail and container"
    import stern_core
    set options to stern_core.stern_parse_args(["--server", "http://127.0.0.1:8001/", "--namespace", "team a", "--selector", "app=web,tier in (front)", "--container", "api", "--since", "30m", "--tail", "5", "--timestamps", "--no-follow"])
    set list_request to stern_core.stern_list_request(options)
    expect list_request.kind to be "list"
    expect text.starts_with(list_request.url, "http://127.0.0.1:8001/api/v1/namespaces/team%20a/pods?") to be yes
    expect text.contains(list_request.url, "limit=500") to be yes
    expect text.contains(list_request.url, "labelSelector=app%3Dweb%2Ctier%20in%20%28front%29") to be yes
    set state to stern_core.stern_initial_state(options, {}, 0)
    set watch_request to stern_core.stern_watch_request(state, options)
    expect text.contains(watch_request.url, "watch=true") to be yes
    expect text.contains(watch_request.url, "allowWatchBookmarks=true") to be yes
    expect text.contains(watch_request.url, "labelSelector=") to be yes
    set all_options to stern_core.stern_parse_args(["--server", "http://api", "-A"])
    expect stern_core.stern_list_request(all_options).url to be "http://api/api/v1/pods?limit=500"
    set stream to {key: "u1|team a/web-0/api", namespace: "team a", pod_name: "web-0", pod_uid: "u1", container: "api", fetched: no, last_timestamp: ""}
    set first_log to stern_core.stern_log_request(state, stream, options)
    expect first_log.key to be "team a/web-0/api"
    expect text.contains(first_log.url, "container=api") to be yes
    expect text.contains(first_log.url, "timestamps=true") to be yes
    expect text.contains(first_log.url, "tailLines=5") to be yes
    expect text.contains(first_log.url, "sinceSeconds=1800") to be yes
    expect text.contains(first_log.url, "follow=true") to be no
    set stream.fetched to yes
    set stream.last_timestamp to "2026-01-02T03:04:05Z"
    set later_log to stern_core.stern_log_request(state, stream, options)
    expect text.contains(later_log.url, "tailLines=") to be no
    expect text.contains(later_log.url, "sinceTime=2026-01-02T03%3A04%3A05Z") to be yes
    expect text.contains(later_log.url, "sinceSeconds=") to be no
end
test "stern: standalone helper clamps colors and assigns distinct active colors"
    import stern_core
    import stern_fixtures
    set options to stern_core.stern_parse_args(["--server", "http://api"])
    set state to stern_core.stern_initial_state(options, {}, 0)
    set pod_a to stern_core.stern_parse_pod(stern_fixtures.pod("web-0", "u1", "default", ["web"]))
    set pod_b to stern_core.stern_parse_pod(stern_fixtures.pod("web-1", "u2", "default", ["web"]))
    set stream_a to stern_core.stern_new_stream(state, pod_a, "web")
    set state.streams to push(state.streams, stream_a)
    set stream_b to stern_core.stern_new_stream(state, pod_b, "web")
    set state.streams to push(state.streams, stream_b)
    expect stream_a.color_code is not stream_b.color_code to be yes
    expect stern_core.stern_color_code("same") to be stern_core.stern_color_code("same")
    expect stern_core.stern_escape_code("31") to be bytes.text([27]) + "[31m"
end
test "stern: watch events add modify and delete pods and close stale streams"
    import stern_core
    import stern_fixtures
    set pod_a to stern_fixtures.pod("web-0", "u1", "default", ["web"])
    set pod_b to stern_fixtures.pod("web-1", "u2", "default", ["web"])
    set list_body to stern_fixtures.pod_list_body([pod_a], "1")
    set memory to stern_fixtures.memory([list_body], [], [])
    set options to stern_core.stern_parse_args(["--server", "http://api"])
    set state to stern_core.stern_initial_state(options, memory, 0)
    set state to stern_core.stern_bootstrap(state)
    expect state.listed to be yes
    expect length(state.streams) to be 1
    expect state.streams[0].pod_name to be "web-0"
    expect state.last_resource_version to be "1"
    set added to stern_core.stern_parse_watch_body(stern_fixtures.event_line("ADDED", pod_b, "2"))
    set state to stern_core.stern_apply_event(state, added.events[0])
    expect length(state.streams) to be 2
    expect state.last_resource_version to be "2"
    set duplicate to stern_core.stern_parse_watch_body(stern_fixtures.event_line("ADDED", pod_b, "2"))
    set state to stern_core.stern_apply_event(state, duplicate.events[0])
    expect length(state.streams) to be 2
    set grown to stern_fixtures.pod("web-1", "u2", "default", ["web", "sidecar"])
    set modified to stern_core.stern_parse_watch_body(stern_fixtures.event_line("MODIFIED", grown, "3"))
    set state to stern_core.stern_apply_event(state, modified.events[0])
    expect length(state.streams) to be 3
    set deleted to stern_core.stern_parse_watch_body(stern_fixtures.event_line("DELETED", pod_a, "4"))
    set state to stern_core.stern_apply_event(state, deleted.events[0])
    expect state.streams[0].status to be "closed"
    expect state.streams[0].close_reason to be "pod removed"
    expect state.streams[1].status is not "closed" to be yes
    expect state.last_resource_version to be "4"
    set bookmark to stern_core.stern_parse_watch_body("[{\"type\":\"BOOKMARK\",\"object\":{\"metadata\":{\"resourceVersion\":\"5\"}}}]")
    set state to stern_core.stern_apply_event(state, bookmark.events[0])
    expect state.last_resource_version to be "5"
end
test "stern: replacement pod with a new UID gets new streams and old closes"
    import stern_core
    import stern_fixtures
    set old_pod to stern_fixtures.pod("web-0", "u1", "default", ["web"])
    set new_pod to stern_fixtures.pod("web-0", "u9", "default", ["web"])
    set memory to stern_fixtures.memory([stern_fixtures.pod_list_body([old_pod], "1")], [], [])
    set options to stern_core.stern_parse_args(["--server", "http://api"])
    set state to stern_core.stern_initial_state(options, memory, 0)
    set state to stern_core.stern_bootstrap(state)
    expect state.streams[0].pod_uid to be "u1"
    set added to stern_core.stern_parse_watch_body(stern_fixtures.event_line("ADDED", new_pod, "2"))
    set state to stern_core.stern_apply_event(state, added.events[0])
    expect length(state.streams) to be 2
    expect state.streams[0].status to be "closed"
    expect state.streams[1].pod_uid to be "u9"
end
test "stern: memory transport reconnects retain resource version and dedup lines"
    import stern_core
    import stern_fixtures
    set pod_a to stern_fixtures.pod("web-0", "u1", "default", ["web"])
    set pod_b to stern_fixtures.pod("web-1", "u2", "default", ["web"])
    set list_body to stern_fixtures.pod_list_body([pod_a], "1")
    set watch_one to stern_fixtures.event_line("ADDED", pod_b, "2")
    set memory to stern_fixtures.memory([list_body], [{ok: no, body: "", error: "connection reset"}, watch_one], [stern_fixtures.log_item("default", "web-0", "web", ["2026-01-02T00:00:01Z a1\n", "2026-01-02T00:00:01Z a1\n", "2026-01-02T00:00:01Z a1\n2026-01-02T00:00:02Z a2\n"], no), stern_fixtures.log_item("default", "web-1", "web", ["2026-01-02T00:00:01Z b1\n"], no)])
    set result to stern_fixtures.run(["--server", "http://api", "--color=never", "--max-rounds", "3"], memory)
    expect result.exit_code to be 0
    expect length(result.entries) to be 3
    expect result.entries[0].message to be "a1"
    expect result.entries[1].message to be "b1"
    expect result.entries[2].message to be "a2"
    expect result.streams[0].seen to be ["u1|web|2026-01-02T00:00:01Z|a1", "u1|web|2026-01-02T00:00:02Z|a2"]
    set watch_urls to []
    for each call in result.transport.calls
        if call.kind is "watch" then
            set watch_urls to push(watch_urls, call.url)
        end
    end
    expect length(watch_urls) to be 2
    expect text.contains(watch_urls[0], "resourceVersion=1") to be yes
    expect text.contains(watch_urls[1], "resourceVersion=1") to be yes
end
test "stern: 410 watch errors trigger a relist without duplicate output"
    import stern_core
    import stern_fixtures
    set pod_a to stern_fixtures.pod("web-0", "u1", "default", ["web"])
    set first_list to stern_fixtures.pod_list_body([pod_a], "1")
    set second_list to stern_fixtures.pod_list_body([pod_a], "9")
    set memory to stern_fixtures.memory([first_list, second_list], [{ok: no, body: "", error: "410 Gone"}], [stern_fixtures.log_item("default", "web-0", "web", ["2026-01-02T00:00:01Z a1\n", "2026-01-02T00:00:01Z a1\n2026-01-02T00:00:02Z a2\n"], no)])
    set result to stern_fixtures.run(["--server", "http://api", "--color=never", "--max-rounds", "3"], memory)
    expect result.exit_code to be 0
    expect length(result.entries) to be 2
    expect result.entries[0].message to be "a1"
    expect result.entries[1].message to be "a2"
    expect result.transport.list_index to be 2
    expect result.streams[0].status to be "streaming"
    set relist_urls to []
    for each call in result.transport.calls
        if call.kind is "list" then
            set relist_urls to push(relist_urls, call.url)
        end
    end
    expect length(relist_urls) to be 2
end
test "stern: multiplexed output sorts by timestamp and colors active streams distinctly"
    import stern_core
    import stern_fixtures
    set pod_a to stern_fixtures.pod("web-0", "u1", "default", ["web"])
    set pod_b to stern_fixtures.pod("web-1", "u2", "default", ["web"])
    set list_body to stern_fixtures.pod_list_body([pod_a, pod_b], "4")
    set memory to stern_fixtures.memory([list_body], [], [stern_fixtures.log_item("default", "web-0", "web", ["2026-01-02T00:00:02Z a2\n2026-01-02T00:00:04Z a4\n"], no), stern_fixtures.log_item("default", "web-1", "web", ["2026-01-02T00:00:01Z b1\n2026-01-02T00:00:03Z b3\n"], no)])
    set result to stern_fixtures.run(["--server", "http://api", "--timestamps", "--color=always", "--max-rounds", "1"], memory)
    expect result.exit_code to be 0
    expect length(result.entries) to be 4
    expect result.entries[0].message to be "b1"
    expect result.entries[1].message to be "a2"
    expect result.entries[2].message to be "b3"
    expect result.entries[3].message to be "a4"
    expect result.streams[0].color_code is not result.streams[1].color_code to be yes
    expect text.contains(result.lines[0], "web-1 web") to be yes
    expect text.contains(result.lines[0], bytes.text([27]) + "[") to be yes
    expect text.starts_with(result.lines[0], "2026-01-02T00:00:01Z ") to be yes
    set raw_result to stern_fixtures.run(["--server", "http://api", "--max-rounds", "1", "--output", "raw"], stern_fixtures.memory([list_body], [], [stern_fixtures.log_item("default", "web-0", "web", ["2026-01-02T00:00:01Z hello\n"], no)]))
    expect raw_result.lines to be ["hello"]
    set json_result to stern_fixtures.run(["--server", "http://api", "--max-rounds", "1", "--output", "json"], stern_fixtures.memory([list_body], [], [stern_fixtures.log_item("default", "web-0", "web", ["2026-01-02T00:00:01Z hello\n"], no)]))
    set decoded to json.parse(json_result.lines[0])
    expect decoded.pod to be "web-0"
    expect decoded.container to be "web"
    expect decoded.timestamp to be "2026-01-02T00:00:01Z"
    expect decoded.message to be "hello"
end
test "stern: include and exclude filters run before rendered output"
    import stern_core
    import stern_fixtures
    set pod_a to stern_fixtures.pod("web-0", "u1", "default", ["web"])
    set list_body to stern_fixtures.pod_list_body([pod_a], "1")
    set body to "2026-01-02T00:00:01Z ERROR database down\n2026-01-02T00:00:02Z ERROR healthz failed\n2026-01-02T00:00:03Z INFO ready\n"
    set memory to stern_fixtures.memory([list_body], [], [stern_fixtures.log_item("default", "web-0", "web", [body], no)])
    set result to stern_fixtures.run(["--server", "http://api", "--max-rounds", "1", "--color=never", "--include", "ERROR", "--exclude", "healthz"], memory)
    expect length(result.entries) to be 1
    expect result.entries[0].message to be "ERROR database down"
    expect result.lines to be ["web-0 web ERROR database down"]
end
test "stern: cancellation closes streams and exits zero without more requests"
    import stern_core
    import stern_fixtures
    set pod_a to stern_fixtures.pod("web-0", "u1", "default", ["web"])
    set list_body to stern_fixtures.pod_list_body([pod_a], "1")
    set memory to stern_fixtures.memory([list_body], [], [stern_fixtures.log_item("default", "web-0", "web", ["2026-01-02T00:00:01Z a1\n"], yes)])
    set result to stern_fixtures.run(["--server", "http://api", "--color=never", "--max-rounds", "5", "--cancel-after", "2"], memory)
    expect result.exit_code to be 0
    expect result.cancelled to be yes
    expect length(result.entries) to be 1
    expect result.streams[0].status to be "closed"
    expect result.streams[0].close_reason to be "cancelled"
    expect length(result.transport.calls) to be 2
    set options to stern_core.stern_parse_args(["--server", "http://api"])
    set state to stern_core.stern_initial_state(options, memory, 0)
    set stream to stern_core.stern_new_stream(state, stern_core.stern_parse_pod(pod_a), "web")
    set state.streams to push(state.streams, stream)
    set state to stern_core.stern_cancel(state)
    expect state.cancelled to be yes
    expect state.exit_code to be 0
    set state_two to stern_core.stern_initial_state(options, memory, 0)
    set stream_two to stern_core.stern_new_stream(state_two, stern_core.stern_parse_pod(pod_a), "web")
    set state_two.streams to push(state_two.streams, stream_two)
    set state_two to stern_core.stern_apply_key(state_two, "ctrl-c")
    expect state_two.cancelled to be yes
    set state_two to stern_core.stern_apply_key(state_two, "not-a-command")
    expect state_two.cancelled to be yes
end
test "stern: missing server and bad options report non-zero exits"
    import stern_core
    set no_server to stern_core.stern_run_cli([], {}, 1700000000)
    expect no_server.ok to be no
    expect no_server.exit_code to be 2
    expect text.contains(no_server.errors[0], "no API server") to be yes
    set bad to stern_core.stern_run_cli(["--output", "xml"], {}, 1700000000)
    expect bad.ok to be no
    expect bad.exit_code to be 2
    set hint to stern_core.stern_run_cli(["--help"], {}, 1700000000)
    expect hint.ok to be yes
    expect hint.help to be yes
    expect text.contains(hint.output, "multi-pod Kubernetes log tailer") to be yes
    set version to stern_core.stern_run_cli(["--version"], {}, 1700000000)
    expect version.output to be "app-stern 0.1.0"
end
test "stern: an empty pod list is a successful no-op"
    import stern_core
    import stern_fixtures
    set memory to stern_fixtures.memory([stern_fixtures.pod_list_body([], "1")], [], [])
    set result to stern_fixtures.run(["--server", "http://api", "--max-rounds", "1"], memory)
    expect result.exit_code to be 0
    expect result.ok to be yes
    expect length(result.entries) to be 0
    expect length(result.streams) to be 0
end
test "stern: log request caps rotate across streams without dropping any"
    import stern_core
    import stern_fixtures
    set pod_a to stern_fixtures.pod("web-0", "u1", "default", ["web"])
    set pod_b to stern_fixtures.pod("web-1", "u2", "default", ["web"])
    set pod_c to stern_fixtures.pod("web-2", "u3", "default", ["web"])
    set list_body to stern_fixtures.pod_list_body([pod_a, pod_b, pod_c], "1")
    set memory to stern_fixtures.memory([list_body], [], [stern_fixtures.log_item("default", "web-0", "web", ["2026-01-02T00:00:01Z a\n"], no), stern_fixtures.log_item("default", "web-1", "web", ["2026-01-02T00:00:01Z b\n"], no), stern_fixtures.log_item("default", "web-2", "web", ["2026-01-02T00:00:01Z c\n"], no)])
    set result to stern_fixtures.run(["--server", "http://api", "--max-rounds", "2", "--max-log-requests", "2"], memory)
    expect result.exit_code to be 0
    expect length(result.entries) to be 3
    set log_calls to 0
    for each call in result.transport.calls
        if call.kind is "log" then
            set log_calls to log_calls + 1
        end
    end
    expect log_calls to be 4
end
