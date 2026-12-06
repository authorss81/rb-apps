// BoreAuth ports the optional bore client/server authentication challenge.
//
// The server hashes the configured secret once, uses that digest as an
// HMAC-SHA256 key, and sends a fresh UUID challenge on every control or accept
// stream.  A client proves possession of the secret by returning the lowercase
// hexadecimal HMAC of the canonical challenge text.  The plaintext secret is
// never stored in the authenticator record.
import BoreText
module BoreAuth
    constant BA_KEY_BYTES to 32
    constant BA_BLOCK_BYTES to 64
    to sha256_bytes(bsb_data)
        import BoreText
        set bsb_hex to ""
        try
            set bsb_hex to hash.sha256(bsb_data)
        catch error
            give back []
        end
        set bsb_bytes to []
        try
            set bsb_bytes to hex.decode(bsb_hex)
        catch error
            give back []
        end
        give back bsb_bytes
    end
    to hmac_sha256(bhm_key, bhm_message)
        import BoreText
        if not is_list(bhm_key) then
            set bhm_key to []
        end
        if not is_list(bhm_message) then
            set bhm_message to []
        end
        set bhm_key_ok to bhm_key
        if length(bhm_key_ok) > BA_BLOCK_BYTES then
            set bhm_key_ok to sha256_bytes(bhm_key_ok)
        end
        while length(bhm_key_ok) < BA_BLOCK_BYTES
            set bhm_key_ok to push(bhm_key_ok, 0)
        end
        set bhm_inner_pad to []
        set bhm_outer_pad to []
        set bhm_i to 0
        while bhm_i < BA_BLOCK_BYTES
            set bhm_inner_pad to push(bhm_inner_pad, xor_byte(bhm_key_ok[bhm_i], 54))
            set bhm_outer_pad to push(bhm_outer_pad, xor_byte(bhm_key_ok[bhm_i], 92))
            set bhm_i to bhm_i + 1
        end
        set bhm_inner_hash to sha256_bytes(chain(bhm_inner_pad, bhm_message))
        give back sha256_bytes(chain(bhm_outer_pad, bhm_inner_hash))
    end
    to xor_byte(bxb_left, bxb_right)
        import BoreText
        // Redblue has no bitwise operators; rebuild XOR from base-2 digits.
        set bxb_a to floor(bxb_left) % 256
        set bxb_b to floor(bxb_right) % 256
        set bxb_result to 0
        set bxb_place to 1
        while bxb_a > 0 or bxb_b > 0
            set bxb_a_bit to bxb_a % 2
            set bxb_b_bit to bxb_b % 2
            if bxb_a_bit is not bxb_b_bit then
                set bxb_result to bxb_result + bxb_place
            end
            set bxb_a to floor(bxb_a / 2)
            set bxb_b to floor(bxb_b / 2)
            set bxb_place to bxb_place * 2
        end
        give back bxb_result
    end
    to hmac_sha256_text(bht_key_text, bht_message_text)
        import BoreText
        give back hmac_sha256(bytes.from_text(bht_key_text), bytes.from_text(bht_message_text))
    end
    to new_authenticator(bna_secret)
        import BoreText
        if not is_text(bna_secret) then
            give back {ok: no, authenticator: nothing, message: "secret must be text"}
        end
        set bna_key to sha256_bytes(bytes.from_text(bna_secret))
        if length(bna_key) is not BA_KEY_BYTES then
            give back {ok: no, authenticator: nothing, message: "cannot hash secret"}
        end
        give back {ok: yes, authenticator: {key: bna_key, key_bytes: length(bna_key), configured: yes}, message: ""}
    end
    to answer(baa_authenticator, baa_challenge)
        import BoreText
        if not is_record(baa_authenticator) then
            give back ""
        end
        if not is_text(baa_challenge) then
            give back ""
        end
        set baa_canonical to lowercase(baa_challenge)
        set baa_tag to hmac_sha256(baa_authenticator.key, bytes.from_text(baa_canonical))
        set baa_hex to ""
        try
            set baa_hex to hex.encode(baa_tag)
        catch error
            give back ""
        end
        give back lowercase(baa_hex)
    end
    to constant_time_equal(cte_left, cte_right)
        import BoreText
        if not is_text(cte_left) or not is_text(cte_right) then
            give back no
        end
        if length(cte_left) is not length(cte_right) then
            give back no
        end
        set cte_diff to 0
        set cte_i to 0
        while cte_i < length(cte_left)
            if BoreText.char_at(cte_left, cte_i) is not BoreText.char_at(cte_right, cte_i) then
                set cte_diff to cte_diff + 1
            end
            set cte_i to cte_i + 1
        end
        give back cte_diff is 0
    end
    to validate(bva_authenticator, bva_challenge, bva_tag)
        import BoreText
        if not is_record(bva_authenticator) then
            give back no
        end
        if not is_text(bva_tag) then
            give back no
        end
        if length(bva_tag) is not 64 then
            give back no
        end
        if BoreText.is_hex_text(bva_tag) is no then
            give back no
        end
        set bva_expected to answer(bva_authenticator, bva_challenge)
        if bva_expected is "" then
            give back no
        end
        give back constant_time_equal(lowercase(bva_expected), lowercase(bva_tag))
    end
end
