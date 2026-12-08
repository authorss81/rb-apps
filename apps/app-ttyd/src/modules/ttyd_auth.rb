// TtydAuth implements token or cookie authentication, origin policy and client
// identity selection for app-ttyd.  Tokens are compared through SHA-256
// fingerprints with a length-independent comparison.
module TtydAuth
    to token_fingerprint(atf_token)
        if not is_text(atf_token) then
            give back ""
        end
        give back hash.sha256(atf_token)
    end

    to hash_exists(hea_entries, hea_hash)
        for each hea_entry in hea_entries
            if hea_entry.hash is hea_hash then
                give back yes
            end
        end
        give back no
    end

    to normalize_tokens(ant_tokens)
        set ant_out to []
        if is_list(ant_tokens) then
            for each ant_item in ant_tokens
                if is_text(ant_item) then
                    if trim(ant_item) is not "" then
                        set ant_hash to token_fingerprint(trim(ant_item))
                        if hash_exists(ant_out, ant_hash) is no then
                            set ant_out to push(ant_out, {value: trim(ant_item), hash: ant_hash, client: ""})
                        end
                    end
                end
            end
        else if is_record(ant_tokens) then
            for each ant_key in keys(ant_tokens)
                if is_text(ant_key) then
                    if trim(ant_key) is not "" then
                        set ant_client to collections.field(ant_tokens, ant_key)
                        set ant_client_text to ""
                        if is_text(ant_client) then
                            set ant_client_text to ant_client
                        end
                        set ant_hash to token_fingerprint(ant_key)
                        if hash_exists(ant_out, ant_hash) is no then
                            set ant_out to push(ant_out, {value: ant_key, hash: ant_hash, client: ant_client_text})
                        end
                    end
                end
            end
        end
        give back ant_out
    end

    to constant_time_equal(ace_a, ace_b)
        import TtydText
        set ace_left to to_text(ace_a)
        set ace_right to to_text(ace_b)
        set ace_diff to 0
        if length(ace_left) is not length(ace_right) then
            set ace_diff to 1
        end
        set ace_max to length(ace_left)
        if length(ace_right) > ace_max then
            set ace_max to length(ace_right)
        end
        set ace_i to 0
        while ace_i < ace_max
            set ace_lc to 0
            set ace_rc to 0
            if ace_i < length(ace_left) then
                set ace_lc to bytes_from_text(TtydText.char_at(ace_left, ace_i))[0]
            end
            if ace_i < length(ace_right) then
                set ace_rc to bytes_from_text(TtydText.char_at(ace_right, ace_i))[0]
            end
            if ace_lc is not ace_rc then
                set ace_diff to 1
            end
            set ace_i to ace_i + 1
        end
        if ace_diff is 0 then
            give back yes
        end
        give back no
    end

    to extract_token(aet_request, aet_options)
        import TtydText
        if not is_record(aet_request) then
            give back {value: nothing, source: ""}
        end
        set aet_auth to TtydText.header_get(aet_request.headers, "authorization")
        if is_text(aet_auth) then
            set aet_trimmed to trim(aet_auth)
            if starts_with(lowercase(aet_trimmed), "bearer ") then
                set aet_value to trim(TtydText.slice_safe(aet_trimmed, 7, length(aet_trimmed) - 7))
                if aet_value is not "" then
                    give back {value: aet_value, source: "bearer"}
                end
            end
        end
        set aet_header_name to "x-ttyd-token"
        if is_record(aet_options) and is_text(aet_options.token_header) then
            set aet_header_name to aet_options.token_header
        end
        set aet_header_value to TtydText.header_get(aet_request.headers, aet_header_name)
        if is_text(aet_header_value) then
            if trim(aet_header_value) is not "" then
                give back {value: trim(aet_header_value), source: "header"}
            end
        end
        if is_record(aet_options) then
            set aet_cookie_name to "ttyd_token"
            if is_text(aet_options.cookie_name) then
                set aet_cookie_name to aet_options.cookie_name
            end
            set aet_cookie to TtydText.cookie_get(aet_request.headers, aet_cookie_name)
            if is_text(aet_cookie) then
                if trim(aet_cookie) is not "" then
                    give back {value: trim(aet_cookie), source: "cookie"}
                end
            end
            if aet_options.allow_query_token is yes then
                set aet_query to TtydText.query_get(aet_request.query, "token")
                if is_text(aet_query) then
                    if trim(aet_query) is not "" then
                        give back {value: trim(aet_query), source: "query"}
                    end
                end
            end
        end
        give back {value: nothing, source: ""}
    end

    to authenticate(aau_request, aau_options)
        import TtydText
        set aau_entries to []
        if is_record(aau_options) then
            if is_list(aau_options.token_entries) then
                set aau_entries to aau_options.token_entries
            else
                set aau_entries to normalize_tokens(aau_options.tokens)
            end
        end
        set aau_anonymous to no
        if is_record(aau_options) and aau_options.allow_anonymous is yes then
            set aau_anonymous to yes
        end
        if length(aau_entries) is 0 and aau_anonymous is yes then
            give back {ok: yes, status: 101, token: "", token_hash: "", client: "", source: "anonymous", message: ""}
        end
        set aau_extracted to extract_token(aau_request, aau_options)
        if aau_extracted.value is nothing then
            give back {ok: no, status: 401, token: "", token_hash: "", client: "", source: "", message: "missing authentication token"}
        end
        set aau_hash to token_fingerprint(aau_extracted.value)
        set aau_match to nothing
        for each aau_entry in aau_entries
            if constant_time_equal(aau_hash, aau_entry.hash) is yes then
                set aau_match to aau_entry
            end
        end
        if aau_match is nothing then
            give back {ok: no, status: 401, token: "", token_hash: aau_hash, client: "", source: aau_extracted.source, message: "invalid authentication token"}
        end
        give back {ok: yes, status: 101, token: aau_extracted.value, token_hash: aau_hash, client: aau_match.client, source: aau_extracted.source, message: ""}
    end

    to parse_authority(paa_value)
        import TtydText
        set paa_text to trim(to_text(paa_value))
        if paa_text is "" then
            give back {host: "", port: nothing}
        end
        set paa_at to text.last_index_of(paa_text, "@")
        if paa_at is not nothing then
            set paa_text to TtydText.slice_safe(paa_text, paa_at + 1, length(paa_text) - paa_at - 1)
        end
        if starts_with(paa_text, "[") then
            set paa_close to text.index_of(paa_text, "]")
            if paa_close is nothing then
                give back {host: "", port: nothing}
            end
            set paa_host to TtydText.slice_safe(paa_text, 0, paa_close + 1)
            set paa_rest to TtydText.slice_safe(paa_text, paa_close + 1, length(paa_text) - paa_close - 1)
            set paa_port to nothing
            if starts_with(paa_rest, ":") then
                set paa_port to TtydText.parse_uint(TtydText.slice_safe(paa_rest, 1, length(paa_rest) - 1))
            end
            give back {host: lowercase(paa_host), port: paa_port}
        end
        set paa_colon to text.last_index_of(paa_text, ":")
        if paa_colon is not nothing then
            set paa_host to TtydText.slice_safe(paa_text, 0, paa_colon)
            set paa_port_text to TtydText.slice_safe(paa_text, paa_colon + 1, length(paa_text) - paa_colon - 1)
            if paa_port_text is not "" then
                set paa_port to TtydText.parse_uint(paa_port_text)
                if paa_port is nothing then
                    give back {host: lowercase(paa_host), port: nothing}
                end
                give back {host: lowercase(paa_host), port: paa_port}
            end
        end
        give back {host: lowercase(paa_text), port: nothing}
    end

    to default_port(dpo_scheme)
        if dpo_scheme is "https" or dpo_scheme is "wss" then
            give back 443
        end
        give back 80
    end

    to normalize_origin(ano_origin)
        import TtydText
        if not is_text(ano_origin) then
            give back nothing
        end
        set ano_text to trim(ano_origin)
        set ano_mark to text.index_of(ano_text, "://")
        if ano_mark is nothing or ano_mark is 0 then
            give back nothing
        end
        set ano_scheme to lowercase(TtydText.slice_safe(ano_text, 0, ano_mark))
        set ano_rest to TtydText.slice_safe(ano_text, ano_mark + 3, length(ano_text) - ano_mark - 3)
        set ano_slash to text.index_of(ano_rest, "/")
        if ano_slash is not nothing then
            set ano_rest to TtydText.slice_safe(ano_rest, 0, ano_slash)
        end
        set ano_authority to parse_authority(ano_rest)
        if ano_authority.host is "" then
            give back nothing
        end
        set ano_port to ano_authority.port
        set ano_explicit to yes
        if ano_port is nothing then
            set ano_port to default_port(ano_scheme)
            set ano_explicit to no
        end
        set ano_value to ano_scheme + "://" + ano_authority.host
        if ano_port is not default_port(ano_scheme) then
            set ano_value to ano_value + ":" + to_text(ano_port)
        end
        give back {scheme: ano_scheme, host: ano_authority.host, port: ano_port, explicit: ano_explicit, value: ano_value}
    end

    to check_origin(cor_request, cor_options)
        import TtydText
        if not is_record(cor_request) then
            give back {ok: no, status: 403, category: "origin", origin: "", message: "origin check failed"}
        end
        set cor_origin to TtydText.header_get(cor_request.headers, "origin")
        set cor_origin_missing to no
        if cor_origin is nothing then
            set cor_origin_missing to yes
        else if trim(to_text(cor_origin)) is "" then
            set cor_origin_missing to yes
        end
        if cor_origin_missing is yes then
            set cor_require to yes
            if is_record(cor_options) and cor_options.require_origin is no then
                set cor_require to no
            end
            if cor_require is yes then
                give back {ok: no, status: 403, category: "origin", origin: "", message: "missing Origin header"}
            end
            give back {ok: yes, status: 101, category: "origin", origin: "", message: ""}
        end
        set cor_normalized to normalize_origin(cor_origin)
        if cor_normalized is nothing then
            give back {ok: no, status: 403, category: "origin", origin: to_text(cor_origin), message: "invalid Origin header"}
        end
        set cor_allowed to []
        if is_record(cor_options) and is_list(cor_options.allowed_origins) then
            set cor_allowed to cor_options.allowed_origins
        end
        if length(cor_allowed) > 0 then
            for each cor_entry in cor_allowed
                if is_text(cor_entry) then
                    if trim(cor_entry) is "*" then
                        give back {ok: yes, status: 101, category: "origin", origin: cor_normalized.value, message: ""}
                    end
                    set cor_entry_norm to normalize_origin(cor_entry)
                    if cor_entry_norm is not nothing then
                        if cor_entry_norm.value is cor_normalized.value then
                            give back {ok: yes, status: 101, category: "origin", origin: cor_normalized.value, message: ""}
                        end
                    end
                end
            end
            give back {ok: no, status: 403, category: "origin", origin: cor_normalized.value, message: "origin is not allowed"}
        end
        set cor_host to TtydText.header_get(cor_request.headers, "host")
        set cor_host_missing to no
        if cor_host is nothing then
            set cor_host_missing to yes
        else if trim(to_text(cor_host)) is "" then
            set cor_host_missing to yes
        end
        if cor_host_missing is yes then
            give back {ok: no, status: 403, category: "origin", origin: cor_normalized.value, message: "missing Host header for same-origin check"}
        end
        set cor_host_authority to parse_authority(cor_host)
        set cor_host_port to cor_host_authority.port
        if cor_host_port is nothing then
            set cor_host_port to default_port(cor_normalized.scheme)
        end
        if cor_host_authority.host is cor_normalized.host and cor_host_port is cor_normalized.port then
            give back {ok: yes, status: 101, category: "origin", origin: cor_normalized.value, message: ""}
        end
        give back {ok: no, status: 403, category: "origin", origin: cor_normalized.value, message: "origin does not match Host"}
    end

    to client_key(ack_request, ack_connection, ack_auth)
        import TtydText
        if is_record(ack_connection) then
            if is_text(ack_connection.client_id) then
                if trim(ack_connection.client_id) is not "" then
                    give back trim(ack_connection.client_id)
                end
            end
        end
        if is_record(ack_auth) then
            if is_text(ack_auth.client) then
                if trim(ack_auth.client) is not "" then
                    give back "token:" + trim(ack_auth.client)
                end
            end
        end
        if is_record(ack_connection) then
            if is_text(ack_connection.peer) then
                if trim(ack_connection.peer) is not "" then
                    give back trim(ack_connection.peer)
                end
            end
        end
        if is_record(ack_request) then
            set ack_forwarded to TtydText.header_get(ack_request.headers, "x-forwarded-for")
            if is_text(ack_forwarded) then
                if trim(ack_forwarded) is not "" then
                    set ack_first to text.split(ack_forwarded, ",")[0]
                    if trim(ack_first) is not "" then
                        give back trim(ack_first)
                    end
                end
            end
        end
        if is_record(ack_auth) then
            if is_text(ack_auth.token_hash) then
                if ack_auth.token_hash is not "" then
                    give back "token:" + TtydText.slice_safe(ack_auth.token_hash, 0, 24)
                end
            end
        end
        give back "anonymous"
    end
end
