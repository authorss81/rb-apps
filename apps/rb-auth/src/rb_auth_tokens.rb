// RbAuthTokens implements a refresh-token revocation store with rotation.
//
// Only SHA-256 hashes of raw refresh tokens are persisted, so a leaked store
// cannot be replayed directly.  Every rotation marks the presented token as
// used and issues a successor in the same family.  Presenting an already used
// token is treated as theft: the whole family is revoked immediately.
import RbAuthCrypto
module RbAuthTokens
    constant RT_VERSION to 1

    to rt_new_store()
        import RbAuthCrypto
        give back {version: RT_VERSION, tokens: []}
    end

    to rt_family_revoked(store, family)
        import RbAuthCrypto
        set fr_i to 0
        while fr_i < length(store.tokens)
            if store.tokens[fr_i].family is family and store.tokens[fr_i].status is "revoked" then
                give back yes
            end
            set fr_i to fr_i + 1
        end
        give back no
    end

    to rt_valid_hash(token_hash)
        import RbAuthCrypto
        if not is_text(token_hash) then
            give back no
        end
        if length(token_hash) is not 64 then
            give back no
        end
        give back RbAuthCrypto.rc_is_hex(token_hash)
    end

    // Refresh-token hashes are public digests, but comparing them without an
    // early exit keeps lookup time independent of where (or whether) a match
    // occurs.  Hashing is case-insensitive because hex digests are equivalent.
    to rt_hash_equal(left, right)
        import RbAuthCrypto
        if not is_text(left) or not is_text(right) then
            give back no
        end
        if length(left) is not length(right) then
            give back no
        end
        give back RbAuthCrypto.rc_constant_time_equal(bytes.from_text(lowercase(left)), bytes.from_text(lowercase(right)))
    end

    to rt_validate_store(store)
        import RbAuthCrypto
        if not is_record(store) then
            give back {ok: no, error: "refresh store must be a record"}
        end
        if store.version is not RT_VERSION then
            give back {ok: no, error: "unsupported refresh store version"}
        end
        if not is_list(store.tokens) then
            give back {ok: no, error: "refresh token list must be a list"}
        end
        set vs_hashes to []
        set vs_i to 0
        while vs_i < length(store.tokens)
            set vs_record to store.tokens[vs_i]
            if not is_record(vs_record) then
                give back {ok: no, error: "refresh token record must be a record"}
            end
            if not rt_valid_hash(vs_record.hash) then
                give back {ok: no, error: "invalid refresh token hash"}
            end
            if not is_text(vs_record.family) or vs_record.family is "" then
                give back {ok: no, error: "invalid refresh token family"}
            end
            if not is_text(vs_record.user) or vs_record.user is "" then
                give back {ok: no, error: "invalid refresh token user"}
            end
            if not is_number(vs_record.issued_at) or not is_number(vs_record.expires_at) then
                give back {ok: no, error: "invalid refresh token timestamps"}
            end
            if not is_number(vs_record.used_at) or not is_number(vs_record.revoked_at) then
                give back {ok: no, error: "invalid refresh token lifecycle timestamps"}
            end
            if floor(vs_record.issued_at) is not vs_record.issued_at or floor(vs_record.expires_at) is not vs_record.expires_at then
                give back {ok: no, error: "invalid refresh token timestamps"}
            end
            if floor(vs_record.used_at) is not vs_record.used_at or floor(vs_record.revoked_at) is not vs_record.revoked_at then
                give back {ok: no, error: "invalid refresh token lifecycle timestamps"}
            end
            if vs_record.issued_at < 0 or vs_record.expires_at < 0 then
                give back {ok: no, error: "invalid refresh token timestamps"}
            end
            if vs_record.used_at < 0 or vs_record.revoked_at < 0 then
                give back {ok: no, error: "invalid refresh token lifecycle timestamps"}
            end
            if vs_record.expires_at < vs_record.issued_at then
                give back {ok: no, error: "invalid refresh token lifetime"}
            end
            if not is_number(vs_record.generation) then
                give back {ok: no, error: "invalid refresh token generation"}
            end
            if floor(vs_record.generation) is not vs_record.generation or vs_record.generation < 1 then
                give back {ok: no, error: "invalid refresh token generation"}
            end
            if vs_record.status is not "active" and vs_record.status is not "used" and vs_record.status is not "revoked" then
                give back {ok: no, error: "invalid refresh token status"}
            end
            if not is_text(vs_record.replaced_by) then
                give back {ok: no, error: "invalid replaced_by value"}
            end
            if vs_record.replaced_by is not "" and not rt_valid_hash(vs_record.replaced_by) then
                give back {ok: no, error: "invalid replaced_by value"}
            end
            if vs_record.status is "active" then
                if vs_record.used_at is not 0 or vs_record.revoked_at is not 0 then
                    give back {ok: no, error: "active refresh token has lifecycle timestamps"}
                end
            else if vs_record.status is "used" then
                if vs_record.used_at < vs_record.issued_at or vs_record.revoked_at is not 0 then
                    give back {ok: no, error: "used refresh token has invalid lifecycle timestamps"}
                end
            end
            set vs_seen to no
            for each vs_hash in vs_hashes
                if rt_hash_equal(vs_hash, vs_record.hash) then
                    set vs_seen to yes
                end
            end
            if vs_seen is yes then
                give back {ok: no, error: "duplicate refresh token hash"}
            end
            append("vs_hashes", vs_record.hash)
            set vs_i to vs_i + 1
        end
        give back {ok: yes}
    end

    to rt_hash(raw_token)
        import RbAuthCrypto
        if not is_text(raw_token) then
            give back ""
        end
        give back hash.sha256(bytes.from_text(raw_token))
    end

    to rt_find_hash(store, token_hash)
        import RbAuthCrypto
        if not rt_valid_hash(token_hash) then
            give back {ok: no, error: "invalid refresh token hash"}
        end
        set rf_wanted to lowercase(token_hash)
        set rf_found to -1
        set rf_i to 0
        while rf_i < length(store.tokens)
            if rt_hash_equal(store.tokens[rf_i].hash, rf_wanted) then
                set rf_found to rf_i
            end
            set rf_i to rf_i + 1
        end
        if rf_found < 0 then
            give back {ok: no, error: "unknown refresh token"}
        end
        give back {ok: yes, record: store.tokens[rf_found], index: rf_found}
    end

    to rt_find(store, raw_token)
        import RbAuthCrypto
        if not is_text(raw_token) then
            give back {ok: no, error: "refresh token must be text"}
        end
        set rf_hash to rt_hash(raw_token)
        give back rt_find_hash(store, rf_hash)
    end

    to rt_update_token(store, token_hash, updated)
        import RbAuthCrypto
        set ru_tokens to []
        set ru_found to no
        for each ru_record in store.tokens
            if ru_record.hash is token_hash then
                append("ru_tokens", updated)
                set ru_found to yes
            else
                append("ru_tokens", ru_record)
            end
        end
        if ru_found is no then
            give back {ok: no, error: "unknown refresh token", store: store}
        end
        give back {ok: yes, store: {version: RT_VERSION, tokens: ru_tokens}}
    end

    to rt_new_token()
        import RbAuthCrypto
        give back RbAuthCrypto.rc_random_hex(32)
    end

    to rt_new_family()
        import RbAuthCrypto
        give back RbAuthCrypto.rc_random_hex(16)
    end

    to rt_issue(store, family, user, now, ttl_seconds, raw_token)
        import RbAuthCrypto
        if not is_text(user) or user is "" then
            give back {ok: no, error: "refresh token user must not be empty", store: store}
        end
        if not is_number(now) or not is_number(ttl_seconds) then
            give back {ok: no, error: "refresh token timestamps must be numbers", store: store}
        end
        if now < 0 then
            give back {ok: no, error: "refresh token timestamp must not be negative", store: store}
        end
        if floor(ttl_seconds) < 1 then
            give back {ok: no, error: "refresh token ttl must be positive", store: store}
        end
        set ri_family to family
        if not is_text(ri_family) or ri_family is "" then
            set ri_family to rt_new_family()
        end
        if rt_family_revoked(store, ri_family) then
            give back {ok: no, error: "refresh token family revoked", store: store}
        end
        set ri_raw to raw_token
        if not is_text(ri_raw) or ri_raw is "" then
            set ri_raw to rt_new_token()
        end
        set ri_hash to rt_hash(ri_raw)
        if rt_find_hash(store, ri_hash).ok is yes then
            give back {ok: no, error: "refresh token already exists", store: store}
        end
        set ri_now to floor(now)
        set ri_ttl to floor(ttl_seconds)
        set ri_record to {
            hash: ri_hash,
            family: ri_family,
            user: user,
            issued_at: ri_now,
            expires_at: ri_now + ri_ttl,
            used_at: 0,
            revoked_at: 0,
            replaced_by: "",
            generation: 1,
            status: "active"
        }
        set ri_tokens to []
        for each ri_existing in store.tokens
            append("ri_tokens", ri_existing)
        end
        append("ri_tokens", ri_record)
        give back {ok: yes, store: {version: RT_VERSION, tokens: ri_tokens}, token: ri_raw, record: ri_record, family: ri_family}
    end

    to rt_issue_token(store, family, user, now, ttl_seconds)
        import RbAuthCrypto
        give back rt_issue(store, family, user, now, ttl_seconds, "")
    end

    to rt_validate(store, raw_token, now)
        import RbAuthCrypto
        if not is_number(now) then
            give back {ok: no, valid: no, reason: "timestamp must be a number"}
        end
        if now < 0 then
            give back {ok: no, valid: no, reason: "timestamp must not be negative"}
        end
        set rv_found to rt_find(store, raw_token)
        if rv_found.ok is no then
            give back {ok: no, valid: no, reason: rv_found.error}
        end
        set rv_record to rv_found.record
        if rv_record.status is "revoked" then
            give back {ok: no, valid: no, reason: "refresh token revoked", record: rv_record}
        end
        if rv_record.status is "used" then
            give back {ok: no, valid: no, reason: "refresh token already used", record: rv_record}
        end
        if is_number(now) and rv_record.issued_at > now then
            give back {ok: no, valid: no, reason: "refresh token issued in the future", record: rv_record}
        end
        if rv_record.expires_at > 0 and rv_record.expires_at <= now then
            give back {ok: no, valid: no, reason: "refresh token expired", record: rv_record}
        end
        if rv_record.status is not "active" then
            give back {ok: no, valid: no, reason: "refresh token is " + rv_record.status, record: rv_record}
        end
        give back {ok: yes, valid: yes, reason: "refresh token active", record: rv_record}
    end

    to rt_check(store, raw_token, now)
        import RbAuthCrypto
        give back rt_validate(store, raw_token, now).valid
    end

    to rt_is_revoked(store, raw_token)
        import RbAuthCrypto
        set rr_found to rt_find(store, raw_token)
        if rr_found.ok is no then
            give back no
        end
        give back rr_found.record.status is "revoked"
    end

    to rt_revoke(store, raw_token, now)
        import RbAuthCrypto
        if not is_number(now) then
            give back {ok: no, error: "timestamp must be a number", store: store, revoked: no}
        end
        if now < 0 then
            give back {ok: no, error: "timestamp must not be negative", store: store, revoked: no}
        end
        set rv_found to rt_find(store, raw_token)
        if rv_found.ok is no then
            give back {ok: no, error: rv_found.error, store: store, revoked: no}
        end
        set rv_record to rv_found.record
        if rv_record.status is "revoked" then
            give back {ok: yes, store: store, revoked: no, record: rv_record}
        end
        set rv_updated to {
            hash: rv_record.hash,
            family: rv_record.family,
            user: rv_record.user,
            issued_at: rv_record.issued_at,
            expires_at: rv_record.expires_at,
            used_at: rv_record.used_at,
            revoked_at: floor(now),
            replaced_by: rv_record.replaced_by,
            generation: rv_record.generation,
            status: "revoked"
        }
        set rv_result to rt_update_token(store, rv_record.hash, rv_updated)
        give back {ok: yes, store: rv_result.store, revoked: yes, record: rv_updated}
    end

    to rt_revoke_hash(store, token_hash, now)
        import RbAuthCrypto
        if not is_number(now) then
            give back {ok: no, error: "timestamp must be a number", store: store, revoked: no}
        end
        if now < 0 then
            give back {ok: no, error: "timestamp must not be negative", store: store, revoked: no}
        end
        if not rt_valid_hash(token_hash) then
            give back {ok: no, error: "invalid refresh token hash", store: store, revoked: no}
        end
        set rh_found to rt_find_hash(store, token_hash)
        if rh_found.ok is no then
            give back {ok: no, error: rh_found.error, store: store, revoked: no}
        end
        set rh_record to rh_found.record
        if rh_record.status is "revoked" then
            give back {ok: yes, store: store, revoked: no, record: rh_record}
        end
        set rh_updated to {
            hash: rh_record.hash,
            family: rh_record.family,
            user: rh_record.user,
            issued_at: rh_record.issued_at,
            expires_at: rh_record.expires_at,
            used_at: rh_record.used_at,
            revoked_at: floor(now),
            replaced_by: rh_record.replaced_by,
            generation: rh_record.generation,
            status: "revoked"
        }
        set rh_result to rt_update_token(store, rh_record.hash, rh_updated)
        give back {ok: yes, store: rh_result.store, revoked: yes, record: rh_updated}
    end

    to rt_revoke_all(store, now)
        import RbAuthCrypto
        if not is_number(now) then
            give back {ok: no, error: "timestamp must be a number", store: store, revoked: 0}
        end
        if now < 0 then
            give back {ok: no, error: "timestamp must not be negative", store: store, revoked: 0}
        end
        set ra_count to 0
        set ra_tokens to []
        for each ra_record in store.tokens
            if ra_record.status is not "revoked" then
                append("ra_tokens", {
                    hash: ra_record.hash,
                    family: ra_record.family,
                    user: ra_record.user,
                    issued_at: ra_record.issued_at,
                    expires_at: ra_record.expires_at,
                    used_at: ra_record.used_at,
                    revoked_at: floor(now),
                    replaced_by: ra_record.replaced_by,
                    generation: ra_record.generation,
                    status: "revoked"
                })
                set ra_count to ra_count + 1
            else
                append("ra_tokens", ra_record)
            end
        end
        give back {ok: yes, store: {version: RT_VERSION, tokens: ra_tokens}, revoked: ra_count}
    end

    to rt_revoke_family(store, family, now)
        import RbAuthCrypto
        if not is_number(now) then
            give back {ok: no, error: "timestamp must be a number", store: store, revoked: 0}
        end
        if now < 0 then
            give back {ok: no, error: "timestamp must not be negative", store: store, revoked: 0}
        end
        set rf_count to 0
        set rf_tokens to []
        for each rf_record in store.tokens
            if rf_record.family is family and rf_record.status is not "revoked" then
                append("rf_tokens", {
                    hash: rf_record.hash,
                    family: rf_record.family,
                    user: rf_record.user,
                    issued_at: rf_record.issued_at,
                    expires_at: rf_record.expires_at,
                    used_at: rf_record.used_at,
                    revoked_at: floor(now),
                    replaced_by: rf_record.replaced_by,
                    generation: rf_record.generation,
                    status: "revoked"
                })
                set rf_count to rf_count + 1
            else
                append("rf_tokens", rf_record)
            end
        end
        give back {ok: yes, store: {version: RT_VERSION, tokens: rf_tokens}, revoked: rf_count}
    end

    to rt_revoke_user(store, user, now)
        import RbAuthCrypto
        if not is_number(now) then
            give back {ok: no, error: "timestamp must be a number", store: store, revoked: 0}
        end
        if now < 0 then
            give back {ok: no, error: "timestamp must not be negative", store: store, revoked: 0}
        end
        set ru_count to 0
        set ru_tokens to []
        for each ru_record in store.tokens
            if ru_record.user is user and ru_record.status is not "revoked" then
                append("ru_tokens", {
                    hash: ru_record.hash,
                    family: ru_record.family,
                    user: ru_record.user,
                    issued_at: ru_record.issued_at,
                    expires_at: ru_record.expires_at,
                    used_at: ru_record.used_at,
                    revoked_at: floor(now),
                    replaced_by: ru_record.replaced_by,
                    generation: ru_record.generation,
                    status: "revoked"
                })
                set ru_count to ru_count + 1
            else
                append("ru_tokens", ru_record)
            end
        end
        give back {ok: yes, store: {version: RT_VERSION, tokens: ru_tokens}, revoked: ru_count}
    end

    to rt_rotate(store, raw_token, now, ttl_seconds, replacement_token)
        import RbAuthCrypto
        if not is_number(now) or not is_number(ttl_seconds) then
            give back {ok: no, error: "refresh token timestamps must be numbers", store: store, reuse: no}
        end
        if now < 0 then
            give back {ok: no, error: "refresh token timestamp must not be negative", store: store, reuse: no}
        end
        if floor(ttl_seconds) < 1 then
            give back {ok: no, error: "refresh token ttl must be positive", store: store, reuse: no}
        end
        set rr_found to rt_find(store, raw_token)
        if rr_found.ok is no then
            give back {ok: no, error: rr_found.error, store: store}
        end
        set rr_record to rr_found.record
        if rr_record.status is "revoked" then
            give back {ok: no, error: "refresh token revoked", store: store, reuse: no}
        end
        if rr_record.status is "used" then
            set rr_revoked to rt_revoke_family(store, rr_record.family, now)
            give back {ok: no, error: "refresh token reuse detected", store: rr_revoked.store, reuse: yes, family: rr_record.family}
        end
        if rr_record.issued_at > floor(now) then
            give back {ok: no, error: "refresh token issued in the future", store: store, reuse: no}
        end
        if rr_record.expires_at > 0 and rr_record.expires_at <= now then
            give back {ok: no, error: "refresh token expired", store: store, reuse: no}
        end
        set rr_new_raw to replacement_token
        if not is_text(rr_new_raw) or rr_new_raw is "" then
            set rr_new_raw to rt_new_token()
        end
        set rr_new_hash to rt_hash(rr_new_raw)
        if rt_find_hash(store, rr_new_hash).ok is yes then
            give back {ok: no, error: "replacement token already exists", store: store, reuse: no}
        end
        set rr_ttl to floor(ttl_seconds)
        set rr_new_record to {
            hash: rr_new_hash,
            family: rr_record.family,
            user: rr_record.user,
            issued_at: floor(now),
            expires_at: floor(now) + rr_ttl,
            used_at: 0,
            revoked_at: 0,
            replaced_by: "",
            generation: rr_record.generation + 1,
            status: "active"
        }
        set rr_updated_old to {
            hash: rr_record.hash,
            family: rr_record.family,
            user: rr_record.user,
            issued_at: rr_record.issued_at,
            expires_at: rr_record.expires_at,
            used_at: floor(now),
            revoked_at: rr_record.revoked_at,
            replaced_by: rr_new_hash,
            generation: rr_record.generation,
            status: "used"
        }
        set rr_old_result to rt_update_token(store, rr_record.hash, rr_updated_old)
        set rr_new_store to {
            version: RT_VERSION,
            tokens: chain(rr_old_result.store.tokens, [rr_new_record])
        }
        give back {
            ok: yes,
            store: rr_new_store,
            token: rr_new_raw,
            record: rr_new_record,
            previous: rr_updated_old,
            family: rr_record.family
        }
    end

    to rt_rotate_token(store, raw_token, now, ttl_seconds)
        import RbAuthCrypto
        give back rt_rotate(store, raw_token, now, ttl_seconds, "")
    end

    to rt_family_tokens(store, family)
        import RbAuthCrypto
        set rf_out to []
        for each rf_record in store.tokens
            if rf_record.family is family then
                append("rf_out", rf_record)
            end
        end
        give back rf_out
    end

    to rt_user_tokens(store, user)
        import RbAuthCrypto
        set ru_out to []
        for each ru_record in store.tokens
            if ru_record.user is user then
                append("ru_out", ru_record)
            end
        end
        give back ru_out
    end

    to rt_prune(store, now, revoked_grace_seconds)
        import RbAuthCrypto
        if not is_number(now) or not is_number(revoked_grace_seconds) then
            give back {ok: no, error: "refresh token pruning timestamps must be numbers", store: store, removed: 0}
        end
        if now < 0 then
            give back {ok: no, error: "refresh token pruning timestamp must not be negative", store: store, removed: 0}
        end
        set rp_now to floor(now)
        set rp_grace to floor(revoked_grace_seconds)
        if rp_grace < 0 then
            set rp_grace to 0
        end
        set rp_tokens to []
        set rp_removed to 0
        for each rp_record in store.tokens
            set rp_keep to yes
            if rp_record.status is "revoked" then
                if rp_record.revoked_at + rp_grace <= rp_now then
                    set rp_keep to no
                end
            else if rp_record.expires_at > 0 and rp_record.expires_at <= rp_now then
                set rp_keep to no
            end
            if rp_keep is yes then
                append("rp_tokens", rp_record)
            else
                set rp_removed to rp_removed + 1
            end
        end
        give back {ok: yes, store: {version: RT_VERSION, tokens: rp_tokens}, removed: rp_removed}
    end

    to rt_stats(store, now)
        import RbAuthCrypto
        if not is_number(now) then
            give back {ok: no, error: "timestamp must be a number", total: length(store.tokens), active: 0, used: 0, revoked: 0, expired: 0, families: 0}
        end
        if now < 0 then
            give back {ok: no, error: "timestamp must not be negative", total: length(store.tokens), active: 0, used: 0, revoked: 0, expired: 0, families: 0}
        end
        set rs_active to 0
        set rs_used to 0
        set rs_revoked to 0
        set rs_expired to 0
        set rs_families to []
        for each rs_record in store.tokens
            if rs_record.status is "active" then
                if rs_record.expires_at > 0 and rs_record.expires_at <= now then
                    set rs_expired to rs_expired + 1
                else
                    set rs_active to rs_active + 1
                end
            else if rs_record.status is "used" then
                set rs_used to rs_used + 1
            else if rs_record.status is "revoked" then
                set rs_revoked to rs_revoked + 1
            end
            set rs_seen to no
            for each rs_family in rs_families
                if rs_family is rs_record.family then
                    set rs_seen to yes
                end
            end
            if rs_seen is no then
                append("rs_families", rs_record.family)
            end
        end
        give back {
            ok: yes,
            total: length(store.tokens),
            active: rs_active,
            used: rs_used,
            revoked: rs_revoked,
            expired: rs_expired,
            families: length(rs_families)
        }
    end

    to rt_token_count(store)
        import RbAuthCrypto
        give back length(store.tokens)
    end

    // Summarise one rotation family without exposing any token material.  Useful
    // for incident response: an operator can see how large a family is and which
    // generation was most recently issued before revoking it.
    to rt_family_summary(store, family)
        import RbAuthCrypto
        if not is_text(family) or family is "" then
            give back {ok: no, error: "family must be text", total: 0}
        end
        set fs_total to 0
        set fs_active to 0
        set fs_used to 0
        set fs_revoked to 0
        set fs_latest to 0
        for each fs_record in store.tokens
            if fs_record.family is family then
                set fs_total to fs_total + 1
                if fs_record.status is "active" then
                    set fs_active to fs_active + 1
                else if fs_record.status is "used" then
                    set fs_used to fs_used + 1
                else if fs_record.status is "revoked" then
                    set fs_revoked to fs_revoked + 1
                end
                if is_number(fs_record.generation) then
                    if fs_record.generation > fs_latest then
                        set fs_latest to fs_record.generation
                    end
                end
            end
        end
        if fs_total is 0 then
            give back {ok: no, error: "unknown refresh token family", family: family, total: 0}
        end
        give back {
            ok: yes,
            family: family,
            total: fs_total,
            active: fs_active,
            used: fs_used,
            revoked: fs_revoked,
            latest_generation: fs_latest
        }
    end

    to rt_to_json(store)
        import RbAuthCrypto
        give back json.stringify(store)
    end

    to rt_from_json(text_value)
        import RbAuthCrypto
        set rf_store to {}
        try
            set rf_store to json.parse(text_value)
        catch rt_error
            give back {ok: no, error: "invalid refresh store json"}
        end
        set rf_check to rt_validate_store(rf_store)
        if rf_check.ok is no then
            give back {ok: no, error: rf_check.error}
        end
        give back {ok: yes, store: rf_store}
    end

    export all
end
