// app-k9s tests: kubeconfig fixtures, Kubernetes object parsing, resource
// quantity math, log analysis, exec request/session models, the view state
// machine, rendering, argument parsing, and filesystem/transport integration.
test "k9s: char_at slice_safe and number helpers handle edges"
    import app_k9s_core
    expect app_k9s_core.char_at("abc", 1) to be "b"
    expect app_k9s_core.char_at("abc", 9) to be ""
    expect app_k9s_core.char_at("abc", -1) to be ""
    expect app_k9s_core.slice_safe("abcdef", 1, 3) to be "bcd"
    expect app_k9s_core.slice_safe("abcdef", -2, 2) to be "ab"
    expect app_k9s_core.slice_safe("abcdef", 4, 99) to be "ef"
    expect app_k9s_core.slice_safe("abcdef", 2, -1) to be ""
    expect app_k9s_core.is_blank("   ") to be yes
    expect app_k9s_core.is_not_blank("x") to be yes
    expect app_k9s_core.is_digits("123") to be yes
    expect app_k9s_core.is_digits("12a") to be no
    expect app_k9s_core.number_or("42", 0) to be 42
    expect app_k9s_core.number_or("nope", 7) to be 7
    expect app_k9s_core.clamp(5, 1, 3) to be 3
    expect app_k9s_core.smaller(2, 4) to be 2
    expect app_k9s_core.larger(2, 4) to be 4
end
test "k9s: formatting helpers keep stable widths"
    import app_k9s_core
    expect app_k9s_core.format_decimal(12.345, 1) to be "12.3"
    expect app_k9s_core.format_bytes(512) to be "512 B"
    expect app_k9s_core.format_bytes(2048) to be "2 KiB"
    expect app_k9s_core.format_bytes(1048576) to be "1 MiB"
    expect app_k9s_core.format_bytes(1073741824) to be "1 GiB"
    expect app_k9s_core.format_millicores(250) to be "250m"
    expect app_k9s_core.format_millicores(1500) to be "1.5"
    expect app_k9s_core.fit("hello", 3) to be "hel"
    expect app_k9s_core.fit("a", 3) to be "a  "
    expect app_k9s_core.fit_right("1", 4) to be "   1"
    expect app_k9s_core.bar(50, 10) to be "=====-----"
    expect app_k9s_core.bar(150, 4) to be "===="
end
test "k9s: format_age renders seconds minutes hours and days"
    import app_k9s_core
    set now to app_k9s_core.parse_epoch("2026-01-03T00:00:00Z")
    expect app_k9s_core.format_age("2026-01-02T23:59:30Z", now) to be "30s"
    expect app_k9s_core.format_age("2026-01-02T23:00:00Z", now) to be "1h"
    expect app_k9s_core.format_age("2026-01-01T00:00:00Z", now) to be "2d"
    expect app_k9s_core.format_age("", now) to be "-"
    expect app_k9s_core.format_age("not-a-date", now) to be "-"
end
test "k9s: parse_quantity understands Kubernetes decimal and binary units"
    import app_k9s_core
    expect app_k9s_core.parse_quantity("1") to be 1
    expect app_k9s_core.parse_quantity("500m") to be 0.5
    expect math.round(app_k9s_core.parse_quantity("100u") * 10000) to be 1
    expect app_k9s_core.parse_quantity("1500000000n") to be 1.5
    expect app_k9s_core.parse_quantity("2k") to be 2000
    expect app_k9s_core.parse_quantity("1Ki") to be 1024
    expect app_k9s_core.parse_quantity("2Mi") to be 2097152
    expect app_k9s_core.parse_quantity("1Gi") to be 1073741824
    expect app_k9s_core.parse_quantity("1.5e3") to be 1500
    expect app_k9s_core.parse_quantity("Mi") is nothing to be yes
    expect app_k9s_core.parse_quantity("bogus") is nothing to be yes
    expect app_k9s_core.cpu_millicores("250m") to be 250
    expect app_k9s_core.cpu_millicores("1") to be 1000
    expect app_k9s_core.cpu_millicores("bad") to be 0
    expect app_k9s_core.memory_bytes("128Mi") to be 134217728
end
test "k9s: strip_yaml_comment and yaml_unquote preserve quoted hashes"
    import app_k9s_core
    expect app_k9s_core.strip_yaml_comment("server: https://x # comment") to be "server: https://x "
    expect app_k9s_core.strip_yaml_comment("token: \"a#b\" # tail") to be "token: \"a#b\" "
    expect app_k9s_core.strip_yaml_comment("# whole line") to be ""
    expect app_k9s_core.yaml_unquote(" \"hello\" ") to be "hello"
    expect app_k9s_core.yaml_unquote("'world'") to be "world"
    expect app_k9s_core.yaml_unquote("plain") to be "plain"
