// app-k9s core: kubeconfig discovery, Kubernetes object parsing, resource
// quantity math, log analysis, exec request/session models, the terminal view
// state machine, and the CLI.
//
// The app can read exported Kubernetes JSON from a snapshot directory, or it
// can call the cluster API through Redblue's network client. Redblue has no
// request-header or TLS-option API, so authenticated live clusters and SPDY /
// WebSocket exec streams are recorded in docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md.
constant APP_NAME to "app-k9s"
constant APP_VERSION to "0.1.0"
constant DEFAULT_PAGE_SIZE to 15
constant DEFAULT_LOG_TAIL to 200
constant VIEW_ORDER to ["pods", "logs", "metrics", "exec"]
constant LOG_LEVEL_ORDER to ["TRACE", "DEBUG", "INFO", "NOTICE", "WARN", "ERROR", "CRITICAL", "FATAL"]
// ---- small text, number and format helpers -------------------------------
to text_value(value)
    if value is nothing then
        give back ""
    end
    give back to_text(value)
end
to char_at(value, index)
    if not is_text(value) then
        give back ""
    end
    if index < 0 or index >= length(value) then
        give back ""
    end
    give back text.slice(value, index, 1)
end
to slice_safe(value, start, count)
    if not is_text(value) then
        give back ""
    end
    set origin to start
    if origin < 0 then
        set origin to 0
    end
    if origin > length(value) then
        set origin to length(value)
    end
    set size to count
    if size < 0 then
        set size to 0
    end
    set finish to origin + size
    if finish > length(value) then
        set finish to length(value)
    end
    give back text.slice(value, origin, finish - origin)
end
to is_blank(value)
    if not is_text(value) then
        give back yes
    end
    give back text.trim(value) is ""
end
to is_not_blank(value)
    give back is_blank(value) is no
end
to is_digits(value)
    if not is_text(value) or value is "" then
        give back no
    end
    give back regex.is_match(value, "^[0-9]+$")
end
to number_or(value, fallback)
    if type_of(value) is "number" then
        give back value
    end
    set parsed to nothing
    try
        set parsed to to_number(value)
    catch error
        set parsed to nothing
    end
    if parsed is nothing then
        give back fallback
    end
    give back parsed
end
to clamp(value, low, high)
    if value < low then
        give back low
    end
    if value > high then
        give back high
    end
    give back value
end
to smaller(left, right)
    if left < right then
        give back left
    end
    give back right
end
to larger(left, right)
    if left > right then
        give back left
    end
    give back right
end
to format_decimal(value, places)
    set factor to 1
    repeat places times
        set factor to factor * 10
    end
    give back to_text(math.round(value * factor) / factor)
end
to format_bytes(value)
    set amount to value
    if amount < 0 then
        set amount to 0
    end
    if amount < 1024 then
        give back format_decimal(amount, 0) + " B"
    end
    if amount < 1048576 then
        give back format_decimal(amount / 1024, 1) + " KiB"
    end
    if amount < 1073741824 then
        give back format_decimal(amount / 1048576, 1) + " MiB"
    end
    if amount < 1099511627776 then
        give back format_decimal(amount / 1073741824, 1) + " GiB"
    end
    give back format_decimal(amount / 1099511627776, 1) + " TiB"
end
to format_millicores(value)
    set amount to value
    if amount < 0 then
        set amount to 0
    end
    if amount < 1 then
        give back format_decimal(amount, 3) + "m"
    end
    if amount < 1000 then
        give back format_decimal(amount, 0) + "m"
    end
    give back format_decimal(amount / 1000, 2)
end
to parse_epoch(value)
    if not is_text(value) or text.trim(value) is "" then
        give back 0
    end
    set stamp to 0
    try
        set stamp to time.unix(time.parse(text.trim(value)))
    catch error
        set stamp to 0
    end
    give back stamp
end
to format_age(created, now)
    set stamp to parse_epoch(created)
    if stamp <= 0 then
        give back "-"
    end
    set seconds to now - stamp
    if seconds < 0 then
        set seconds to 0
    end
    if seconds < 60 then
        give back to_text(math.floor(seconds)) + "s"
    end
    if seconds < 3600 then
        give back to_text(math.floor(seconds / 60)) + "m"
    end
    if seconds < 86400 then
        give back to_text(math.floor(seconds / 3600)) + "h"
    end
    give back to_text(math.floor(seconds / 86400)) + "d"
end
to fit(value, width)
    if width <= 0 then
        give back ""
    end
    if not is_text(value) then
        set value to to_text(value)
    end
    if length(value) > width then
        give back text.slice(value, 0, width)
    end
    give back text.pad(value, width, " ")
end
to fit_right(value, width)
    if width <= 0 then
        give back ""
    end
    if not is_text(value) then
        set value to to_text(value)
    end
    set shortened to value
    if length(value) > width then
        set shortened to text.slice(value, 0, width)
    end
    give back text.align(shortened, width, "right")
end
to bar(percent, width)
    if width <= 0 then
        give back ""
    end
    set filled to math.floor(clamp(percent, 0, 100) / 100 * width)
    set result to ""
    set index to 0
    while index < width
        if index < filled then
            set result to result + "="
        else
            set result to result + "-"
        end
        set index to index + 1
    end
    give back result
end
to ansi_clear()
    set escape to bytes.text([27])
    give back escape + "[2J" + escape + "[H"
end
to pad_hex(value)
    set digits to "0123456789abcdef"
    set high to math.floor(value / 16)
    set low to value % 16
    give back char_at(digits, high) + char_at(digits, low)
end
to percent_encode(value)
    set source to to_text(value)
    set result to ""
    set index to 0
    while index < length(source)
        set character to char_at(source, index)
        if regex.is_match(character, "^[A-Za-z0-9._~-]$") then
            set result to result + character
        else if character is " " then
            set result to result + "%20"
        else
            for each raw in bytes.from_text(character)
                set result to result + "%" + text.uppercase(pad_hex(raw))
            end
        end
        set index to index + 1
    end
    give back result
end
to split_lines(value)
    if not is_text(value) then
        give back []
    end
    give back text.split(value, "\n")
end
to split_commas(value)
    set result to []
    for each part in text.split(to_text(value), ",")
        if text.trim(part) is not "" then
            set result to push(result, text.trim(part))
        end
    end
    give back result
end
to normalize_level(value)
    set level to text.uppercase(text.trim(to_text(value)))
    if level is "WARNING" then
        give back "WARN"
    end
    if level is "ERR" then
        give back "ERROR"
    end
    if level is "CRIT" or level is "EMERG" or level is "EMERGENCY" or level is "ALERT" then
        give back "CRITICAL"
    end
    if level is "WRN" then
        give back "WARN"
    end
    if level is "INF" then
        give back "INFO"
    end
    if level is "DBG" then
        give back "DEBUG"
    end
    if level is "FATAL" or level is "PANIC" then
        give back "FATAL"
    end
    if level is "TRACE" or level is "DEBUG" or level is "INFO" or level is "NOTICE" or level is "WARN" or level is "ERROR" or level is "CRITICAL" then
        give back level
    end
    give back "UNKNOWN"
end
// ---- environment and kubeconfig ------------------------------------------
to read_env(name)
    set content to ""
    try
        set content to files.read("/proc/self/environ")
    catch error
        give back ""
    end
    set separator to bytes.text([0])
    for each entry in text.split(content, separator)
        set separator_index to text.index_of(entry, "=")
        if separator_index is not nothing then
            set key to text.slice(entry, 0, separator_index)
            if key is name then
                give back text.slice(entry, separator_index + 1, length(entry) - separator_index - 1)
            end
        end
    end
    give back ""
end
to kubeconfig_paths(value)
    set result to []
    for each part in text.split(to_text(value), ":")
        if is_not_blank(part) then
            set result to push(result, text.trim(part))
        end
    end
    give back result
end
to default_kubeconfig_paths()
    set configured to kubeconfig_paths(read_env("KUBECONFIG"))
    if length(configured) > 0 then
        give back configured
    end
    set home to read_env("HOME")
    if is_not_blank(home) then
        give back [text.trim(home) + "/.kube/config"]
    end
    give back [".kube/config"]
end
to default_kubeconfig_path()
    set paths to default_kubeconfig_paths()
    if length(paths) > 0 then
        give back paths[0]
    end
    give back ".kube/config"
end
to line_indent(line)
    set index to 0
    while index < length(line)
        set character to char_at(line, index)
        if character is " " then
            set index to index + 1
        else if character is "\t" then
            set index to index + 2
        else
            give back index
        end
    end
    give back index
end
to strip_yaml_comment(line)
    set in_single to no
    set in_double to no
    set index to 0
    while index < length(line)
        set character to char_at(line, index)
        if character is "'" and in_double is no then
            if in_single is yes then
                set in_single to no
            else
                set in_single to yes
            end
        else if character is "\"" and in_single is no then
            if in_double is yes then
                set in_double to no
            else
                set in_double to yes
            end
        else if character is "#" and in_single is no and in_double is no then
            if index is 0 then
                give back ""
            end
            set previous to char_at(line, index - 1)
            if previous is " " or previous is "\t" then
                give back text.slice(line, 0, index)
            end
        end
        set index to index + 1
    end
    give back line
end
to yaml_unquote(value)
    set text_value to text.trim(to_text(value))
    if length(text_value) >= 2 then
        set first to char_at(text_value, 0)
        set last to char_at(text_value, length(text_value) - 1)
        if first is "\"" and last is "\"" then
            give back text.slice(text_value, 1, length(text_value) - 2)
        end
        if first is "'" and last is "'" then
            give back text.slice(text_value, 1, length(text_value) - 2)
        end
    end
    give back text_value
end
to new_kube_item()
    give back {name: "", server: "", namespace: "", cluster: "", user: "", token: "", token_file: "", username: "", password: "", certificate_authority: "", certificate_authority_data: "", client_certificate: "", client_certificate_data: "", client_key: "", client_key_data: "", insecure: no, proxy_url: "", sub: ""}
