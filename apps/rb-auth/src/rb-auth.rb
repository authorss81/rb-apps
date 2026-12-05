// rb-auth is the application facade for password authentication, HS256 signing
// key rotation, and refresh-token revocation.
//
// The individual algorithms live in focused modules:
//   * RbAuthCrypto - BLAKE2b, Argon2id, HMAC-SHA256, PHC encoding.
//   * RbAuthKeys   - rotating HS256 key ring.
//   * RbAuthTokens - hashed refresh-token store with reuse detection.
//
// Every value handled by the facade is immutable.  A mutation returns a new
// service, key ring, or store that the caller should thread into the next call.
import RbAuthCrypto
import RbAuthKeys
import RbAuthTokens
module RbAuth
    constant AUTH_VERSION to 1
    constant AUTH_MAX_USERNAME to 128
    constant AUTH_DUMMY_HASH to "$argon2id$v=19$m=8,t=1,p=1$c2FsdHktc2FsdA$NI0BYl6ZWKJQqptaql32QCiAJKuVVrB5gwUYYKxI73g"

    // ---- password hashing -----------------------------------------------------

    to hash_password(password, salt_text, time_cost, memory_cost, parallelism, hash_length)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthCrypto.rc_argon2id_hash(password, salt_text, time_cost, memory_cost, parallelism, hash_length)
    end

    to hash_password_bytes(password, salt_bytes, time_cost, memory_cost, parallelism, hash_length)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthCrypto.rc_argon2id_hash_bytes(password, salt_bytes, time_cost, memory_cost, parallelism, hash_length)
    end

    to new_password_hash(password, time_cost, memory_cost, parallelism, hash_length)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        set np_salt to RbAuthCrypto.rc_random_bytes(16)
        give back RbAuthCrypto.rc_argon2id_hash_bytes(password, np_salt, time_cost, memory_cost, parallelism, hash_length)
    end

    to hash_password_default(password)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back new_password_hash(password, 1, 16, 1, 32)
    end

    to verify_password(password, encoded)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthCrypto.rc_argon2id_verify(password, encoded)
    end

    to check_password(password, encoded)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthCrypto.rc_argon2id_check(password, encoded)
    end

    to password_needs_rehash(encoded, time_cost, memory_cost, parallelism, hash_length)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthCrypto.rc_argon2id_needs_rehash(encoded, time_cost, memory_cost, parallelism, hash_length)
    end

    to argon2id_raw(password, salt_text, time_cost, memory_cost, parallelism, hash_length)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthCrypto.rc_argon2id(password, salt_text, time_cost, memory_cost, parallelism, hash_length)
    end

    // ---- rotating HMAC key ring ------------------------------------------------

    to new_key_ring()
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_new_ring()
    end

    to add_key(ring, key_id, secret_hex, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_add_key(ring, key_id, secret_hex, now)
    end

    to add_key_with_overlap(ring, key_id, secret_hex, now, overlap_seconds)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_add_key_with_overlap(ring, key_id, secret_hex, now, overlap_seconds)
    end

    to rotate_key(ring, new_id, secret_hex, now, overlap_seconds)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_rotate(ring, new_id, secret_hex, now, overlap_seconds)
    end

    to activate_key(ring, key_id)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_activate(ring, key_id)
    end

    to retire_key(ring, key_id, now, grace_seconds)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_retire(ring, key_id, now, grace_seconds)
    end

    to revoke_key(ring, key_id, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_revoke(ring, key_id, now)
    end

    to remove_key(ring, key_id)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_remove(ring, key_id)
    end

    to prune_keys(ring, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_prune(ring, now)
    end

    to active_key(ring)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_active(ring)
    end

    to find_key(ring, key_id)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_find(ring, key_id)
    end

    to key_ids(ring)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_key_ids(ring)
    end

    to validate_key_ring(ring)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_validate_ring(ring)
    end

    to has_key(ring, key_id)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_has_key(ring, key_id)
    end

    to key_count(ring)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_key_count(ring)
    end

    to active_key_id(ring)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_active_id(ring)
    end

    to key_fingerprint(secret_hex)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_fingerprint(secret_hex)
    end

    to redacted_key_ring(ring)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_redacted(ring)
    end

    to key_ring_has_fingerprint(ring, fingerprint)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_has_fingerprint(ring, fingerprint)
    end

    to random_key_secret()
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_random_secret()
    end

    to add_random_key(ring, key_id, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_add_random_key(ring, key_id, now)
    end

    to rotate_random_key(ring, new_id, now, overlap_seconds)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_rotate_random_key(ring, new_id, now, overlap_seconds)
    end

    to sign(ring, message, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_sign(ring, message, now)
    end

    to sign_with_key(ring, key_id, message, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_sign_with(ring, key_id, message, now)
    end

    to verify_signature(ring, token, message, now, max_age_seconds)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_verify(ring, token, message, now, max_age_seconds)
    end

    to signature_valid(ring, token, message, now, max_age_seconds)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthKeys.rk_check(ring, token, message, now, max_age_seconds)
    end

    to hmac_sha256_hex(key_bytes, message_bytes)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthCrypto.rc_hmac_sha256_hex(key_bytes, message_bytes)
    end

    to hmac_sha256_text(key_text, message_text)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthCrypto.rc_hmac_sha256_text(key_text, message_text)
    end

    to hmac_sha256_verify(key_bytes, message_bytes, expected_hex)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthCrypto.rc_hmac_sha256_verify_hex(key_bytes, message_bytes, expected_hex)
    end

    // ---- refresh token revocation store ----------------------------------------

    to new_revocation_store()
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_new_store()
    end

    to issue_refresh_token(store, family, user, now, ttl_seconds)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_issue_token(store, family, user, now, ttl_seconds)
    end

    to issue_refresh_token_with_value(store, family, user, now, ttl_seconds, raw_token)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_issue(store, family, user, now, ttl_seconds, raw_token)
    end

    to rotate_refresh_token(store, raw_token, now, ttl_seconds)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_rotate_token(store, raw_token, now, ttl_seconds)
    end

    to rotate_refresh_token_with_value(store, raw_token, now, ttl_seconds, replacement_token)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_rotate(store, raw_token, now, ttl_seconds, replacement_token)
    end

    to revoke_refresh_token(store, raw_token, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_revoke(store, raw_token, now)
    end

    to revoke_refresh_token_hash(store, token_hash, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_revoke_hash(store, token_hash, now)
    end

    to revoke_all_refresh_tokens(store, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_revoke_all(store, now)
    end

    to refresh_family_revoked(store, family)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_family_revoked(store, family)
    end

    to find_refresh_token_hash(store, token_hash)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_find_hash(store, token_hash)
    end

    to validate_refresh_store(store)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_validate_store(store)
    end

    to revoke_token_family(store, family, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_revoke_family(store, family, now)
    end

    to revoke_user_tokens(store, user, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_revoke_user(store, user, now)
    end

    to validate_refresh_token(store, raw_token, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_validate(store, raw_token, now)
    end

    to refresh_token_valid(store, raw_token, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_check(store, raw_token, now)
    end

    to refresh_token_revoked(store, raw_token)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_is_revoked(store, raw_token)
    end

    to refresh_tokens_for_family(store, family)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_family_tokens(store, family)
    end

    to refresh_tokens_for_user(store, user)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_user_tokens(store, user)
    end

    to prune_refresh_tokens(store, now, revoked_grace_seconds)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_prune(store, now, revoked_grace_seconds)
    end

    to refresh_token_stats(store, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_stats(store, now)
    end

    to refresh_token_count(store)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_token_count(store)
    end

    to refresh_family_summary(store, family)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back RbAuthTokens.rt_family_summary(store, family)
    end

    // ---- integrated authentication service -------------------------------------

    to service_access_ttl(service)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        if is_record(service) then
            if is_number(service.access_ttl) then
                give back service.access_ttl
            end
        end
        give back 0
    end

    to new_service()
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back {
            version: AUTH_VERSION,
            users: [],
            keys: RbAuthKeys.rk_new_ring(),
            refresh: RbAuthTokens.rt_new_store(),
            access_ttl: 0
        }
    end

    to service_find_user(service, username)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        if not is_text(username) then
            give back {ok: no, error: "username must be text"}
        end
        set sf_i to 0
        while sf_i < length(service.users)
            if service.users[sf_i].username is username then
                give back {ok: yes, user: service.users[sf_i], index: sf_i}
            end
            set sf_i to sf_i + 1
        end
        give back {ok: no, error: "unknown user: " + username}
    end

    to service_with_user(service, user)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        set sw_users to []
        set sw_replaced to no
        for each sw_existing in service.users
            if sw_existing.username is user.username then
                append("sw_users", user)
                set sw_replaced to yes
            else
                append("sw_users", sw_existing)
            end
        end
        if sw_replaced is no then
            append("sw_users", user)
        end
        give back {
            version: AUTH_VERSION,
            users: sw_users,
            keys: service.keys,
            refresh: service.refresh,
            access_ttl: service_access_ttl(service)
        }
    end

    to find_user(service, username)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        give back service_find_user(service, username)
    end

    to register_user(service, username, password, now, time_cost, memory_cost, parallelism, hash_length)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        if not is_text(username) or username is "" then
            give back {ok: no, error: "username must not be empty", service: service}
        end
        if length(username) > AUTH_MAX_USERNAME or trim(username) is not username then
            give back {ok: no, error: "username is invalid", service: service}
        end
        if not is_text(password) or password is "" then
            give back {ok: no, error: "password must not be empty", service: service}
        end
        if not is_number(now) then
            give back {ok: no, error: "timestamp must be a number", service: service}
        end
        if service_find_user(service, username).ok is yes then
            give back {ok: no, error: "user already exists: " + username, service: service}
        end
        set ru_salt to RbAuthCrypto.rc_random_bytes(16)
        set ru_checked to RbAuthCrypto.rc_argon2id_hash_checked(password, ru_salt, time_cost, memory_cost, parallelism, hash_length)
        if ru_checked.ok is no then
            give back {ok: no, error: ru_checked.error, service: service}
        end
        set ru_hash to ru_checked.encoded
        set ru_user to {
            username: username,
            salt: hex.encode(ru_salt),
            password_hash: ru_hash,
            created_at: floor(now),
            updated_at: floor(now),
            disabled: no
        }
        give back {ok: yes, service: service_with_user(service, ru_user), user: ru_user}
    end

    to service_dummy_hash(service)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        if is_record(service) then
            if is_list(service.users) then
                if length(service.users) > 0 then
                    if is_text(service.users[0].password_hash) then
                        give back service.users[0].password_hash
                    end
                end
            end
        end
        give back AUTH_DUMMY_HASH
    end

    to authenticate(service, username, password)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        if not is_text(password) then
            give back {ok: no, error: "invalid username or password"}
        end
        set au_found to service_find_user(service, username)
        if au_found.ok is no then
            RbAuthCrypto.rc_argon2id_check(password, service_dummy_hash(service))
            give back {ok: no, error: "invalid username or password"}
        end
        set au_valid to RbAuthCrypto.rc_argon2id_check(password, au_found.user.password_hash)
        if not au_valid then
            give back {ok: no, error: "invalid username or password"}
        end
        if au_found.user.disabled is yes then
            give back {ok: no, error: "user is disabled"}
        end
        give back {ok: yes, user: au_found.user}
    end

    to login(service, username, password, now, access_ttl_seconds, refresh_ttl_seconds)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        if not is_number(now) then
            give back {ok: no, error: "timestamp must be a number", service: service}
        end
        if not is_number(access_ttl_seconds) then
            give back {ok: no, error: "access ttl must be a number", service: service}
        end
        if floor(access_ttl_seconds) < 1 then
            give back {ok: no, error: "access ttl must be positive", service: service}
        end
        set lo_auth to authenticate(service, username, password)
        if lo_auth.ok is no then
            give back {ok: no, error: lo_auth.error, service: service}
        end
        set lo_ttl to floor(access_ttl_seconds)
        set lo_expires to floor(now) + lo_ttl
        set lo_subject to "user:" + username
        set lo_access to sign(service.keys, lo_subject, now)
        if lo_access.ok is no then
            give back {ok: no, error: lo_access.error, service: service}
        end
        set lo_refresh to issue_refresh_token(service.refresh, "", username, now, refresh_ttl_seconds)
        if lo_refresh.ok is no then
            give back {ok: no, error: lo_refresh.error, service: service}
        end
        set lo_updated to {
            version: AUTH_VERSION,
            users: service.users,
            keys: service.keys,
            refresh: lo_refresh.store,
            access_ttl: lo_ttl
        }
        give back {
            ok: yes,
            service: lo_updated,
            username: username,
            access_token: lo_access.token,
            access_ttl: lo_ttl,
            access_expires_at: lo_expires,
            refresh_token: lo_refresh.token,
            family: lo_refresh.family
        }
    end

    to refresh_session(service, raw_refresh, now, access_ttl_seconds, refresh_ttl_seconds)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        if not is_number(now) then
            give back {ok: no, error: "timestamp must be a number", service: service, reuse: no}
        end
        if not is_number(access_ttl_seconds) then
            give back {ok: no, error: "access ttl must be a number", service: service, reuse: no}
        end
        if floor(access_ttl_seconds) < 1 then
            give back {ok: no, error: "access ttl must be positive", service: service, reuse: no}
        end
        set rs_ttl to floor(access_ttl_seconds)
        set rs_expires to floor(now) + rs_ttl
        set rs_found to RbAuthTokens.rt_find(service.refresh, raw_refresh)
        if rs_found.ok is no then
            give back {ok: no, error: rs_found.error, service: service, reuse: no}
        end
        set rs_user to rs_found.record.user
        if rs_found.record.status is "used" then
            set rs_reused to rotate_refresh_token(service.refresh, raw_refresh, now, refresh_ttl_seconds)
            set rs_updated to {
                version: AUTH_VERSION,
                users: service.users,
                keys: service.keys,
                refresh: rs_reused.store,
                access_ttl: rs_ttl
            }
            give back {ok: no, error: "refresh token reuse detected", service: rs_updated, reuse: yes}
        end
        set rs_user_found to service_find_user(service, rs_user)
        if rs_user_found.ok is no then
            set rs_revoked to revoke_token_family(service.refresh, rs_found.record.family, now)
            set rs_updated to {
                version: AUTH_VERSION,
                users: service.users,
                keys: service.keys,
                refresh: rs_revoked.store,
                access_ttl: rs_ttl
            }
            give back {ok: no, error: "unknown user: " + rs_user, service: rs_updated, reuse: no}
        end
        if rs_user_found.user.disabled is yes then
            set rs_revoked to revoke_token_family(service.refresh, rs_found.record.family, now)
            set rs_updated to {
                version: AUTH_VERSION,
                users: service.users,
                keys: service.keys,
                refresh: rs_revoked.store,
                access_ttl: rs_ttl
            }
            give back {ok: no, error: "user is disabled", service: rs_updated, reuse: no}
        end
        set rs_valid to validate_refresh_token(service.refresh, raw_refresh, now)
        if rs_valid.ok is no then
            give back {ok: no, error: rs_valid.reason, service: service, reuse: no}
        end
        set rs_access to sign(service.keys, "user:" + rs_user, now)
        if rs_access.ok is no then
            give back {ok: no, error: rs_access.error, service: service}
        end
        set rs_rotated to rotate_refresh_token(service.refresh, raw_refresh, now, refresh_ttl_seconds)
        if rs_rotated.ok is no then
            set rs_updated to {
                version: AUTH_VERSION,
                users: service.users,
                keys: service.keys,
                refresh: rs_rotated.store,
                access_ttl: rs_ttl
            }
            give back {ok: no, error: rs_rotated.error, service: rs_updated, reuse: rs_rotated.reuse}
        end
        set rs_updated to {
            version: AUTH_VERSION,
            users: service.users,
            keys: service.keys,
            refresh: rs_rotated.store,
            access_ttl: rs_ttl
        }
        give back {
            ok: yes,
            service: rs_updated,
            username: rs_user,
            access_token: rs_access.token,
            access_ttl: rs_ttl,
            access_expires_at: rs_expires,
            refresh_token: rs_rotated.token,
            family: rs_rotated.family
        }
    end

    to revoke_session(service, raw_refresh, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        set rv_result to revoke_refresh_token(service.refresh, raw_refresh, now)
        if rv_result.ok is no then
            give back {ok: no, error: rv_result.error, service: service}
        end
        give back {
            ok: yes,
            service: {
                version: AUTH_VERSION,
                users: service.users,
                keys: service.keys,
                refresh: rv_result.store,
                access_ttl: service_access_ttl(service)
            },
            revoked: rv_result.revoked
        }
    end

    to verify_access(service, token, username, now, max_age_seconds)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        if not is_text(username) then
            give back {ok: no, valid: no, reason: "username must be text"}
        end
        if not is_number(now) then
            give back {ok: no, valid: no, reason: "timestamp must be a number"}
        end
        if not is_number(max_age_seconds) then
            give back {ok: no, valid: no, reason: "max age must be a number"}
        end
        set va_ttl to max_age_seconds
        set va_service_ttl to service_access_ttl(service)
        if va_service_ttl > 0 then
            if va_ttl <= 0 then
                set va_ttl to va_service_ttl
            else if va_service_ttl < va_ttl then
                set va_ttl to va_service_ttl
            end
        end
        give back verify_signature(service.keys, token, "user:" + username, now, va_ttl)
    end

    to change_password(service, username, old_password, new_password, now, time_cost, memory_cost, parallelism, hash_length)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        set cp_auth to authenticate(service, username, old_password)
        if cp_auth.ok is no then
            give back {ok: no, error: cp_auth.error, service: service}
        end
        if not is_text(new_password) or new_password is "" then
            give back {ok: no, error: "password must not be empty", service: service}
        end
        if not is_number(now) then
            give back {ok: no, error: "timestamp must be a number", service: service}
        end
        set cp_salt to RbAuthCrypto.rc_random_bytes(16)
        set cp_checked to RbAuthCrypto.rc_argon2id_hash_checked(new_password, cp_salt, time_cost, memory_cost, parallelism, hash_length)
        if cp_checked.ok is no then
            give back {ok: no, error: cp_checked.error, service: service}
        end
        set cp_user to {
            username: cp_auth.user.username,
            salt: hex.encode(cp_salt),
            password_hash: cp_checked.encoded,
            created_at: cp_auth.user.created_at,
            updated_at: floor(now),
            disabled: cp_auth.user.disabled
        }
        set cp_base to service_with_user(service, cp_user)
        set cp_revoked to revoke_user_tokens(service.refresh, username, now)
        set cp_service to {
            version: AUTH_VERSION,
            users: cp_base.users,
            keys: cp_base.keys,
            refresh: cp_revoked.store,
            access_ttl: service_access_ttl(service)
        }
        give back {ok: yes, service: cp_service, user: cp_user, revoked: cp_revoked.revoked}
    end

    to enable_user(service, username, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        set eu_found to service_find_user(service, username)
        if eu_found.ok is no then
            give back {ok: no, error: eu_found.error, service: service}
        end
        if not is_number(now) then
            give back {ok: no, error: "timestamp must be a number", service: service}
        end
        set eu_user to {
            username: eu_found.user.username,
            salt: eu_found.user.salt,
            password_hash: eu_found.user.password_hash,
            created_at: eu_found.user.created_at,
            updated_at: floor(now),
            disabled: no
        }
        give back {ok: yes, service: service_with_user(service, eu_user), user: eu_user}
    end

    to disable_user(service, username, now)
        import RbAuthCrypto
        import RbAuthKeys
        import RbAuthTokens
        set du_found to service_find_user(service, username)
        if du_found.ok is no then
            give back {ok: no, error: du_found.error, service: service}
        end
        if not is_number(now) then
            give back {ok: no, error: "timestamp must be a number", service: service}
        end
        set du_user to {
            username: du_found.user.username,
            salt: du_found.user.salt,
            password_hash: du_found.user.password_hash,
            created_at: du_found.user.created_at,
            updated_at: floor(now),
            disabled: yes
        }
        set du_base to service_with_user(service, du_user)
        set du_revoked to revoke_user_tokens(service.refresh, username, now)
        set du_service to {
            version: AUTH_VERSION,
            users: du_base.users,
            keys: du_base.keys,
            refresh: du_revoked.store,
            access_ttl: service_access_ttl(service)
        }
        give back {ok: yes, service: du_service, user: du_user, revoked: du_revoked.revoked}
    end

    export all
end