end
test "k9s: parse_kubeconfig reads clusters contexts users and current-context"
    import app_k9s_core
    set content to "apiVersion: v1\nkind: Config\ncurrent-context: dev\nclusters:\n- name: dev-cluster\n  cluster:\n    server: https://dev.example:6443\n    insecure-skip-tls-verify: true\n- name: prod-cluster\n  cluster:\n    server: https://prod.example:6443\ncontexts:\n- name: dev\n  context:\n    cluster: dev-cluster\n    user: dev-user\n    namespace: apps\n- name: prod\n  context:\n    cluster: prod-cluster\n    user: prod-user\nusers:\n- name: dev-user\n  user:\n    token: dev-token\n- name: prod-user\n  user:\n    username: admin\n    password: secret\n"
    set config to app_k9s_core.parse_kubeconfig(content)
    expect config.ok to be yes
    expect config.current_context to be "dev"
    expect length(config.clusters) to be 2
    expect length(config.contexts) to be 2
    expect length(config.users) to be 2
    expect config.clusters[0].name to be "dev-cluster"
    expect config.clusters[0].server to be "https://dev.example:6443"
    expect config.clusters[0].insecure to be yes
    expect config.contexts[0].namespace to be "apps"
    set dev to app_k9s_core.resolve_context(config, "")
    expect dev.ok to be yes
    expect dev.name to be "dev"
    expect dev.cluster to be "dev-cluster"
    expect dev.namespace to be "apps"
    expect dev.server to be "https://dev.example:6443"
    expect dev.token to be "dev-token"
    expect dev.insecure to be yes
    set prod to app_k9s_core.resolve_context(config, "prod")
    expect prod.ok to be yes
    expect prod.namespace to be "default"
    expect prod.username to be "admin"
    expect prod.password to be "secret"
    set missing to app_k9s_core.resolve_context(config, "nope")
    expect missing.ok to be no
    expect contains(missing.error, "unknown context") to be yes
end
test "k9s: parse_kubeconfig handles inline list items and quoted scalars"
    import app_k9s_core
    set content to "current-context: \"one\"\nclusters:\n- name: c1\n  cluster: {server: https://c1.example}\ncontexts:\n- name: one\n  context:\n    cluster: c1\n    user: u1\n    namespace: \"team-a\"\nusers:\n- name: u1\n  user:\n    token: \"tok en\"\n"
    set config to app_k9s_core.parse_kubeconfig(content)
    expect config.current_context to be "one"
    expect config.clusters[0].name to be "c1"
    expect config.contexts[0].namespace to be "team-a"
    set resolved to app_k9s_core.resolve_context(config, "")
    expect resolved.namespace to be "team-a"
    expect resolved.token to be "tok en"
end
test "k9s: parse_pod reads readiness restarts node and container state"
    import app_k9s_core
    set now to app_k9s_core.parse_epoch("2026-01-03T00:00:00Z")
    set raw to json.parse("{\"metadata\":{\"name\":\"api-0\",\"namespace\":\"prod\",\"uid\":\"u2\",\"creationTimestamp\":\"2026-01-02T00:00:00Z\"},\"spec\":{\"nodeName\":\"node-b\",\"containers\":[{\"name\":\"api\",\"image\":\"api:2\"},{\"name\":\"sidecar\",\"image\":\"envoy:1\"}]},\"status\":{\"phase\":\"Running\",\"podIP\":\"10.0.0.2\",\"containerStatuses\":[{\"name\":\"api\",\"ready\":true,\"restartCount\":0,\"state\":{\"running\":{}}},{\"name\":\"sidecar\",\"ready\":false,\"restartCount\":2,\"state\":{\"waiting\":{\"reason\":\"CrashLoopBackOff\"}}}]}}")
    set pod to app_k9s_core.parse_pod(raw, now)
    expect pod.name to be "api-0"
    expect pod.namespace to be "prod"
    expect pod.uid to be "u2"
    expect pod.node to be "node-b"
    expect pod.pod_ip to be "10.0.0.2"
    expect pod.phase to be "Running"
    expect pod.status to be "CrashLoopBackOff"
    expect pod.ready to be "1/2"
    expect pod.ready_count to be 1
    expect pod.total_containers to be 2
    expect pod.restarts to be 2
    expect pod.age to be "1d"
    expect pod.container_names to be ["api", "sidecar"]
    expect pod.container_statuses[1].reason to be "CrashLoopBackOff"
end
test "k9s: parse_pod marks terminating and not-ready pods"
    import app_k9s_core
    set now to app_k9s_core.parse_epoch("2026-01-03T00:00:00Z")
    set raw to json.parse("{\"metadata\":{\"name\":\"old\",\"namespace\":\"default\",\"creationTimestamp\":\"2026-01-01T00:00:00Z\",\"deletionTimestamp\":\"2026-01-02T00:00:00Z\"},\"spec\":{\"containers\":[{\"name\":\"c\",\"image\":\"img\"}]},\"status\":{\"phase\":\"Running\",\"containerStatuses\":[{\"name\":\"c\",\"ready\":false,\"restartCount\":1,\"state\":{\"running\":{}}}]}}")
    set pod to app_k9s_core.parse_pod(raw, now)
    expect pod.status to be "Terminating"
    expect pod.ready to be "0/1"
    set list to app_k9s_core.parse_pod_list({items: [raw]}, now)
    expect length(list) to be 1
    expect list[0].name to be "old"
    set single to app_k9s_core.parse_pod_list(raw, now)
    expect length(single) to be 1
end
test "k9s: parse_pod_metrics sums container usage and merge attaches rows"
    import app_k9s_core
    set metrics_raw to json.parse("{\"items\":[{\"metadata\":{\"name\":\"api-0\",\"namespace\":\"prod\"},\"containers\":[{\"name\":\"api\",\"usage\":{\"cpu\":\"1500000000n\",\"memory\":\"64Mi\"}},{\"name\":\"sidecar\",\"usage\":{\"cpu\":\"5m\",\"memory\":\"16Mi\"}}]},{\"metadata\":{\"name\":\"web-0\",\"namespace\":\"default\"},\"containers\":[{\"name\":\"web\",\"usage\":{\"cpu\":\"250m\",\"memory\":\"128Mi\"}}]}]}")
    set metrics to app_k9s_core.parse_metrics_list(metrics_raw)
    expect length(metrics) to be 2
    expect metrics[0].cpu_millicores to be 1505
    expect metrics[0].memory_bytes to be 83886080
    expect metrics[0].cpu_text to be "1.51"
    expect metrics[1].cpu_text to be "250m"
    set pods to [{name: "api-0", namespace: "prod", container_names: ["api", "sidecar"], cpu_millicores: 0, memory_bytes: 0, cpu_text: "-", memory_text: "-"}, {name: "web-0", namespace: "default", container_names: ["web"], cpu_millicores: 0, memory_bytes: 0, cpu_text: "-", memory_text: "-"}, {name: "miss", namespace: "prod", container_names: [], cpu_millicores: 0, memory_bytes: 0, cpu_text: "-", memory_text: "-"}]
    set merged to app_k9s_core.merge_metrics(pods, metrics)
    expect merged[0].cpu_text to be "1.51"
    expect merged[0].memory_text to be "80 MiB"
    expect merged[1].cpu_text to be "250m"
    expect merged[2].cpu_text to be "-"