end
to assign_kube_item(item, section, source)
    set separator to text.index_of(source, ":")
    if separator is nothing then
        give back item
    end
    set key to text.trim(text.slice(source, 0, separator))
    set value to yaml_unquote(text.slice(source, separator + 1, length(source) - separator - 1))
    if key is "name" then
        set item.name to value
    else if key is "server" then
        set item.server to value
    else if key is "namespace" then
        set item.namespace to value
    else if key is "cluster" then
        set item.cluster to value
    else if key is "user" then
        set item.user to value
    else if key is "token" then
        set item.token to value
    else if key is "tokenFile" or key is "token-file" then
        set item.token_file to value
    else if key is "username" then
        set item.username to value
    else if key is "password" then
        set item.password to value
    else if key is "certificate-authority" then
        set item.certificate_authority to value
    else if key is "certificate-authority-data" then
        set item.certificate_authority_data to value
    else if key is "client-certificate" then
        set item.client_certificate to value
    else if key is "client-certificate-data" then
        set item.client_certificate_data to value
    else if key is "client-key" then
        set item.client_key to value
    else if key is "client-key-data" then
        set item.client_key_data to value
    else if key is "proxy-url" then
        set item.proxy_url to value
    else if key is "insecure-skip-tls-verify" then
        if text.lowercase(value) is "true" or text.lowercase(value) is "yes" then
            set item.insecure to yes
        end
    end
    give back item
end
to flush_kube_item(config, section, item)
    if item is nothing then
        give back config
    end
    if section is "clusters" then
        set config.clusters to push(config.clusters, item)
    else if section is "contexts" then
        set config.contexts to push(config.contexts, item)
    else if section is "users" then
        set config.users to push(config.users, item)
    end
    give back config
end
to split_flow_map(value)
    set source to text.trim(to_text(value))
    if text.starts_with(source, "{") and text.ends_with(source, "}") then
        set source to slice_safe(source, 1, length(source) - 2)
    end
    set parts to []
    set current to ""
    set in_single to no
    set in_double to no
    set index to 0
    while index < length(source)
        set character to char_at(source, index)
        if character is "'" and in_double is no then
            if in_single is yes then
                set in_single to no
            else
                set in_single to yes
            end
            set current to current + character
        else if character is "\"" and in_single is no then
            if in_double is yes then
                set in_double to no
            else
                set in_double to yes
            end
            set current to current + character
        else if character is "," and in_single is no and in_double is no then
            if text.trim(current) is not "" then
                set parts to push(parts, text.trim(current))
            end
            set current to ""
        else
            set current to current + character
        end
        set index to index + 1
    end
    if text.trim(current) is not "" then
        set parts to push(parts, text.trim(current))
    end
    give back parts
end
to assign_flow_map(item, section, value)
    for each part in split_flow_map(value)
        set item to assign_kube_item(item, section, part)
    end
    give back item
end
to parse_kubeconfig(content)
    set config to {ok: yes, current_context: "", clusters: [], contexts: [], users: [], error: ""}
    set section to ""
    set current to nothing
    for each raw_line in split_lines(content)
        set line to strip_yaml_comment(raw_line)
        set body to text.trim(line)
        if body is not "" and body is not "---" then
            set indent to line_indent(line)
            set is_item to body is "-" or text.starts_with(body, "- ")
            if is_item then
                if section is "clusters" or section is "contexts" or section is "users" then
                    set config to flush_kube_item(config, section, current)
                    set current to new_kube_item()
                    set rest to ""
                    if text.starts_with(body, "- ") then
                        set rest to text.trim(text.slice(body, 2, length(body) - 2))
                    end
                    if rest is not "" then
                        set current to assign_kube_item(current, section, rest)
                    end
                end
            else if indent is 0 then
                set separator to text.index_of(body, ":")
                if separator is not nothing then
                    set key to text.trim(text.slice(body, 0, separator))
                    set value to text.trim(text.slice(body, separator + 1, length(body) - separator - 1))
                    if key is "current-context" then
                        set config.current_context to yaml_unquote(value)
                    else if value is "" then
                        set config to flush_kube_item(config, section, current)
                        set current to nothing
                        set section to key
                    end
                end
            else if current is not nothing then
                if section is "clusters" or section is "contexts" or section is "users" then
                    set separator to text.index_of(body, ":")
                    if separator is not nothing then
                        set key to text.trim(text.slice(body, 0, separator))
                        set value to text.trim(text.slice(body, separator + 1, length(body) - separator - 1))
                        if value is "" then
                            set current.sub to key
                        else if text.starts_with(value, "{") then
                            set current to assign_flow_map(current, section, value)
                        else
                            set current to assign_kube_item(current, section, body)
                        end
                    end
                end
            end
        end
    end
    set config to flush_kube_item(config, section, current)
    give back config
end
to load_kubeconfig(path_value)
    set content to ""
    try
        set content to files.read(path_value)
    catch error
        give back {ok: no, config: nothing, error: "cannot read kubeconfig " + path_value + ": " + to_text(error)}
    end
    give back {ok: yes, config: parse_kubeconfig(content), error: ""}
end
to load_kubeconfigs(paths)
    set merged to {ok: yes, current_context: "", clusters: [], contexts: [], users: [], error: ""}
    set loaded_count to 0
    set first_error to ""
    for each path_value in paths
        set loaded to load_kubeconfig(path_value)
        if loaded.ok is no then
            if first_error is "" then
                set first_error to loaded.error
            end
        else
            set loaded_count to loaded_count + 1
            set config to loaded.config
            if merged.current_context is "" and is_not_blank(config.current_context) then
                set merged.current_context to config.current_context
            end
            for each item in config.clusters
                set merged.clusters to push(merged.clusters, item)
            end
            for each item in config.contexts
                set merged.contexts to push(merged.contexts, item)
            end
            for each item in config.users
                set merged.users to push(merged.users, item)
            end
        end
    end
    if loaded_count is 0 then
        if first_error is "" then
            set first_error to "no kubeconfig files could be loaded"
        end
        give back {ok: no, config: nothing, error: first_error}
    end
    give back {ok: yes, config: merged, error: ""}
end
to find_named(items, name)
    for each item in items
        if item.name is name then
            give back item
        end
    end
    give back nothing
end
to resolve_context(config, requested)
    set context_name to text.trim(requested)
    if context_name is "" then
        set context_name to config.current_context
    end
    if context_name is "" and length(config.contexts) > 0 then
        set context_name to config.contexts[0].name
    end
    set context to find_named(config.contexts, context_name)
    if context is nothing then
        give back {ok: no, name: context_name, cluster: "", user: "", namespace: "default", server: "", token: "", token_file: "", username: "", password: "", certificate_authority: "", certificate_authority_data: "", client_certificate: "", client_certificate_data: "", client_key: "", client_key_data: "", insecure: no, proxy_url: "", error: "unknown context: " + context_name}
    end
    set cluster to find_named(config.clusters, context.cluster)
    set user to find_named(config.users, context.user)
    set resolved to {ok: yes, name: context_name, cluster: context.cluster, user: context.user, namespace: "default", server: "", token: "", token_file: "", username: "", password: "", certificate_authority: "", certificate_authority_data: "", client_certificate: "", client_certificate_data: "", client_key: "", client_key_data: "", insecure: no, proxy_url: "", error: ""}
    if is_not_blank(context.namespace) then
        set resolved.namespace to context.namespace
    end
    if cluster is not nothing then
        set resolved.server to cluster.server
        set resolved.certificate_authority to cluster.certificate_authority
        set resolved.certificate_authority_data to cluster.certificate_authority_data
        set resolved.proxy_url to cluster.proxy_url
        set resolved.insecure to cluster.insecure
    end
    if user is not nothing then
        set resolved.token to user.token
        set resolved.token_file to user.token_file
        set resolved.username to user.username
        set resolved.password to user.password
        set resolved.client_certificate to user.client_certificate
        set resolved.client_certificate_data to user.client_certificate_data
        set resolved.client_key to user.client_key
        set resolved.client_key_data to user.client_key_data
    end
    give back resolved
end
to apply_token_file(resolved)
    if is_not_blank(resolved.token) or is_blank(resolved.token_file) then
        give back resolved
    end
    set content to ""
    try
        set content to files.read(text.trim(resolved.token_file))
    catch error
        give back resolved
    end
    set token to text.trim(content)
    if token is not "" then
        set resolved.token to token
    end
    give back resolved
end
// ---- Kubernetes resource quantities --------------------------------------
to scale_quantity(value, factor)
    set base to number_or(value, nothing)
    if base is nothing then
        give back nothing
    end
    give back base * factor
end
to parse_quantity(value)
    if not is_text(value) then
        give back nothing
    end
    set source to text.trim(value)
    if source is "" then
        give back nothing
    end
    set direct to number_or(source, nothing)
    if direct is not nothing then
        give back direct
    end
    if text.ends_with(source, "Ki") then
        give back scale_quantity(slice_safe(source, 0, length(source) - 2), 1024)
    else if text.ends_with(source, "Mi") then
        give back scale_quantity(slice_safe(source, 0, length(source) - 2), 1048576)
    else if text.ends_with(source, "Gi") then
        give back scale_quantity(slice_safe(source, 0, length(source) - 2), 1073741824)
    else if text.ends_with(source, "Ti") then
        give back scale_quantity(slice_safe(source, 0, length(source) - 2), 1099511627776)
    else if text.ends_with(source, "Pi") then
        give back scale_quantity(slice_safe(source, 0, length(source) - 2), 1125899906842624)
    else if text.ends_with(source, "Ei") then
        give back scale_quantity(slice_safe(source, 0, length(source) - 2), 1152921504606847000)
    else if text.ends_with(source, "n") then
        give back scale_quantity(slice_safe(source, 0, length(source) - 1), 0.000000001)
    else if text.ends_with(source, "u") then
        give back scale_quantity(slice_safe(source, 0, length(source) - 1), 0.000001)
    else if text.ends_with(source, "m") then
        give back scale_quantity(slice_safe(source, 0, length(source) - 1), 0.001)
    else if text.ends_with(source, "k") then
        give back scale_quantity(slice_safe(source, 0, length(source) - 1), 1000)
    else if text.ends_with(source, "M") then
        give back scale_quantity(slice_safe(source, 0, length(source) - 1), 1000000)
    else if text.ends_with(source, "G") then
        give back scale_quantity(slice_safe(source, 0, length(source) - 1), 1000000000)
    else if text.ends_with(source, "T") then
        give back scale_quantity(slice_safe(source, 0, length(source) - 1), 1000000000000)
    else if text.ends_with(source, "P") then
        give back scale_quantity(slice_safe(source, 0, length(source) - 1), 1000000000000000)
    else if text.ends_with(source, "E") then
        give back scale_quantity(slice_safe(source, 0, length(source) - 1), 1000000000000000000)
    end
    give back nothing
