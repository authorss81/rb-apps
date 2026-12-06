import ExpressHttp
import ExpressErrors
module ExpressCors
    constant DEFAULT_METHODS to "GET,HEAD,PUT,PATCH,POST,DELETE"
    constant DEFAULT_STATUS to 204

    to list_text(cl_value)
        if cl_value is nothing then
            give back nothing
        end
        if is_list(cl_value) then
            set cl_parts to []
            for each cl_entry in cl_value
                set cl_parts to push(cl_parts, to_text(cl_entry))
            end
            give back join(cl_parts, ",")
        end
        give back to_text(cl_value)
    end

    to normalize(cn_options)
        set cn_source to cn_options
        if not is_record(cn_source) then
            set cn_source to {}
        end
        set cn_origin to cn_source.origin
        if cn_origin is nothing then
            set cn_origin to "*"
        end
        set cn_methods to DEFAULT_METHODS
        if cn_source.methods is not nothing then
            set cn_methods to list_text(cn_source.methods)
        end
        set cn_allowed_headers to list_text(cn_source.allowed_headers)
        set cn_exposed_headers to list_text(cn_source.exposed_headers)
        set cn_credentials to no
        if cn_source.credentials is yes then
            set cn_credentials to yes
        end
        set cn_max_age to cn_source.max_age
        if not is_number(cn_max_age) then
            set cn_max_age to nothing
        end
        set cn_status to DEFAULT_STATUS
        if is_number(cn_source.options_success_status) then
            set cn_status to cn_source.options_success_status
        end
        set cn_enforce to no
        if cn_source.enforce is yes then
            set cn_enforce to yes
        end
        give back {
            origin: cn_origin,
            methods: cn_methods,
            allowed_headers: cn_allowed_headers,
            exposed_headers: cn_exposed_headers,
            credentials: cn_credentials,
            max_age: cn_max_age,
            options_success_status: cn_status,
            preflight_continue: cn_source.preflight_continue is yes,
            enforce: cn_enforce,
            normalized: yes
        }
    end

    to ensure_options(co_values)
        if is_record(co_values) then
            if co_values.normalized is yes then
                give back co_values
            end
        end
        give back normalize(co_values)
    end

    to new_cors(nc_options)
        give back normalize(nc_options)
    end

    to origin_value(ov_options, ov_origin)
        set ov_origin_text to ov_origin
        if not is_text(ov_origin_text) then
            set ov_origin_text to nothing
        end
        set ov_config to ov_options.origin
        if is_list(ov_config) then
            set ov_found to no
            for each ov_entry in ov_config
                if to_text(ov_entry) is "*" then
                    set ov_found to yes
                else if ov_origin_text is not nothing then
                    if to_text(ov_entry) is ov_origin_text then
                        set ov_found to yes
                    end
                end
            end
            if ov_found is no then
                give back {allowed: no, value: nothing}
            end
            if ov_options.credentials is yes then
                give back {allowed: yes, value: ov_origin_text}
            end
            if contains(ov_config, "*") then
                give back {allowed: yes, value: "*"}
            end
            give back {allowed: yes, value: ov_origin_text}
        end
        if is_text(ov_config) then
            if trim(ov_config) is "*" then
                if ov_options.credentials is yes and ov_origin_text is not nothing then
                    give back {allowed: yes, value: ov_origin_text}
                end
                give back {allowed: yes, value: "*"}
            end
            if ov_origin_text is not nothing and ov_origin_text is ov_config then
                give back {allowed: yes, value: ov_origin_text}
            end
            if ov_origin_text is nothing then
                give back {allowed: no, value: nothing}
            end
            give back {allowed: no, value: nothing}
        end
        if ov_config is yes then
            give back {allowed: yes, value: ov_origin_text}
        end
        if ov_config is no then
            give back {allowed: no, value: nothing}
        end
        set ov_result to nothing
        try
            set ov_result to ov_config(ov_origin_text)
        catch error
            give back {allowed: no, value: nothing}
        end
        if ov_result is yes then
            give back {allowed: yes, value: ov_origin_text}
        end
        if ov_result is no or ov_result is nothing then
            give back {allowed: no, value: nothing}
        end
        if is_text(ov_result) then
            give back {allowed: yes, value: ov_result}
        end
        give back {allowed: no, value: nothing}
    end

    to is_preflight(ip_request)
        import ExpressHttp
        if not is_record(ip_request) then
            give back no
        end
        if uppercase(to_text(ip_request.method)) is not "OPTIONS" then
            give back no
        end
        set ip_origin to ExpressHttp.header_get(ip_request.headers, "origin")
        if ip_origin is nothing or trim(to_text(ip_origin)) is "" then
            give back no
        end
        set ip_method to ExpressHttp.header_get(ip_request.headers, "access-control-request-method")
        if ip_method is nothing or trim(to_text(ip_method)) is "" then
            give back no
        end
        give back yes
    end

    to method_allowed(ma_options, ma_method)
        if ma_method is nothing then
            give back yes
        end
        set ma_method_text to to_text(ma_method)
        if trim(ma_method_text) is "" then
            give back yes
        end
        set ma_want to uppercase(trim(ma_method_text))
        set ma_parts to text.split(to_text(ma_options.methods), ",")
        for each ma_part in ma_parts
            if uppercase(trim(ma_part)) is ma_want then
                give back yes
            end
        end
        give back no
    end

    to headers_allowed(ha_options, ha_headers)
        if ha_headers is nothing then
            give back yes
        end
        set ha_headers_text to to_text(ha_headers)
        if trim(ha_headers_text) is "" then
            give back yes
        end
        if ha_options.allowed_headers is nothing then
            give back yes
        end
        if trim(to_text(ha_options.allowed_headers)) is "*" then
            give back yes
        end
        set ha_parts to text.split(to_text(ha_headers), ",")
        set ha_allowed_parts to text.split(to_text(ha_options.allowed_headers), ",")
        for each ha_part in ha_parts
            set ha_want to lowercase(trim(ha_part))
            set ha_found to no
            for each ha_allowed in ha_allowed_parts
                if lowercase(trim(ha_allowed)) is ha_want then
                    set ha_found to yes
                end
            end
            if ha_found is no then
                give back no
            end
        end
        give back yes
    end

    to actual_headers(ah_options, ah_request)
        import ExpressHttp
        set ah_origin to ExpressHttp.header_get(ah_request.headers, "origin")
        set ah_origin_result to origin_value(ah_options, ah_origin)
        set ah_headers to []
        set ah_origin_config to ah_options.origin
        set ah_vary to no
        if is_text(ah_origin_config) is no then
            set ah_vary to yes
        else if trim(to_text(ah_origin_config)) is not "*" then
            set ah_vary to yes
        end
        if ah_options.credentials is yes then
            set ah_vary to yes
        end
        if ah_vary is yes then
            set ah_headers to ExpressHttp.header_add(ah_headers, "Vary", "Origin")
        end
        if ah_origin_result.allowed is yes and ah_origin_result.value is not nothing then
            set ah_headers to ExpressHttp.header_add(ah_headers, "Access-Control-Allow-Origin", ah_origin_result.value)
            if ah_options.credentials is yes then
                set ah_headers to ExpressHttp.header_add(ah_headers, "Access-Control-Allow-Credentials", "true")
            end
            if ah_options.exposed_headers is not nothing then
                if trim(to_text(ah_options.exposed_headers)) is not "" then
                    set ah_headers to ExpressHttp.header_add(ah_headers, "Access-Control-Expose-Headers", to_text(ah_options.exposed_headers))
                end
            end
        end
        give back ah_headers
    end

    to preflight_headers(ph_options, ph_request)
        import ExpressHttp
        set ph_headers to actual_headers(ph_options, ph_request)
        set ph_headers to ExpressHttp.header_add(ph_headers, "Access-Control-Allow-Methods", to_text(ph_options.methods))
        set ph_request_headers to ExpressHttp.header_get(ph_request.headers, "access-control-request-headers")
        set ph_allowed_headers to ph_options.allowed_headers
        if ph_allowed_headers is nothing then
            set ph_allowed_headers to ph_request_headers
        end
        if ph_allowed_headers is not nothing then
            if trim(to_text(ph_allowed_headers)) is not "" then
                set ph_headers to ExpressHttp.header_add(ph_headers, "Access-Control-Allow-Headers", to_text(ph_allowed_headers))
            end
        end
        if ph_options.max_age is not nothing then
            set ph_headers to ExpressHttp.header_add(ph_headers, "Access-Control-Max-Age", to_text(ph_options.max_age))
        end
        if ph_request_headers is not nothing then
            set ph_headers to ExpressHttp.header_add(ph_headers, "Vary", "Access-Control-Request-Headers")
        end
        set ph_headers to ExpressHttp.header_add(ph_headers, "Vary", "Access-Control-Request-Method")
        give back ph_headers
    end

    to handle(ch_options, ch_request)
        import ExpressHttp
        import ExpressErrors
        set ch_value to ensure_options(ch_options)
        if not is_record(ch_request) then
            give back {ok: no, preflight: no, allowed: no, headers: [], response: nothing, error: ExpressErrors.http_error(500, "CORS middleware requires a request", "invalid_request", nothing)}
        end
        set ch_origin to ExpressHttp.header_get(ch_request.headers, "origin")
        set ch_origin_result to origin_value(ch_value, ch_origin)
        set ch_allowed to ch_origin_result.allowed
        set ch_preflight to is_preflight(ch_request)
        if ch_preflight is yes then
            set ch_requested_method to ExpressHttp.header_get(ch_request.headers, "access-control-request-method")
            set ch_requested_headers to ExpressHttp.header_get(ch_request.headers, "access-control-request-headers")
            if ch_value.enforce is yes then
                if ch_origin is not nothing and trim(to_text(ch_origin)) is not "" and ch_allowed is no then
                    set ch_error to ExpressErrors.http_error(403, "CORS origin is not allowed", "cors_origin_not_allowed", {origin: ch_origin})
                    give back {ok: no, preflight: yes, allowed: no, headers: [], response: nothing, error: ch_error}
                end
                if method_allowed(ch_value, ch_requested_method) is no then
                    set ch_error to ExpressErrors.http_error(403, "CORS method is not allowed", "cors_method_not_allowed", {method: ch_requested_method})
                    give back {ok: no, preflight: yes, allowed: no, headers: [], response: nothing, error: ch_error}
                end
                if headers_allowed(ch_value, ch_requested_headers) is no then
                    set ch_error to ExpressErrors.http_error(403, "CORS header is not allowed", "cors_header_not_allowed", {headers: ch_requested_headers})
                    give back {ok: no, preflight: yes, allowed: no, headers: [], response: nothing, error: ch_error}
                end
            end
            set ch_headers to preflight_headers(ch_value, ch_request)
            set ch_response to ExpressHttp.make_response(ch_value.options_success_status, ch_headers, "")
            set ch_response.headers to ExpressHttp.header_set(ch_response.headers, "Content-Length", "0")
            give back {ok: yes, preflight: yes, allowed: ch_allowed, headers: ch_headers, response: ch_response, error: nothing}
        end
        set ch_headers to actual_headers(ch_value, ch_request)
        if ch_allowed is no and ch_value.enforce is yes then
            if ch_origin is not nothing and trim(to_text(ch_origin)) is not "" then
                set ch_error to ExpressErrors.http_error(403, "CORS origin is not allowed", "cors_origin_not_allowed", {origin: ch_origin})
                give back {ok: no, preflight: no, allowed: no, headers: ch_headers, response: nothing, error: ch_error}
            end
        end
        give back {ok: yes, preflight: no, allowed: ch_allowed, headers: ch_headers, response: nothing, error: nothing}
    end

    to vary_add_token(va_tokens, va_token)
        set va_value to trim(to_text(va_token))
        if va_value is "" then
            give back va_tokens
        end
        for each va_existing in va_tokens
            if lowercase(va_existing) is lowercase(va_value) then
                give back va_tokens
            end
        end
        give back push(va_tokens, va_value)
    end

    to header_merge_cors(hm_headers, hm_extra)
        import ExpressHttp
        set hm_result to hm_headers
        if not is_list(hm_result) then
            set hm_result to []
        end
        set hm_tokens to []
        for each hm_value in ExpressHttp.header_get_all(hm_result, "vary")
            set hm_parts to text.split(to_text(hm_value), ",")
            for each hm_part in hm_parts
                set hm_tokens to vary_add_token(hm_tokens, hm_part)
            end
        end
        set hm_result to ExpressHttp.header_remove(hm_result, "vary")
        if is_list(hm_extra) then
            for each hm_header in hm_extra
                if is_record(hm_header) then
                    if is_text(hm_header.name) then
                        if lowercase(hm_header.name) is "vary" then
                            set hm_parts to text.split(to_text(hm_header.value), ",")
                            for each hm_part in hm_parts
                                set hm_tokens to vary_add_token(hm_tokens, hm_part)
                            end
                        else
                            set hm_result to ExpressHttp.header_set(hm_result, hm_header.name, hm_header.value)
                        end
                    end
                end
            end
        end
        if length(hm_tokens) > 0 then
            set hm_result to ExpressHttp.header_add(hm_result, "Vary", join(hm_tokens, ", "))
        end
        give back hm_result
    end

    to apply(ap_options, ap_request, ap_response)
        import ExpressHttp
        import ExpressErrors
        set ap_config to ensure_options(ap_options)
        set ap_result to handle(ap_config, ap_request)
        if ap_result.preflight is yes then
            if ap_config.preflight_continue is no and ap_result.response is not nothing then
                give back ap_result.response
            end
        end
        if ap_result.error is not nothing then
            give back ExpressErrors.error_response(ap_result.error, ap_request)
        end
        set ap_final to ap_response
        if not is_record(ap_final) then
            set ap_final to ExpressHttp.make_response(200, [], "")
        end
        if not is_list(ap_final.headers) then
            set ap_final.headers to []
        end
        set ap_final.headers to header_merge_cors(ap_final.headers, ap_result.headers)
        give back ap_final
    end

    to middleware(mw_options)
        set mw_config to normalize(mw_options)
        give back to(mw_req, mw_res, mw_next)
            set mw_result to handle(mw_config, mw_req)
            if mw_result.error is not nothing then
                give back {ok: no, error: mw_result.error, response: nothing, message: mw_result.error.message}
            end
            if mw_result.preflight is yes then
                if mw_config.preflight_continue is yes then
                    set mw_request to mw_req
                    if is_record(mw_request) then
                        set mw_request.cors_headers to mw_result.headers
                        set mw_request.cors_allowed to mw_result.allowed
                    end
                    give back mw_next({
                        ok: yes,
                        request: mw_request,
                        cors_headers: mw_result.headers,
                        cors_allowed: mw_result.allowed,
                        preflight: yes,
                        error: nothing
                    })
                end
                give back mw_result.response
            end
            set mw_request to mw_req
            if is_record(mw_request) then
                set mw_request.cors_headers to mw_result.headers
                set mw_request.cors_allowed to mw_result.allowed
            end
            give back mw_next({
                ok: yes,
                request: mw_request,
                cors_headers: mw_result.headers,
                cors_allowed: mw_result.allowed,
                error: nothing
            })
        end
    end

    to cors(cr_options)
        give back new_cors(cr_options)
    end

    export all
end