end
test "k9s: parse_log_entries extracts timestamps levels and messages"
    import app_k9s_core
    set content to "2026-01-02T03:04:05Z INFO started\n2026-01-02T03:04:06Z ERROR failed code=500\nplain WARN message\n"
    set entries to app_k9s_core.parse_log_entries(content, "app.log")
    expect length(entries) to be 3
    expect entries[0].number to be 1
    expect entries[0].timestamp to be "2026-01-02T03:04:05Z"
    expect entries[0].level to be "INFO"
    expect entries[0].message to be "started"
    expect entries[1].level to be "ERROR"
    expect entries[1].message to be "failed code=500"
    expect entries[2].timestamp to be ""
    expect entries[2].level to be "WARN"
    expect entries[2].source to be "app.log"
end
test "k9s: filter tail and count logs deterministically"
    import app_k9s_core
    set content to "INFO one\nERROR two\nWARN three\nERROR four\n"
    set entries to app_k9s_core.parse_log_entries(content, "x.log")
    set errors to app_k9s_core.filter_log_entries(entries, ["ERROR"], "")
    expect length(errors) to be 2
    expect errors[1].message to be "four"
    set searched to app_k9s_core.filter_log_entries(entries, [], "three")
    expect length(searched) to be 1
    expect searched[0].level to be "WARN"
    set combined to app_k9s_core.filter_log_entries(entries, ["ERROR"], "four")
    expect length(combined) to be 1
    set tail to app_k9s_core.tail_entries(entries, 2)
    expect length(tail) to be 2
    expect tail[1].message to be "four"
    expect length(app_k9s_core.tail_entries(entries, 0)) to be 4
    set counts to app_k9s_core.log_level_counts(entries)
    expect counts.INFO to be 1
    expect counts.ERROR to be 2
    expect counts.WARN to be 1
end
test "k9s: normalize_level aliases collapse to canonical levels"
    import app_k9s_core
    expect app_k9s_core.normalize_level("warning") to be "WARN"
    expect app_k9s_core.normalize_level("err") to be "ERROR"
    expect app_k9s_core.normalize_level("crit") to be "CRITICAL"
    expect app_k9s_core.normalize_level("panic") to be "FATAL"
    expect app_k9s_core.normalize_level("inf") to be "INFO"
    expect app_k9s_core.normalize_level("noise") to be "UNKNOWN"
end
test "k9s: build_exec_request creates a websocket exec URL and headers"
    import app_k9s_core
    set resolved to {ok: yes, name: "dev", cluster: "c", user: "u", namespace: "apps", server: "https://dev.example:6443/", token: "tok", username: "", password: "", certificate_authority: "", client_certificate: "", client_key: "", insecure: no, error: ""}
    set built to app_k9s_core.build_exec_request(resolved, "prod", "web-0", "web", "sh -c ls")
    expect built.ok to be yes
    set request to built.request
    expect text.starts_with(request.url, "wss://dev.example:6443/api/v1/namespaces/prod/pods/web-0/exec?") to be yes
    expect text.contains(request.url, "container=web") to be yes
    expect text.contains(request.url, "stdin=1") to be yes
    expect text.contains(request.url, "command=sh") to be yes
    expect text.contains(request.url, "command=-c") to be yes
    expect request.command to be ["sh", "-c", "ls"]
    expect request.protocol to be "v4.channel.k8s.io"
    expect length(request.headers) to be 2
    expect request.headers[1].value to be "Bearer tok"
    set missing to app_k9s_core.build_exec_request(resolved, "prod", "", "web", "sh")
    expect missing.ok to be no
    set no_server to app_k9s_core.build_exec_request({server: "", namespace: "default"}, "default", "p", "c", "sh")
    expect no_server.ok to be no
end
test "k9s: exec sessions record input output bytes and exit"
    import app_k9s_core
    set request to {namespace: "default", pod: "p", container: "c", command: ["sh"], protocol: "v4.channel.k8s.io", url: "wss://x", headers: []}
    set session to app_k9s_core.new_exec_session(request)
    expect session.status to be "pending"
    expect length(session.transcript) to be 0
    set session to app_k9s_core.exec_send_input(session, "ls")
    set session to app_k9s_core.exec_apply_output(session, "a\nb")
    set session to app_k9s_core.exec_close(session, 0)
    expect session.status to be "closed"
    expect session.exit_code to be 0
    expect session.bytes_in to be 2
    expect session.bytes_out to be 3
    expect session.transcript[0] to be "$ ls"
    expect session.transcript[3] to be "exit 0"
    expect contains(session.output, "a") to be yes
end
test "k9s: parse_exec_replay rebuilds a recorded transcript"
    import app_k9s_core
    set request to {namespace: "default", pod: "p", container: "c", command: ["sh"], protocol: "v4", url: "wss://x", headers: []}
    set session to app_k9s_core.parse_exec_replay("$ echo hi\nhi\nexit 0\n", request)
    expect length(session.transcript) to be 3
    expect session.bytes_in to be 7
    expect session.exit_code to be 0
    expect session.status to be "closed"