end
to cpu_millicores(value)
    set quantity to parse_quantity(value)
    if quantity is nothing then
        give back 0
    end
    give back quantity * 1000
end
to memory_bytes(value)
    set quantity to parse_quantity(value)
    if quantity is nothing then
        give back 0
    end
    give back quantity
end
// ---- pod and metric parsing ----------------------------------------------
to parse_container_status(raw)
    set ready to no
    if raw.ready is yes then
        set ready to yes
    end
    set state_text to "Unknown"
    set state_reason to ""
    if is_record(raw.state) then
        if is_record(raw.state.waiting) then
            set state_text to "Waiting"
            if is_not_blank(raw.state.waiting.reason) then
                set state_reason to raw.state.waiting.reason
            end
        else if is_record(raw.state.terminated) then
            set state_text to "Terminated"
            if is_not_blank(raw.state.terminated.reason) then
                set state_reason to raw.state.terminated.reason
            end
        else if is_record(raw.state.running) then
            set state_text to "Running"
        end
    end
    give back {name: text_value(raw.name), ready: ready, restart_count: number_or(raw.restartCount, 0), state: state_text, reason: state_reason, image: text_value(raw.image)}
end
to parse_container_spec(raw)
    give back {name: to_text(raw.name), image: text_value(raw.image)}
end
to parse_pod(raw, now)
    set metadata to raw.metadata
    set spec to raw.spec
    set status to raw.status
    set name to ""
    set namespace to "default"
    set created to ""
    set uid to ""
    set labels to {}
    set owner to ""
    if is_record(metadata) then
        set name to to_text(metadata.name)
        set uid to text_value(metadata.uid)
        if is_not_blank(metadata.namespace) then
            set namespace to metadata.namespace
        end
        set created to to_text(metadata.creationTimestamp)
        if is_record(metadata.labels) then
            set labels to metadata.labels
        end
        if is_list(metadata.ownerReferences) then
            if length(metadata.ownerReferences) > 0 then
                if is_record(metadata.ownerReferences[0]) then
                    set owner to text_value(metadata.ownerReferences[0].name)
                end
            end
        end
    end
    set containers to []
    set container_names to []
    if is_record(spec) and is_list(spec.containers) then
        for each raw_container in spec.containers
            set container to parse_container_spec(raw_container)
            set containers to push(containers, container)
            set container_names to push(container_names, container.name)
        end
    end
    set init_containers to []
    set init_container_names to []
    if is_record(spec) and is_list(spec.initContainers) then
        for each raw_container in spec.initContainers
            set container to parse_container_spec(raw_container)
            set init_containers to push(init_containers, container)
            set init_container_names to push(init_container_names, container.name)
        end
    end
    set statuses to []
    set ready_count to 0
    set restarts to 0
    set waiting_reason to ""
    set terminated_reason to ""
    if is_record(status) and is_list(status.containerStatuses) then
        for each raw_status in status.containerStatuses
            set status_row to parse_container_status(raw_status)
            set statuses to push(statuses, status_row)
            if status_row.ready is yes then
                set ready_count to ready_count + 1
            end
            set restarts to restarts + status_row.restart_count
            if status_row.state is "Waiting" and waiting_reason is "" then
                set waiting_reason to status_row.reason
            end
            if status_row.state is "Terminated" and terminated_reason is "" then
                set terminated_reason to status_row.reason
            end
        end
    end
    set init_statuses to []
    set init_restarts to 0
    set init_waiting_reason to ""
    set init_terminated_reason to ""
    if is_record(status) and is_list(status.initContainerStatuses) then
        for each raw_status in status.initContainerStatuses
            set status_row to parse_container_status(raw_status)
            set init_statuses to push(init_statuses, status_row)
            set init_restarts to init_restarts + status_row.restart_count
            if status_row.state is "Waiting" and init_waiting_reason is "" then
                set init_waiting_reason to status_row.reason
            end
            if status_row.state is "Terminated" and init_terminated_reason is "" then
                set init_terminated_reason to status_row.reason
            end
        end
    end
    set restarts to restarts + init_restarts
    set total to length(containers)
    if total is 0 then
        set total to length(statuses)
    end
    set phase to "Unknown"
    if is_record(status) and is_not_blank(status.phase) then
        set phase to status.phase
    end
    set display_status to phase
    if is_record(metadata) and metadata.deletionTimestamp is not nothing then
        set display_status to "Terminating"
    else if waiting_reason is not "" then
        set display_status to waiting_reason
    else if terminated_reason is not "" then
        set display_status to terminated_reason
    else if init_waiting_reason is not "" then
        set display_status to "Init:" + init_waiting_reason
    else if init_terminated_reason is not "" and init_terminated_reason is not "Completed" then
        set display_status to "Init:" + init_terminated_reason
    else if phase is "Running" and ready_count < total then
        set display_status to "NotReady"
    end
    set node to ""
    if is_record(spec) then
        set node to text_value(spec.nodeName)
    end
    set pod_ip to ""
    if is_record(status) then
        set pod_ip to text_value(status.podIP)
    end
    set image to ""
    if length(containers) > 0 then
        set image to containers[0].image
    end
    give back {name: name, namespace: namespace, uid: uid, created: created, age: format_age(created, now), phase: phase, status: display_status, ready: to_text(ready_count) + "/" + to_text(total), ready_count: ready_count, total_containers: total, restarts: restarts, init_restarts: init_restarts, node: node, pod_ip: pod_ip, owner: owner, image: image, containers: containers, container_names: container_names, container_statuses: statuses, init_containers: init_containers, init_container_names: init_container_names, init_container_statuses: init_statuses, labels: labels, cpu_millicores: 0, memory_bytes: 0, cpu_text: "-", memory_text: "-"}
end
to parse_pod_list(raw, now)
    set items to []
    if is_list(raw) then
        set items to raw
    else if is_record(raw) and is_list(raw.items) then
        set items to raw.items
    else if is_record(raw) then
        set items to [raw]
    end
    set pods to []
    for each item in items
        if is_record(item) then
            set pods to push(pods, parse_pod(item, now))
        end
    end
    give back pods
end
to parse_metrics_container(raw)
    set cpu to 0
    set memory to 0
    if is_record(raw.usage) then
        set cpu to cpu_millicores(raw.usage.cpu)
        set memory to memory_bytes(raw.usage.memory)
    end
    give back {name: text_value(raw.name), cpu_millicores: cpu, memory_bytes: memory}
end
to parse_pod_metrics(raw)
    set name to ""
    set namespace to "default"
    if is_record(raw.metadata) then
        set name to text_value(raw.metadata.name)
        if is_not_blank(raw.metadata.namespace) then
            set namespace to raw.metadata.namespace
        end
    end
    set containers to []
    set cpu_total to 0
    set memory_total to 0
    if is_list(raw.containers) then
        for each raw_container in raw.containers
            set container to parse_metrics_container(raw_container)
            set containers to push(containers, container)
            set cpu_total to cpu_total + container.cpu_millicores
            set memory_total to memory_total + container.memory_bytes
        end
    end
    give back {name: name, namespace: namespace, containers: containers, cpu_millicores: cpu_total, memory_bytes: memory_total, cpu_text: format_millicores(cpu_total), memory_text: format_bytes(memory_total)}
end
to parse_metrics_list(raw)
    set items to []
    if is_list(raw) then
        set items to raw
    else if is_record(raw) and is_list(raw.items) then
        set items to raw.items
    else if is_record(raw) then
        set items to [raw]
    end
    set metrics to []
    for each item in items
        if is_record(item) then
            set metrics to push(metrics, parse_pod_metrics(item))
        end
    end
    give back metrics
end
to find_pod_metrics(metrics, namespace, name)
    for each metric in metrics
        if metric.name is name and metric.namespace is namespace then
            give back metric
        end
    end
    give back nothing
end
to merge_metrics(pods, metrics)
    set merged to []
    for each pod in pods
        set metric to find_pod_metrics(metrics, pod.namespace, pod.name)
        set row to pod
        if metric is not nothing then
            set row.cpu_millicores to metric.cpu_millicores
            set row.memory_bytes to metric.memory_bytes
            set row.cpu_text to metric.cpu_text
            set row.memory_text to metric.memory_text
        end
        set merged to push(merged, row)
    end
    give back merged
end
// ---- logs ----------------------------------------------------------------
to split_words(value)
    set normalized to text.replace(to_text(value), "\t", " ")
    set normalized to text.replace(normalized, "\r", " ")
    set normalized to text.replace(normalized, "\n", " ")
    set words to []
    for each word in text.split(normalized, " ")
        if word is not "" then
            set words to push(words, word)
        end
    end
    give back words
end
to strip_level_prefix(message, match)
    set trimmed to text.trim(message)
    set token to text.trim(match.text)
    if text.starts_with(text.uppercase(trimmed), text.uppercase(token)) then
        set rest to text.trim(slice_safe(trimmed, length(token), length(trimmed) - length(token)))
        while text.starts_with(rest, ":") or text.starts_with(rest, "-") or text.starts_with(rest, "]")
            set rest to text.trim(slice_safe(rest, 1, length(rest) - 1))
        end
        give back rest
    end
    if text.starts_with(trimmed, "[") then
        set close to text.index_of(trimmed, "]")
        if close is not nothing then
            set inner to text.trim(slice_safe(trimmed, 1, close - 1))
            if text.uppercase(inner) is text.uppercase(token) then
                give back text.trim(slice_safe(trimmed, close + 1, length(trimmed) - close - 1))
            end
        end
    end
    give back message
end
to parse_levels(value)
    set result to []
    set normalized to text.replace(to_text(value), " ", ",")
    for each part in text.split(normalized, ",")
        if is_not_blank(part) then
            set level to normalize_level(part)
            if level is not "UNKNOWN" and not contains(result, level) then
                set result to push(result, level)
            end
        end
    end
    give back result
