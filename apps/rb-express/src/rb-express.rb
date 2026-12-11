import ExpressHttp
import ExpressErrors
import ExpressBody
import ExpressCors
import ExpressStore
import ExpressScheduler
module RbExpress
    constant VERSION to "0.3.0"
    constant EXPRESS_NAME to "rb-express"
    constant STATE_VERSION to 1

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
        import ExpressScheduler
        set na_scheduler_options to {}
        if is_record(na_settings.scheduler) then
            set na_scheduler_options to na_settings.scheduler
        end
        give back {
            routes: [],
            middlewares: [],
            error_middlewares: [],
            settings: na_settings,
            cors: na_cors,
            body_parser: na_body_parser,
            scheduler: ExpressScheduler.new_scheduler(na_scheduler_options),
            stats: {
                requests: 0,
                responses: 0,
                errors: 0,
                not_found: 0,
                method_not_allowed: 0,
                body_errors: 0,
                handled_errors: 0,
                rejected: 0
            },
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

    to bump_app_stat(bas_app, bas_name, bas_amount)
        if not is_record(bas_app) then
            give back bas_app
        end
        set bas_stats to bas_app.stats
        if not is_record(bas_stats) then
            set bas_stats to {
                requests: 0,
                responses: 0,
                errors: 0,
                not_found: 0,
                method_not_allowed: 0,
                body_errors: 0,
                handled_errors: 0,
                rejected: 0
            }
        end
        if bas_name is "requests" then
            set bas_stats.requests to bas_stats.requests + bas_amount
        else if bas_name is "responses" then
            set bas_stats.responses to bas_stats.responses + bas_amount
        else if bas_name is "errors" then
            set bas_stats.errors to bas_stats.errors + bas_amount
        else if bas_name is "not_found" then
            set bas_stats.not_found to bas_stats.not_found + bas_amount
        else if bas_name is "method_not_allowed" then
            set bas_stats.method_not_allowed to bas_stats.method_not_allowed + bas_amount
        else if bas_name is "body_errors" then
            set bas_stats.body_errors to bas_stats.body_errors + bas_amount
        else if bas_name is "handled_errors" then
            set bas_stats.handled_errors to bas_stats.handled_errors + bas_amount
        else if bas_name is "rejected" then
            set bas_stats.rejected to bas_stats.rejected + bas_amount
        end
        set bas_app.stats to bas_stats
        give back bas_app
    end

    to record_app_response(rar_app, rar_response)
        set rar_value to rar_app
        if not is_record(rar_value) then
            set rar_value to new_app(nothing)
        end
        set rar_status to 0
        if is_record(rar_response) then
            if is_number(rar_response.status) then
                set rar_status to rar_response.status
            end
        end
        set rar_value to bump_app_stat(rar_value, "requests", 1)
        if rar_status >= 500 then
            set rar_value to bump_app_stat(rar_value, "errors", 1)
        else if rar_status is 404 then
            set rar_value to bump_app_stat(rar_value, "not_found", 1)
        else if rar_status is 405 then
            set rar_value to bump_app_stat(rar_value, "method_not_allowed", 1)
        else if rar_status >= 400 then
            set rar_value to bump_app_stat(rar_value, "errors", 1)
        end
        set rar_value to bump_app_stat(rar_value, "responses", 1)
        give back rar_value
    end

    to ensure_request_id(erid_request)
        if not is_record(erid_request) then
            give back erid_request
        end
        set erid_headers to erid_request.headers
        if not is_list(erid_headers) then
            set erid_headers to []
        end
        set erid_method to "GET"
        if is_text(erid_request.method) then
            if trim(erid_request.method) is not "" then
                set erid_method to trim(erid_request.method)
            end
        end
        set erid_path to "/"
        if is_text(erid_request.path) then
            if trim(erid_request.path) is not "" then
                set erid_path to erid_request.path
            end
        end
        set erid_id to ExpressHttp.header_get(erid_headers, "x-request-id")
        set erid_valid to no
        if is_text(erid_id) then
            if trim(erid_id) is not "" then
                set erid_id to trim(erid_id)
                set erid_valid to yes
            end
        end
        if erid_valid is no then
            set erid_seed to erid_method + " " + erid_path + " " + to_text(length(erid_headers))
            set erid_digest to hash.sha256(erid_seed)
            set erid_id to "req-" + ExpressHttp.slice_safe(erid_digest, 0, 16)
            set erid_headers to ExpressHttp.header_set(erid_headers, "X-Request-Id", erid_id)
        end
        set erid_request.headers to erid_headers
        set erid_request.request_id to erid_id
        give back erid_request
    end

    to run_app_traced(rat_app, rat_request)
        import ExpressErrors
        set rat_app_value to rat_app
        if not is_record(rat_app_value) then
            set rat_app_value to new_app(nothing)
        end
        set rat_request_value to ensure_request_id(rat_request)
        set rat_app_value to bump_app_stat(rat_app_value, "requests", 1)
        set rat_response to run_app(rat_app_value, rat_request_value)
        set rat_status to 0
        if is_record(rat_response) then
            if is_number(rat_response.status) then
                set rat_status to rat_response.status
            end
        end
        if rat_status >= 500 then
            set rat_app_value to bump_app_stat(rat_app_value, "errors", 1)
        else if rat_status is 404 then
            set rat_app_value to bump_app_stat(rat_app_value, "not_found", 1)
        else if rat_status is 405 then
            set rat_app_value to bump_app_stat(rat_app_value, "method_not_allowed", 1)
        else if rat_status >= 400 then
            set rat_app_value to bump_app_stat(rat_app_value, "errors", 1)
        end
        set rat_app_value to bump_app_stat(rat_app_value, "responses", 1)
        give back {ok: yes, app: rat_app_value, request: rat_request_value, response: rat_response, message: ""}
    end

    to run_app_safe(ras_app, ras_request)
        import ExpressErrors
        set ras_app_value to ras_app
        if not is_record(ras_app_value) then
            set ras_app_value to new_app(nothing)
        end
        set ras_response to nothing
        try
            set ras_response to run_app(ras_app_value, ras_request)
        catch error of Error ras_problem
            set ras_response to ExpressErrors.error_response(ExpressErrors.internal_error(ras_problem.message), ras_request)
        end
        give back ras_response
    end

    to handle_raw_safe(hrss_app, hrss_raw)
        import ExpressHttp
        import ExpressErrors
        set hrss_result to nothing
        try
            set hrss_result to handle_raw(hrss_app, hrss_raw)
        catch error of Error hrss_problem
            set hrss_error to ExpressErrors.http_error(400, "Malformed request: " + hrss_problem.message, "bad_request", nothing)
            set hrss_response to ExpressErrors.error_response(hrss_error, {method: "GET", path: "/", headers: []})
            set hrss_result to {
                ok: no,
                need_more: no,
                consumed: 0,
                request: {method: "GET", path: "/", headers: []},
                response: hrss_response,
                output: ExpressHttp.serialize_response(hrss_response, "GET"),
                error: hrss_error,
                message: hrss_error.message
            }
        end
        give back hrss_result
    end

    to route_table(rtab_marker)
        set rtab_app_value to rtab_marker
        set rtab_out to []
        if not is_record(rtab_app_value) then
            give back rtab_out
        end
        if not is_list(rtab_app_value.routes) then
            give back rtab_out
        end
        for each rtab_route in rtab_app_value.routes
            if is_record(rtab_route) then
                set rtab_method to ""
                if is_text(rtab_route.method) then
                    set rtab_method to uppercase(rtab_route.method)
                end
                set rtab_pattern to ""
                if is_text(rtab_route.pattern) then
                    set rtab_pattern to rtab_route.pattern
                end
                set rtab_out to push(rtab_out, {method: rtab_method, pattern: rtab_pattern})
            end
        end
        give back rtab_out
    end

    to routes_text(rtxt_marker)
        set rtxt_lines to ["METHOD  PATTERN"]
        set rtxt_routes to route_table(rtxt_marker)
        for each rtxt_route in rtxt_routes
            set rtxt_lines to push(rtxt_lines, rtxt_route.method + "  " + rtxt_route.pattern)
        end
        give back join(rtxt_lines, "\n")
    end

    to app_state(ast_app)
        import ExpressScheduler
        set ast_app_value to ast_app
        set ast_stats to {}
        set ast_settings to {}
        set ast_routes to []
        set ast_scheduler to nothing
        if is_record(ast_app_value) then
            if is_record(ast_app_value.stats) then
                set ast_stats to ast_app_value.stats
            end
            if is_record(ast_app_value.settings) then
                set ast_settings to ast_app_value.settings
            end
            set ast_routes to route_table(ast_app_value)
            if is_record(ast_app_value.scheduler) then
                set ast_snapshot to ExpressScheduler.snapshot(ast_app_value.scheduler)
                if ast_snapshot.ok is yes then
                    set ast_scheduler to ast_snapshot.value
                end
            end
        end
        give back {
            format: "rb-express-app-state",
            version: STATE_VERSION,
            server_version: VERSION,
            settings: ast_settings,
            routes: ast_routes,
            scheduler: ast_scheduler,
            stats: ast_stats
        }
    end

    to app_state_stat(asst_state, asst_name)
        if not is_record(asst_state) then
            give back 0
        end
        set asst_stats to asst_state.stats
        if not is_record(asst_stats) then
            give back 0
        end
        set asst_value to 0
        if asst_name is "requests" then
            set asst_value to asst_stats.requests
        else if asst_name is "responses" then
            set asst_value to asst_stats.responses
        else if asst_name is "errors" then
            set asst_value to asst_stats.errors
        else if asst_name is "not_found" then
            set asst_value to asst_stats.not_found
        else if asst_name is "method_not_allowed" then
            set asst_value to asst_stats.method_not_allowed
        else if asst_name is "body_errors" then
            set asst_value to asst_stats.body_errors
        else if asst_name is "handled_errors" then
            set asst_value to asst_stats.handled_errors
        else if asst_name is "rejected" then
            set asst_value to asst_stats.rejected
        end
        if is_number(asst_value) then
            give back asst_value
        end
        give back 0
    end

    to set_app_state_stat(sass_state, sass_name, sass_value)
        if not is_record(sass_state) then
            give back sass_state
        end
        set sass_stats to sass_state.stats
        if not is_record(sass_stats) then
            set sass_stats to {requests: 0, responses: 0, errors: 0, not_found: 0, method_not_allowed: 0, body_errors: 0, handled_errors: 0, rejected: 0}
        end
        if sass_name is "requests" then
            set sass_stats.requests to sass_value
        else if sass_name is "responses" then
            set sass_stats.responses to sass_value
        else if sass_name is "errors" then
            set sass_stats.errors to sass_value
        else if sass_name is "not_found" then
            set sass_stats.not_found to sass_value
        else if sass_name is "method_not_allowed" then
            set sass_stats.method_not_allowed to sass_value
        else if sass_name is "body_errors" then
            set sass_stats.body_errors to sass_value
        else if sass_name is "handled_errors" then
            set sass_stats.handled_errors to sass_value
        else if sass_name is "rejected" then
            set sass_stats.rejected to sass_value
        end
        set sass_state.stats to sass_stats
        give back sass_state
    end

    to apply_app_state(apl_app, apl_state)
        import ExpressScheduler
        set apl_app_value to apl_app
        if not is_record(apl_app_value) then
            set apl_app_value to new_app(nothing)
        end
        set apl_warnings to []
        if not is_record(apl_state) then
            give back {ok: no, app: apl_app_value, warnings: ["state is not an object"], message: "state is not an object"}
        end
        if is_record(apl_state.stats) then
            set apl_base to apl_app_value.stats
            if not is_record(apl_base) then
                set apl_base to {requests: 0, responses: 0, errors: 0, not_found: 0, method_not_allowed: 0, body_errors: 0, handled_errors: 0, rejected: 0}
            end
            set apl_stats to apl_base
            for each apl_name in ["requests", "responses", "errors", "not_found", "method_not_allowed", "body_errors", "handled_errors", "rejected"]
                set apl_value to app_state_stat({stats: apl_state.stats}, apl_name)
                if apl_value >= 0 then
                    set apl_holder to set_app_state_stat({stats: apl_stats}, apl_name, floor(apl_value))
                    set apl_stats to apl_holder.stats
                end
            end
            set apl_app_value.stats to apl_stats
        end
        if is_record(apl_state.scheduler) then
            set apl_scheduler to ExpressScheduler.restore(apl_state.scheduler)
            if apl_scheduler.ok is yes then
                set apl_app_value.scheduler to apl_scheduler.scheduler
            else
                set apl_warnings to push(apl_warnings, apl_scheduler.message)
            end
        end
        if is_list(apl_state.routes) then
            set apl_current to route_table(apl_app_value)
            if length(apl_current) is not length(apl_state.routes) then
                set apl_warnings to push(apl_warnings, "saved route table differs from the in-memory route table")
            end
        end
        give back {ok: yes, app: apl_app_value, warnings: apl_warnings, message: ""}
    end

    to save_app_state(svap_app, svap_path)
        import ExpressStore
        set svap_state to app_state(svap_app)
        give back ExpressStore.save_snapshot(svap_path, svap_state)
    end

    to load_app_state(ldap_app, ldap_path)
        import ExpressStore
        set ldap_loaded to ExpressStore.load_snapshot(ldap_path)
        if ldap_loaded.ok is no then
            give back {ok: no, app: ldap_app, recovered: no, warnings: [], message: ldap_loaded.message}
        end
        set ldap_applied to apply_app_state(ldap_app, ldap_loaded.value)
        give back {
            ok: ldap_applied.ok,
            app: ldap_applied.app,
            recovered: ldap_loaded.recovered,
            warnings: ldap_applied.warnings,
            message: ldap_applied.message
        }
    end

    to app_state_reducer(asr_state, asr_event)
        set asr_out to asr_state
        if not is_record(asr_out) then
            give back asr_out
        end
        if not is_record(asr_event) then
            give back asr_out
        end
        set asr_kind to ""
        if is_text(asr_event.kind) then
            set asr_kind to lowercase(asr_event.kind)
        end
        if asr_kind is "request" then
            set asr_status to 0
            if is_number(asr_event.status) then
                set asr_status to asr_event.status
            end
            set asr_out to set_app_state_stat(asr_out, "requests", app_state_stat(asr_out, "requests") + 1)
            set asr_out to set_app_state_stat(asr_out, "responses", app_state_stat(asr_out, "responses") + 1)
            if asr_status >= 500 then
                set asr_out to set_app_state_stat(asr_out, "errors", app_state_stat(asr_out, "errors") + 1)
            else if asr_status is 404 then
                set asr_out to set_app_state_stat(asr_out, "not_found", app_state_stat(asr_out, "not_found") + 1)
            else if asr_status is 405 then
                set asr_out to set_app_state_stat(asr_out, "method_not_allowed", app_state_stat(asr_out, "method_not_allowed") + 1)
            end
        else if asr_kind is "stat" then
            set asr_name to ""
            if is_text(asr_event.name) then
                set asr_name to lowercase(trim(asr_event.name))
            end
            set asr_amount to 0
            if is_number(asr_event.amount) then
                set asr_amount to floor(asr_event.amount)
            end
            if asr_amount > 0 then
                set asr_out to set_app_state_stat(asr_out, asr_name, app_state_stat(asr_out, asr_name) + asr_amount)
            end
        else if asr_kind is "scheduler" then
            if is_record(asr_event.scheduler) then
                set asr_out.scheduler to asr_event.scheduler
            end
        end
        give back asr_out
    end

    to recover_app_state(rcv_app, rcv_snapshot, rcv_journal)
        import ExpressStore
        set rcv_state to app_state(rcv_app)
        set rcv_recovered to ExpressStore.recover_state(rcv_snapshot, rcv_journal, rcv_state, app_state_reducer)
        if rcv_recovered.ok is no then
            give back {
                ok: no,
                app: rcv_app,
                snapshot: no,
                journal: no,
                degraded: yes,
                applied: 0,
                skipped: 0,
                warnings: rcv_recovered.warnings,
                message: rcv_recovered.message
            }
        end
        set rcv_applied to apply_app_state(rcv_app, rcv_recovered.state)
        set rcv_warnings to rcv_recovered.warnings
        for each rcv_warning in rcv_applied.warnings
            set rcv_warnings to push(rcv_warnings, rcv_warning)
        end
        give back {
            ok: yes,
            app: rcv_applied.app,
            snapshot: rcv_recovered.snapshot,
            journal: rcv_recovered.journal,
            degraded: rcv_recovered.degraded,
            applied: rcv_recovered.applied,
            skipped: rcv_recovered.skipped,
            warnings: rcv_warnings,
            message: ""
        }
    end

    to request_event(rqev_request, rqev_response)
        set rqev_status to 0
        if is_record(rqev_response) then
            if is_number(rqev_response.status) then
                set rqev_status to rqev_response.status
            end
        end
        set rqev_method to "GET"
        set rqev_path to "/"
        set rqev_id to ""
        if is_record(rqev_request) then
            if is_text(rqev_request.method) then
                set rqev_method to rqev_request.method
            end
            if is_text(rqev_request.path) then
                set rqev_path to rqev_request.path
            end
            if is_text(rqev_request.request_id) then
                set rqev_id to rqev_request.request_id
            end
        end
        give back {kind: "request", method: rqev_method, path: rqev_path, status: rqev_status, request_id: rqev_id}
    end

    to journal_request(jrq_path, jrq_request, jrq_response)
        import ExpressStore
        give back ExpressStore.journal_append(jrq_path, request_event(jrq_request, jrq_response))
    end

    to parse_config_text(pct_text)
        set pct_clean to trim(pct_text)
        if pct_clean is "" then
            give back {ok: no, value: nothing, message: "configuration is empty"}
        end
        set pct_value to nothing
        try
            if starts_with(pct_clean, "{") or starts_with(pct_clean, "[") then
                set pct_value to json.parse(pct_clean)
            else
                set pct_value to toml.parse(pct_clean)
            end
        catch error of Error pct_problem
            give back {ok: no, value: nothing, message: "cannot parse configuration: " + pct_problem.message}
        end
        give back {ok: yes, value: pct_value, message: ""}
    end

    to check_config(chk_config)
        set chk_errors to []
        set chk_warnings to []
        if not is_record(chk_config) then
            give back {ok: no, errors: ["configuration must be an object"], warnings: [], config: chk_config, message: "configuration must be an object"}
        end
        if is_text(chk_config.body_parser_kind) then
            set chk_kind to lowercase(trim(chk_config.body_parser_kind))
            if not contains(["auto", "json", "urlencoded", "text", "raw"], chk_kind) then
                set chk_errors to push(chk_errors, "unknown body_parser_kind: " + chk_config.body_parser_kind)
            end
        end
        if chk_config.body_parser_options is not nothing then
            if not is_record(chk_config.body_parser_options) then
                set chk_errors to push(chk_errors, "body_parser_options must be an object")
            end
        end
        if chk_config.cors is not nothing then
            if not is_record(chk_config.cors) then
                set chk_errors to push(chk_errors, "cors must be an object")
            end
        end
        if chk_config.scheduler is not nothing then
            if not is_record(chk_config.scheduler) then
                set chk_errors to push(chk_errors, "scheduler must be an object")
            end
        end
        if is_record(chk_config.scheduler) then
            if is_number(chk_config.scheduler.max_inflight) then
                if chk_config.scheduler.max_inflight < 1 then
                    set chk_warnings to push(chk_warnings, "scheduler.max_inflight is below 1 and will use the default")
                end
            end
            if is_number(chk_config.scheduler.queue_limit) then
                if chk_config.scheduler.queue_limit < 0 then
                    set chk_warnings to push(chk_warnings, "scheduler.queue_limit is negative and will use zero")
                end
            end
        end
        if is_record(chk_config.body_parser_options) then
            if is_number(chk_config.body_parser_options.limit) then
                if chk_config.body_parser_options.limit <= 0 then
                    set chk_errors to push(chk_errors, "body_parser_options.limit must be positive")
                end
            end
        end
        set chk_ok to length(chk_errors) is 0
        set chk_message to ""
        if chk_ok is no then
            set chk_message to chk_errors[0]
        end
        give back {ok: chk_ok, errors: chk_errors, warnings: chk_warnings, config: chk_config, message: chk_message}
    end

    to app_from_config(afc_config)
        set afc_checked to check_config(afc_config)
        if afc_checked.ok is no then
            give back {ok: no, app: nothing, warnings: afc_checked.warnings, message: afc_checked.message}
        end
        set afc_app to new_app(afc_config)
        if is_text(afc_config.body_parser_kind) then
            set afc_app to enable_body_parser(afc_app, afc_config.body_parser_kind, afc_config.body_parser_options)
        end
        if is_record(afc_config.cors) then
            set afc_app to enable_cors(afc_app, afc_config.cors)
        end
        give back {ok: yes, app: afc_app, warnings: afc_checked.warnings, message: ""}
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

    to serve_text_persist(stp_raw, stp_app, stp_journal, stp_save)
        import ExpressHttp
        set stp_app_value to stp_app
        if not is_record(stp_app_value) then
            set stp_app_value to new_app(nothing)
        end
        set stp_output to ""
        set stp_count to 0
        set stp_offset to 0
        set stp_errors to []
        set stp_journaled to 0
        while stp_offset < length(stp_raw)
            set stp_rest to ExpressHttp.slice_safe(stp_raw, stp_offset, length(stp_raw) - stp_offset)
            if trim(stp_rest) is "" then
                set stp_offset to length(stp_raw)
            else
                set stp_result to handle_raw_safe(stp_app_value, stp_rest)
                if stp_result.need_more is yes then
                    set stp_errors to push(stp_errors, stp_result.message)
                    set stp_offset to length(stp_raw)
                else
                    set stp_output to stp_output + stp_result.output
                    set stp_count to stp_count + 1
                    set stp_app_value to record_app_response(stp_app_value, stp_result.response)
                    if is_text(stp_journal) then
                        if trim(stp_journal) is not "" then
                            if is_record(stp_result.request) and is_record(stp_result.response) then
                                set stp_journal_result to journal_request(stp_journal, stp_result.request, stp_result.response)
                                if stp_journal_result.ok is yes then
                                    set stp_journaled to stp_journaled + 1
                                else
                                    set stp_errors to push(stp_errors, stp_journal_result.message)
                                end
                            end
                        end
                    end
                    if stp_result.consumed <= 0 then
                        set stp_offset to length(stp_raw)
                    else
                        set stp_offset to stp_offset + stp_result.consumed
                    end
                end
            end
        end
        set stp_saved to nothing
        if is_text(stp_save) then
            if trim(stp_save) is not "" then
                set stp_saved to save_app_state(stp_app_value, stp_save)
                if stp_saved.ok is no then
                    set stp_errors to push(stp_errors, stp_saved.message)
                end
            end
        end
        give back {
            output: stp_output,
            count: stp_count,
            errors: stp_errors,
            journaled: stp_journaled,
            saved: stp_saved,
            app: stp_app_value,
            message: ""
        }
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
            "  rb run src/rb-express.rbl --request FILE",
            "  rb run src/rb-express.rbl --request -",
            "  rb run src/rb-express.rbl --serve [--journal FILE] [--save-state FILE]",
            "  rb run src/rb-express.rbl --append-journal FILE --event JSON",
            "  rb run src/rb-express.rbl --replay-journal FILE",
            "  rb run src/rb-express.rbl --check-config FILE",
            "  rb run src/rb-express.rbl --recover --state FILE --journal FILE",
            "  rb run src/rb-express.rbl --help",
            "",
            "Options:",
            "  --request FILE   replay one raw HTTP request through the demo app",
            "  --journal FILE   append a checksummed request record during replay",
            "  --save-state FILE save the demo application state after replay",
            "  --serve          read pipelined HTTP requests from standard input",
            "  --append-journal FILE append one or more --event JSON records",
            "  --event JSON     a JSON journal event object for --append-journal",
            "  --event-file FILE read a JSON event object or list for --append-journal",
            "  --replay-journal FILE replay a journal and report applied and skipped records",
            "  --routes         print the demo application route table",
            "  --check-config FILE validate a JSON or TOML application configuration",
            "  --verify-state FILE validate a checksummed state snapshot",
            "  --repair-state FILE promote a valid backup over a corrupt snapshot",
            "  --verify-journal FILE validate journal records and byte offsets",
            "  --repair-journal FILE drop a corrupt or truncated journal tail",
            "  --compact-journal FILE replace a journal with a replayable checkpoint",
            "  --load-state FILE restore application statistics and scheduler state",
            "  --save-state FILE save application statistics and scheduler state",
            "  --recover        combine a snapshot and journal into recovered state",
            "  --scheduler      print a deterministic scheduler status object",
            "  --max-inflight N set the scheduler admission limit",
            "  --queue-limit N  set the scheduler waiting queue limit",
            "  --version        print the framework name and version",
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

    to command_text(cmdt_arguments, cmdt_index, cmdt_option)
        if cmdt_index + 1 >= length(cmdt_arguments) then
            give back {ok: no, value: "", message: cmdt_option + " needs a value"}
        end
        set cmdt_value to cmdt_arguments[cmdt_index + 1]
        if not is_text(cmdt_value) then
            give back {ok: no, value: "", message: cmdt_option + " needs a text value"}
        end
        give back {ok: yes, value: cmdt_value, message: ""}
    end

    to command_number(cmdn_arguments, cmdn_index, cmdn_option)
        set cmdn_text to command_text(cmdn_arguments, cmdn_index, cmdn_option)
        if cmdn_text.ok is no then
            give back {ok: no, value: 0, message: cmdn_text.message}
        end
        set cmdn_number to 0
        try
            set cmdn_number to to_number(cmdn_text.value)
        catch error of Error cmdn_problem
            give back {ok: no, value: 0, message: cmdn_option + " needs a number"}
        end
        if not is_number(cmdn_number) then
            give back {ok: no, value: 0, message: cmdn_option + " needs a number"}
        end
        give back {ok: yes, value: cmdn_number, message: ""}
    end

    to run_command(rc_arguments)
        import ExpressHttp
        import ExpressStore
        import ExpressScheduler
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
        if rc_first is "version" or rc_first is "--version" or rc_first is "-v" then
            give back {ok: yes, output: EXPRESS_NAME + " " + VERSION, message: ""}
        end
        if rc_first is "--routes" or rc_first is "routes" then
            give back {ok: yes, output: routes_text(demo_app(0)), message: ""}
        end
        if rc_first is "--check-config" or rc_first is "check-config" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--check-config needs a file path"}
            end
            set rc_config_path to rc_arguments[1]
            if files.exists(rc_config_path) is no then
                give back {ok: no, output: "", message: "config file not found: " + rc_config_path}
            end
            set rc_config_read to read_file_text(rc_config_path)
            if rc_config_read.ok is no then
                give back {ok: no, output: "", message: "cannot read " + rc_config_path + ": " + rc_config_read.message}
            end
            set rc_config_parsed to parse_config_text(rc_config_read.text)
            if rc_config_parsed.ok is no then
                give back {ok: no, output: "", message: rc_config_parsed.message}
            end
            set rc_checked to check_config(rc_config_parsed.value)
            give back {ok: rc_checked.ok, output: json.stringify(rc_checked), message: rc_checked.message}
        end
        if rc_first is "--verify-state" or rc_first is "verify-state" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--verify-state needs a file path"}
            end
            set rc_state_check to ExpressStore.snapshot_verify(rc_arguments[1])
            give back {ok: rc_state_check.ok, output: json.stringify(rc_state_check), message: rc_state_check.message}
        end
        if rc_first is "--repair-state" or rc_first is "repair-state" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--repair-state needs a file path"}
            end
            set rc_state_repair to ExpressStore.repair_snapshot(rc_arguments[1])
            give back {ok: rc_state_repair.ok, output: json.stringify(rc_state_repair), message: rc_state_repair.message}
        end
        if rc_first is "--verify-journal" or rc_first is "verify-journal" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--verify-journal needs a file path"}
            end
            set rc_journal_check to ExpressStore.journal_verify(rc_arguments[1])
            give back {ok: rc_journal_check.ok, output: json.stringify(rc_journal_check), message: rc_journal_check.message}
        end
        if rc_first is "--repair-journal" or rc_first is "repair-journal" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--repair-journal needs a file path"}
            end
            set rc_journal_repair to ExpressStore.journal_repair(rc_arguments[1])
            give back {ok: rc_journal_repair.ok, output: json.stringify(rc_journal_repair), message: rc_journal_repair.message}
        end
        if rc_first is "--compact-journal" or rc_first is "compact-journal" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--compact-journal needs a file path"}
            end
            set rc_compact_path to rc_arguments[1]
            set rc_compact_value to {}
            if length(rc_arguments) >= 3 then
                set rc_compact_state to load_app_state(demo_app(0), rc_arguments[2])
                if rc_compact_state.ok is no then
                    give back {ok: no, output: "", message: rc_compact_state.message}
                end
                set rc_compact_value to app_state(rc_compact_state.app)
            end
            set rc_compacted to ExpressStore.journal_compact(rc_compact_path, rc_compact_value)
            give back {ok: rc_compacted.ok, output: json.stringify(rc_compacted), message: rc_compacted.message}
        end
        if rc_first is "--scheduler" or rc_first is "scheduler" then
            set rc_schedule_options to {}
            set rc_i to 1
            while rc_i < length(rc_arguments)
                set rc_option to rc_arguments[rc_i]
                if rc_option is "--max-inflight" then
                    set rc_number to command_number(rc_arguments, rc_i, rc_option)
                    if rc_number.ok is no then
                        give back {ok: no, output: "", message: rc_number.message}
                    end
                    set rc_schedule_options.max_inflight to rc_number.value
                    set rc_i to rc_i + 2
                else if rc_option is "--queue-limit" then
                    set rc_number to command_number(rc_arguments, rc_i, rc_option)
                    if rc_number.ok is no then
                        give back {ok: no, output: "", message: rc_number.message}
                    end
                    set rc_schedule_options.queue_limit to rc_number.value
                    set rc_i to rc_i + 2
                else
                    give back {ok: no, output: "", message: "unknown scheduler option: " + rc_option}
                end
            end
            set rc_scheduler to ExpressScheduler.new_scheduler(rc_schedule_options)
            give back {ok: yes, output: json.stringify(ExpressScheduler.status(rc_scheduler)), message: ""}
        end
        if rc_first is "--recover" or rc_first is "recover" then
            set rc_recover_snapshot to nothing
            set rc_recover_journal to nothing
            set rc_i to 1
            while rc_i < length(rc_arguments)
                set rc_option to rc_arguments[rc_i]
                if rc_option is "--state" or rc_option is "--snapshot" then
                    set rc_text to command_text(rc_arguments, rc_i, rc_option)
                    if rc_text.ok is no then
                        give back {ok: no, output: "", message: rc_text.message}
                    end
                    set rc_recover_snapshot to rc_text.value
                    set rc_i to rc_i + 2
                else if rc_option is "--journal" then
                    set rc_text to command_text(rc_arguments, rc_i, rc_option)
                    if rc_text.ok is no then
                        give back {ok: no, output: "", message: rc_text.message}
                    end
                    set rc_recover_journal to rc_text.value
                    set rc_i to rc_i + 2
                else
                    give back {ok: no, output: "", message: "unknown recovery option: " + rc_option}
                end
            end
            set rc_recovered to recover_app_state(demo_app(0), rc_recover_snapshot, rc_recover_journal)
            set rc_summary to {
                ok: rc_recovered.ok,
                snapshot: rc_recovered.snapshot,
                journal: rc_recovered.journal,
                degraded: rc_recovered.degraded,
                applied: rc_recovered.applied,
                skipped: rc_recovered.skipped,
                warnings: rc_recovered.warnings,
                stats: rc_recovered.app.stats,
                message: rc_recovered.message
            }
            give back {ok: rc_recovered.ok, output: json.stringify(rc_summary), message: rc_recovered.message}
        end
        if rc_first is "--load-state" or rc_first is "load-state" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--load-state needs a file path"}
            end
            set rc_loaded to load_app_state(demo_app(0), rc_arguments[1])
            if rc_loaded.ok is no then
                give back {ok: no, output: "", message: rc_loaded.message}
            end
            give back {
                ok: yes,
                output: json.stringify({
                    recovered: rc_loaded.recovered,
                    routes: length(rc_loaded.app.routes),
                    stats: rc_loaded.app.stats,
                    warnings: rc_loaded.warnings
                }),
                message: ""
            }
        end
        if rc_first is "--save-state" or rc_first is "save-state" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--save-state needs a file path"}
            end
            set rc_saved to save_app_state(demo_app(0), rc_arguments[1])
            give back {ok: rc_saved.ok, output: json.stringify(rc_saved), message: rc_saved.message}
        end
        if rc_first is "--append-journal" or rc_first is "append-journal" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--append-journal needs a file path"}
            end
            set rc_append_path to rc_arguments[1]
            set rc_append_events to []
            set rc_i to 2
            while rc_i < length(rc_arguments)
                set rc_option to rc_arguments[rc_i]
                if rc_option is "--event" then
                    set rc_text_result to command_text(rc_arguments, rc_i, rc_option)
                    if rc_text_result.ok is no then
                        give back {ok: no, output: "", message: rc_text_result.message}
                    end
                    set rc_event_value to nothing
                    try
                        set rc_event_value to json.parse(rc_text_result.value)
                    catch error of Error rc_event_problem
                        give back {ok: no, output: "", message: "cannot parse event: " + rc_event_problem.message}
                    end
                    if not is_record(rc_event_value) then
                        give back {ok: no, output: "", message: "journal event must be a JSON object"}
                    end
                    set rc_append_events to push(rc_append_events, rc_event_value)
                    set rc_i to rc_i + 2
                else if rc_option is "--event-file" then
                    set rc_text_result to command_text(rc_arguments, rc_i, rc_option)
                    if rc_text_result.ok is no then
                        give back {ok: no, output: "", message: rc_text_result.message}
                    end
                    if files.exists(rc_text_result.value) is no then
                        give back {ok: no, output: "", message: "event file not found: " + rc_text_result.value}
                    end
                    set rc_event_read to read_file_text(rc_text_result.value)
                    if rc_event_read.ok is no then
                        give back {ok: no, output: "", message: "cannot read " + rc_text_result.value + ": " + rc_event_read.message}
                    end
                    set rc_event_value to nothing
                    try
                        set rc_event_value to json.parse(rc_event_read.text)
                    catch error of Error rc_event_file_problem
                        give back {ok: no, output: "", message: "cannot parse event file: " + rc_event_file_problem.message}
                    end
                    if is_list(rc_event_value) then
                        for each rc_event_item in rc_event_value
                            if not is_record(rc_event_item) then
                                give back {ok: no, output: "", message: "journal events must be JSON objects"}
                            end
                            set rc_append_events to push(rc_append_events, rc_event_item)
                        end
                    else if is_record(rc_event_value) then
                        set rc_append_events to push(rc_append_events, rc_event_value)
                    else
                        give back {ok: no, output: "", message: "event file must contain a JSON object or list"}
                    end
                    set rc_i to rc_i + 2
                else
                    give back {ok: no, output: "", message: "unknown append option: " + rc_option}
                end
            end
            if length(rc_append_events) is 0 then
                give back {ok: no, output: "", message: "--append-journal needs at least one --event or --event-file"}
            end
            set rc_append_result to nothing
            if length(rc_append_events) is 1 then
                set rc_append_result to ExpressStore.journal_append(rc_append_path, rc_append_events[0])
            else
                set rc_append_result to ExpressStore.journal_append_batch(rc_append_path, rc_append_events)
            end
            give back {ok: rc_append_result.ok, output: json.stringify(rc_append_result), message: rc_append_result.message}
        end
        if rc_first is "--replay-journal" or rc_first is "replay-journal" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--replay-journal needs a file path"}
            end
            set rc_replay_path to rc_arguments[1]
            set rc_replay to ExpressStore.journal_replay_resilient(rc_replay_path)
            if rc_replay.ok is no then
                give back {ok: no, output: json.stringify(rc_replay), message: rc_replay.message}
            end
            set rc_replay_summary to {
                ok: yes,
                path: rc_replay_path,
                applied: rc_replay.applied,
                skipped: rc_replay.skipped,
                recovered: rc_replay.recovered,
                clean: rc_replay.clean,
                events: rc_replay.events,
                errors: rc_replay.errors,
                message: ""
            }
            give back {ok: yes, output: json.stringify(rc_replay_summary), message: ""}
        end
        if rc_first is "--request" or rc_first is "request" then
            if length(rc_arguments) < 2 then
                give back {ok: no, output: "", message: "--request needs a file path."}
            end
            set rc_path to rc_arguments[1]
            set rc_text to ""
            if rc_path is "-" then
                set rc_stdin to read_stdin_text()
                if rc_stdin is nothing then
                    give back {ok: no, output: "", message: "cannot read a request from standard input"}
                end
                set rc_text to rc_stdin
            else
                if files.exists(rc_path) is no then
                    give back {ok: no, output: "", message: "request file not found: " + rc_path}
                end
                set rc_read to read_file_text(rc_path)
                if rc_read.ok is no then
                    give back {ok: no, output: "", message: "cannot read " + rc_path + ": " + rc_read.message}
                end
                set rc_text to rc_read.text
            end
            set rc_app to demo_app(0)
            set rc_result to handle_raw_safe(rc_app, rc_text)
            if rc_result.need_more is yes then
                give back {ok: no, output: "", message: "incomplete request: " + rc_result.message}
            end
            set rc_journal_path to nothing
            set rc_save_path to nothing
            set rc_i to 2
            while rc_i < length(rc_arguments)
                set rc_option to rc_arguments[rc_i]
                if rc_option is "--journal" then
                    set rc_text_result to command_text(rc_arguments, rc_i, rc_option)
                    if rc_text_result.ok is no then
                        give back {ok: no, output: "", message: rc_text_result.message}
                    end
                    set rc_journal_path to rc_text_result.value
                    set rc_i to rc_i + 2
                else if rc_option is "--save-state" then
                    set rc_text_result to command_text(rc_arguments, rc_i, rc_option)
                    if rc_text_result.ok is no then
                        give back {ok: no, output: "", message: rc_text_result.message}
                    end
                    set rc_save_path to rc_text_result.value
                    set rc_i to rc_i + 2
                else if rc_option is "--help" then
                    give back {ok: yes, output: usage(0), message: ""}
                else
                    give back {ok: no, output: "", message: "unknown request option: " + rc_option}
                end
            end
            set rc_traced to run_app_traced(rc_app, rc_result.request)
            set rc_app to rc_traced.app
            if rc_journal_path is not nothing then
                set rc_journal_result to journal_request(rc_journal_path, rc_result.request, rc_result.response)
                if rc_journal_result.ok is no then
                    give back {ok: no, output: "", message: rc_journal_result.message}
                end
            end
            if rc_save_path is not nothing then
                set rc_after_save to save_app_state(rc_app, rc_save_path)
                if rc_after_save.ok is no then
                    give back {ok: no, output: "", message: rc_after_save.message}
                end
            end
            give back {ok: yes, output: rc_result.output, message: rc_result.message}
        end
        if rc_first is "--serve" or rc_first is "serve" then
            set rc_serve_journal to nothing
            set rc_serve_save to nothing
            set rc_i to 1
            while rc_i < length(rc_arguments)
                set rc_option to rc_arguments[rc_i]
                if rc_option is "--journal" then
                    set rc_text_result to command_text(rc_arguments, rc_i, rc_option)
                    if rc_text_result.ok is no then
                        give back {ok: no, output: "", message: rc_text_result.message}
                    end
                    set rc_serve_journal to rc_text_result.value
                    set rc_i to rc_i + 2
                else if rc_option is "--save-state" then
                    set rc_text_result to command_text(rc_arguments, rc_i, rc_option)
                    if rc_text_result.ok is no then
                        give back {ok: no, output: "", message: rc_text_result.message}
                    end
                    set rc_serve_save to rc_text_result.value
                    set rc_i to rc_i + 2
                else if rc_option is "--help" then
                    give back {ok: yes, output: usage(0), message: ""}
                else
                    give back {ok: no, output: "", message: "unknown serve option: " + rc_option}
                end
            end
            set rc_serve_durable to no
            if rc_serve_journal is not nothing or rc_serve_save is not nothing then
                set rc_serve_durable to yes
            end
            set rc_app to demo_app(0)
            set rc_raw to read_stdin_text()
            set rc_served to nothing
            if rc_raw is not nothing then
                if rc_serve_durable is yes then
                    set rc_served to serve_text_persist(rc_raw, rc_app, rc_serve_journal, rc_serve_save)
                else
                    set rc_served to serve_text(rc_raw, rc_app)
                end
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
                if rc_serve_durable is yes then
                    set rc_input to ""
                    for each rc_line in rc_lines
                        set rc_line_text to to_text(rc_line)
                        set rc_input to rc_input + rc_line_text
                        if ends_with(rc_line_text, "\n") is no then
                            set rc_input to rc_input + "\n"
                        end
                    end
                    set rc_served to serve_text_persist(rc_input, rc_app, rc_serve_journal, rc_serve_save)
                else
                    set rc_served to serve_lines(rc_lines, rc_app)
                end
            end
            if rc_served.output is not "" then
                console.log(rc_served.output)
            end
            set rc_serve_message to ""
            if is_record(rc_served) then
                if is_list(rc_served.errors) then
                    if length(rc_served.errors) > 0 then
                        set rc_serve_message to rc_served.errors[0]
                    end
                end
            end
            give back {ok: yes, output: "", message: rc_serve_message}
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