end
test "k9s: initial_state and keep_visible bound navigation"
    import app_k9s_core
    set state to app_k9s_core.initial_state(5)
    expect state.view to be "pods"
    expect state.selected to be 0
    expect state.sort_field to be "name"
    expect state.follow to be yes
    expect state.running to be yes
    set state.selected to 10
    set state to app_k9s_core.keep_visible(state, 12)
    expect state.offset to be 6
    set state.selected to 2
    set state to app_k9s_core.keep_visible(state, 12)
    expect state.offset to be 2
    set state to app_k9s_core.keep_visible(state, 0)
    expect state.selected to be 0
    expect state.offset to be 0
end
test "k9s: visible_pods filters namespace and search terms"
    import app_k9s_core
    set now to app_k9s_core.parse_epoch("2026-01-03T00:00:00Z")
    set pods to [{name: "web-0", namespace: "default", status: "Running", node: "a", image: "nginx", phase: "Running", restarts: 0, created: "2026-01-02T00:00:00Z", cpu_millicores: 10, memory_bytes: 10, cpu_text: "10m", memory_text: "10 B", ready: "1/1", age: "1d"}, {name: "api-0", namespace: "prod", status: "Running", node: "b", image: "api", phase: "Running", restarts: 0, created: "2026-01-02T00:00:00Z", cpu_millicores: 20, memory_bytes: 20, cpu_text: "20m", memory_text: "20 B", ready: "1/1", age: "1d"}, {name: "api-1", namespace: "prod", status: "CrashLoopBackOff", node: "b", image: "api", phase: "Running", restarts: 4, created: "2026-01-02T00:00:00Z", cpu_millicores: 30, memory_bytes: 30, cpu_text: "30m", memory_text: "30 B", ready: "0/1", age: "1d"}]
    set state to app_k9s_core.initial_state(10)
    expect length(app_k9s_core.visible_pods(pods, state)) to be 3
    set state.namespace to "prod"
    expect length(app_k9s_core.visible_pods(pods, state)) to be 2
    set state.search to "crash"
    set filtered to app_k9s_core.visible_pods(pods, state)
    expect length(filtered) to be 1
    expect filtered[0].name to be "api-1"
    set state.namespace to ""
    set state.search to "nginx"
    expect length(app_k9s_core.visible_pods(pods, state)) to be 1
end
test "k9s: sort_pods orders by name namespace status age cpu memory and restarts"
    import app_k9s_core
    set pods to [{name: "b", namespace: "z", status: "Running", created: "2026-01-02T00:00:00Z", cpu_millicores: 10, memory_bytes: 30, restarts: 2}, {name: "a", namespace: "y", status: "Failed", created: "2026-01-01T00:00:00Z", cpu_millicores: 30, memory_bytes: 10, restarts: 1}, {name: "c", namespace: "x", status: "Pending", created: "2026-01-03T00:00:00Z", cpu_millicores: 20, memory_bytes: 20, restarts: 3}]
    expect app_k9s_core.sort_pods(pods, "name", no)[0].name to be "a"
    expect app_k9s_core.sort_pods(pods, "namespace", no)[0].namespace to be "x"
    expect app_k9s_core.sort_pods(pods, "status", no)[0].status to be "Failed"
    expect app_k9s_core.sort_pods(pods, "age", yes)[0].name to be "a"
    expect app_k9s_core.sort_pods(pods, "cpu", yes)[0].name to be "a"
    expect app_k9s_core.sort_pods(pods, "memory", no)[0].name to be "a"
    expect app_k9s_core.sort_pods(pods, "restarts", yes)[0].name to be "c"
    expect app_k9s_core.sort_pods(pods, "unknown", no)[0].name to be "a"
end
test "k9s: apply_key moves pages sorts and switches views"
    import app_k9s_core
    set state to app_k9s_core.initial_state(5)
    set state to app_k9s_core.apply_key(state, "j", 12)
    expect state.selected to be 1
    set state to app_k9s_core.apply_key(state, "end", 12)
    expect state.selected to be 11
    set state to app_k9s_core.apply_key(state, "home", 12)
    expect state.selected to be 0
    set state to app_k9s_core.apply_key(state, "next", 12)
    expect state.selected to be 5
    set state to app_k9s_core.apply_key(state, "prev", 12)
    expect state.selected to be 0
    set state to app_k9s_core.apply_key(state, "s", 12)
    expect state.sort_field to be "namespace"
    set state to app_k9s_core.apply_key(state, "s", 12)
    expect state.sort_field to be "status"
    set state to app_k9s_core.apply_key(state, "tab", 12)
    expect state.view to be "logs"
    set state to app_k9s_core.apply_key(state, "tab", 12)
    expect state.view to be "metrics"
    set state to app_k9s_core.apply_key(state, "b", 12)
    expect state.view to be "pods"
end
test "k9s: apply_key handles filters namespaces help follow and quit"
    import app_k9s_core
    set state to app_k9s_core.initial_state(5)
    set state to app_k9s_core.apply_key(state, "/web", 3)
    expect state.search to be "web"
    set state to app_k9s_core.apply_key(state, ":ns prod", 3)
    expect state.namespace to be "prod"
    set state to app_k9s_core.apply_key(state, ":all", 3)
    expect state.namespace to be ""
    set state to app_k9s_core.apply_key(state, "filter api", 3)
    expect state.search to be "api"
    set state to app_k9s_core.apply_key(state, "f", 3)
    expect state.follow to be no
    set state to app_k9s_core.apply_key(state, "f", 3)
    expect state.follow to be yes
    expect state.selected to be 2
    set state to app_k9s_core.apply_key(state, "h", 3)
    expect state.show_help to be yes
    set state to app_k9s_core.apply_key(state, "?", 3)
    expect state.show_help to be no
    set state to app_k9s_core.apply_key(state, "c", 3)
    expect state.search to be ""
    set state to app_k9s_core.apply_key(state, "bogus", 3)
    expect contains(state.message, "Unknown key") to be yes
    set state to app_k9s_core.apply_key(state, ":bogus", 3)
    expect contains(state.message, "Unknown command") to be yes
    set state to app_k9s_core.apply_key(state, "q", 3)
    expect state.running to be no