end
to severity_levels(value)
    set choice to text.lowercase(text.trim(to_text(value)))
    if choice is "all" or choice is "off" or choice is "none" or choice is "" then
        give back []
    end
    if choice is "errors" or choice is "error" then
        give back ["ERROR", "CRITICAL", "FATAL"]
    end
    if choice is "warn" or choice is "warnings" or choice is "warning" then
        give back ["WARN", "ERROR", "CRITICAL", "FATAL"]
    end
    if choice is "info" then
        give back ["INFO", "NOTICE", "WARN", "ERROR", "CRITICAL", "FATAL"]
    end
    if choice is "debug" then
        give back ["DEBUG", "INFO", "NOTICE", "WARN", "ERROR", "CRITICAL", "FATAL"]
    end
    if choice is "trace" then
        give back LOG_LEVEL_ORDER
    end
    give back parse_levels(choice)
end
to describe_levels(levels)
    if length(levels) is 0 then
        give back "all"
    end
    give back text.join(levels, ",")
end
to parse_log_line(raw, number, source)
    set line to text.replace(to_text(raw), "\r", "")
    set timestamp to ""
    set message to line
    if regex.is_match(line, "^[0-9]+-[0-9]+-[0-9]+T") then
        set separator to text.index_of(line, " ")
        if separator is not nothing then
            set timestamp to text.slice(line, 0, separator)
            set message to text.slice(line, separator + 1, length(line) - separator - 1)
        end
    end
    set level to "UNKNOWN"
    set match to regex.match(message, "(?i)\\b(TRACE|DEBUG|INFO|NOTICE|WARN|WARNING|ERROR|ERR|FATAL|CRITICAL|CRIT|PANIC|EMERG|ALERT)\\b")
    if is_record(match) then
        set level to normalize_level(match.text)
        set message to strip_level_prefix(message, match)
    end
    give back {number: number, raw: line, timestamp: timestamp, level: level, message: message, source: source}
end
to parse_log_entries(content, source)
    set entries to []
    set lines to split_lines(content)
    set number to 1
    for each line in lines
        if number < length(lines) or text.trim(line) is not "" then
            set entries to push(entries, parse_log_line(line, number, source))
        end
        set number to number + 1
    end
    give back entries
end
to filter_log_entries(entries, levels, search)
    set filtered to []
    set needle to text.lowercase(text.trim(search))
    for each entry in entries
        set keep to yes
        if length(levels) > 0 and not contains(levels, entry.level) then
            set keep to no
        end
        if needle is not "" then
            set haystack to text.lowercase(entry.raw + " " + entry.level + " " + entry.timestamp)
            if text.contains(haystack, needle) is no then
                set keep to no
            end
        end
        if keep is yes then
            set filtered to push(filtered, entry)
        end
    end
    give back filtered
end
to list_slice(values, start, count)
    set result to []
    if count <= 0 then
        give back result
    end
    set index to start
    if index < 0 then
        set index to 0
    end
    set last to smaller(index + count, length(values))
    while index < last
        set result to push(result, values[index])
        set index to index + 1
    end
    give back result
end
to tail_entries(entries, count)
    if count <= 0 or count >= length(entries) then
        give back entries
    end
    give back list_slice(entries, length(entries) - count, count)
end
to log_level_counts(entries)
    set counts to {TRACE: 0, DEBUG: 0, INFO: 0, NOTICE: 0, WARN: 0, ERROR: 0, CRITICAL: 0, FATAL: 0, UNKNOWN: 0}
    for each entry in entries
        if entry.level is "TRACE" then
            set counts.TRACE to counts.TRACE + 1
        else if entry.level is "DEBUG" then
            set counts.DEBUG to counts.DEBUG + 1
        else if entry.level is "INFO" then
            set counts.INFO to counts.INFO + 1
        else if entry.level is "NOTICE" then
            set counts.NOTICE to counts.NOTICE + 1
        else if entry.level is "WARN" then
            set counts.WARN to counts.WARN + 1
        else if entry.level is "ERROR" then
            set counts.ERROR to counts.ERROR + 1
        else if entry.level is "CRITICAL" then
            set counts.CRITICAL to counts.CRITICAL + 1
        else if entry.level is "FATAL" then
            set counts.FATAL to counts.FATAL + 1
        else
            set counts.UNKNOWN to counts.UNKNOWN + 1
        end
    end
    give back counts
end
// ---- exec requests and sessions ------------------------------------------
to parse_command_words(value)
    set source to to_text(value)
    set words to []
    set current to ""
    set in_single to no
    set in_double to no
    set index to 0
    while index < length(source)
        set character to char_at(source, index)
        if character is "\\" and in_single is no then
            if index + 1 < length(source) then
                set index to index + 1
                set current to current + char_at(source, index)
            end
        else if character is "'" and in_double is no then
            if in_single is yes then
                set in_single to no
            else
                set in_single to yes
            end
        else if character is "\"" and in_single is no then
            if in_double is yes then
                set in_double to no
            else
                set in_double to yes
            end
        else if (character is " " or character is "\t" or character is "\n") and in_single is no and in_double is no then
            if current is not "" then
                set words to push(words, current)
                set current to ""
            end
        else
            set current to current + character
        end
        set index to index + 1
    end
    if current is not "" then
        set words to push(words, current)
    end
    give back words
end
to build_exec_request(resolved, namespace, pod, container, command)
    if is_blank(pod) then
        give back {ok: no, request: nothing, error: "exec needs a pod name"}
    end
    set server to text.trim(resolved.server)
    if server is "" then
        give back {ok: no, request: nothing, error: "no API server in the selected context"}
    end
    set base to server
    if text.ends_with(base, "/") then
        set base to slice_safe(base, 0, length(base) - 1)
    end
    set namespace_value to namespace
    if is_blank(namespace_value) then
        set namespace_value to resolved.namespace
    end
    if is_blank(namespace_value) then
        set namespace_value to "default"
    end
    set container_value to container
    if is_blank(container_value) then
        set container_value to "app"
    end
    set path_value to "/api/v1/namespaces/" + percent_encode(namespace_value) + "/pods/" + percent_encode(pod) + "/exec"
    set query to "container=" + percent_encode(container_value) + "&stdin=1&stdout=1&stderr=1&tty=1"
    set tokens to parse_command_words(command)
    if length(tokens) is 0 then
        set tokens to ["sh"]
    end
    for each token in tokens
        set query to query + "&command=" + percent_encode(token)
    end
    set command_list to tokens
    set http_url to base + path_value + "?" + query
    set socket_url to http_url
    if text.starts_with(socket_url, "https://") then
        set socket_url to "wss://" + slice_safe(socket_url, 8, length(socket_url) - 8)
    else if text.starts_with(socket_url, "http://") then
        set socket_url to "ws://" + slice_safe(socket_url, 7, length(socket_url) - 7)
    end
    set headers to [{name: "Sec-WebSocket-Protocol", value: "v4.channel.k8s.io"}]
    if is_not_blank(resolved.token) then
        set headers to push(headers, {name: "Authorization", value: "Bearer " + resolved.token})
    end
    set request to {method: "GET", url: socket_url, http_url: http_url, path: path_value, namespace: namespace_value, pod: pod, container: container_value, command: command_list, protocol: "v4.channel.k8s.io", headers: headers}
    give back {ok: yes, request: request, error: ""}
end
to new_exec_session(request)
    give back {request: request, status: "pending", input: [], output: [], transcript: [], exit_code: nothing, bytes_in: 0, bytes_out: 0}
end
to exec_send_input(session, value)
    set line to to_text(value)
    set session.input to push(session.input, line)
    set session.transcript to push(session.transcript, "$ " + line)
    set session.bytes_in to session.bytes_in + length(line)
    set session.status to "running"
    give back session
end
to exec_apply_output(session, value)
    set chunk to to_text(value)
    for each line in split_lines(chunk)
        set session.output to push(session.output, line)
        set session.transcript to push(session.transcript, line)
    end
    set session.bytes_out to session.bytes_out + length(chunk)
    set session.status to "running"
    give back session
end
to exec_close(session, code)
    set session.exit_code to code
    set session.status to "closed"
    set session.transcript to push(session.transcript, "exit " + to_text(code))
    give back session
end
to parse_exec_replay(content, request)
    set session to new_exec_session(request)
    for each line in split_lines(content)
        if text.starts_with(line, "$ ") then
            set session to exec_send_input(session, slice_safe(line, 2, length(line) - 2))
        else if text.starts_with(line, "exit ") then
            set session to exec_close(session, number_or(slice_safe(line, 5, length(line) - 5), 0))
        else if line is not "" then
            set session.output to push(session.output, line)
            set session.transcript to push(session.transcript, line)
            set session.bytes_out to session.bytes_out + length(line)
            set session.status to "running"
        end
    end
    give back session
end
to render_exec_request(request)
    set lines to []
    set lines to push(lines, "Exec request")
    set lines to push(lines, "  namespace  " + request.namespace)
    set lines to push(lines, "  pod        " + request.pod)
    set lines to push(lines, "  container  " + request.container)
    set lines to push(lines, "  command    " + text.join(request.command, " "))
    set lines to push(lines, "  protocol   " + request.protocol)
    set lines to push(lines, "  url        " + request.url)
    for each header in request.headers
        set lines to push(lines, "  header     " + header.name + ": " + header.value)
    end
    give back text.join(lines, "\n")
end
// ---- view state ----------------------------------------------------------
to initial_state(page_size)
    set size to page_size
    if size < 1 then
        set size to DEFAULT_PAGE_SIZE
    end
    give back {view: "pods", selected: 0, offset: 0, page_size: size, sort_field: "name", sort_desc: no, search: "", levels: [], namespace: "", container: "", show_help: no, follow: yes, running: yes, message: "", context_name: "", sessions: [], active_session: -1, log_title: ""}
end
to keep_visible(state, count)
    if count <= 0 then
        set state.selected to 0
        set state.offset to 0
        give back state
    end
    set state.selected to clamp(state.selected, 0, count - 1)
    if state.selected < state.offset then
        set state.offset to state.selected
    end
    if state.selected >= state.offset + state.page_size then
        set state.offset to state.selected - state.page_size + 1
    end
    set state.offset to clamp(state.offset, 0, larger(0, count - state.page_size))
    give back state
end
to pod_matches(pod, state)
    set namespace to text.trim(state.namespace)
    if namespace is not "" and pod.namespace is not namespace then
        give back no
    end
    set needle to text.lowercase(text.trim(state.search))
    if needle is not "" then
        set haystack to text.lowercase(pod.namespace + " " + pod.name + " " + pod.status + " " + pod.node + " " + pod.image)
        if text.contains(haystack, needle) is no then
            give back no
        end
    end
    give back yes
