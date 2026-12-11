// RbAuthCrypto contains the cryptographic building blocks used by rb-auth.
//
// Redblue exposes SHA-256 and SHA-512 but not BLAKE2b, HMAC, or Argon2.  The
// implementations below are dependency-free ports of the public specifications:
//   * BLAKE2b  - RFC 7693
//   * Argon2   - RFC 9106 (Argon2d, Argon2i, Argon2id, version 19)
//   * HMAC     - RFC 2104 with SHA-256 as the hash function
//
// Redblue numbers are IEEE-754 doubles, so 64-bit words are represented as four
// base-2^16 little-endian limbs.  All arithmetic in this file stays exact by
// operating on the limbs instead of the whole 64-bit value.
module RbAuthCrypto
    constant RC_IV to [
        [51464, 62396, 58983, 27145],
        [42811, 33994, 44677, 47975],
        [63531, 65172, 62322, 15470],
        [14065, 24349, 62778, 42319],
        [33489, 44518, 21119, 20750],
        [27679, 11070, 26764, 39685],
        [48491, 64321, 55723, 8067],
        [8569, 4990, 52505, 23520]
    ]
    constant RC_ARGON2_MIN_TIME to 1
    constant RC_ARGON2_MAX_TIME to 64
    constant RC_ARGON2_MIN_MEMORY to 8
    constant RC_ARGON2_MAX_MEMORY to 262144
    constant RC_ARGON2_MIN_PARALLELISM to 1
    constant RC_ARGON2_MAX_PARALLELISM to 16
    constant RC_ARGON2_MIN_HASH to 4
    constant RC_ARGON2_MAX_HASH to 1024
    constant RC_ARGON2_MIN_SALT to 8
    constant RC_ARGON2_MAX_SALT to 64
    constant RC_PHC_MAX_LENGTH to 512
    constant RC_SIGMA to [
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
        [14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3],
        [11, 8, 12, 0, 5, 2, 15, 13, 10, 14, 3, 6, 7, 1, 9, 4],
        [7, 9, 3, 1, 13, 12, 11, 14, 2, 6, 5, 10, 4, 0, 15, 8],
        [9, 0, 5, 7, 2, 4, 10, 15, 14, 1, 11, 12, 6, 8, 3, 13],
        [2, 12, 6, 10, 0, 11, 8, 3, 4, 13, 7, 5, 15, 14, 1, 9],
        [12, 5, 1, 15, 14, 13, 4, 10, 0, 7, 6, 3, 9, 2, 8, 11],
        [13, 11, 7, 14, 12, 1, 3, 9, 5, 0, 15, 4, 8, 6, 2, 10],
        [6, 15, 14, 9, 11, 3, 0, 8, 12, 2, 13, 7, 1, 4, 10, 5],
        [10, 2, 8, 4, 7, 6, 1, 5, 15, 11, 9, 14, 3, 12, 13, 0],
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
        [14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3]
    ]
    constant RC_XOR_TABLE to [
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
        1, 0, 3, 2, 5, 4, 7, 6, 9, 8, 11, 10, 13, 12, 15, 14,
        2, 3, 0, 1, 6, 7, 4, 5, 10, 11, 8, 9, 14, 15, 12, 13,
        3, 2, 1, 0, 7, 6, 5, 4, 11, 10, 9, 8, 15, 14, 13, 12,
        4, 5, 6, 7, 0, 1, 2, 3, 12, 13, 14, 15, 8, 9, 10, 11,
        5, 4, 7, 6, 1, 0, 3, 2, 13, 12, 15, 14, 9, 8, 11, 10,
        6, 7, 4, 5, 2, 3, 0, 1, 14, 15, 12, 13, 10, 11, 8, 9,
        7, 6, 5, 4, 3, 2, 1, 0, 15, 14, 13, 12, 11, 10, 9, 8,
        8, 9, 10, 11, 12, 13, 14, 15, 0, 1, 2, 3, 4, 5, 6, 7,
        9, 8, 11, 10, 13, 12, 15, 14, 1, 0, 3, 2, 5, 4, 7, 6,
        10, 11, 8, 9, 14, 15, 12, 13, 2, 3, 0, 1, 6, 7, 4, 5,
        11, 10, 9, 8, 15, 14, 13, 12, 3, 2, 1, 0, 7, 6, 5, 4,
        12, 13, 14, 15, 8, 9, 10, 11, 4, 5, 6, 7, 0, 1, 2, 3,
        13, 12, 15, 14, 9, 8, 11, 10, 5, 4, 7, 6, 1, 0, 3, 2,
        14, 15, 12, 13, 10, 11, 8, 9, 6, 7, 4, 5, 2, 3, 0, 1,
        15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0
    ]
    constant RC_ROW_INDEXES to [
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
        [16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31],
        [32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47],
        [48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63],
        [64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79],
        [80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 95],
        [96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111],
        [112, 113, 114, 115, 116, 117, 118, 119, 120, 121, 122, 123, 124, 125, 126, 127]
    ]
    constant RC_COL_INDEXES to [
        [0, 1, 16, 17, 32, 33, 48, 49, 64, 65, 80, 81, 96, 97, 112, 113],
        [2, 3, 18, 19, 34, 35, 50, 51, 66, 67, 82, 83, 98, 99, 114, 115],
        [4, 5, 20, 21, 36, 37, 52, 53, 68, 69, 84, 85, 100, 101, 116, 117],
        [6, 7, 22, 23, 38, 39, 54, 55, 70, 71, 86, 87, 102, 103, 118, 119],
        [8, 9, 24, 25, 40, 41, 56, 57, 72, 73, 88, 89, 104, 105, 120, 121],
        [10, 11, 26, 27, 42, 43, 58, 59, 74, 75, 90, 91, 106, 107, 122, 123],
        [12, 13, 28, 29, 44, 45, 60, 61, 76, 77, 92, 93, 108, 109, 124, 125],
        [14, 15, 30, 31, 46, 47, 62, 63, 78, 79, 94, 95, 110, 111, 126, 127]
    ]

    // ---- byte and list helpers ------------------------------------------------

    to rc_byte_slice(items, start, count)
        set rs_out to []
        set rs_i to start
        set rs_stop to start + count
        while rs_i < rs_stop
            append("rs_out", items[rs_i])
            set rs_i to rs_i + 1
        end
        give back rs_out
    end

    to rc_zeros(count)
        set rz_out to []
        set rz_i to 0
        while rz_i < count
            append("rz_out", 0)
            set rz_i to rz_i + 1
        end
        give back rz_out
    end

    to rc_list_with(items, index, value)
        set rl_out to []
        set rl_i to 0
        while rl_i < length(items)
            if rl_i is index then
                append("rl_out", value)
            else
                append("rl_out", items[rl_i])
            end
            set rl_i to rl_i + 1
        end
        give back rl_out
    end

    to rc_replace4(items, ia, va, ib, vb, ic, vc, id, vd)
        // The callers always pass four increasing indexes, so rebuild the list
        // from slices instead of testing every position four times.
        set rq_out to rc_byte_slice(items, 0, ia)
        append("rq_out", va)
        set rq_out to chain(rq_out, rc_byte_slice(items, ia + 1, ib - ia - 1))
        append("rq_out", vb)
        set rq_out to chain(rq_out, rc_byte_slice(items, ib + 1, ic - ib - 1))
        append("rq_out", vc)
        set rq_out to chain(rq_out, rc_byte_slice(items, ic + 1, id - ic - 1))
        append("rq_out", vd)
        set rq_out to chain(rq_out, rc_byte_slice(items, id + 1, length(items) - id - 1))
        give back rq_out
    end

    to rc_equal_bytes(left, right)
        if length(left) is not length(right) then
            give back no
        end
        set re_diff to 0
        set re_i to 0
        while re_i < length(left)
            if left[re_i] is not right[re_i] then
                set re_diff to re_diff + 1
            end
            set re_i to re_i + 1
        end
        give back re_diff is 0
    end

    to rc_xor_table()
        give back RC_XOR_TABLE
    end

    to rc_xor16(left, right, table)
        set r6_out to 0
        set r6_bit to 1
        set r6_a to left
        set r6_b to right
        set r6_i to 0
        while r6_i < 4
            set r6_out to r6_out + table[(r6_a mod 16) * 16 + (r6_b mod 16)] * r6_bit
            set r6_a to floor(r6_a / 16)
            set r6_b to floor(r6_b / 16)
            set r6_bit to r6_bit * 16
            set r6_i to r6_i + 1
        end
        give back r6_out
    end

    to rc_xor_limb(left, right, table)
        set rl_v0 to table[(left mod 16) * 16 + (right mod 16)]
        set rl_v1 to table[(floor(left / 16) mod 16) * 16 + (floor(right / 16) mod 16)]
        set rl_v2 to table[(floor(left / 256) mod 16) * 16 + (floor(right / 256) mod 16)]
        set rl_v3 to table[(floor(left / 4096) mod 16) * 16 + (floor(right / 4096) mod 16)]
        give back rl_v0 + rl_v1 * 16 + rl_v2 * 256 + rl_v3 * 4096
    end

    to rc_xor_word(left, right, table)
        give back [
            rc_xor_limb(left[0], right[0], table),
            rc_xor_limb(left[1], right[1], table),
            rc_xor_limb(left[2], right[2], table),
            rc_xor_limb(left[3], right[3], table)
        ]
    end

    to rc_add_word(left, right)
        set ra_s0 to left[0] + right[0]
        set ra_s1 to left[1] + right[1] + floor(ra_s0 / 65536)
        set ra_s2 to left[2] + right[2] + floor(ra_s1 / 65536)
        set ra_s3 to left[3] + right[3] + floor(ra_s2 / 65536)
        give back [ra_s0 mod 65536, ra_s1 mod 65536, ra_s2 mod 65536, ra_s3 mod 65536]
    end

    to rc_rotr_word(word, amount)
        set rr_shift to amount mod 64
        // BLAKE2b and Argon2 only rotate by these fixed amounts.  Handling
        // them directly avoids the per-limb shift loops in the hot path.
        if rr_shift is 32 then
            give back [word[2], word[3], word[0], word[1]]
        end
        if rr_shift is 16 then
            give back [word[1], word[2], word[3], word[0]]
        end
        if rr_shift is 24 then
            give back [
                floor(word[1] / 256) + (word[2] mod 256) * 256,
                floor(word[2] / 256) + (word[3] mod 256) * 256,
                floor(word[3] / 256) + (word[0] mod 256) * 256,
                floor(word[0] / 256) + (word[1] mod 256) * 256
            ]
        end
        if rr_shift is 63 then
            give back [
                (word[0] * 2) mod 65536 + floor(word[3] / 32768),
                (word[1] * 2) mod 65536 + floor(word[0] / 32768),
                (word[2] * 2) mod 65536 + floor(word[1] / 32768),
                (word[3] * 2) mod 65536 + floor(word[2] / 32768)
            ]
        end
        if rr_shift is 0 then
            give back [word[0], word[1], word[2], word[3]]
        end
        set rr_limb_shift to floor(rr_shift / 16)
        set rr_bit_shift to rr_shift mod 16
        set rr_divisor to 1
        set rr_multiplier to 1
        set rr_j to 0
        while rr_j < rr_bit_shift
            set rr_divisor to rr_divisor * 2
            set rr_j to rr_j + 1
        end
        set rr_j to 0
        while rr_j < 16 - rr_bit_shift
            set rr_multiplier to rr_multiplier * 2
            set rr_j to rr_j + 1
        end
        set rr_out to []
        set rr_i to 0
        while rr_i < 4
            set rr_low to word[(rr_i + rr_limb_shift) mod 4]
            set rr_high to word[(rr_i + rr_limb_shift + 1) mod 4]
            append("rr_out", (floor(rr_low / rr_divisor) + (rr_high mod rr_divisor) * rr_multiplier) mod 65536)
            set rr_i to rr_i + 1
        end
        give back rr_out
    end

    to rc_mul32_limbs(left, right)
        set rm_a0 to left[0]
        set rm_a1 to left[1]
        set rm_b0 to right[0]
        set rm_b1 to right[1]
        set rm_p0 to rm_a0 * rm_b0
        set rm_p1 to rm_a1 * rm_b0 + rm_a0 * rm_b1 + floor(rm_p0 / 65536)
        set rm_p2 to rm_a1 * rm_b1 + floor(rm_p1 / 65536)
        set rm_p3 to floor(rm_p2 / 65536)
        give back [rm_p0 mod 65536, rm_p1 mod 65536, rm_p2 mod 65536, rm_p3 mod 65536]
    end

    to rc_mul32_high(left, right)
        set rh_product to rc_mul32_limbs(left, right)
        give back rh_product[2] + rh_product[3] * 65536
    end

    to rc_word_from_bytes(bytes, offset)
        set rwb_out to []
        set rwb_i to 0
        while rwb_i < 4
            set rwb_pos to offset + rwb_i * 2
            append("rwb_out", bytes[rwb_pos] + bytes[rwb_pos + 1] * 256)
            set rwb_i to rwb_i + 1
        end
        give back rwb_out
    end

    to rc_word_to_bytes(word)
        give back [
            word[0] mod 256, floor(word[0] / 256) mod 256,
            word[1] mod 256, floor(word[1] / 256) mod 256,
            word[2] mod 256, floor(word[2] / 256) mod 256,
            word[3] mod 256, floor(word[3] / 256) mod 256
        ]
    end

    to rc_le32(value)
        set rl_value to value mod 4294967296
        give back [rl_value mod 256, floor(rl_value / 256) mod 256, floor(rl_value / 65536) mod 256, floor(rl_value / 16777216) mod 256]
    end

    to rc_le64(value)
        set rl_value to value
        set rl_out to []
        set rl_i to 0
        while rl_i < 8
            append("rl_out", rl_value mod 256)
            set rl_value to floor(rl_value / 256)
            set rl_i to rl_i + 1
        end
        give back rl_out
    end

    // ---- BLAKE2b --------------------------------------------------------------

    to rc_blake_g(v, a, b, c, d, x, y, table)
        set rg_va to rc_add_word(rc_add_word(v[a], v[b]), x)
        set rg_vd to rc_rotr_word(rc_xor_word(v[d], rg_va, table), 32)
        set rg_vc to rc_add_word(v[c], rg_vd)
        set rg_vb to rc_rotr_word(rc_xor_word(v[b], rg_vc, table), 24)
        set rg_va to rc_add_word(rc_add_word(rg_va, rg_vb), y)
        set rg_vd to rc_rotr_word(rc_xor_word(rg_vd, rg_va, table), 16)
        set rg_vc to rc_add_word(rg_vc, rg_vd)
        set rg_vb to rc_rotr_word(rc_xor_word(rg_vb, rg_vc, table), 63)
        give back rc_replace4(v, a, rg_va, b, rg_vb, c, rg_vc, d, rg_vd)
    end

    to rc_blake2b_compress(state, block, counter, last, table)
        set rb_v to []
        set rb_i to 0
        while rb_i < 8
            append("rb_v", state[rb_i])
            set rb_i to rb_i + 1
        end
        set rb_i to 0
        while rb_i < 8
            append("rb_v", RC_IV[rb_i])
            set rb_i to rb_i + 1
        end
        set rb_counter_word to [counter mod 65536, floor(counter / 65536) mod 65536, floor(counter / 4294967296) mod 65536, floor(counter / 281474976710656) mod 65536]
        set rb_v to rc_list_with(rb_v, 12, rc_xor_word(rb_v[12], rb_counter_word, table))
        if last is yes then
            set rb_v to rc_list_with(rb_v, 14, rc_xor_word(rb_v[14], [65535, 65535, 65535, 65535], table))
        end
        set rb_m to []
        set rb_i to 0
        while rb_i < 16
            append("rb_m", rc_word_from_bytes(block, rb_i * 8))
            set rb_i to rb_i + 1
        end
        set rb_round to 0
        while rb_round < 12
            set rb_s to RC_SIGMA[rb_round]
            set rb_v to rc_blake_g(rb_v, 0, 4, 8, 12, rb_m[rb_s[0]], rb_m[rb_s[1]], table)
            set rb_v to rc_blake_g(rb_v, 1, 5, 9, 13, rb_m[rb_s[2]], rb_m[rb_s[3]], table)
            set rb_v to rc_blake_g(rb_v, 2, 6, 10, 14, rb_m[rb_s[4]], rb_m[rb_s[5]], table)
            set rb_v to rc_blake_g(rb_v, 3, 7, 11, 15, rb_m[rb_s[6]], rb_m[rb_s[7]], table)
            set rb_v to rc_blake_g(rb_v, 0, 5, 10, 15, rb_m[rb_s[8]], rb_m[rb_s[9]], table)
            set rb_v to rc_blake_g(rb_v, 1, 6, 11, 12, rb_m[rb_s[10]], rb_m[rb_s[11]], table)
            set rb_v to rc_blake_g(rb_v, 2, 7, 8, 13, rb_m[rb_s[12]], rb_m[rb_s[13]], table)
            set rb_v to rc_blake_g(rb_v, 3, 4, 9, 14, rb_m[rb_s[14]], rb_m[rb_s[15]], table)
            set rb_round to rb_round + 1
        end
        set rb_out to []
        set rb_i to 0
        while rb_i < 8
            append("rb_out", rc_xor_word(state[rb_i], rc_xor_word(rb_v[rb_i], rb_v[rb_i + 8], table), table))
            set rb_i to rb_i + 1
        end
        give back rb_out
    end

    to rc_blake2b_initial(output_length)
        set ri_out to []
        set ri_i to 0
        while ri_i < 8
            append("ri_out", RC_IV[ri_i])
            set ri_i to ri_i + 1
        end
        set ri_param to [output_length mod 65536, 257, 0, 0]
        set ri_out to rc_list_with(ri_out, 0, rc_xor_word(ri_out[0], ri_param, rc_xor_table()))
        give back ri_out
    end

    to rc_blake2b(data, output_length)
        set rk_table to rc_xor_table()
        set rk_state to rc_blake2b_initial(output_length)
        set rk_offset to 0
        set rk_remaining to length(data)
        if rk_remaining is 0 then
            set rk_state to rc_blake2b_compress(rk_state, rc_zeros(128), 0, yes, rk_table)
        else
            while rk_remaining > 128
                set rk_block to rc_byte_slice(data, rk_offset, 128)
                set rk_offset to rk_offset + 128
                set rk_remaining to rk_remaining - 128
                set rk_state to rc_blake2b_compress(rk_state, rk_block, rk_offset, no, rk_table)
            end
            set rk_block to rc_byte_slice(data, rk_offset, rk_remaining)
            set rk_block to chain(rk_block, rc_zeros(128 - rk_remaining))
            set rk_state to rc_blake2b_compress(rk_state, rk_block, length(data), yes, rk_table)
        end
        set rk_bytes to []
        set rk_i to 0
        while rk_i < 8
            set rk_bytes to chain(rk_bytes, rc_word_to_bytes(rk_state[rk_i]))
            set rk_i to rk_i + 1
        end
        give back rc_byte_slice(rk_bytes, 0, output_length)
    end

    to rc_blake2b_hex(data, output_length)
        give back hex.encode(rc_blake2b(data, output_length))
    end

    // ---- Argon2 ---------------------------------------------------------------

    to rc_hash_prime(input, output_length)
        set rh_prefix to rc_le32(output_length)
        if output_length <= 64 then
            give back rc_blake2b(chain(rh_prefix, input), output_length)
        end
        set rh_block_count to floor((output_length + 31) / 32) - 2
        set rh_last_length to output_length - 32 * rh_block_count
        set rh_value to rc_blake2b(chain(rh_prefix, input), 64)
        set rh_out to rc_byte_slice(rh_value, 0, 32)
        set rh_i to 1
        while rh_i < rh_block_count
            set rh_value to rc_blake2b(rh_value, 64)
            set rh_out to chain(rh_out, rc_byte_slice(rh_value, 0, 32))
            set rh_i to rh_i + 1
        end
        set rh_value to rc_blake2b(rh_value, rh_last_length)
        give back chain(rh_out, rh_value)
    end

    to rc_blamka(left, right)
        set rb_product to rc_mul32_limbs(left, right)
        set rb_doubled to []
        set rb_carry to 0
        set rb_i to 0
        while rb_i < 4
            set rb_value to rb_product[rb_i] * 2 + rb_carry
            append("rb_doubled", rb_value mod 65536)
            set rb_carry to floor(rb_value / 65536)
            set rb_i to rb_i + 1
        end
        give back rc_add_word(rc_add_word(left, right), rb_doubled)
    end

    to rc_argon_g(v, a, b, c, d, table)
        set ag_va to rc_blamka(v[a], v[b])
        set ag_vd to rc_rotr_word(rc_xor_word(v[d], ag_va, table), 32)
        set ag_vc to rc_blamka(v[c], ag_vd)
        set ag_vb to rc_rotr_word(rc_xor_word(v[b], ag_vc, table), 24)
        set ag_va to rc_blamka(ag_va, ag_vb)
        set ag_vd to rc_rotr_word(rc_xor_word(ag_vd, ag_va, table), 16)
        set ag_vc to rc_blamka(ag_vc, ag_vd)
        set ag_vb to rc_rotr_word(rc_xor_word(ag_vb, ag_vc, table), 63)
        give back rc_replace4(v, a, ag_va, b, ag_vb, c, ag_vc, d, ag_vd)
    end

    to rc_argon_round(v, indexes, table)
        set ar_v to v
        set ar_v to rc_argon_g(ar_v, indexes[0], indexes[4], indexes[8], indexes[12], table)
        set ar_v to rc_argon_g(ar_v, indexes[1], indexes[5], indexes[9], indexes[13], table)
        set ar_v to rc_argon_g(ar_v, indexes[2], indexes[6], indexes[10], indexes[14], table)
        set ar_v to rc_argon_g(ar_v, indexes[3], indexes[7], indexes[11], indexes[15], table)
        set ar_v to rc_argon_g(ar_v, indexes[0], indexes[5], indexes[10], indexes[15], table)
        set ar_v to rc_argon_g(ar_v, indexes[1], indexes[6], indexes[11], indexes[12], table)
        set ar_v to rc_argon_g(ar_v, indexes[2], indexes[7], indexes[8], indexes[13], table)
        set ar_v to rc_argon_g(ar_v, indexes[3], indexes[4], indexes[9], indexes[14], table)
        give back ar_v
    end

    to rc_argon_fill_block(previous, reference, old_block, with_xor)
        set rf_table to rc_xor_table()
        set rf_r to []
        set rf_i to 0
        while rf_i < 128
            append("rf_r", rc_xor_word(previous[rf_i], reference[rf_i], rf_table))
            set rf_i to rf_i + 1
        end
        set rf_z to []
        for each rf_word in rf_r
            append("rf_z", rf_word)
        end
        set rf_row to 0
        while rf_row < 8
            set rf_r to rc_argon_round(rf_r, RC_ROW_INDEXES[rf_row], rf_table)
            set rf_row to rf_row + 1
        end
        set rf_row to 0
        while rf_row < 8
            set rf_r to rc_argon_round(rf_r, RC_COL_INDEXES[rf_row], rf_table)
            set rf_row to rf_row + 1
        end
        set rf_out to []
        set rf_i to 0
        while rf_i < 128
            set rf_word to rc_xor_word(rf_r[rf_i], rf_z[rf_i], rf_table)
            if with_xor is yes then
                set rf_word to rc_xor_word(rf_word, old_block[rf_i], rf_table)
            end
            append("rf_out", rf_word)
            set rf_i to rf_i + 1
        end
        give back rf_out
    end

    to rc_argon_block_bytes(block)
        set rb_out to []
        for each rb_word in block
            set rb_out to chain(rb_out, rc_word_to_bytes(rb_word))
        end
        give back rb_out
    end

    to rc_argon_block_from_bytes(bytes)
        set rb_out to []
        set rb_i to 0
        while rb_i < 128
            append("rb_out", rc_word_from_bytes(bytes, rb_i * 8))
            set rb_i to rb_i + 1
        end
        give back rb_out
    end

    to rc_argon_initial_hash(password, salt, secret, associated, time_cost, memory_cost, parallelism, hash_length, kind)
        set ih_input to []
        set ih_input to chain(ih_input, rc_le32(parallelism))
        set ih_input to chain(ih_input, rc_le32(hash_length))
        set ih_input to chain(ih_input, rc_le32(memory_cost))
        set ih_input to chain(ih_input, rc_le32(time_cost))
        set ih_input to chain(ih_input, rc_le32(19))
        set ih_input to chain(ih_input, rc_le32(kind))
        set ih_input to chain(ih_input, rc_le32(length(password)))
        set ih_input to chain(ih_input, password)
        set ih_input to chain(ih_input, rc_le32(length(salt)))
        set ih_input to chain(ih_input, salt)
        set ih_input to chain(ih_input, rc_le32(length(secret)))
        set ih_input to chain(ih_input, secret)
        set ih_input to chain(ih_input, rc_le32(length(associated)))
        set ih_input to chain(ih_input, associated)
        give back rc_blake2b(ih_input, 64)
    end

    to rc_argon_address_block(input_block, zero_block)
        set ab_address to rc_argon_fill_block(zero_block, input_block, zero_block, no)
        give back rc_argon_fill_block(zero_block, ab_address, zero_block, no)
    end

    to rc_argon_next_addresses(input_block, zero_block)
        set na_input to rc_list_with(input_block, 6, rc_add_word(input_block[6], [1, 0, 0, 0]))
        set na_address to rc_argon_address_block(na_input, zero_block)
        give back {input: na_input, address: na_address}
    end

    to rc_u32_of_word(word)
        give back word[0] + word[1] * 65536
    end

    to rc_argon_reference_index(pass, slice, index, segment_length, lane_length, j1, same_lane)
        if pass is 0 then
            if slice is 0 then
                set ri_area to index - 1
            else
                if same_lane is yes then
                    set ri_area to slice * segment_length + index - 1
                else
                    set ri_area to slice * segment_length
                    if index is 0 then
                        set ri_area to ri_area - 1
                    end
                end
            end
        else
            if same_lane is yes then
                set ri_area to lane_length - segment_length + index - 1
            else
                set ri_area to lane_length - segment_length
                if index is 0 then
                    set ri_area to ri_area - 1
                end
            end
        end
        if ri_area < 1 then
            set ri_area to 1
        end
        set ri_square to rc_mul32_high([j1 mod 65536, floor(j1 / 65536), 0, 0], [j1 mod 65536, floor(j1 / 65536), 0, 0])
        set ri_scaled to rc_mul32_high([ri_area mod 65536, floor(ri_area / 65536) mod 65536, 0, 0], [ri_square mod 65536, floor(ri_square / 65536) mod 65536, 0, 0])
        set ri_relative to ri_area - 1 - ri_scaled
        set ri_start to 0
        if pass is not 0 then
            if slice is not 3 then
                set ri_start to (slice + 1) * segment_length
            end
        end
        give back (ri_start + ri_relative) mod lane_length
    end

    to rc_argon2_raw(password, salt, secret, associated, time_cost, memory_cost, parallelism, hash_length, kind)
        set rp_lanes to floor(parallelism)
        if rp_lanes < 1 then
            set rp_lanes to 1
        end
        set rp_passes to floor(time_cost)
        if rp_passes < 1 then
            set rp_passes to 1
        end
        set rp_memory to floor(memory_cost)
        if rp_memory < 8 * rp_lanes then
            set rp_memory to 8 * rp_lanes
        end
        set rp_memory to 4 * rp_lanes * floor(rp_memory / (4 * rp_lanes))
        set rp_lane_length to floor(rp_memory / rp_lanes)
        set rp_segment_length to floor(rp_lane_length / 4)
        set rp_h0 to rc_argon_initial_hash(password, salt, secret, associated, rp_passes, rp_memory, rp_lanes, hash_length, kind)
        set rp_memory_blocks to []
        set rp_lane to 0
        while rp_lane < rp_lanes
            set rp_lane_blocks to []
            set rp_index to 0
            while rp_index < rp_lane_length
                append("rp_lane_blocks", [])
                set rp_index to rp_index + 1
            end
            append("rp_memory_blocks", rp_lane_blocks)
            set rp_lane to rp_lane + 1
        end
        set rp_lane to 0
        while rp_lane < rp_lanes
            set rp_block_zero to rc_argon_block_from_bytes(rc_hash_prime(chain(rp_h0, rc_le32(0), rc_le32(rp_lane)), 1024))
            set rp_block_one to rc_argon_block_from_bytes(rc_hash_prime(chain(rp_h0, rc_le32(1), rc_le32(rp_lane)), 1024))
            set rp_lane_blocks to rc_list_with(rp_memory_blocks[rp_lane], 0, rp_block_zero)
            set rp_lane_blocks to rc_list_with(rp_lane_blocks, 1, rp_block_one)
            set rp_memory_blocks to rc_list_with(rp_memory_blocks, rp_lane, rp_lane_blocks)
            set rp_lane to rp_lane + 1
        end
        set rp_pass to 0
        while rp_pass < rp_passes
            set rp_slice to 0
            while rp_slice < 4
                set rp_lane to 0
                while rp_lane < rp_lanes
                    set rp_start_index to 0
                    if rp_pass is 0 and rp_slice is 0 then
                        set rp_start_index to 2
                    end
                    set rp_data_independent to no
                    if kind is 1 then
                        set rp_data_independent to yes
                    else if kind is 2 then
                        if rp_pass is 0 and rp_slice < 2 then
                            set rp_data_independent to yes
                        end
                    end
                    set rp_zero_block to []
                    set rp_i to 0
                    while rp_i < 128
                        append("rp_zero_block", [0, 0, 0, 0])
                        set rp_i to rp_i + 1
                    end
                    set rp_input_block to []
                    set rp_i to 0
                    while rp_i < 128
                        append("rp_input_block", [0, 0, 0, 0])
                        set rp_i to rp_i + 1
                    end
                    set rp_input_block to rc_list_with(rp_input_block, 0, [rp_pass, 0, 0, 0])
                    set rp_input_block to rc_list_with(rp_input_block, 1, [rp_lane, 0, 0, 0])
                    set rp_input_block to rc_list_with(rp_input_block, 2, [rp_slice, 0, 0, 0])
                    set rp_input_block to rc_list_with(rp_input_block, 3, [rp_memory mod 65536, floor(rp_memory / 65536) mod 65536, 0, 0])
                    set rp_input_block to rc_list_with(rp_input_block, 4, [rp_passes, 0, 0, 0])
                    set rp_input_block to rc_list_with(rp_input_block, 5, [kind, 0, 0, 0])
                    set rp_address_block to []
                    if rp_data_independent is yes and rp_pass is 0 and rp_slice is 0 then
                        set rp_generated to rc_argon_next_addresses(rp_input_block, rp_zero_block)
                        set rp_input_block to rp_generated.input
                        set rp_address_block to rp_generated.address
                    end
                    set rp_index to rp_start_index
                    while rp_index < rp_segment_length
                        set rp_current_index to rp_slice * rp_segment_length + rp_index
                        set rp_prev_index to rp_current_index - 1
                        if rp_current_index is 0 then
                            set rp_prev_index to rp_lane_length - 1
                        end
                        set rp_previous to rp_memory_blocks[rp_lane][rp_prev_index]
                        set rp_pseudo to [0, 0, 0, 0]
                        if rp_data_independent is yes then
                            if rp_index mod 128 is 0 then
                                set rp_generated to rc_argon_next_addresses(rp_input_block, rp_zero_block)
                                set rp_input_block to rp_generated.input
                                set rp_address_block to rp_generated.address
                            end
                            set rp_pseudo to rp_address_block[rp_index mod 128]
                        else
                            set rp_pseudo to rp_previous[0]
                        end
                        set rp_j1 to rc_u32_of_word(rp_pseudo)
                        set rp_j2 to rp_pseudo[2] + rp_pseudo[3] * 65536
                        set rp_ref_lane to rp_j2 mod rp_lanes
                        if rp_pass is 0 and rp_slice is 0 then
                            set rp_ref_lane to rp_lane
                        end
                        set rp_same_lane to no
                        if rp_ref_lane is rp_lane then
                            set rp_same_lane to yes
                        end
                        set rp_ref_index to rc_argon_reference_index(rp_pass, rp_slice, rp_index, rp_segment_length, rp_lane_length, rp_j1, rp_same_lane)
                        set rp_reference to rp_memory_blocks[rp_ref_lane][rp_ref_index]
                        set rp_old to rp_memory_blocks[rp_lane][rp_current_index]
                        set rp_with_xor to no
                        if rp_pass is not 0 then
                            set rp_with_xor to yes
                        end
                        set rp_new_block to rc_argon_fill_block(rp_previous, rp_reference, rp_old, rp_with_xor)
                        set rp_lane_blocks to rc_list_with(rp_memory_blocks[rp_lane], rp_current_index, rp_new_block)
                        set rp_memory_blocks to rc_list_with(rp_memory_blocks, rp_lane, rp_lane_blocks)
                        set rp_index to rp_index + 1
                    end
                    set rp_lane to rp_lane + 1
                end
                set rp_slice to rp_slice + 1
            end
            set rp_pass to rp_pass + 1
        end
        set rp_final to []
        set rp_i to 0
        while rp_i < 128
            append("rp_final", [0, 0, 0, 0])
            set rp_i to rp_i + 1
        end
        set rp_lane to 0
        while rp_lane < rp_lanes
            set rp_last to rp_memory_blocks[rp_lane][rp_lane_length - 1]
            set rp_i to 0
            while rp_i < 128
                set rp_final to rc_list_with(rp_final, rp_i, rc_xor_word(rp_final[rp_i], rp_last[rp_i], rc_xor_table()))
                set rp_i to rp_i + 1
            end
            set rp_lane to rp_lane + 1
        end
        set rp_final_bytes to rc_argon_block_bytes(rp_final)
        give back rc_hash_prime(rp_final_bytes, hash_length)
    end

    to rc_argon2(password, salt, time_cost, memory_cost, parallelism, hash_length, kind)
        give back rc_argon2_raw(bytes.from_text(password), bytes.from_text(salt), [], [], time_cost, memory_cost, parallelism, hash_length, kind)
    end

    to rc_argon2_bytes(password_text, salt_bytes, time_cost, memory_cost, parallelism, hash_length, kind)
        give back rc_argon2_raw(bytes.from_text(password_text), salt_bytes, [], [], time_cost, memory_cost, parallelism, hash_length, kind)
    end

    to rc_argon2id(password, salt, time_cost, memory_cost, parallelism, hash_length)
        give back rc_argon2(password, salt, time_cost, memory_cost, parallelism, hash_length, 2)
    end

    to rc_argon2id_bytes(password_text, salt_bytes, time_cost, memory_cost, parallelism, hash_length)
        give back rc_argon2_bytes(password_text, salt_bytes, time_cost, memory_cost, parallelism, hash_length, 2)
    end

    to rc_argon2i(password, salt, time_cost, memory_cost, parallelism, hash_length)
        give back rc_argon2(password, salt, time_cost, memory_cost, parallelism, hash_length, 1)
    end

    to rc_argon2d(password, salt, time_cost, memory_cost, parallelism, hash_length)
        give back rc_argon2(password, salt, time_cost, memory_cost, parallelism, hash_length, 0)
    end

    // ---- HMAC-SHA256 ----------------------------------------------------------

    to rc_hmac_sha256(key, message)
        set rh_key to key
        if length(rh_key) > 64 then
            set rh_key to hex.decode(hash.sha256(rh_key))
        end
        while length(rh_key) < 64
            append("rh_key", 0)
        end
        set rh_inner to []
        set rh_outer to []
        set rh_i to 0
        while rh_i < 64
            append("rh_inner", rc_xor16(rh_key[rh_i], 54, rc_xor_table()))
            append("rh_outer", rc_xor16(rh_key[rh_i], 92, rc_xor_table()))
            set rh_i to rh_i + 1
        end
        set rh_inner_hash to hex.decode(hash.sha256(chain(rh_inner, message)))
        give back hex.decode(hash.sha256(chain(rh_outer, rh_inner_hash)))
    end

    to rc_hmac_sha256_hex(key, message)
        give back hex.encode(rc_hmac_sha256(key, message))
    end

    to rc_hmac_sha256_text(key_text, message_text)
        give back rc_hmac_sha256_hex(bytes.from_text(key_text), bytes.from_text(message_text))
    end

    to rc_constant_time_equal(left, right)
        if length(left) is not length(right) then
            give back no
        end
        set rc_diff to 0
        set rc_i to 0
        while rc_i < length(left)
            if left[rc_i] is not right[rc_i] then
                set rc_diff to rc_diff + 1
            end
            set rc_i to rc_i + 1
        end
        give back rc_diff is 0
    end

    to rc_is_hex(value)
        if not is_text(value) then
            give back no
        end
        if length(value) mod 2 is not 0 then
            give back no
        end
        set ih_i to 0
        while ih_i < length(value)
            if text.index_of("0123456789abcdefABCDEF", text.slice(value, ih_i, 1)) is nothing then
                give back no
            end
            set ih_i to ih_i + 1
        end
        give back yes
    end

    to rc_validate_argon2_cost(time_cost, memory_cost, parallelism)
        if not is_number(time_cost) or not is_number(memory_cost) or not is_number(parallelism) then
            give back {ok: no, error: "argon2 cost parameters must be numbers"}
        end
        if floor(time_cost) is not time_cost or floor(memory_cost) is not memory_cost or floor(parallelism) is not parallelism then
            give back {ok: no, error: "argon2 cost parameters must be integers"}
        end
        if time_cost < RC_ARGON2_MIN_TIME or time_cost > RC_ARGON2_MAX_TIME then
            give back {ok: no, error: "argon2 time cost out of range"}
        end
        if memory_cost < RC_ARGON2_MIN_MEMORY or memory_cost > RC_ARGON2_MAX_MEMORY then
            give back {ok: no, error: "argon2 memory cost out of range"}
        end
        if parallelism < RC_ARGON2_MIN_PARALLELISM or parallelism > RC_ARGON2_MAX_PARALLELISM then
            give back {ok: no, error: "argon2 parallelism out of range"}
        end
        if memory_cost < 8 * parallelism then
            give back {ok: no, error: "argon2 memory must be at least 8 KiB per lane"}
        end
        give back {ok: yes}
    end

    to rc_validate_argon2_params(time_cost, memory_cost, parallelism, hash_length)
        set ap_cost to rc_validate_argon2_cost(time_cost, memory_cost, parallelism)
        if ap_cost.ok is no then
            give back ap_cost
        end
        if not is_number(hash_length) then
            give back {ok: no, error: "argon2 hash length must be an integer"}
        end
        if floor(hash_length) is not hash_length then
            give back {ok: no, error: "argon2 hash length must be an integer"}
        end
        if hash_length < RC_ARGON2_MIN_HASH or hash_length > RC_ARGON2_MAX_HASH then
            give back {ok: no, error: "argon2 hash length out of range"}
        end
        give back {ok: yes}
    end

    to rc_validate_argon2_salt(salt_bytes)
        if not is_list(salt_bytes) then
            give back {ok: no, error: "argon2 salt must be bytes"}
        end
        if length(salt_bytes) < RC_ARGON2_MIN_SALT or length(salt_bytes) > RC_ARGON2_MAX_SALT then
            give back {ok: no, error: "argon2 salt length out of range"}
        end
        give back {ok: yes}
    end

    to rc_hmac_sha256_verify_hex(key, message, expected_hex)
        if not is_list(key) then
            give back no
        end
        if not is_list(message) then
            give back no
        end
        if not is_text(expected_hex) then
            give back no
        end
        if length(expected_hex) is not 64 then
            give back no
        end
        if not rc_is_hex(expected_hex) then
            give back no
        end
        set hv_actual to lowercase(rc_hmac_sha256_hex(key, message))
        give back rc_constant_time_equal(bytes.from_text(hv_actual), bytes.from_text(lowercase(expected_hex)))
    end

    to rc_random_bytes(count)
        if not is_number(count) then
            give back []
        end
        if count < 0 then
            give back []
        end
        set rr_count to floor(count)
        set rr_out to []
        while length(rr_out) < rr_count
            set rr_hex to text.replace(uuid.generate(), "-", "")
            set rr_raw to hex.decode(rr_hex)
            set rr_i to 0
            while rr_i < length(rr_raw) and length(rr_out) < rr_count
                append("rr_out", rr_raw[rr_i])
                set rr_i to rr_i + 1
            end
        end
        give back rr_out
    end

    to rc_random_hex(count)
        give back hex.encode(rc_random_bytes(count))
    end

    // ---- password hashing -----------------------------------------------------

    to rc_base64url_encode(data)
        set be_text to base64.encode(data)
        set be_out to ""
        set be_i to 0
        while be_i < length(be_text)
            set be_char to text.slice(be_text, be_i, 1)
            if be_char is "+" then
                set be_out to be_out + "-"
            else if be_char is "/" then
                set be_out to be_out + "_"
            else if be_char is "=" then
                set be_char to ""
                set be_out to be_out
            else
                set be_out to be_out + be_char
            end
            set be_i to be_i + 1
        end
        give back be_out
    end

    to rc_base64url_decode(text_value)
        set bd_text to ""
        set bd_i to 0
        while bd_i < length(text_value)
            set bd_char to text.slice(text_value, bd_i, 1)
            if bd_char is "-" then
                set bd_text to bd_text + "+"
            else if bd_char is "_" then
                set bd_text to bd_text + "/"
            else
                set bd_text to bd_text + bd_char
            end
            set bd_i to bd_i + 1
        end
        while length(bd_text) mod 4 is not 0
            set bd_text to bd_text + "="
        end
        give back base64.decode(bd_text)
    end

    to rc_parse_phc(encoded)
        if not is_text(encoded) then
            give back {ok: no, error: "invalid encoded hash"}
        end
        if length(encoded) < 8 or length(encoded) > RC_PHC_MAX_LENGTH then
            give back {ok: no, error: "invalid encoded hash"}
        end
        if not starts_with(encoded, "$") then
            give back {ok: no, error: "invalid encoded hash"}
        end
        set pp_parts to split(encoded, "$")
        if length(pp_parts) is not 6 then
            give back {ok: no, error: "invalid encoded hash"}
        end
        set pp_algorithm to pp_parts[1]
        if pp_algorithm is not "argon2id" and pp_algorithm is not "argon2i" and pp_algorithm is not "argon2d" then
            give back {ok: no, error: "unsupported algorithm"}
        end
        set pp_version to pp_parts[2]
        if pp_version is not "v=19" then
            give back {ok: no, error: "unsupported version"}
        end
        set pp_parameters to pp_parts[3]
        set pp_salt to pp_parts[4]
        set pp_hash to pp_parts[5]
        if pp_salt is "" or pp_hash is "" then
            give back {ok: no, error: "invalid encoded hash"}
        end
        set pp_fields to split(pp_parameters, ",")
        set pp_values to {m: 0, t: 0, p: 0}
        set pp_seen_m to no
        set pp_seen_t to no
        set pp_seen_p to no
        for each pp_field in pp_fields
            set pp_pair to split(pp_field, "=")
            if length(pp_pair) is not 2 then
                give back {ok: no, error: "invalid parameters"}
            end
            set pp_key to pp_pair[0]
            set pp_number to 0
            try
                set pp_number to to_number(pp_pair[1])
            catch pp_error
                give back {ok: no, error: "invalid parameters"}
            end
            if not is_number(pp_number) then
                give back {ok: no, error: "invalid parameters"}
            end
            if floor(pp_number) is not pp_number then
                give back {ok: no, error: "invalid parameters"}
            end
            if pp_number < 0 then
                give back {ok: no, error: "invalid parameters"}
            end
            if pp_key is "m" then
                if pp_seen_m is yes then
                    give back {ok: no, error: "duplicate parameter"}
                end
                set pp_seen_m to yes
                set pp_values.m to pp_number
            else if pp_key is "t" then
                if pp_seen_t is yes then
                    give back {ok: no, error: "duplicate parameter"}
                end
                set pp_seen_t to yes
                set pp_values.t to pp_number
            else if pp_key is "p" then
                if pp_seen_p is yes then
                    give back {ok: no, error: "duplicate parameter"}
                end
                set pp_seen_p to yes
                set pp_values.p to pp_number
            else
                give back {ok: no, error: "unsupported parameter"}
            end
        end
        if pp_seen_m is no or pp_seen_t is no or pp_seen_p is no then
            give back {ok: no, error: "missing parameter"}
        end
        set pp_cost to rc_validate_argon2_cost(pp_values.t, pp_values.m, pp_values.p)
        if pp_cost.ok is no then
            give back {ok: no, error: pp_cost.error}
        end
        give back {ok: yes, algorithm: pp_algorithm, version: pp_version, memory: pp_values.m, time: pp_values.t, parallelism: pp_values.p, salt: pp_salt, hash: pp_hash}
    end

    to rc_argon2id_hash(password, salt, time_cost, memory_cost, parallelism, hash_length)
        set ph_hash to rc_argon2id(password, salt, time_cost, memory_cost, parallelism, hash_length)
        set ph_salt_text to rc_base64url_encode(bytes.from_text(salt))
        set ph_hash_text to rc_base64url_encode(ph_hash)
        give back "$argon2id$v=19$m=" + to_text(floor(memory_cost)) + ",t=" + to_text(floor(time_cost)) + ",p=" + to_text(floor(parallelism)) + "$" + ph_salt_text + "$" + ph_hash_text
    end

    to rc_argon2id_hash_bytes(password_text, salt_bytes, time_cost, memory_cost, parallelism, hash_length)
        set ph_hash to rc_argon2id_bytes(password_text, salt_bytes, time_cost, memory_cost, parallelism, hash_length)
        set ph_salt_text to rc_base64url_encode(salt_bytes)
        set ph_hash_text to rc_base64url_encode(ph_hash)
        give back "$argon2id$v=19$m=" + to_text(floor(memory_cost)) + ",t=" + to_text(floor(time_cost)) + ",p=" + to_text(floor(parallelism)) + "$" + ph_salt_text + "$" + ph_hash_text
    end

    to rc_argon2id_hash_checked(password_text, salt_bytes, time_cost, memory_cost, parallelism, hash_length)
        if not is_text(password_text) then
            give back {ok: no, error: "password must be text"}
        end
        set hc_params to rc_validate_argon2_params(time_cost, memory_cost, parallelism, hash_length)
        if hc_params.ok is no then
            give back hc_params
        end
        set hc_salt to rc_validate_argon2_salt(salt_bytes)
        if hc_salt.ok is no then
            give back hc_salt
        end
        give back {ok: yes, encoded: rc_argon2id_hash_bytes(password_text, salt_bytes, time_cost, memory_cost, parallelism, hash_length)}
    end

    to rc_argon2id_verify(password, encoded)
        if not is_text(password) then
            give back {ok: no, error: "password must be text"}
        end
        set pv_parsed to rc_parse_phc(encoded)
        if pv_parsed.ok is no then
            give back {ok: no, error: pv_parsed.error}
        end
        if pv_parsed.algorithm is not "argon2id" then
            give back {ok: no, error: "unsupported algorithm"}
        end
        set pv_salt to []
        set pv_expected to []
        try
            set pv_salt to rc_base64url_decode(pv_parsed.salt)
            set pv_expected to rc_base64url_decode(pv_parsed.hash)
        catch pv_error
            give back {ok: no, error: "invalid encoded hash"}
        end
        set pv_salt_check to rc_validate_argon2_salt(pv_salt)
        if pv_salt_check.ok is no then
            give back {ok: no, error: pv_salt_check.error}
        end
        set pv_params to rc_validate_argon2_params(pv_parsed.time, pv_parsed.memory, pv_parsed.parallelism, length(pv_expected))
        if pv_params.ok is no then
            give back {ok: no, error: pv_params.error}
        end
        set pv_actual to rc_argon2id_bytes(password, pv_salt, pv_parsed.time, pv_parsed.memory, pv_parsed.parallelism, length(pv_expected))
        if rc_constant_time_equal(pv_actual, pv_expected) then
            give back {ok: yes, valid: yes}
        end
        give back {ok: yes, valid: no}
    end

    to rc_argon2id_check(password, encoded)
        give back rc_argon2id_verify(password, encoded).valid
    end

    to rc_argon2id_needs_rehash(encoded, time_cost, memory_cost, parallelism, hash_length)
        set nr_parsed to rc_parse_phc(encoded)
        if nr_parsed.ok is no then
            give back {ok: no, needs_rehash: yes, error: nr_parsed.error}
        end
        if nr_parsed.algorithm is not "argon2id" then
            give back {ok: no, needs_rehash: yes, error: "unsupported algorithm"}
        end
        set nr_params to rc_validate_argon2_params(time_cost, memory_cost, parallelism, hash_length)
        if nr_params.ok is no then
            give back {ok: no, needs_rehash: yes, error: nr_params.error}
        end
        if nr_parsed.time is not time_cost or nr_parsed.memory is not memory_cost or nr_parsed.parallelism is not parallelism then
            give back {ok: yes, needs_rehash: yes, reason: "cost parameters changed"}
        end
        set nr_expected to []
        try
            set nr_expected to rc_base64url_decode(nr_parsed.hash)
        catch nr_error
            give back {ok: no, needs_rehash: yes, error: "invalid encoded hash"}
        end
        if length(nr_expected) is not hash_length then
            give back {ok: yes, needs_rehash: yes, reason: "hash length changed"}
        end
        give back {ok: yes, needs_rehash: no, reason: "parameters current"}
    end

    export all
end