end
test "k9s: render_screen shows pods status metrics and summary"
    import app_k9s_core
    set pod to {name: "web-0", namespace: "default", status: "Running", ready: "1/1", restarts: 1, age: "2d", cpu_text: "250m", memory_text: "128 MiB", node: "node-a", phase: "Running", cpu_millicores: 250, memory_bytes: 134217728, container_names: ["web"], image: "nginx", created: "2026-01-01T00:00:00Z"}
    set view to {pods: [pod], metrics: [], log_entries: [], sessions: [], time_text: "2026-01-03 00:00:00"}
    set state to app_k9s_core.initial_state(10)
    set state.context_name to "dev"
    set screen to app_k9s_core.render_screen(view, state)
    expect text.contains(screen, "K9S") to be yes
    expect text.contains(screen, "ctx=dev") to be yes
    expect text.contains(screen, "pods=1") to be yes
    expect text.contains(screen, "NAMESPACE") to be yes
    expect text.contains(screen, "web-0") to be yes
    expect text.contains(screen, "node-a") to be yes
    expect text.contains(screen, "250m") to be yes
    expect text.contains(screen, "128 MiB") to be yes
    expect text.contains(screen, "[pods]") to be yes
end
test "k9s: render_metrics render_logs and render_exec cover every view"
    import app_k9s_core
    set pod to {name: "web-0", namespace: "default", status: "Running", ready: "1/1", restarts: 0, age: "1d", cpu_text: "250m", memory_text: "128 MiB", node: "a", phase: "Running", cpu_millicores: 250, memory_bytes: 134217728, container_names: ["web"], image: "nginx", created: "2026-01-02T00:00:00Z"}
    set entry to {number: 1, level: "ERROR", timestamp: "2026-01-02T00:00:00Z", message: "boom", raw: "boom", source: "x"}
    set request to {namespace: "default", pod: "web-0", container: "web", command: ["sh"], protocol: "v4", url: "wss://x", headers: []}
    set session to app_k9s_core.exec_send_input(app_k9s_core.new_exec_session(request), "ls")
    set view to {pods: [pod], metrics: [], log_entries: [entry], sessions: [session], time_text: "now"}
    set state to app_k9s_core.initial_state(10)
    set state.view to "metrics"
    set metrics_screen to app_k9s_core.render_screen(view, state)
    expect text.contains(metrics_screen, "MEMORY") to be yes
    expect text.contains(metrics_screen, "250m") to be yes
    set state.view to "logs"
    set state.log_title to "default/web-0"
    set logs_screen to app_k9s_core.render_screen(view, state)
    expect text.contains(logs_screen, "LOG") to be yes
    expect text.contains(logs_screen, "ERROR") to be yes
    expect text.contains(logs_screen, "boom") to be yes
    set state.view to "exec"
    set exec_screen to app_k9s_core.render_screen(view, state)
    expect text.contains(exec_screen, "EXEC") to be yes
    expect text.contains(exec_screen, "$ ls") to be yes
end
test "k9s: render_exec_request includes action namespace and headers"
    import app_k9s_core
    set request to {namespace: "prod", pod: "web-0", container: "web", command: ["sh", "-c", "ls"], protocol: "v4.channel.k8s.io", url: "wss://x", headers: [{name: "Authorization", value: "Bearer t"}]}
    set rendered to app_k9s_core.render_exec_request(request)
    expect text.contains(rendered, "namespace  prod") to be yes
    expect text.contains(rendered, "pod        web-0") to be yes
    expect text.contains(rendered, "command    sh -c ls") to be yes
    expect text.contains(rendered, "Authorization: Bearer t") to be yes
end
test "k9s: parse_args reads every flag and both value forms"
    import app_k9s_core
    set defaults to app_k9s_core.parse_args([])
    expect defaults.help to be no
    expect defaults.once to be no
    expect defaults.json to be no
    expect defaults.live to be no
    expect defaults.page_size to be 15
    expect defaults.tail to be 200
    expect defaults.sort to be "name"
    expect defaults.command to be "sh"
    set options to app_k9s_core.parse_args(["--kubeconfig", "/tmp/config", "--context=dev", "--namespace", "apps", "--snapshot", "/tmp/snap", "--pods", "/tmp/p.json", "--metrics=/tmp/m.json", "--log", "/tmp/a.log", "--replay", "/tmp/r.txt", "--server", "http://127.0.0.1:8001", "--page-size", "8", "--tail=50", "--sort", "cpu", "--pod", "web-0", "--container", "web", "--command", "bash", "--once", "--json", "--live"])
    expect options.kubeconfig to be "/tmp/config"
    expect options.context to be "dev"
    expect options.namespace to be "apps"
    expect options.snapshot to be "/tmp/snap"
    expect options.pods_file to be "/tmp/p.json"
    expect options.metrics_file to be "/tmp/m.json"
    expect options.log_file to be "/tmp/a.log"
    expect options.replay to be "/tmp/r.txt"
    expect options.server to be "http://127.0.0.1:8001"
    expect options.page_size to be 8
    expect options.tail to be 50
    expect options.sort to be "cpu"
    expect options.pod to be "web-0"
    expect options.container to be "web"
    expect options.command to be "bash"
    expect options.once to be yes
    expect options.json to be yes
    expect options.live to be yes
    set unknown to app_k9s_core.parse_args(["--nope"])
    expect length(unknown.unknown) to be 1
    expect unknown.unknown[0] to be "--nope"