end
to visible_pods(pods, state)
    set result to []
    for each pod in pods
        if pod_matches(pod, state) then
            set result to push(result, pod)
        end
    end
    give back result
end
to sort_pods(pods, field, descending)
    set ordered to pods
    if field is "namespace" then
        set ordered to sort(pods, "namespace")
    else if field is "status" then
        set ordered to sort(pods, "status")
    else if field is "age" then
        set ordered to sort(pods, "created")
        if descending is no then
            set ordered to reverse(ordered)
        end
        give back ordered
    else if field is "cpu" then
        set ordered to sort(pods, "cpu_millicores")
    else if field is "memory" then
        set ordered to sort(pods, "memory_bytes")
    else if field is "restarts" then
        set ordered to sort(pods, "restarts")
    else
        set ordered to sort(pods, "name")
    end
    if descending is yes then
        set ordered to reverse(ordered)
    end
    give back ordered
end
to pod_rows(pods, state)
    give back sort_pods(visible_pods(pods, state), state.sort_field, state.sort_desc)
end
to visible_logs(entries, state)
    set levels to state.levels
    if state.view is "logs" and length(state.levels) is 0 then
        set levels to []
    end
    give back filter_log_entries(entries, levels, state.search)
end
to cycle_pod_sort(field)
    if field is "name" then
        give back {field: "namespace", desc: no}
    else if field is "namespace" then
        give back {field: "status", desc: no}
    else if field is "status" then
        give back {field: "age", desc: yes}
    else if field is "age" then
        give back {field: "cpu", desc: yes}
    else if field is "cpu" then
        give back {field: "memory", desc: yes}
    else if field is "memory" then
        give back {field: "restarts", desc: yes}
    end
    give back {field: "name", desc: no}
end
to is_sort_field(value)
    set field to text.lowercase(text.trim(to_text(value)))
    if field is "name" or field is "namespace" or field is "status" or field is "age" then
        give back yes
    end
    if field is "cpu" or field is "memory" or field is "restarts" then
        give back yes
    end
    give back no
end
to view_index(view)
    set index to 0
    while index < length(VIEW_ORDER)
        if VIEW_ORDER[index] is view then
            give back index
        end
        set index to index + 1
    end
    give back 0
end
to next_view(view, delta)
    set index to view_index(view) + delta
    if index < 0 then
        set index to length(VIEW_ORDER) - 1
    end
    if index >= length(VIEW_ORDER) then
        set index to 0
    end
    give back VIEW_ORDER[index]
end
to switch_view(state, view)
    set state.view to view
    set state.selected to 0
    set state.offset to 0
    set state.message to "Showing " + view
    if view is not "logs" then
        set state.follow to no
    end
    give back state
end
to apply_key(state, key, count)
    set command to text.trim(key)
    set lowered to text.lowercase(command)
    if lowered is "q" or lowered is "quit" or lowered is "exit" then
        set state.running to no
        give back state
    end
    if text.starts_with(command, "/") then
        set state.search to text.trim(slice_safe(command, 1, length(command) - 1))
        set state.selected to 0
        set state.offset to 0
        set state.message to "Filter: " + state.search
    else if text.starts_with(command, ":") then
        set directive to text.lowercase(text.trim(slice_safe(command, 1, length(command) - 1)))
        if directive is "pods" or directive is "p" then
            set state to switch_view(state, "pods")
        else if directive is "logs" or directive is "l" then
            set state to switch_view(state, "logs")
        else if directive is "metrics" or directive is "m" then
            set state to switch_view(state, "metrics")
        else if directive is "exec" or directive is "x" then
            set state to switch_view(state, "exec")
        else if directive is "help" or directive is "h" then
            set state.show_help to yes
        else if directive is "q" or directive is "quit" then
            set state.running to no
        else if text.starts_with(directive, "ns ") then
            set state.namespace to text.trim(slice_safe(directive, 3, length(directive) - 3))
            set state.selected to 0
            set state.offset to 0
            set state.message to "Namespace: " + state.namespace
        else if directive is "all" then
            set state.namespace to ""
            set state.message to "Namespace: all"
        else if directive is "errors" or directive is "warn" or directive is "info" or directive is "debug" or directive is "trace" then
            set state.levels to severity_levels(directive)
            set state.selected to 0
            set state.offset to 0
            set state.message to "Levels: " + describe_levels(state.levels)
        else if text.starts_with(directive, "levels ") or text.starts_with(directive, "level ") then
            set offset to 7
            if text.starts_with(directive, "levels ") then
                set offset to 7
            else
                set offset to 6
            end
            set state.levels to severity_levels(slice_safe(directive, offset, length(directive) - offset))
            set state.selected to 0
            set state.offset to 0
            set state.message to "Levels: " + describe_levels(state.levels)
        else if text.starts_with(directive, "sort ") then
            set field to text.lowercase(text.trim(slice_safe(directive, 5, length(directive) - 5)))
            if is_sort_field(field) is yes then
                set state.sort_field to field
                set state.sort_desc to no
                if field is "age" or field is "cpu" or field is "memory" or field is "restarts" then
                    set state.sort_desc to yes
                end
                set state.selected to 0
                set state.offset to 0
                set state.message to "Sorted by " + field
            else
                set state.message to "Unknown sort field: " + field
            end
        else if text.starts_with(directive, "container ") then
            set state.container to text.trim(slice_safe(directive, 10, length(directive) - 10))
            set state.message to "Container: " + state.container
        else
            set state.message to "Unknown command: " + directive
        end
    else if text.starts_with(lowered, "namespace ") then
        set state.namespace to text.trim(slice_safe(command, 10, length(command) - 10))
        set state.selected to 0
        set state.offset to 0
        set state.message to "Namespace: " + state.namespace
    else if text.starts_with(lowered, "filter ") then
        set state.search to text.trim(slice_safe(command, 7, length(command) - 7))
        set state.selected to 0
        set state.offset to 0
        set state.message to "Filter: " + state.search
    else if lowered is "tab" or lowered is "t" or lowered is "right" or lowered is "]" then
        set state to switch_view(state, next_view(state.view, 1))
    else if lowered is "backtab" or lowered is "[" or lowered is "left" then
        set state to switch_view(state, next_view(state.view, -1))
    else if lowered is "p" or lowered is "pods" then
        set state to switch_view(state, "pods")
    else if lowered is "m" or lowered is "metrics" then
        set state to switch_view(state, "metrics")
    else if lowered is "l" or lowered is "logs" or lowered is "enter" then
        set state to switch_view(state, "logs")
    else if lowered is "x" or lowered is "exec" then
        set state to switch_view(state, "exec")
    else if lowered is "b" or lowered is "back" or lowered is "esc" then
        set state to switch_view(state, "pods")
    else if lowered is "j" or lowered is "down" then
        set state.selected to state.selected + 1
        set state.follow to no
        set state.message to ""
    else if lowered is "k" or lowered is "up" then
        set state.selected to state.selected - 1
        set state.follow to no
        set state.message to ""
    else if lowered is "g" or lowered is "home" then
        set state.selected to 0
        set state.follow to no
        set state.message to ""
    else if lowered is "end" then
        set state.selected to count - 1
        set state.follow to no
        set state.message to ""
    else if lowered is "next" or lowered is "pagedown" or lowered is "pgdn" then
        set state.selected to state.selected + state.page_size
        set state.follow to no
        set state.message to ""
    else if lowered is "prev" or lowered is "pageup" or lowered is "pgup" then
        set state.selected to state.selected - state.page_size
        set state.follow to no
        set state.message to ""
    else if lowered is "s" or lowered is "sort" then
        set order to cycle_pod_sort(state.sort_field)
        set state.sort_field to order.field
        set state.sort_desc to order.desc
        set state.selected to 0
        set state.offset to 0
        set state.message to "Sorted by " + order.field
    else if lowered is "f" or lowered is "follow" then
        if state.follow is yes then
            set state.follow to no
            set state.message to "Follow off"
        else
            set state.follow to yes
            set state.selected to count - 1
            set state.message to "Follow on"
        end
    else if lowered is "h" or lowered is "?" then
        if state.show_help is yes then
            set state.show_help to no
        else
            set state.show_help to yes
        end
        set state.message to ""
    else if lowered is "c" or lowered is "clear" then
        set state.message to ""
        set state.search to ""
    else if lowered is "" or lowered is "r" or lowered is "refresh" then
        set state.message to "Refreshed"
    else
        set state.message to "Unknown key: " + command
    end
    give back keep_visible(state, count)
end
// ---- rendering -----------------------------------------------------------
to pod_line(pod, selected)
    set marker to " "
    if selected is yes then
        set marker to ">"
    end
    give back marker + " " + fit(pod.namespace, 14) + " " + fit(pod.name, 28) + " " + fit_right(pod.ready, 6) + " " + fit(pod.status, 13) + " " + fit_right(to_text(pod.restarts), 4) + " " + fit_right(pod.age, 6) + " " + fit_right(pod.cpu_text, 8) + " " + fit_right(pod.memory_text, 10) + " " + fit(pod.node, 16)
end
to render_pods(view, state)
    set lines to []
    set lines to push(lines, "  " + fit("NAMESPACE", 14) + " " + fit("NAME", 28) + " " + fit_right("READY", 6) + " " + fit("STATUS", 13) + " " + fit_right("REST", 4) + " " + fit_right("AGE", 6) + " " + fit_right("CPU", 8) + " " + fit_right("MEMORY", 10) + " " + fit("NODE", 16))
    set rows to pod_rows(view.pods, state)
    if length(rows) is 0 then
        set lines to push(lines, "  (no pods match the current namespace and filter)")
    else
        set last to smaller(state.offset + state.page_size - 1, length(rows) - 1)
        for each index from state.offset to last
            set lines to push(lines, pod_line(rows[index], index is state.selected))
        end
    end
    give back lines
end
to metric_line(metric, selected)
    set marker to " "
    if selected is yes then
        set marker to ">"
    end
    set containers to to_text(length(metric.containers))
    give back marker + " " + fit(metric.namespace, 14) + " " + fit(metric.name, 34) + " " + fit_right(containers, 10) + " " + fit_right(metric.cpu_text, 10) + " " + fit_right(metric.memory_text, 12)
