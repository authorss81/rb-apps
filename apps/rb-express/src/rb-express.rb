import ExpressHttp
import ExpressErrors
import ExpressBody
import ExpressCors
module RbExpress
    constant VERSION to "0.2.0"
    constant EXPRESS_NAME to "rb-express"

    to version(ve_marker)
        give back VERSION
    end

    to new_app(na_options)
        import ExpressBody
        set na_settings to {}
        if is_record(na_options) then
            set na_settings to na_options
        end
        set na_cors to na_settings.cors
        set na_body_parser to na_settings.body_parser
        if na_settings.body_parser_kind is not nothing then
            set na_body_parser to ExpressBody.new_body_parser(na_settings.body_parser_kind, na_settings.body_parser_options)
        end
        give back {
            routes: [],
            middlewares: [],
            error_middlewares: [],
            settings: na_settings,
            cors: na_cors,
            body_parser: na_body_parser,
            version: VERSION
        }
    end

    to route(ar_app, ar_method, ar_pattern, ar_handler)
        set ar_app_value to ar_app
        if not is_record(ar_app_value) then
            set ar_app_value to new_app(nothing)
        else if not is_list(ar_app_value.routes) then
            set ar_app_value to new_app(nothing)
        end
        set ar_methods to [ar_method]
        if is_list(ar_method) then
            set ar_methods to ar_method
        end
        for each ar_method_value in ar_methods
            set ar_app_value.routes to push(ar_app_value.routes, {
                method: uppercase(to_text(ar_method_value)),
                pattern: to_text(ar_pattern),
                handler: ar_handler
            })
        end
        give back ar_app_value
    end

    to get(gt_app, gt_pattern, gt_handler)
        give back route(gt_app, "GET", gt_pattern, gt_handler)
    end

    to post(po_app, po_pattern, po_handler)
        give back route(po_app, "POST", po_pattern, po_handler)
    end

    to put(pu_app, pu_pattern, pu_handler)
        give back route(pu_app, "PUT", pu_pattern, pu_handler)
    end

    to patch(pa_app, pa_pattern, pa_handler)
        give back route(pa_app, "PATCH", pa_pattern, pa_handler)
    end

    to delete(de_app, de_pattern, de_handler)
        give back route(de_app, "DELETE", de_pattern, de_handler)
    end

    to options(op_app, op_pattern, op_handler)
        give back route(op_app, "OPTIONS", op_pattern, op_handler)
    end

    to head(he_app, he_pattern, he_handler)
        give back route(he_app, "HEAD", he_pattern, he_handler)
    end

    to any(an_app, an_pattern, an_handler)
        give back route(an_app, "*", an_pattern, an_handler)
    end

    to all(al_app, al_pattern, al_handler)
        give back any(al_app, al_pattern, al_handler)
    end

    to use(us_app, us_first, us_second)
        import ExpressHttp
        set us_app_value to us_app
        if not is_record(us_app_value) then
            set us_app_value to new_app(nothing)
        else if not is_list(us_app_value.middlewares) then
            set us_app_value to new_app(nothing)
        end
        set us_path to "/"
        set us_handler to us_first
        if us_second is not nothing then
            set us_path to to_text(us_first)
            set us_handler to us_second
        end
        if us_path is "" then
            set us_path to "/"
        end
        if not starts_with(us_path, "/") then
            set us_path to "/" + us_path
        end
        if length(us_path) > 1 and ends_with(us_path, "/") then
            set us_path to ExpressHttp.slice_safe(us_path, 0, length(us_path) - 1)
        end
        set us_app_value.middlewares to push(us_app_value.middlewares, {path: us_path, handler: us_handler, kind: "normal"})
        give back us_app_value
    end

    to use_error(ue_app, ue_first, ue_second)
        import ExpressHttp
        set ue_app_value to ue_app
        if not is_record(ue_app_value) then
            set ue_app_value to new_app(nothing)
        else if not is_list(ue_app_value.error_middlewares) then
            set ue_app_value to new_app(nothing)
        end
        set ue_path to "/"
        set ue_handler to ue_first
        if ue_second is not nothing then
            set ue_path to to_text(ue_first)
            set ue_handler to ue_second
        end
        if ue_path is "" then
            set ue_path to "/"
        end
        if not starts_with(ue_path, "/") then
            set ue_path to "/" + ue_path
        end
        if length(ue_path) > 1 and ends_with(ue_path, "/") then
            set ue_path to ExpressHttp.slice_safe(ue_path, 0, length(ue_path) - 1)
        end
        set ue_app_value.error_middlewares to push(ue_app_value.error_middlewares, {path: ue_path, handler: ue_handler, kind: "error"})
        give back ue_app_value
    end

    to enable_cors(ec_app, ec_options)
        import ExpressCors
        set ec_app_value to ec_app
        if not is_record(ec_app_value) then
            set ec_app_value to new_app(nothing)
        end
        set ec_app_value.cors to ExpressCors.normalize(ec_options)
        give back ec_app_value
    end

    to enable_body_parser(eb_app, eb_kind, eb_options)
        import ExpressBody
        set eb_app_value to eb_app
        if not is_record(eb_app_value) then
            set eb_app_value to new_app(nothing)
        end
        set eb_app_value.body_parser to ExpressBody.new_body_parser(eb_kind, eb_options)
        give back eb_app_value
    end

    to pattern_segments(ps_pattern)
        import ExpressHttp
        set ps_clean to ExpressHttp.normalize_path(ps_pattern)
        if ps_clean is not "/" and ends_with(ps_clean, "/") then
            set ps_clean to ExpressHttp.slice_safe(ps_clean, 0, length(ps_clean) - 1)
        end
        if ps_clean is "/" then
            give back []
        end
        give back text.split(ExpressHttp.slice_safe(ps_clean, 1, length(ps_clean) - 1), "/")
    end

    to match_pattern(mp_pattern, mp_path)
        import ExpressHttp
        set mp_parts to pattern_segments(mp_pattern)
        set mp_actual to pattern_segments(mp_path)
        set mp_params to []
        set mp_index to 0
        while mp_index < length(mp_parts)
            set mp_part to mp_parts[mp_index]
            if starts_with(mp_part, "*") then
                set mp_name to ExpressHttp.slice_safe(mp_part, 1, length(mp_part) - 1)
                set mp_rest to []
                set mp_j to mp_index
                while mp_j < length(mp_actual)
                    set mp_rest to push(mp_rest, mp_actual[mp_j])
                    set mp_j to mp_j + 1
                end
                set mp_params to push(mp_params, {name: mp_name, value: join(mp_rest, "/")})
                give back {matched: yes, params: mp_params}
            else if starts_with(mp_part, ":") then
                if mp_index >= length(mp_actual) then
                    give back {matched: no, params: []}
                end
                set mp_name to ExpressHttp.slice_safe(mp_part, 1, length(mp_part) - 1)
                set mp_params to push(mp_params, {name: mp_name, value: mp_actual[mp_index]})
                set mp_index to mp_index + 1
            else
                if mp_index >= length(mp_actual) then
                    give back {matched: no, params: []}
                end
                if mp_actual[mp_index] is not mp_part then
                    give back {matched: no, params: []}
                end
                set mp_index to mp_index + 1
            end
        end
        if length(mp_actual) is not length(mp_parts) then
            give back {matched: no, params: []}
        end
        give back {matched: yes, params: mp_params}
    end

    to match_route(mr_app, mr_method, mr_path)
        set mr_routes to []
        if is_record(mr_app) then
            if is_list(mr_app.routes) then
                set mr_routes to mr_app.routes
            end
        end
        set mr_method_value to "GET"
        if is_text(mr_method) then
            if trim(mr_method) is not "" then
                set mr_method_value to trim(mr_method)
            end
        end
        set mr_method_up to uppercase(mr_method_value)
        set mr_allowed to []
        for each mr_route in mr_routes
            set mr_matched to match_pattern(mr_route.pattern, mr_path)
            if mr_matched.matched is yes then
                set mr_route_method to uppercase(mr_route.method)
                if mr_route_method is mr_method_up or mr_route_method is "*" or mr_route_method is "ANY" then
                    give back {ok: yes, route: mr_route, params: mr_matched.params, allowed: []}
                end
                if mr_method_up is "HEAD" and mr_route_method is "GET" then
                    give back {ok: yes, route: mr_route, params: mr_matched.params, allowed: []}
                end
                if contains(mr_allowed, mr_route_method) is no then
                    set mr_allowed to push(mr_allowed, mr_route_method)
                end
            end
        end
        give back {ok: no, route: nothing, params: [], allowed: mr_allowed}
    end

    to prefix_matches(pm_prefix, pm_path)
        import ExpressHttp
        set pm_clean to ExpressHttp.normalize_path(pm_prefix)
        set pm_value to ExpressHttp.normalize_path(pm_path)
        if pm_clean is "/" then
            give back yes
        end
        if pm_value is pm_clean then
            give back yes
        end
        if starts_with(pm_value, pm_clean + "/") then
            give back yes
        end
        give back no
    end

    to error_signal(es_value)
        if not is_record(es_value) then
            give back no
        end
        if es_value.error is nothing then
            give back no
        end
        give back yes
    end

    to run_chain(rc_list, rc_index, rc_request, rc_response)
        import ExpressErrors
        if not is_list(rc_list) then
            give back {handled: no, response: rc_response, request: rc_request, error: nothing}
        end
        set rc_current to rc_request
        set rc_position to rc_index
        set rc_base_response to rc_response
        while rc_position < length(rc_list)
            set rc_entry to rc_list[rc_position]
            set rc_skip to no
            if not is_record(rc_entry) then
                set rc_skip to yes
            else if rc_entry.handler is nothing then
                set rc_skip to yes
            else if prefix_matches(rc_entry.path, rc_current.path) is no then
                set rc_skip to yes
            end
            if rc_skip is yes then
                set rc_position to rc_position + 1
            else
                set rc_advanced to no
                set rc_signal to nothing
                set rc_next to to(rn_signal)
                    set rc_advanced to yes
                    set rc_signal to rn_signal
                    give back nothing
                end
                set rc_result to nothing
                set rc_handler to rc_entry.handler
                try
                    set rc_result to rc_handler(rc_current, rc_base_response, rc_next)
                catch error of Error rc_problem
                    give back {handled: yes, response: nothing, request: rc_current, error: ExpressErrors.internal_error(rc_problem.message)}
                end
                if rc_advanced is yes then
                    if is_record(rc_signal) then
                        if rc_signal.error is nothing then
                            if is_record(rc_signal.request) then
                                set rc_current to rc_signal.request
                            end
                        else
                            give back {handled: yes, response: nothing, request: rc_current, error: ExpressErrors.normalize(rc_signal.error, 500)}
                        end
                    else if rc_signal is not nothing then
                        give back {handled: yes, response: nothing, request: rc_current, error: ExpressErrors.normalize(rc_signal, 500)}
                    end
                    set rc_position to rc_position + 1
                else if rc_result is nothing then
                    set rc_position to rc_position + 1
                else
                    if is_record(rc_result) then
                        if is_number(rc_result.status) then
                            give back {handled: yes, response: rc_result, request: rc_current, error: nothing}
                        end
                    end
                    if error_signal(rc_result) is yes then
                        give back {handled: yes, response: nothing, request: rc_current, error: ExpressErrors.normalize(rc_result.error, 500)}
                    end
                    if is_record(rc_result) then
                        if rc_result.ok is no then
                            give back {handled: yes, response: nothing, request: rc_current, error: ExpressErrors.from_failure(rc_result.message)}
                        end
                    end
                    give back {handled: yes, response: rc_result, request: rc_current, error: nothing}
                end
            end
        end
        give back {handled: no, response: rc_base_response, request: rc_current, error: nothing}
    end

    to run_error_chain(rec_list, rec_index, rec_error, rec_request, rec_response)
        import ExpressErrors
        if not is_list(rec_list) then
            give back {handled: no, response: nothing, error: rec_error}
        end
        set rec_current to rec_error
        set rec_position to rec_index
        while rec_position < length(rec_list)
            set rec_entry to rec_list[rec_position]
            set rec_skip to no
            if not is_record(rec_entry) then
                set rec_skip to yes
            else if rec_entry.handler is nothing then
                set rec_skip to yes
            else if prefix_matches(rec_entry.path, rec_request.path) is no then
                set rec_skip to yes
            end
            if rec_skip is yes then
                set rec_position to rec_position + 1
            else
                set rec_advanced to no
                set rec_signal to nothing
                set rec_next to to(ren_signal)
                    set rec_advanced to yes
                    set rec_signal to ren_signal
                    give back nothing
                end
                set rec_result to nothing
                set rec_handler to rec_entry.handler
                try
                    set rec_result to rec_handler(rec_current, rec_request, rec_response, rec_next)
                catch error of Error rec_problem
                    give back {handled: yes, response: nothing, error: ExpressErrors.internal_error(rec_problem.message)}
                end
                if rec_advanced is yes then
                    if rec_signal is not nothing then
                        set rec_current to ExpressErrors.normalize(rec_signal, 500)
                    end
                    set rec_position to rec_position + 1
                else if rec_result is nothing then
                    set rec_position to rec_position + 1
                else
                    if is_record(rec_result) then
                        if is_number(rec_result.status) then
                            give back {handled: yes, response: rec_result, error: nothing}
                        end
                    end
                    if error_signal(rec_result) is yes then
                        give back {handled: yes, response: nothing, error: ExpressErrors.normalize(rec_result.error, 500)}
                    end
                    if is_record(rec_result) then
                        if rec_result.ok is no then
                            give back {handled: yes, response: nothing, error: ExpressErrors.from_failure(rec_result.message)}
                        end
                    end
                    give back {handled: yes, response: rec_result, error: rec_current}
                end
            end
        end
        give back {handled: no, response: nothing, error: rec_current}
    end

    to call_route(cr_route, cr_request, cr_params)
        import ExpressErrors
        set cr_request.params to cr_params
        set cr_response to {status: 200, reason: "OK", headers: [], body: ""}
        set cr_result to nothing
        set cr_handler to cr_route.handler
        try
            set cr_result to cr_handler(cr_request, cr_params)
        catch error of Error cr_problem
            give back {ok: no, response: nothing, error: ExpressErrors.internal_error(cr_problem.message)}
        end
        if cr_result is nothing then
            give back {ok: yes, response: cr_response, error: nothing}
        end
        if is_record(cr_result) then
            if is_number(cr_result.status) then
                give back {ok: yes, response: cr_result, error: nothing}
            end
        end
        if error_signal(cr_result) is yes then
            give back {ok: no, response: nothing, error: ExpressErrors.normalize(cr_result.error, 500)}
        end
        if is_record(cr_result) then
            if cr_result.ok is no then
                give back {ok: no, response: nothing, error: ExpressErrors.from_failure(cr_result.message)}
            end
        end
        give back {ok: yes, response: cr_result, error: nothing}
    end

    to prepare_body(pb_app, pb_request)
        import ExpressErrors
        import ExpressBody
        if not is_record(pb_app) then
            give back {ok: yes, request: pb_request, error: nothing}
        end
        if pb_app.body_parser is nothing then
            give back {ok: yes, request: pb_request, error: nothing}
        end
        if not is_record(pb_request) then
            give back {ok: no, request: pb_request, error: ExpressErrors.http_error(400, "Request is not valid", "invalid_request", nothing)}
        end
        if pb_request.body is not nothing then
            if pb_request.body_error is nothing then
                give back {ok: yes, request: pb_request, error: nothing}
            end
        end
        set pb_chunks to []
        if is_list(pb_request.body_chunks) then
            if length(pb_request.body_chunks) > 0 then
                set pb_chunks to pb_request.body_chunks
            end
        else if is_text(pb_request.raw_body) then
            set pb_chunks to [pb_request.raw_body]
        end
        set pb_result to ExpressBody.parse_body(pb_request, pb_chunks, pb_app.body_parser)
        if pb_result.error is nothing and pb_result.need_more is yes then
            give back {ok: no, request: pb_result.request, error: ExpressErrors.http_error(400, "Incomplete body", "incomplete_body", nothing)}
        end
        give back {ok: pb_result.ok, request: pb_result.request, error: pb_result.error}
    end

    to finalize(fi_app, fi_request, fi_response)
        import ExpressHttp
        import ExpressCors
        set fi_final to fi_response
        if not is_record(fi_final) then
            set fi_final to ExpressHttp.make_response(200, [], "")
        end
        if is_record(fi_app) and is_record(fi_request) then
            if fi_app.cors is not nothing then
                set fi_final to ExpressCors.apply(fi_app.cors, fi_request, fi_final)
            end
        end
        give back fi_final
    end

    to run_app(ra_app, ra_request)
        import ExpressHttp
        import ExpressErrors
        set ra_app_value to ra_app
        if not is_record(ra_app_value) then
            set ra_app_value to new_app(nothing)
        end
        set ra_request_value to ra_request
        if not is_record(ra_request_value) then
            set ra_request_value to {method: "GET", path: "/", headers: [], body: nothing, raw_body: "", params: [], body_chunks: []}
        end
        if not is_text(ra_request_value.path) then
            set ra_request_value.path to "/"
        end
        set ra_method_ok to no
        if is_text(ra_request_value.method) then
            if trim(ra_request_value.method) is not "" then
                set ra_method_ok to yes
            end
        end
        if ra_method_ok is no then
            set ra_request_value.method to "GET"
        end
        set ra_body to prepare_body(ra_app_value, ra_request_value)
        set ra_request_value to ra_body.request
        if ra_body.error is not nothing then
            set ra_error_result to run_error_chain(ra_app_value.error_middlewares, 0, ra_body.error, ra_request_value, nothing)
            if ra_error_result.response is nothing then
                set ra_fallback_error to ra_body.error
                if ra_error_result.error is not nothing then
                    set ra_fallback_error to ra_error_result.error
                end
                set ra_error_response to ExpressErrors.error_response(ra_fallback_error, ra_request_value)
            else
                set ra_error_response to ra_error_result.response
            end
            give back finalize(ra_app_value, ra_request_value, ra_error_response)
        end
        set ra_base_response to {status: 200, reason: "OK", headers: [], body: ""}
        set ra_chain to run_chain(ra_app_value.middlewares, 0, ra_request_value, ra_base_response)
        if is_record(ra_chain.request) then
            set ra_request_value to ra_chain.request
        end
        if ra_chain.error is not nothing then
            set ra_error_result to run_error_chain(ra_app_value.error_middlewares, 0, ra_chain.error, ra_request_value, nothing)
            if ra_error_result.response is nothing then
                set ra_fallback_error to ra_chain.error
                if ra_error_result.error is not nothing then
                    set ra_fallback_error to ra_error_result.error
                end
                give back finalize(ra_app_value, ra_request_value, ExpressErrors.error_response(ra_fallback_error, ra_request_value))
            end
            give back finalize(ra_app_value, ra_request_value, ra_error_result.response)
        end
        if ra_chain.handled is yes then
            give back finalize(ra_app_value, ra_request_value, ra_chain.response)
        end
        set ra_match to match_route(ra_app_value, ra_request_value.method, ra_request_value.path)
        if ra_match.ok is no then
            if length(ra_match.allowed) > 0 then
                set ra_missing to ExpressErrors.http_error(405, "Method Not Allowed", "method_not_allowed", {allowed: ra_match.allowed})
                set ra_missing.headers to ExpressHttp.header_add([], "Allow", join(ra_match.allowed, ", "))
            else
                set ra_missing to ExpressErrors.http_error(404, "Not Found", "not_found", nothing)
            end
            set ra_error_result to run_error_chain(ra_app_value.error_middlewares, 0, ra_missing, ra_request_value, nothing)
            if ra_error_result.response is nothing then
                set ra_fallback_error to ra_missing
                if ra_error_result.error is not nothing then
                    set ra_fallback_error to ra_error_result.error
                end
                give back finalize(ra_app_value, ra_request_value, ExpressErrors.error_response(ra_fallback_error, ra_request_value))
            end
            give back finalize(ra_app_value, ra_request_value, ra_error_result.response)
        end
        set ra_called to call_route(ra_match.route, ra_request_value, ra_match.params)
        if ra_called.error is not nothing then
            set ra_error_result to run_error_chain(ra_app_value.error_middlewares, 0, ra_called.error, ra_request_value, nothing)
            if ra_error_result.response is nothing then
                set ra_fallback_error to ra_called.error
                if ra_error_result.error is not nothing then
                    set ra_fallback_error to ra_error_result.error
                end
                give back finalize(ra_app_value, ra_request_value, ExpressErrors.error_response(ra_fallback_error, ra_request_value))
            end
            give back finalize(ra_app_value, ra_request_value, ra_error_result.response)
        end
        give back finalize(ra_app_value, ra_request_value, ra_called.response)
    end

    to handle(ha_app, ha_request)
        give back run_app(ha_app, ha_request)
    end

    to handle_raw(hr_app, hr_raw)
        import ExpressHttp
        import ExpressErrors
        import ExpressBody
        set hr_parser to ExpressBody.new_body_parser("auto", {})
        if is_record(hr_app) then
            if hr_app.body_parser is not nothing then
                set hr_parser to hr_app.body_parser
            end
        end
        set hr_parsed to ExpressBody.parse_request(hr_raw, hr_parser)
        if hr_parsed.ok is no then
            if hr_parsed.need_more is yes then
                give back {ok: no, need_more: yes, consumed: 0, request: hr_parsed.request, response: nothing, output: "", error: nothing, message: hr_parsed.message}
            end
            set hr_error to hr_parsed.error
            if hr_error is nothing then
                set hr_status to 400
                if is_number(hr_parsed.status) then
                    set hr_status to hr_parsed.status
                end
                set hr_code to "bad_request"
                if is_text(hr_parsed.code) then
                    set hr_code to hr_parsed.code
                end
                set hr_error to ExpressErrors.http_error(hr_status, hr_parsed.message, hr_code, nothing)
            end
            set hr_response to ExpressErrors.error_response(hr_error, hr_parsed.request)
            set hr_response to finalize(hr_app, hr_parsed.request, hr_response)
            set hr_method to "GET"
            if is_record(hr_parsed.request) then
                if is_text(hr_parsed.request.method) then
                    set hr_method to hr_parsed.request.method
                end
            end
            give back {
                ok: no,
                need_more: no,
                consumed: 0,
                request: hr_parsed.request,
                response: hr_response,
                output: ExpressHttp.serialize_response(hr_response, hr_method),
                error: hr_error,
                message: hr_error.message
            }
        end
        set hr_response to run_app(hr_app, hr_parsed.request)
        set hr_method to "GET"
        if is_record(hr_parsed.request) then
            if is_text(hr_parsed.request.method) then
                set hr_method to hr_parsed.request.method
            end
        end
        set hr_error to nothing
        if is_record(hr_response) then
            if hr_response.error is not nothing then
                set hr_error to hr_response.error
            end
        end
        set hr_ok to yes
        if hr_error is not nothing then
            set hr_ok to no
        end
        set hr_message to ""
        if hr_error is not nothing then
            set hr_message to hr_error.message
        end
        give back {
            ok: hr_ok,
            need_more: no,
            consumed: hr_parsed.consumed,
            request: hr_parsed.request,
            response: hr_response,
            output: ExpressHttp.serialize_response(hr_response, hr_method),
            error: hr_error,
            message: hr_message
        }
    end

    to read_stdin_text()
        set rst_text to nothing
        try
            set rst_text to files.read("/dev/stdin")
        catch error of Error rst_problem
            set rst_text to nothing
        end
        give back rst_text
    end

    to serve_text(se_raw, se_app)
        import ExpressHttp
        set se_output to ""
        set se_count to 0
        set se_offset to 0
        set se_errors to []
        while se_offset < length(se_raw)
            set se_rest to ExpressHttp.slice_safe(se_raw, se_offset, length(se_raw) - se_offset)
            if trim(se_rest) is "" then
                set se_offset to length(se_raw)
            else
                set se_result to handle_raw(se_app, se_rest)
                if se_result.need_more is yes then
                    set se_errors to push(se_errors, se_result.message)
                    set se_offset to length(se_raw)
                else
                    set se_output to se_output + se_result.output
                    set se_count to se_count + 1
                    if se_result.ok is no then
                        set se_errors to push(se_errors, se_result.message)
                    end
                    if se_result.consumed <= 0 then
                        set se_offset to length(se_raw)
                    else
                        set se_offset to se_offset + se_result.consumed
                    end
                end
            end
        end
        give back {output: se_output, count: se_count, errors: se_errors}
    end

    to serve_lines(sl_lines, sl_app)
        set sl_input to ""
        if is_list(sl_lines) then
            for each sl_line in sl_lines
                set sl_text to to_text(sl_line)
                set sl_input to sl_input + sl_text
                if ends_with(sl_text, "\n") is no then
                    set sl_input to sl_input + "\n"
                end
            end
        end
        give back serve_text(sl_input, sl_app)
    end

    to handler_index(hi_request, hi_params)
        import ExpressHttp
        give back ExpressHttp.json_response(200, {service: EXPRESS_NAME, version: VERSION, ok: yes}, [])
    end

    to handler_health(hh_request, hh_params)
        import ExpressHttp
        give back ExpressHttp.json_response(200, {ok: yes, service: EXPRESS_NAME, version: VERSION}, [])
    end

    to handler_hello(he_request, he_params)
        import ExpressHttp
        set he_name to "world"
        set he_path to ExpressHttp.query_value(he_params, "name")
        if he_path is not nothing then
            set he_name to he_path
        end
        set he_query to ExpressHttp.query_value(he_request.query_params, "name")
        if he_query is not nothing then
            set he_name to he_query
        end
        give back ExpressHttp.json_response(200, {message: "Hello, " + he_name + "!"}, [])
    end

    to handler_echo(hec_request, hec_params)
        import ExpressHttp
        give back ExpressHttp.json_response(200, {
            ok: yes,
            body: hec_request.body,
            raw: hec_request.raw_body,
            mode: hec_request.body_mode
        }, [])
    end

    to handler_boom(hb_request, hb_params)
        import ExpressErrors
        give back {ok: no, error: ExpressErrors.http_error(418, "I am a teapot", "teapot", {path: hb_request.path})}
    end

    to demo_app(da_marker)
        set da_app to new_app({})
        set da_app to enable_body_parser(da_app, "auto", {limit: 65536})
        set da_app to enable_cors(da_app, {origin: "*", credentials: no})
        set da_app to get(da_app, "/", handler_index)
        set da_app to get(da_app, "/health", handler_health)
        set da_app to get(da_app, "/hello/:name", handler_hello)
        set da_app to post(da_app, "/echo", handler_echo)
        set da_app to get(da_app, "/boom", handler_boom)
        give back da_app
    end

    to usage(us_marker)
        set us_lines to [
            "rb-express - Express-style HTTP middleware framework for Redblue",
            "",
            "Usage:",
            "  rb run src/rb-express.rb --request FILE",
            "  rb run src/rb-express.rb --serve",
            "  rb run src/rb-express.rb --help",
            "",
            "Options:",
            "  --request FILE   replay one raw HTTP request through the demo app",
            "  --serve          read pipelined HTTP requests from standard input",
            "  --help           show this help",
            "",
            "The demo app exposes GET /, GET /health, GET /hello/:name,",
            "POST /echo and GET /boom. POST /echo parses JSON, URL-encoded,",
            "text and raw bodies with a streaming parser and echoes the result.",
            "CORS preflight and structured JSON error middleware are enabled."
        ]
        give back join(us_lines, "\n")
    end

    to read_file_text(rft_path)
        set rft_text to ""
        try
            set rft_text to files.read(rft_path)
        catch error of Error rft_problem
            give back {ok: no, text: "", message: rft_problem.message}
        end
        give back {ok: yes, text: rft_text, message: ""}
    end

    to run_command(rc_arguments)
        import ExpressHttp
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
        if rc_first is "--request" or rc_first is "request" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--request needs a file path."}
            end
            set rc_path to rc_arguments[1]
            if files.exists(rc_path) is no then
                give back {ok: no, output: "", message: "request file not found: " + rc_path}
            end
            set rc_read to read_file_text(rc_path)
            if rc_read.ok is no then
                give back {ok: no, output: "", message: "cannot read " + rc_path + ": " + rc_read.message}
            end
            set rc_result to handle_raw(demo_app(0), rc_read.text)
            if rc_result.need_more is yes then
                give back {ok: no, output: "", message: "incomplete request: " + rc_result.message}
            end
            give back {ok: yes, output: rc_result.output, message: rc_result.message}
        end
        if rc_first is "--serve" or rc_first is "serve" then
            set rc_app to demo_app(0)
            set rc_raw to read_stdin_text()
            set rc_served to nothing
            if rc_raw is not nothing then
                set rc_served to serve_text(rc_raw, rc_app)
            else
                set rc_lines to []
                set rc_running to yes
                while rc_running is yes
                    set rc_line to ""
                    try
                        set rc_line to input()
                    catch error
                        set rc_running to no
                    end
                    if rc_running is yes then
                        set rc_lines to push(rc_lines, rc_line)
                    end
                end
                set rc_served to serve_lines(rc_lines, rc_app)
            end
            if rc_served.output is not "" then
                console.log(rc_served.output)
            end
            give back {ok: yes, output: "", message: ""}
        end
        give back {ok: no, output: "", message: "unknown option: " + rc_first + ". Try --help."}
    end

    to main(mn_arguments)
        set mn_result to run_command(mn_arguments)
        if mn_result.output is not "" then
            say mn_result.output
        end
        if mn_result.ok is no then
            console.error("Error: " + mn_result.message)
        end
    end

    export all
end

RbExpress.main(sys.argv())