end
test "k9s: help text documents snapshots live mode and keys"
    import app_k9s_core
    set help to app_k9s_core.help_text()
    expect text.contains(help, "app-k9s") to be yes
    expect text.contains(help, "--snapshot") to be yes
    expect text.contains(help, "--live") to be yes
    expect text.contains(help, "quit") to be yes
end
test "k9s: snapshot files load pods metrics and a pod log"
    import app_k9s_core
    set pods_path to "/tmp/app-k9s-snapshot-pods.json"
    set metrics_path to "/tmp/app-k9s-snapshot-metrics.json"
    set log_path to "/tmp/app-k9s-snapshot-web.log"
    files.write(pods_path, "{\"items\":[{\"metadata\":{\"name\":\"web-0\",\"namespace\":\"default\",\"creationTimestamp\":\"2026-01-02T00:00:00Z\"},\"spec\":{\"nodeName\":\"node-a\",\"containers\":[{\"name\":\"web\",\"image\":\"nginx\"}]},\"status\":{\"phase\":\"Running\",\"containerStatuses\":[{\"name\":\"web\",\"ready\":true,\"restartCount\":0,\"state\":{\"running\":{}}}]}}]}")
    files.write(metrics_path, "{\"items\":[{\"metadata\":{\"name\":\"web-0\",\"namespace\":\"default\"},\"containers\":[{\"name\":\"web\",\"usage\":{\"cpu\":\"125m\",\"memory\":\"32Mi\"}}]}]}")
    files.write(log_path, "2026-01-02T00:00:00Z INFO ready\n2026-01-02T00:00:01Z ERROR broke\n")
    set options to app_k9s_core.parse_args(["--pods", pods_path, "--metrics", metrics_path, "--log", log_path, "--tail", "10"])
    set now to app_k9s_core.parse_epoch("2026-01-03T00:00:00Z")
    set data to app_k9s_core.load_snapshot(options, now)
    expect data.ok to be yes
    expect length(data.pods) to be 1
    expect data.pods[0].cpu_text to be "125m"
    expect data.pods[0].memory_text to be "32 MiB"
    expect length(data.log_entries) to be 2
    expect data.log_entries[1].level to be "ERROR"
    import app_k9s_fixtures
    set loaded to app_k9s_fixtures.load_log(options, {server: "", namespace: "default"}, "default", "web-0", "web")
    expect loaded.ok to be yes
    expect length(loaded.entries) to be 2
    expect loaded.entries[1].level to be "ERROR"
    expect text.contains(loaded.title, "app-k9s-snapshot-web.log") to be yes
    files.delete(pods_path)
    files.delete(metrics_path)
    files.delete(log_path)
end
test "k9s: load_app_data uses snapshot files without a kubeconfig"
    import app_k9s_core
    set pods_path to "/tmp/app-k9s-snapshot-empty-pods.json"
    files.write(pods_path, "{\"items\":[]}")
    set options to app_k9s_core.parse_args(["--pods", pods_path])
    import app_k9s_fixtures
    set data to app_k9s_fixtures.load_app(options, 1000)
    expect data.ok to be yes
    expect length(data.pods) to be 0
    files.delete(pods_path)
end
test "k9s: load_api_data builds pod and metrics requests through a transport"
    import app_k9s_core
    set options to app_k9s_core.parse_args(["--namespace", "default"])
    set resolved to {ok: yes, name: "dev", cluster: "c", user: "u", namespace: "default", server: "https://dev.example", token: "t", username: "", password: "", certificate_authority: "", client_certificate: "", client_key: "", insecure: no, error: ""}
    set now to app_k9s_core.parse_epoch("2026-01-03T00:00:00Z")
    import app_k9s_fixtures
    set data to app_k9s_fixtures.load_api(options, resolved, now)
    expect data.ok to be yes
    expect length(data.pods) to be 1
    expect data.pods[0].name to be "web-0"
    expect data.pods[0].cpu_text to be "10m"
    expect data.pods[0].memory_text to be "1 MiB"
    expect data.pods[0].age to be "1d"
    set paths to [app_k9s_core.pod_namespace_path("default"), app_k9s_core.pod_metrics_path(""), app_k9s_core.pod_namespace_path("")]
    expect paths[0] to be "/api/v1/namespaces/default/pods"
    expect paths[1] to be "/apis/metrics.k8s.io/v1beta1/pods"
    expect paths[2] to be "/api/v1/pods"
    expect app_k9s_core.api_url("https://dev.example/", "/api/v1/pods") to be "https://dev.example/api/v1/pods"
end
test "k9s: fetch_text and fetch_json normalize transport responses"
    import app_k9s_core
    set good to app_k9s_core.transport_body("{\"ok\": true}")
    expect good.ok to be yes
    expect good.body to be "{\"ok\": true}"
    set record to app_k9s_core.transport_body({ok: no, body: "", error: "denied"})
    expect record.ok to be no
    expect record.error to be "denied"
    set weird to app_k9s_core.transport_body(42)
    expect weird.ok to be no
    import app_k9s_fixtures
    set fetched to app_k9s_fixtures.fetch("https://dev.example/api/v1/pods")
    expect fetched.ok to be yes
    expect fetched.value.items[0].metadata.name to be "web-0"
    set metrics to app_k9s_fixtures.fetch("https://dev.example/apis/metrics.k8s.io/v1beta1/pods")
    expect metrics.ok to be yes
    expect metrics.value.items[0].metadata.name to be "web-0"