end
to render_metrics(view, state)
    set lines to []
    set lines to push(lines, "  " + fit("NAMESPACE", 14) + " " + fit("POD", 34) + " " + fit_right("CONTAINERS", 10) + " " + fit_right("CPU", 10) + " " + fit_right("MEMORY", 12))
    set metrics to []
    for each pod in visible_pods(view.pods, state)
        set metrics to push(metrics, {name: pod.name, namespace: pod.namespace, containers: pod.container_names, cpu_text: pod.cpu_text, memory_text: pod.memory_text, cpu_millicores: pod.cpu_millicores, memory_bytes: pod.memory_bytes})
    end
    set metrics to sort_pods(metrics, state.sort_field, state.sort_desc)
    if length(metrics) is 0 then
        set lines to push(lines, "  (no metrics available; export metrics.k8s.io JSON or run --live)")
    else
        set last to smaller(state.offset + state.page_size - 1, length(metrics) - 1)
        for each index from state.offset to last
            set lines to push(lines, metric_line(metrics[index], index is state.selected))
        end
    end
    give back lines
end
to log_line(entry, selected)
    set marker to " "
    if selected is yes then
        set marker to ">"
    end
    set timestamp to entry.timestamp
    if timestamp is "" then
        set timestamp to "-"
    end
    give back marker + " " + fit_right(to_text(entry.number), 6) + " " + fit(entry.level, 8) + " " + fit(timestamp, 24) + " " + fit(entry.message, 72)
end
to render_logs(view, state)
    set lines to []
    set lines to push(lines, "LOG  " + state.log_title + "   follow=" + to_text(state.follow) + "  filter=" + state.search)
    set entries to visible_logs(view.log_entries, state)
    if length(entries) is 0 then
        set lines to push(lines, "  (no log lines loaded; use --log FILE or select a pod with l)")
    else
        set start to state.offset
        if state.follow is yes then
            set start to larger(0, length(entries) - state.page_size)
        end
        set last to smaller(start + state.page_size - 1, length(entries) - 1)
        for each index from start to last
            set lines to push(lines, log_line(entries[index], state.follow is no and index is state.selected))
        end
    end
    give back lines
end
to render_exec(view, state)
    set lines to []
    if length(view.sessions) is 0 then
        set lines to push(lines, "  (no exec session; select a pod and press x)")
        give back lines
    end
    set index to state.active_session
    if index < 0 or index >= length(view.sessions) then
        set index to 0
    end
    set session to view.sessions[index]
    set lines to push(lines, "EXEC  " + session.status + "  " + session.request.namespace + "/" + session.request.pod + "  " + session.request.container)
    set lines to push(lines, "  command " + text.join(session.request.command, " ") + "   bytes " + to_text(session.bytes_in) + "/" + to_text(session.bytes_out))
    set start to 0
    if length(session.transcript) > state.page_size then
        set start to length(session.transcript) - state.page_size
    end
    if length(session.transcript) is 0 then
        set lines to push(lines, "  (waiting for output)")
    else
        set finish to smaller(start + state.page_size - 1, length(session.transcript) - 1)
        for each line_index from start to finish
            set lines to push(lines, "  " + session.transcript[line_index])
        end
    end
    give back lines
end
to summary_line(view, state)
    set running to 0
    set restarts to 0
    set cpu to 0
    set memory to 0
    for each pod in view.pods
        if pod.phase is "Running" then
            set running to running + 1
        end
        set restarts to restarts + pod.restarts
        set cpu to cpu + pod.cpu_millicores
        set memory to memory + pod.memory_bytes
    end
    give back "ctx=" + state.context_name + " ns=" + state.namespace + " pods=" + to_text(length(view.pods)) + " running=" + to_text(running) + " restarts=" + to_text(restarts) + " cpu=" + format_millicores(cpu) + " mem=" + format_bytes(memory)
end
to render_tabs(state)
    set parts to []
    for each view_name in VIEW_ORDER
        if view_name is state.view then
            set parts to push(parts, "[" + view_name + "]")
        else
            set parts to push(parts, " " + view_name + " ")
        end
    end
    give back text.join(parts, "")
end
to render_screen(view, state)
    set lines to []
    set lines to push(lines, ansi_clear())
    set lines to push(lines, "K9S  " + APP_NAME + " " + APP_VERSION + "  " + view.time_text)
    set lines to push(lines, summary_line(view, state))
    set lines to push(lines, render_tabs(state) + "   sort=" + state.sort_field)
    if state.view is "metrics" then
        set lines to push(lines, render_metrics(view, state))
    else if state.view is "logs" then
        set lines to push(lines, render_logs(view, state))
    else if state.view is "exec" then
        set lines to push(lines, render_exec(view, state))
    else
        set lines to push(lines, render_pods(view, state))
    end
    set lines to push(lines, "")
    if state.show_help is yes then
        set lines to push(lines, "Keys: tab next view, [/left previous view, j/k or down/up move")
        set lines to push(lines, "      g/home first, end last, next/pgdn page down, prev/pgup page up")
        set lines to push(lines, "      p pods, m metrics, l logs, x exec, b back, s sort, f follow")
        set lines to push(lines, "      /TEXT filter, :ns NAME namespace, :all all namespaces, h help, q quit")
    else
        set lines to push(lines, "Keys: tab view  j/k move  l logs  x exec  m metrics  p pods  s sort  f follow  / filter  : command  h help  q quit")
    end
    set lines to push(lines, state.message)
    give back text.join(lines, "\n")
end
to help_text()
    give back APP_NAME + " " + APP_VERSION + " - a Kubernetes cluster TUI\n\nUsage:\n  rb run src/app-k9s.rb --kubeconfig ~/.kube/config\n  rb run src/app-k9s.rb --snapshot DIR\n  rb run src/app-k9s.rb --pods pods.json --metrics metrics.json --log app.log\n  rb run src/app-k9s.rb --kubeconfig FILE --live --namespace default\n  rb run src/app-k9s.rb --once --pods pods.json\n  rb run src/app-k9s.rb --json --pods pods.json --metrics metrics.json\n  rb run src/app-k9s.rb --exec --pod NAME --container NAME --command \"sh -c ls\"\n\nOptions:\n  --kubeconfig FILE   kubeconfig file or colon-separated list (default $KUBECONFIG)\n  --context NAME      context to use (default current-context)\n  --namespace NAME    namespace filter\n  --all-namespaces    show every namespace (-A)\n  --snapshot DIR      read DIR/pods.json, DIR/metrics.json and DIR/logs\n  --pods FILE         Kubernetes PodList JSON\n  --metrics FILE      metrics.k8s.io PodMetricsList JSON\n  --log FILE          Kubernetes log text to display\n  --replay FILE       recorded exec transcript\n  --live              call the API server with Redblue network.get\n  --server URL        API server override\n  --page-size N       rows per page (default 15)\n  --tail N            log lines to keep (default 200)\n  --limit N           pod API page size when --live follows continue tokens\n  --levels LIST       log levels to show, e.g. ERROR,WARN (default all)\n  --sort FIELD        name, namespace, status, age, cpu, memory, restarts\n  --once              print one view and exit\n  --json              print pods and metrics as JSON and exit\n  --exec              build an exec request (or replay a transcript)\n  --pod NAME          pod for --exec\n  --container NAME    container for --exec and logs\n  --command TEXT      command for --exec (default sh; quotes are honoured)\n  --help              show this help\n  --version           show the version\n\nKeys:\n  tab / [            next or previous view\n  j/down, k/up       move the selection\n  next/prev          page down or up\n  g/home, end        first or last row\n  p                  pods view\n  m                  metrics view\n  l / Enter          logs view\n  x                  exec view\n  b / esc            back to pods\n  s                  cycle sort: name, namespace, status, age, cpu, memory, restarts\n  f                  toggle log follow\n  /TEXT              filter rows or log lines\n  :ns NAME           select a namespace\n  :all               show all namespaces\n  :levels LIST       filter logs by level; :errors, :warn, :info, :debug, :trace\n  :sort FIELD        jump directly to a sort field\n  :container NAME    choose the container for logs and exec\n  h/?                toggle help\n  c                  clear the message and filter\n  r / Enter          refresh\n  q                  quit\n\nRedblue has no request-header, TLS-option, raw-key or WebSocket API. Live\nauthenticated clusters and SPDY/WebSocket exec streams are therefore blocked;\nsee docs/ledger/app-k9s.md and docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md. Snapshot\nmode and injected transports cover the parsing, view, log and exec-session\nmodels without a cluster."
end
// ---- file and transport helpers ------------------------------------------
to load_json_file(path_value)
    if not files.exists(path_value) then
        give back {ok: no, value: nothing, error: "missing file: " + path_value}
    end
    set content to ""
    try
        set content to files.read(path_value)
    catch error
        give back {ok: no, value: nothing, error: "cannot read " + path_value + ": " + to_text(error)}
    end
    set parsed to nothing
    try
        set parsed to json.parse(content)
    catch error
        give back {ok: no, value: nothing, error: "cannot parse JSON in " + path_value + ": " + to_text(error)}
    end
    give back {ok: yes, value: parsed, error: ""}
end
to join_path(directory, name)
    if text.ends_with(directory, "/") then
        give back directory + name
    end
    give back directory + "/" + name
end
to load_snapshot(options, now)
    set pods_path to options.pods_file
    set metrics_path to options.metrics_file
    if is_not_blank(options.snapshot) then
        if pods_path is "" then
            set pods_path to join_path(options.snapshot, "pods.json")
        end
        if metrics_path is "" then
            set metrics_path to join_path(options.snapshot, "metrics.json")
        end
    end
    set pods to []
    set metrics to []
    if pods_path is not "" then
        set pods_result to load_json_file(pods_path)
        if pods_result.ok is no then
            give back {ok: no, pods: [], metrics: [], log_entries: [], error: pods_result.error}
        end
        set pods to parse_pod_list(pods_result.value, now)
    end
    if metrics_path is not "" then
        set metrics_result to load_json_file(metrics_path)
        if metrics_result.ok is yes then
            set metrics to parse_metrics_list(metrics_result.value)
        end
    end
    set merged to merge_metrics(pods, metrics)
    set entries to []
    set log_title to ""
    if is_not_blank(options.log_file) then
        set log_text to ""
        try
            set log_text to files.read(options.log_file)
        catch error
            give back {ok: no, pods: [], metrics: [], log_entries: [], error: "cannot read log " + options.log_file + ": " + to_text(error)}
        end
        set entries to tail_entries(parse_log_entries(log_text, options.log_file), options.tail)
        set log_title to options.log_file
    end
    give back {ok: yes, pods: merged, metrics: metrics, log_entries: entries, log_title: log_title, error: ""}
