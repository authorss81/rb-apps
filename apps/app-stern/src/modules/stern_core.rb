// app-stern core: a multi-pod Kubernetes log tailer ported from stern's
// watch/list/log multiplexing design.  The app keeps the transport injectable
// so the watch, reconnect, filtering, multiplexing and cancellation models are
// deterministic and testable without a cluster.
//
// The Kubernetes watch and log endpoints are plain HTTP text responses.  This
// core builds the exact request paths (server-side namespace, selector,
// container, since, tail and timestamp parameters) and then performs the
// client-side work the API cannot do: pod-query and line regex filters,
// resource-version reconnect tracking and duplicate suppression.
module Stern
    constant STERN_NAME to "app-stern"
    constant STERN_VERSION to "0.1.0"
    constant STERN_DEFAULT_TAIL to 200
    constant STERN_DEFAULT_POLL to 1
    constant STERN_DEFAULT_MAX_LOG_REQUESTS to 50
    constant STERN_MAX_TAIL to 100000
    constant STERN_MAX_DEDUP to 20000
    constant STERN_MAX_LOG_REQUESTS to 1000
    constant STERN_COLOR_PALETTE to ["31", "32", "33", "34", "35", "36", "91", "92", "93", "94", "95", "96"]
    to stern_text(value)
        if value is nothing then
            give back ""
        end
        give back to_text(value)
    end
    to stern_get(value, field, fallback)
        if is_record(value) is no then
            give back fallback
        end
        for each stern_get__key in keys(value)
            if stern_get__key is field then
                give back collections.field(value, field)
            end
        end
        give back fallback
    end
    to stern_record_set(record, field, value)
        set stern_record_set__names to []
        set stern_record_set__values to []
        set stern_record_set__found to no
        for each stern_record_set__name in keys(record)
            set stern_record_set__names to push(stern_record_set__names, stern_record_set__name)
            if stern_record_set__name is field then
                set stern_record_set__values to push(stern_record_set__values, value)
                set stern_record_set__found to yes
            else
                set stern_record_set__values to push(stern_record_set__values, collections.field(record, stern_record_set__name))
            end
        end
        if stern_record_set__found is no then
            set stern_record_set__names to push(stern_record_set__names, field)
            set stern_record_set__values to push(stern_record_set__values, value)
        end
        give back collections.namedtuple(stern_record_set__names, stern_record_set__values)
    end
    to stern_replace_stream(state, stream)
        set stern_replace_stream__out to []
        for each stern_replace_stream__current in state.streams
            if stern_replace_stream__current.key is stream.key then
                set stern_replace_stream__out to push(stern_replace_stream__out, stream)
            else
                set stern_replace_stream__out to push(stern_replace_stream__out, stern_replace_stream__current)
            end
        end
        set state.streams to stern_replace_stream__out
        give back state
    end
    to stern_list_has(values, wanted)
        if is_list(values) is no then
            give back no
        end
        for each stern_list_has__value in values
            if stern_list_has__value is wanted then
                give back yes
            end
        end
        give back no
    end
    to stern_list_concat(left, right)
        set stern_list_concat__out to []
        if is_list(left) then
            for each stern_list_concat__item in left
                set stern_list_concat__out to push(stern_list_concat__out, stern_list_concat__item)
            end
        end
        if is_list(right) then
            for each stern_list_concat__item in right
                set stern_list_concat__out to push(stern_list_concat__out, stern_list_concat__item)
            end
        end
        give back stern_list_concat__out
    end
    to stern_tail_list(values, keep)
        if is_list(values) is no then
            give back []
        end
        if keep <= 0 then
            give back []
        end
        if length(values) <= keep then
            give back values
        end
        set stern_tail_list__out to []
        set stern_tail_list__index to length(values) - keep
        while stern_tail_list__index < length(values)
            set stern_tail_list__out to push(stern_tail_list__out, values[stern_tail_list__index])
            set stern_tail_list__index to stern_tail_list__index + 1
        end
        give back stern_tail_list__out
    end
    to stern_char_at(value, index)
        if is_text(value) is no then
            give back ""
        end
        if index < 0 or index >= length(value) then
            give back ""
        end
        give back text.slice(value, index, 1)
    end
    to stern_slice(value, start, count)
        if is_text(value) is no then
            give back ""
        end
        set stern_slice__origin to start
        if stern_slice__origin < 0 then
            set stern_slice__origin to 0
        end
        if stern_slice__origin > length(value) then
            set stern_slice__origin to length(value)
        end
        set stern_slice__size to count
        if stern_slice__size < 0 then
            set stern_slice__size to 0
        end
        set stern_slice__finish to stern_slice__origin + stern_slice__size
        if stern_slice__finish > length(value) then
            set stern_slice__finish to length(value)
        end
        give back text.slice(value, stern_slice__origin, stern_slice__finish - stern_slice__origin)
    end
    to stern_is_blank(value)
        if is_text(value) is no then
            give back yes
        end
        give back text.trim(value) is ""
    end
    to stern_is_not_blank(value)
        give back stern_is_blank(value) is no
    end
    to stern_is_digits(value)
        if is_text(value) is no or value is "" then
            give back no
        end
        give back regex.is_match(value, "^[0-9]+$")
    end
    to stern_parse_number(value)
        set stern_parse_number__parsed to nothing
        try
            set stern_parse_number__parsed to to_number(text.trim(to_text(value)))
        catch stern_parse_number__problem
            set stern_parse_number__parsed to nothing
        end
        give back stern_parse_number__parsed
    end
    to stern_parse_int(value)
        if is_text(value) is no then
            give back nothing
        end
        set stern_parse_int__source to text.trim(value)
        if stern_parse_int__source is "" then
            give back nothing
        end
        if regex.is_match(stern_parse_int__source, "^-?[0-9]+$") is no then
            give back nothing
        end
        give back to_number(stern_parse_int__source)
    end
    to stern_clamp(value, low, high)
        if value < low then
            give back low
        end
        if value > high then
            give back high
        end
        give back value
    end
    to stern_min(left, right)
        if left < right then
            give back left
        end
        give back right
    end
    to stern_max(left, right)
        if left > right then
            give back left
        end
        give back right
    end
    to stern_split_lines(value)
        if is_text(value) is no then
            give back []
        end
        give back text.split(value, "\n")
    end
    to stern_split_csv(value)
        set stern_split_csv__out to []
        if is_text(value) is no or text.trim(value) is "" then
            give back stern_split_csv__out
        end
        for each stern_split_csv__part in text.split(value, ",")
            set stern_split_csv__clean to text.trim(stern_split_csv__part)
            if stern_split_csv__clean is not "" then
                set stern_split_csv__out to push(stern_split_csv__out, stern_split_csv__clean)
            end
        end
        give back stern_split_csv__out
    end
    to stern_percent_encode(value)
        set stern_percent_encode__source to to_text(value)
        set stern_percent_encode__digits to "0123456789ABCDEF"
        set stern_percent_encode__out to ""
        set stern_percent_encode__index to 0
        while stern_percent_encode__index < length(stern_percent_encode__source)
            set stern_percent_encode__character to stern_char_at(stern_percent_encode__source, stern_percent_encode__index)
            if regex.is_match(stern_percent_encode__character, "^[A-Za-z0-9._~-]$") then
                set stern_percent_encode__out to stern_percent_encode__out + stern_percent_encode__character
            else
                for each stern_percent_encode__byte in bytes.from_text(stern_percent_encode__character)
                    set stern_percent_encode__high to math.floor(stern_percent_encode__byte / 16)
                    set stern_percent_encode__low to stern_percent_encode__byte % 16
                    set stern_percent_encode__out to stern_percent_encode__out + "%" + stern_char_at(stern_percent_encode__digits, stern_percent_encode__high) + stern_char_at(stern_percent_encode__digits, stern_percent_encode__low)
                end
            end
            set stern_percent_encode__index to stern_percent_encode__index + 1
        end
        give back stern_percent_encode__out
    end
    to stern_regex_ok(pattern)
        if pattern is "" then
            give back yes
        end
        try
            regex.is_match("", pattern)
            give back yes
        catch stern_regex_ok__problem
            give back no
        end
    end
    to stern_regex_any(value, patterns)
        if is_list(patterns) is no or length(patterns) is 0 then
            give back no
        end
        for each stern_regex_any__pattern in patterns
            try
                if regex.is_match(value, stern_regex_any__pattern) then
                    give back yes
                end
            catch stern_regex_any__problem
                give back no
            end
        end
        give back no
    end
    to stern_parse_duration(value)
        set stern_parse_duration__source to text.lowercase(text.trim(stern_text(value)))
        if stern_parse_duration__source is "" then
            give back nothing
        end
        set stern_parse_duration__total to 0
        set stern_parse_duration__index to 0
        set stern_parse_duration__found to no
        while stern_parse_duration__index < length(stern_parse_duration__source)
            set stern_parse_duration__number to ""
            while stern_parse_duration__index < length(stern_parse_duration__source)
                set stern_parse_duration__char to stern_char_at(stern_parse_duration__source, stern_parse_duration__index)
                if regex.is_match(stern_parse_duration__char, "^[0-9.]$") then
                    set stern_parse_duration__number to stern_parse_duration__number + stern_parse_duration__char
                    set stern_parse_duration__index to stern_parse_duration__index + 1
                else
                    break
                end
            end
            if stern_parse_duration__number is "" then
                give back nothing
            end
            set stern_parse_duration__amount to stern_parse_number(stern_parse_duration__number)
            if stern_parse_duration__amount is nothing then
                give back nothing
            end
            set stern_parse_duration__unit to ""
            while stern_parse_duration__index < length(stern_parse_duration__source)
                set stern_parse_duration__char to stern_char_at(stern_parse_duration__source, stern_parse_duration__index)
                if regex.is_match(stern_parse_duration__char, "^[a-z]$") then
                    set stern_parse_duration__unit to stern_parse_duration__unit + stern_parse_duration__char
                    set stern_parse_duration__index to stern_parse_duration__index + 1
                else
                    break
                end
            end
            set stern_parse_duration__seconds to nothing
            if stern_parse_duration__unit is "s" then
                set stern_parse_duration__seconds to stern_parse_duration__amount
            else if stern_parse_duration__unit is "ms" then
                set stern_parse_duration__seconds to stern_parse_duration__amount / 1000
            else if stern_parse_duration__unit is "m" then
                set stern_parse_duration__seconds to stern_parse_duration__amount * 60
            else if stern_parse_duration__unit is "h" then
                set stern_parse_duration__seconds to stern_parse_duration__amount * 3600
            else if stern_parse_duration__unit is "d" then
                set stern_parse_duration__seconds to stern_parse_duration__amount * 86400
            else if stern_parse_duration__unit is "w" then
                set stern_parse_duration__seconds to stern_parse_duration__amount * 604800
            end
            if stern_parse_duration__seconds is nothing then
                give back nothing
            end
            set stern_parse_duration__total to stern_parse_duration__total + stern_parse_duration__seconds
            set stern_parse_duration__found to yes
        end
        if stern_parse_duration__found is no then
            give back nothing
        end
        give back stern_parse_duration__total
    end
    to stern_parse_timestamp(value)
        if stern_is_blank(value) then
            give back nothing
        end
        set stern_parse_timestamp__epoch to nothing
        try
            set stern_parse_timestamp__epoch to time.unix(time.parse(text.trim(value)))
        catch stern_parse_timestamp__problem
            set stern_parse_timestamp__epoch to nothing
        end
        give back stern_parse_timestamp__epoch
    end
    to stern_color_slot(key)
        set stern_color_slot__sum to 0
        set stern_color_slot__index to 0
        while stern_color_slot__index < length(to_text(key))
            set stern_color_slot__sum to stern_color_slot__sum + bytes.from_text(stern_char_at(to_text(key), stern_color_slot__index))[0]
            set stern_color_slot__index to stern_color_slot__index + 1
        end
        give back stern_color_slot__sum % length(STERN_COLOR_PALETTE)
    end
    to stern_color_code(key)
        give back STERN_COLOR_PALETTE[stern_color_slot(key)]
    end
    to stern_escape_code(code)
        set stern_escape_code__escape to bytes.text([27])
        give back stern_escape_code__escape + "[" + to_text(code) + "m"
    end
    to stern_next_color(state, key)
        set stern_next_color__preferred to stern_color_slot(key)
        set stern_next_color__offset to 0
        while stern_next_color__offset < length(STERN_COLOR_PALETTE)
            set stern_next_color__slot to (stern_next_color__preferred + stern_next_color__offset) % length(STERN_COLOR_PALETTE)
            set stern_next_color__candidate to STERN_COLOR_PALETTE[stern_next_color__slot]
            set stern_next_color__taken to no
            for each stern_next_color__stream in state.streams
                if stern_next_color__stream.status is not "closed" and stern_next_color__stream.color_code is stern_next_color__candidate then
                    set stern_next_color__taken to yes
                end
            end
            if stern_next_color__taken is no then
                give back stern_next_color__candidate
            end
            set stern_next_color__offset to stern_next_color__offset + 1
        end
        give back STERN_COLOR_PALETTE[0]
    end
    to stern_default_options()
        give back {help: no, version: no, namespace: "", all_namespaces: no, pod_query: "", selectors: [], containers: [], exclude_containers: [], includes: [], excludes: [], init_containers: no, since_text: "", since_seconds: 0, since_time: "", tail: STERN_DEFAULT_TAIL, timestamps: no, color: "auto", output: "default", only_log_lines: no, follow: yes, once: no, server: "", kubeconfig: "", context: "", max_log_requests: STERN_DEFAULT_MAX_LOG_REQUESTS, poll_interval: STERN_DEFAULT_POLL, max_rounds: 0, cancel_after: [], now: nothing, errors: [], unknown: []}
    end
    to stern_help_text()
        give back STERN_NAME + " " + STERN_VERSION + " - multi-pod Kubernetes log tailer\n\nUsage:\n  rb run src/app-stern.rb [options] [pod-query-regex]\n\nPod selection:\n  -n, --namespace NAME       namespace (default from kubeconfig or context)\n  -A, --all-namespaces       watch pods in every namespace\n  -l, --selector SELECTOR    Kubernetes label selector (server-side)\n      --field-selector SEL   Kubernetes field selector (server-side)\n      --container NAME       only stream this container (repeatable)\n      --exclude-container N  skip this container (repeatable)\n      --init-containers      include init containers\n\nLog filtering:\n  -i, --include REGEX        keep lines matching any include regex (repeatable)\n  -e, --exclude REGEX        drop lines matching any exclude regex (repeatable)\n      --since DURATION       only lines newer than DURATION (1h30m, 10s, 2d)\n      --since-time RFC3339   only lines after an absolute time\n      --tail N               initial lines per stream (-1 for the whole log)\n  -t, --timestamps           show Kubernetes timestamps\n      --no-timestamps        hide timestamps (default)\n      --only-log-lines       print only the log message, without prefixes\n\nOutput and runtime:\n  -o, --output FORMAT        default, raw or json\n      --color MODE           auto, always or never\n      --max-log-requests N   cap concurrent log requests per round\n      --poll-interval S      seconds between watch/log rounds\n      --max-rounds N          stop after N rounds (0 means follow forever)\n      --cancel-after N       inject a Ctrl-C before round N (repeatable)\n      --server URL           Kubernetes API base such as http://127.0.0.1:8001\n      --kubeconfig FILE      accepted for compatibility; use --server for live access\n      --context NAME         accepted for compatibility\n      --once                 run one round and exit\n      --no-follow            disable the follow API parameter\n  -h, --help                 show this help\n  -V, --version              show the version\n\nCtrl-C cancels every watch and log stream and exits with status 0. Redblue has\nno OS signal handler, so interactive Ctrl-C is modelled by cancel_after/apply_key\nand the limitation is recorded in docs/ledger/app-stern.md."
    end
    to stern_parse_args(arguments)
        set stern_parse_args__options to stern_default_options()
        set stern_parse_args__positionals to []
        set stern_parse_args__index to 0
        set stern_parse_args__stop to no
        while stern_parse_args__index < length(arguments)
            set stern_parse_args__raw to arguments[stern_parse_args__index]
            set stern_parse_args__arg to stern_parse_args__raw
            set stern_parse_args__inline to ""
            set stern_parse_args__has_inline to no
            if text.starts_with(stern_parse_args__arg, "--") and text.contains(stern_parse_args__arg, "=") then
                set stern_parse_args__split to text.index_of(stern_parse_args__arg, "=")
                set stern_parse_args__inline to stern_slice(stern_parse_args__arg, stern_parse_args__split + 1, length(stern_parse_args__arg) - stern_parse_args__split - 1)
                set stern_parse_args__arg to stern_slice(stern_parse_args__arg, 0, stern_parse_args__split)
                set stern_parse_args__has_inline to yes
            end
            if stern_parse_args__stop is yes then
                set stern_parse_args__positionals to push(stern_parse_args__positionals, stern_parse_args__raw)
            else if stern_parse_args__arg is "--" then
                set stern_parse_args__stop to yes
            else if stern_parse_args__arg is "--help" or stern_parse_args__arg is "-h" then
                set stern_parse_args__options.help to yes
            else if stern_parse_args__arg is "--version" or stern_parse_args__arg is "-V" then
                set stern_parse_args__options.version to yes
            else if stern_parse_args__arg is "--all-namespaces" or stern_parse_args__arg is "-A" then
                set stern_parse_args__options.all_namespaces to yes
            else if stern_parse_args__arg is "--init-containers" then
                set stern_parse_args__options.init_containers to yes
            else if stern_parse_args__arg is "--no-init-containers" then
                set stern_parse_args__options.init_containers to no
            else if stern_parse_args__arg is "--timestamps" or stern_parse_args__arg is "-t" then
                set stern_parse_args__options.timestamps to yes
            else if stern_parse_args__arg is "--no-timestamps" then
                set stern_parse_args__options.timestamps to no
            else if stern_parse_args__arg is "--only-log-lines" then
                set stern_parse_args__options.only_log_lines to yes
            else if stern_parse_args__arg is "--follow" then
                set stern_parse_args__options.follow to yes
            else if stern_parse_args__arg is "--no-follow" then
                set stern_parse_args__options.follow to no
                set stern_parse_args__options.once to yes
            else if stern_parse_args__arg is "--once" then
                set stern_parse_args__options.once to yes
            else if stern_parse_args__arg is "--json" then
                set stern_parse_args__options.output to "json"
                set stern_parse_args__options.once to yes
            else if stern_parse_args__arg is "--namespace" or stern_parse_args__arg is "-n" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__options.namespace to stern_parse_args__inline
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__options.namespace to arguments[stern_parse_args__index]
                else
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, stern_parse_args__arg + " needs a value")
                end
            else if stern_parse_args__arg is "--selector" or stern_parse_args__arg is "-l" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__options.selectors to push(stern_parse_args__options.selectors, stern_parse_args__inline)
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__options.selectors to push(stern_parse_args__options.selectors, arguments[stern_parse_args__index])
                else
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, stern_parse_args__arg + " needs a value")
                end
            else if stern_parse_args__arg is "--field-selector" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__options.selectors to push(stern_parse_args__options.selectors, stern_parse_args__inline)
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__options.selectors to push(stern_parse_args__options.selectors, arguments[stern_parse_args__index])
                else
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, stern_parse_args__arg + " needs a value")
                end
            else if stern_parse_args__arg is "--container" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__options.containers to push(stern_parse_args__options.containers, stern_parse_args__inline)
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__options.containers to push(stern_parse_args__options.containers, arguments[stern_parse_args__index])
                else
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, stern_parse_args__arg + " needs a value")
                end
            else if stern_parse_args__arg is "--exclude-container" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__options.exclude_containers to push(stern_parse_args__options.exclude_containers, stern_parse_args__inline)
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__options.exclude_containers to push(stern_parse_args__options.exclude_containers, arguments[stern_parse_args__index])
                else
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, stern_parse_args__arg + " needs a value")
                end
            else if stern_parse_args__arg is "--include" or stern_parse_args__arg is "-i" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__options.includes to push(stern_parse_args__options.includes, stern_parse_args__inline)
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__options.includes to push(stern_parse_args__options.includes, arguments[stern_parse_args__index])
                else
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, stern_parse_args__arg + " needs a value")
                end
            else if stern_parse_args__arg is "--exclude" or stern_parse_args__arg is "-e" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__options.excludes to push(stern_parse_args__options.excludes, stern_parse_args__inline)
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__options.excludes to push(stern_parse_args__options.excludes, arguments[stern_parse_args__index])
                else
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, stern_parse_args__arg + " needs a value")
                end
            else if stern_parse_args__arg is "--since" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__options.since_text to stern_parse_args__inline
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__options.since_text to arguments[stern_parse_args__index]
                else
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, stern_parse_args__arg + " needs a value")
                end
            else if stern_parse_args__arg is "--since-time" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__options.since_time to stern_parse_args__inline
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__options.since_time to arguments[stern_parse_args__index]
                else
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, stern_parse_args__arg + " needs a value")
                end
            else if stern_parse_args__arg is "--tail" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__value to stern_parse_int(stern_parse_args__inline)
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__value to stern_parse_int(arguments[stern_parse_args__index])
                else
                    set stern_parse_args__value to nothing
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, stern_parse_args__arg + " needs a value")
                end
                if stern_parse_args__value is not nothing then
                    if stern_parse_args__value > STERN_MAX_TAIL then
                        set stern_parse_args__value to STERN_MAX_TAIL
                    end
                    set stern_parse_args__options.tail to stern_parse_args__value
                else if stern_parse_args__has_inline is yes then
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, "invalid value for --tail: " + stern_parse_args__inline)
                end
            else if stern_parse_args__arg is "--color" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__options.color to text.lowercase(stern_parse_args__inline)
                else if stern_parse_args__index + 1 < length(arguments) and text.starts_with(arguments[stern_parse_args__index + 1], "-") is no then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__options.color to text.lowercase(arguments[stern_parse_args__index])
                else
                    set stern_parse_args__options.color to "always"
                end
            else if stern_parse_args__arg is "--output" or stern_parse_args__arg is "-o" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__options.output to text.lowercase(stern_parse_args__inline)
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__options.output to text.lowercase(arguments[stern_parse_args__index])
                else
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, stern_parse_args__arg + " needs a value")
                end
            else if stern_parse_args__arg is "--max-log-requests" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__value to stern_parse_int(stern_parse_args__inline)
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__value to stern_parse_int(arguments[stern_parse_args__index])
                else
                    set stern_parse_args__value to nothing
                end
                if stern_parse_args__value is nothing then
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, "--max-log-requests needs a positive number")
                else
                    set stern_parse_args__options.max_log_requests to stern_clamp(stern_parse_args__value, 1, STERN_MAX_LOG_REQUESTS)
                end
            else if stern_parse_args__arg is "--poll-interval" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__value to stern_parse_number(stern_parse_args__inline)
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__value to stern_parse_number(arguments[stern_parse_args__index])
                else
                    set stern_parse_args__value to nothing
                end
                if stern_parse_args__value is nothing or stern_parse_args__value < 0 then
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, "--poll-interval needs a non-negative number")
                else
                    set stern_parse_args__options.poll_interval to stern_parse_args__value
                end
            else if stern_parse_args__arg is "--max-rounds" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__value to stern_parse_int(stern_parse_args__inline)
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__value to stern_parse_int(arguments[stern_parse_args__index])
                else
                    set stern_parse_args__value to nothing
                end
                if stern_parse_args__value is nothing or stern_parse_args__value < 0 then
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, "--max-rounds needs a non-negative number")
                else
                    set stern_parse_args__options.max_rounds to stern_parse_args__value
                end
            else if stern_parse_args__arg is "--cancel-after" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__values to stern_split_csv(stern_parse_args__inline)
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__values to stern_split_csv(arguments[stern_parse_args__index])
                else
                    set stern_parse_args__values to []
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, stern_parse_args__arg + " needs a value")
                end
                for each stern_parse_args__cancel in stern_parse_args__values
                    set stern_parse_args__cancel_value to stern_parse_int(stern_parse_args__cancel)
                    if stern_parse_args__cancel_value is nothing or stern_parse_args__cancel_value < 1 then
                        set stern_parse_args__options.errors to push(stern_parse_args__options.errors, "invalid value for --cancel-after: " + stern_parse_args__cancel)
                    else
                        set stern_parse_args__options.cancel_after to push(stern_parse_args__options.cancel_after, stern_parse_args__cancel_value)
                    end
                end
            else if stern_parse_args__arg is "--server" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__options.server to stern_parse_args__inline
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__options.server to arguments[stern_parse_args__index]
                else
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, stern_parse_args__arg + " needs a value")
                end
            else if stern_parse_args__arg is "--kubeconfig" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__options.kubeconfig to stern_parse_args__inline
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__options.kubeconfig to arguments[stern_parse_args__index]
                else
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, stern_parse_args__arg + " needs a value")
                end
            else if stern_parse_args__arg is "--context" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__options.context to stern_parse_args__inline
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__options.context to arguments[stern_parse_args__index]
                else
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, stern_parse_args__arg + " needs a value")
                end
            else if stern_parse_args__arg is "--now" then
                if stern_parse_args__has_inline is yes then
                    set stern_parse_args__value to stern_parse_number(stern_parse_args__inline)
                else if stern_parse_args__index + 1 < length(arguments) then
                    set stern_parse_args__index to stern_parse_args__index + 1
                    set stern_parse_args__value to stern_parse_number(arguments[stern_parse_args__index])
                else
                    set stern_parse_args__value to nothing
                end
                if stern_parse_args__value is nothing then
                    set stern_parse_args__options.errors to push(stern_parse_args__options.errors, "--now needs a number")
                else
                    set stern_parse_args__options.now to stern_parse_args__value
                end
            else if text.starts_with(stern_parse_args__arg, "-") and length(stern_parse_args__arg) > 1 then
                set stern_parse_args__options.unknown to push(stern_parse_args__options.unknown, stern_parse_args__arg)
                set stern_parse_args__options.errors to push(stern_parse_args__options.errors, "unknown option: " + stern_parse_args__arg)
            else
                set stern_parse_args__positionals to push(stern_parse_args__positionals, stern_parse_args__raw)
            end
            set stern_parse_args__index to stern_parse_args__index + 1
        end
        if length(stern_parse_args__positionals) > 0 then
            set stern_parse_args__options.pod_query to stern_parse_args__positionals[0]
            if length(stern_parse_args__positionals) > 1 then
                set stern_parse_args__options.errors to push(stern_parse_args__options.errors, "unexpected argument: " + stern_parse_args__positionals[1])
            end
        end
        if stern_parse_args__options.since_text is not "" then
            set stern_parse_args__since to stern_parse_duration(stern_parse_args__options.since_text)
            if stern_parse_args__since is nothing then
                set stern_parse_args__options.errors to push(stern_parse_args__options.errors, "invalid duration for --since: " + stern_parse_args__options.since_text)
            else
                set stern_parse_args__options.since_seconds to math.floor(stern_parse_args__since)
            end
        end
        if stern_parse_args__options.since_time is not "" then
            if stern_parse_timestamp(stern_parse_args__options.since_time) is nothing then
                set stern_parse_args__options.errors to push(stern_parse_args__options.errors, "invalid timestamp for --since-time: " + stern_parse_args__options.since_time)
            end
        end
        if stern_parse_args__options.color is not "auto" and stern_parse_args__options.color is not "always" and stern_parse_args__options.color is not "never" then
            set stern_parse_args__options.errors to push(stern_parse_args__options.errors, "invalid value for --color: " + stern_parse_args__options.color)
        end
        if stern_parse_args__options.output is not "default" and stern_parse_args__options.output is not "raw" and stern_parse_args__options.output is not "json" then
            set stern_parse_args__options.errors to push(stern_parse_args__options.errors, "invalid value for --output: " + stern_parse_args__options.output)
        end
        if stern_parse_args__options.pod_query is not "" and stern_regex_ok(stern_parse_args__options.pod_query) is no then
            set stern_parse_args__options.errors to push(stern_parse_args__options.errors, "invalid pod query regex: " + stern_parse_args__options.pod_query)
        end
        for each stern_parse_args__include in stern_parse_args__options.includes
            if stern_regex_ok(stern_parse_args__include) is no then
                set stern_parse_args__options.errors to push(stern_parse_args__options.errors, "invalid include regex: " + stern_parse_args__include)
            end
        end
        for each stern_parse_args__exclude in stern_parse_args__options.excludes
            if stern_regex_ok(stern_parse_args__exclude) is no then
                set stern_parse_args__options.errors to push(stern_parse_args__options.errors, "invalid exclude regex: " + stern_parse_args__exclude)
            end
        end
        if stern_parse_args__options.once is yes and stern_parse_args__options.max_rounds is 0 then
            set stern_parse_args__options.max_rounds to 1
        end
        give back stern_parse_args__options
    end
    to stern_parse_container_spec(raw)
        set stern_parse_container_spec__name to stern_text(stern_get(raw, "name", ""))
        set stern_parse_container_spec__image to stern_text(stern_get(raw, "image", ""))
        give back {name: stern_parse_container_spec__name, image: stern_parse_container_spec__image}
    end
    to stern_parse_pod(raw)
        set stern_parse_pod__metadata to stern_get(raw, "metadata", {})
        set stern_parse_pod__spec to stern_get(raw, "spec", {})
        set stern_parse_pod__status to stern_get(raw, "status", {})
        set stern_parse_pod__name to stern_text(stern_get(stern_parse_pod__metadata, "name", ""))
        set stern_parse_pod__namespace to stern_text(stern_get(stern_parse_pod__metadata, "namespace", "default"))
        if stern_parse_pod__namespace is "" then
            set stern_parse_pod__namespace to "default"
        end
        set stern_parse_pod__uid to stern_text(stern_get(stern_parse_pod__metadata, "uid", ""))
        set stern_parse_pod__resource_version to stern_text(stern_get(stern_parse_pod__metadata, "resourceVersion", ""))
        set stern_parse_pod__deletion to stern_get(stern_parse_pod__metadata, "deletionTimestamp", nothing)
        set stern_parse_pod__labels to stern_get(stern_parse_pod__metadata, "labels", {})
        set stern_parse_pod__containers to []
        for each stern_parse_pod__container in stern_get(stern_parse_pod__spec, "containers", [])
            if is_record(stern_parse_pod__container) then
                set stern_parse_pod__parsed to stern_parse_container_spec(stern_parse_pod__container)
                if stern_parse_pod__parsed.name is not "" then
                    set stern_parse_pod__containers to push(stern_parse_pod__containers, stern_parse_pod__parsed.name)
                end
            end
        end
        set stern_parse_pod__init_containers to []
        for each stern_parse_pod__container in stern_get(stern_parse_pod__spec, "initContainers", [])
            if is_record(stern_parse_pod__container) then
                set stern_parse_pod__parsed to stern_parse_container_spec(stern_parse_pod__container)
                if stern_parse_pod__parsed.name is not "" then
                    set stern_parse_pod__init_containers to push(stern_parse_pod__init_containers, stern_parse_pod__parsed.name)
                end
            end
        end
        set stern_parse_pod__phase to stern_text(stern_get(stern_parse_pod__status, "phase", "Unknown"))
        set stern_parse_pod__node to stern_text(stern_get(stern_parse_pod__spec, "nodeName", ""))
        set stern_parse_pod__identity to stern_parse_pod__uid
        if stern_parse_pod__identity is "" then
            set stern_parse_pod__identity to stern_parse_pod__namespace + "/" + stern_parse_pod__name
        end
        give back {name: stern_parse_pod__name, namespace: stern_parse_pod__namespace, uid: stern_parse_pod__uid, identity: stern_parse_pod__identity, resource_version: stern_parse_pod__resource_version, labels: stern_parse_pod__labels, containers: stern_parse_pod__containers, init_containers: stern_parse_pod__init_containers, phase: stern_parse_pod__phase, node: stern_parse_pod__node, terminating: stern_parse_pod__deletion is not nothing, present: yes}
    end
    to stern_parse_pod_list_body(body)
        set stern_parse_pod_list_body__parsed to nothing
        try
            set stern_parse_pod_list_body__parsed to json.parse(body)
        catch stern_parse_pod_list_body__problem
            give back {ok: no, pods: [], resource_version: "", error: "cannot parse pod list: " + to_text(stern_parse_pod_list_body__problem)}
        end
        set stern_parse_pod_list_body__items to []
        set stern_parse_pod_list_body__resource_version to ""
        if is_list(stern_parse_pod_list_body__parsed) then
            set stern_parse_pod_list_body__items to stern_parse_pod_list_body__parsed
        else if is_record(stern_parse_pod_list_body__parsed) then
            if is_list(stern_get(stern_parse_pod_list_body__parsed, "items", nothing)) then
                set stern_parse_pod_list_body__items to stern_get(stern_parse_pod_list_body__parsed, "items", [])
                set stern_parse_pod_list_body__metadata to stern_get(stern_parse_pod_list_body__parsed, "metadata", {})
                set stern_parse_pod_list_body__resource_version to stern_text(stern_get(stern_parse_pod_list_body__metadata, "resourceVersion", ""))
            else
                set stern_parse_pod_list_body__items to [stern_parse_pod_list_body__parsed]
                set stern_parse_pod_list_body__resource_version to stern_text(stern_get(stern_get(stern_parse_pod_list_body__parsed, "metadata", {}), "resourceVersion", ""))
            end
        end
        set stern_parse_pod_list_body__pods to []
        for each stern_parse_pod_list_body__item in stern_parse_pod_list_body__items
            if is_record(stern_parse_pod_list_body__item) then
                set stern_parse_pod_list_body__pods to push(stern_parse_pod_list_body__pods, stern_parse_pod(stern_parse_pod_list_body__item))
            end
        end
        give back {ok: yes, pods: stern_parse_pod_list_body__pods, resource_version: stern_parse_pod_list_body__resource_version, error: ""}
    end
    to stern_decode_watch_event(raw)
        if is_record(raw) is no then
            give back {ok: no, type: "", pod: nothing, resource_version: "", message: "", error: "watch event is not an object"}
        end
        set stern_decode_watch_event__type to text.uppercase(stern_text(stern_get(raw, "type", "")))
        set stern_decode_watch_event__object to stern_get(raw, "object", {})
        set stern_decode_watch_event__message to ""
        if stern_decode_watch_event__type is "ERROR" then
            set stern_decode_watch_event__message to stern_text(stern_get(stern_decode_watch_event__object, "message", stern_text(stern_get(raw, "message", ""))))
        end
        set stern_decode_watch_event__resource_version to ""
        if is_record(stern_decode_watch_event__object) then
            set stern_decode_watch_event__metadata to stern_get(stern_decode_watch_event__object, "metadata", {})
            set stern_decode_watch_event__resource_version to stern_text(stern_get(stern_decode_watch_event__metadata, "resourceVersion", ""))
        end
        set stern_decode_watch_event__pod to nothing
        if stern_decode_watch_event__type is "ADDED" or stern_decode_watch_event__type is "MODIFIED" or stern_decode_watch_event__type is "DELETED" then
            set stern_decode_watch_event__pod to stern_parse_pod(stern_decode_watch_event__object)
        end
        if stern_decode_watch_event__type is "" then
            give back {ok: no, type: "", pod: nothing, resource_version: "", message: "", error: "watch event has no type"}
        end
        give back {ok: yes, type: stern_decode_watch_event__type, pod: stern_decode_watch_event__pod, resource_version: stern_decode_watch_event__resource_version, message: stern_decode_watch_event__message, error: ""}
    end
    to stern_parse_watch_body(body)
        set stern_parse_watch_body__events to []
        set stern_parse_watch_body__errors to []
        for each stern_parse_watch_body__line in stern_split_lines(body)
            if text.trim(stern_parse_watch_body__line) is not "" then
                set stern_parse_watch_body__parsed to nothing
                try
                    set stern_parse_watch_body__parsed to json.parse(stern_parse_watch_body__line)
                catch stern_parse_watch_body__problem
                    set stern_parse_watch_body__errors to push(stern_parse_watch_body__errors, "cannot parse watch event: " + to_text(stern_parse_watch_body__problem))
                    set stern_parse_watch_body__parsed to nothing
                end
                if is_list(stern_parse_watch_body__parsed) then
                    for each stern_parse_watch_body__item in stern_parse_watch_body__parsed
                        set stern_parse_watch_body__event to stern_decode_watch_event(stern_parse_watch_body__item)
                        if stern_parse_watch_body__event.ok is yes then
                            set stern_parse_watch_body__events to push(stern_parse_watch_body__events, stern_parse_watch_body__event)
                        else
                            set stern_parse_watch_body__errors to push(stern_parse_watch_body__errors, stern_parse_watch_body__event.error)
                        end
                    end
                else if stern_parse_watch_body__parsed is not nothing then
                    set stern_parse_watch_body__event to stern_decode_watch_event(stern_parse_watch_body__parsed)
                    if stern_parse_watch_body__event.ok is yes then
                        set stern_parse_watch_body__events to push(stern_parse_watch_body__events, stern_parse_watch_body__event)
                    else
                        set stern_parse_watch_body__errors to push(stern_parse_watch_body__errors, stern_parse_watch_body__event.error)
                    end
                end
            end
        end
        give back {events: stern_parse_watch_body__events, errors: stern_parse_watch_body__errors}
    end
    to stern_parse_selector(value)
        set stern_parse_selector__out to []
        for each stern_parse_selector__part in stern_split_csv(value)
            set stern_parse_selector__item to {key: stern_parse_selector__part, op: "exists", value: ""}
            set stern_parse_selector__ne to text.index_of(stern_parse_selector__part, "!=")
            if stern_parse_selector__ne is not nothing then
                set stern_parse_selector__item to {key: text.trim(stern_slice(stern_parse_selector__part, 0, stern_parse_selector__ne)), op: "ne", value: text.trim(stern_slice(stern_parse_selector__part, stern_parse_selector__ne + 2, length(stern_parse_selector__part) - stern_parse_selector__ne - 2))}
            else
                set stern_parse_selector__eq to text.index_of(stern_parse_selector__part, "=")
                if stern_parse_selector__eq is not nothing then
                    set stern_parse_selector__item to {key: text.trim(stern_slice(stern_parse_selector__part, 0, stern_parse_selector__eq)), op: "eq", value: text.trim(stern_slice(stern_parse_selector__part, stern_parse_selector__eq + 1, length(stern_parse_selector__part) - stern_parse_selector__eq - 1))}
                end
            end
            if stern_parse_selector__item.key is not "" then
                set stern_parse_selector__out to push(stern_parse_selector__out, stern_parse_selector__item)
            end
        end
        give back stern_parse_selector__out
    end
    to stern_pod_matches_selector(pod, selectors)
        if is_list(selectors) is no or length(selectors) is 0 then
            give back yes
        end
        for each stern_pod_matches_selector__selector in selectors
            for each stern_pod_matches_selector__item in stern_parse_selector(stern_pod_matches_selector__selector)
                set stern_pod_matches_selector__actual to stern_text(stern_get(pod.labels, stern_pod_matches_selector__item.key, ""))
                if stern_pod_matches_selector__item.op is "eq" and stern_pod_matches_selector__actual is not stern_pod_matches_selector__item.value then
                    give back no
                end
                if stern_pod_matches_selector__item.op is "ne" and stern_pod_matches_selector__actual is stern_pod_matches_selector__item.value then
                    give back no
                end
                if stern_pod_matches_selector__item.op is "exists" and stern_pod_matches_selector__actual is "" then
                    give back no
                end
            end
        end
        give back yes
    end
    to stern_container_allowed(name, options)
        if length(options.containers) > 0 and stern_list_has(options.containers, name) is no then
            give back no
        end
        if stern_list_has(options.exclude_containers, name) then
            give back no
        end
        give back yes
    end
    to stern_pod_matches(pod, options)
        if options.all_namespaces is no and options.namespace is not "" and pod.namespace is not options.namespace then
            give back no
        end
        if options.pod_query is not "" then
            try
                if regex.is_match(pod.name, options.pod_query) is no then
                    give back no
                end
            catch stern_pod_matches__problem
                give back no
            end
        end
        if stern_pod_matches_selector(pod, options.selectors) is no then
            give back no
        end
        give back yes
    end
    to stern_stream_key(pod, container)
        give back pod.identity + "|" + pod.namespace + "/" + pod.name + "/" + container
    end
    to stern_new_stream(state, pod, container)
        set stern_new_stream__key to stern_stream_key(pod, container)
        give back {key: stern_new_stream__key, namespace: pod.namespace, pod_name: pod.name, pod_uid: pod.uid, identity: pod.identity, container: container, status: "pending", connected: no, fetched: no, last_timestamp: "", last_epoch: 0, seen: [], color_code: stern_next_color(state, stern_new_stream__key), restarts: 0, close_reason: "", request_count: 0}
    end
    to stern_find_pod(state, identity)
        for each stern_find_pod__pod in state.pods
            if stern_find_pod__pod.identity is identity then
                give back stern_find_pod__pod
            end
        end
        give back nothing
    end
    to stern_upsert_pod(state, pod)
        set stern_upsert_pod__out to []
        set stern_upsert_pod__found to no
        for each stern_upsert_pod__candidate in state.pods
            if stern_upsert_pod__candidate.identity is pod.identity then
                set stern_upsert_pod__out to push(stern_upsert_pod__out, pod)
                set stern_upsert_pod__found to yes
            else if stern_upsert_pod__candidate.namespace is pod.namespace and stern_upsert_pod__candidate.name is pod.name then
                set stern_upsert_pod__out to push(stern_upsert_pod__out, stern_record_set(stern_upsert_pod__candidate, "present", no))
            else
                set stern_upsert_pod__out to push(stern_upsert_pod__out, stern_upsert_pod__candidate)
            end
        end
        if stern_upsert_pod__found is no then
            set stern_upsert_pod__out to push(stern_upsert_pod__out, pod)
        end
        set state.pods to stern_upsert_pod__out
        give back state
    end
    to stern_find_stream(state, key)
        for each stern_find_stream__stream in state.streams
            if stern_find_stream__stream.key is key then
                give back stern_find_stream__stream
            end
        end
        give back nothing
    end
    to stern_close_stream(state, key, reason)
        set stern_close_stream__out to []
        for each stern_close_stream__stream in state.streams
            if stern_close_stream__stream.key is key and stern_close_stream__stream.status is not "closed" then
                set stern_close_stream__updated to stern_record_set(stern_close_stream__stream, "status", "closed")
                set stern_close_stream__updated to stern_record_set(stern_close_stream__updated, "connected", no)
                set stern_close_stream__updated to stern_record_set(stern_close_stream__updated, "close_reason", reason)
                set stern_close_stream__out to push(stern_close_stream__out, stern_close_stream__updated)
            else
                set stern_close_stream__out to push(stern_close_stream__out, stern_close_stream__stream)
            end
        end
        set state.streams to stern_close_stream__out
        give back state
    end
    to stern_pod_containers(pod, options)
        set stern_pod_containers__out to []
        for each stern_pod_containers__container in pod.containers
            if stern_container_allowed(stern_pod_containers__container, options) then
                set stern_pod_containers__out to push(stern_pod_containers__out, stern_pod_containers__container)
            end
        end
        if options.init_containers is yes then
            for each stern_pod_containers__container in pod.init_containers
                if stern_container_allowed(stern_pod_containers__container, options) then
                    set stern_pod_containers__out to push(stern_pod_containers__out, stern_pod_containers__container)
                end
            end
        end
        give back stern_pod_containers__out
    end
    to stern_sync_streams(state)
        set stern_sync_streams__desired to []
        for each stern_sync_streams__pod in state.pods
            if stern_sync_streams__pod.present is yes and stern_pod_matches(stern_sync_streams__pod, state.options) is yes then
                for each stern_sync_streams__container in stern_pod_containers(stern_sync_streams__pod, state.options)
                    set stern_sync_streams__key to stern_stream_key(stern_sync_streams__pod, stern_sync_streams__container)
                    set stern_sync_streams__desired to push(stern_sync_streams__desired, stern_sync_streams__key)
                    if stern_find_stream(state, stern_sync_streams__key) is nothing then
                        set state.streams to push(state.streams, stern_new_stream(state, stern_sync_streams__pod, stern_sync_streams__container))
                    end
                end
            end
        end
        set stern_sync_streams__out to []
        for each stern_sync_streams__stream in state.streams
            if stern_sync_streams__stream.status is not "closed" and stern_list_has(stern_sync_streams__desired, stern_sync_streams__stream.key) is no then
                set stern_sync_streams__updated to stern_record_set(stern_sync_streams__stream, "status", "closed")
                set stern_sync_streams__updated to stern_record_set(stern_sync_streams__updated, "connected", no)
                set stern_sync_streams__updated to stern_record_set(stern_sync_streams__updated, "close_reason", "pod removed")
                set stern_sync_streams__out to push(stern_sync_streams__out, stern_sync_streams__updated)
            else
                set stern_sync_streams__out to push(stern_sync_streams__out, stern_sync_streams__stream)
            end
        end
        set state.streams to stern_sync_streams__out
        give back state
    end
    to stern_parse_log_line(raw)
        set stern_parse_log_line__line to text.replace(raw, "\r", "")
        set stern_parse_log_line__timestamp to ""
        set stern_parse_log_line__message to stern_parse_log_line__line
        if regex.is_match(stern_parse_log_line__line, "^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[^ ]+ ") then
            set stern_parse_log_line__space to text.index_of(stern_parse_log_line__line, " ")
            if stern_parse_log_line__space is not nothing then
                set stern_parse_log_line__timestamp to stern_slice(stern_parse_log_line__line, 0, stern_parse_log_line__space)
                set stern_parse_log_line__message to stern_slice(stern_parse_log_line__line, stern_parse_log_line__space + 1, length(stern_parse_log_line__line) - stern_parse_log_line__space - 1)
            end
        end
        give back {raw: stern_parse_log_line__line, timestamp: stern_parse_log_line__timestamp, message: stern_parse_log_line__message}
    end
    to stern_line_matches(message, options)
        if length(options.includes) > 0 and stern_regex_any(message, options.includes) is no then
            give back no
        end
        if length(options.excludes) > 0 and stern_regex_any(message, options.excludes) is yes then
            give back no
        end
        give back yes
    end
    to stern_later_timestamp(left, right)
        set stern_later_timestamp__left to stern_parse_timestamp(left)
        set stern_later_timestamp__right to stern_parse_timestamp(right)
        if stern_later_timestamp__left is nothing or stern_later_timestamp__right is nothing then
            if right is "" then
                give back yes
            end
            give back no
        end
        if stern_later_timestamp__left > stern_later_timestamp__right then
            give back yes
        end
        give back no
    end
    to stern_normalize_response(result)
        if is_text(result) then
            give back {ok: yes, body: result, error: ""}
        end
        if is_record(result) then
            set stern_normalize_response__body to stern_text(stern_get(result, "body", ""))
            set stern_normalize_response__ok to stern_get(result, "ok", yes)
            set stern_normalize_response__error to stern_text(stern_get(result, "error", ""))
            if stern_normalize_response__ok is no or stern_normalize_response__error is not "" then
                give back {ok: no, body: stern_normalize_response__body, error: stern_normalize_response__error}
            end
            give back {ok: yes, body: stern_normalize_response__body, error: ""}
        end
        give back {ok: no, body: "", error: "transport returned an unsupported value"}
    end
    to stern_live_request(request)
        try
            give back network.get(request.url)
        catch stern_live_request__problem
            give back {ok: no, body: "", error: to_text(stern_live_request__problem)}
        end
    end
    to stern_memory_response(memory, request)
        set memory.calls to push(memory.calls, {kind: request.kind, url: request.url, key: request.key})
        if request.kind is "log" then
            set stern_memory_response__result to nothing
            set stern_memory_response__logs to []
            for each stern_memory_response__item in stern_get(memory, "logs", [])
                set stern_memory_response__updated to stern_memory_response__item
                if stern_get(stern_memory_response__item, "key", "") is request.key and stern_memory_response__result is nothing then
                    set stern_memory_response__bodies to stern_get(stern_memory_response__item, "bodies", [])
                    set stern_memory_response__body_index to to_number(to_text(stern_get(stern_memory_response__item, "body_index", 0)))
                    if stern_memory_response__body_index < length(stern_memory_response__bodies) then
                        set stern_memory_response__result to stern_memory_response__bodies[stern_memory_response__body_index]
                        set stern_memory_response__updated to stern_record_set(stern_memory_response__item, "body_index", stern_memory_response__body_index + 1)
                    else if stern_get(stern_memory_response__item, "repeat_last", no) is yes and length(stern_memory_response__bodies) > 0 then
                        set stern_memory_response__result to stern_memory_response__bodies[length(stern_memory_response__bodies) - 1]
                    else
                        set stern_memory_response__result to {ok: yes, body: "", error: ""}
                    end
                end
                set stern_memory_response__logs to push(stern_memory_response__logs, stern_memory_response__updated)
            end
            set memory.logs to stern_memory_response__logs
            if stern_memory_response__result is nothing then
                set stern_memory_response__result to {ok: yes, body: "", error: ""}
            end
            give back {response: stern_memory_response__result, memory: memory}
        end
        set stern_memory_response__list to stern_get(memory, request.kind, [])
        set stern_memory_response__index_field to request.kind + "_index"
        set stern_memory_response__index to to_number(to_text(stern_get(memory, stern_memory_response__index_field, 0)))
        if is_list(stern_memory_response__list) and stern_memory_response__index < length(stern_memory_response__list) then
            set stern_memory_response__result to stern_memory_response__list[stern_memory_response__index]
            if request.kind is "list" then
                set memory.list_index to stern_memory_response__index + 1
            else if request.kind is "watch" then
                set memory.watch_index to stern_memory_response__index + 1
            end
            give back {response: stern_memory_response__result, memory: memory}
        end
        if request.kind is "list" then
            give back {response: {ok: yes, body: "{\"items\":[]}", error: ""}, memory: memory}
        end
        give back {response: {ok: yes, body: "", error: ""}, memory: memory}
    end
    to stern_transport_call(request, transport)
        if is_record(transport) and stern_get(transport, "kind", "") is "memory" then
            set stern_transport_call__memory to stern_memory_response(transport, request)
            give back {response: stern_normalize_response(stern_transport_call__memory.response), transport: stern_transport_call__memory.memory}
        end
        if transport is nothing then
            give back {response: stern_normalize_response(stern_live_request(request)), transport: transport}
        end
        set stern_transport_call__result to nothing
        try
            set stern_transport_call__result to transport(request)
        catch stern_transport_call__problem
            give back {response: {ok: no, body: "", error: to_text(stern_transport_call__problem)}, transport: transport}
        end
        give back {response: stern_normalize_response(stern_transport_call__result), transport: transport}
    end
    to stern_base_url(options)
        set stern_base_url__base to text.trim(options.server)
        while text.ends_with(stern_base_url__base, "/")
            set stern_base_url__base to stern_slice(stern_base_url__base, 0, length(stern_base_url__base) - 1)
        end
        give back stern_base_url__base
    end
    to stern_query(items)
        set stern_query__out to []
        for each stern_query__item in items
            if stern_query__item is not "" then
                set stern_query__out to push(stern_query__out, stern_query__item)
            end
        end
        if length(stern_query__out) is 0 then
            give back ""
        end
        give back "?" + text.join(stern_query__out, "&")
    end
    to stern_namespace_prefix(options)
        if options.all_namespaces is yes then
            give back "/api/v1/pods"
        end
        if options.namespace is "" then
            give back "/api/v1/pods"
        end
        give back "/api/v1/namespaces/" + stern_percent_encode(options.namespace) + "/pods"
    end
    to stern_selector_text(options)
        give back text.join(options.selectors, ",")
    end
    to stern_list_request(options)
        set stern_list_request__path to stern_namespace_prefix(options)
        set stern_list_request__items to ["limit=500"]
        if stern_selector_text(options) is not "" then
            set stern_list_request__items to push(stern_list_request__items, "labelSelector=" + stern_percent_encode(stern_selector_text(options)))
        end
        set stern_list_request__query to stern_query(stern_list_request__items)
        give back {kind: "list", key: "*", url: stern_base_url(options) + stern_list_request__path + stern_list_request__query}
    end
    to stern_watch_request(state, options)
        set stern_watch_request__path to stern_namespace_prefix(options)
        set stern_watch_request__items to ["watch=true", "allowWatchBookmarks=true"]
        if stern_selector_text(options) is not "" then
            set stern_watch_request__items to push(stern_watch_request__items, "labelSelector=" + stern_percent_encode(stern_selector_text(options)))
        end
        if state.last_resource_version is not "" then
            set stern_watch_request__items to push(stern_watch_request__items, "resourceVersion=" + stern_percent_encode(state.last_resource_version))
        end
        set stern_watch_request__query to stern_query(stern_watch_request__items)
        give back {kind: "watch", key: "*", url: stern_base_url(options) + stern_watch_request__path + stern_watch_request__query}
    end
    to stern_log_request(state, stream, options)
        set stern_log_request__items to ["container=" + stern_percent_encode(stream.container), "timestamps=true"]
        if options.follow is yes then
            set stern_log_request__items to push(stern_log_request__items, "follow=true")
        end
        if stream.fetched is no and options.tail >= 0 then
            set stern_log_request__items to push(stern_log_request__items, "tailLines=" + to_text(options.tail))
        end
        if stream.last_timestamp is not "" then
            set stern_log_request__items to push(stern_log_request__items, "sinceTime=" + stern_percent_encode(stream.last_timestamp))
        else if options.since_time is not "" then
            set stern_log_request__items to push(stern_log_request__items, "sinceTime=" + stern_percent_encode(options.since_time))
        else if options.since_seconds > 0 then
            set stern_log_request__items to push(stern_log_request__items, "sinceSeconds=" + to_text(options.since_seconds))
        end
        set stern_log_request__path to "/api/v1/namespaces/" + stern_percent_encode(stream.namespace) + "/pods/" + stern_percent_encode(stream.pod_name) + "/log"
        set stern_log_request__query to stern_query(stern_log_request__items)
        give back {kind: "log", key: stream.namespace + "/" + stream.pod_name + "/" + stream.container, url: stern_base_url(options) + stern_log_request__path + stern_log_request__query, namespace: stream.namespace, pod: stream.pod_name, container: stream.container}
    end
    to stern_initial_state(options, transport, now)
        give back {options: options, transport: transport, now: now, pods: [], streams: [], entries: [], round_entries: [], events: [], errors: [], warnings: [], seen_events: [], cancelled: no, running: yes, listed: no, needs_relist: yes, last_resource_version: "", reconnects: 0, round: 0, sequence: 0, log_cursor: 0, exit_code: 0, last_watch_error: ""}
    end
    to stern_bootstrap(state)
        if stern_base_url(state.options) is "" then
            set state.errors to push(state.errors, "no API server configured; pass --server")
            set state.running to no
            set state.exit_code to 2
            give back state
        end
        set stern_bootstrap__call to stern_transport_call(stern_list_request(state.options), state.transport)
        set state.transport to stern_bootstrap__call.transport
        set stern_bootstrap__response to stern_bootstrap__call.response
        if stern_bootstrap__response.ok is no then
            set state.errors to push(state.errors, "pod list failed: " + stern_bootstrap__response.error)
            set state.needs_relist to yes
            give back state
        end
        set stern_bootstrap__parsed to stern_parse_pod_list_body(stern_bootstrap__response.body)
        if stern_bootstrap__parsed.ok is no then
            set state.errors to push(state.errors, stern_bootstrap__parsed.error)
            set state.needs_relist to yes
            give back state
        end
        set stern_bootstrap__pods to []
        for each stern_bootstrap__pod in state.pods
            set stern_bootstrap__pods to push(stern_bootstrap__pods, stern_record_set(stern_bootstrap__pod, "present", no))
        end
        set state.pods to stern_bootstrap__pods
        for each stern_bootstrap__pod in stern_bootstrap__parsed.pods
            set state to stern_upsert_pod(state, stern_bootstrap__pod)
        end
        if stern_bootstrap__parsed.resource_version is not "" then
            set state.last_resource_version to stern_bootstrap__parsed.resource_version
        end
        set state to stern_sync_streams(state)
        set state.listed to yes
        set state.needs_relist to no
        give back state
    end
    to stern_apply_event(state, event)
        set stern_apply_event__fingerprint to event.type + "|" + event.resource_version + "|" + stern_get(event.pod, "identity", "") + "|" + event.message
        if stern_list_has(state.seen_events, stern_apply_event__fingerprint) then
            give back state
        end
        set state.seen_events to stern_tail_list(stern_list_concat(state.seen_events, [stern_apply_event__fingerprint]), STERN_MAX_DEDUP)
        if event.type is "ADDED" or event.type is "MODIFIED" then
            set state to stern_upsert_pod(state, event.pod)
            set state to stern_sync_streams(state)
        else if event.type is "DELETED" then
            set stern_apply_event__pods to []
            for each stern_apply_event__pod in state.pods
                if stern_apply_event__pod.identity is event.pod.identity then
                    set stern_apply_event__pods to push(stern_apply_event__pods, stern_record_set(stern_apply_event__pod, "present", no))
                else
                    set stern_apply_event__pods to push(stern_apply_event__pods, stern_apply_event__pod)
                end
            end
            set state.pods to stern_apply_event__pods
            set state to stern_sync_streams(state)
        else if event.type is "ERROR" then
            set state.last_watch_error to event.message
            set state.errors to push(state.errors, "watch error: " + event.message)
        end
        if event.resource_version is not "" then
            set state.last_resource_version to event.resource_version
        end
        set state.events to push(state.events, {type: event.type, identity: stern_get(event.pod, "identity", ""), resource_version: event.resource_version, message: event.message})
        give back state
    end
    to stern_watch_once(state)
        set stern_watch_once__call to stern_transport_call(stern_watch_request(state, state.options), state.transport)
        set state.transport to stern_watch_once__call.transport
        set stern_watch_once__response to stern_watch_once__call.response
        if stern_watch_once__response.ok is no then
            set state.reconnects to state.reconnects + 1
            set state.errors to push(state.errors, "watch disconnected: " + stern_watch_once__response.error + "; reconnecting")
            if text.contains(text.lowercase(stern_watch_once__response.error), "410") or text.contains(text.lowercase(stern_watch_once__response.error), "expired") or text.contains(text.lowercase(stern_watch_once__response.error), "gone") then
                set state.needs_relist to yes
                set state.last_resource_version to ""
            end
            give back state
        end
        set stern_watch_once__parsed to stern_parse_watch_body(stern_watch_once__response.body)
        for each stern_watch_once__problem in stern_watch_once__parsed.errors
            set state.errors to push(state.errors, stern_watch_once__problem)
        end
        for each stern_watch_once__event in stern_watch_once__parsed.events
            set state to stern_apply_event(state, stern_watch_once__event)
        end
        give back state
    end
    to stern_select_streams(state)
        set stern_select_streams__active to []
        for each stern_select_streams__stream in state.streams
            if stern_select_streams__stream.status is not "closed" then
                set stern_select_streams__active to push(stern_select_streams__active, stern_select_streams__stream)
            end
        end
        if length(stern_select_streams__active) <= state.options.max_log_requests then
            give back {state: state, streams: stern_select_streams__active}
        end
        set stern_select_streams__out to []
        set stern_select_streams__offset to 0
        set stern_select_streams__start to state.log_cursor % length(stern_select_streams__active)
        while stern_select_streams__offset < state.options.max_log_requests
            set stern_select_streams__index to (stern_select_streams__start + stern_select_streams__offset) % length(stern_select_streams__active)
            set stern_select_streams__out to push(stern_select_streams__out, stern_select_streams__active[stern_select_streams__index])
            set stern_select_streams__offset to stern_select_streams__offset + 1
        end
        set state.log_cursor to (stern_select_streams__start + state.options.max_log_requests) % length(stern_select_streams__active)
        give back {state: state, streams: stern_select_streams__out}
    end
    to stern_append_log_body(state, stream, body)
        set stern_append_log_body__entries to []
        set stern_append_log_body__lines to stern_split_lines(body)
        set stern_append_log_body__index to 0
        while stern_append_log_body__index < length(stern_append_log_body__lines)
            set stern_append_log_body__raw to stern_append_log_body__lines[stern_append_log_body__index]
            if stern_append_log_body__index < length(stern_append_log_body__lines) - 1 or stern_append_log_body__raw is not "" then
                set stern_append_log_body__line to stern_parse_log_line(stern_append_log_body__raw)
                set stern_append_log_body__fingerprint to stream.pod_uid + "|" + stream.container + "|" + stern_append_log_body__line.timestamp + "|" + stern_append_log_body__line.message
                if stern_list_has(stream.seen, stern_append_log_body__fingerprint) is no then
                    set stream.seen to stern_tail_list(stern_list_concat(stream.seen, [stern_append_log_body__fingerprint]), STERN_MAX_DEDUP)
                    if stern_append_log_body__line.timestamp is not "" then
                        if stream.last_timestamp is "" or stern_later_timestamp(stern_append_log_body__line.timestamp, stream.last_timestamp) then
                            set stream.last_timestamp to stern_append_log_body__line.timestamp
                            set stream.last_epoch to stern_parse_timestamp(stern_append_log_body__line.timestamp)
                        end
                    end
                    if stern_line_matches(stern_append_log_body__line.message, state.options) then
                        set state.sequence to state.sequence + 1
                        set stern_append_log_body__entry to {key: stream.key, namespace: stream.namespace, pod: stream.pod_name, container: stream.container, uid: stream.pod_uid, timestamp: stern_append_log_body__line.timestamp, message: stern_append_log_body__line.message, raw: stern_append_log_body__line.raw, color_code: stream.color_code, sequence: state.sequence, sort_key: stern_append_log_body__line.timestamp + "|" + stream.key + "|" + to_text(state.sequence)}
                        set stern_append_log_body__entries to push(stern_append_log_body__entries, stern_append_log_body__entry)
                    end
                end
            end
            set stern_append_log_body__index to stern_append_log_body__index + 1
        end
        give back {state: state, stream: stream, entries: stern_append_log_body__entries}
    end
    to stern_collect_logs(state)
        set stern_collect_logs__entries to []
        set stern_collect_logs__selection to stern_select_streams(state)
        set state to stern_collect_logs__selection.state
        for each stern_collect_logs__selected in stern_collect_logs__selection.streams
            set stern_collect_logs__stream to stern_find_stream(state, stern_collect_logs__selected.key)
            if stern_collect_logs__stream is not nothing then
                set stern_collect_logs__stream.request_count to stern_collect_logs__stream.request_count + 1
                set stern_collect_logs__call to stern_transport_call(stern_log_request(state, stern_collect_logs__stream, state.options), state.transport)
                set state.transport to stern_collect_logs__call.transport
                set stern_collect_logs__response to stern_collect_logs__call.response
                if stern_collect_logs__response.ok is yes then
                    set stern_collect_logs__stream.connected to yes
                    set stern_collect_logs__stream.fetched to yes
                    set stern_collect_logs__stream.status to "streaming"
                    set stern_collect_logs__appended to stern_append_log_body(state, stern_collect_logs__stream, stern_collect_logs__response.body)
                    set state to stern_collect_logs__appended.state
                    set stern_collect_logs__stream to stern_collect_logs__appended.stream
                    for each stern_collect_logs__entry in stern_collect_logs__appended.entries
                        set stern_collect_logs__entries to push(stern_collect_logs__entries, stern_collect_logs__entry)
                    end
                else
                    set stern_collect_logs__stream.connected to no
                    set stern_collect_logs__stream.restarts to stern_collect_logs__stream.restarts + 1
                    set state.errors to push(state.errors, "log stream " + stern_collect_logs__stream.key + " disconnected: " + stern_collect_logs__response.error)
                end
                set state to stern_replace_stream(state, stern_collect_logs__stream)
            end
        end
        give back {state: state, entries: stern_collect_logs__entries}
    end
    to stern_pump_round(state)
        if state.listed is no or state.needs_relist is yes then
            set state to stern_bootstrap(state)
        else
            set state to stern_watch_once(state)
        end
        if state.running is no then
            give back state
        end
        set stern_pump_round__collected to stern_collect_logs(state)
        set state to stern_pump_round__collected.state
        set stern_pump_round__sorted to sort(stern_pump_round__collected.entries, "sort_key")
        set state.round_entries to stern_pump_round__sorted
        set state.entries to stern_list_concat(state.entries, stern_pump_round__sorted)
        set state.round to state.round + 1
        give back state
    end
    to stern_should_cancel(state)
        set stern_should_cancel__next to state.round + 1
        for each stern_should_cancel__at in state.options.cancel_after
            if stern_should_cancel__at is stern_should_cancel__next then
                give back yes
            end
        end
        give back no
    end
    to stern_cancel(state)
        set stern_cancel__out to []
        for each stern_cancel__stream in state.streams
            if stern_cancel__stream.status is not "closed" then
                set stern_cancel__updated to stern_record_set(stern_cancel__stream, "status", "closed")
                set stern_cancel__updated to stern_record_set(stern_cancel__updated, "connected", no)
                set stern_cancel__updated to stern_record_set(stern_cancel__updated, "close_reason", "cancelled")
                set stern_cancel__out to push(stern_cancel__out, stern_cancel__updated)
            else
                set stern_cancel__out to push(stern_cancel__out, stern_cancel__stream)
            end
        end
        set state.streams to stern_cancel__out
        set state.cancelled to yes
        set state.running to no
        set state.exit_code to 0
        give back state
    end
    to stern_apply_key(state, key)
        set stern_apply_key__command to text.lowercase(text.trim(stern_text(key)))
        if stern_apply_key__command is "ctrl-c" or stern_apply_key__command is "ctrl+c" or stern_apply_key__command is "q" or stern_apply_key__command is "quit" or stern_apply_key__command is "exit" then
            give back stern_cancel(state)
        end
        give back state
    end
    to stern_run_session(state)
        while state.running is yes
            if state.options.max_rounds > 0 and state.round >= state.options.max_rounds then
                break
            end
            if stern_should_cancel(state) is yes then
                set state to stern_cancel(state)
                break
            end
            set state to stern_pump_round(state)
            if state.running is yes and state.options.max_rounds is 0 and state.options.poll_interval > 0 then
                try
                    time.sleep(state.options.poll_interval)
                catch stern_run_session__problem
                    set state.warnings to push(state.warnings, "poll interval: " + to_text(stern_run_session__problem))
                end
            end
        end
        give back state
    end
    to stern_render_entry(entry, options)
        if options.output is "json" then
            give back json.stringify({namespace: entry.namespace, pod: entry.pod, container: entry.container, timestamp: entry.timestamp, message: entry.message})
        end
        if options.output is "raw" or options.only_log_lines is yes then
            give back entry.message
        end
        set stern_render_entry__out to ""
        if options.timestamps is yes and entry.timestamp is not "" then
            set stern_render_entry__out to stern_render_entry__out + entry.timestamp + " "
        end
        set stern_render_entry__prefix to entry.pod + " " + entry.container + " "
        if options.all_namespaces is yes then
            set stern_render_entry__prefix to entry.namespace + " " + stern_render_entry__prefix
        end
        if options.color is "always" or options.color is "auto" then
            set stern_render_entry__out to stern_render_entry__out + stern_escape_code(entry.color_code) + stern_render_entry__prefix + stern_escape_code(0)
        else
            set stern_render_entry__out to stern_render_entry__out + stern_render_entry__prefix
        end
        give back stern_render_entry__out + entry.message
    end
    to stern_render_entries(entries, options)
        set stern_render_entries__lines to []
        for each stern_render_entries__entry in entries
            set stern_render_entries__lines to push(stern_render_entries__lines, stern_render_entry(stern_render_entries__entry, options))
        end
        give back stern_render_entries__lines
    end
    to stern_run_cli(arguments, transport, now)
        set stern_run_cli__options to stern_parse_args(arguments)
        if stern_run_cli__options.help is yes then
            give back {ok: yes, exit_code: 0, output: stern_help_text(), lines: [stern_help_text()], entries: [], events: [], streams: [], errors: [], warnings: [], cancelled: no, options: stern_run_cli__options, help: yes, version: no, transport: transport}
        end
        if stern_run_cli__options.version is yes then
            give back {ok: yes, exit_code: 0, output: STERN_NAME + " " + STERN_VERSION, lines: [STERN_NAME + " " + STERN_VERSION], entries: [], events: [], streams: [], errors: [], warnings: [], cancelled: no, options: stern_run_cli__options, help: no, version: yes, transport: transport}
        end
        if length(stern_run_cli__options.errors) > 0 then
            give back {ok: no, exit_code: 2, output: "", lines: [], entries: [], events: [], streams: [], errors: stern_run_cli__options.errors, warnings: [], cancelled: no, options: stern_run_cli__options, help: no, version: no, transport: transport}
        end
        set stern_run_cli__state to stern_initial_state(stern_run_cli__options, transport, now)
        set stern_run_cli__state to stern_run_session(stern_run_cli__state)
        set stern_run_cli__lines to stern_render_entries(stern_run_cli__state.entries, stern_run_cli__options)
        set stern_run_cli__ok to yes
        if stern_run_cli__state.exit_code is not 0 then
            set stern_run_cli__ok to no
        end
        give back {ok: stern_run_cli__ok, exit_code: stern_run_cli__state.exit_code, output: text.join(stern_run_cli__lines, "\n"), lines: stern_run_cli__lines, entries: stern_run_cli__state.entries, events: stern_run_cli__state.events, streams: stern_run_cli__state.streams, errors: stern_run_cli__state.errors, warnings: stern_run_cli__state.warnings, cancelled: stern_run_cli__state.cancelled, options: stern_run_cli__options, help: no, version: no, transport: stern_run_cli__state.transport}
    end
    to main(arguments)
        set stern_main__result to stern_run_cli(arguments, nothing, time.now().seconds)
        if stern_main__result.output is not "" then
            print stern_main__result.output
        end
        for each stern_main__error in stern_main__result.errors
            console.error(STERN_NAME + ": " + stern_main__error)
        end
        give back stern_main__result
    end
    export all
end