end
test "k9s: load_pod_log falls back to the API transport"
    import app_k9s_core
    set options to app_k9s_core.parse_args(["--tail", "10"])
    set resolved to {ok: yes, name: "dev", cluster: "c", user: "u", namespace: "default", server: "https://dev.example", token: "t", username: "", password: "", certificate_authority: "", client_certificate: "", client_key: "", insecure: no, error: ""}
    import app_k9s_fixtures
    set loaded to app_k9s_fixtures.load_log(options, resolved, "default", "web-0", "web")
    expect loaded.ok to be yes
    expect length(loaded.entries) to be 1
    expect loaded.entries[0].message to be "from-api"
    expect loaded.entries[0].level to be "INFO"
end
test "k9s: kubeconfig paths flow maps data fields and token files"
    import app_k9s_core
    expect app_k9s_core.kubeconfig_paths("a:b::c") to be ["a", "b", "c"]
    set first_path to "/tmp/app-k9s-kube-one.yaml"
    set second_path to "/tmp/app-k9s-kube-two.yaml"
    set token_path to "/tmp/app-k9s-token.txt"
    set first to "current-context: one\nclusters:\n- name: c1\n  cluster: {server: https://c1.example:6443, insecure-skip-tls-verify: true, certificate-authority-data: ca-one}\ncontexts:\n- name: one\n  context: {cluster: c1, user: u1, namespace: team-a}\nusers:\n- name: u1\n  user:\n    token: tok-one\n"
    set second to "clusters:\n- name: c2\n  cluster:\n    server: https://c2.example:6443\n    proxy-url: http://proxy.example\ncontexts:\n- name: two\n  context:\n    cluster: c2\n    user: u2\nusers:\n- name: u2\n  user:\n    tokenFile: " + token_path + "\n    client-certificate-data: cert-two\n    client-key-data: key-two\n"
    files.write(first_path, first)
    files.write(second_path, second)
    files.write(token_path, "  secret-token\n")
    set merged to app_k9s_core.load_kubeconfigs([first_path, second_path])
    expect merged.ok to be yes
    expect merged.config.current_context to be "one"
    expect length(merged.config.clusters) to be 2
    expect length(merged.config.contexts) to be 2
    expect length(merged.config.users) to be 2
    set flow to app_k9s_core.resolve_context(merged.config, "one")
    expect flow.ok to be yes
    expect flow.server to be "https://c1.example:6443"
    expect flow.insecure to be yes
    expect flow.certificate_authority_data to be "ca-one"
    expect flow.namespace to be "team-a"
    expect flow.token to be "tok-one"
    set file_user to app_k9s_core.resolve_context(merged.config, "two")
    expect file_user.ok to be yes
    expect file_user.server to be "https://c2.example:6443"
    expect file_user.proxy_url to be "http://proxy.example"
    expect file_user.token to be ""
    expect file_user.client_certificate_data to be "cert-two"
    expect file_user.client_key_data to be "key-two"
    set with_token to app_k9s_core.apply_token_file(file_user)
    expect with_token.token to be "secret-token"
    files.delete(first_path)
    files.delete(second_path)
    files.delete(token_path)
end
test "k9s: parse_pod reads init containers owners and init failures"
    import app_k9s_core
    set now to app_k9s_core.parse_epoch("2026-01-03T00:00:00Z")
    set raw to json.parse("{\"metadata\":{\"name\":\"init-0\",\"namespace\":\"default\",\"creationTimestamp\":\"2026-01-02T00:00:00Z\",\"ownerReferences\":[{\"name\":\"init-rs\",\"kind\":\"ReplicaSet\"}]},\"spec\":{\"initContainers\":[{\"name\":\"setup\",\"image\":\"busybox\"}],\"containers\":[{\"name\":\"app\",\"image\":\"app:1\"}]},\"status\":{\"phase\":\"Pending\",\"initContainerStatuses\":[{\"name\":\"setup\",\"ready\":false,\"restartCount\":2,\"state\":{\"waiting\":{\"reason\":\"CrashLoopBackOff\"}}}],\"containerStatuses\":[{\"name\":\"app\",\"ready\":false,\"restartCount\":1,\"state\":{\"waiting\":{\"reason\":\"PodInitializing\"}}}]}}")
    set pod to app_k9s_core.parse_pod(raw, now)
    expect pod.owner to be "init-rs"
    expect pod.init_container_names to be ["setup"]
    expect pod.init_restarts to be 2
    expect pod.restarts to be 3
    expect pod.status to be "PodInitializing"
    expect pod.init_container_statuses[0].reason to be "CrashLoopBackOff"
    set init_only to json.parse("{\"metadata\":{\"name\":\"init-1\"},\"spec\":{\"initContainers\":[{\"name\":\"setup\",\"image\":\"busybox\"}],\"containers\":[{\"name\":\"app\",\"image\":\"app:1\"}]},\"status\":{\"phase\":\"Pending\",\"initContainerStatuses\":[{\"name\":\"setup\",\"ready\":false,\"restartCount\":0,\"state\":{\"waiting\":{\"reason\":\"ImagePullBackOff\"}}}]}}")
    set init_pod to app_k9s_core.parse_pod(init_only, now)
    expect init_pod.status to be "Init:ImagePullBackOff"
