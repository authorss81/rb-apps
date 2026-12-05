// RbAuthKeys implements a small HS256 signing-key ring with safe rotation.
//
// A key ring is an immutable value:
//   {version: 1, active: "kid", keys: [{id, secret, status, created_at,
//    activated_at, expires_at, rotated_from}]}
//
// Only the active key signs new tokens.  Keys in the "retiring" state still
// verify tokens for a bounded overlap window, while "revoked" keys never do.
// Secrets are hex encoded so records remain JSON serialisable.
import RbAuthCrypto
module RbAuthKeys
    constant RK_VERSION to 1
    constant RK_TOKEN_PREFIX to "rbk1"

    to rk_now_or(now, fallback)
        import RbAuthCrypto
        if is_number(now) then
            give back now
        end
        give back fallback
    end

    to rk_new_ring()
        import RbAuthCrypto
        give back {version: RK_VERSION, active: "", keys: []}
    end

    to rk_find(ring, key_id)
        import RbAuthCrypto
        set rf_i to 0
        while rf_i < length(ring.keys)
            if ring.keys[rf_i].id is key_id then
                give back {ok: yes, key: ring.keys[rf_i], index: rf_i}
            end
            set rf_i to rf_i + 1
        end
        give back {ok: no, error: "unknown key: " + key_id}
    end

    to rk_active(ring)
        import RbAuthCrypto
        if ring.active is "" then
            give back {ok: no, error: "key ring has no active key"}
        end
        give back rk_find(ring, ring.active)
    end

    to rk_key_record(key_id, secret_hex, status, now, rotated_from)
        import RbAuthCrypto
        give back {
            id: key_id,
            secret: secret_hex,
            status: status,
            created_at: now,
            activated_at: now,
            expires_at: 0,
            rotated_from: rotated_from
        }
    end

    to rk_add_key(ring, key_id, secret_hex, now)
        import RbAuthCrypto
        if key_id is "" then
            give back {ok: no, error: "key id must not be empty", ring: ring}
        end
        if rk_find(ring, key_id).ok is yes then
            give back {ok: no, error: "duplicate key id: " + key_id, ring: ring}
        end
        if not is_text(secret_hex) or length(secret_hex) < 32 then
            give back {ok: no, error: "secret must be at least 16 hex bytes", ring: ring}
        end
        set ra_key to rk_key_record(key_id, secret_hex, "active", rk_now_or(now, 0), "")
        set ra_keys to []
        for each ra_existing in ring.keys
            set ra_updated to ra_existing
            if ra_existing.status is "active" then
                set ra_updated to rk_with_status(ra_existing, "retiring")
            end
            append("ra_keys", ra_updated)
        end
        append("ra_keys", ra_key)
        give back {ok: yes, ring: {version: RK_VERSION, active: key_id, keys: ra_keys}, key: ra_key}
    end

    to rk_with_status(key, status)
        import RbAuthCrypto
        give back {
            id: key.id,
            secret: key.secret,
            status: status,
            created_at: key.created_at,
            activated_at: key.activated_at,
            expires_at: key.expires_at,
            rotated_from: key.rotated_from
        }
    end

    to rk_update_key(ring, key_id, updated)
        import RbAuthCrypto
        set ru_keys to []
        set ru_found to no
        for each ru_key in ring.keys
            if ru_key.id is key_id then
                append("ru_keys", updated)
                set ru_found to yes
            else
                append("ru_keys", ru_key)
            end
        end
        if ru_found is no then
            give back {ok: no, error: "unknown key: " + key_id, ring: ring}
        end
        give back {ok: yes, ring: {version: RK_VERSION, active: ring.active, keys: ru_keys}}
    end

    to rk_rotate(ring, new_id, secret_hex, now, overlap_seconds)
        import RbAuthCrypto
        set rr_now to rk_now_or(now, 0)
        if new_id is "" then
            give back {ok: no, error: "key id must not be empty", ring: ring}
        end
        if rk_find(ring, new_id).ok is yes then
            give back {ok: no, error: "duplicate key id: " + new_id, ring: ring}
        end
        if not is_text(secret_hex) or length(secret_hex) < 32 then
            give back {ok: no, error: "secret must be at least 16 hex bytes", ring: ring}
        end
        set rr_overlap to floor(overlap_seconds)
        if rr_overlap < 0 then
            set rr_overlap to 0
        end
        set rr_keys to []
        set rr_old_active to ring.active
        for each rr_key in ring.keys
            set rr_updated to rr_key
            if rr_key.id is rr_old_active then
                set rr_updated to {
                    id: rr_key.id,
                    secret: rr_key.secret,
                    status: "retiring",
                    created_at: rr_key.created_at,
                    activated_at: rr_key.activated_at,
                    expires_at: rr_now + rr_overlap,
                    rotated_from: rr_key.rotated_from
                }
            end
            append("rr_keys", rr_updated)
        end
        set rr_new to rk_key_record(new_id, secret_hex, "active", rr_now, rr_old_active)
        append("rr_keys", rr_new)
        give back {ok: yes, ring: {version: RK_VERSION, active: new_id, keys: rr_keys}, key: rr_new, previous: rr_old_active}
    end

    to rk_activate(ring, key_id)
        import RbAuthCrypto
        set ra_found to rk_find(ring, key_id)
        if ra_found.ok is no then
            give back {ok: no, error: ra_found.error, ring: ring}
        end
        if ra_found.key.status is "revoked" then
            give back {ok: no, error: "cannot activate a revoked key", ring: ring}
        end
        set ra_keys to []
        for each ra_key in ring.keys
            if ra_key.id is key_id then
                append("ra_keys", rk_with_status(ra_key, "active"))
            else if ra_key.id is ring.active then
                append("ra_keys", rk_with_status(ra_key, "retiring"))
            else
                append("ra_keys", ra_key)
            end
        end
        give back {ok: yes, ring: {version: RK_VERSION, active: key_id, keys: ra_keys}}
    end

    to rk_retire(ring, key_id, now, grace_seconds)
        import RbAuthCrypto
        set rt_found to rk_find(ring, key_id)
        if rt_found.ok is no then
            give back {ok: no, error: rt_found.error, ring: ring}
        end
        if key_id is ring.active then
            give back {ok: no, error: "cannot retire the active key", ring: ring}
        end
        set rt_grace to floor(grace_seconds)
        if rt_grace < 0 then
            set rt_grace to 0
        end
        set rt_key to rk_with_status(rt_found.key, "retiring")
        set rt_key to {
            id: rt_key.id,
            secret: rt_key.secret,
            status: rt_key.status,
            created_at: rt_key.created_at,
            activated_at: rt_key.activated_at,
            expires_at: rk_now_or(now, 0) + rt_grace,
            rotated_from: rt_key.rotated_from
        }
        give back rk_update_key(ring, key_id, rt_key)
    end

    to rk_revoke(ring, key_id, now)
        import RbAuthCrypto
        set rv_found to rk_find(ring, key_id)
        if rv_found.ok is no then
            give back {ok: no, error: rv_found.error, ring: ring}
        end
        set rv_key to rk_with_status(rv_found.key, "revoked")
        set rv_key to {
            id: rv_key.id,
            secret: rv_key.secret,
            status: rv_key.status,
            created_at: rv_key.created_at,
            activated_at: rv_key.activated_at,
            expires_at: rk_now_or(now, 0),
            rotated_from: rv_key.rotated_from
        }
        set rv_result to rk_update_key(ring, key_id, rv_key)
        if rv_result.ok is yes and ring.active is key_id then
            give back {ok: yes, ring: {version: RK_VERSION, active: "", keys: rv_result.ring.keys}, key: rv_key}
        end
        give back rv_result
    end

    to rk_remove(ring, key_id)
        import RbAuthCrypto
        set rm_found to rk_find(ring, key_id)
        if rm_found.ok is no then
            give back {ok: no, error: rm_found.error, ring: ring}
        end
        set rm_keys to []
        for each rm_key in ring.keys
            if rm_key.id is not key_id then
                append("rm_keys", rm_key)
            end
        end
        set rm_active to ring.active
        if rm_active is key_id then
            set rm_active to ""
        end
        give back {ok: yes, ring: {version: RK_VERSION, active: rm_active, keys: rm_keys}}
    end

    to rk_prune(ring, now)
        import RbAuthCrypto
        set rp_now to rk_now_or(now, 0)
        set rp_keys to []
        set rp_removed to 0
        for each rp_key in ring.keys
            set rp_keep to yes
            if rp_key.id is not ring.active then
                if rp_key.status is "revoked" then
                    set rp_keep to no
                else if rp_key.expires_at > 0 and rp_key.expires_at <= rp_now then
                    set rp_keep to no
                end
            end
            if rp_keep is yes then
                append("rp_keys", rp_key)
            else
                set rp_removed to rp_removed + 1
            end
        end
        give back {ok: yes, ring: {version: RK_VERSION, active: ring.active, keys: rp_keys}, removed: rp_removed}
    end

    to rk_key_ids(ring)
        import RbAuthCrypto
        set ri_ids to []
        for each ri_key in ring.keys
            append("ri_ids", ri_key.id)
        end
        give back ri_ids
    end

    to rk_verify_key(key, now)
        import RbAuthCrypto
        if key.status is "revoked" then
            give back {ok: no, valid: no, reason: "key revoked"}
        end
        if key.expires_at > 0 and rk_now_or(now, 0) >= key.expires_at then
            give back {ok: no, valid: no, reason: "key expired"}
        end
        give back {ok: yes, valid: yes, reason: "key active"}
    end

    to rk_canonical(kid, issued_at, message)
        import RbAuthCrypto
        give back RK_TOKEN_PREFIX + "|" + kid + "|" + to_text(issued_at) + "|" + message
    end

    to rk_mac(secret_hex, canonical)
        import RbAuthCrypto
        give back RbAuthCrypto.rc_hmac_sha256_hex(hex.decode(secret_hex), bytes.from_text(canonical))
    end

    to rk_sign_with(ring, key_id, message, now)
        import RbAuthCrypto
        set rs_found to rk_find(ring, key_id)
        if rs_found.ok is no then
            give back {ok: no, error: rs_found.error}
        end
        if rs_found.key.status is not "active" then
            give back {ok: no, error: "key is not active: " + key_id}
        end
        set rs_issued to rk_now_or(now, 0)
        set rs_canonical to rk_canonical(key_id, rs_issued, message)
        give back {
            ok: yes,
            token: RK_TOKEN_PREFIX + "." + key_id + "." + to_text(rs_issued) + "." + rk_mac(rs_found.key.secret, rs_canonical),
            kid: key_id,
            issued_at: rs_issued
        }
    end

    to rk_sign(ring, message, now)
        import RbAuthCrypto
        set rs_active to rk_active(ring)
        if rs_active.ok is no then
            give back {ok: no, error: rs_active.error}
        end
        give back rk_sign_with(ring, rs_active.key.id, message, now)
    end

    to rk_verify(ring, token, message, now, max_age_seconds)
        import RbAuthCrypto
        if not is_text(token) then
            give back {ok: no, valid: no, reason: "token is not text"}
        end
        set rv_parts to split(token, ".")
        if length(rv_parts) is not 4 then
            give back {ok: no, valid: no, reason: "malformed token"}
        end
        if rv_parts[0] is not RK_TOKEN_PREFIX then
            give back {ok: no, valid: no, reason: "unknown token prefix"}
        end
        set rv_kid to rv_parts[1]
        set rv_issued to 0
        try
            set rv_issued to to_number(rv_parts[2])
        catch rv_error
            give back {ok: no, valid: no, reason: "malformed timestamp"}
        end
        set rv_found to rk_find(ring, rv_kid)
        if rv_found.ok is no then
            give back {ok: no, valid: no, reason: "unknown key"}
        end
        set rv_key_check to rk_verify_key(rv_found.key, now)
        if rv_key_check.valid is no then
            give back {ok: no, valid: no, reason: rv_key_check.reason}
        end
        set rv_expected to rk_mac(rv_found.key.secret, rk_canonical(rv_kid, rv_issued, message))
        if not RbAuthCrypto.rc_constant_time_equal(bytes.from_text(rv_expected), bytes.from_text(rv_parts[3])) then
            give back {ok: no, valid: no, reason: "signature mismatch"}
        end
        if is_number(max_age_seconds) and max_age_seconds > 0 then
            set rv_age to rk_now_or(now, 0) - rv_issued
            if rv_age > max_age_seconds then
                give back {ok: no, valid: no, reason: "token expired"}
            end
            if rv_age < 0 then
                give back {ok: no, valid: no, reason: "token issued in the future"}
            end
        end
        give back {ok: yes, valid: yes, reason: "signature valid", kid: rv_kid, issued_at: rv_issued}
    end

    to rk_check(ring, token, message, now, max_age_seconds)
        import RbAuthCrypto
        give back rk_verify(ring, token, message, now, max_age_seconds).valid
    end

    to rk_to_json(ring)
        import RbAuthCrypto
        give back json.stringify(ring)
    end

    to rk_from_json(text_value)
        import RbAuthCrypto
        try
            give back {ok: yes, ring: json.parse(text_value)}
        catch rj_error
            give back {ok: no, error: "invalid key ring json"}
        end
    end

    export all
end