end
to normalize_base(value)
    set base to text.trim(to_text(value))
    if text.ends_with(base, "/") then
        set base to slice_safe(base, 0, length(base) - 1)
    end
    give back base
end
to api_url(base, path_value)
    give back normalize_base(base) + path_value
end
to default_transport(url)
    give back network.get(url)
end
to transport_body(result)
    if is_text(result) then
        give back {ok: yes, body: result, error: ""}
    end
    if is_record(result) then
        set body to ""
        if result.body is not nothing then
            set body to to_text(result.body)
        end
        set ok_value to yes
        if result.ok is no then
            set ok_value to no
        end
        give back {ok: ok_value, body: body, error: to_text(result.error)}
    end
    give back {ok: no, body: "", error: "transport returned an unsupported value"}
end
to fetch_text(url, transport)
    set result to nothing
    try
        set result to transport(url)
    catch error
        give back {ok: no, body: "", error: to_text(error)}
    end
    give back transport_body(result)
end
to fetch_json(url, transport)
    set response to fetch_text(url, transport)
    if response.ok is no then
        give back {ok: no, value: nothing, error: response.error}
    end
    set value to nothing
    try
        set value to json.parse(response.body)
    catch error
        give back {ok: no, value: nothing, error: "cannot parse API response: " + to_text(error)}
    end
    give back {ok: yes, value: value, error: ""}
end
to pod_namespace_path(namespace)
    if is_blank(namespace) then
        give back "/api/v1/pods"
    end
    give back "/api/v1/namespaces/" + percent_encode(namespace) + "/pods"
end
to pod_metrics_path(namespace)
    if is_blank(namespace) then
        give back "/apis/metrics.k8s.io/v1beta1/pods"
    end
    give back "/apis/metrics.k8s.io/v1beta1/namespaces/" + percent_encode(namespace) + "/pods"
end
to effective_namespace(options, resolved)
    if options.all_namespaces is yes then
        give back ""
    end
    set namespace to options.namespace
    if is_blank(namespace) then
        set namespace to resolved.namespace
    end
    give back namespace
end
to list_query_path(path_value, limit, cursor)
    set query to ""
    if limit > 0 then
        set query to "limit=" + to_text(limit)
    end
    if is_not_blank(cursor) then
        if query is not "" then
            set query to query + "&continue=" + percent_encode(cursor)
        else
            set query to query + "continue=" + percent_encode(cursor)
        end
    end
    if query is "" then
        give back path_value
    end
    give back path_value + "?" + query
end
to fetch_pod_pages(base, namespace, limit, transport, now)
    set collected to []
    set cursor to ""
    set pages to 0
    while pages < 1000
        set request_path to list_query_path(pod_namespace_path(namespace), limit, cursor)
        set response to fetch_json(api_url(base, request_path), transport)
        if response.ok is no then
            give back {ok: no, pods: [], error: response.error}
        end
        for each page_pod in parse_pod_list(response.value, now)
            set collected to push(collected, page_pod)
        end
        set next_cursor to ""
        if is_record(response.value) then
            if is_record(response.value.metadata) then
                set next_cursor to text.trim(text_value(response.value.metadata.continue))
            end
        end
        if next_cursor is "" or next_cursor is cursor then
            give back {ok: yes, pods: collected, error: ""}
        end
        set cursor to next_cursor
        set pages to pages + 1
    end
    give back {ok: yes, pods: collected, error: ""}
end
to load_api_data(options, resolved, transport, now)
    set base to resolved.server
    if is_not_blank(options.server) then
        set base to options.server
    end
    if is_blank(base) then
        give back {ok: no, pods: [], metrics: [], log_entries: [], error: "no API server configured"}
    end
    set namespace to effective_namespace(options, resolved)
    set pods_result to fetch_pod_pages(base, namespace, options.limit, transport, now)
    if pods_result.ok is no then
        give back {ok: no, pods: [], metrics: [], log_entries: [], error: pods_result.error}
    end
    set pods to pods_result.pods
    set metrics to []
    set metrics_response to fetch_json(api_url(base, pod_metrics_path(namespace)), transport)
    if metrics_response.ok is yes then
        set metrics to parse_metrics_list(metrics_response.value)
    end
    set merged to merge_metrics(pods, metrics)
    set entries to []
    give back {ok: yes, pods: merged, metrics: metrics, log_entries: entries, log_title: "", error: ""}
end
to snapshot_log_candidates(options, namespace, pod, container)
    set candidates to []
    if is_not_blank(options.snapshot) then
        set candidates to push(candidates, join_path(join_path(join_path(options.snapshot, "logs"), namespace), pod + "_" + container + ".log"))
        set candidates to push(candidates, join_path(join_path(join_path(options.snapshot, "logs"), namespace), pod + ".log"))
        set candidates to push(candidates, join_path(options.snapshot, "logs/" + pod + "_" + container + ".log"))
        set candidates to push(candidates, join_path(options.snapshot, "logs/" + pod + ".log"))
    end
    give back candidates
end
to load_pod_log(options, resolved, namespace, pod, container, transport)
    if is_not_blank(options.snapshot) then
        for each candidate in snapshot_log_candidates(options, namespace, pod, container)
            if files.exists(candidate) then
                set content to ""
                try
                    set content to files.read(candidate)
                catch error
                    give back {ok: no, entries: [], title: "", error: to_text(error)}
                end
                give back {ok: yes, entries: tail_entries(parse_log_entries(content, candidate), options.tail), title: candidate, error: ""}
            end
        end
    end
    if is_not_blank(options.log_file) then
        set content to ""
        try
            set content to files.read(options.log_file)
        catch error
            give back {ok: no, entries: [], title: "", error: to_text(error)}
        end
        give back {ok: yes, entries: tail_entries(parse_log_entries(content, options.log_file), options.tail), title: options.log_file, error: ""}
    end
    if is_not_blank(resolved.server) then
        set base to resolved.server
        if is_not_blank(options.server) then
            set base to options.server
        end
        set path_value to "/api/v1/namespaces/" + percent_encode(namespace) + "/pods/" + percent_encode(pod) + "/log?container=" + percent_encode(container) + "&timestamps=true&tailLines=" + to_text(options.tail)
        set response to fetch_text(api_url(base, path_value), transport)
        if response.ok is yes then
            give back {ok: yes, entries: tail_entries(parse_log_entries(response.body, namespace + "/" + pod), options.tail), title: namespace + "/" + pod, error: ""}
        end
        if response.error is not "" then
            give back {ok: no, entries: [], title: "", error: response.error}
        end
    end
    give back {ok: no, entries: [], title: "", error: "no log source for " + namespace + "/" + pod}
end
// ---- argument parsing ----------------------------------------------------
to default_options()
    give back {help: no, version: no, once: no, json: no, live: no, exec: no, all_namespaces: no, kubeconfig: "", context: "", namespace: "", snapshot: "", pods_file: "", metrics_file: "", log_file: "", replay: "", server: "", page_size: DEFAULT_PAGE_SIZE, tail: DEFAULT_LOG_TAIL, limit: 0, levels: "", sort: "name", pod: "", container: "", command: "sh", unknown: []}
end
to apply_option(options, name, value)
    if name is "--help" or name is "-h" then
        set options.help to yes
    else if name is "--version" or name is "-v" then
        set options.version to yes
    else if name is "--once" or name is "-1" then
        set options.once to yes
    else if name is "--json" then
        set options.json to yes
        set options.once to yes
    else if name is "--live" then
        set options.live to yes
    else if name is "--all-namespaces" or name is "-A" then
        set options.all_namespaces to yes
    else if name is "--exec" or name is "-x" then
        set options.exec to yes
    else if name is "--kubeconfig" then
        set options.kubeconfig to value
    else if name is "--context" then
        set options.context to value
    else if name is "--namespace" or name is "-n" then
        set options.namespace to value
    else if name is "--snapshot" then
        set options.snapshot to value
    else if name is "--pods" then
        set options.pods_file to value
    else if name is "--metrics" then
        set options.metrics_file to value
    else if name is "--log" then
        set options.log_file to value
    else if name is "--replay" then
        set options.replay to value
    else if name is "--server" then
        set options.server to value
    else if name is "--page-size" then
        set options.page_size to number_or(value, DEFAULT_PAGE_SIZE)
    else if name is "--tail" then
        set options.tail to number_or(value, DEFAULT_LOG_TAIL)
    else if name is "--limit" then
        set options.limit to number_or(value, 0)
    else if name is "--levels" or name is "--level" then
        set options.levels to value
    else if name is "--sort" then
        set options.sort to value
    else if name is "--pod" then
        set options.pod to value
    else if name is "--container" or name is "-c" then
        set options.container to value
    else if name is "--command" then
        set options.command to value
    else
        set options.unknown to push(options.unknown, name)
    end
    give back options
end
to option_takes_value(name)
    if name is "--kubeconfig" or name is "--context" or name is "--namespace" or name is "-n" then
        give back yes
    end
    if name is "--snapshot" or name is "--pods" or name is "--metrics" or name is "--log" then
        give back yes
    end
    if name is "--replay" or name is "--server" or name is "--page-size" or name is "--tail" then
        give back yes
    end
    if name is "--limit" or name is "--levels" or name is "--level" then
        give back yes
    end
    if name is "--sort" or name is "--pod" or name is "--container" or name is "-c" or name is "--command" then
        give back yes
    end
    give back no
end
to normalize_options(options)
    set options.page_size to math.floor(options.page_size)
    if options.page_size < 1 then
        set options.page_size to DEFAULT_PAGE_SIZE
    end
    if options.page_size > 200 then
        set options.page_size to 200
    end
    set options.tail to math.floor(options.tail)
    if options.tail < 0 then
        set options.tail to 0
    end
    if options.tail > 100000 then
        set options.tail to 100000
    end
    set options.limit to math.floor(options.limit)
    if options.limit < 0 then
        set options.limit to 0
    end
    if options.limit > 10000 then
        set options.limit to 10000
    end
    give back options
