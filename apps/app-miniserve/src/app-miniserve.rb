import MiniServeText
import MiniServeHttp
import MiniServeFiles
import MiniServeTls

module MiniServe
    constant MS_SERVER_NAME to "app-miniserve"
    constant MS_SERVER_VERSION to "0.1.0"
    constant MS_DEFAULT_ROOT to "public"
    constant MS_DEFAULT_INDEX to "index.html"
    constant MS_DEFAULT_MAX_BODY_BYTES to 16777216
    constant MS_DEFAULT_MAX_HEADER_BYTES to 65536

    to default_options(do_marker)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back {
            root: MS_DEFAULT_ROOT,
            index: MS_DEFAULT_INDEX,
            listing: yes,
            uploads: no,
            show_hidden: no,
            redirect_tls: no,
            public_host: "",
            max_upload: MS_DEFAULT_MAX_BODY_BYTES,
            max_body: MS_DEFAULT_MAX_BODY_BYTES,
            max_header: MS_DEFAULT_MAX_HEADER_BYTES,
            max_requests: MSH_DEFAULT_MAX_REQUESTS,
            listing_size_limit: MSF_MAX_LISTING_SIZE_ENTRIES,
            journal: "",
            atomic_uploads: no,
            lock: "",
            tls: {cert: "", key: "", min_version: "1.2", max_version: "1.3"}
        }
    end

    to new_options(no_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        set no_result to default_options(0)
        if not is_record(no_options) then
            give back no_result
        end
        if is_text(no_options.root) then
            set no_result.root to no_options.root
        end
        if is_text(no_options.index) then
            set no_result.index to no_options.index
        end
        if no_options.listing is yes then
            set no_result.listing to yes
        else if no_options.listing is no then
            set no_result.listing to no
        end
        if no_options.uploads is yes then
            set no_result.uploads to yes
        else if no_options.uploads is no then
            set no_result.uploads to no
        end
        if no_options.show_hidden is yes then
            set no_result.show_hidden to yes
        else if no_options.show_hidden is no then
            set no_result.show_hidden to no
        end
        if no_options.redirect_tls is yes then
            set no_result.redirect_tls to yes
        else if no_options.redirect_tls is no then
            set no_result.redirect_tls to no
        end
        if is_text(no_options.public_host) then
            set no_result.public_host to trim(no_options.public_host)
        end
        if is_number(no_options.listing_size_limit) then
            set no_limit to floor(no_options.listing_size_limit)
            if no_limit < 0 then
                set no_limit to 0
            end
            set no_result.listing_size_limit to no_limit
        end
        if is_number(no_options.max_upload) then
            set no_limit to floor(no_options.max_upload)
            if no_limit < 0 then
                set no_limit to 0
            end
            set no_result.max_upload to no_limit
        end
        if is_number(no_options.max_body) then
            set no_limit to floor(no_options.max_body)
            if no_limit < 0 then
                set no_limit to 0
            end
            set no_result.max_body to no_limit
        end
        if is_number(no_options.max_header) then
            set no_limit to floor(no_options.max_header)
            if no_limit < 0 then
                set no_limit to 0
            end
            set no_result.max_header to no_limit
        end
        if is_number(no_options.max_requests) then
            set no_limit to floor(no_options.max_requests)
            if no_limit < 0 then
                set no_limit to 0
            end
            set no_result.max_requests to no_limit
        end
        if is_text(no_options.journal) then
            set no_result.journal to trim(no_options.journal)
        else if is_text(no_options.state) then
            set no_result.journal to trim(no_options.state)
        end
        if no_options.atomic_uploads is yes then
            set no_result.atomic_uploads to yes
        else if no_options.atomic_uploads is no then
            set no_result.atomic_uploads to no
        end
        if is_text(no_options.lock) then
            set no_result.lock to trim(no_options.lock)
        end
        if is_record(no_options.tls) then
            set no_tls to no_result.tls
            if is_text(no_options.tls.cert) then
                set no_tls.cert to no_options.tls.cert
            end
            if is_text(no_options.tls.key) then
                set no_tls.key to no_options.tls.key
            end
            if is_text(no_options.tls.min_version) then
                set no_tls.min_version to no_options.tls.min_version
            end
            if is_text(no_options.tls.max_version) then
                set no_tls.max_version to no_options.tls.max_version
            end
            set no_result.tls to no_tls
        end
        give back no_result
    end

    to serve_request(sr_request, sr_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        set sr_config to new_options(sr_options)
        if sr_config.redirect_tls is yes then
            set sr_host to MiniServeHttp.header_get(sr_request.headers, "host")
            set sr_target to sr_request.raw_path
            if not is_text(sr_target) or sr_target is "" then
                set sr_target to sr_request.path
            end
            if not is_text(sr_target) or sr_target is "" then
                set sr_target to "/"
            end
            if is_text(sr_request.query) and sr_request.query is not "" then
                if text.index_of(sr_target, "?") is nothing then
                    set sr_target to sr_target + "?" + sr_request.query
                end
            end
            give back MiniServeTls.tls_redirect_response_allowed(sr_host, sr_target, sr_config.public_host)
        end
        if sr_request.method is "OPTIONS" then
            give back MiniServeFiles.options_response(sr_config)
        end
        if sr_request.method is "GET" or sr_request.method is "HEAD" then
            give back MiniServeFiles.serve_static(sr_request, sr_config.root, sr_config)
        end
        give back MiniServeFiles.handle_upload(sr_request, sr_config.root, sr_config)
    end

    to serve_static(ss_request, ss_root)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        set ss_options to new_options({root: ss_root, uploads: no})
        give back MiniServeFiles.serve_static(ss_request, ss_root, ss_options)
    end

    to serve_static_with(ss_request, ss_root, ss_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.serve_static(ss_request, ss_root, new_options(ss_options))
    end

    to directory_listing(dl_request, dl_root)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        set dl_options to new_options({root: dl_root, uploads: no})
        give back MiniServeFiles.directory_listing_html(dl_request, dl_root, dl_options)
    end

    to upload(up_request, up_root)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        set up_options to new_options({root: up_root, uploads: yes})
        give back MiniServeFiles.handle_upload(up_request, up_root, up_options)
    end

    to tls_config(tc_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        if is_record(tc_options) and is_record(tc_options.tls) then
            give back MiniServeTls.tls_config(tc_options.tls)
        end
        give back MiniServeTls.tls_config(tc_options)
    end

    to tls_redirect_response(tr_host, tr_path)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeTls.tls_redirect_response(tr_host, tr_path)
    end

    to tls_redirect_response_allowed(tr_host, tr_path, tr_allowed)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeTls.tls_redirect_response_allowed(tr_host, tr_path, tr_allowed)
    end

    to parse_client_hello(pc_data)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeTls.parse_client_hello(pc_data)
    end

    to looks_like_tls(ll_data)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeTls.looks_like_tls(ll_data)
    end

    to error_response(er_status, er_message)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.make_response(er_status, MiniServeHttp.header_add([], "Content-Type", MST_TEXT_TYPE), er_message + "\n")
    end

    to process_request(pr_raw, pr_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        set pr_config to new_options(pr_options)
        set pr_parsed to MiniServeHttp.parse_request_bounded(pr_raw, pr_config.max_body, pr_config.max_header)
        if pr_parsed.ok is no then
            if pr_parsed.need_more is yes then
                give back {ok: no, need_more: yes, consumed: 0, request: nothing, response: nothing, output: "", message: pr_parsed.message}
            end
            set pr_status to 400
            if pr_parsed.header_oversized is yes then
                set pr_status to 431
            else if pr_parsed.oversized is yes then
                set pr_status to 413
            else if pr_parsed.message is "forbidden target" then
                set pr_status to 403
            else if pr_parsed.message is "request target too large" then
                set pr_status to 414
            end
            set pr_response to error_response(pr_status, MiniServeHttp.reason_phrase(pr_status))
            set pr_response.headers to MiniServeHttp.header_set(pr_response.headers, "Connection", "close")
            give back {ok: no, need_more: no, consumed: 0, request: nothing, response: pr_response, output: MiniServeHttp.serialize_response(pr_response, "GET"), message: pr_parsed.message}
        end
        if MiniServeHttp.expect_is_acceptable(pr_parsed.request.headers) is no then
            set pr_response to error_response(417, MiniServeHttp.reason_phrase(417))
            set pr_response.headers to MiniServeHttp.header_set(pr_response.headers, "Connection", "close")
            give back {ok: no, need_more: no, consumed: 0, request: pr_parsed.request, response: pr_response, output: MiniServeHttp.serialize_response(pr_response, pr_parsed.request.method), message: "unsupported expectation"}
        end
        set pr_response to nothing
        try
            set pr_response to serve_request(pr_parsed.request, pr_config)
        catch error
            set pr_response to error_response(500, "Internal Server Error")
            set pr_response.headers to MiniServeHttp.header_set(pr_response.headers, "Connection", "close")
        end
        set pr_keep_alive to MiniServeHttp.request_keep_alive(pr_parsed.request)
        if pr_keep_alive is no then
            set pr_response.headers to MiniServeHttp.header_set(pr_response.headers, "Connection", "close")
        else if pr_parsed.request.version is "HTTP/1.0" then
            set pr_response.headers to MiniServeHttp.header_set(pr_response.headers, "Connection", "keep-alive")
        end
        set pr_output to MiniServeHttp.serialize_response(pr_response, pr_parsed.request.method)
        give back {ok: yes, need_more: no, consumed: pr_parsed.consumed, request: pr_parsed.request, response: pr_response, output: pr_output, message: ""}
    end

    to drain_buffer(db_buffer, db_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        set db_rest to db_buffer
        set db_output to ""
        set db_count to 0
        set db_errors to []
        set db_limited to no
        set db_limit to MSH_DEFAULT_MAX_REQUESTS
        if is_record(db_options) then
            if is_number(db_options.max_requests) then
                set db_limit to floor(db_options.max_requests)
            end
        end
        set db_running to yes
        while db_running is yes
            if trim(db_rest) is "" then
                set db_rest to ""
                set db_running to no
            else if db_limit >= 0 and db_count >= db_limit then
                set db_limited to yes
                set db_running to no
            else
                set db_result to process_request(db_rest, db_options)
                if db_result.need_more is yes then
                    set db_running to no
                else
                    set db_output to db_output + db_result.output
                    set db_count to db_count + 1
                    if db_result.ok is no then
                        set db_errors to push(db_errors, db_result.message)
                    end
                    if db_result.consumed <= 0 then
                        set db_rest to ""
                        set db_running to no
                    else
                        set db_rest to MiniServeText.slice_safe(db_rest, db_result.consumed, length(db_rest) - db_result.consumed)
                    end
                end
            end
        end
        give back {buffer: db_rest, output: db_output, count: db_count, errors: db_errors, limited: db_limited, limit: db_limit}
    end

    to serve_text(st_raw, st_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        set st_feed to drain_buffer(st_raw, st_options)
        set st_errors to st_feed.errors
        if st_feed.limited is yes then
            set st_errors to push(st_errors, "request limit reached")
        else if trim(st_feed.buffer) is not "" then
            set st_errors to push(st_errors, "incomplete request")
        end
        give back {output: st_feed.output, count: st_feed.count, errors: st_errors, buffered: st_feed.buffer, limited: st_feed.limited}
    end

    to serve_connection(sc_raw, sc_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        set sc_feed to serve_text(sc_raw, sc_options)
        give back {output: sc_feed.output, count: sc_feed.count, errors: sc_feed.errors, buffered: sc_feed.buffered, limited: sc_feed.limited}
    end

    to serve_lines(sl_lines, sl_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        set sl_buffer to ""
        set sl_output to ""
        set sl_count to 0
        set sl_errors to []
        set sl_limited to no
        for each sl_line in sl_lines
            if sl_limited is no then
                if is_text(sl_line) then
                    set sl_buffer to sl_buffer + sl_line + "\n"
                end
                set sl_feed to drain_buffer(sl_buffer, sl_options)
                set sl_buffer to sl_feed.buffer
                set sl_output to sl_output + sl_feed.output
                set sl_count to sl_count + sl_feed.count
                for each sl_error in sl_feed.errors
                    set sl_errors to push(sl_errors, sl_error)
                end
                if sl_feed.limited is yes then
                    set sl_limited to yes
                    set sl_errors to push(sl_errors, "request limit reached")
                else if sl_count >= sl_feed.limit and trim(sl_buffer) is not "" then
                    set sl_limited to yes
                    set sl_errors to push(sl_errors, "request limit reached")
                end
            end
        end
        if sl_limited is no and trim(sl_buffer) is not "" then
            set sl_final to process_request(sl_buffer, sl_options)
            if sl_final.need_more is no then
                set sl_output to sl_output + sl_final.output
                set sl_count to sl_count + 1
                set sl_buffer to ""
            else
                set sl_errors to push(sl_errors, "incomplete request")
            end
        end
        give back {output: sl_output, count: sl_count, errors: sl_errors, buffered: sl_buffer, limited: sl_limited}
    end

    to serve_stdio(ss_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        set ss_buffer to ""
        set ss_running to yes
        set ss_limited to no
        set ss_count to 0
        while ss_running is yes
            set ss_line to ""
            set ss_eof to no
            try
                set ss_line to input()
            catch error
                set ss_eof to yes
            end
            if ss_eof is yes then
                set ss_running to no
            else
                set ss_buffer to ss_buffer + ss_line + "\n"
                set ss_feed to drain_buffer(ss_buffer, ss_options)
                set ss_buffer to ss_feed.buffer
                set ss_count to ss_count + ss_feed.count
                if ss_feed.output is not "" then
                    console.log(ss_feed.output)
                end
                if ss_feed.limited is yes then
                    set ss_limited to yes
                    set ss_running to no
                else if ss_count >= ss_feed.limit and trim(ss_buffer) is not "" then
                    set ss_limited to yes
                    set ss_running to no
                else if ss_line is "" and trim(ss_buffer) is "" and ss_feed.count is 0 then
                    set ss_running to no
                end
            end
        end
        if ss_limited is no and trim(ss_buffer) is not "" then
            set ss_final to process_request(ss_buffer, ss_options)
            if ss_final.output is not "" then
                console.log(ss_final.output)
            end
        end
        give back nothing
    end

    to usage(us_marker)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        set us_lines to [
            "app-miniserve - single-binary static file server with listing, uploads, ranges and TLS policy",
            "",
            "Usage:",
            "  rb run src/app-miniserve.rb --serve [--root DIR] [--no-listing] [--uploads]",
            "  rb run src/app-miniserve.rb --request FILE [--root DIR] [--no-listing] [--uploads]",
            "  rb run src/app-miniserve.rb --list DIR",
            "  rb run src/app-miniserve.rb --tls-check --tls-cert FILE --tls-key FILE [--tls-min VERSION] [--tls-max VERSION]",
            "  rb run src/app-miniserve.rb --client-hello FILE",
            "  rb run src/app-miniserve.rb --write-config FILE [options]",
            "  rb run src/app-miniserve.rb --check-config FILE",
            "  rb run src/app-miniserve.rb --journal-check FILE",
            "  rb run src/app-miniserve.rb --journal-repair FILE",
            "  rb run src/app-miniserve.rb --journal-summary FILE",
            "  rb run src/app-miniserve.rb --journal-compact FILE [--journal-keep N]",
            "  rb run src/app-miniserve.rb --recover DIR",
            "  rb run src/app-miniserve.rb --lock-status FILE",
            "  rb run src/app-miniserve.rb --help",
            "",
            "Options:",
            "  --root DIR          document root (default public)",
            "  --index NAME        index file inside directories (default index.html)",
            "  --no-listing        disable generated directory listings",
            "  --uploads           enable PUT, POST and DELETE uploads (disabled by default)",
            "  --no-uploads        explicitly disable uploads (the default)",
            "  --show-hidden       include dot files in listings",
            "  --max-upload N      maximum upload body in bytes",
            "  --max-body N        maximum request body in bytes",
            "  --max-header N      maximum request header block in bytes",
            "  --max-requests N    maximum pipelined requests per connection",
            "  --journal FILE      append checksummed upload/delete journal records",
            "  --state FILE        alias for --journal",
            "  --atomic-uploads    write uploads through a temporary file and rename",
            "  --no-atomic-uploads keep direct upload writes (the default)",
            "  --config FILE       load options from a checksummed config file",
            "  --lock FILE         hold a single-instance lock while serving",
            "  --no-redirect-tls   disable HTTPS redirects",
            "  --public-host HOST  canonical host required for HTTPS redirects",
            "  --tls-cert FILE     PEM certificate for TLS policy validation",
            "  --tls-key FILE      PEM private key for TLS policy validation",
            "  --tls-min VERSION   minimum TLS version: 1.2 or 1.3",
            "  --tls-max VERSION   maximum TLS version: 1.2 or 1.3",
            "  --redirect-tls      emit 308 redirects to https:// for plain HTTP requests",
            "  --serve             read HTTP requests from standard input",
            "  --request FILE      replay one raw HTTP request",
            "  --list DIR          print the directory listing as HTML",
            "  --tls-check         validate the configured certificate and key",
            "  --client-hello FILE parse a TLS ClientHello and print SNI metadata",
            "  --write-config FILE write the merged options to a config file",
            "  --check-config FILE validate a checksummed config file",
            "  --journal-check FILE verify journal checksums without rewriting",
            "  --journal-repair FILE drop corrupt journal records and keep a .bak",
            "  --journal-summary FILE print journal operation and byte totals",
            "  --journal-compact FILE drop corrupt records and optionally keep only the newest N",
            "  --journal-keep N    newest valid records kept by --journal-compact (0 keeps all)",
            "  --recover DIR       remove stale .ms-tmp- upload/config temp files",
            "  --lock-status FILE  report lock owner, liveness and staleness",
            "  --help              show this help",
            "",
            "Redblue has no TCP listener or TLS server API, so this binary speaks HTTP",
            "over stdin/stdout and validates TLS policy/PEM material for termination by",
            "a front proxy. See docs/ledger/app-miniserve.md for the core limitations."
        ]
        give back join(us_lines, "\n")
    end

    to read_file_text(rt_path)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        if not is_text(rt_path) then
            give back {ok: no, text: "", message: "path is not text"}
        end
        if files.exists(rt_path) is no then
            give back {ok: no, text: "", message: "file not found: " + rt_path}
        end
        set rt_text to ""
        try
            set rt_text to files.read(rt_path)
        catch error of Error rt_problem
            give back {ok: no, text: "", message: rt_problem.message}
        end
        give back {ok: yes, text: rt_text, message: ""}
    end

    to apply_tls_cli(at_config)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        set at_result to MiniServeTls.tls_config(at_config.tls)
        if at_result.ok is no then
            give back {ok: no, options: at_config, message: at_result.message}
        end
        give back {ok: yes, options: at_config, message: at_result.message}
    end

    to run_command(rc_arguments)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        import MiniServeState
        if not is_list(rc_arguments) then
            give back {ok: no, output: "", message: "arguments must be a list"}
        end
        if length(rc_arguments) is 0 then
            give back {ok: yes, output: usage(0), message: ""}
        end
        set rc_first to rc_arguments[0]
        if rc_first is "help" or rc_first is "--help" or rc_first is "-h" then
            give back {ok: yes, output: usage(0), message: ""}
        end
        if rc_first is "--version" or rc_first is "version" then
            give back {ok: yes, output: MS_SERVER_NAME + " " + MS_SERVER_VERSION, message: ""}
        end
        set rc_mode to rc_first
        set rc_request_path to ""
        if rc_first is "--request" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--request needs a file path."}
            end
            set rc_request_path to rc_arguments[1]
            set rc_mode to "request"
        end
        set rc_config to new_options(nothing)
        set rc_journal_keep to 0
        set rc_i to 1
        if rc_first is "--config" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--config needs a file."}
            end
            set rc_loaded to MiniServeState.config_read(rc_arguments[1])
            if rc_loaded.ok is no then
                give back {ok: no, output: "", message: rc_loaded.message}
            end
            set rc_config to new_options(rc_loaded.data)
            set rc_mode to "config"
            set rc_i to 2
        else if rc_mode is "request" then
            set rc_i to 2
        else if rc_first is "--list" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--list needs a directory."}
            end
            set rc_config.root to rc_arguments[1]
            set rc_mode to "list"
            set rc_i to 2
        else if rc_first is "--tls-check" then
            set rc_mode to "tls-check"
            set rc_i to 1
        else if rc_first is "--client-hello" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--client-hello needs a file."}
            end
            set rc_request_path to rc_arguments[1]
            set rc_mode to "client-hello"
            set rc_i to 2
        else if rc_first is "--write-config" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--write-config needs a file."}
            end
            set rc_request_path to rc_arguments[1]
            set rc_mode to "write-config"
            set rc_i to 2
        else if rc_first is "--check-config" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--check-config needs a file."}
            end
            set rc_request_path to rc_arguments[1]
            set rc_mode to "check-config"
            set rc_i to 2
        else if rc_first is "--journal-check" or rc_first is "--verify-journal" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: rc_first + " needs a file."}
            end
            set rc_request_path to rc_arguments[1]
            set rc_mode to "journal-check"
            set rc_i to 2
        else if rc_first is "--journal-repair" or rc_first is "--repair-journal" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: rc_first + " needs a file."}
            end
            set rc_request_path to rc_arguments[1]
            set rc_mode to "journal-repair"
            set rc_i to 2
        else if rc_first is "--journal-summary" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--journal-summary needs a file."}
            end
            set rc_request_path to rc_arguments[1]
            set rc_mode to "journal-summary"
            set rc_i to 2
        else if rc_first is "--journal-compact" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--journal-compact needs a file."}
            end
            set rc_request_path to rc_arguments[1]
            set rc_mode to "journal-compact"
            set rc_i to 2
        else if rc_first is "--recover" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--recover needs a directory."}
            end
            set rc_config.root to rc_arguments[1]
            set rc_mode to "recover"
            set rc_i to 2
        else if rc_first is "--lock-status" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--lock-status needs a file."}
            end
            set rc_request_path to rc_arguments[1]
            set rc_mode to "lock-status"
            set rc_i to 2
        else if rc_first is "--lock" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--lock needs a file."}
            end
            set rc_config.lock to rc_arguments[1]
            set rc_mode to "lock"
            set rc_i to 2
        else if rc_first is "--serve" or rc_first is "serve" then
            set rc_mode to "serve"
            set rc_i to 1
        end
        while rc_i < length(rc_arguments)
            set rc_arg to rc_arguments[rc_i]
            if rc_arg is "--root" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--root needs a directory."}
                end
                set rc_config.root to rc_arguments[rc_i + 1]
                set rc_i to rc_i + 2
            else if rc_arg is "--index" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--index needs a name."}
                end
                set rc_config.index to rc_arguments[rc_i + 1]
                set rc_i to rc_i + 2
            else if rc_arg is "--no-listing" then
                set rc_config.listing to no
                set rc_i to rc_i + 1
            else if rc_arg is "--uploads" then
                set rc_config.uploads to yes
                set rc_i to rc_i + 1
            else if rc_arg is "--no-uploads" then
                set rc_config.uploads to no
                set rc_i to rc_i + 1
            else if rc_arg is "--show-hidden" then
                set rc_config.show_hidden to yes
                set rc_i to rc_i + 1
            else if rc_arg is "--redirect-tls" then
                set rc_config.redirect_tls to yes
                set rc_i to rc_i + 1
            else if rc_arg is "--no-redirect-tls" then
                set rc_config.redirect_tls to no
                set rc_i to rc_i + 1
            else if rc_arg is "--public-host" or rc_arg is "--canonical-host" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: rc_arg + " needs a host name."}
                end
                set rc_config.public_host to rc_arguments[rc_i + 1]
                set rc_i to rc_i + 2
            else if rc_arg is "--max-upload" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--max-upload needs a number."}
                end
                set rc_number to MiniServeText.parse_int(rc_arguments[rc_i + 1])
                if rc_number is nothing then
                    give back {ok: no, output: "", message: "--max-upload needs a non-negative number."}
                end
                if rc_number < 0 then
                    give back {ok: no, output: "", message: "--max-upload needs a non-negative number."}
                end
                set rc_config.max_upload to rc_number
                set rc_i to rc_i + 2
            else if rc_arg is "--max-body" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--max-body needs a number."}
                end
                set rc_number to MiniServeText.parse_int(rc_arguments[rc_i + 1])
                if rc_number is nothing then
                    give back {ok: no, output: "", message: "--max-body needs a non-negative number."}
                end
                if rc_number < 0 then
                    give back {ok: no, output: "", message: "--max-body needs a non-negative number."}
                end
                set rc_config.max_body to rc_number
                set rc_i to rc_i + 2
            else if rc_arg is "--max-header" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--max-header needs a number."}
                end
                set rc_number to MiniServeText.parse_int(rc_arguments[rc_i + 1])
                if rc_number is nothing then
                    give back {ok: no, output: "", message: "--max-header needs a non-negative number."}
                end
                if rc_number < 0 then
                    give back {ok: no, output: "", message: "--max-header needs a non-negative number."}
                end
                set rc_config.max_header to rc_number
                set rc_i to rc_i + 2
            else if rc_arg is "--max-requests" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--max-requests needs a number."}
                end
                set rc_number to MiniServeText.parse_int(rc_arguments[rc_i + 1])
                if rc_number is nothing then
                    give back {ok: no, output: "", message: "--max-requests needs a non-negative number."}
                end
                if rc_number < 0 then
                    give back {ok: no, output: "", message: "--max-requests needs a non-negative number."}
                end
                set rc_config.max_requests to rc_number
                set rc_i to rc_i + 2
            else if rc_arg is "--tls-cert" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--tls-cert needs a file."}
                end
                set rc_tls_cfg to rc_config.tls
                set rc_tls_cfg.cert to rc_arguments[rc_i + 1]
                set rc_config.tls to rc_tls_cfg
                set rc_i to rc_i + 2
            else if rc_arg is "--tls-key" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--tls-key needs a file."}
                end
                set rc_tls_cfg to rc_config.tls
                set rc_tls_cfg.key to rc_arguments[rc_i + 1]
                set rc_config.tls to rc_tls_cfg
                set rc_i to rc_i + 2
            else if rc_arg is "--tls-min" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--tls-min needs a version."}
                end
                set rc_tls_cfg to rc_config.tls
                set rc_tls_cfg.min_version to rc_arguments[rc_i + 1]
                set rc_config.tls to rc_tls_cfg
                set rc_i to rc_i + 2
            else if rc_arg is "--tls-max" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--tls-max needs a version."}
                end
                set rc_tls_cfg to rc_config.tls
                set rc_tls_cfg.max_version to rc_arguments[rc_i + 1]
                set rc_config.tls to rc_tls_cfg
                set rc_i to rc_i + 2
            else if rc_arg is "--list" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--list needs a directory."}
                end
                set rc_config.root to rc_arguments[rc_i + 1]
                set rc_mode to "list"
                set rc_i to rc_i + 2
            else if rc_arg is "--tls-check" then
                set rc_mode to "tls-check"
                set rc_i to rc_i + 1
            else if rc_arg is "--client-hello" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--client-hello needs a file."}
                end
                set rc_request_path to rc_arguments[rc_i + 1]
                set rc_mode to "client-hello"
                set rc_i to rc_i + 2
            else if rc_arg is "--request" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--request needs a file path."}
                end
                set rc_request_path to rc_arguments[rc_i + 1]
                set rc_mode to "request"
                set rc_i to rc_i + 2
            else if rc_arg is "--config" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--config needs a file."}
                end
                set rc_loaded to MiniServeState.config_read(rc_arguments[rc_i + 1])
                if rc_loaded.ok is no then
                    give back {ok: no, output: "", message: rc_loaded.message}
                end
                set rc_config to new_options(rc_loaded.data)
                if rc_mode is "--config" then
                    set rc_mode to "config"
                end
                set rc_i to rc_i + 2
            else if rc_arg is "--journal" or rc_arg is "--state" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: rc_arg + " needs a file."}
                end
                set rc_config.journal to rc_arguments[rc_i + 1]
                set rc_i to rc_i + 2
            else if rc_arg is "--atomic-uploads" then
                set rc_config.atomic_uploads to yes
                set rc_i to rc_i + 1
            else if rc_arg is "--no-atomic-uploads" then
                set rc_config.atomic_uploads to no
                set rc_i to rc_i + 1
            else if rc_arg is "--lock" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--lock needs a file."}
                end
                set rc_config.lock to rc_arguments[rc_i + 1]
                set rc_i to rc_i + 2
            else if rc_arg is "--lock-status" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--lock-status needs a file."}
                end
                set rc_request_path to rc_arguments[rc_i + 1]
                set rc_mode to "lock-status"
                set rc_i to rc_i + 2
            else if rc_arg is "--write-config" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--write-config needs a file."}
                end
                set rc_request_path to rc_arguments[rc_i + 1]
                set rc_mode to "write-config"
                set rc_i to rc_i + 2
            else if rc_arg is "--check-config" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--check-config needs a file."}
                end
                set rc_request_path to rc_arguments[rc_i + 1]
                set rc_mode to "check-config"
                set rc_i to rc_i + 2
            else if rc_arg is "--journal-check" or rc_arg is "--verify-journal" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: rc_arg + " needs a file."}
                end
                set rc_request_path to rc_arguments[rc_i + 1]
                set rc_mode to "journal-check"
                set rc_i to rc_i + 2
            else if rc_arg is "--journal-repair" or rc_arg is "--repair-journal" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: rc_arg + " needs a file."}
                end
                set rc_request_path to rc_arguments[rc_i + 1]
                set rc_mode to "journal-repair"
                set rc_i to rc_i + 2
            else if rc_arg is "--journal-summary" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--journal-summary needs a file."}
                end
                set rc_request_path to rc_arguments[rc_i + 1]
                set rc_mode to "journal-summary"
                set rc_i to rc_i + 2
            else if rc_arg is "--journal-compact" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--journal-compact needs a file."}
                end
                set rc_request_path to rc_arguments[rc_i + 1]
                set rc_mode to "journal-compact"
                set rc_i to rc_i + 2
            else if rc_arg is "--journal-keep" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--journal-keep needs a number."}
                end
                set rc_number to MiniServeText.parse_int(rc_arguments[rc_i + 1])
                if rc_number is nothing then
                    give back {ok: no, output: "", message: "--journal-keep needs a non-negative number."}
                end
                if rc_number < 0 then
                    give back {ok: no, output: "", message: "--journal-keep needs a non-negative number."}
                end
                set rc_journal_keep to rc_number
                set rc_i to rc_i + 2
            else if rc_arg is "--recover" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back {ok: no, output: "", message: "--recover needs a directory."}
                end
                set rc_config.root to rc_arguments[rc_i + 1]
                set rc_mode to "recover"
                set rc_i to rc_i + 2
            else if rc_arg is "--serve" or rc_arg is "serve" then
                set rc_mode to "serve"
                set rc_i to rc_i + 1
            else
                give back {ok: no, output: "", message: "unknown option: " + rc_arg}
            end
        end
        if rc_mode is "tls-check" then
            set rc_tls to MiniServeTls.tls_config(rc_config.tls)
            if rc_tls.ok is no then
                give back {ok: no, output: "", message: rc_tls.message}
            end
            give back {ok: yes, output: json.stringify({ok: yes, enabled: rc_tls.enabled, cert: rc_tls.cert, key: rc_tls.key, min_version: rc_tls.min_version, max_version: rc_tls.max_version, message: rc_tls.message}), message: ""}
        end
        if rc_mode is "client-hello" then
            set rc_read to read_file_text(rc_request_path)
            if rc_read.ok is no then
                give back {ok: no, output: "", message: rc_read.message}
            end
            set rc_hello to MiniServeTls.parse_client_hello(rc_read.text)
            if rc_hello.ok is no then
                give back {ok: no, output: "", message: rc_hello.message}
            end
            give back {ok: yes, output: json.stringify({ok: yes, sni: rc_hello.sni, legacy_version: rc_hello.legacy_version, versions: rc_hello.versions, cipher_count: rc_hello.cipher_count}), message: ""}
        end
        if rc_mode is "config" then
            give back {ok: yes, output: json.stringify({ok: yes, root: rc_config.root, index: rc_config.index, listing: rc_config.listing, uploads: rc_config.uploads, journal: rc_config.journal, atomic_uploads: rc_config.atomic_uploads, lock: rc_config.lock, max_body: rc_config.max_body, max_header: rc_config.max_header, max_requests: rc_config.max_requests}), message: ""}
        end
        if rc_mode is "write-config" then
            set rc_written to MiniServeState.config_write(rc_request_path, rc_config)
            if rc_written.ok is no then
                give back {ok: no, output: "", message: rc_written.message}
            end
            give back {ok: yes, output: json.stringify({ok: yes, path: rc_written.path, journal: rc_config.journal, atomic_uploads: rc_config.atomic_uploads}), message: ""}
        end
        if rc_mode is "check-config" then
            set rc_checked_config to MiniServeState.config_read(rc_request_path)
            if rc_checked_config.ok is no then
                give back {ok: no, output: "", message: rc_checked_config.message}
            end
            give back {ok: yes, output: json.stringify({ok: yes, path: rc_checked_config.path, config: rc_checked_config.data}), message: ""}
        end
        if rc_mode is "journal-check" then
            set rc_verified to MiniServeState.journal_verify(rc_request_path, {})
            if rc_verified.ok is no then
                set rc_verify_message to rc_verified.message
                if rc_verify_message is "" then
                    set rc_verify_message to "journal contains " + to_text(rc_verified.invalid) + " invalid record(s)"
                end
                give back {ok: no, output: json.stringify({ok: no, valid: rc_verified.valid, invalid: rc_verified.invalid, total: rc_verified.total, truncated: rc_verified.truncated, message: rc_verify_message}), message: rc_verify_message}
            end
            give back {ok: yes, output: json.stringify({ok: yes, valid: rc_verified.valid, invalid: rc_verified.invalid, total: rc_verified.total, truncated: rc_verified.truncated}), message: ""}
        end
        if rc_mode is "journal-repair" then
            set rc_repaired to MiniServeState.journal_repair(rc_request_path, {})
            if rc_repaired.ok is no then
                give back {ok: no, output: "", message: rc_repaired.message}
            end
            give back {ok: yes, output: json.stringify({ok: yes, valid: rc_repaired.valid, dropped: rc_repaired.dropped, backup: rc_repaired.backup}), message: ""}
        end
        if rc_mode is "journal-summary" then
            set rc_summary_load to MiniServeState.journal_load(rc_request_path, {})
            if rc_summary_load.ok is no then
                give back {ok: no, output: "", message: rc_summary_load.message}
            end
            if rc_summary_load.enabled is no then
                give back {ok: no, output: "", message: "no journal path given"}
            end
            if rc_summary_load.exists is no then
                give back {ok: no, output: "", message: "journal not found: " + rc_request_path}
            end
            set rc_summary_counts to MiniServeState.journal_summary(rc_summary_load.entries)
            give back {ok: yes, output: json.stringify({ok: yes, total: rc_summary_load.total, valid: rc_summary_load.valid, invalid: rc_summary_load.invalid, truncated: rc_summary_load.truncated, put: rc_summary_counts.put, post: rc_summary_counts.post, multipart: rc_summary_counts.multipart, delete: rc_summary_counts.delete, bytes: rc_summary_counts.bytes}), message: ""}
        end
        if rc_mode is "journal-compact" then
            set rc_compacted to MiniServeState.journal_compact(rc_request_path, {keep_last: rc_journal_keep})
            if rc_compacted.ok is no then
                give back {ok: no, output: "", message: rc_compacted.message}
            end
            give back {ok: yes, output: json.stringify({ok: yes, kept: rc_compacted.kept, dropped: rc_compacted.dropped, invalid: rc_compacted.invalid, truncated: rc_compacted.truncated, backup: rc_compacted.backup}), message: ""}
        end
        if rc_mode is "recover" then
            set rc_recovered to MiniServeState.recover_temps(rc_config.root, {})
            if rc_recovered.ok is no then
                give back {ok: no, output: json.stringify({ok: no, root: rc_recovered.root, scanned: rc_recovered.scanned, removed: rc_recovered.removed, failed: rc_recovered.failed, message: rc_recovered.message}), message: rc_recovered.message}
            end
            give back {ok: yes, output: json.stringify({ok: yes, root: rc_recovered.root, scanned: rc_recovered.scanned, removed: rc_recovered.removed, failed: rc_recovered.failed}), message: ""}
        end
        if rc_mode is "lock-status" then
            set rc_lock_status to MiniServeState.lock_status(rc_request_path, 0)
            set rc_lock_json to {ok: yes, exists: rc_lock_status.exists, stale: rc_lock_status.stale, alive: rc_lock_status.alive, owned: rc_lock_status.owned}
            if rc_lock_status.lock is not nothing then
                set rc_lock_json to {ok: yes, exists: rc_lock_status.exists, stale: rc_lock_status.stale, alive: rc_lock_status.alive, owned: rc_lock_status.owned, pid: rc_lock_status.lock.pid, created: rc_lock_status.lock.created}
            end
            give back {ok: yes, output: json.stringify(rc_lock_json), message: rc_lock_status.message}
        end
        if rc_mode is "lock" then
            set rc_acquired to MiniServeState.acquire_lock(rc_config.lock, 0, 0)
            if rc_acquired.ok is no then
                give back {ok: no, output: "", message: rc_acquired.message}
            end
            set rc_released to MiniServeState.release_lock(rc_config.lock, rc_acquired.lock.token)
            give back {ok: yes, output: json.stringify({ok: yes, acquired: rc_acquired.acquired, recovered: rc_acquired.recovered, released: rc_released.released, pid: rc_acquired.lock.pid}), message: rc_released.message}
        end
        if rc_mode is "list" then
            set rc_request to {method: "GET", path: "/", raw_path: "/", headers: [], body: "", params: []}
            set rc_response to MiniServeFiles.directory_listing_html(rc_request, rc_config.root, rc_config)
            if rc_response.status is not 200 then
                give back {ok: no, output: "", message: rc_response.body}
            end
            give back {ok: yes, output: rc_response.body, message: ""}
        end
        if rc_mode is "request" then
            set rc_read to read_file_text(rc_request_path)
            if rc_read.ok is no then
                give back {ok: no, output: "", message: rc_read.message}
            end
            set rc_result to process_request(rc_read.text, rc_config)
            if rc_result.need_more is yes then
                give back {ok: no, output: "", message: "incomplete request: " + rc_result.message}
            end
            give back {ok: yes, output: rc_result.output, message: rc_result.message}
        end
        if rc_mode is "serve" or rc_first is "--serve" or rc_first is "serve" then
            set rc_lock_token to ""
            if rc_config.lock is not "" then
                set rc_acquired to MiniServeState.acquire_lock(rc_config.lock, 0, 0)
                if rc_acquired.ok is no then
                    give back {ok: no, output: "", message: rc_acquired.message}
                end
                set rc_lock_token to rc_acquired.lock.token
            end
            if rc_config.tls.cert is not "" or rc_config.tls.key is not "" then
                set rc_checked to apply_tls_cli(rc_config)
                if rc_checked.ok is no then
                    if rc_lock_token is not "" then
                        MiniServeState.release_lock(rc_config.lock, rc_lock_token)
                    end
                    give back {ok: no, output: "", message: rc_checked.message}
                end
            end
            serve_stdio(rc_config)
            if rc_lock_token is not "" then
                MiniServeState.release_lock(rc_config.lock, rc_lock_token)
            end
            give back {ok: yes, output: "", message: ""}
        end
        give back {ok: no, output: "", message: "unknown option: " + rc_first + ". Try --help."}
    end

    to main(mn_arguments)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        set mn_result to run_command(mn_arguments)
        if mn_result.ok is yes then
            if mn_result.output is not "" then
                say mn_result.output
            end
        else
            console.error("Error: " + mn_result.message)
        end
    end

    to slice_safe(ts_value, ts_start, ts_count)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.slice_safe(ts_value, ts_start, ts_count)
    end

    to char_at(tc_value, tc_index)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.char_at(tc_value, tc_index)
    end

    to byte_length(tb_value)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.byte_length(tb_value)
    end

    to bytes_of(tbo_value)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.bytes_of(tbo_value)
    end

    to take_bytes_checked(tbc_value, tbc_count)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.take_bytes_checked(tbc_value, tbc_count)
    end

    to strip_cr(sc_line)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.strip_cr(sc_line)
    end

    to is_blank_text(ib_value)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.is_blank_text(ib_value)
    end

    to hex_value(hv_char)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.hex_value(hv_char)
    end

    to hex_to_number(hn_text)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.hex_to_number(hn_text)
    end

    to parse_int(pi_text)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.parse_int(pi_text)
    end

    to parse_uint(pu_text)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.parse_uint(pu_text)
    end

    to percent_decode(pd_text, pd_plus)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.percent_decode(pd_text, pd_plus)
    end

    to normalize_path(np_path)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.normalize_path(np_path)
    end

    to has_parent_segment(hp_path)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.has_parent_segment(hp_path)
    end

    to html_escape(he_text)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.html_escape(he_text)
    end

    to is_url_unreserved(ur_char)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.is_url_unreserved(ur_char)
    end

    to url_escape_path(ue_text)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.url_escape_path(ue_text)
    end

    to format_size(fs_bytes)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeText.format_size(fs_bytes)
    end

    to absolute_target_tail(hat_rest)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.absolute_target_tail(hat_rest)
    end

    to parse_target(pt_target)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.parse_target(pt_target)
    end

    to target_has_parent(tp_target)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.target_has_parent(tp_target)
    end

    to parse_query(pq_query)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.parse_query(pq_query)
    end

    to query_value(qv_pairs, qv_name)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.query_value(qv_pairs, qv_name)
    end

    to header_get(hg_headers, hg_name)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.header_get(hg_headers, hg_name)
    end

    to header_add(ha_headers, ha_name, ha_value)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.header_add(ha_headers, ha_name, ha_value)
    end

    to header_set(hs_headers, hs_name, hs_value)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.header_set(hs_headers, hs_name, hs_value)
    end

    to header_remove(hr_headers, hr_name)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.header_remove(hr_headers, hr_name)
    end

    to header_values(hv_headers, hv_name)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.header_values(hv_headers, hv_name)
    end

    to header_join_values(hj_headers, hj_name)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.header_join_values(hj_headers, hj_name)
    end

    to header_tokens(ht_headers, ht_name)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.header_tokens(ht_headers, ht_name)
    end

    to header_has_token(hht_headers, hht_name, hht_token)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.header_has_token(hht_headers, hht_name, hht_token)
    end

    to is_header_token(iht_value)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.is_header_token(iht_value)
    end

    to has_control_char(hcc_value)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.has_control_char(hcc_value)
    end

    to find_header_end(fh_text)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.find_header_end(fh_text)
    end

    to split_header_lines(sh_text)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.split_header_lines(sh_text)
    end

    to split_whitespace(sw_text)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.split_whitespace(sw_text)
    end

    to parse_request_line(pr_line)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.parse_request_line(pr_line)
    end

    to parse_header_line(ph_line)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.parse_header_line(ph_line)
    end

    to header_declared_length(hdl_text)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.header_declared_length(hdl_text)
    end

    to decode_chunked_limited(dc_text, dc_max, dc_max_header, dc_framing)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.decode_chunked_limited(dc_text, dc_max, dc_max_header, dc_framing)
    end

    to decode_chunked(dcw_text, dcw_max)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.decode_chunked(dcw_text, dcw_max)
    end

    to parse_request_bounded(pr_raw, pr_max_body, pr_max_header)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.parse_request_bounded(pr_raw, pr_max_body, pr_max_header)
    end

    to parse_request(pq_raw)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.parse_request(pq_raw)
    end

    to parse_request_limited(pq_raw, pq_max_body)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.parse_request_limited(pq_raw, pq_max_body)
    end

    to parse_requests(prs_raw)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.parse_requests(prs_raw)
    end

    to reason_phrase(rp_status)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.reason_phrase(rp_status)
    end

    to make_response(mr_status, mr_headers, mr_body)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.make_response(mr_status, mr_headers, mr_body)
    end

    to text_response(tr_status, tr_body, tr_type)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.text_response(tr_status, tr_body, tr_type)
    end

    to html_response(hr_status, hr_body)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.html_response(hr_status, hr_body)
    end

    to json_response(jr_status, jr_value, jr_headers)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.json_response(jr_status, jr_value, jr_headers)
    end

    to empty_response(er_status)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.empty_response(er_status)
    end

    to redirect_response(rd_status, rd_location)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.redirect_response(rd_status, rd_location)
    end

    to serialize_response(sr_response, sr_method)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.serialize_response(sr_response, sr_method)
    end

    to normalize_etag(ne_value)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.normalize_etag(ne_value)
    end

    to etag_matches(em_header, em_etag)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.etag_matches(em_header, em_etag)
    end

    to etag_strong_matches(esm_header, esm_etag)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.etag_strong_matches(esm_header, esm_etag)
    end

    to evaluate_conditionals(ecn_request, ecn_etag, ecn_method)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.evaluate_conditionals(ecn_request, ecn_etag, ecn_method)
    end

    to content_range_header(crh_start, crh_finish, crh_total)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.content_range_header(crh_start, crh_finish, crh_total)
    end

    to byte_slice_text(bst_text, bst_start, bst_finish)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.byte_slice_text(bst_text, bst_start, bst_finish)
    end

    to parse_range_part(prp_text, prp_total)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.parse_range_part(prp_text, prp_total)
    end

    to parse_ranges(prs_text, prs_total)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.parse_ranges(prs_text, prs_total)
    end

    to combined_range_header(crhs_headers)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.combined_range_header(crhs_headers)
    end

    to multipart_range_response(mpr_body, mpr_type, mpr_ranges, mpr_etag, mpr_head)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.multipart_range_response(mpr_body, mpr_type, mpr_ranges, mpr_etag, mpr_head)
    end

    to range_response(rrs_request, rrs_body, rrs_type, rrs_etag, rrs_head)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.range_response(rrs_request, rrs_body, rrs_type, rrs_etag, rrs_head)
    end

    to request_keep_alive(rka_request)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.request_keep_alive(rka_request)
    end

    to mime_type(mt_path)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.mime_type(mt_path)
    end

    to is_directory(id_path)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.is_directory(id_path)
    end

    to file_size(fs_path)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.file_size(fs_path)
    end

    to path_appears_directory_link(pdl_path)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.path_appears_directory_link(pdl_path)
    end

    to static_path_confined(sc_root, sc_candidate)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.static_path_confined(sc_root, sc_candidate)
    end

    to decode_request_path(dr_request)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.decode_request_path(dr_request)
    end

    to resolve_static(rs_root, rs_path, rs_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.resolve_static(rs_root, rs_path, rs_options)
    end

    to listing_entries(le_root, le_rel, le_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.listing_entries(le_root, le_rel, le_options)
    end

    to directory_listing_html(dl_request, dl_root, dl_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.directory_listing_html(dl_request, dl_root, dl_options)
    end

    to upload_target(ut_root, ut_raw_path)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.upload_target(ut_root, ut_raw_path)
    end

    to upload_directory(ud_root, ud_raw_path)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.upload_directory(ud_root, ud_raw_path)
    end

    to sanitize_filename(sf_name)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.sanitize_filename(sf_name)
    end

    to unquote_value(uq_value)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.unquote_value(uq_value)
    end

    to parse_disposition(pd_value)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.parse_disposition(pd_value)
    end

    to strip_part_edges(pe_text)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.strip_part_edges(pe_text)
    end

    to parse_multipart(pm_body, pm_boundary)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.parse_multipart(pm_body, pm_boundary)
    end

    to boundary_from_content_type(bf_content_type)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.boundary_from_content_type(bf_content_type)
    end

    to upload_write(uw_path, uw_body, uw_existed)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.upload_write(uw_path, uw_body, uw_existed)
    end

    to put_upload(pu_request, pu_root, pu_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.put_upload(pu_request, pu_root, pu_options)
    end

    to post_raw_upload(pr_request, pr_root, pr_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.post_raw_upload(pr_request, pr_root, pr_options)
    end

    to multipart_upload(mu_request, mu_root, mu_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.multipart_upload(mu_request, mu_root, mu_options)
    end

    to delete_upload(du_request, du_root, du_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.delete_upload(du_request, du_root, du_options)
    end

    to handle_upload(hu_request, hu_root, hu_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.handle_upload(hu_request, hu_root, hu_options)
    end

    to atomic_write(aw_path, aw_text)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        import MiniServeState
        give back MiniServeState.atomic_write(aw_path, aw_text)
    end

    to journal_record(jr_op, jr_path, jr_body)
        import MiniServeState
        give back MiniServeState.journal_record(jr_op, jr_path, jr_body)
    end

    to journal_append(ja_path, ja_record)
        import MiniServeState
        give back MiniServeState.journal_append(ja_path, ja_record)
    end

    to journal_load(jl_path, jl_options)
        import MiniServeState
        give back MiniServeState.journal_load(jl_path, jl_options)
    end

    to journal_verify(jv_path, jv_options)
        import MiniServeState
        give back MiniServeState.journal_verify(jv_path, jv_options)
    end

    to journal_repair(jr_path, jr_options)
        import MiniServeState
        give back MiniServeState.journal_repair(jr_path, jr_options)
    end

    to journal_summary(js_entries)
        import MiniServeState
        give back MiniServeState.journal_summary(js_entries)
    end

    to config_write(cw_path, cw_data)
        import MiniServeState
        give back MiniServeState.config_write(cw_path, cw_data)
    end

    to config_read(cr_path)
        import MiniServeState
        give back MiniServeState.config_read(cr_path)
    end

    to lock_status(ls_path)
        import MiniServeState
        give back MiniServeState.lock_status(ls_path, 0)
    end

    to acquire_lock(al_path)
        import MiniServeState
        give back MiniServeState.acquire_lock(al_path, 0, 0)
    end

    to release_lock(rl_path, rl_token)
        import MiniServeState
        give back MiniServeState.release_lock(rl_path, rl_token)
    end

    to recover_temps(rt_root, rt_options)
        import MiniServeState
        give back MiniServeState.recover_temps(rt_root, rt_options)
    end

    to tls_version_text(tv_code)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeTls.tls_version_text(tv_code)
    end

    to tls_version_rank(tv_version)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeTls.tls_version_rank(tv_version)
    end

    to read_u8(ru_bytes, ru_pos)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeTls.read_u8(ru_bytes, ru_pos)
    end

    to read_u16(ru_bytes, ru_pos)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeTls.read_u16(ru_bytes, ru_pos)
    end

    to read_u24(ru_bytes, ru_pos)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeTls.read_u24(ru_bytes, ru_pos)
    end

    to read_bytes_text(rbt_bytes, rbt_start, rbt_count)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeTls.read_bytes_text(rbt_bytes, rbt_start, rbt_count)
    end

    to read_text_file(rt_path)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeTls.read_text_file(rt_path)
    end

    to expect_is_acceptable(ei_headers)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeHttp.expect_is_acceptable(ei_headers)
    end

    to path_has_control(ph_text)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.path_has_control(ph_text)
    end

    to options_response(op_options)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeFiles.options_response(op_options)
    end

    to host_is_safe(hi_host)
        import MiniServeText
        import MiniServeHttp
        import MiniServeFiles
        import MiniServeTls
        give back MiniServeTls.host_is_safe(hi_host)
    end

    export all
end

MiniServe.main(sys.argv())