end
test "k9s: log parsing strips CRLF and level filters use presets"
    import app_k9s_core
    set entries to app_k9s_core.parse_log_entries("2026-01-02T00:00:00Z INFO ready\r\nERROR broken\r\nWARN slow\r\nCRITICAL down\r\nFATAL gone\r\n", "crlf.log")
    expect length(entries) to be 5
    expect entries[0].message to be "ready"
    expect entries[0].timestamp to be "2026-01-02T00:00:00Z"
    expect text.contains(entries[1].message, "\r") to be no
    expect app_k9s_core.severity_levels("errors") to be ["ERROR", "CRITICAL", "FATAL"]
    expect app_k9s_core.severity_levels("warn") to be ["WARN", "ERROR", "CRITICAL", "FATAL"]
    expect length(app_k9s_core.severity_levels("all")) to be 0
    expect app_k9s_core.parse_levels("warning, err, info") to be ["WARN", "ERROR", "INFO"]
    set errors to app_k9s_core.filter_log_entries(entries, app_k9s_core.severity_levels("errors"), "")
    expect length(errors) to be 3
    expect errors[0].level to be "ERROR"
    expect errors[2].level to be "FATAL"
end
test "k9s: apply_key configures levels sort field and container"
    import app_k9s_core
    set entries to app_k9s_core.parse_log_entries("INFO one\nERROR two\nWARN three\n", "x.log")
    set state to app_k9s_core.initial_state(10)
    set state.view to "logs"
    set state to app_k9s_core.apply_key(state, ":errors", 3)
    expect state.levels to be ["ERROR", "CRITICAL", "FATAL"]
    expect length(app_k9s_core.visible_logs(entries, state)) to be 1
    set state to app_k9s_core.apply_key(state, ":levels INFO,error", 3)
    expect state.levels to be ["INFO", "ERROR"]
    expect length(app_k9s_core.visible_logs(entries, state)) to be 2
    set state to app_k9s_core.apply_key(state, ":level all", 3)
    expect length(state.levels) to be 0
    expect length(app_k9s_core.visible_logs(entries, state)) to be 3
    set state to app_k9s_core.apply_key(state, ":sort CPU", 3)
    expect state.sort_field to be "cpu"
    expect state.sort_desc to be yes
    set state to app_k9s_core.apply_key(state, ":sort nope", 3)
    expect contains(state.message, "Unknown sort field") to be yes
    set state to app_k9s_core.apply_key(state, ":container sidecar", 3)
    expect state.container to be "sidecar"
end
test "k9s: command parsing honours quotes and defaults to sh"
    import app_k9s_core
    expect app_k9s_core.parse_command_words("sh -c \"echo hi\"") to be ["sh", "-c", "echo hi"]
    expect app_k9s_core.parse_command_words("  printf   'a b'  ") to be ["printf", "a b"]
    expect app_k9s_core.parse_command_words("") to be []
    expect app_k9s_core.percent_encode("a%b c") to be "a%25b%20c"
    expect app_k9s_core.percent_encode("a/b?c") to be "a%2Fb%3Fc"
    set resolved to {ok: yes, name: "dev", cluster: "c", user: "u", namespace: "apps", server: "https://dev.example", token: "", username: "", password: "", certificate_authority: "", client_certificate: "", client_key: "", insecure: no, error: ""}
    set built to app_k9s_core.build_exec_request(resolved, "apps", "web-0", "web", "")
    expect built.ok to be yes
    expect built.request.command to be ["sh"]
    set quoted to app_k9s_core.build_exec_request(resolved, "apps", "web-0", "web", "printf 'hi there'")
    expect quoted.request.command to be ["printf", "hi there"]
    expect text.contains(quoted.request.url, "command=hi%20there") to be yes
end
test "k9s: choose_container falls back to the pod container list"
    import app_k9s_core
    set pod to {container_names: ["web", "sidecar"]}
    expect app_k9s_core.choose_container(pod, "sidecar") to be "sidecar"
    expect app_k9s_core.choose_container(pod, "missing") to be "web"
    expect app_k9s_core.choose_container(pod, "") to be "web"
    set empty_pod to {container_names: []}
    expect app_k9s_core.choose_container(empty_pod, "explicit") to be "explicit"
    expect app_k9s_core.choose_container(empty_pod, "") to be "app"
end
test "k9s: parse_args accepts hardening flags and clamps numeric values"
    import app_k9s_core
    set flags to app_k9s_core.parse_args(["-A", "--levels", "errors", "--limit", "50", "--page-size", "0", "--tail", "-5"])
    expect flags.all_namespaces to be yes
    expect flags.levels to be "errors"
    expect flags.limit to be 50
    expect flags.page_size to be 15
    expect flags.tail to be 0
    set clamped to app_k9s_core.parse_args(["--page-size", "9999", "--limit", "-1", "--level", "warn"])
    expect clamped.page_size to be 200
    expect clamped.limit to be 0
    expect clamped.levels to be "warn"
    set resolved to {namespace: "default"}
    expect app_k9s_core.effective_namespace(flags, resolved) to be ""
    set namespaced to app_k9s_core.parse_args(["--namespace", "apps"])
    expect app_k9s_core.effective_namespace(namespaced, resolved) to be "apps"
    expect app_k9s_core.effective_namespace(app_k9s_core.parse_args([]), resolved) to be "default"
end
test "k9s: fetch_pod_pages follows continue tokens without duplicating rows"
    import app_k9s_core
    import app_k9s_fixtures
    set now to app_k9s_core.parse_epoch("2026-01-03T00:00:00Z")
    set result to app_k9s_fixtures.fetch_pages("https://dev.example", "default", 1, now)
    expect result.ok to be yes
    expect length(result.pods) to be 2
    expect result.pods[0].name to be "page-1"
    expect result.pods[1].name to be "page-2"
    set paths to [app_k9s_core.list_query_path("/api/v1/pods", 10, ""), app_k9s_core.list_query_path("/api/v1/pods", 0, "a b"), app_k9s_core.list_query_path("/api/v1/pods", 10, "a b")]
    expect paths[0] to be "/api/v1/pods?limit=10"
    expect paths[1] to be "/api/v1/pods?continue=a%20b"
    expect paths[2] to be "/api/v1/pods?limit=10&continue=a%20b"
end