end
to parse_args(arguments)
    set options to default_options()
    set index to 0
    while index < length(arguments)
        set token to arguments[index]
        set name to token
        set value to ""
        set inline to no
        if text.starts_with(token, "--") then
            set separator to text.index_of(token, "=")
            if separator is not nothing then
                set name to text.slice(token, 0, separator)
                set value to text.slice(token, separator + 1, length(token) - separator - 1)
                set inline to yes
            end
        end
        if option_takes_value(name) is yes and inline is no then
            if index + 1 < length(arguments) then
                set index to index + 1
                set value to arguments[index]
            end
        end
        set options to apply_option(options, name, value)
        set index to index + 1
    end
    give back normalize_options(options)
end
// ---- app data flow -------------------------------------------------------
to resolve_options_context(options)
    set candidates to kubeconfig_paths(options.kubeconfig)
    if length(candidates) is 0 then
        set candidates to default_kubeconfig_paths()
    end
    set paths to []
    for each path_value in candidates
        if files.exists(path_value) then
            set paths to push(paths, path_value)
        end
    end
    if length(paths) is 0 then
        if is_not_blank(options.server) then
            set namespace to effective_namespace(options, {namespace: "default"})
            if is_blank(namespace) then
                set namespace to "default"
            end
            set direct to {ok: yes, name: "(server)", cluster: "", user: "", namespace: namespace, server: options.server, token: "", token_file: "", username: "", password: "", certificate_authority: "", certificate_authority_data: "", client_certificate: "", client_certificate_data: "", client_key: "", client_key_data: "", insecure: no, proxy_url: "", error: ""}
            give back {ok: yes, resolved: direct, error: ""}
        end
        set missing to ""
        if length(candidates) > 0 then
            set missing to candidates[0]
        end
        give back {ok: no, resolved: {ok: no, name: "", cluster: "", user: "", namespace: "default", server: "", token: "", token_file: "", username: "", password: "", certificate_authority: "", certificate_authority_data: "", client_certificate: "", client_certificate_data: "", client_key: "", client_key_data: "", insecure: no, proxy_url: "", error: ""}, error: "kubeconfig not found: " + missing}
    end
    set loaded to load_kubeconfigs(paths)
    if loaded.ok is no then
        give back {ok: no, resolved: nothing, error: loaded.error}
    end
    set resolved to resolve_context(loaded.config, options.context)
    if resolved.ok is no then
        give back {ok: no, resolved: resolved, error: resolved.error}
    end
    set resolved to apply_token_file(resolved)
    give back {ok: yes, resolved: resolved, error: ""}
end
to load_app_data(options, transport, now)
    set resolved to {ok: no, name: "", cluster: "", user: "", namespace: "default", server: "", token: "", username: "", password: "", certificate_authority: "", client_certificate: "", client_key: "", insecure: no, error: ""}
    set context_result to resolve_options_context(options)
    if context_result.ok is yes then
        set resolved to context_result.resolved
    end
    if is_not_blank(options.pods_file) or is_not_blank(options.snapshot) then
        set snapshot to load_snapshot(options, now)
        if snapshot.ok is no then
            give back {ok: no, pods: [], metrics: [], log_entries: [], log_title: "", resolved: resolved, error: snapshot.error}
        end
        give back {ok: yes, pods: snapshot.pods, metrics: snapshot.metrics, log_entries: snapshot.log_entries, log_title: snapshot.log_title, resolved: resolved, error: ""}
    end
    if options.live is yes then
        if resolved.ok is no then
            give back {ok: no, pods: [], metrics: [], log_entries: [], log_title: "", resolved: resolved, error: context_result.error}
        end
        set live to load_api_data(options, resolved, transport, now)
        if live.ok is no then
            give back {ok: no, pods: [], metrics: [], log_entries: [], log_title: "", resolved: resolved, error: live.error}
        end
        give back {ok: yes, pods: live.pods, metrics: live.metrics, log_entries: live.log_entries, log_title: live.log_title, resolved: resolved, error: ""}
    end
    give back {ok: yes, pods: [], metrics: [], log_entries: [], log_title: "", resolved: resolved, error: ""}
end
to build_view(data, state)
    give back {pods: data.pods, metrics: data.metrics, log_entries: data.log_entries, sessions: state.sessions, time_text: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S")}
end
to selected_pod(view, state)
    set rows to pod_rows(view.pods, state)
    if length(rows) is 0 then
        give back nothing
    end
    set index to clamp(state.selected, 0, length(rows) - 1)
    give back rows[index]
end
to choose_container(pod, requested)
    set wanted to text.trim(to_text(requested))
    if wanted is not "" and contains(pod.container_names, wanted) then
        give back wanted
    end
    if length(pod.container_names) > 0 then
        give back pod.container_names[0]
    end
    if wanted is not "" then
        give back wanted
    end
    give back "app"
end
to open_selected_exec(view, state, options, resolved)
    set pod to selected_pod(view, state)
    if pod is nothing then
        set state.message to "No pod selected"
        give back state
    end
    set requested to options.container
    if is_blank(requested) then
        set requested to state.container
    end
    set container to choose_container(pod, requested)
    set request_result to build_exec_request(resolved, pod.namespace, pod.name, container, options.command)
    if request_result.ok is no then
        set state.message to request_result.error
        give back state
    end
    set session to new_exec_session(request_result.request)
    if is_not_blank(options.replay) and files.exists(options.replay) then
        set session to parse_exec_replay(files.read(options.replay), request_result.request)
    end
    set state.sessions to push(state.sessions, session)
    set state.active_session to length(state.sessions) - 1
    set state to switch_view(state, "exec")
    give back state
end
to load_selected_log(data, view, state, options, resolved, transport)
    set pod to selected_pod(view, state)
    if pod is nothing then
        set state.message to "No pod selected"
        give back state
    end
    set container to choose_container(pod, state.container)
    set loaded to load_pod_log(options, resolved, pod.namespace, pod.name, container, transport)
    if loaded.ok is no then
        set state.message to loaded.error
        give back state
    end
    set data.log_entries to loaded.entries
    set state.log_title to loaded.title
    set state.search to ""
    set state.selected to length(loaded.entries) - 1
    set state.offset to larger(0, length(loaded.entries) - state.page_size)
    give back state
end
to run_once(options, transport)
    set now to time.now().seconds
    set data to load_app_data(options, transport, now)
    if data.ok is no then
        console.error("Error: " + data.error)
        give back nothing
    end
    set state to initial_state(options.page_size)
    set state.context_name to data.resolved.name
    set state.namespace to options.namespace
    if options.all_namespaces is yes then
        set state.namespace to ""
    end
    set sort_field to text.lowercase(text.trim(options.sort))
    if is_sort_field(sort_field) is no then
        set sort_field to "name"
    end
    set state.sort_field to sort_field
    if sort_field is "age" or sort_field is "cpu" or sort_field is "memory" or sort_field is "restarts" then
        set state.sort_desc to yes
    end
    set state.levels to severity_levels(options.levels)
    set state.view to "pods"
    set view to build_view(data, state)
    if options.json is yes then
        say json.stringify({context: data.resolved.name, namespace: state.namespace, pods: data.pods, metrics: data.metrics})
    else
        say render_screen(view, state)
    end
end
to run_exec_command(options, transport)
    set context_result to resolve_options_context(options)
    if context_result.ok is no then
        console.error("Error: " + context_result.error)
        give back nothing
    end
    set request_result to build_exec_request(context_result.resolved, options.namespace, options.pod, options.container, options.command)
    if request_result.ok is no then
        console.error("Error: " + request_result.error)
        give back nothing
    end
    if is_not_blank(options.replay) and files.exists(options.replay) then
        set session to parse_exec_replay(files.read(options.replay), request_result.request)
        say render_exec_request(request_result.request)
        say ""
        for each line in session.transcript
            say line
        end
        give back nothing
    end
    say render_exec_request(request_result.request)
end
to run_tui(options, transport)
    set now to time.now().seconds
    set data to load_app_data(options, transport, now)
    if data.ok is no then
        console.error("Error: " + data.error)
        give back nothing
    end
    set state to initial_state(options.page_size)
    set state.context_name to data.resolved.name
    set state.namespace to options.namespace
    if options.all_namespaces is yes then
        set state.namespace to ""
    end
    set sort_field to text.lowercase(text.trim(options.sort))
    if is_sort_field(sort_field) is no then
        set sort_field to "name"
    end
    set state.sort_field to sort_field
    if sort_field is "age" or sort_field is "cpu" or sort_field is "memory" or sort_field is "restarts" then
        set state.sort_desc to yes
    end
    set state.levels to severity_levels(options.levels)
    set state.log_title to data.log_title
    set view to build_view(data, state)
    while state.running is yes
        say render_screen(view, state)
        print "> "
        set key to ""
        try
            set key to input()
        catch error
            set key to "q"
        end
        set rows to pod_rows(view.pods, state)
        set count to length(rows)
        if state.view is "logs" then
            set count to length(visible_logs(view.log_entries, state))
        else if state.view is "exec" then
            set count to length(view.sessions)
        end
        if text.lowercase(text.trim(key)) is "l" or text.trim(key) is "Enter" then
            if state.view is not "logs" then
                set state to load_selected_log(data, view, state, options, data.resolved, transport)
            else
                set state to apply_key(state, key, count)
            end
        else if text.lowercase(text.trim(key)) is "x" then
            set state to open_selected_exec(view, state, options, data.resolved)
        else
            set state to apply_key(state, key, count)
        end
        if state.view is "logs" then
            set count to length(visible_logs(view.log_entries, state))
        end
        set state to keep_visible(state, count)
        set view to build_view(data, state)
    end
    say "Goodbye."
end
to main(arguments)
    set options to parse_args(arguments)
    if options.help is yes then
        say help_text()
        give back nothing
    end
    if options.version is yes then
        say APP_NAME + " " + APP_VERSION
        give back nothing
    end
    if length(options.unknown) > 0 then
        console.error("Unknown option: " + options.unknown[0])
        console.error("Run with --help for usage.")
        give back nothing
    end
    if options.exec is yes then
        run_exec_command(options, default_transport)
        give back nothing
    end
    if options.once is yes or options.json is yes then
        run_once(options, default_transport)
        give back nothing
    end
    run_tui(options, default_transport)
end
