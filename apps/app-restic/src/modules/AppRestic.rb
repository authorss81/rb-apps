// app-restic: an encrypted, deduplicated backup CLI with local and remote
// repositories.
//
// The design follows the proven restic model: content-defined chunking,
// content-addressed chunk ids, per-repository master keys protected by a
// password-derived key, authenticated encryption for every stored object, and
// append-only snapshots that reference deduplicated chunks.
//
// Redblue has no mkdir API, so a local repository can be opened either as an
// existing directory (keys are written inside it) or as a flat file prefix
// (keys are written as PREFIX-KEY).  The prefix form lets tests and callers
// create a repository without creating a directory first.
import AppResticTables

module AppRestic

    // Repository container format version 1 is valid only with the explicit
    // crypto construction identifier app-restic-crypto:v2. Config records carry
    // both fields and every parser rejects mismatched (version,
    // crypto_format) pairs instead of guessing compatibility.
    constant FORMAT_VERSION to 1
    constant CRYPTO_FORMAT_VERSION to "app-restic-crypto:v2"
    constant CONFIG_KEY to "config"
    constant INDEX_KEY to "index"
    constant SNAPSHOTS_KEY to "snapshots"
    constant CHECK_PLAINTEXT to "app-restic:check:v1"
    constant STREAM_LABEL to "app-restic:stream:"
    constant TAG_LABEL to "app-restic:tag:"
    // OWASP-aligned PBKDF2-HMAC-SHA256 default work factor for new
    // repositories. Existing frozen-vector repositories at or above the
    // production floor remain readable.
    constant DEFAULT_ITERATIONS to 600000
    constant DEFAULT_HOST to "localhost"
    constant HASH_MODULUS to 4294967296
    constant HASH_WINDOW to 48
    constant HASH_MULTIPLIER to 2654435761
    constant INDEX_PENDING_KEY to "index.pending"
    constant SNAPSHOTS_PENDING_KEY to "snapshots.pending"
    constant LOCK_KEY to "lock"
    constant PACK_PREFIX to "pack-"
    constant UPLOAD_META_PREFIX to "upload-meta-"
    constant UPLOAD_PART_PREFIX to "upload-part-"
    constant DEFAULT_PACK_SIZE to 8192
    constant DEFAULT_PART_SIZE to 4096
    constant DEFAULT_LOCK_STALE_SECONDS to 86400
    constant MIN_LOCK_STALE_SECONDS to 1
    constant MIN_FOREIGN_LOCK_STALE_SECONDS to 10
    // Tight ceiling enforced for both creation options and untrusted repository
    // configs, bounding KDF CPU work during unlock. This ceiling is also the
    // maximum PBKDF2 work factor that fits Redblue's default 32M step budget
    // for a single key derivation (tracked in RESTIC-011).
    constant MAX_ITERATIONS to 600000
    // Lower bound accepted ONLY by the isolated test fixture repo marker in
    // internal operation checks; production APIs/validate/open enforce
    // MIN_PRODUCTION_ITERATIONS and exported check_config always does too.
    constant MIN_FIXTURE_ITERATIONS to 2
    constant MIN_PRODUCTION_ITERATIONS to 100000
    // New repository creation must use the OWASP-aligned default work factor;
    // the lower production floor remains readable-only for legacy configs.
    constant MIN_CREATION_ITERATIONS to 600000
    constant MAX_SOURCE_DEPTH to 32
    constant MAX_SOURCE_DIRECTORIES to 1024
    constant MAX_SOURCE_ENTRIES to 100000
    constant MAX_SOURCE_FILE_BYTES to 4194304
    constant MAX_STREAM_LINES to 4096
    constant MAX_SOURCE_TOTAL_BYTES to 67108864
    constant MIN_CHUNK_MIN to 64
    constant MAX_CHUNK_MAX to 1048576
    constant MAX_UPLOAD_PARTS to 100000
    constant MAX_UPLOAD_PART_SIZE to 67108864
    constant MAX_INDEX_BYTES to 1048576
    constant MAX_SNAPSHOTS_BYTES to 262144
    constant MAX_PACK_BYTES to 4194304
    constant MAX_UPLOAD_META_BYTES to 1048576
    constant MAX_CONFIG_BYTES to 16384
    constant MAX_SNAPSHOT_BYTES to 4194304
    constant MAX_SNAPSHOT_FILES to 100000
    constant MAX_SNAPSHOT_CHUNKS to 500000
    constant MAX_SNAPSHOT_TAGS to 1024
    constant MAX_SNAPSHOT_PATHS to 100000
    constant MAX_SNAPSHOT_TAG_BYTES to 1024
    constant MAX_SNAPSHOT_PATH_BYTES to 4096
    constant MAX_CHUNK_BYTES to 2097152
    // Sealed tokens are base64(nonce[16] + ciphertext + tag[32]), so the
    // text representation expands by 4/3 plus the 48-byte overhead. Keep the
    // plaintext caps above and apply these derived caps to on-disk token text.
    constant MAX_SNAPSHOT_TOKEN_CHARS to 5592472
    constant MAX_CHUNK_TOKEN_CHARS to 2796268
    constant MAX_SEALED_TOKEN_CHARS to 5592472
    constant MAX_SEALED_TOKEN_BYTES to 4194352
    constant MAX_INDEX_ENTRIES to 100000
    constant MAX_SNAPSHOT_IDS to 100000
    constant MAX_PACK_ENTRIES to 100000
    constant MAX_LOCK_BYTES to 8192
    constant MAX_LOCK_TEXT_BYTES to 256
    constant MAX_LOCK_NOTE_BYTES to 1024
    constant MAX_PROCESS_PID to 4294967295
    constant MAX_EXCLUDE_PATTERNS to 128
    constant MAX_EXCLUDE_BYTES to 65536
    constant MAX_EXCLUDE_PATTERN_BYTES to 4096
    constant MAX_EXCLUDE_MATCH_STEPS to 65536
    constant MAX_EXCLUDE_WORK to 2097152
    constant MAX_SCAN_FILES to 1000000
    constant MAX_SCAN_CHUNKS to 5000000
    constant MAX_SCAN_WORK to 10000000
    constant MAX_FIND_PATTERN_BYTES to 4096
    constant MAX_FIND_WORK to 4194304
    constant MAX_RESTORE_TOTAL_BYTES to 67108864
    constant MAX_RESTORE_PRIOR_BYTES to 67108864
    constant MAX_RESTORE_CHUNK_ERRORS to 64
    constant MAX_RESTORE_ERRORS to 256
    constant MAX_RANDOM_HEX_CHARS to 256
    constant MAX_PASSWORD_FILE_BYTES to 4096
    constant MAX_SAFE_INTEGER to 9007199254740991
    constant MIN_SALT_HEX to 32
    constant MAX_SALT_HEX to 128
    constant HEX_DIGITS to "0123456789abcdef"
    constant XOR_NIBBLE_TABLE to [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 1, 0, 3, 2, 5, 4, 7, 6, 9, 8, 11, 10, 13, 12, 15, 14, 2, 3, 0, 1, 6, 7, 4, 5, 10, 11, 8, 9, 14, 15, 12, 13, 3, 2, 1, 0, 7, 6, 5, 4, 11, 10, 9, 8, 15, 14, 13, 12, 4, 5, 6, 7, 0, 1, 2, 3, 12, 13, 14, 15, 8, 9, 10, 11, 5, 4, 7, 6, 1, 0, 3, 2, 13, 12, 15, 14, 9, 8, 11, 10, 6, 7, 4, 5, 2, 3, 0, 1, 14, 15, 12, 13, 10, 11, 8, 9, 7, 6, 5, 4, 3, 2, 1, 0, 15, 14, 13, 12, 11, 10, 9, 8, 8, 9, 10, 11, 12, 13, 14, 15, 0, 1, 2, 3, 4, 5, 6, 7, 9, 8, 11, 10, 13, 12, 15, 14, 1, 0, 3, 2, 5, 4, 7, 6, 10, 11, 8, 9, 14, 15, 12, 13, 2, 3, 0, 1, 6, 7, 4, 5, 11, 10, 9, 8, 15, 14, 13, 12, 3, 2, 1, 0, 7, 6, 5, 4, 12, 13, 14, 15, 8, 9, 10, 11, 4, 5, 6, 7, 0, 1, 2, 3, 13, 12, 15, 14, 9, 8, 11, 10, 5, 4, 7, 6, 1, 0, 3, 2, 14, 15, 12, 13, 10, 11, 8, 9, 6, 7, 4, 5, 2, 3, 0, 1, 15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0]
    // 256-entry validation lookup tables replace per-character string scans
    // and text.slice allocations. Values are indexed by UTF-8 byte value;
    // non-ASCII bytes index zero entries for ASCII-only grammars.
    constant HEX_DIGIT_TABLE to [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    constant BASE64_TOKEN_TABLE to [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 1, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    constant SAFE_COMPONENT_TABLE to [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    constant S3_BUCKET_TABLE to [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    constant HOST_CHAR_TABLE to [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    constant DIGIT_CHAR_TABLE to [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    constant REMOTE_PATH_TABLE to [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    constant MAX_VALIDATION_CHARS to 16777216
    constant MAX_REMOTE_URL_CHARS to 4096
    constant SAFE_KEY_CHARS to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-"
    // Large generated lookup tables (XOR, Unicode fold/CCC/compat ranges) live
    // in AppResticTables so the production module body stays within the source
    // size guard and security-critical logic remains directly auditable.

    // CAS preconditions are immutable fields on each repository record.
    // Records have value semantics, so copying a repository copies its
    // expected base digests too; advancing one copy never advances the
    // stale copy's precondition. Commit helpers return an updated repo and
    // internal callers carry it forward explicitly.

    // ---- Strict value validation helpers ---------------------------------

    to crypto_format_version()
        // Public, testable identifier for the versioned crypto construction
        // boundary documented in README and docs/ledger/app-restic.md.
        give back CRYPTO_FORMAT_VERSION
    end

    to crypto_format_supported(cfs_format)
        // Explicit (container format, crypto construction) pair validation.
        give back cfs_format is CRYPTO_FORMAT_VERSION
    end

    to crypto_boundary_status()
        // Formal restriction for the bespoke construction: it is only used
        // inside versioned app-restic containers with random per-repository
        // master keys, authenticated encrypt-then-MAC tokens, canonical
        // base64, and frozen cross-implementation vectors. It must never be
        // used as a general-purpose AEAD/KDF interface or claimed audited.
        give back {format: CRYPTO_FORMAT_VERSION, audited: no, production_ready: no, production_use_blocked: yes, unsafe_test_only_boundary: yes, explicit_opt_in_required: yes, opt_in_option: "unsafe_unaudited_crypto", opt_in_cli_flag: "--unsafe-unaudited-crypto", cli_opt_in_test_only: yes, cli_opt_in_safe_for_production: no, production_audit_required: yes, requires_audited_primitive_or_explicit_opt_in: yes, restricted_domain: yes, native_aead: no, restricted_kdf: yes, deterministic_content_nonces: yes, nonce_derivation: "hmac-sha256-keyed-v2", plaintext_hash_unkeyed: no, default_bytes_identity: "bytes:v1", cross_implementation_vectors: yes, future_audited_format: "app-restic-crypto:v3", missing_core_primitives: ["native_aead", "native_pbkdf2_hmac", "native_constant_time_compare", "zeroizable_mlock_secret_buffers"], blocked_by_core: "RESTIC-011"}
    end

    to crypto_production_use_allowed()
        // Hard boundary: the in-language construction is not audited and may
        // never be reported as production-ready. Callers must not expose it as
        // a general AEAD/KDF; v3 migration requires native audited primitives.
        give back no
    end

    to crypto_require_audited_primitive()
        // Fail closed for production release checks until core exposes an
        // audited native AEAD/KDF. Restricted container tests use the explicit
        // unsafe/test-only boundary instead of claiming production readiness.
        give back {ok: no, code: "crypto_unaudited", message: "Production use is blocked: the pure-Redblue crypto construction is unaudited; migrate to native audited primitives (RESTIC-011), or explicitly opt in to the unsafe test-only boundary with unsafe_unaudited_crypto: yes / --unsafe-unaudited-crypto."}
    end

    to constant_time_status()
        // Redblue exposes no native constant-time comparison or bitwise
        // primitive. equal_bytes_fixed uses a fixed-length branchless
        // arithmetic accumulator for valid fixed-size inputs, but validation
        // and interpreter arithmetic remain timing/allocation residuals.
        give back {native_primitive: no, fixed_length_compare: "equal_bytes_fixed", branchless_arithmetic_accumulator: yes, early_exit_on_valid_fixed_inputs: no, hardware_constant_time: no, timing_side_channel_residual: yes, allocation_side_channel_residual: yes, missing_core_primitives: ["bytes.constant_time_equal", "native_bitwise_ops"], blocked_by_core: "RESTIC-012"}
    end

    to secret_lifecycle_status()
        // Redblue text/bytes values are immutable and there is no secure
        // zeroization or mlock API. CLI password references are dropped as
        // soon as repository unlock completes and results/errors never echo
        // secrets, but process memory/core-dump exposure remains residual.
        give back {core_zeroization_supported: no, immutable_secret_values: yes, mlock_supported: no, core_dump_protection: no, zeroization_helpers_are_reference_drop: yes, reference_drop_helpers_only: yes, canonical_reference_drop_helpers: ["drop_secret_reference_text", "drop_secret_reference_bytes"], erasure_verified: no, production_secret_lifecycle_safe: no, residual_memory_exposure: yes, cli_password_scope: "unlock-only-reference-drop", cli_key_file_scope: "parse-only-reference-drop", errors_include_secrets: no, missing_core_primitives: ["zeroizable_secret_buffer", "memory.mlock", "memory.zeroize"], blocked_by_core: "RESTIC-013"}
    end

    to drop_secret_reference_text(dsrt_value)
        // Explicitly named reference-drop helper: Redblue values are immutable
        // and core exposes no zeroization primitive, so this does not erase
        // caller-held copies; see secret_lifecycle_status().
        give back ""
    end

    to drop_secret_reference_bytes(dsrb_value)
        // Explicitly named reference-drop helper; no erasure is claimed.
        give back []
    end

    to zeroize_secret_text(zst_value)
        // Deprecated misleading name retained for compatibility only. This
        // cannot zeroize immutable Redblue values; use drop_secret_reference_text.
        give back drop_secret_reference_text(zst_value)
    end

    to zeroize_secret_bytes(zsb_value)
        // Deprecated misleading name retained for compatibility only. This
        // cannot zeroize immutable Redblue values; use drop_secret_reference_bytes.
        give back drop_secret_reference_bytes(zsb_value)
    end

    to restore_limits()
        give back {max_total_bytes: MAX_RESTORE_TOTAL_BYTES, max_prior_bytes: MAX_RESTORE_PRIOR_BYTES, max_chunk_errors: MAX_RESTORE_CHUNK_ERRORS, max_errors: MAX_RESTORE_ERRORS}
    end

    to default_iterations()
        give back DEFAULT_ITERATIONS
    end

    to min_production_iterations()
        give back MIN_PRODUCTION_ITERATIONS
    end

    to min_creation_iterations()
        give back MIN_CREATION_ITERATIONS
    end

    to max_iterations()
        give back MAX_ITERATIONS
    end

    to finite_number(fn_value)
        if is_number(fn_value) is no then
            give back no
        end
        try
            if fn_value is not fn_value then
                give back no
            end
            set fn_diff to fn_value - fn_value
            if is_number(fn_diff) is no or fn_diff is not 0 then
                give back no
            end
        catch fn_number_error
            give back no
        end
        give back yes
    end

    to finite_integer(fi_value)
        if finite_number(fi_value) is no then
            give back no
        end
        if fi_value > MAX_SAFE_INTEGER or fi_value < -MAX_SAFE_INTEGER then
            give back no
        end
        set fi_ok to no
        try
            if floor(fi_value) is fi_value then
                set fi_ok to yes
            end
        catch fi_floor_error
            set fi_ok to no
        end
        give back fi_ok
    end

    to valid_nonnegative_integer(vni_value, vni_max)
        if finite_integer(vni_value) is no then
            give back no
        end
        if vni_value < 0 then
            give back no
        end
        if vni_max is not nothing then
            if finite_integer(vni_max) is no then
                give back no
            end
            if vni_max < 0 then
                give back no
            end
            if vni_value > vni_max then
                give back no
            end
        end
        give back yes
    end

    to result_locally_ok(rlo_result)
        if not is_record(rlo_result) then
            give back no
        end
        if rlo_result.ok is yes then
            give back yes
        end
        if rlo_result.partial is yes and rlo_result.local_ok is yes then
            give back yes
        end
        give back no
    end

    to result_locally_failed(rlf_result)
        give back result_locally_ok(rlf_result) is no
    end

    to strict_bool(sb_value)
        give back sb_value is yes or sb_value is no
    end

    to option_known_keys()
        // Every option name understood by option_get. Per-API allowlists still
        // reject names that are valid elsewhere but unsupported at that entry
        // point, so a typo or cross-command flag can never be silently ignored.
        give back ["salt", "iterations", "master_key", "chunker", "created", "excludes", "min", "max", "divisor", "dry_run", "time", "parent", "host", "tags", "flat", "keep_file", "pack_size", "part_size", "upload_id", "owner", "stale_seconds", "force", "metadata", "defer_delete", "note", "unsafe_unaudited_crypto", "allow_weak_kdf"]
    end

    to option_name_allowed(ona_name, ona_allowed)
        if not is_list(ona_allowed) then
            give back no
        end
        set ona_i to 0
        while ona_i < length(ona_allowed)
            if ona_allowed[ona_i] is ona_name then
                give back yes
            end
            set ona_i to ona_i + 1
        end
        give back no
    end

    to option_record_validate(orv_options, orv_allowed, orv_context)
        if orv_options is nothing then
            give back {ok: yes, message: ""}
        end
        if not is_record(orv_options) then
            give back {ok: no, message: orv_context + " options must be a record."}
        end
        if not is_list(orv_allowed) then
            give back {ok: no, message: orv_context + " option allowlist is malformed."}
        end
        for each orv_key in keys(orv_options)
            set orv_name to to_text(orv_key)
            if option_name_allowed(orv_name, orv_allowed) is no then
                give back {ok: no, message: orv_context + " has unknown or unsupported option for production use: " + orv_name + "."}
            end
        end
        give back {ok: yes, message: ""}
    end

    to option_get(og_options, og_name, og_default)
        if og_options is nothing then
            give back og_default
        end
        if not is_record(og_options) then
            // Fail closed: a malformed options value never masquerades as an
            // empty record that silently selects the caller's default.
            give back nothing
        end
        for each og_key in keys(og_options)
            if option_name_allowed(to_text(og_key), option_known_keys()) is no then
                give back nothing
            end
        end
        set og_value to nothing
        if og_name is "salt" then
            set og_value to og_options.salt
        else if og_name is "iterations" then
            set og_value to og_options.iterations
        else if og_name is "master_key" then
            set og_value to og_options.master_key
        else if og_name is "chunker" then
            set og_value to og_options.chunker
        else if og_name is "created" then
            set og_value to og_options.created
        else if og_name is "excludes" then
            set og_value to og_options.excludes
        else if og_name is "min" then
            set og_value to og_options.min
        else if og_name is "max" then
            set og_value to og_options.max
        else if og_name is "divisor" then
            set og_value to og_options.divisor
        else if og_name is "dry_run" then
            set og_value to og_options.dry_run
        else if og_name is "time" then
            set og_value to og_options.time
        else if og_name is "parent" then
            set og_value to og_options.parent
        else if og_name is "host" then
            set og_value to og_options.host
        else if og_name is "tags" then
            set og_value to og_options.tags
        else if og_name is "flat" then
            set og_value to og_options.flat
        else if og_name is "keep_file" then
            set og_value to og_options.keep_file
        else if og_name is "pack_size" then
            set og_value to og_options.pack_size
        else if og_name is "part_size" then
            set og_value to og_options.part_size
        else if og_name is "upload_id" then
            set og_value to og_options.upload_id
        else if og_name is "owner" then
            set og_value to og_options.owner
        else if og_name is "stale_seconds" then
            set og_value to og_options.stale_seconds
        else if og_name is "force" then
            set og_value to og_options.force
        else if og_name is "metadata" then
            set og_value to og_options.metadata
        else if og_name is "defer_delete" then
            set og_value to og_options.defer_delete
        else if og_name is "note" then
            set og_value to og_options.note
        else if og_name is "unsafe_unaudited_crypto" then
            set og_value to og_options.unsafe_unaudited_crypto
        else if og_name is "allow_weak_kdf" then
            set og_value to og_options.allow_weak_kdf
        end
        if og_value is nothing then
            give back og_default
        end
        give back og_value
    end
    to crypto_unsafe_opt_in_enabled(cuoe_options)
        // Explicit unsafe/test-only boundary: only the literal boolean yes in
        // an explicit options record enables the restricted v2 construction
        // for production-facing API/CLI entry points. The default is fail-closed.
        if not is_record(cuoe_options) then
            give back no
        end
        set cuoe_check to option_record_validate(cuoe_options, option_known_keys(), "Crypto")
        if cuoe_check.ok is no then
            give back no
        end
        if option_get(cuoe_options, "unsafe_unaudited_crypto", no) is yes then
            give back yes
        end
        give back no
    end

    to option_bool(ob_options, ob_name, ob_default)
        if strict_bool(ob_default) is no then
            give back {ok: no, value: no, message: ob_name + " default must be a boolean yes or no."}
        end
        if ob_options is nothing then
            give back {ok: yes, value: ob_default, message: ""}
        end
        if not is_record(ob_options) then
            give back {ok: no, value: ob_default, message: ob_name + " options must be a record."}
        end
        set ob_check to option_record_validate(ob_options, option_known_keys(), "Boolean")
        if ob_check.ok is no then
            give back {ok: no, value: ob_default, message: ob_check.message}
        end
        if option_name_allowed(ob_name, keys(ob_options)) is no then
            give back {ok: yes, value: ob_default, message: ""}
        end
        set ob_value to option_get(ob_options, ob_name, nothing)
        if strict_bool(ob_value) is no then
            give back {ok: no, value: ob_default, message: ob_name + " must be a boolean yes or no."}
        end
        give back {ok: yes, value: ob_value, message: ""}
    end

    // ---- Process and identity helpers -------------------------------------

    // Module-local fallbacks keep identity stable for this process when procfs
    // is unavailable. They are deliberately distinct from every other process
    // rather than shared sentinels such as pid 0 or the hostname "localhost".
    set process_fallback_pid_state to nothing
    set process_fallback_host_state to nothing

    to fallback_process_pid()
        if process_fallback_pid_state is nothing then
            set fpp_seed to uuid.generate() + ":" + to_text(time.now().seconds) + ":" + to_text(time.now().nanoseconds)
            set fpp_digest to hash.sha256("app-restic:fallback-pid:" + fpp_seed)
            set fpp_digits to ""
            set fpp_i to 0
            while fpp_i < length(fpp_digest) and length(fpp_digits) < 12
                set fpp_char to text.slice(fpp_digest, fpp_i, 1)
                if contains("0123456789", fpp_char) then
                    set fpp_digits to fpp_digits + fpp_char
                end
                set fpp_i to fpp_i + 1
            end
            set fpp_value to 1000000001
            if length(fpp_digits) > 0 then
                try
                    set fpp_value to 1000000000 + (floor(to_number(fpp_digits)) % 900000000)
                catch fpp_number_error
                    set fpp_value to 1000000001
                end
            end
            if floor(fpp_value) is 2147483647 then
                set fpp_value to 2147483648
            end
            if floor(fpp_value) < 1 then
                set fpp_value to 1000000001
            end
            set process_fallback_pid_state to floor(fpp_value)
        end
        give back process_fallback_pid_state
    end

    to proc_stat_pid_from_text(pspt_text)
        if not is_text(pspt_text) then
            give back 0
        end
        if trim(pspt_text) is "" then
            give back 0
        end
        set pspt_line to trim(pspt_text)
        set pspt_space to text.index_of(pspt_line, " ")
        if pspt_space is nothing then
            give back 0
        end
        set pspt_value to 0
        try
            set pspt_value to to_number(text.slice(pspt_line, 0, pspt_space))
        catch pspt_number_error
            give back 0
        end
        if finite_integer(pspt_value) is no then
            give back 0
        end
        if pspt_value < 1 or pspt_value > MAX_PROCESS_PID then
            give back 0
        end
        give back floor(pspt_value)
    end

    to proc_identity_from_root(pifr_root)
        if not is_text(pifr_root) or pifr_root is "" then
            give back 0
        end
        set pifr_text to ""
        try
            set pifr_text to files.read(pifr_root + "/self/stat")
        catch pifr_error
            give back 0
        end
        give back proc_stat_pid_from_text(pifr_text)
    end

    to current_pid_from_proc(cpfp_root)
        set cpfp_pid to proc_identity_from_root(cpfp_root)
        if cpfp_pid > 0 then
            give back cpfp_pid
        end
        give back fallback_process_pid()
    end

    to current_pid()
        give back current_pid_from_proc("/proc")
    end

    to proc_liveness_trusted(plt_root)
        give back proc_identity_from_root(plt_root) > 0
    end

    to proc_start_time_from_text(pst_text)
        if not is_text(pst_text) or pst_text is "" then
            give back ""
        end
        set pst_parts to split(pst_text, ")")
        if length(pst_parts) < 2 then
            give back ""
        end
        set pst_tail to pst_parts[length(pst_parts) - 1]
        set pst_tokens to []
        for each pst_raw in split(trim(pst_tail), " ")
            if pst_raw is not "" then
                append("pst_tokens", pst_raw)
            end
        end
        if length(pst_tokens) < 20 then
            give back ""
        end
        set pst_start to pst_tokens[19]
        if not is_text(pst_start) or pst_start is "" then
            give back ""
        end
        set pst_i to 0
        while pst_i < length(pst_start)
            if contains("0123456789", text.slice(pst_start, pst_i, 1)) is no then
                give back ""
            end
            set pst_i to pst_i + 1
        end
        give back pst_start
    end

    to proc_start_time_from_root(pstr_root, pstr_pid)
        if not is_text(pstr_root) or pstr_root is "" or finite_integer(pstr_pid) is no then
            give back ""
        end
        set pstr_value to floor(pstr_pid)
        if pstr_value < 1 or pstr_value > MAX_PROCESS_PID then
            give back ""
        end
        set pstr_text to ""
        try
            set pstr_text to files.read(pstr_root + "/" + to_text(pstr_value) + "/stat")
        catch pstr_error
            give back ""
        end
        give back proc_start_time_from_text(pstr_text)
    end

    to proc_start_text_valid(pst_value)
        if not is_text(pst_value) or pst_value is "" then
            give back no
        end
        set pstv_i to 0
        while pstv_i < length(pst_value)
            if contains("0123456789", text.slice(pst_value, pstv_i, 1)) is no then
                give back no
            end
            set pstv_i to pstv_i + 1
        end
        give back yes
    end

    to proc_liveness_state_in(pls_pid, pls_expected_start, pls_root)
        // Returns "alive", "dead", "recycled", or "unknown". Lock liveness
        // binds both pid and process start time so a recycled pid cannot
        // inherit an old lock owner or block reclamation forever. Unknown
        // procfs states always fail closed (never reclaimed as stale).
        if finite_integer(pls_pid) is no then
            give back "unknown"
        end
        set pls_value to floor(pls_pid)
        if pls_value < 1 or pls_value > MAX_PROCESS_PID then
            give back "unknown"
        end
        set pls_declared to ""
        if pls_expected_start is not nothing then
            if not is_text(pls_expected_start) then
                give back "unknown"
            end
            set pls_declared to pls_expected_start
            if pls_declared is not "" and proc_start_text_valid(pls_declared) is no then
                give back "unknown"
            end
        end
        if pls_value is current_pid_from_proc(pls_root) then
            if pls_declared is not "" then
                set pls_current_start to proc_start_time_from_root(pls_root, pls_value)
                if pls_current_start is not "" and pls_current_start is not pls_declared then
                    give back "recycled"
                end
            end
            give back "alive"
        end
        if proc_liveness_trusted(pls_root) is no then
            // Without a trusted procfs identity probe, liveness is unknown.
            // Fail closed and never classify a possible live owner as dead.
            give back "unknown"
        end
        set pls_dir to pls_root + "/" + to_text(pls_value)
        set pls_stat_path to pls_dir + "/stat"
        set pls_stat_text to ""
        set pls_read_ok to yes
        try
            set pls_stat_text to files.read(pls_stat_path)
        catch pls_read_error
            set pls_read_ok to no
        end
        if pls_read_ok is no then
            set pls_dir_exists to yes
            try
                set pls_dir_exists to files.exists(pls_dir)
            catch pls_exists_error
                set pls_dir_exists to yes
            end
            if pls_dir_exists is no then
                give back "dead"
            end
            give back "unknown"
        end
        set pls_actual_pid to proc_stat_pid_from_text(pls_stat_text)
        set pls_actual_start to proc_start_time_from_text(pls_stat_text)
        if pls_actual_pid is not pls_value or pls_actual_start is "" then
            // Malformed or mismatched proc entries cannot prove either that
            // the recorded owner is alive or that it is the same process.
            give back "unknown"
        end
        if pls_declared is not "" then
            if pls_actual_start is not pls_declared then
                give back "recycled"
            end
        end
        give back "alive"
    end

    to process_alive_with_start_in(pas_pid, pas_expected_start, pas_root)
        give back proc_liveness_state_in(pas_pid, pas_expected_start, pas_root) is "alive"
    end

    to process_alive_in(pa_pid, pa_root)
        if finite_integer(pa_pid) is no then
            give back no
        end
        set pa_value to floor(pa_pid)
        if pa_value < 1 or pa_value > MAX_PROCESS_PID then
            give back no
        end
        if proc_liveness_trusted(pa_root) is no then
            // Without a trusted procfs identity probe, liveness is unknown.
            // Fail closed and never classify a possible live owner as dead.
            give back yes
        end
        give back proc_liveness_state_in(pa_value, nothing, pa_root) is "alive"
    end

    to process_alive(pa_pid)
        give back process_alive_in(pa_pid, "/proc")
    end

    to current_process_start_time()
        give back proc_start_time_from_root("/proc", current_pid())
    end

    to fallback_host_identity()
        if process_fallback_host_state is nothing then
            set fhh_seed to uuid.generate() + ":" + to_text(time.now().seconds) + ":" + to_text(time.now().nanoseconds) + ":" + to_text(fallback_process_pid())
            set fhh_digest to hash.sha256("app-restic:fallback-host:" + fhh_seed)
            set process_fallback_host_state to "unknown-host-" + text.slice(fhh_digest, 0, 32)
        end
        give back process_fallback_host_state
    end

    to current_host_from_proc(chfp_root)
        if is_text(chfp_root) and chfp_root is not "" then
            set chfp_name to ""
            try
                set chfp_name to trim(files.read(chfp_root + "/sys/kernel/hostname"))
            catch chfp_error
                set chfp_name to ""
            end
            if chfp_name is not "" then
                give back chfp_name
            end
        end
        give back fallback_host_identity()
    end

    to current_host()
        give back current_host_from_proc("/proc")
    end

    to current_host_useable()
        set chu_name to current_host()
        if not is_text(chu_name) or chu_name is "" then
            give back no
        end
        if starts_with(chu_name, "unknown-host-") then
            give back no
        end
        give back yes
    end

    to current_owner()
        give back "pid:" + to_text(current_pid())
    end

    to number_value(nv_value, nv_default)
        if nv_value is nothing then
            give back nv_default
        end
        if is_text(nv_value) then
            try
                give back to_number(nv_value)
            catch nv_error
                give back nv_default
            end
        end
        give back nv_value
    end

    to validation_budget_new()
        give back {used: 0, limit: MAX_VALIDATION_CHARS}
    end

    to validation_budget_charge(vbc_budget, vbc_chars)
        // Immutable validation budget: every charge returns a new budget and
        // never mutates the argument. Records have value semantics, so copies
        // and aliases cannot silently share or reset aggregate usage; callers
        // thread the returned budget explicitly through nested validators.
        if not is_record(vbc_budget) then
            give back {ok: no, budget: vbc_budget}
        end
        if finite_integer(vbc_chars) is no or vbc_chars < 0 then
            give back {ok: no, budget: vbc_budget}
        end
        set vbc_used to vbc_budget.used
        set vbc_limit to vbc_budget.limit
        if finite_integer(vbc_used) is no or finite_integer(vbc_limit) is no then
            give back {ok: no, budget: vbc_budget}
        end
        if vbc_used < 0 or vbc_limit < 0 or vbc_limit > MAX_VALIDATION_CHARS then
            give back {ok: no, budget: vbc_budget}
        end
        if vbc_chars > vbc_limit - vbc_used then
            give back {ok: no, budget: vbc_budget}
        end
        give back {ok: yes, budget: {used: vbc_used + vbc_chars, limit: vbc_limit}}
    end

    to validation_budget_get(vbg_repo, vbg_fresh)
        // Read-only baseline extraction for callers that thread an explicit
        // budget. Never writes into the repository record.
        if is_record(vbg_repo) then
            if vbg_fresh is no then
                if is_record(vbg_repo._validation_budget) then
                    give back vbg_repo._validation_budget
                end
            end
        end
        give back validation_budget_new()
    end

    to validation_charge(vc_budget, vc_chars)
        // Legacy boolean capacity check; no mutation. Use
        // validation_budget_charge when the updated budget must be threaded.
        give back validation_budget_charge(vc_budget, vc_chars).ok
    end

    to byte_table_allowed_budgeted(bta_value, bta_table, bta_budget)
        // Validate an ASCII-only grammar with one pass over the UTF-8 byte
        // list and a 256-entry lookup table. Validation work is charged to
        // the immutable aggregate budget threaded through the result.
        if not is_text(bta_value) or not is_list(bta_table) then
            give back {ok: no, budget: bta_budget}
        end
        set bta_bytes to []
        try
            set bta_bytes to bytes.from_text(bta_value)
        catch bta_error
            give back {ok: no, budget: bta_budget}
        end
        set bta_charged to validation_budget_charge(bta_budget, length(bta_bytes))
        if bta_charged.ok is no then
            give back {ok: no, budget: bta_charged.budget}
        end
        set bta_budget to bta_charged.budget
        set bta_len to length(bta_table)
        for each bta_byte in bta_bytes
            if not is_number(bta_byte) or floor(bta_byte) is not bta_byte then
                give back {ok: no, budget: bta_budget}
            end
            if bta_byte < 0 or bta_byte >= bta_len then
                give back {ok: no, budget: bta_budget}
            end
            if bta_table[bta_byte] is not 1 then
                give back {ok: no, budget: bta_budget}
            end
        end
        give back {ok: yes, budget: bta_budget}
    end

    to byte_table_allowed(bta_value, bta_table)
        give back byte_table_allowed_budgeted(bta_value, bta_table, validation_budget_new()).ok
    end

    to is_hex_text_budget(iht_value, iht_length, iht_budget)
        if not is_text(iht_value) or finite_integer(iht_length) is no then
            give back {ok: no, budget: iht_budget}
        end
        if iht_length < 0 or length(iht_value) is not iht_length then
            give back {ok: no, budget: iht_budget}
        end
        give back byte_table_allowed_budgeted(iht_value, HEX_DIGIT_TABLE, iht_budget)
    end

    to is_hex_text(iht_value, iht_length)
        give back is_hex_text_budget(iht_value, iht_length, validation_budget_new()).ok
    end

    to is_hex_string_budget(ihs_value, ihs_budget)
        if not is_text(ihs_value) then
            give back {ok: no, budget: ihs_budget}
        end
        if length(ihs_value) < 2 or length(ihs_value) % 2 is not 0 then
            give back {ok: no, budget: ihs_budget}
        end
        if length(ihs_value) > MAX_SEALED_TOKEN_CHARS then
            give back {ok: no, budget: ihs_budget}
        end
        give back byte_table_allowed_budgeted(ihs_value, HEX_DIGIT_TABLE, ihs_budget)
    end

    to is_hex_string(ihs_value)
        give back is_hex_string_budget(ihs_value, validation_budget_new()).ok
    end

    to is_valid_id_budget(ivi_value, ivi_budget)
        give back is_hex_text_budget(ivi_value, 64, ivi_budget)
    end

    to is_valid_id(ivi_value)
        give back is_valid_id_budget(ivi_value, validation_budget_new()).ok
    end

    to safe_id_text(sit_value)
        if is_valid_id(sit_value) then
            give back sit_value
        end
        give back hash.sha256("app-restic:invalid-id:" + json.stringify(sit_value))
    end

    to path_conclusively_absent(pca_path)
        // Prove absence from directory listings instead of parsing localized
        // OS error strings: walk upward until a readable directory listing is
        // found and confirm the next component is not present. Any unreadable
        // ancestor, non-directory ancestor, malformed path, or race returns no
        // so callers fail closed on unknown filesystem errors.
        if not is_text(pca_path) or pca_path is "" then
            give back no
        end
        set pca_current to pca_path
        set pca_guard to 0
        while pca_guard < 256
            set pca_guard to pca_guard + 1
            if pca_current is "" or pca_current is "/" or pca_current is "." then
                give back no
            end
            set pca_parent_raw to nothing
            set pca_name_raw to nothing
            try
                set pca_parent_raw to path.parent(pca_current)
                set pca_name_raw to path.filename(pca_current)
            catch pca_split_error
                give back no
            end
            if pca_parent_raw is nothing or pca_name_raw is nothing then
                give back no
            end
            set pca_parent to to_text(pca_parent_raw)
            set pca_name to to_text(pca_name_raw)
            if pca_parent is "" or pca_name is "" or pca_name is "." or pca_name is ".." then
                give back no
            end
            set pca_parent_stat to nothing
            set pca_parent_present to no
            try
                set pca_parent_stat to path.lstat(pca_parent)
                set pca_parent_present to yes
            catch pca_parent_error
                set pca_parent_present to no
            end
            if pca_parent_present is yes then
                if is_record(pca_parent_stat) is no then
                    give back no
                end
                set pca_list_parent to pca_parent
                if pca_parent_stat.is_symlink is yes or pca_parent_stat.kind is "symlink" then
                    // Pinned descriptor paths such as /proc/self/fd/NN are
                    // symlinks to real directories. Resolve them explicitly
                    // before inspecting the directory; dangling or
                    // unreadable symlinks stay fail-closed.
                    set pca_parent_real to path_real_text(pca_parent)
                    if pca_parent_real is "" then
                        give back no
                    end
                    set pca_real_stat to safe_lstat(pca_parent_real)
                    if is_record(pca_real_stat) is no or pca_real_stat.is_symlink is yes then
                        give back no
                    end
                    if pca_real_stat.kind is not "directory" then
                        give back yes
                    end
                    set pca_list_parent to pca_parent_real
                else if pca_parent_stat.kind is not "directory" then
                    // Parent exists as a non-symlink non-directory (for
                    // example a regular file): a child path cannot exist.
                    give back yes
                end
                set pca_entries to []
                try
                    set pca_entries to path.list(pca_list_parent)
                catch pca_list_error
                    give back no
                end
                if is_list(pca_entries) is no then
                    give back no
                end
                for each pca_entry in pca_entries
                    if is_text(pca_entry) and pca_entry is pca_name then
                        give back no
                    end
                    if is_text(pca_entry) and (pca_list_parent + "/" + pca_name) is pca_entry then
                        give back no
                    end
                end
                give back yes
            end
            if pca_parent is pca_current then
                give back no
            end
            set pca_current to pca_parent
        end
        give back no
    end

    to safe_lstat_detail(sld_path)
        // Return structured classification alongside the raw OS error kind.
        // Conclusive absence is proven by parent-listing inspection rather
        // than English substrings or attacker-influenced message text, so a
        // localized or spoofed permission/I/O error can never be misclassified
        // as missing.
        if not is_text(sld_path) or sld_path is "" then
            give back {ok: no, stat: nothing, conclusive_missing: no, classification: "invalid", error_kind: "Malformed", error: "Path is malformed."}
        end
        try
            set sld_stat to path.lstat(sld_path)
            give back {ok: yes, stat: sld_stat, conclusive_missing: no, classification: "present", error_kind: "", error: ""}
        catch error of Error sld_error
            set sld_message to ""
            try
                set sld_message to to_text(sld_error.message)
            catch sld_msg_error
                set sld_message to ""
            end
            set sld_kind to ""
            try
                set sld_kind to to_text(sld_error.kind)
            catch sld_kind_error
                set sld_kind to ""
            end
            set sld_missing to no
            if sld_kind is "Io" then
                set sld_missing to path_conclusively_absent(sld_path)
            end
            set sld_classification to "error"
            if sld_missing is yes then
                set sld_classification to "missing"
            end
            give back {ok: no, stat: nothing, conclusive_missing: sld_missing, classification: sld_classification, error_kind: sld_kind, error: sld_message}
        end
    end

    to safe_lstat(sl_path)
        set sl_detail to safe_lstat_detail(sl_path)
        if sl_detail.ok is yes then
            give back sl_detail.stat
        end
        give back nothing
    end

    to is_symlink_path(isp_path)
        // Fail-closed predicate: return yes for malformed or unprobeable paths
        // (permission/I/O/unknown errors). Only a present non-symlink or a
        // conclusively absent path returns no.
        if not is_text(isp_path) or isp_path is "" then
            give back yes
        end
        set isp_detail to safe_lstat_detail(isp_path)
        if isp_detail.ok is yes then
            set isp_stat to isp_detail.stat
            if is_record(isp_stat) is no then
                give back yes
            end
            if isp_stat.is_symlink is yes or isp_stat.kind is "symlink" then
                give back yes
            end
            give back no
        end
        if isp_detail.conclusive_missing is yes then
            give back no
        end
        give back yes
    end

    to path_real_text(prt_path)
        if not is_text(prt_path) or prt_path is "" then
            give back ""
        end
        try
            give back to_text(path.realpath(prt_path))
        catch prt_error
            give back ""
        end
    end

    to path_is_under(piu_base, piu_candidate)
        if not is_text(piu_base) or not is_text(piu_candidate) then
            give back no
        end
        if piu_base is "" or piu_candidate is "" then
            give back no
        end
        if piu_candidate is piu_base then
            give back yes
        end
        if piu_base is "/" then
            give back starts_with(piu_candidate, "/")
        end
        give back starts_with(piu_candidate, piu_base + "/")
    end

    to path_join_text(pjt_base, pjt_name)
        try
            give back to_text(path.join(pjt_base, pjt_name))
        catch pjt_error
            give back ""
        end
    end

    to path_same_file_text(psft_left, psft_right)
        if not is_text(psft_left) or psft_left is "" or not is_text(psft_right) or psft_right is "" then
            give back no
        end
        try
            if path.same_file(psft_left, psft_right) is yes then
                give back yes
            end
        catch psft_error
            give back no
        end
        give back no
    end

    to live_fd_names()
        set lfn_out to []
        set lfn_list to path.list("/proc/self/fd")
        for each lfn_entry in lfn_list
            set lfn_name to to_text(lfn_entry)
            if path_real_text("/proc/self/fd/" + lfn_name) is not "" then
                append("lfn_out", lfn_name)
            end
        end
        give back lfn_out
    end

    to pinned_new_fd_path(pnf_before, pnf_after, pnf_target_real)
        if not is_list(pnf_before) or not is_list(pnf_after) or not is_text(pnf_target_real) or pnf_target_real is "" then
            give back ""
        end
        set pnf_matches to []
        for each pnf_entry in pnf_after
            set pnf_was_present to no
            for each pnf_old in pnf_before
                if pnf_old is pnf_entry then
                    set pnf_was_present to yes
                end
            end
            if pnf_was_present is no then
                set pnf_candidate to "/proc/self/fd/" + to_text(pnf_entry)
                if path_real_text(pnf_candidate) is pnf_target_real then
                    if path_same_file_text(pnf_candidate, pnf_target_real) is yes then
                        append("pnf_matches", pnf_candidate)
                    end
                end
            end
        end
        if length(pnf_matches) is not 1 then
            give back ""
        end
        give back pnf_matches[0]
    end

    to fdinfo_path_for_fd(fpf_fd_path)
        if not is_text(fpf_fd_path) or not starts_with(fpf_fd_path, "/proc/self/fd/") then
            give back ""
        end
        set fpf_tail to text.slice(fpf_fd_path, length("/proc/self/fd/"), length(fpf_fd_path) - length("/proc/self/fd/"))
        if fpf_tail is "" or contains(fpf_tail, "/") then
            give back ""
        end
        give back "/proc/self/fdinfo/" + fpf_tail
    end

    to fd_pin_identity(fpi_fd_path)
        // Read the procfs fdinfo identity for a pinned descriptor. Combined
        // with the stored mnt_id/ino at store_open, this lets later checks tell
        // a still-open descriptor for a moved/replaced directory from a closed
        // descriptor number that the OS recycled for another object.
        set fpi_info_path to fdinfo_path_for_fd(fpi_fd_path)
        if fpi_info_path is "" then
            give back {ok: no, mnt_id: "", ino: "", flags: ""}
        end
        set fpi_text to ""
        try
            set fpi_text to files.read(fpi_info_path)
        catch fpi_read_error
            give back {ok: no, mnt_id: "", ino: "", flags: ""}
        end
        if not is_text(fpi_text) or fpi_text is "" then
            give back {ok: no, mnt_id: "", ino: "", flags: ""}
        end
        set fpi_mnt to ""
        set fpi_ino to ""
        set fpi_flags to ""
        for each fpi_line in split(fpi_text, "\n")
            set fpi_trimmed to trim(fpi_line)
            set fpi_colon to text.index_of(fpi_trimmed, ":")
            if fpi_colon is not nothing then
                set fpi_key to trim(text.slice(fpi_trimmed, 0, fpi_colon))
                set fpi_val to trim(text.slice(fpi_trimmed, fpi_colon + 1, length(fpi_trimmed) - fpi_colon - 1))
                if fpi_key is "mnt_id" then
                    set fpi_mnt to fpi_val
                else if fpi_key is "ino" then
                    set fpi_ino to fpi_val
                else if fpi_key is "flags" then
                    set fpi_flags to fpi_val
                end
            end
        end
        if fpi_mnt is "" or fpi_ino is "" then
            give back {ok: no, mnt_id: "", ino: "", flags: ""}
        end
        give back {ok: yes, mnt_id: fpi_mnt, ino: fpi_ino, flags: fpi_flags}
    end

    to text_byte_length_capped(tbl_text, tbl_limit)
        // Exact UTF-8 byte length without materializing a whole-file byte list.
        // Processes bounded text slices so large capped fallbacks stay bounded
        // in working memory; returns early when the limit is exceeded.
        if not is_text(tbl_text) then
            give back -1
        end
        if finite_number(tbl_limit) is no then
            give back -1
        end
        if tbl_limit < 0 then
            give back -1
        end
        set tbl_total to 0
        set tbl_pos to 0
        set tbl_len to length(tbl_text)
        while tbl_pos < tbl_len
            set tbl_count to 65536
            if tbl_pos + tbl_count > tbl_len then
                set tbl_count to tbl_len - tbl_pos
            end
            set tbl_chunk to text.slice(tbl_text, tbl_pos, tbl_count)
            try
                set tbl_bytes to length(bytes.from_text(tbl_chunk))
            catch tbl_error
                give back -1
            end
            set tbl_total to tbl_total + tbl_bytes
            if tbl_total > tbl_limit then
                give back tbl_total
            end
            set tbl_pos to tbl_pos + tbl_count
        end
        give back tbl_total
    end

    to safe_text_byte_length_capped(stbl_text, stbl_limit)
        // Bounded UTF-8 byte length for untrusted stored/input text. Never
        // raises: invalid text returns -1 so callers can emit structured
        // repository-integrity errors instead of uncaught interpreter errors.
        set stbl_result to -1
        try
            set stbl_result to text_byte_length_capped(stbl_text, stbl_limit)
        catch stbl_error
            set stbl_result to -1
        end
        give back stbl_result
    end

    to is_pinned_fd_path_text(ipfp_path)
        if not is_text(ipfp_path) then
            give back no
        end
        if not starts_with(ipfp_path, "/proc/self/fd/") then
            give back no
        end
        set ipfp_tail to text.slice(ipfp_path, length("/proc/self/fd/"), length(ipfp_path) - length("/proc/self/fd/"))
        if ipfp_tail is "" or contains(ipfp_tail, "/") then
            give back no
        end
        set ipfp_i to 0
        while ipfp_i < length(ipfp_tail)
            if contains("0123456789", text.slice(ipfp_tail, ipfp_i, 1)) is no then
                give back no
            end
            set ipfp_i to ipfp_i + 1
        end
        give back yes
    end

    to bounded_read_path_stat(brps_path)
        if not is_text(brps_path) or brps_path is "" then
            give back nothing
        end
        if is_pinned_fd_path_text(brps_path) then
            set brps_link_stat to safe_lstat(brps_path)
            if is_record(brps_link_stat) is no then
                give back nothing
            end
            if brps_link_stat.is_symlink is no and brps_link_stat.kind is not "symlink" then
                give back nothing
            end
            set brps_real to path_real_text(brps_path)
            if brps_real is "" or path_same_file_text(brps_path, brps_real) is no then
                give back nothing
            end
            set brps_stat to safe_lstat(brps_real)
            if is_record(brps_stat) is no or brps_stat.is_symlink is yes or brps_stat.kind is not "file" then
                give back nothing
            end
            give back brps_stat
        end
        set brps_stat to safe_lstat(brps_path)
        if is_record(brps_stat) is no or brps_stat.is_symlink is yes or brps_stat.kind is not "file" then
            give back nothing
        end
        set brps_real to path_real_text(brps_path)
        if brps_real is "" or path_same_file_text(brps_path, brps_real) is no then
            give back nothing
        end
        give back brps_stat
    end

    to read_handle_text_capped_at(rhca_handle, rhca_check_path, rhca_expected, rhca_max)
        if not is_record(rhca_handle) then
            give back {ok: no, text: "", reason: "invalid", fallback: no}
        end
        if finite_integer(rhca_expected) is no then
            give back {ok: no, text: "", reason: "invalid", fallback: no}
        end
        if rhca_expected < 0 then
            give back {ok: no, text: "", reason: "invalid", fallback: no}
        end
        if finite_integer(rhca_max) is no then
            give back {ok: no, text: "", reason: "invalid", fallback: no}
        end
        if rhca_max < 0 then
            give back {ok: no, text: "", reason: "invalid", fallback: no}
        end
        if rhca_expected > rhca_max then
            give back {ok: no, text: "", reason: "cap", fallback: no}
        end
        set rhca_lines to []
        set rhca_content_bytes to 0
        set rhca_count to 0
        set rhca_more to yes
        set rhca_failed to ""
        while rhca_more is yes
            if rhca_check_path is not "" then
                set rhca_pre_stat to bounded_read_path_stat(rhca_check_path)
                if is_record(rhca_pre_stat) is no or valid_nonnegative_integer(rhca_pre_stat.size, nothing) is no or rhca_pre_stat.size is not rhca_expected or rhca_pre_stat.size > rhca_max then
                    set rhca_failed to "changed"
                    set rhca_more to no
                end
            end
            if rhca_failed is "" then
                set rhca_line to nothing
                try
                    set rhca_line to files.next_line(rhca_handle)
                catch rhca_read_error
                    set rhca_failed to "read"
                    set rhca_more to no
                end
                if rhca_failed is "" then
                    if rhca_check_path is not "" then
                        set rhca_post_stat to bounded_read_path_stat(rhca_check_path)
                        if is_record(rhca_post_stat) is no or valid_nonnegative_integer(rhca_post_stat.size, nothing) is no or rhca_post_stat.size is not rhca_expected or rhca_post_stat.size > rhca_max then
                            set rhca_failed to "changed"
                            set rhca_more to no
                        end
                    end
                end
                if rhca_failed is "" then
                    if rhca_line is nothing then
                        set rhca_more to no
                    else if not is_text(rhca_line) then
                        set rhca_failed to "read"
                        set rhca_more to no
                    else
                        set rhca_line_bytes to text_byte_length_capped(rhca_line, rhca_max)
                        if rhca_line_bytes < 0 then
                            set rhca_failed to "read"
                            set rhca_more to no
                        else if rhca_line_bytes > rhca_max then
                            // Check bounds before appending so an empty-line or
                            // oversized line cannot grow the list beyond cap.
                            set rhca_failed to "cap"
                            set rhca_more to no
                        else if rhca_count >= MAX_STREAM_LINES then
                            // Too many lines to reconstruct safely in memory; let
                            // the caller use the exact bounded raw fallback.
                            give back {ok: no, text: "", reason: "line-endings", fallback: yes}
                        else
                            set rhca_next_count to rhca_count + 1
                            set rhca_next_content to rhca_content_bytes + rhca_line_bytes
                            set rhca_next_lower to rhca_next_content + rhca_next_count - 1
                            if rhca_next_lower > rhca_expected then
                                set rhca_failed to "changed"
                                set rhca_more to no
                            else if rhca_next_lower > rhca_max then
                                set rhca_failed to "cap"
                                set rhca_more to no
                            else
                                set rhca_content_bytes to rhca_next_content
                                set rhca_count to rhca_next_count
                                append("rhca_lines", rhca_line)
                            end
                        end
                    end
                end
            end
        end
        if rhca_failed is not "" then
            give back {ok: no, text: "", reason: rhca_failed, fallback: no}
        end
        if rhca_count is 0 then
            if rhca_expected is 0 then
                give back {ok: yes, text: "", reason: "", fallback: no}
            end
            give back {ok: no, text: "", reason: "changed", fallback: no}
        end
        set rhca_joined to join(rhca_lines, "\n")
        set rhca_lower_bytes to rhca_content_bytes + rhca_count - 1
        if rhca_lower_bytes is rhca_expected then
            // Minimum-length encoding: all separators are single LF bytes and
            // there is no trailing terminator, so this reconstruction is
            // uniquely determined by the byte total.
            give back {ok: yes, text: rhca_joined, reason: "", fallback: no}
        end
        if rhca_count is 1 and rhca_lower_bytes + 1 is rhca_expected then
            // A single line plus exactly one extra byte can only be the LF
            // terminator; CRLF adds two bytes and takes the exact fallback.
            give back {ok: yes, text: rhca_joined + "\n", reason: "", fallback: no}
        end
        // next_line strips both LF and CRLF, so any other total length is
        // ambiguous between uniform LF/CRLF and mixed terminators (for example
        // "a\r\nb" and "a\nb\n" both have length 4). Never guess: request
        // exact raw fallback so mixed endings fail closed.
        give back {ok: no, text: "", reason: "line-endings", fallback: yes}
    end

    to read_handle_text_capped_verified(rhv_handle, rhv_path, rhv_expected, rhv_max)
        // The pinned-descriptor path is lstat-validated before every line so a
        // file that grows or is swapped after open is rejected at read time.
        // Redblue core still materializes one complete line inside next_line;
        // this preflight bounds the descriptor's declared size to max but the
        // lack of a streaming bounded-line primitive remains a core blocker
        // tracked in RESTIC-005/RESTIC-APP-011.
        if not is_text(rhv_path) or rhv_path is "" then
            give back {ok: no, text: "", reason: "invalid", fallback: no}
        end
        if bounded_read_path_stat(rhv_path) is nothing then
            give back {ok: no, text: "", reason: "changed", fallback: no}
        end
        give back read_handle_text_capped_at(rhv_handle, rhv_path, rhv_expected, rhv_max)
    end

    to read_handle_text_capped(rhc_handle, rhc_expected, rhc_max)
        give back read_handle_text_capped_at(rhc_handle, "", rhc_expected, rhc_max)
    end

    to text_line_endings_uniform(teu_text)
        if not is_text(teu_text) then
            give back no
        end
        if contains(teu_text, "\r") is no then
            give back yes
        end
        set teu_without_crlf to replace(teu_text, "\r\n", "")
        if contains(teu_without_crlf, "\r") then
            give back no
        end
        if contains(teu_without_crlf, "\n") then
            give back no
        end
        give back yes
    end

    to kernel_random_uuid()
        try
            set kru_value to trim(files.read("/proc/sys/kernel/random/uuid"))
            if is_hex_text(replace(kru_value, "-", ""), 32) then
                give back replace(kru_value, "-", "")
            end
        catch kru_error
        end
        // Fail closed when the OS CSPRNG is unavailable: key, nonce, and
        // lock-token generation must never fall back to a predictable source.
        give back ""
    end

    to valid_random_hex_count(vrhc_count)
        if finite_integer(vrhc_count) is no then
            give back no
        end
        if vrhc_count <= 0 or vrhc_count > MAX_RANDOM_HEX_CHARS then
            give back no
        end
        give back yes
    end

    to random_hex_from_draws(rhd_count, rhd_draws)
        if valid_random_hex_count(rhd_count) is no or not is_list(rhd_draws) then
            give back ""
        end
        set rhd_wanted to rhd_count
        set rhd_out to ""
        set rhd_cursor to 0
        while length(rhd_out) < rhd_wanted
            if rhd_cursor + 2 >= length(rhd_draws) then
                give back ""
            end
            set rhd_draw_a to rhd_draws[rhd_cursor]
            set rhd_draw_b to rhd_draws[rhd_cursor + 1]
            set rhd_draw_c to rhd_draws[rhd_cursor + 2]
            set rhd_cursor to rhd_cursor + 3
            if not is_text(rhd_draw_a) or not is_text(rhd_draw_b) or not is_text(rhd_draw_c) then
                give back ""
            end
            if is_hex_text(rhd_draw_a, 32) is no or is_hex_text(rhd_draw_b, 32) is no or is_hex_text(rhd_draw_c, 32) is no then
                give back ""
            end
            set rhd_material to rhd_draw_a + ":" + rhd_draw_b + ":" + rhd_draw_c + ":" + to_text(current_pid()) + ":" + to_text(time.now().nanoseconds)
            set rhd_out to rhd_out + hash.sha256(rhd_material)
        end
        give back text.slice(rhd_out, 0, rhd_wanted)
    end

    to random_hex(rh_count)
        if valid_random_hex_count(rh_count) is no then
            give back ""
        end
        set rh_wanted to rh_count
        set rh_blocks to floor((rh_wanted + 31) / 32)
        set rh_needed_draws to rh_blocks * 3
        set rh_draws to []
        while length(rh_draws) < rh_needed_draws
            set rh_draw_a to kernel_random_uuid()
            set rh_draw_b to kernel_random_uuid()
            set rh_draw_c to kernel_random_uuid()
            if rh_draw_a is "" or rh_draw_b is "" or rh_draw_c is "" then
                give back ""
            end
            append("rh_draws", rh_draw_a)
            append("rh_draws", rh_draw_b)
            append("rh_draws", rh_draw_c)
        end
        give back random_hex_from_draws(rh_wanted, rh_draws)
    end

    to fresh_nonce()
        give back random_hex(32)
    end


    to exact_read_validate_path(ervp_path, ervp_expected, ervp_max, ervp_required_real)
        // lstat the caller-supplied path before resolving it. A pinned
        // /proc/self/fd/<digits> descriptor link is the only symlink accepted,
        // and it is resolved only to validate the already-open regular target.
        if not is_text(ervp_path) or ervp_path is "" then
            give back {ok: no, real: "", source: ""}
        end
        set ervp_pinned to is_pinned_fd_path_text(ervp_path)
        set ervp_pre to safe_lstat(ervp_path)
        if is_record(ervp_pre) is no then
            give back {ok: no, real: "", source: ""}
        end
        if ervp_pinned is yes then
            if ervp_pre.is_symlink is no and ervp_pre.kind is not "symlink" then
                give back {ok: no, real: "", source: ""}
            end
            set ervp_fdinfo to fdinfo_path_for_fd(ervp_path)
            if ervp_fdinfo is "" or safe_lstat(ervp_fdinfo) is nothing then
                give back {ok: no, real: "", source: ""}
            end
        else
            if ervp_pre.is_symlink is yes or ervp_pre.kind is not "file" then
                give back {ok: no, real: "", source: ""}
            end
            if valid_nonnegative_integer(ervp_pre.size, nothing) is no or ervp_pre.size is not ervp_expected or ervp_pre.size > ervp_max then
                give back {ok: no, real: "", source: ""}
            end
        end
        set ervp_real to path_real_text(ervp_path)
        if ervp_real is "" then
            give back {ok: no, real: "", source: ""}
        end
        if ervp_required_real is not "" and ervp_real is not ervp_required_real then
            give back {ok: no, real: "", source: ""}
        end
        if path_same_file_text(ervp_path, ervp_real) is no then
            give back {ok: no, real: "", source: ""}
        end
        set ervp_target_stat to safe_lstat(ervp_real)
        if is_record(ervp_target_stat) is no or ervp_target_stat.is_symlink is yes or ervp_target_stat.kind is not "file" then
            give back {ok: no, real: "", source: ""}
        end
        if valid_nonnegative_integer(ervp_target_stat.size, nothing) is no or ervp_target_stat.size is not ervp_expected or ervp_target_stat.size > ervp_max then
            give back {ok: no, real: "", source: ""}
        end
        if ervp_pinned is no then
            set ervp_recheck to safe_lstat(ervp_path)
            if is_record(ervp_recheck) is no or ervp_recheck.is_symlink is yes or ervp_recheck.kind is not "file" or valid_nonnegative_integer(ervp_recheck.size, nothing) is no or ervp_recheck.size is not ervp_expected then
                give back {ok: no, real: "", source: ""}
            end
            if path_real_text(ervp_path) is not ervp_real then
                give back {ok: no, real: "", source: ""}
            end
            give back {ok: yes, real: ervp_real, source: ervp_real}
        end
        give back {ok: yes, real: ervp_real, source: ervp_path}
    end

    to exact_temp_cleanup(etc_path)
        if not is_text(etc_path) or etc_path is "" then
            give back nothing
        end
        try
            if files.exists(etc_path) then
                files.delete(etc_path)
            end
        catch etc_error
        end
        give back nothing
    end

    to exact_bounded_private_copy_read(ebpc_source_path, ebpc_expected, ebpc_max, ebpc_budget)
        // Raw byte materialization for ambiguous/mixed line endings after a
        // bounded line preflight. Only an already-pinned /proc/self/fd/N source
        // descriptor is accepted. Its bytes are copied into a private
        // CSPRNG-named exclusive temp, the temp descriptor is pinned, both
        // descriptors' sizes are revalidated against the expected/max bounds,
        // the temp pathname is unlinked, and only the unlinked private
        // descriptor is read (files.read) after the budget charge. No raw read
        // or copy ever resolves a caller-mutable source pathname.
        if not is_text(ebpc_source_path) or ebpc_source_path is "" then
            give back {ok: no, text: "", reason: "invalid", budget: ebpc_budget}
        end
        if finite_integer(ebpc_expected) is no or finite_integer(ebpc_max) is no or ebpc_expected < 0 or ebpc_max < 0 or ebpc_expected > ebpc_max or ebpc_max > MAX_SOURCE_FILE_BYTES then
            give back {ok: no, text: "", reason: "cap", budget: ebpc_budget}
        end
        if is_pinned_fd_path_text(ebpc_source_path) is no then
            give back {ok: no, text: "", reason: "changed", budget: ebpc_budget}
        end
        set ebpc_source_stat to bounded_read_path_stat(ebpc_source_path)
        if is_record(ebpc_source_stat) is no or valid_nonnegative_integer(ebpc_source_stat.size, nothing) is no or ebpc_source_stat.size is not ebpc_expected or ebpc_source_stat.size > ebpc_max then
            give back {ok: no, text: "", reason: "changed", budget: ebpc_budget}
        end
        set ebpc_rand to random_hex(16)
        if ebpc_rand is "" then
            give back {ok: no, text: "", reason: "read", budget: ebpc_budget}
        end
        set ebpc_tmp to "/tmp/app-restic-bounded-" + ebpc_rand
        set ebpc_created to no
        try
            set ebpc_created to files.create_exclusive(ebpc_tmp, "")
        catch ebpc_create_error
            set ebpc_created to no
        end
        if ebpc_created is not yes then
            give back {ok: no, text: "", reason: "read", budget: ebpc_budget}
        end
        set ebpc_copied to yes
        try
            files.copy(ebpc_source_path, ebpc_tmp)
        catch ebpc_copy_error
            set ebpc_copied to no
        end
        if ebpc_copied is no then
            exact_temp_cleanup(ebpc_tmp)
            give back {ok: no, text: "", reason: "read", budget: ebpc_budget}
        end
        set ebpc_fds_before to []
        try
            set ebpc_fds_before to live_fd_names()
        catch ebpc_fd_before_error
            exact_temp_cleanup(ebpc_tmp)
            give back {ok: no, text: "", reason: "read", budget: ebpc_budget}
        end
        set ebpc_handle to nothing
        try
            set ebpc_handle to files.open_lines(ebpc_tmp)
        catch ebpc_open_error
            set ebpc_handle to nothing
        end
        if ebpc_handle is nothing then
            exact_temp_cleanup(ebpc_tmp)
            give back {ok: no, text: "", reason: "read", budget: ebpc_budget}
        end
        set ebpc_fds_after to []
        set ebpc_fd_ok to yes
        try
            set ebpc_fds_after to live_fd_names()
        catch ebpc_fd_after_error
            set ebpc_fd_ok to no
        end
        set ebpc_tmp_real to ""
        if ebpc_fd_ok is yes then
            set ebpc_tmp_real to path_real_text(ebpc_tmp)
        end
        set ebpc_tmp_fd to ""
        if ebpc_fd_ok is yes and ebpc_tmp_real is not "" then
            set ebpc_tmp_fd to pinned_new_fd_path(ebpc_fds_before, ebpc_fds_after, ebpc_tmp_real)
        end
        if ebpc_fd_ok is no or ebpc_tmp_real is "" or ebpc_tmp_fd is "" then
            try
                files.close(ebpc_handle)
            catch ebpc_close_error
            end
            exact_temp_cleanup(ebpc_tmp)
            give back {ok: no, text: "", reason: "read", budget: ebpc_budget}
        end
        set ebpc_tmp_stat to bounded_read_path_stat(ebpc_tmp_fd)
        set ebpc_post_src_stat to bounded_read_path_stat(ebpc_source_path)
        if is_record(ebpc_tmp_stat) is no or valid_nonnegative_integer(ebpc_tmp_stat.size, nothing) is no then
            try
                files.close(ebpc_handle)
            catch ebpc_close_error
            end
            exact_temp_cleanup(ebpc_tmp)
            give back {ok: no, text: "", reason: "read", budget: ebpc_budget}
        end
        if ebpc_tmp_stat.size > ebpc_max then
            try
                files.close(ebpc_handle)
            catch ebpc_close_error
            end
            exact_temp_cleanup(ebpc_tmp)
            give back {ok: no, text: "", reason: "cap", budget: ebpc_budget}
        end
        if ebpc_tmp_stat.size is not ebpc_expected then
            try
                files.close(ebpc_handle)
            catch ebpc_close_error
            end
            exact_temp_cleanup(ebpc_tmp)
            give back {ok: no, text: "", reason: "changed", budget: ebpc_budget}
        end
        if is_record(ebpc_post_src_stat) is no or valid_nonnegative_integer(ebpc_post_src_stat.size, nothing) is no or ebpc_post_src_stat.size is not ebpc_expected or ebpc_post_src_stat.size > ebpc_max then
            try
                files.close(ebpc_handle)
            catch ebpc_close_error
            end
            exact_temp_cleanup(ebpc_tmp)
            give back {ok: no, text: "", reason: "changed", budget: ebpc_budget}
        end
        set ebpc_charge to validation_budget_charge(ebpc_budget, ebpc_expected)
        if ebpc_charge.ok is no then
            try
                files.close(ebpc_handle)
            catch ebpc_close_error
            end
            exact_temp_cleanup(ebpc_tmp)
            give back {ok: no, text: "", reason: "cap", budget: ebpc_charge.budget}
        end
        // Unlink the private temp while its descriptor stays pinned, so the
        // subsequent raw read resolves only the unlinked private inode.
        set ebpc_unlinked to no
        try
            files.delete(ebpc_tmp)
            if files.exists(ebpc_tmp) is no then
                set ebpc_unlinked to yes
            end
        catch ebpc_unlink_error
            set ebpc_unlinked to no
        end
        if ebpc_unlinked is no then
            try
                files.close(ebpc_handle)
            catch ebpc_close_error
            end
            exact_temp_cleanup(ebpc_tmp)
            give back {ok: no, text: "", reason: "read", budget: ebpc_charge.budget}
        end
        set ebpc_raw to ""
        set ebpc_read_ok to yes
        try
            set ebpc_raw to files.read(ebpc_tmp_fd)
        catch ebpc_read_error
            set ebpc_read_ok to no
        end
        try
            files.close(ebpc_handle)
        catch ebpc_close_error
        end
        if ebpc_read_ok is no or not is_text(ebpc_raw) then
            give back {ok: no, text: "", reason: "read", budget: ebpc_charge.budget}
        end
        set ebpc_raw_bytes to text_byte_length_capped(ebpc_raw, ebpc_max)
        if ebpc_raw_bytes < 0 then
            give back {ok: no, text: "", reason: "read", budget: ebpc_charge.budget}
        end
        if ebpc_raw_bytes > ebpc_max then
            give back {ok: no, text: "", reason: "cap", budget: ebpc_charge.budget}
        end
        if ebpc_raw_bytes is not ebpc_expected then
            give back {ok: no, text: "", reason: "changed", budget: ebpc_charge.budget}
        end
        give back {ok: yes, text: ebpc_raw, reason: "", budget: ebpc_charge.budget}
    end

    to exact_path_scan_bounded_budget(epsb_path, epsb_expected, epsb_max, epsb_budget)
        // Stream the validated source line by line under an explicit immutable
        // validation budget and the MAX_STREAM_LINES ceiling. The source path
        // is pinned through /proc/self/fd/N before any scan; ambiguous-ending
        // fallback copies from that pinned descriptor into a bounded private
        // temp and never applies raw files.read to the mutable source path.
        if not is_text(epsb_path) or epsb_path is "" then
            give back {ok: no, text: "", reason: "invalid", budget: epsb_budget}
        end
        if finite_integer(epsb_expected) is no or epsb_expected < 0 then
            give back {ok: no, text: "", reason: "invalid", budget: epsb_budget}
        end
        if finite_integer(epsb_max) is no or epsb_max < 0 then
            give back {ok: no, text: "", reason: "invalid", budget: epsb_budget}
        end
        if epsb_expected > epsb_max then
            give back {ok: no, text: "", reason: "cap", budget: epsb_budget}
        end
        if epsb_expected > MAX_SOURCE_FILE_BYTES or epsb_max > MAX_SOURCE_FILE_BYTES then
            give back {ok: no, text: "", reason: "cap", budget: epsb_budget}
        end
        set epsb_pre_stat to bounded_read_path_stat(epsb_path)
        if is_record(epsb_pre_stat) is no or valid_nonnegative_integer(epsb_pre_stat.size, nothing) is no or epsb_pre_stat.size is not epsb_expected or epsb_pre_stat.size > epsb_max then
            give back {ok: no, text: "", reason: "changed", budget: epsb_budget}
        end
        set epsb_fd_path to epsb_path
        if is_pinned_fd_path_text(epsb_path) is no then
            set epsb_pre_real to path_real_text(epsb_path)
            if epsb_pre_real is "" then
                give back {ok: no, text: "", reason: "changed", budget: epsb_budget}
            end
            set epsb_fds_before to []
            try
                set epsb_fds_before to live_fd_names()
            catch epsb_fd_error
                give back {ok: no, text: "", reason: "read", budget: epsb_budget}
            end
            set epsb_pin_handle to nothing
            try
                set epsb_pin_handle to files.open_lines(epsb_path)
            catch epsb_pin_open_error
                give back {ok: no, text: "", reason: "read", budget: epsb_budget}
            end
            if epsb_pin_handle is nothing then
                give back {ok: no, text: "", reason: "read", budget: epsb_budget}
            end
            set epsb_fds_after to []
            try
                set epsb_fds_after to live_fd_names()
            catch epsb_fd_after_error
                try
                    files.close(epsb_pin_handle)
                catch epsb_pin_close_error
                end
                give back {ok: no, text: "", reason: "read", budget: epsb_budget}
            end
            set epsb_fd_path to pinned_new_fd_path(epsb_fds_before, epsb_fds_after, epsb_pre_real)
            if epsb_fd_path is "" then
                try
                    files.close(epsb_pin_handle)
                catch epsb_pin_close_error
                end
                give back {ok: no, text: "", reason: "read", budget: epsb_budget}
            end
        end
        set epsb_handle to nothing
        try
            set epsb_handle to files.open_lines(epsb_fd_path)
        catch epsb_open_error
            set epsb_handle to nothing
        end
        if epsb_handle is nothing then
            if is_pinned_fd_path_text(epsb_path) is no then
                try
                    files.close(epsb_pin_handle)
                catch epsb_pin_close_error
                end
            end
            give back {ok: no, text: "", reason: "read", budget: epsb_budget}
        end
        set epsb_lines to []
        set epsb_content_bytes to 0
        set epsb_count to 0
        set epsb_overflow to no
        set epsb_more to yes
        set epsb_failed to ""
        while epsb_more is yes and epsb_failed is "" and epsb_overflow is no
            set epsb_stat to bounded_read_path_stat(epsb_fd_path)
            if is_record(epsb_stat) is no or valid_nonnegative_integer(epsb_stat.size, nothing) is no or epsb_stat.size is not epsb_expected then
                set epsb_failed to "changed"
            else if epsb_stat.size > epsb_max then
                set epsb_failed to "cap"
            else if epsb_count >= MAX_STREAM_LINES then
                set epsb_overflow to yes
                set epsb_lines to []
                set epsb_more to no
            else
                set epsb_line to nothing
                try
                    set epsb_line to files.next_line(epsb_handle)
                catch epsb_read_error
                    set epsb_failed to "read"
                end
                if epsb_failed is "" then
                    if epsb_line is nothing then
                        set epsb_more to no
                    else if not is_text(epsb_line) then
                        set epsb_failed to "read"
                    else
                        set epsb_line_bytes to text_byte_length_capped(epsb_line, epsb_max)
                        if epsb_line_bytes < 0 then
                            set epsb_failed to "read"
                        else if epsb_line_bytes > epsb_max then
                            set epsb_failed to "cap"
                        else
                            set epsb_line_charge to validation_budget_charge(epsb_budget, epsb_line_bytes)
                            if epsb_line_charge.ok is no then
                                set epsb_failed to "cap"
                            else
                                set epsb_budget to epsb_line_charge.budget
                                set epsb_next_content to epsb_content_bytes + epsb_line_bytes
                                set epsb_next_count to epsb_count + 1
                                set epsb_min_total to epsb_next_content + epsb_next_count - 1
                                if epsb_next_content > epsb_max or epsb_min_total > epsb_max then
                                    set epsb_failed to "cap"
                                else if epsb_min_total > epsb_expected then
                                    set epsb_failed to "changed"
                                else
                                    set epsb_content_bytes to epsb_next_content
                                    set epsb_count to epsb_next_count
                                    append("epsb_lines", epsb_line)
                                end
                            end
                        end
                    end
                end
            end
        end
        try
            files.close(epsb_handle)
        catch epsb_close_error
        end
        if epsb_failed is not "" then
            if is_pinned_fd_path_text(epsb_path) is no then
                try
                    files.close(epsb_pin_handle)
                catch epsb_pin_close_error
                end
            end
            give back {ok: no, text: "", reason: epsb_failed, budget: epsb_budget}
        end
        if epsb_overflow is no then
            if epsb_count is 0 then
                if is_pinned_fd_path_text(epsb_path) is no then
                    try
                        files.close(epsb_pin_handle)
                    catch epsb_pin_close_error
                    end
                end
                if epsb_expected is 0 then
                    give back {ok: yes, text: "", reason: "", budget: epsb_budget}
                end
                give back {ok: no, text: "", reason: "changed", budget: epsb_budget}
            end
            if epsb_expected is epsb_content_bytes + epsb_count - 1 then
                if is_pinned_fd_path_text(epsb_path) is no then
                    try
                        files.close(epsb_pin_handle)
                    catch epsb_pin_close_error
                    end
                end
                give back {ok: yes, text: join(epsb_lines, "\n"), reason: "", budget: epsb_budget}
            end
            if epsb_count is 1 then
                if epsb_expected is epsb_content_bytes + 1 then
                    if is_pinned_fd_path_text(epsb_path) is no then
                        try
                            files.close(epsb_pin_handle)
                        catch epsb_pin_close_error
                        end
                    end
                    give back {ok: yes, text: epsb_lines[0] + "\n", reason: "", budget: epsb_budget}
                end
                if epsb_expected is epsb_content_bytes + 2 then
                    if is_pinned_fd_path_text(epsb_path) is no then
                        try
                            files.close(epsb_pin_handle)
                        catch epsb_pin_close_error
                        end
                    end
                    give back {ok: yes, text: epsb_lines[0] + "\r\n", reason: "", budget: epsb_budget}
                end
            end
        end
        set epsb_post_scan_stat to bounded_read_path_stat(epsb_fd_path)
        if is_record(epsb_post_scan_stat) is no or valid_nonnegative_integer(epsb_post_scan_stat.size, nothing) is no or epsb_post_scan_stat.size is not epsb_expected or epsb_post_scan_stat.size > epsb_max then
            if is_pinned_fd_path_text(epsb_path) is no then
                try
                    files.close(epsb_pin_handle)
                catch epsb_pin_close_error
                end
            end
            give back {ok: no, text: "", reason: "changed", budget: epsb_budget}
        end
        if is_pinned_fd_path_text(epsb_path) is no then
            set epsb_post_real to path_real_text(epsb_path)
            set epsb_post_fd_real to path_real_text(epsb_fd_path)
            if epsb_post_real is "" or epsb_post_real is not epsb_pre_real or epsb_post_fd_real is not epsb_pre_real or path_same_file_text(epsb_fd_path, epsb_pre_real) is no then
                try
                    files.close(epsb_pin_handle)
                catch epsb_pin_close_error
                end
                give back {ok: no, text: "", reason: "changed", budget: epsb_budget}
            end
        end
        set epsb_raw_res to exact_bounded_private_copy_read(epsb_fd_path, epsb_expected, epsb_max, epsb_budget)
        if is_pinned_fd_path_text(epsb_path) is no then
            try
                files.close(epsb_pin_handle)
            catch epsb_pin_close_error
            end
        end
        if epsb_raw_res.ok is no then
            give back {ok: no, text: "", reason: epsb_raw_res.reason, budget: epsb_raw_res.budget}
        end
        give back {ok: yes, text: epsb_raw_res.text, reason: "", budget: epsb_raw_res.budget}
    end

    to exact_path_scan_bounded(epsb_path, epsb_expected, epsb_max)
        // Strict three-argument wrapper: ambiguous/mixed line endings are
        // rejected explicitly instead of being raw-materialized. Exact callers
        // that accept the pinned-descriptor private fallback use the budgeted
        // entrypoint directly.
        set epsb_res to exact_path_scan_bounded_budget(epsb_path, epsb_expected, epsb_max, validation_budget_new())
        if epsb_res.ok is yes and text_line_endings_uniform(epsb_res.text) is no then
            give back {ok: no, text: "", reason: "line-endings"}
        end
        give back {ok: epsb_res.ok, text: epsb_res.text, reason: epsb_res.reason}
    end

    to read_path_text_exact_capped(rpt_path, rpt_expected, rpt_max)
        // Exact raw fallback is used only for ambiguous line endings or >4096
        // lines. A bounded line-stream preflight enforces the expected/max cap
        // and MAX_STREAM_LINES line ceiling before materializing bytes; no
        // plaintext temp file is created. Residual core gaps are tracked in
        // RESTIC-005/RESTIC-009/RESTIC-APP-011/028/033/037.
        if not is_text(rpt_path) then
            give back {ok: no, text: "", reason: "invalid"}
        end
        if rpt_path is "" then
            give back {ok: no, text: "", reason: "invalid"}
        end
        if finite_integer(rpt_expected) is no then
            give back {ok: no, text: "", reason: "invalid"}
        end
        if rpt_expected < 0 then
            give back {ok: no, text: "", reason: "invalid"}
        end
        if finite_integer(rpt_max) is no then
            give back {ok: no, text: "", reason: "invalid"}
        end
        if rpt_max < 0 then
            give back {ok: no, text: "", reason: "invalid"}
        end
        if rpt_max > MAX_SOURCE_FILE_BYTES then
            set rpt_max to MAX_SOURCE_FILE_BYTES
        end
        if rpt_expected > rpt_max then
            give back {ok: no, text: "", reason: "cap"}
        end
        if rpt_expected > MAX_SOURCE_FILE_BYTES then
            give back {ok: no, text: "", reason: "cap"}
        end
        set rpt_validated to exact_read_validate_path(rpt_path, rpt_expected, rpt_max, "")
        if rpt_validated.ok is no then
            give back {ok: no, text: "", reason: "changed"}
        end
        set rpt_real to rpt_validated.real
        set rpt_copy_source to rpt_validated.source
        set rpt_check_source to rpt_copy_source
        set rpt_scanned to exact_path_scan_bounded_budget(rpt_copy_source, rpt_expected, rpt_max, validation_budget_new())
        if rpt_scanned.ok is no then
            give back {ok: no, text: "", reason: rpt_scanned.reason}
        end
        set rpt_text to rpt_scanned.text
        set rpt_scan_bytes to text_byte_length_capped(rpt_text, rpt_max)
        if not is_text(rpt_text) or rpt_scan_bytes < 0 or rpt_scan_bytes is not rpt_expected then
            give back {ok: no, text: "", reason: "changed"}
        end
        // No plaintext temp write is needed: the validated bounded text is
        // already in memory. Revalidate the source identity/size (and the input
        // path for non-pinned callers) after the scan before returning it.
        set rpt_post_validated to exact_read_validate_path(rpt_check_source, rpt_expected, rpt_max, rpt_real)
        if rpt_post_validated.ok is no then
            give back {ok: no, text: "", reason: "changed"}
        end
        set rpt_verify_source to rpt_check_source
        if is_pinned_fd_path_text(rpt_path) is no then
            set rpt_verify_source to rpt_path
        end
        set rpt_post_input to exact_read_validate_path(rpt_verify_source, rpt_expected, rpt_max, rpt_real)
        if rpt_post_input.ok is no then
            give back {ok: no, text: "", reason: "changed"}
        end
        give back {ok: yes, text: rpt_text, reason: ""}
    end

    to source_content_digest(scd_text, scd_size)
        // Collection-time content digest used to detect same-size source
        // mutation at read time. Operates only on bounded text whose exact
        // byte length still matches the collected size.
        if not is_text(scd_text) then
            give back ""
        end
        if finite_integer(scd_size) is no or scd_size < 0 or scd_size > MAX_SOURCE_FILE_BYTES then
            give back ""
        end
        set scd_bytes_len to text_byte_length_capped(scd_text, MAX_SOURCE_FILE_BYTES)
        if scd_bytes_len < 0 or scd_bytes_len is not scd_size then
            give back ""
        end
        try
            give back hash.sha256(scd_text)
        catch scd_hash_error
            give back ""
        end
        give back ""
    end

    to source_collect_digest(scd_path, scd_size)
        if not is_text(scd_path) or scd_path is "" then
            give back ""
        end
        if finite_integer(scd_size) is no or scd_size < 0 or scd_size > MAX_SOURCE_FILE_BYTES then
            give back ""
        end
        set scd_read to read_path_text_exact_capped(scd_path, scd_size, MAX_SOURCE_FILE_BYTES)
        if scd_read.ok is no then
            give back ""
        end
        give back source_content_digest(scd_read.text, scd_size)
    end

    to source_read_entry(sre_entry)
        // Revalidate the collected path identity, open a descriptor, verify
        // that descriptor still names the expected regular file under the
        // source root, and read through /proc/self/fd/N rather than re-opening
        // the mutable pathname. A swap-and-restore around the path read cannot
        // redirect the bytes or silently mix a different snapshot source.
        if not is_record(sre_entry) then
            give back {ok: no, text: "", message: "Backup source entry is malformed."}
        end
        if not is_text(sre_entry.source) or sre_entry.source is "" then
            give back {ok: no, text: "", message: "Backup source path is malformed."}
        end
        if not is_text(sre_entry.root_real) or sre_entry.root_real is "" or not is_text(sre_entry.real) or sre_entry.real is "" then
            give back {ok: no, text: "", message: "Backup source identity is missing for " + sre_entry.source + "."}
        end
        set sre_pre_stat to safe_lstat(sre_entry.source)
        if is_record(sre_pre_stat) is no then
            give back {ok: no, text: "", message: "Refusing unsafe or missing backup source file " + sre_entry.source + "."}
        end
        if sre_pre_stat.is_symlink is yes or sre_pre_stat.kind is not "file" then
            give back {ok: no, text: "", message: "Refusing unsafe or missing backup source file " + sre_entry.source + "."}
        end
        set sre_pre_real to path_real_text(sre_entry.source)
        if sre_pre_real is "" or sre_pre_real is not sre_entry.real or path_is_under(sre_entry.root_real, sre_pre_real) is no then
            give back {ok: no, text: "", message: "Backup source file changed identity or escaped its root: " + sre_entry.source + "."}
        end
        if path_same_file_text(sre_entry.source, sre_pre_real) is no then
            give back {ok: no, text: "", message: "Backup source file identity changed before open: " + sre_entry.source + "."}
        end
        if valid_nonnegative_integer(sre_pre_stat.size, nothing) is no then
            give back {ok: no, text: "", message: "Cannot determine backup source file size: " + sre_entry.source + "."}
        end
        set sre_size to sre_pre_stat.size
        if sre_size > MAX_SOURCE_FILE_BYTES then
            give back {ok: no, text: "", message: "Backup source file exceeds the maximum supported size (" + to_text(MAX_SOURCE_FILE_BYTES) + " bytes): " + sre_entry.source + "."}
        end
        if sre_entry.size is not nothing then
            if valid_nonnegative_integer(sre_entry.size, nothing) is no or sre_entry.size is not sre_size then
                give back {ok: no, text: "", message: "Backup source file changed size before read: " + sre_entry.source + "."}
            end
        end
        set sre_fds_before to []
        try
            set sre_fds_before to live_fd_names()
        catch sre_fd_before_error
            give back {ok: no, text: "", message: "Cannot pin backup source file descriptor: " + sre_entry.source + "."}
        end
        set sre_handle to nothing
        try
            set sre_handle to files.open_lines(sre_entry.source)
        catch sre_open_error
            give back {ok: no, text: "", message: "Cannot read " + sre_entry.source + " (binary or unreadable files are not supported)."}
        end
        if sre_handle is nothing then
            give back {ok: no, text: "", message: "Cannot read " + sre_entry.source + " (binary or unreadable files are not supported)."}
        end
        set sre_fds to []
        try
            set sre_fds to live_fd_names()
        catch sre_fd_list_error
            try
                files.close(sre_handle)
            catch sre_close_error
            end
            give back {ok: no, text: "", message: "Cannot pin backup source file descriptor: " + sre_entry.source + "."}
        end
        set sre_fd_path to pinned_new_fd_path(sre_fds_before, sre_fds, sre_pre_real)
        if sre_fd_path is "" then
            try
                files.close(sre_handle)
            catch sre_close_error
            end
            give back {ok: no, text: "", message: "Cannot pin backup source file descriptor: " + sre_entry.source + "."}
        end
        if path_real_text(sre_fd_path) is not sre_pre_real or path_same_file_text(sre_fd_path, sre_pre_real) is no then
            try
                files.close(sre_handle)
            catch sre_close_error
            end
            give back {ok: no, text: "", message: "Pinned backup source descriptor identity changed: " + sre_entry.source + "."}
        end
        if path_real_text(sre_entry.source) is not sre_pre_real or path_same_file_text(sre_fd_path, sre_entry.source) is no then
            try
                files.close(sre_handle)
            catch sre_close_error
            end
            give back {ok: no, text: "", message: "Backup source file changed during open: " + sre_entry.source + "."}
        end
        set sre_pre_read_stat to safe_lstat(sre_entry.source)
        if is_record(sre_pre_read_stat) is no or sre_pre_read_stat.is_symlink is yes or sre_pre_read_stat.kind is not "file" or valid_nonnegative_integer(sre_pre_read_stat.size, nothing) is no or sre_pre_read_stat.size is not sre_size or sre_pre_read_stat.size > MAX_SOURCE_FILE_BYTES then
            try
                files.close(sre_handle)
            catch sre_close_error
            end
            give back {ok: no, text: "", message: "Backup source file changed before read: " + sre_entry.source + "."}
        end
        set sre_text to ""
        set sre_read_reason to ""
        set sre_stream to nothing
        set sre_stream_ok to yes
        try
            set sre_stream to files.open_lines(sre_fd_path)
        catch sre_stream_error
            set sre_stream_ok to no
        end
        if sre_stream_ok is no or sre_stream is nothing then
            try
                files.close(sre_handle)
            catch sre_close_error
            end
            give back {ok: no, text: "", message: "Cannot read " + sre_entry.source + " (binary or unreadable files are not supported)."}
        end
        set sre_capped to read_handle_text_capped_verified(sre_stream, sre_fd_path, sre_size, MAX_SOURCE_FILE_BYTES)
        try
            files.close(sre_stream)
        catch sre_stream_close_error
        end
        if sre_capped.ok is yes then
            set sre_text to sre_capped.text
        else if sre_capped.fallback is yes then
            set sre_exact to read_path_text_exact_capped(sre_fd_path, sre_size, MAX_SOURCE_FILE_BYTES)
            if sre_exact.ok is yes then
                set sre_text to sre_exact.text
            else
                set sre_read_reason to sre_exact.reason
                try
                    files.close(sre_handle)
                catch sre_close_error
                end
                if sre_read_reason is "cap" then
                    give back {ok: no, text: "", message: "Backup source read exceeds the maximum supported size: " + sre_entry.source + "."}
                end
                give back {ok: no, text: "", message: "Cannot read " + sre_entry.source + " (binary or unreadable files are not supported)."}
            end
        else
            set sre_read_reason to sre_capped.reason
            try
                files.close(sre_handle)
            catch sre_close_error
            end
            if sre_read_reason is "cap" then
                give back {ok: no, text: "", message: "Backup source read exceeds the maximum supported size: " + sre_entry.source + "."}
            else if sre_read_reason is "changed" then
                give back {ok: no, text: "", message: "Backup source file changed size during read: " + sre_entry.source + "."}
            end
            give back {ok: no, text: "", message: "Cannot read " + sre_entry.source + " (binary or unreadable files are not supported)."}
        end
        set sre_post_fd_real to path_real_text(sre_fd_path)
        set sre_post_fd_same to path_same_file_text(sre_fd_path, sre_pre_real)
        set sre_post_source_real to path_real_text(sre_entry.source)
        set sre_post_source_same to path_same_file_text(sre_entry.source, sre_pre_real)
        set sre_post_stat to safe_lstat(sre_pre_real)
        try
            files.close(sre_handle)
        catch sre_close_error
        end
        if sre_post_fd_real is not sre_pre_real or sre_post_fd_same is no then
            give back {ok: no, text: "", message: "Pinned backup source descriptor changed during read: " + sre_entry.source + "."}
        end
        if sre_post_source_real is not sre_pre_real or sre_post_source_same is no then
            give back {ok: no, text: "", message: "Backup source file changed during read: " + sre_entry.source + "."}
        end
        if is_record(sre_post_stat) is no then
            give back {ok: no, text: "", message: "Backup source file became unsafe during read: " + sre_entry.source + "."}
        end
        if sre_post_stat.is_symlink is yes or sre_post_stat.kind is not "file" then
            give back {ok: no, text: "", message: "Backup source file became unsafe during read: " + sre_entry.source + "."}
        end
        if is_number(sre_post_stat.size) is no or floor(sre_post_stat.size) is not sre_size then
            give back {ok: no, text: "", message: "Backup source file size changed during read: " + sre_entry.source + "."}
        end
        set sre_bytes to bytes.from_text(sre_text)
        if length(sre_bytes) is not sre_size then
            give back {ok: no, text: "", message: "Backup source file payload size changed during read: " + sre_entry.source + "."}
        end
        set sre_expected_digest to ""
        try
            set sre_expected_digest to sre_entry.digest
        catch sre_digest_field_error
            set sre_expected_digest to ""
        end
        if is_text(sre_expected_digest) and sre_expected_digest is not "" then
            set sre_actual_digest to ""
            try
                set sre_actual_digest to hash.sha256(sre_text)
            catch sre_digest_error
                set sre_actual_digest to ""
            end
            if sre_actual_digest is not sre_expected_digest then
                give back {ok: no, text: "", message: "Backup source file content changed during read: " + sre_entry.source + "."}
            end
        end
        give back {ok: yes, text: sre_text, message: ""}
    end

    to valid_salt_hex_budget(vsh_value, vsh_budget)
        set vsh_res to is_hex_string_budget(vsh_value, vsh_budget)
        if vsh_res.ok is no then
            give back {ok: no, budget: vsh_res.budget}
        end
        if length(vsh_value) < MIN_SALT_HEX or length(vsh_value) > MAX_SALT_HEX then
            give back {ok: no, budget: vsh_res.budget}
        end
        give back {ok: yes, budget: vsh_res.budget}
    end

    to valid_salt_hex(vsh_value)
        give back valid_salt_hex_budget(vsh_value, validation_budget_new()).ok
    end

    to valid_master_hex_budget(vmh_value, vmh_budget)
        set vmh_res to is_hex_text_budget(vmh_value, 64, vmh_budget)
        if vmh_res.ok is no then
            give back {ok: no, budget: vmh_res.budget}
        end
        // Reject all-zero, repeated-single-nibble/byte, and trivially low
        // diversity master keys. Valid production/fixture keys contain many
        // distinct hex digits; weak keys otherwise disable key separation.
        set vmh_budget to vmh_res.budget
        set vmh_seen to []
        set vmh_i to 0
        while vmh_i < length(vmh_value)
            set vmh_ch to text.slice(vmh_value, vmh_i, 1)
            if contains(vmh_seen, vmh_ch) is no then
                append("vmh_seen", vmh_ch)
            end
            set vmh_i to vmh_i + 1
        end
        if length(vmh_seen) < 8 then
            give back {ok: no, budget: vmh_budget}
        end
        // Reject all-zero explicitly even if future diversity checks change.
        set vmh_nonzero to no
        set vmh_j to 0
        while vmh_j < length(vmh_value)
            if text.slice(vmh_value, vmh_j, 1) is not "0" then
                set vmh_nonzero to yes
            end
            set vmh_j to vmh_j + 1
        end
        if vmh_nonzero is no then
            give back {ok: no, budget: vmh_budget}
        end
        // Reject trivially periodic keys (period 1..8 hex nibbles) such as
        // repeating/all-zero hex patterns while preserving structured test and
        // production keys with a longer period.
        for each vmh_period in [1, 2, 3, 4, 5, 6, 7, 8]
            if text.pad("", 64, text.slice(vmh_value, 0, vmh_period)) is vmh_value then
                give back {ok: no, budget: vmh_budget}
            end
        end
        give back {ok: yes, budget: vmh_budget}
    end

    to valid_master_hex(vmh_value)
        give back valid_master_hex_budget(vmh_value, validation_budget_new()).ok
    end

    to valid_nonce_hex_budget(vnh_value, vnh_budget)
        set vnh_res to is_hex_text_budget(vnh_value, 32, vnh_budget)
        if vnh_res.ok is no then
            give back {ok: no, budget: vnh_res.budget}
        end
        if vnh_value is "00000000000000000000000000000000" then
            give back {ok: no, budget: vnh_res.budget}
        end
        give back {ok: yes, budget: vnh_res.budget}
    end

    to valid_nonce_hex(vnh_value)
        give back valid_nonce_hex_budget(vnh_value, validation_budget_new()).ok
    end

    to temp_zero_nonce_check(tzn_nonce)
        if not is_list(tzn_nonce) then
            give back yes
        end
        if length(tzn_nonce) is not 16 then
            give back yes
        end
        set tzn_i to 0
        while tzn_i < length(tzn_nonce)
            if tzn_nonce[tzn_i] is not 0 then
                give back no
            end
            set tzn_i to tzn_i + 1
        end
        give back yes
    end

    to canonical_sealed_token_bytes_budget(cstb_value, cstb_budget)
        // One canonical standard-base64 representation only: exact alphabet,
        // canonical padding, no whitespace, and exact decoded-size bounds.
        // Reject oversized input before touching bytes/decoder, charge the
        // aggregate validation budget before scanning, then validate with a
        // 256-entry lookup table rather than per-character slices. Returns
        // {ok, raw, budget}; the budget is immutable and never mutated.
        if not is_text(cstb_value) or cstb_value is "" then
            give back {ok: no, raw: [], budget: cstb_budget}
        end
        if length(cstb_value) > MAX_SEALED_TOKEN_CHARS then
            give back {ok: no, raw: [], budget: cstb_budget}
        end
        if length(cstb_value) % 4 is not 0 then
            give back {ok: no, raw: [], budget: cstb_budget}
        end
        set cstb_bytes to []
        try
            set cstb_bytes to bytes.from_text(cstb_value)
        catch cstb_bytes_error
            give back {ok: no, raw: [], budget: cstb_budget}
        end
        if length(cstb_bytes) is not length(cstb_value) then
            give back {ok: no, raw: [], budget: cstb_budget}
        end
        set cstb_charged to validation_budget_charge(cstb_budget, length(cstb_bytes))
        if cstb_charged.ok is no then
            give back {ok: no, raw: [], budget: cstb_charged.budget}
        end
        set cstb_budget to cstb_charged.budget
        set cstb_i to 0
        while cstb_i < length(cstb_bytes)
            set cstb_byte to cstb_bytes[cstb_i]
            if cstb_byte < 0 or cstb_byte > 255 or BASE64_TOKEN_TABLE[cstb_byte] is not 1 then
                give back {ok: no, raw: [], budget: cstb_budget}
            end
            set cstb_i to cstb_i + 1
        end
        set cstb_raw to []
        try
            set cstb_raw to base64.decode(cstb_value)
        catch cstb_decode_error
            give back {ok: no, raw: [], budget: cstb_budget}
        end
        try
            hex.encode(cstb_raw)
        catch cstb_byte_error
            give back {ok: no, raw: [], budget: cstb_budget}
        end
        if base64.encode(cstb_raw) is not cstb_value then
            give back {ok: no, raw: [], budget: cstb_budget}
        end
        if length(cstb_raw) < 48 or length(cstb_raw) > MAX_SEALED_TOKEN_BYTES then
            give back {ok: no, raw: [], budget: cstb_budget}
        end
        give back {ok: yes, raw: cstb_raw, budget: cstb_budget}
    end

    to canonical_sealed_token_bytes(cstb_value)
        give back canonical_sealed_token_bytes_budget(cstb_value, validation_budget_new()).raw
    end

    to valid_sealed_token_budget(vst_value, vst_budget)
        set vst_res to canonical_sealed_token_bytes_budget(vst_value, vst_budget)
        if vst_res.ok is no or length(vst_res.raw) < 48 then
            give back {ok: no, budget: vst_res.budget}
        end
        give back {ok: yes, budget: vst_res.budget}
    end

    to valid_sealed_token(vst_value)
        give back valid_sealed_token_budget(vst_value, validation_budget_new()).ok
    end

    to sealed_payload_length_budget(spl_token, spl_budget)
        set spl_res to canonical_sealed_token_bytes_budget(spl_token, spl_budget)
        if spl_res.ok is no or length(spl_res.raw) < 48 then
            give back {ok: no, length: -1, budget: spl_res.budget}
        end
        give back {ok: yes, length: length(spl_res.raw) - 48, budget: spl_res.budget}
    end

    to sealed_payload_length(spl_token)
        give back sealed_payload_length_budget(spl_token, validation_budget_new()).length
    end

    to has_duplicates(hd_values)
        if not is_list(hd_values) then
            give back no
        end
        if length(hd_values) < 2 then
            give back no
        end
        set hd_sorted to sort(hd_values)
        set hd_i to 1
        while hd_i < length(hd_sorted)
            if hd_sorted[hd_i] is hd_sorted[hd_i - 1] then
                give back yes
            end
            set hd_i to hd_i + 1
        end
        give back no
    end

    to is_safe_component_budget(isc_value, isc_budget)
        if not is_text(isc_value) then
            give back {ok: no, budget: isc_budget}
        end
        if isc_value is "" or isc_value is "." or isc_value is ".." then
            give back {ok: no, budget: isc_budget}
        end
        if length(isc_value) > 128 then
            give back {ok: no, budget: isc_budget}
        end
        if starts_with(isc_value, ".") or text.ends_with(isc_value, ".") then
            give back {ok: no, budget: isc_budget}
        end
        set isc_bytes to []
        try
            set isc_bytes to bytes.from_text(isc_value)
        catch isc_bytes_error
            give back {ok: no, budget: isc_budget}
        end
        if length(isc_bytes) is not length(isc_value) then
            give back {ok: no, budget: isc_budget}
        end
        set isc_charged to validation_budget_charge(isc_budget, length(isc_bytes))
        if isc_charged.ok is no then
            give back {ok: no, budget: isc_charged.budget}
        end
        set isc_budget to isc_charged.budget
        set isc_prev_dot to no
        for each isc_byte in isc_bytes
            if isc_byte < 0 or isc_byte > 255 or SAFE_COMPONENT_TABLE[isc_byte] is not 1 then
                give back {ok: no, budget: isc_budget}
            end
            if isc_byte is 46 then
                if isc_prev_dot is yes then
                    give back {ok: no, budget: isc_budget}
                end
                set isc_prev_dot to yes
            else
                set isc_prev_dot to no
            end
        end
        give back {ok: yes, budget: isc_budget}
    end

    to is_safe_component(isc_value)
        give back is_safe_component_budget(isc_value, validation_budget_new()).ok
    end

    to is_pack_key_budget(ipk_value, ipk_budget)
        if not is_text(ipk_value) then
            give back {ok: no, budget: ipk_budget}
        end
        if length(ipk_value) <= length(PACK_PREFIX) or length(ipk_value) > 80 then
            give back {ok: no, budget: ipk_budget}
        end
        if starts_with(ipk_value, PACK_PREFIX) is no then
            give back {ok: no, budget: ipk_budget}
        end
        set ipk_charged to validation_budget_charge(ipk_budget, length(ipk_value))
        if ipk_charged.ok is no then
            give back {ok: no, budget: ipk_charged.budget}
        end
        set ipk_budget to ipk_charged.budget
        set ipk_res to is_valid_id_budget(text.slice(ipk_value, length(PACK_PREFIX), length(ipk_value) - length(PACK_PREFIX)), ipk_budget)
        if ipk_res.ok is no then
            give back {ok: no, budget: ipk_res.budget}
        end
        give back {ok: yes, budget: ipk_res.budget}
    end

    to is_pack_key(ipk_value)
        give back is_pack_key_budget(ipk_value, validation_budget_new()).ok
    end

    to valid_chunk_record_budget(vcr_chunk, vcr_budget)
        if not is_record(vcr_chunk) then
            give back {ok: no, budget: vcr_budget}
        end
        set vcr_id_res to is_valid_id_budget(vcr_chunk.id, vcr_budget)
        if vcr_id_res.ok is no then
            give back {ok: no, budget: vcr_id_res.budget}
        end
        set vcr_budget to vcr_id_res.budget
        if valid_nonnegative_integer(vcr_chunk.size, MAX_CHUNK_BYTES) is no then
            give back {ok: no, budget: vcr_budget}
        end
        give back {ok: yes, budget: vcr_budget}
    end

    to valid_chunk_record(vcr_chunk)
        give back valid_chunk_record_budget(vcr_chunk, validation_budget_new()).ok
    end

    to valid_pack_record_budget(vpr_pack, vpr_budget)
        if not is_record(vpr_pack) then
            give back {ok: no, budget: vpr_budget}
        end
        set vpr_id_res to is_valid_id_budget(vpr_pack.id, vpr_budget)
        if vpr_id_res.ok is no then
            give back {ok: no, budget: vpr_id_res.budget}
        end
        set vpr_budget to vpr_id_res.budget
        set vpr_key_res to is_pack_key_budget(vpr_pack.key, vpr_budget)
        if vpr_key_res.ok is no or vpr_pack.key is not PACK_PREFIX + vpr_pack.id then
            give back {ok: no, budget: vpr_key_res.budget}
        end
        set vpr_budget to vpr_key_res.budget
        if valid_nonnegative_integer(vpr_pack.size, MAX_PACK_BYTES) is no then
            give back {ok: no, budget: vpr_budget}
        end
        if not is_list(vpr_pack.chunks) then
            give back {ok: no, budget: vpr_budget}
        end
        if length(vpr_pack.chunks) > MAX_PACK_ENTRIES then
            give back {ok: no, budget: vpr_budget}
        end
        set vpr_seen to []
        for each vpr_id in vpr_pack.chunks
            set vpr_chunk_res to is_valid_id_budget(vpr_id, vpr_budget)
            if vpr_chunk_res.ok is no then
                give back {ok: no, budget: vpr_chunk_res.budget}
            end
            set vpr_budget to vpr_chunk_res.budget
            append("vpr_seen", vpr_id)
        end
        if has_duplicates(vpr_seen) is yes then
            give back {ok: no, budget: vpr_budget}
        end
        give back {ok: yes, budget: vpr_budget}
    end

    to valid_pack_record(vpr_pack)
        give back valid_pack_record_budget(vpr_pack, validation_budget_new()).ok
    end

    // ---- Byte and cryptographic helpers -----------------------------------

    to valid_byte_value(vbv_value)
        if finite_integer(vbv_value) is no then
            give back no
        end
        if vbv_value < 0 or vbv_value > 255 then
            give back no
        end
        give back yes
    end

    to valid_byte_list(vbl_items)
        if not is_list(vbl_items) then
            give back no
        end
        // hex.encode is a native strict byte-domain validator: it rejects
        // non-integers, out-of-range values, and non-numbers without an
        // interpreter-scale per-byte loop or throwing out of the helper.
        try
            hex.encode(vbl_items)
        catch vbl_error
            give back no
        end
        give back yes
    end

    to xor_byte(xb_a, xb_b)
        if valid_byte_value(xb_a) is no or valid_byte_value(xb_b) is no then
            give back -1
        end
        set xb_low to XOR_NIBBLE_TABLE[(xb_a % 16) * 16 + (xb_b % 16)]
        set xb_high to XOR_NIBBLE_TABLE[floor(xb_a / 16) * 16 + floor(xb_b / 16)]
        give back xb_high * 16 + xb_low
    end

    to equal_bytes(eb_left, eb_right)
        // Generic same-length byte equality. Length metadata is not secret;
        // mismatched or empty inputs are rejected before any byte comparison.
        // Equal-length inputs are folded through one branchless accumulator so
        // no per-byte equality branch exists. Redblue exposes no native
        // constant-time primitive or bitwise operations; timing/allocation of
        // arithmetic and list indexing remains the documented core residual
        // (RESTIC-APP-029/RESTIC-011). Secret authentication checks must use
        // equal_bytes_fixed/secure_text_equal_fixed with a mandatory expected
        // length enforced before comparison.
        if valid_byte_list(eb_left) is no or valid_byte_list(eb_right) is no then
            give back no
        end
        set eb_count to length(eb_left)
        if eb_count is 0 or length(eb_right) is 0 then
            give back no
        end
        if length(eb_right) is not eb_count then
            give back no
        end
        set eb_diff to 0
        set eb_i to 0
        while eb_i < eb_count
            set eb_byte_delta to eb_left[eb_i] - eb_right[eb_i]
            set eb_diff to eb_diff + eb_byte_delta * eb_byte_delta
            set eb_i to eb_i + 1
        end
        give back eb_diff is 0
    end

    to equal_bytes_fixed(ebf_left, ebf_right, ebf_expected_bytes)
        // Fixed-length constant-shape byte equality for MACs/tags/key ids.
        // Expected length is validated and both operands must have exactly
        // that public length before the full branchless compare runs; there is
        // no early per-byte return.
        if finite_integer(ebf_expected_bytes) is no then
            give back no
        end
        if ebf_expected_bytes <= 0 then
            give back no
        end
        if valid_byte_list(ebf_left) is no or valid_byte_list(ebf_right) is no then
            give back no
        end
        if length(ebf_left) is not ebf_expected_bytes or length(ebf_right) is not ebf_expected_bytes then
            give back no
        end
        set ebf_diff to 0
        set ebf_i to 0
        while ebf_i < ebf_expected_bytes
            set ebf_delta to ebf_left[ebf_i] - ebf_right[ebf_i]
            set ebf_diff to ebf_diff + ebf_delta * ebf_delta
            set ebf_i to ebf_i + 1
        end
        give back ebf_diff is 0
    end

    to constant_time_equal_bytes(ceb_left, ceb_right, ceb_expected_bytes)
        // Fixed-length secret comparison helper. Expected length is mandatory
        // and both inputs must be valid byte lists of that exact length; any
        // malformed/length-mismatched input returns no before compare. The
        // compare itself folds every byte into one accumulator with no early
        // per-byte return. This is the public hardened name used by tests and
        // secret auth paths.
        give back equal_bytes_fixed(ceb_left, ceb_right, ceb_expected_bytes)
    end

    to secure_text_equal(ste_left, ste_right)
        // Generic text wrapper (public/legacy tests). Equal non-empty length is
        // enforced before comparison; secret checks should use the fixed
        // helper below so an unexpected length is rejected before any compare.
        if not is_text(ste_left) or not is_text(ste_right) then
            give back no
        end
        if ste_left is "" or ste_right is "" then
            give back no
        end
        set ste_left_bytes to []
        set ste_right_bytes to []
        try
            set ste_left_bytes to bytes.from_text(ste_left)
            set ste_right_bytes to bytes.from_text(ste_right)
        catch ste_bytes_error
            give back no
        end
        give back equal_bytes(ste_left_bytes, ste_right_bytes)
    end

    to secure_text_equal_fixed(stef_left, stef_right, stef_expected_bytes)
        if not is_text(stef_left) or not is_text(stef_right) then
            give back no
        end
        if stef_left is "" or stef_right is "" then
            give back no
        end
        if finite_integer(stef_expected_bytes) is no then
            give back no
        end
        if stef_expected_bytes <= 0 then
            give back no
        end
        set stef_left_bytes to []
        set stef_right_bytes to []
        try
            set stef_left_bytes to bytes.from_text(stef_left)
            set stef_right_bytes to bytes.from_text(stef_right)
        catch stef_bytes_error
            give back no
        end
        give back equal_bytes_fixed(stef_left_bytes, stef_right_bytes, stef_expected_bytes)
    end

    to sorted_contains(sc_items, sc_value)
        if not is_list(sc_items) then
            give back no
        end
        for each sc_item in sc_items
            if sc_item is sc_value then
                give back yes
            end
        end
        give back no
    end

    to sorted_unique_list(sul_items)
        if not is_list(sul_items) then
            give back []
        end
        set sul_sorted to sort(sul_items)
        set sul_out to []
        set sul_have to no
        set sul_prev to ""
        for each sul_item in sul_sorted
            if sul_have is no or sul_item is not sul_prev then
                append("sul_out", sul_item)
                set sul_prev to sul_item
                set sul_have to yes
            end
        end
        give back sul_out
    end

    to sorted_lists_equal(sle_left, sle_right)
        if not is_list(sle_left) or not is_list(sle_right) then
            give back no
        end
        if length(sle_left) is not length(sle_right) then
            give back no
        end
        set sle_a to sort(sle_left)
        set sle_b to sort(sle_right)
        set sle_i to 0
        while sle_i < length(sle_a)
            if sle_a[sle_i] is not sle_b[sle_i] then
                give back no
            end
            set sle_i to sle_i + 1
        end
        give back yes
    end

    to byte_slice(bs_items, bs_start, bs_count)
        set bs_out to []
        if not is_list(bs_items) or finite_number(bs_start) is no or finite_number(bs_count) is no then
            give back bs_out
        end
        if bs_start < 0 then
            set bs_start to 0
        end
        if bs_count <= 0 then
            give back bs_out
        end
        set bs_start to floor(bs_start)
        set bs_count to floor(bs_count)
        if bs_count <= 0 then
            give back bs_out
        end
        set bs_i to bs_start
        set bs_stop to bs_start + bs_count
        while bs_i < bs_stop and bs_i < length(bs_items)
            if valid_byte_value(bs_items[bs_i]) is no then
                give back []
            end
            append("bs_out", bs_items[bs_i])
            set bs_i to bs_i + 1
        end
        give back bs_out
    end

    to valid_byte_or_text(vbot_value)
        if is_text(vbot_value) then
            try
                give back valid_byte_list(bytes.from_text(vbot_value))
            catch vbot_error
                give back no
            end
        end
        give back valid_byte_list(vbot_value)
    end

    to hmac_pads(hp_key)
        // Fail closed on malformed key material. A genuinely empty byte key
        // remains valid for raw HMAC compatibility, but failed text/byte
        // conversion must never silently become a 64-byte all-zero key.
        set hp_k to []
        if is_text(hp_key) then
            try
                set hp_k to bytes.from_text(hp_key)
            catch hp_key_error
                give back {ok: no, ipad: [], opad: []}
            end
        else if valid_byte_list(hp_key) is yes then
            set hp_k to hp_key
        else
            give back {ok: no, ipad: [], opad: []}
        end
        if valid_byte_list(hp_k) is no then
            give back {ok: no, ipad: [], opad: []}
        end
        set hp_k to chain(hp_k, [])
        if length(hp_k) > 64 then
            set hp_k to hex.decode(hash.sha256(hp_k))
        end
        while length(hp_k) < 64
            append("hp_k", 0)
        end
        set hp_ipad to []
        set hp_opad to []
        set hp_i to 0
        while hp_i < 64
            append("hp_ipad", xor_byte(hp_k[hp_i], 54))
            append("hp_opad", xor_byte(hp_k[hp_i], 92))
            set hp_i to hp_i + 1
        end
        give back {ok: yes, ipad: hp_ipad, opad: hp_opad}
    end

    to hmac_bytes_with_pads(hbwp_pads, hbwp_message)
        set hbwp_msg to hbwp_message
        if is_text(hbwp_msg) then
            try
                set hbwp_msg to bytes.from_text(hbwp_msg)
            catch hbwp_key_error
                give back []
            end
        end
        if valid_byte_list(hbwp_msg) is no then
            give back []
        end
        if not is_record(hbwp_pads) or hbwp_pads.ok is not yes or valid_byte_list(hbwp_pads.ipad) is no or valid_byte_list(hbwp_pads.opad) is no then
            give back []
        end
        set hbwp_inner to hex.decode(hash.sha256(chain(hbwp_pads.ipad, hbwp_msg)))
        give back hex.decode(hash.sha256(chain(hbwp_pads.opad, hbwp_inner)))
    end

    to hmac_bytes_with_pads_unchecked(hbwpu_pads, hbwpu_message)
        // Internal fast path for PBKDF2 rounds: pads were validated once by
        // hmac_pads and the message is a 32-byte digest generated locally.
        // Avoids repeated validation/text branches in the production PBKDF2 loop.
        set hbwpu_inner to hex.decode(hash.sha256(chain(hbwpu_pads.ipad, hbwpu_message)))
        give back hex.decode(hash.sha256(chain(hbwpu_pads.opad, hbwpu_inner)))
    end

    to hmac_bytes(hm_key, hm_message)
        if valid_byte_or_text(hm_key) is no or valid_byte_or_text(hm_message) is no then
            give back []
        end
        set hm_pads to hmac_pads(hm_key)
        if is_record(hm_pads) is no or hm_pads.ok is not yes then
            give back []
        end
        give back hmac_bytes_with_pads(hm_pads, hm_message)
    end

    to hmac_hex(hh_key, hh_message)
        give back hex.encode(hmac_bytes(hh_key, hh_message))
    end

    to counter_bytes(cb_counter)
        set cb_value to 0
        if is_number(cb_counter) then
            set cb_value to floor(cb_counter) % HASH_MODULUS
            if cb_value < 0 then
                set cb_value to cb_value + HASH_MODULUS
            end
        end
        give back [floor(cb_value / 16777216) % 256, floor(cb_value / 65536) % 256, floor(cb_value / 256) % 256, cb_value % 256]
    end

    to xor_keystream(xk_key, xk_nonce, xk_data)
        set xk_out to []
        if valid_byte_list(xk_key) is no or valid_byte_list(xk_nonce) is no or valid_byte_list(xk_data) is no then
            give back xk_out
        end
        // Precompute validated HMAC key pads once instead of re-deriving and
        // re-validating them for every 32-byte stream block. Large sealed
        // tokens therefore cannot amplify key setup into interpreter CPU DoS.
        set xk_pads to hmac_pads(xk_key)
        if not is_record(xk_pads) or xk_pads.ok is not yes then
            give back xk_out
        end
        set xk_label to bytes.from_text(STREAM_LABEL)
        set xk_counter to 0
        set xk_offset to 0
        while xk_offset < length(xk_data)
            set xk_block to hmac_bytes_with_pads_unchecked(xk_pads, chain(xk_label, xk_nonce, counter_bytes(xk_counter)))
            if length(xk_block) is not 32 then
                give back []
            end
            set xk_i to 0
            while xk_i < 32 and xk_offset < length(xk_data)
                append("xk_out", xor_byte(xk_data[xk_offset], xk_block[xk_i]))
                set xk_offset to xk_offset + 1
                set xk_i to xk_i + 1
            end
            set xk_counter to xk_counter + 1
        end
        give back xk_out
    end

    to xor_bytes_result(xbr_left, xbr_right)
        import AppResticTables
        set xbr_out to []
        if valid_byte_list(xbr_left) is no or valid_byte_list(xbr_right) is no then
            give back xbr_out
        end
        set xbr_count to length(xbr_left)
        if length(xbr_right) < xbr_count then
            set xbr_count to length(xbr_right)
        end
        set xbr_table to AppResticTables.xor_byte_table()
        set xbr_i to 0
        while xbr_i < xbr_count
            append("xbr_out", xbr_table[xbr_left[xbr_i] * 256 + xbr_right[xbr_i]])
            set xbr_i to xbr_i + 1
        end
        give back xbr_out
    end

    to xor_bytes32_table_unchecked(xb32_left, xb32_right, xb32_table)
        // Internal PBKDF2 accumulator XOR for two validated 32-byte digests.
        // Uses the precomputed byte XOR table indexed by (left[i] * 256 + right[i]);
        // callers fetch the table once per derivation instead of per iteration.
        set xb32_out to []
        append("xb32_out", xb32_table[xb32_left[0] * 256 + xb32_right[0]])
        append("xb32_out", xb32_table[xb32_left[1] * 256 + xb32_right[1]])
        append("xb32_out", xb32_table[xb32_left[2] * 256 + xb32_right[2]])
        append("xb32_out", xb32_table[xb32_left[3] * 256 + xb32_right[3]])
        append("xb32_out", xb32_table[xb32_left[4] * 256 + xb32_right[4]])
        append("xb32_out", xb32_table[xb32_left[5] * 256 + xb32_right[5]])
        append("xb32_out", xb32_table[xb32_left[6] * 256 + xb32_right[6]])
        append("xb32_out", xb32_table[xb32_left[7] * 256 + xb32_right[7]])
        append("xb32_out", xb32_table[xb32_left[8] * 256 + xb32_right[8]])
        append("xb32_out", xb32_table[xb32_left[9] * 256 + xb32_right[9]])
        append("xb32_out", xb32_table[xb32_left[10] * 256 + xb32_right[10]])
        append("xb32_out", xb32_table[xb32_left[11] * 256 + xb32_right[11]])
        append("xb32_out", xb32_table[xb32_left[12] * 256 + xb32_right[12]])
        append("xb32_out", xb32_table[xb32_left[13] * 256 + xb32_right[13]])
        append("xb32_out", xb32_table[xb32_left[14] * 256 + xb32_right[14]])
        append("xb32_out", xb32_table[xb32_left[15] * 256 + xb32_right[15]])
        append("xb32_out", xb32_table[xb32_left[16] * 256 + xb32_right[16]])
        append("xb32_out", xb32_table[xb32_left[17] * 256 + xb32_right[17]])
        append("xb32_out", xb32_table[xb32_left[18] * 256 + xb32_right[18]])
        append("xb32_out", xb32_table[xb32_left[19] * 256 + xb32_right[19]])
        append("xb32_out", xb32_table[xb32_left[20] * 256 + xb32_right[20]])
        append("xb32_out", xb32_table[xb32_left[21] * 256 + xb32_right[21]])
        append("xb32_out", xb32_table[xb32_left[22] * 256 + xb32_right[22]])
        append("xb32_out", xb32_table[xb32_left[23] * 256 + xb32_right[23]])
        append("xb32_out", xb32_table[xb32_left[24] * 256 + xb32_right[24]])
        append("xb32_out", xb32_table[xb32_left[25] * 256 + xb32_right[25]])
        append("xb32_out", xb32_table[xb32_left[26] * 256 + xb32_right[26]])
        append("xb32_out", xb32_table[xb32_left[27] * 256 + xb32_right[27]])
        append("xb32_out", xb32_table[xb32_left[28] * 256 + xb32_right[28]])
        append("xb32_out", xb32_table[xb32_left[29] * 256 + xb32_right[29]])
        append("xb32_out", xb32_table[xb32_left[30] * 256 + xb32_right[30]])
        append("xb32_out", xb32_table[xb32_left[31] * 256 + xb32_right[31]])
        give back xb32_out
    end

    to xor_bytes32_unchecked(xb32_left, xb32_right)
        import AppResticTables
        give back xor_bytes32_table_unchecked(xb32_left, xb32_right, AppResticTables.xor_byte_table())
    end

    to derive_key_rounds_min(dkr_password, dkr_salt_hex, dkr_iterations, dkr_min)
        import AppResticTables
        if not is_text(dkr_password) then
            give back ""
        end
        if trim(dkr_password) is "" then
            give back ""
        end
        if valid_salt_hex(dkr_salt_hex) is no then
            give back ""
        end
        set dkr_password_bytes to []
        try
            set dkr_password_bytes to bytes.from_text(dkr_password)
        catch dkr_password_error
            give back ""
        end
        if valid_byte_list(dkr_password_bytes) is no or length(dkr_password_bytes) is 0 then
            give back ""
        end
        if finite_integer(dkr_iterations) is no or finite_integer(dkr_min) is no then
            give back ""
        end
        if dkr_min is not MIN_PRODUCTION_ITERATIONS then
            give back ""
        end
        set dkr_rounds to dkr_iterations
        if dkr_rounds < dkr_min or dkr_rounds > MAX_ITERATIONS then
            give back ""
        end
        set dkr_pads to hmac_pads(dkr_password_bytes)
        if is_record(dkr_pads) is no or dkr_pads.ok is not yes then
            give back ""
        end
        set dkr_xor_table to AppResticTables.xor_byte_table()
        set dkr_block to chain(hex.decode(dkr_salt_hex), [0, 0, 0, 1])
        set dkr_u to hmac_bytes_with_pads_unchecked(dkr_pads, dkr_block)
        if length(dkr_u) is not 32 then
            give back ""
        end
        set dkr_result to dkr_u
        set dkr_i to 1
        while dkr_i < dkr_rounds
            set dkr_u to hmac_bytes_with_pads_unchecked(dkr_pads, dkr_u)
            if length(dkr_u) is not 32 then
                give back ""
            end
            set dkr_result to xor_bytes32_table_unchecked(dkr_result, dkr_u, dkr_xor_table)
            set dkr_i to dkr_i + 1
        end
        give back hex.encode(dkr_result)
    end

    to derive_key_rounds(dkr_password, dkr_salt_hex, dkr_iterations)
        give back derive_key_rounds_min(dkr_password, dkr_salt_hex, dkr_iterations, MIN_PRODUCTION_ITERATIONS)
    end

    to derive_key(dk_password, dk_salt_hex, dk_iterations)
        // Production library callers must never accept weak iteration counts.
        give back derive_key_rounds(dk_password, dk_salt_hex, dk_iterations)
    end

    to derive_key_test(dk_password, dk_salt_hex, dk_iterations)
        // Deprecated no-op compatibility shim: production module exposes no
        // weak-KDF escape. Tests use AppResticTestFixture.derive_key_test.
        give back derive_key_rounds(dk_password, dk_salt_hex, dk_iterations)
    end

    to subkey_text(skt_master_hex, skt_label)
        give back hash.sha256(bytes.from_text(to_text(skt_master_hex) + ":" + to_text(skt_label)))
    end

    to auth_tag(at_key, at_nonce, at_ciphertext)
        set at_label to bytes.from_text(TAG_LABEL)
        give back hmac_bytes(at_key, chain(at_label, at_nonce, at_ciphertext))
    end

    to identity_text_has_control_char(ithc_value)
        // Early helper usable by object sealing/open before the general path
        // text validator is declared. Rejects NUL, C0/C1 controls and DEL
        // bytes in the UTF-8 encoding.
        if not is_text(ithc_value) then
            give back yes
        end
        set ithc_bytes to []
        try
            set ithc_bytes to bytes.from_text(ithc_value)
        catch ithc_error
            give back yes
        end
        if valid_byte_list(ithc_bytes) is no then
            give back yes
        end
        set ithc_i to 0
        while ithc_i < length(ithc_bytes)
            set ithc_b to ithc_bytes[ithc_i]
            if ithc_b < 32 or ithc_b is 127 then
                give back yes
            end
            // C1 controls are UTF-8 0xC2 0x80..0x9F.
            if ithc_b is 194 and ithc_i + 1 < length(ithc_bytes) then
                set ithc_b2 to ithc_bytes[ithc_i + 1]
                if ithc_b2 >= 128 and ithc_b2 <= 159 then
                    give back yes
                end
            end
            set ithc_i to ithc_i + 1
        end
        give back no
    end

    to auth_tag_bound(atb_key, atb_nonce, atb_ciphertext, atb_identity)
        // Bind the authenticated tag to the logical object identity so a
        // sealed chunk/pack entry cannot be transplanted to another object.
        // Identity must be control-free UTF-8 <= 512 bytes: the legacy v2
        // framing uses a single NUL delimiter, which is unambiguous only when
        // the identity itself cannot contain NUL/control bytes. For the
        // canonical 16-byte nonce used by stored tokens, that framing is
        // injective and keeps frozen v2 vectors stable. Non-canonical
        // nonce lengths use explicit length-prefixed framing so the direct
        // helper is unambiguous for arbitrary callers too.
        set atb_id_len to safe_text_byte_length_capped(atb_identity, 512)
        if not is_text(atb_identity) or atb_identity is "" or atb_id_len < 0 or atb_id_len > 512 then
            give back []
        end
        if identity_text_has_control_char(atb_identity) is yes then
            give back []
        end
        if valid_byte_list(atb_nonce) is no or valid_byte_list(atb_ciphertext) is no then
            give back []
        end
        set atb_id to bytes.from_text(atb_identity)
        if length(atb_nonce) is 16 then
            set atb_label to bytes.from_text(TAG_LABEL + "bound:v1:")
            give back hmac_bytes(atb_key, chain(atb_label, atb_id, [0], atb_nonce, atb_ciphertext))
        end
        set atb_label to bytes.from_text(TAG_LABEL + "bound:v2:lp:")
        set atb_id_len_bytes to [floor(atb_id_len / 16777216) % 256, floor(atb_id_len / 65536) % 256, floor(atb_id_len / 256) % 256, atb_id_len % 256]
        set atb_nonce_len to length(atb_nonce)
        set atb_nonce_len_bytes to [floor(atb_nonce_len / 16777216) % 256, floor(atb_nonce_len / 65536) % 256, floor(atb_nonce_len / 256) % 256, atb_nonce_len % 256]
        set atb_cipher_len to length(atb_ciphertext)
        set atb_cipher_len_bytes to [floor(atb_cipher_len / 16777216) % 256, floor(atb_cipher_len / 65536) % 256, floor(atb_cipher_len / 256) % 256, atb_cipher_len % 256]
        give back hmac_bytes(atb_key, chain(atb_label, atb_id_len_bytes, atb_id, atb_nonce_len_bytes, atb_nonce, atb_cipher_len_bytes, atb_ciphertext))
    end

    to derive_chunk_id(dc_id_master_hex, dc_id_data)
        // Repository-keyed domain-separated chunk identity: HMAC-SHA256 under
        // a dedicated chunk-id subkey of the master key. Identical plaintext
        // in different repositories produces unrelated ids, and repository
        // observers cannot confirm guessed chunk contents by hashing.
        if valid_master_hex(dc_id_master_hex) is no or valid_byte_list(dc_id_data) is no then
            give back ""
        end
        set dc_id_key to hex.decode(subkey_text(dc_id_master_hex, "chunk-id"))
        set dc_id_domain to bytes.from_text("app-restic:chunk-id:v1:")
        give back hmac_hex(dc_id_key, chain(dc_id_domain, dc_id_data))
    end

    to derive_seal_nonce(dsn_master_hex, dsn_base_nonce_hex, dsn_data)
        // Bind the effective stream nonce with HMAC-SHA256 under the
        // master-derived nonce subkey over the caller nonce, plaintext byte
        // length, and plaintext bytes. The plaintext is never hashed with an
        // unkeyed digest before keyed binding, so an unkeyed collision cannot
        // collapse two plaintexts to the same (nonce, keystream) pair.
        // Reusing a caller nonce with different plaintext still yields
        // distinct effective nonces; identical master/nonce/plaintext stays
        // deterministic for content-addressed chunk/snapshot storage.
        if valid_master_hex(dsn_master_hex) is no or valid_nonce_hex(dsn_base_nonce_hex) is no or valid_byte_list(dsn_data) is no then
            give back ""
        end
        set dsn_nonce_key to hex.decode(subkey_text(dsn_master_hex, "nonce"))
        if valid_byte_list(dsn_nonce_key) is no or length(dsn_nonce_key) is not 32 then
            give back ""
        end
        set dsn_len to length(dsn_data)
        set dsn_len_bytes to [floor(dsn_len / 16777216) % 256, floor(dsn_len / 65536) % 256, floor(dsn_len / 256) % 256, dsn_len % 256]
        set dsn_message to chain(bytes.from_text("app-restic:seal-nonce:v2:"), hex.decode(dsn_base_nonce_hex), dsn_len_bytes, dsn_data)
        set dsn_mac to hmac_bytes(dsn_nonce_key, dsn_message)
        if valid_byte_list(dsn_mac) is no or length(dsn_mac) is not 32 then
            give back ""
        end
        set dsn_derived to text.slice(hex.encode(dsn_mac), 0, 32)
        if valid_nonce_hex(dsn_derived) is no then
            give back ""
        end
        give back dsn_derived
    end

    to seal_bytes_with_nonce(sbw_master_hex, sbw_data, sbw_nonce_hex)
        // Bytes tokens are always authenticated with the explicit default
        // identity "bytes:v1"; there is no unbound legacy tag path.
        // Implemented inline (not via a forward call) because module
        // functions resolve in declaration order.
        if valid_master_hex(sbw_master_hex) is no or valid_nonce_hex(sbw_nonce_hex) is no then
            give back ""
        end
        if valid_byte_list(sbw_data) is no then
            give back ""
        end
        set sbw_effective_nonce_hex to derive_seal_nonce(sbw_master_hex, sbw_nonce_hex, sbw_data)
        if valid_nonce_hex(sbw_effective_nonce_hex) is no then
            give back ""
        end
        set sbw_enc_key to hex.decode(subkey_text(sbw_master_hex, "enc"))
        set sbw_mac_key to hex.decode(subkey_text(sbw_master_hex, "mac"))
        set sbw_nonce to hex.decode(sbw_effective_nonce_hex)
        set sbw_ciphertext to xor_keystream(sbw_enc_key, sbw_nonce, sbw_data)
        set sbw_tag to auth_tag_bound(sbw_mac_key, sbw_nonce, sbw_ciphertext, "bytes:v1")
        if length(sbw_tag) is not 32 then
            give back ""
        end
        give back base64.encode(chain(chain(sbw_nonce, sbw_ciphertext), sbw_tag))
    end

    to seal_object_bytes_with_nonce(sobw_master_hex, sobw_data, sobw_nonce_hex, sobw_identity)
        if valid_master_hex(sobw_master_hex) is no or valid_nonce_hex(sobw_nonce_hex) is no then
            give back ""
        end
        if valid_byte_list(sobw_data) is no then
            give back ""
        end
        set sobw_id_len to safe_text_byte_length_capped(sobw_identity, 512)
        if not is_text(sobw_identity) or sobw_identity is "" or sobw_id_len < 0 or sobw_id_len > 512 or identity_text_has_control_char(sobw_identity) is yes then
            give back ""
        end
        set sobw_effective_nonce_hex to derive_seal_nonce(sobw_master_hex, sobw_nonce_hex, sobw_data)
        if valid_nonce_hex(sobw_effective_nonce_hex) is no then
            give back ""
        end
        set sobw_enc_key to hex.decode(subkey_text(sobw_master_hex, "enc"))
        set sobw_mac_key to hex.decode(subkey_text(sobw_master_hex, "mac"))
        set sobw_nonce to hex.decode(sobw_effective_nonce_hex)
        set sobw_ciphertext to xor_keystream(sobw_enc_key, sobw_nonce, sobw_data)
        set sobw_tag to auth_tag_bound(sobw_mac_key, sobw_nonce, sobw_ciphertext, sobw_identity)
        if length(sobw_tag) is not 32 then
            give back ""
        end
        give back base64.encode(chain(chain(sobw_nonce, sobw_ciphertext), sobw_tag))
    end

    to open_bytes(ob_master_hex, ob_token)
        // Legacy compatibility entrypoint: strictly requires the default
        // identity-bound tag produced by seal_bytes_with_nonce ("bytes:v1").
        // Unbound auth_tag tokens are rejected instead of accepted.
        if valid_master_hex(ob_master_hex) is no then
            give back {ok: no, value: [], error: "master key is malformed"}
        end
        if not is_text(ob_token) then
            give back {ok: no, value: [], error: "token is not valid base64"}
        end
        if length(ob_token) > MAX_SEALED_TOKEN_CHARS then
            give back {ok: no, value: [], error: "token exceeds the maximum supported size"}
        end
        set ob_raw to []
        try
            set ob_raw to base64.decode(ob_token)
        catch ob_decode_error
            give back {ok: no, value: [], error: "token is not valid base64"}
        end
        if valid_byte_list(ob_raw) is no or base64.encode(ob_raw) is not ob_token then
            give back {ok: no, value: [], error: "token is not valid base64"}
        end
        if length(ob_raw) > MAX_SEALED_TOKEN_BYTES then
            give back {ok: no, value: [], error: "token exceeds the maximum supported size"}
        end
        if length(ob_raw) < 48 then
            give back {ok: no, value: [], error: "token is too short"}
        end
        set ob_nonce to byte_slice(ob_raw, 0, 16)
        if temp_zero_nonce_check(ob_nonce) is yes then
            give back {ok: no, value: [], error: "nonce is malformed"}
        end
        set ob_ciphertext to byte_slice(ob_raw, 16, length(ob_raw) - 48)
        set ob_tag to byte_slice(ob_raw, length(ob_raw) - 32, 32)
        set ob_mac_key to hex.decode(subkey_text(ob_master_hex, "mac"))
        set ob_expected to auth_tag_bound(ob_mac_key, ob_nonce, ob_ciphertext, "bytes:v1")
        if length(ob_expected) is not 32 or equal_bytes_fixed(ob_tag, ob_expected, 32) is no then
            give back {ok: no, value: [], error: "authentication failed"}
        end
        set ob_mac_key to drop_secret_reference_bytes(ob_mac_key)
        set ob_enc_key to hex.decode(subkey_text(ob_master_hex, "enc"))
        set ob_value to xor_keystream(ob_enc_key, ob_nonce, ob_ciphertext)
        set ob_enc_key to drop_secret_reference_bytes(ob_enc_key)
        give back {ok: yes, value: ob_value, error: nothing}
    end

    to open_object_bytes(oob_master_hex, oob_token, oob_identity)
        if valid_master_hex(oob_master_hex) is no then
            give back {ok: no, value: [], error: "master key is malformed"}
        end
        set oob_id_len to safe_text_byte_length_capped(oob_identity, 512)
        if not is_text(oob_identity) or oob_identity is "" or oob_id_len < 0 or oob_id_len > 512 or identity_text_has_control_char(oob_identity) is yes then
            give back {ok: no, value: [], error: "object identity is malformed"}
        end
        if not is_text(oob_token) then
            give back {ok: no, value: [], error: "token is not valid base64"}
        end
        if length(oob_token) > MAX_SEALED_TOKEN_CHARS then
            give back {ok: no, value: [], error: "token exceeds the maximum supported size"}
        end
        set oob_raw to []
        try
            set oob_raw to base64.decode(oob_token)
        catch oob_decode_error
            give back {ok: no, value: [], error: "token is not valid base64"}
        end
        if valid_byte_list(oob_raw) is no or base64.encode(oob_raw) is not oob_token then
            give back {ok: no, value: [], error: "token is not valid base64"}
        end
        if length(oob_raw) > MAX_SEALED_TOKEN_BYTES then
            give back {ok: no, value: [], error: "token exceeds the maximum supported size"}
        end
        if length(oob_raw) < 48 then
            give back {ok: no, value: [], error: "token is too short"}
        end
        set oob_nonce to byte_slice(oob_raw, 0, 16)
        if temp_zero_nonce_check(oob_nonce) is yes then
            give back {ok: no, value: [], error: "nonce is malformed"}
        end
        set oob_ciphertext to byte_slice(oob_raw, 16, length(oob_raw) - 48)
        set oob_tag to byte_slice(oob_raw, length(oob_raw) - 32, 32)
        set oob_mac_key to hex.decode(subkey_text(oob_master_hex, "mac"))
        set oob_expected to auth_tag_bound(oob_mac_key, oob_nonce, oob_ciphertext, oob_identity)
        if equal_bytes_fixed(oob_tag, oob_expected, 32) is no then
            give back {ok: no, value: [], error: "authentication failed"}
        end
        set oob_mac_key to drop_secret_reference_bytes(oob_mac_key)
        set oob_enc_key to hex.decode(subkey_text(oob_master_hex, "enc"))
        set oob_value to xor_keystream(oob_enc_key, oob_nonce, oob_ciphertext)
        set oob_enc_key to drop_secret_reference_bytes(oob_enc_key)
        give back {ok: yes, value: oob_value, error: nothing}
    end

    to slice_hex(sh_value, sh_start, sh_count)
        if not is_text(sh_value) or finite_number(sh_start) is no or finite_number(sh_count) is no then
            give back ""
        end
        if sh_start < 0 then
            set sh_start to 0
        end
        if sh_count <= 0 then
            give back ""
        end
        set sh_start to floor(sh_start)
        set sh_count to floor(sh_count)
        if finite_number(sh_start) is no or finite_number(sh_count) is no or sh_start < 0 or sh_count <= 0 then
            give back ""
        end
        if sh_start > MAX_SAFE_INTEGER or sh_count > MAX_SAFE_INTEGER then
            give back ""
        end
        set sh_stop to sh_start + sh_count
        if finite_number(sh_stop) is no then
            give back ""
        end
        if sh_stop > length(sh_value) then
            set sh_stop to length(sh_value)
        end
        if sh_start >= length(sh_value) then
            give back ""
        end
        give back text.slice(sh_value, sh_start, sh_stop - sh_start)
    end

    to seal_with_nonce(swm_master_hex, swm_text, swm_nonce_hex)
        if valid_master_hex(swm_master_hex) is no or valid_nonce_hex(swm_nonce_hex) is no or not is_text(swm_text) then
            give back ""
        end
        set swm_bytes to []
        try
            set swm_bytes to bytes.from_text(swm_text)
        catch swm_bytes_error
            give back ""
        end
        give back seal_bytes_with_nonce(swm_master_hex, swm_bytes, swm_nonce_hex)
    end

    to seal(se_master_hex, se_text)
        if valid_master_hex(se_master_hex) is no or not is_text(se_text) then
            give back ""
        end
        set se_bytes to []
        try
            set se_bytes to bytes.from_text(se_text)
        catch se_bytes_error
            give back ""
        end
        give back seal_object_bytes_with_nonce(se_master_hex, se_bytes, fresh_nonce(), "public:sealed-text:v1")
    end

    to seal_object_with_nonce(sow_master_hex, sow_text, sow_nonce_hex, sow_identity)
        if valid_master_hex(sow_master_hex) is no or valid_nonce_hex(sow_nonce_hex) is no or not is_text(sow_text) then
            give back ""
        end
        set sow_bytes to []
        try
            set sow_bytes to bytes.from_text(sow_text)
        catch sow_bytes_error
            give back ""
        end
        give back seal_object_bytes_with_nonce(sow_master_hex, sow_bytes, sow_nonce_hex, sow_identity)
    end

    to open(op_master_hex, op_token)
        // Public tokens must carry the identity-bound object authentication
        // tag. Unbound legacy byte tokens are never accepted as a downgrade.
        set op_opened to open_object_bytes(op_master_hex, op_token, "public:sealed-text:v1")
        if op_opened.ok is no then
            give back {ok: no, value: nothing, error: op_opened.error}
        end
        set op_bound_text to ""
        try
            set op_bound_text to bytes.text(op_opened.value)
        catch op_bound_text_error
            give back {ok: no, value: nothing, error: "plaintext is not valid text"}
        end
        give back {ok: yes, value: op_bound_text, error: nothing}
    end

    to open_object(oo_master_hex, oo_token, oo_identity)
        set oo_opened to open_object_bytes(oo_master_hex, oo_token, oo_identity)
        if oo_opened.ok is no then
            give back {ok: no, value: nothing, error: oo_opened.error}
        end
        set oo_text to ""
        try
            set oo_text to bytes.text(oo_opened.value)
        catch oo_text_error
            give back {ok: no, value: nothing, error: "plaintext is not valid text"}
        end
        give back {ok: yes, value: oo_text, error: nothing}
    end

    // ---- Content-defined chunking ----------------------------------------

    to positive_mod(pm_value, pm_modulus)
        if finite_number(pm_value) is no or finite_number(pm_modulus) is no or pm_modulus <= 0 then
            give back 0
        end
        set pm_result to pm_value % pm_modulus
        if pm_result < 0 then
            set pm_result to pm_result + pm_modulus
        end
        give back pm_result
    end

    to chunk_table_value(ctv_index)
        if finite_number(ctv_index) is no then
            give back 0
        end
        // HASH_MULTIPLIER = 40503 * 65536 + 31153.  The direct product with
        // valid source offsets can exceed IEEE-754's exact 2^53 integer range,
        // so split both operands into 16-bit limbs and reduce modulo 2^32
        // using only products below 2^32. Result is (index * HASH_MULTIPLIER) mod 2^32.
        set ctv_value to floor(ctv_index)
        set ctv_high_mult to 40503
        set ctv_low_mult to 31153
        set ctv_q to floor(ctv_value / 65536)
        set ctv_r to ctv_value - ctv_q * 65536
        set ctv_q to positive_mod(ctv_q, 65536)
        set ctv_r to positive_mod(ctv_r, 65536)
        set ctv_high_coeff to positive_mod(ctv_q * ctv_low_mult + ctv_r * ctv_high_mult, 65536)
        set ctv_low_full to ctv_r * ctv_low_mult
        set ctv_low_carry to floor(ctv_low_full / 65536)
        set ctv_low to ctv_low_full - ctv_low_carry * 65536
        set ctv_high to positive_mod(ctv_high_coeff + ctv_low_carry, 65536)
        give back ctv_high * 65536 + ctv_low
    end

    to chunk_bytes(cbk_master_hex, cbk_data, cbk_min, cbk_max, cbk_divisor)
        if not is_text(cbk_master_hex) or valid_master_hex(cbk_master_hex) is no then
            give back []
        end
        if not is_list(cbk_data) then
            give back []
        end
        if valid_byte_list(cbk_data) is no then
            give back []
        end
        if finite_integer(cbk_min) is no then
            set cbk_min to 1
        end
        if finite_integer(cbk_max) is no then
            set cbk_max to cbk_min
        end
        if finite_integer(cbk_divisor) is no then
            set cbk_divisor to 1
        end
        if cbk_min < 1 then
            set cbk_min to 1
        end
        if cbk_min > MAX_CHUNK_MAX then
            set cbk_min to MAX_CHUNK_MAX
        end
        if cbk_max < cbk_min then
            set cbk_max to cbk_min
        end
        if cbk_max > MAX_CHUNK_MAX then
            set cbk_max to MAX_CHUNK_MAX
        end
        if cbk_max < cbk_min then
            set cbk_max to cbk_min
        end
        if cbk_divisor < 1 then
            set cbk_divisor to 1
        end
        set cbk_chunks to []
        set cbk_total to length(cbk_data)
        set cbk_start to 0
        while cbk_start < cbk_total
            set cbk_pos to cbk_start
            set cbk_hash to 0
            while cbk_pos < cbk_total
                if cbk_pos - cbk_start >= HASH_WINDOW then
                    set cbk_out_index to cbk_pos - HASH_WINDOW
                    set cbk_hash to positive_mod(cbk_hash - chunk_table_value(cbk_data[cbk_out_index]) + HASH_MODULUS, HASH_MODULUS)
                end
                set cbk_hash to positive_mod(cbk_hash + chunk_table_value(cbk_data[cbk_pos]), HASH_MODULUS)
                set cbk_pos to cbk_pos + 1
                set cbk_len to cbk_pos - cbk_start
                if cbk_len >= cbk_min then
                    if positive_mod(cbk_hash, cbk_divisor) is 0 then
                        break
                    end
                    if cbk_len >= cbk_max then
                        break
                    end
                end
            end
            set cbk_slice to byte_slice(cbk_data, cbk_start, cbk_pos - cbk_start)
            set cbk_id to derive_chunk_id(cbk_master_hex, cbk_slice)
            if cbk_id is "" then
                give back []
            end
            append("cbk_chunks", {offset: cbk_start, size: cbk_pos - cbk_start, id: cbk_id, data: cbk_slice})
            set cbk_start to cbk_pos
        end
        give back cbk_chunks
    end

    to chunk_text(ctk_master_hex, ctk_text, ctk_min, ctk_max, ctk_divisor)
        if not is_text(ctk_master_hex) or valid_master_hex(ctk_master_hex) is no then
            give back []
        end
        if not is_text(ctk_text) then
            give back []
        end
        set ctk_data to []
        try
            set ctk_data to bytes.from_text(ctk_text)
        catch ctk_bytes_error
            give back []
        end
        give back chunk_bytes(ctk_master_hex, ctk_data, ctk_min, ctk_max, ctk_divisor)
    end

    to chunk_nonce(cn_id)
        give back slice_hex(hash.sha256("app-restic:chunk:" + cn_id), 0, 32)
    end

    to snapshot_nonce(sn_id)
        give back slice_hex(hash.sha256("app-restic:snapshot:" + sn_id), 0, 32)
    end

    to default_chunker()
        give back {min: 512, max: 4096, divisor: 1024, window: HASH_WINDOW}
    end

    to chunk_sealed_token_chars(cstc_plain)
        if finite_integer(cstc_plain) is no then
            give back -1
        end
        if cstc_plain < 0 then
            give back -1
        end
        // base64(nonce[16] + ciphertext[plain] + tag[32]) expands by 4/3
        // rounded up to a 4-character boundary.
        give back floor((cstc_plain + 48 + 2) / 3) * 4
    end

    to chunker_pack_invariant_ok(cpio_chunker)
        // A maximum-size chunk must always fit in a single readable pack after
        // sealing plus JSON entry overhead. Validate this explicitly instead of
        // relying on unrelated constants staying compatible.
        if not is_record(cpio_chunker) then
            give back no
        end
        if finite_integer(cpio_chunker.min) is no or finite_integer(cpio_chunker.max) is no or finite_integer(cpio_chunker.divisor) is no then
            give back no
        end
        if cpio_chunker.min < MIN_CHUNK_MIN or cpio_chunker.max < cpio_chunker.min or cpio_chunker.max > MAX_CHUNK_MAX or cpio_chunker.max > MAX_CHUNK_BYTES then
            give back no
        end
        set cpio_token_chars to chunk_sealed_token_chars(cpio_chunker.max)
        if cpio_token_chars < 0 then
            give back no
        end
        // Conservative JSON pack envelope + per-entry id/size/key overhead.
        if cpio_token_chars + 512 > MAX_PACK_BYTES then
            give back no
        end
        give back yes
    end

    to normalize_chunker(nc_chunker)
        if nc_chunker is nothing then
            give back {ok: yes, chunker: default_chunker(), message: ""}
        end
        if not is_record(nc_chunker) then
            give back {ok: no, chunker: default_chunker(), message: "Repository chunker is malformed."}
        end
        if finite_integer(nc_chunker.min) is no or finite_integer(nc_chunker.max) is no or finite_integer(nc_chunker.divisor) is no then
            give back {ok: no, chunker: default_chunker(), message: "Repository chunker fields must be finite integers."}
        end
        set nc_min to nc_chunker.min
        set nc_max to nc_chunker.max
        set nc_divisor to nc_chunker.divisor
        if nc_min < MIN_CHUNK_MIN then
            set nc_min to MIN_CHUNK_MIN
        end
        if nc_min > MAX_CHUNK_MAX then
            set nc_min to MAX_CHUNK_MAX
        end
        if nc_max < MIN_CHUNK_MIN then
            set nc_max to MIN_CHUNK_MIN
        end
        if nc_max > MAX_CHUNK_MAX then
            set nc_max to MAX_CHUNK_MAX
        end
        if nc_max < nc_min then
            set nc_max to nc_min
        end
        if nc_min > nc_max then
            set nc_min to nc_max
        end
        if chunker_pack_invariant_ok({min: nc_min, max: nc_max, divisor: nc_divisor}) is no then
            give back {ok: no, chunker: default_chunker(), message: "Repository chunker maximum cannot fit in a pack."}
        end
        if nc_divisor < 1 then
            set nc_divisor to 1
        end
        give back {ok: yes, chunker: {min: nc_min, max: nc_max, divisor: nc_divisor, window: HASH_WINDOW}, message: ""}
    end

    // ---- Store backends ---------------------------------------------------

    to text_char_codepoint(tcc_char)
        set tcc_bytes to []
        try
            set tcc_bytes to bytes.from_text(tcc_char)
        catch tcc_error
            give back -1
        end
        set tcc_len to length(tcc_bytes)
        if tcc_len is 1 then
            if tcc_bytes[0] > 127 then
                give back -1
            end
            give back tcc_bytes[0]
        end
        if tcc_len is 2 then
            if tcc_bytes[0] < 194 or tcc_bytes[0] > 223 or tcc_bytes[1] < 128 or tcc_bytes[1] > 191 then
                give back -1
            end
            give back (tcc_bytes[0] - 192) * 64 + (tcc_bytes[1] - 128)
        end
        if tcc_len is 3 then
            if tcc_bytes[0] < 224 or tcc_bytes[0] > 239 or tcc_bytes[1] < 128 or tcc_bytes[1] > 191 or tcc_bytes[2] < 128 or tcc_bytes[2] > 191 then
                give back -1
            end
            if tcc_bytes[0] is 224 and tcc_bytes[1] < 160 then
                give back -1
            end
            if tcc_bytes[0] is 237 and tcc_bytes[1] > 159 then
                give back -1
            end
            give back (tcc_bytes[0] - 224) * 4096 + (tcc_bytes[1] - 128) * 64 + (tcc_bytes[2] - 128)
        end
        if tcc_len is 4 then
            if tcc_bytes[0] < 240 or tcc_bytes[0] > 244 or tcc_bytes[1] < 128 or tcc_bytes[1] > 191 or tcc_bytes[2] < 128 or tcc_bytes[2] > 191 or tcc_bytes[3] < 128 or tcc_bytes[3] > 191 then
                give back -1
            end
            if tcc_bytes[0] is 240 and tcc_bytes[1] < 144 then
                give back -1
            end
            if tcc_bytes[0] is 244 and tcc_bytes[1] > 143 then
                give back -1
            end
            give back (tcc_bytes[0] - 240) * 262144 + (tcc_bytes[1] - 128) * 4096 + (tcc_bytes[2] - 128) * 64 + (tcc_bytes[3] - 128)
        end
        give back -1
    end

    to text_has_control_char(thc_value)
        if not is_text(thc_value) then
            give back yes
        end
        set thc_i to 0
        while thc_i < length(thc_value)
            set thc_char to text.slice(thc_value, thc_i, 1)
            set thc_code to text_char_codepoint(thc_char)
            if thc_code < 0 or thc_code < 32 or thc_code is 127 then
                give back yes
            end
            // C1 controls, soft hyphen, bidi and other invisible format chars.
            if thc_code >= 128 and thc_code <= 159 then
                give back yes
            end
            if thc_code is 173 or thc_code is 1564 or thc_code is 1806 or thc_code is 65279 then
                give back yes
            end
            if thc_code >= 8192 and thc_code <= 8207 then
                give back yes
            end
            if thc_code >= 8232 and thc_code <= 8238 then
                give back yes
            end
            if thc_code >= 8288 and thc_code <= 8303 then
                give back yes
            end
            if thc_code >= 65529 and thc_code <= 65531 then
                give back yes
            end
            if thc_code >= 917505 and thc_code <= 917631 then
                give back yes
            end
            set thc_i to thc_i + 1
        end
        give back no
    end

    to platform_unsafe_path_segment(pups_segment)
        if not is_text(pups_segment) or pups_segment is "" or pups_segment is "." or pups_segment is ".." then
            give back yes
        end
        if contains(pups_segment, ":") or contains(pups_segment, "<") or contains(pups_segment, ">") or contains(pups_segment, "\\") or contains(pups_segment, "\"") or contains(pups_segment, "|") or contains(pups_segment, "?") or contains(pups_segment, "*") then
            give back yes
        end
        if text.ends_with(pups_segment, ".") or text.ends_with(pups_segment, " ") then
            give back yes
        end
        set pups_lower to lowercase(pups_segment)
        set pups_base to pups_lower
        set pups_dot to text.index_of(pups_lower, ".")
        if pups_dot is not nothing then
            set pups_base to text.slice(pups_lower, 0, pups_dot)
        end
        if ends_with(pups_base, " ") or text.ends_with(pups_base, ".") then
            give back yes
        end
        if pups_base is "con" or pups_base is "prn" or pups_base is "aux" or pups_base is "nul" or pups_base is "conin$" or pups_base is "conout$" then
            give back yes
        end
        if length(pups_base) is 4 then
            set pups_prefix to text.slice(pups_base, 0, 3)
            set pups_digit to text.slice(pups_base, 3, 1)
            if (pups_prefix is "com" or pups_prefix is "lpt") and contains("123456789", pups_digit) then
                give back yes
            end
        end
        give back no
    end

    to text_has_non_ascii(thn_value)
        if not is_text(thn_value) then
            give back yes
        end
        set thn_bytes to []
        try
            set thn_bytes to bytes.from_text(thn_value)
        catch thn_error
            give back yes
        end
        set thn_i to 0
        while thn_i < length(thn_bytes)
            if thn_bytes[thn_i] > 127 then
                give back yes
            end
            set thn_i to thn_i + 1
        end
        give back no
    end

    to text_char_from_codepoint(tcfc_code)
        if finite_integer(tcfc_code) is no or tcfc_code < 0 or tcfc_code > 1114111 then
            give back ""
        end
        set tcfc_code to floor(tcfc_code)
        if tcfc_code >= 55296 and tcfc_code <= 57343 then
            give back ""
        end
        if tcfc_code < 128 then
            give back bytes.text([tcfc_code])
        end
        if tcfc_code < 2048 then
            give back bytes.text([192 + floor(tcfc_code / 64), 128 + (tcfc_code % 64)])
        end
        if tcfc_code < 65536 then
            give back bytes.text([224 + floor(tcfc_code / 4096), 128 + (floor(tcfc_code / 64) % 64), 128 + (tcfc_code % 64)])
        end
        give back bytes.text([240 + floor(tcfc_code / 262144), 128 + (floor(tcfc_code / 4096) % 64), 128 + (floor(tcfc_code / 64) % 64), 128 + (tcfc_code % 64)])
    end

    to unicode_fold_lookup_table(ufl_code, ufl_table)
        set ufl_lo to 0
        set ufl_hi to length(ufl_table)
        while ufl_lo < ufl_hi
            set ufl_mid to floor((ufl_lo + ufl_hi) / 2)
            set ufl_entry to ufl_table[ufl_mid]
            if ufl_code < ufl_entry.code then
                set ufl_hi to ufl_mid
            else if ufl_code > ufl_entry.code then
                set ufl_lo to ufl_mid + 1
            else
                give back ufl_entry.repl
            end
        end
        give back ""
    end

    to unicode_fold_lookup(ufl_code)
        import AppResticTables
        give back unicode_fold_lookup_table(ufl_code, AppResticTables.unicode_fold_table())
    end

    to unicode_ccc_table(uccc_code, uccc_table)
        set uccc_lo to 0
        set uccc_hi to length(uccc_table)
        while uccc_lo < uccc_hi
            set uccc_mid to floor((uccc_lo + uccc_hi) / 2)
            set uccc_entry to uccc_table[uccc_mid]
            if uccc_code < uccc_entry.lo then
                set uccc_hi to uccc_mid
            else if uccc_code > uccc_entry.hi then
                set uccc_lo to uccc_mid + 1
            else
                give back uccc_entry.ccc
            end
        end
        give back 0
    end

    to unicode_ccc(uccc_code)
        import AppResticTables
        give back unicode_ccc_table(uccc_code, AppResticTables.canonical_ccc_ranges())
    end

    to unicode_has_compat_decomposition_table(uhcd_code, uhcd_table)
        if finite_integer(uhcd_code) is no or uhcd_code < 0 or uhcd_code > 1114111 then
            give back yes
        end
        set uhcd_lo to 0
        set uhcd_hi to length(uhcd_table)
        while uhcd_lo < uhcd_hi
            set uhcd_mid to floor((uhcd_lo + uhcd_hi) / 2)
            set uhcd_entry to uhcd_table[uhcd_mid]
            if uhcd_code < uhcd_entry.lo then
                set uhcd_hi to uhcd_mid
            else if uhcd_code > uhcd_entry.hi then
                set uhcd_lo to uhcd_mid + 1
            else
                give back yes
            end
        end
        give back no
    end

    to unicode_has_compat_decomposition(uhcd_code)
        import AppResticTables
        give back unicode_has_compat_decomposition_table(uhcd_code, AppResticTables.compat_decomp_ranges())
    end

    to text_has_compatibility_char(thcc_text)
        import AppResticTables
        if not is_text(thcc_text) then
            give back yes
        end
        set thcc_table to AppResticTables.compat_decomp_ranges()
        set thcc_i to 0
        while thcc_i < length(thcc_text)
            set thcc_char to text.slice(thcc_text, thcc_i, 1)
            set thcc_code to text_char_codepoint(thcc_char)
            if thcc_code < 0 then
                give back yes
            end
            if thcc_code >= 128 then
                if unicode_has_compat_decomposition_table(thcc_code, thcc_table) is yes then
                    give back yes
                end
            end
            set thcc_i to thcc_i + 1
        end
        give back no
    end

    to unicode_hangul_decompose(uhd_code)
        // Algorithmic Hangul syllable decomposition (Unicode UAX #15).
        if uhd_code < 44032 or uhd_code > 55203 then
            give back ""
        end
        set uhd_index to uhd_code - 44032
        set uhd_l to 4352 + floor(uhd_index / 588)
        set uhd_v to 4449 + (floor(uhd_index / 28) % 21)
        set uhd_t to 4519 + (uhd_index % 28)
        set uhd_out to text_char_from_codepoint(uhd_l) + text_char_from_codepoint(uhd_v)
        if uhd_t is not 4519 then
            set uhd_out to uhd_out + text_char_from_codepoint(uhd_t)
        end
        give back uhd_out
    end

    to canonical_marks_sorted(cms_marks)
        if length(cms_marks) < 2 then
            give back cms_marks
        end
        give back sort(cms_marks, "order")
    end

    to canonical_unicode_fold(cuf_text)
        import AppResticTables
        // Canonical caseless match key: full Unicode NFD + full casefold
        // (Unicode 16 table plus algorithmic Hangul decomposition), then
        // canonical combining-class ordering for each starter sequence.
        // NFC/NFD, case, casefold expansion, and mark-order aliases collapse to
        // one key while distinct text remains distinct. Compatibility
        // decomposition characters are rejected by valid_snapshot_path_text
        // rather than being folded here.
        if not is_text(cuf_text) then
            give back ""
        end
        set cuf_fold_table to AppResticTables.unicode_fold_table()
        set cuf_ccc_table to AppResticTables.canonical_ccc_ranges()
        set cuf_out to []
        set cuf_marks to []
        set cuf_seq to 0
        set cuf_i to 0
        while cuf_i < length(cuf_text)
            set cuf_char to text.slice(cuf_text, cuf_i, 1)
            set cuf_code to text_char_codepoint(cuf_char)
            set cuf_piece to ""
            if cuf_code >= 0 and cuf_code < 128 then
                set cuf_piece to lowercase(cuf_char)
            else if cuf_code >= 44032 and cuf_code <= 55203 then
                set cuf_piece to unicode_hangul_decompose(cuf_code)
            else
                set cuf_piece to unicode_fold_lookup_table(cuf_code, cuf_fold_table)
                if cuf_piece is "" then
                    set cuf_piece to cuf_char
                end
            end
            set cuf_j to 0
            while cuf_j < length(cuf_piece)
                set cuf_pchar to text.slice(cuf_piece, cuf_j, 1)
                set cuf_pcode to text_char_codepoint(cuf_pchar)
                set cuf_pccc to 0
                if cuf_pcode >= 128 then
                    set cuf_pccc to unicode_ccc_table(cuf_pcode, cuf_ccc_table)
                end
                if cuf_pccc is 0 then
                    if length(cuf_marks) > 0 then
                        set cuf_marks to canonical_marks_sorted(cuf_marks)
                        for each cuf_mark in cuf_marks
                            append("cuf_out", cuf_mark.ch)
                        end
                        set cuf_marks to []
                    end
                    append("cuf_out", cuf_pchar)
                else
                    // Equal combining classes must retain their original order
                    // (canonical ordering is stable). Encode class and source
                    // sequence into a unique numeric key so the ordering never
                    // depends on the sort implementation's tie behavior.
                    append("cuf_marks", {ccc: cuf_pccc, order: cuf_pccc * 1000000000 + cuf_seq, ch: cuf_pchar})
                    set cuf_seq to cuf_seq + 1
                end
                set cuf_j to cuf_j + 1
            end
            set cuf_i to cuf_i + 1
        end
        if length(cuf_marks) > 0 then
            set cuf_marks to canonical_marks_sorted(cuf_marks)
            for each cuf_mark in cuf_marks
                append("cuf_out", cuf_mark.ch)
            end
        end
        give back join(cuf_out, "")
    end

    to valid_snapshot_path_text(vspt_path)
        if not is_text(vspt_path) or vspt_path is "" then
            give back no
        end
        set vspt_byte_len to 0
        try
            set vspt_byte_len to length(bytes.from_text(vspt_path))
        catch vspt_error
            give back no
        end
        if vspt_byte_len > MAX_SNAPSHOT_PATH_BYTES then
            give back no
        end
        if text_has_control_char(vspt_path) is yes then
            give back no
        end
        // Valid UTF-8 names are accepted; canonical NFC/NFD and case-fold
        // collisions are rejected by canonical_restore_path_key instead of
        // blanket-rejecting non-ASCII input.
        if contains(vspt_path, "\\") or starts_with(vspt_path, "/") then
            give back no
        end
        // Reject Unicode compatibility-decomposition characters (fullwidth,
        // ligatures, etc.) instead of claiming full NFKC equivalence. This
        // prevents cross-platform restore aliases that canonical NFD/casefold
        // does not collapse.
        if text_has_compatibility_char(vspt_path) is yes then
            give back no
        end
        for each vspt_segment in split(vspt_path, "/")
            if platform_unsafe_path_segment(vspt_segment) is yes then
                give back no
            end
        end
        give back yes
    end

    to canonical_restore_path_key(crpk_path)
        if not is_text(crpk_path) then
            give back ""
        end
        if valid_snapshot_path_text(crpk_path) is no then
            give back ""
        end
        give back canonical_unicode_fold(crpk_path)
    end

    // Reject canonical ancestor/descendant path pairs such as "x" and
    // "x/y". Writing both would require one entry to overwrite a directory
    // or file created by the other, and alias folding can make the conflict
    // invisible to a raw string comparison.
    to canonical_paths_have_prefix_conflict(cppc_keys)
        if not is_list(cppc_keys) then
            give back no
        end
        set cppc_map to collections.defaultdict(no)
        for each cppc_key in cppc_keys
            if is_text(cppc_key) and cppc_key is not "" then
                set cppc_map to collections.put(cppc_map, cppc_key, yes)
            end
        end
        for each cppc_key in cppc_keys
            if is_text(cppc_key) and cppc_key is not "" and contains(cppc_key, "/") then
                set cppc_parts to split(cppc_key, "/")
                set cppc_prefix to ""
                set cppc_i to 0
                while cppc_i < length(cppc_parts) - 1
                    if cppc_i is 0 then
                        set cppc_prefix to cppc_parts[cppc_i]
                    else
                        set cppc_prefix to cppc_prefix + "/" + cppc_parts[cppc_i]
                    end
                    if collections.get(cppc_map, cppc_prefix).value is yes then
                        give back yes
                    end
                    set cppc_i to cppc_i + 1
                end
            end
        end
        give back no
    end

    to valid_snapshot_text_field(vstf_value, vstf_max_bytes, vstf_allow_empty)
        if not is_text(vstf_value) then
            give back no
        end
        if vstf_allow_empty is no and vstf_value is "" then
            give back no
        end
        if valid_nonnegative_integer(vstf_max_bytes, nothing) is no then
            give back no
        end
        set vstf_byte_len to 0
        try
            set vstf_byte_len to length(bytes.from_text(vstf_value))
        catch vstf_error
            give back no
        end
        if vstf_byte_len > vstf_max_bytes then
            give back no
        end
        if text_has_control_char(vstf_value) is yes then
            give back no
        end
        give back yes
    end

    to valid_s3_bucket(vsb_value)
        if not is_text(vsb_value) then
            give back no
        end
        if length(vsb_value) < 3 or length(vsb_value) > 63 then
            give back no
        end
        if starts_with(vsb_value, ".") or starts_with(vsb_value, "-") or text.ends_with(vsb_value, ".") or text.ends_with(vsb_value, "-") then
            give back no
        end
        if contains(vsb_value, "..") then
            give back no
        end
        give back byte_table_allowed(vsb_value, S3_BUCKET_TABLE)
    end

    to host_is_safe_remote(hsr_host)
        if not is_text(hsr_host) or hsr_host is "" then
            give back no
        end
        set hsr_lower to lowercase(hsr_host)
        if text_has_control_char(hsr_lower) is yes then
            give back no
        end
        if contains(hsr_lower, ":") or contains(hsr_lower, "[") or contains(hsr_lower, "]") then
            give back no
        end
        if starts_with(hsr_lower, ".") or text.ends_with(hsr_lower, ".") or starts_with(hsr_lower, "-") or text.ends_with(hsr_lower, "-") or contains(hsr_lower, "..") then
            give back no
        end
        set hsr_label_list to split(hsr_lower, ".")
        for each hsr_check_label in hsr_label_list
            if is_text(hsr_check_label) then
                if hsr_check_label is "" or length(hsr_check_label) > 63 then
                    give back no
                end
                if starts_with(hsr_check_label, "-") or text.ends_with(hsr_check_label, "-") then
                    give back no
                end
            else
                give back no
            end
        end
        set hsr_i to 0
        while hsr_i < length(hsr_lower)
            set hsr_char to text.slice(hsr_lower, hsr_i, 1)
            if contains("abcdefghijklmnopqrstuvwxyz0123456789.-", hsr_char) is no then
                give back no
            end
            set hsr_i to hsr_i + 1
        end
        if hsr_lower is "localhost" or text.ends_with(hsr_lower, ".localhost") or text.ends_with(hsr_lower, ".local") or text.ends_with(hsr_lower, ".internal") or text.ends_with(hsr_lower, ".localdomain") or text.ends_with(hsr_lower, ".home.arpa") or text.ends_with(hsr_lower, ".lan") or text.ends_with(hsr_lower, ".intranet") or text.ends_with(hsr_lower, ".corp") or text.ends_with(hsr_lower, ".nip.io") or text.ends_with(hsr_lower, ".sslip.io") or text.ends_with(hsr_lower, ".xip.io") or text.ends_with(hsr_lower, ".lvh.me") or text.ends_with(hsr_lower, ".localtest.me") or text.ends_with(hsr_lower, ".vcap.me") or text.ends_with(hsr_lower, ".traefik.me") or text.ends_with(hsr_lower, ".rbndr.us") then
            give back no
        end
        // Reject any numeric/alternate-base IPv4 spelling before the canonical
        // dotted-quad range check. Resolvers may treat leading-zero octets as
        // octal, short forms such as 127.1 as loopback, or hex forms as
        // integers, so only canonical public dotted-quad literals pass.
        set hsr_ip_like to yes
        set hsr_labels to split(hsr_lower, ".")
        for each hsr_label in hsr_labels
            set hsr_label_numeric to yes
            if hsr_label is "" then
                set hsr_label_numeric to no
            else
                set hsr_label_i to 0
                while hsr_label_i < length(hsr_label)
                    if contains("0123456789", text.slice(hsr_label, hsr_label_i, 1)) is no then
                        set hsr_label_numeric to no
                    end
                    set hsr_label_i to hsr_label_i + 1
                end
                if hsr_label_numeric is no then
                    if starts_with(hsr_label, "0x") or starts_with(hsr_label, "0X") or starts_with(hsr_label, "0b") or starts_with(hsr_label, "0B") or starts_with(hsr_label, "0o") or starts_with(hsr_label, "0O") then
                        set hsr_label_numeric to yes
                    else
                        set hsr_ip_like to no
                    end
                end
            end
        end
        if hsr_ip_like is yes then
            if length(hsr_labels) is not 4 then
                give back no
            end
            set hsr_vals to []
            for each hsr_octet in hsr_labels
                if hsr_octet is "" then
                    give back no
                end
                if length(hsr_octet) > 1 and starts_with(hsr_octet, "0") then
                    give back no
                end
                set hsr_octet_i to 0
                while hsr_octet_i < length(hsr_octet)
                    if contains("0123456789", text.slice(hsr_octet, hsr_octet_i, 1)) is no then
                        give back no
                    end
                    set hsr_octet_i to hsr_octet_i + 1
                end
                set hsr_octet_num to 0
                try
                    set hsr_octet_num to to_number(hsr_octet)
                catch hsr_octet_error
                    give back no
                end
                if is_number(hsr_octet_num) is no or floor(hsr_octet_num) is not hsr_octet_num or hsr_octet_num < 0 or hsr_octet_num > 255 then
                    give back no
                end
                append("hsr_vals", floor(hsr_octet_num))
            end
            set hsr_a to hsr_vals[0]
            set hsr_b to hsr_vals[1]
            if hsr_a is 0 or hsr_a is 10 or hsr_a is 127 or hsr_a >= 224 then
                give back no
            end
            if hsr_a is 169 and hsr_b is 254 then
                give back no
            end
            if hsr_a is 192 and hsr_b is 168 then
                give back no
            end
            if hsr_a is 172 and hsr_b >= 16 and hsr_b <= 31 then
                give back no
            end
            if hsr_a is 100 and hsr_b >= 64 and hsr_b <= 127 then
                give back no
            end
            if hsr_a is 198 and (hsr_b is 18 or hsr_b is 19) then
                give back no
            end
            if hsr_a is 192 and hsr_b is 0 and (hsr_vals[2] is 0 or hsr_vals[2] is 2) then
                give back no
            end
            if hsr_a is 192 and hsr_b is 88 and hsr_vals[2] is 99 then
                give back no
            end
            if hsr_a is 198 and hsr_b is 51 and hsr_vals[2] is 100 then
                give back no
            end
            if hsr_a is 203 and hsr_b is 0 and hsr_vals[2] is 113 then
                give back no
            end
            give back yes
        end
        if contains(hsr_lower, ".") is no then
            give back no
        end
        if hsr_lower is "metadata.google.internal" or hsr_lower is "metadata" then
            give back no
        end
        give back yes
    end

    to parsed_ipv4_public(ppv_addr)
        // Canonical dotted-quad IPv4 only: rejects alternate bases, short
        // forms, leading zeros, and all non-public/reserved ranges.
        if not is_text(ppv_addr) or ppv_addr is "" then
            give back no
        end
        if contains(ppv_addr, ":") is yes or text_has_control_char(ppv_addr) is yes then
            give back no
        end
        set ppv_parts to split(ppv_addr, ".")
        if length(ppv_parts) is not 4 then
            give back no
        end
        for each ppv_part in ppv_parts
            if not is_text(ppv_part) or ppv_part is "" then
                give back no
            end
            if length(ppv_part) > 3 then
                give back no
            end
            if length(ppv_part) > 1 and starts_with(ppv_part, "0") then
                give back no
            end
            set ppv_j to 0
            while ppv_j < length(ppv_part)
                if contains("0123456789", text.slice(ppv_part, ppv_j, 1)) is no then
                    give back no
                end
                set ppv_j to ppv_j + 1
            end
            set ppv_num to 0
            try
                set ppv_num to to_number(ppv_part)
            catch ppv_num_error
                give back no
            end
            if finite_integer(ppv_num) is no or ppv_num < 0 or ppv_num > 255 then
                give back no
            end
        end
        if host_is_safe_remote(ppv_addr) is no then
            give back no
        end
        give back yes
    end

    to hex_digit_nibble(hdn_char)
        set hdn_i to 0
        while hdn_i < 16
            if text.slice("0123456789abcdef", hdn_i, 1) is hdn_char then
                give back hdn_i
            end
            set hdn_i to hdn_i + 1
        end
        give back -1
    end

    to ipv6_side_groups(ish_text)
        // Returns {ok: yes, groups: [...]} or {ok: no, groups: []}.
        if not is_text(ish_text) then
            give back {ok: no, groups: []}
        end
        if ish_text is "" then
            give back {ok: yes, groups: []}
        end
        set ish_parts to split(ish_text, ":")
        set ish_groups to []
        for each ish_part in ish_parts
            if not is_text(ish_part) or ish_part is "" or length(ish_part) > 4 then
                give back {ok: no, groups: []}
            end
            set ish_val to 0
            set ish_j to 0
            while ish_j < length(ish_part)
                set ish_nib to hex_digit_nibble(text.slice(ish_part, ish_j, 1))
                if ish_nib < 0 then
                    give back {ok: no, groups: []}
                end
                set ish_val to ish_val * 16 + ish_nib
                set ish_j to ish_j + 1
            end
            append("ish_groups", ish_val)
        end
        give back {ok: yes, groups: ish_groups}
    end

    to ipv6_public_remote(ipr_addr)
        if not is_text(ipr_addr) or ipr_addr is "" then
            give back no
        end
        if text_has_control_char(ipr_addr) is yes or contains(ipr_addr, "%") is yes then
            give back no
        end
        set ipr_lower to lowercase(ipr_addr)
        if contains(ipr_lower, ".") is yes then
            // Fail closed on mixed IPv4-embedded forms (including
            // ::ffff:127.0.0.1 and IPv4-compatible addresses).
            give back no
        end
        set ipr_i to 0
        while ipr_i < length(ipr_lower)
            if contains("0123456789abcdef:", text.slice(ipr_lower, ipr_i, 1)) is no then
                give back no
            end
            set ipr_i to ipr_i + 1
        end
        set ipr_split to split(ipr_lower, "::")
        if length(ipr_split) > 2 then
            give back no
        end
        if length(ipr_split) is 2 then
            if contains(ipr_split[0], "::") is yes or contains(ipr_split[1], "::") is yes then
                give back no
            end
            set ipr_left_res to ipv6_side_groups(ipr_split[0])
            set ipr_right_res to ipv6_side_groups(ipr_split[1])
            if ipr_left_res.ok is no or ipr_right_res.ok is no then
                give back no
            end
            set ipr_left to ipr_left_res.groups
            set ipr_right to ipr_right_res.groups
            if length(ipr_left) + length(ipr_right) >= 8 then
                give back no
            end
            set ipr_groups to []
            for each ipr_g in ipr_left
                append("ipr_groups", ipr_g)
            end
            while length(ipr_groups) < 8 - length(ipr_right)
                append("ipr_groups", 0)
            end
            for each ipr_g in ipr_right
                append("ipr_groups", ipr_g)
            end
        else
            if length(ipr_split) is not 1 then
                give back no
            end
            set ipr_plain_res to ipv6_side_groups(ipr_lower)
            if ipr_plain_res.ok is no or length(ipr_plain_res.groups) is not 8 then
                give back no
            end
            set ipr_groups to ipr_plain_res.groups
        end
        if length(ipr_groups) is not 8 then
            give back no
        end
        set ipr_g0 to ipr_groups[0]
        set ipr_g1 to ipr_groups[1]
        // Unspecified ::, loopback ::1, and IPv4-mapped ::ffff:0:0/96.
        set ipr_all_zero to yes
        for each ipr_g in ipr_groups
            if ipr_g is not 0 then
                set ipr_all_zero to no
            end
        end
        if ipr_all_zero is yes then
            give back no
        end
        if ipr_groups[7] is 1 and ipr_groups[0] is 0 and ipr_groups[1] is 0 and ipr_groups[2] is 0 and ipr_groups[3] is 0 and ipr_groups[4] is 0 and ipr_groups[5] is 0 and ipr_groups[6] is 0 then
            give back no
        end
        if ipr_groups[0] is 0 and ipr_groups[1] is 0 and ipr_groups[2] is 0 and ipr_groups[3] is 0 and ipr_groups[4] is 0 and ipr_groups[5] is 65535 then
            give back no
        end
        // Multicast ff00::/8, link-local/site-local fe80::/10 and fec0::/10.
        if ipr_g0 >= 65280 then
            give back no
        end
        if ipr_g0 >= 65152 and ipr_g0 <= 65215 then
            give back no
        end
        // Unique-local fc00::/7 (includes deprecated site-local).
        if ipr_g0 >= 64512 and ipr_g0 <= 65023 then
            give back no
        end
        // Documentation 2001:db8::/32 and ORCHID 2001:10::/28.
        if ipr_g0 is 8193 and ipr_g1 is 3512 then
            give back no
        end
        if ipr_g0 is 8193 and ipr_g1 >= 16 and ipr_g1 <= 31 then
            give back no
        end
        give back yes
    end

    to resolved_address_is_public(rap_addr)
        if not is_text(rap_addr) or rap_addr is "" then
            give back no
        end
        if contains(rap_addr, ":") is yes then
            give back ipv6_public_remote(rap_addr)
        end
        give back parsed_ipv4_public(rap_addr)
    end

    to host_resolved_addresses_safe(hra_host, hra_addresses)
        // DNS-aware SSRF gate: a lexical hostname is only acceptable once
        // every connection-time resolved address is verified public. Any
        // empty/unparseable resolution or private/loopback/link-local/
        // reserved/metadata address fails closed; callers must pin the
        // verified addresses to the actual connection (no re-resolution).
        if host_is_safe_remote(hra_host) is no then
            give back no
        end
        if not is_list(hra_addresses) then
            give back no
        end
        if length(hra_addresses) is 0 then
            give back no
        end
        for each hra_addr in hra_addresses
            if resolved_address_is_public(hra_addr) is no then
                give back no
            end
        end
        give back yes
    end

    to remote_egress_policy()
        // The network API performs its own DNS resolution and cannot pin a
        // resolved address or replace the Host header, so app-restic never
        // claims resolution-time SSRF safety for live transport. Live remote
        // I/O stays disabled; callers validating an external transport must
        // resolve once, call host_resolved_addresses_safe, and connect to the
        // pinned public address with TLS SNI/Host verification intact.
        give back {live_network_enabled: no, dns_resolution_required: yes, address_pinning_required: yes, validate_with: "host_resolved_addresses_safe", reject_private_loopback_linklocal: yes, reject_ipv6_local_and_mapped: yes, explicit_egress_policy_required: yes, reason: "Redblue network API cannot pin resolved addresses; live remote access remains disabled and resolution-aware validation is exposed for audited transports."}
    end

    to remote_store_pin_resolution(rspr_store, rspr_addresses)
        if not is_record(rspr_store) or rspr_store.kind is not "remote" then
            give back {ok: no, store: nothing, message: "Remote store is malformed."}
        end
        set rspr_host to split(text.slice(rspr_store.base, length("https://"), length(rspr_store.base) - length("https://")), "/")[0]
        if host_resolved_addresses_safe(rspr_host, rspr_addresses) is no then
            give back {ok: no, store: nothing, message: "Remote host resolution is empty or includes a private/loopback/link-local/reserved address."}
        end
        set rspr_pinned to []
        for each rspr_addr in rspr_addresses
            set rspr_dup to no
            for each rspr_existing in rspr_pinned
                if rspr_existing is rspr_addr then
                    set rspr_dup to yes
                end
            end
            if rspr_dup is no then
                append("rspr_pinned", rspr_addr)
            end
        end
        set rspr_store.pinned_addresses to rspr_pinned
        set rspr_store.egress_verified to yes
        set rspr_store.egress_policy to "resolved-public-pinned"
        give back {ok: yes, store: rspr_store, message: ""}
    end

    to remote_store_egress_allowed(rsea_store)
        if not is_record(rsea_store) or rsea_store.kind is not "remote" then
            give back no
        end
        if rsea_store.egress_verified is not yes then
            give back no
        end
        if not is_list(rsea_store.pinned_addresses) then
            give back no
        end
        if length(rsea_store.pinned_addresses) is 0 then
            give back no
        end
        set rsea_host to split(text.slice(rsea_store.base, length("https://"), length(rsea_store.base) - length("https://")), "/")[0]
        give back host_resolved_addresses_safe(rsea_host, rsea_store.pinned_addresses)
    end

    to url_segments_safe(uss_text)
        if not is_text(uss_text) then
            give back no
        end
        if length(uss_text) > MAX_REMOTE_URL_CHARS then
            give back no
        end
        // Table scan rejects backslash, query/fragment/userinfo/escape
        // delimiters and all non-ASCII/control bytes without slice/contains
        // per-character scans.
        if byte_table_allowed(uss_text, REMOTE_PATH_TABLE) is no then
            give back no
        end
        set uss_segments to split(uss_text, "/")
        set uss_i to 0
        while uss_i < length(uss_segments)
            set uss_segment to uss_segments[uss_i]
            if uss_segment is "." or uss_segment is ".." then
                give back no
            end
            if uss_segment is "" and uss_i < length(uss_segments) - 1 then
                give back no
            end
            set uss_seg_bytes to []
            try
                set uss_seg_bytes to bytes.from_text(uss_segment)
            catch uss_seg_error
                give back no
            end
            set uss_prev_dot to no
            for each uss_byte in uss_seg_bytes
                if uss_byte is 46 then
                    if uss_prev_dot is yes then
                        give back no
                    end
                    set uss_prev_dot to yes
                else
                    set uss_prev_dot to no
                end
            end
            set uss_i to uss_i + 1
        end
        give back yes
    end

    to valid_remote_base(vrb_value)
        if not is_text(vrb_value) then
            give back no
        end
        if vrb_value is "" or trim(vrb_value) is not vrb_value then
            give back no
        end
        if length(vrb_value) > MAX_REMOTE_URL_CHARS then
            give back no
        end
        if text_has_control_char(vrb_value) is yes then
            give back no
        end
        set vrb_lower to lowercase(vrb_value)
        // Only HTTPS is accepted for remote stores; cleartext HTTP and
        // S3+HTTP endpoints are rejected to prevent credential/key exposure
        // and unsafe transport fallback. Private, loopback, link-local,
        // reserved, numeric/alternate-base and metadata hostnames are
        // rejected by host_is_safe_remote before any URL construction.
        if starts_with(vrb_lower, "https://") is no then
            give back no
        end
        set vrb_rest to text.slice(vrb_value, 8, length(vrb_value) - 8)
        if vrb_rest is "" or starts_with(vrb_rest, "/") then
            give back no
        end
        if url_segments_safe(vrb_rest) is no then
            give back no
        end
        set vrb_host to split(vrb_rest, "/")[0]
        if host_is_safe_remote(vrb_host) is no then
            give back no
        end
        give back yes
    end

    to is_directory(isd_path)
        if not is_text(isd_path) or isd_path is "" then
            give back no
        end
        if not files.exists(isd_path) then
            give back no
        end
        set isd_stat to safe_lstat(isd_path)
        if isd_stat is nothing or not is_record(isd_stat) then
            give back no
        end
        if isd_stat.is_symlink is yes or isd_stat.kind is "symlink" then
            give back no
        end
        if isd_stat.kind is not "directory" then
            give back no
        end
        try
            path.list(isd_path)
            give back yes
        catch isd_error
            give back no
        end
    end

    to pin_directory_fd(pdf_path, pdf_expected_real)
        if not is_text(pdf_path) or pdf_path is "" or not is_text(pdf_expected_real) or pdf_expected_real is "" then
            give back {ok: no, fd_path: "", handle: nothing, message: "Destination directory is malformed."}
        end
        set pdf_stat to safe_lstat(pdf_path)
        if is_record(pdf_stat) is no or pdf_stat.is_symlink is yes or pdf_stat.kind is not "directory" then
            give back {ok: no, fd_path: "", handle: nothing, message: "Destination directory is missing or unsafe."}
        end
        set pdf_before to []
        try
            set pdf_before to live_fd_names()
        catch pdf_before_error
            give back {ok: no, fd_path: "", handle: nothing, message: "Cannot enumerate descriptors to pin destination directory."}
        end
        set pdf_handle to nothing
        try
            set pdf_handle to files.open_lines(pdf_path)
        catch pdf_open_error
            give back {ok: no, fd_path: "", handle: nothing, message: "Cannot open destination directory descriptor."}
        end
        if pdf_handle is nothing then
            give back {ok: no, fd_path: "", handle: nothing, message: "Cannot open destination directory descriptor."}
        end
        set pdf_after to []
        try
            set pdf_after to live_fd_names()
        catch pdf_after_error
            try
                files.close(pdf_handle)
            catch pdf_close_error
            end
            give back {ok: no, fd_path: "", handle: nothing, message: "Cannot enumerate descriptors to pin destination directory."}
        end
        set pdf_fd_path to pinned_new_fd_path(pdf_before, pdf_after, pdf_expected_real)
        if pdf_fd_path is "" or path_real_text(pdf_fd_path) is not pdf_expected_real or path_same_file_text(pdf_fd_path, pdf_expected_real) is no then
            try
                files.close(pdf_handle)
            catch pdf_close_error
            end
            give back {ok: no, fd_path: "", handle: nothing, message: "Destination directory descriptor identity mismatch."}
        end
        give back {ok: yes, fd_path: pdf_fd_path, handle: pdf_handle, message: ""}
    end

    to close_quiet(cq_handle)
        if cq_handle is not nothing then
            try
                files.close(cq_handle)
            catch cq_close_error
            end
        end
        give back nothing
    end
    to store_open(so_uri)
        if not is_text(so_uri) then
            give back {ok: no, store: nothing, message: "Repository URI must be text."}
        end
        if trim(so_uri) is not so_uri and starts_with(lowercase(trim(so_uri)), "local:") then
            give back {ok: no, store: nothing, message: "Local repository URI must not have leading or trailing whitespace."}
        end
        set so_clean to trim(so_uri)
        if so_clean is "" then
            give back {ok: no, store: nothing, message: "Repository URI must not be empty."}
        end
        set so_lower to lowercase(so_clean)
        if starts_with(so_lower, "remote:") then
            set so_remote_base to text.slice(so_clean, 7, length(so_clean) - 7)
            if trim(so_remote_base) is "" then
                give back {ok: no, store: nothing, message: "Remote URI needs an endpoint or base URL."}
            end
            if valid_remote_base(so_remote_base) is no then
                give back {ok: no, store: nothing, message: "Remote URI has an invalid or unsafe base URL."}
            end
            give back {ok: yes, store: {kind: "remote", base: so_remote_base, mirror: nothing, root: "", list_dir: "", list_prefix: "", egress_policy: "dns-resolve-and-pin-public", egress_verified: no, pinned_addresses: []}, message: ""}
        end
        if starts_with(so_lower, "s3://") then
            set so_s3_rest to text.slice(so_clean, 5, length(so_clean) - 5)
            set so_s3_parts to split(so_s3_rest, "/")
            if length(so_s3_parts) < 1 or so_s3_parts[0] is "" or valid_s3_bucket(so_s3_parts[0]) is no then
                give back {ok: no, store: nothing, message: "S3 URI needs a safe bucket name."}
            end
            set so_s3_base to "https://" + so_s3_parts[0] + ".s3.amazonaws.com"
            if length(so_s3_parts) > 1 then
                set so_s3_key to join(skip(so_s3_parts, 1), "/")
                if so_s3_key is not "" then
                    if url_segments_safe(so_s3_key) is no then
                        give back {ok: no, store: nothing, message: "S3 URI contains an unsafe object prefix."}
                    end
                    set so_s3_base to so_s3_base + "/" + so_s3_key
                end
            end
            if valid_remote_base(so_s3_base) is no then
                give back {ok: no, store: nothing, message: "S3 URI maps to an invalid base URL."}
            end
            give back {ok: yes, store: {kind: "remote", base: so_s3_base, mirror: nothing, root: "", list_dir: "", list_prefix: "", egress_policy: "dns-resolve-and-pin-public", egress_verified: no, pinned_addresses: []}, message: ""}
        end
        if starts_with(so_lower, "s3+http://") then
            give back {ok: no, store: nothing, message: "S3-compatible URI must use s3+https://; cleartext endpoints are refused."}
        end
        if starts_with(so_lower, "s3+https://") then
            set so_s3s_rest to text.slice(so_clean, 11, length(so_clean) - 11)
            set so_s3s_base to "https://" + so_s3s_rest
            set so_s3s_parts to split(so_s3s_rest, "/")
            set so_s3s_bucket to ""
            if is_list(so_s3s_parts) and length(so_s3s_parts) >= 2 then
                set so_s3s_bucket to to_text(so_s3s_parts[1])
            end
            if trim(so_s3s_rest) is "" or length(so_s3s_parts) < 2 or so_s3s_bucket is "" or trim(so_s3s_bucket) is not so_s3s_bucket or so_s3s_bucket is "." or so_s3s_bucket is ".." or valid_remote_base(so_s3s_base) is no then
                give back {ok: no, store: nothing, message: "S3-compatible URI needs a safe endpoint host and bucket."}
            end
            give back {ok: yes, store: {kind: "remote", base: so_s3s_base, mirror: nothing, root: "", list_dir: "", list_prefix: "", egress_policy: "dns-resolve-and-pin-public", egress_verified: no, pinned_addresses: []}, message: ""}
        end
        if starts_with(so_lower, "http://") then
            give back {ok: no, store: nothing, message: "Remote URI must use https://; cleartext http:// is refused."}
        end
        if starts_with(so_lower, "https://") then
            if valid_remote_base(so_clean) is no then
                give back {ok: no, store: nothing, message: "Remote URI has an invalid or unsafe base URL."}
            end
            give back {ok: yes, store: {kind: "remote", base: so_clean, mirror: nothing, root: "", list_dir: "", list_prefix: "", egress_policy: "dns-resolve-and-pin-public", egress_verified: no, pinned_addresses: []}, message: ""}
        end
        if starts_with(so_lower, "local:") then
            set so_clean to text.slice(so_clean, 6, length(so_clean) - 6)
            if trim(so_clean) is "" or trim(so_clean) is not so_clean then
                give back {ok: no, store: nothing, message: "Local repository URI needs a path after local: with no leading or trailing whitespace."}
            end
        end
        if text_has_control_char(so_clean) is yes then
            give back {ok: no, store: nothing, message: "Local repository URI contains unsupported control characters."}
        end
        set so_clean_byte_len to 0
        try
            set so_clean_byte_len to length(bytes.from_text(so_clean))
        catch so_clean_error
            give back {ok: no, store: nothing, message: "Local repository URI is not valid text."}
        end
        if so_clean_byte_len > MAX_SNAPSHOT_PATH_BYTES then
            give back {ok: no, store: nothing, message: "Local repository URI path is too long."}
        end
        if is_directory(so_clean) then
            set so_dir_real to path_real_text(so_clean)
            if so_dir_real is "" then
                give back {ok: no, store: nothing, message: "Cannot resolve local repository directory " + so_clean + "."}
            end
            set so_pin to pin_directory_fd(so_clean, so_dir_real)
            if so_pin.ok is no then
                give back {ok: no, store: nothing, message: so_pin.message}
            end
            set so_pin_id to fd_pin_identity(so_pin.fd_path)
            if so_pin_id.ok is no then
                close_quiet(so_pin.handle)
                give back {ok: no, store: nothing, message: "Cannot read pinned directory descriptor identity."}
            end
            give back {ok: yes, store: {kind: "local", base: so_clean, mirror: nothing, root: so_clean, root_real: so_dir_real, root_fd: so_pin.fd_path, root_handle: so_pin.handle, root_pin_mnt: so_pin_id.mnt_id, root_pin_ino: so_pin_id.ino, list_dir: so_clean, list_prefix: ""}, message: ""}
        end
        set so_parent to "."
        try
            set so_parent_raw to path.parent(so_clean)
            if so_parent_raw is not nothing then
                set so_parent to to_text(so_parent_raw)
            end
        catch so_parent_error
            give back {ok: no, store: nothing, message: "Cannot derive local repository parent for " + so_clean + "."}
        end
        set so_filename to ""
        try
            set so_filename_raw to path.filename(so_clean)
            if so_filename_raw is not nothing then
                set so_filename to to_text(so_filename_raw)
            end
        catch so_filename_error
            give back {ok: no, store: nothing, message: "Cannot derive local repository name for " + so_clean + "."}
        end
        if so_filename is "" or text_has_control_char(so_filename) is yes then
            give back {ok: no, store: nothing, message: "Local repository path has an unsafe name."}
        end
        set so_parent_real to path_real_text(so_parent)
        set so_parent_fd to ""
        set so_parent_handle to nothing
        set so_parent_pin_mnt to ""
        set so_parent_pin_ino to ""
        if so_parent_real is not "" and is_directory(so_parent) then
            set so_parent_pin to pin_directory_fd(so_parent, so_parent_real)
            if so_parent_pin.ok is yes then
                set so_parent_pin_id to fd_pin_identity(so_parent_pin.fd_path)
                if so_parent_pin_id.ok is yes then
                    set so_parent_fd to so_parent_pin.fd_path
                    set so_parent_handle to so_parent_pin.handle
                    set so_parent_pin_mnt to so_parent_pin_id.mnt_id
                    set so_parent_pin_ino to so_parent_pin_id.ino
                else
                    close_quiet(so_parent_pin.handle)
                end
            end
        end
        give back {ok: yes, store: {kind: "local", base: so_clean, mirror: nothing, root: so_clean, root_real: so_parent_real, root_fd: so_parent_fd, root_handle: so_parent_handle, root_pin_mnt: so_parent_pin_mnt, root_pin_ino: so_parent_pin_ino, list_dir: so_parent, list_prefix: so_filename + "-"}, message: ""}
    end

    to store_close(sc_store)
        // Explicit lifecycle cleanup for directory descriptors pinned by
        // store_open (including mirrored stores). Strictly idempotent without
        // relying on caller-record mutation: each handle is closed only while
        // its pinned /proc/self/fd path still names the recorded directory
        // identity, so repeated close calls (including finally +
        // command_finish_store paths) never touch a recycled descriptor.
        if not is_record(sc_store) then
            give back {ok: no, closed: 0, already_closed: no, message: "Repository store is malformed."}
        end
        set sc_closed to 0
        set sc_current to sc_store
        set sc_steps to 0
        while is_record(sc_current) and sc_steps < 8
            set sc_handle to nothing
            set sc_fd_path to ""
            set sc_root_real to ""
            try
                set sc_handle to sc_current.root_handle
                set sc_fd_path to sc_current.root_fd
                set sc_root_real to sc_current.root_real
            catch sc_field_error
                set sc_handle to nothing
            end
            if sc_handle is not nothing then
                set sc_close_allowed to yes
                if is_text(sc_fd_path) and sc_fd_path is not "" then
                    set sc_fd_exists to no
                    try
                        set sc_fd_exists to files.exists(sc_fd_path)
                    catch sc_fd_error
                        set sc_fd_exists to no
                    end
                    if sc_fd_exists is no then
                        set sc_close_allowed to no
                    else if is_text(sc_root_real) and sc_root_real is not "" then
                        set sc_same to no
                        try
                            set sc_same to path_same_file_text(sc_fd_path, sc_root_real)
                        catch sc_same_error
                            set sc_same to no
                        end
                        if sc_same is no then
                            set sc_close_allowed to no
                        end
                    end
                end
                if sc_close_allowed is yes then
                    try
                        files.close(sc_handle)
                        set sc_closed to sc_closed + 1
                    catch sc_close_error
                    end
                end
            end
            set sc_steps to sc_steps + 1
            if is_record(sc_current.mirror) then
                set sc_current to sc_current.mirror
            else
                set sc_steps to 8
            end
        end
        if sc_closed is 0 then
            give back {ok: yes, closed: 0, already_closed: yes, message: ""}
        end
        give back {ok: yes, closed: sc_closed, already_closed: no, message: ""}
    end

    to local_parent_real(lpr_path)
        set lpr_parent to nothing
        try
            set lpr_parent to path.parent(lpr_path)
        catch lpr_parent_error
            set lpr_parent to nothing
        end
        if lpr_parent is nothing then
            set lpr_parent to "."
        end
        give back path_real_text(to_text(lpr_parent))
    end

    to store_root_path_identity_matches(srpim_store)
        // Re-open and re-verify a fresh pinned descriptor for the canonical
        // root path against the mnt_id/ino captured when the store was opened.
        // Used when the original pinned handle was closed (store_close /
        // remove_repo lifecycle), so a directory swap at the same pathname is
        // rejected instead of silently falling back to path checks.
        if not is_record(srpim_store) then
            give back no
        end
        set srpim_mnt to ""
        set srpim_ino to ""
        try
            set srpim_mnt to srpim_store.root_pin_mnt
            set srpim_ino to srpim_store.root_pin_ino
        catch srpim_field_error
            give back no
        end
        if not is_text(srpim_mnt) or srpim_mnt is "" or not is_text(srpim_ino) or srpim_ino is "" then
            give back no
        end
        set srpim_real to srpim_store.root_real
        if not is_text(srpim_real) or srpim_real is "" then
            give back no
        end
        set srpim_stat to safe_lstat(srpim_real)
        if is_record(srpim_stat) is no or srpim_stat.is_symlink is yes or srpim_stat.kind is not "directory" then
            give back no
        end
        if path_real_text(srpim_real) is not srpim_real then
            give back no
        end
        set srpim_pin to pin_directory_fd(srpim_real, srpim_real)
        if srpim_pin.ok is no then
            give back no
        end
        set srpim_id to fd_pin_identity(srpim_pin.fd_path)
        close_quiet(srpim_pin.handle)
        if srpim_id.ok is no then
            give back no
        end
        if srpim_id.mnt_id is not srpim_mnt or srpim_id.ino is not srpim_ino then
            give back no
        end
        give back yes
    end

    to store_root_pin_state(srps_store)
        // Classify the optional pinned-root descriptor path. A live descriptor
        // that resolves to another directory means the pinned root was replaced
        // (reject). When the descriptor was closed (store_close/remove_repo
        // lifecycle), re-open a fresh pinned descriptor and compare its
        // mnt_id/ino to the identity captured at open: an actual directory swap
        // returns "mismatch", while the same directory degrades to
        // path-revalidated checks ("unpinned").
        if not is_record(srps_store) then
            give back "mismatch"
        end
        if not is_text(srps_store.root_real) or srps_store.root_real is "" then
            give back "mismatch"
        end
        set srps_stored_mnt to ""
        set srps_stored_ino to ""
        try
            set srps_stored_mnt to srps_store.root_pin_mnt
            set srps_stored_ino to srps_store.root_pin_ino
        catch srps_field_error
            set srps_stored_mnt to ""
            set srps_stored_ino to ""
        end
        set srps_has_stored to no
        if is_text(srps_stored_mnt) and srps_stored_mnt is not "" and is_text(srps_stored_ino) and srps_stored_ino is not "" then
            set srps_has_stored to yes
        end
        if is_text(srps_store.root_fd) and srps_store.root_fd is not "" then
            set srps_fd_real to path_real_text(srps_store.root_fd)
            if srps_fd_real is not "" then
                set srps_id to fd_pin_identity(srps_store.root_fd)
                if srps_id.ok is yes then
                    set srps_descriptor_usable to yes
                    if srps_has_stored is yes then
                        if srps_id.mnt_id is not srps_stored_mnt or srps_id.ino is not srps_stored_ino then
                            set srps_descriptor_usable to no
                        end
                    end
                    if srps_descriptor_usable is yes then
                        if srps_fd_real is srps_store.root_real and path_same_file_text(srps_store.root_fd, srps_store.root_real) is yes then
                            give back "pinned"
                        end
                        give back "mismatch"
                    end
                end
            end
        end
        // Legacy/handcrafted store records created without store_open have no
        // captured root descriptor or identity metadata; keep the existing
        // path-revalidated behavior for them. Real stores carry either a
        // descriptor path or captured mnt_id/ino and must verify it.
        set srps_root_fd_present to no
        try
            if is_text(srps_store.root_fd) and srps_store.root_fd is not "" then
                set srps_root_fd_present to yes
            end
        catch srps_root_fd_field_error
            set srps_root_fd_present to no
        end
        if srps_has_stored is no and srps_root_fd_present is no then
            give back "unpinned"
        end
        if store_root_path_identity_matches(srps_store) is yes then
            give back "unpinned"
        end
        give back "mismatch"
    end

    to local_root_identity_ok(lrio_store)
        if not is_record(lrio_store) then
            give back no
        end
        if lrio_store.kind is not "local" then
            give back no
        end
        if not is_text(lrio_store.root_real) or lrio_store.root_real is "" then
            give back no
        end
        if store_root_pin_state(lrio_store) is "mismatch" then
            give back no
        end
        set lrio_real_stat to safe_lstat(lrio_store.root_real)
        if is_record(lrio_real_stat) is no or lrio_real_stat.is_symlink is yes or lrio_real_stat.kind is not "directory" then
            give back no
        end
        if path_real_text(lrio_store.root_real) is not lrio_store.root_real then
            give back no
        end
        if path_same_file_text(lrio_store.root_real, lrio_store.root_real) is no then
            give back no
        end
        give back yes
    end

    to local_path_check(lpc_store, lpc_path)
        if not is_text(lpc_path) or lpc_path is "" then
            give back {ok: no, message: "Repository path is malformed."}
        end
        if not is_record(lpc_store) then
            give back {ok: no, message: "Local repository store is malformed."}
        end
        if lpc_store.kind is not "local" then
            give back {ok: no, message: "Local repository store is malformed."}
        end
        if local_root_identity_ok(lpc_store) is no then
            give back {ok: no, message: "Local repository root is not pinned or unsafe."}
        end
        set lpc_parent to "."
        try
            set lpc_parent_raw to path.parent(lpc_path)
            if lpc_parent_raw is not nothing then
                set lpc_parent to to_text(lpc_parent_raw)
            end
        catch lpc_parent_error
            set lpc_parent to "."
        end
        set lpc_parent_stat to safe_lstat(lpc_parent)
        if lpc_parent_stat is nothing or not is_record(lpc_parent_stat) then
            give back {ok: no, message: "Refusing repository parent outside pinned local root: " + lpc_path + "."}
        end
        if lpc_parent_stat.is_symlink is yes or lpc_parent_stat.kind is "symlink" then
            give back {ok: no, message: "Refusing repository path with symlinked parent " + lpc_path + "."}
        end
        if lpc_parent_stat.kind is not "directory" then
            give back {ok: no, message: "Refusing repository path with non-directory parent " + lpc_path + "."}
        end
        set lpc_parent_real to path_real_text(lpc_parent)
        if lpc_parent_real is "" or path_is_under(lpc_store.root_real, lpc_parent_real) is no then
            give back {ok: no, message: "Refusing repository path outside pinned local root: " + lpc_path + "."}
        end
        if path_same_file_text(lpc_parent, lpc_parent_real) is no then
            give back {ok: no, message: "Refusing repository parent with unstable identity: " + lpc_path + "."}
        end
        set lpc_stat to safe_lstat(lpc_path)
        if lpc_stat is not nothing then
            if not is_record(lpc_stat) then
                give back {ok: no, message: "Refusing unsafe repository path " + lpc_path + "."}
            end
            if lpc_stat.is_symlink is yes or lpc_stat.kind is "symlink" then
                give back {ok: no, message: "Refusing repository symlink " + lpc_path + "."}
            end
            set lpc_real to path_real_text(lpc_path)
            if lpc_real is "" or path_is_under(lpc_store.root_real, lpc_real) is no then
                give back {ok: no, message: "Refusing repository path outside pinned local root: " + lpc_path + "."}
            end
        end
        give back {ok: yes, message: ""}
    end

    to local_root_listing_check(lrlc_store)
        if not is_record(lrlc_store) then
            give back {ok: no, message: "Local repository store is malformed."}
        end
        if lrlc_store.kind is not "local" then
            give back {ok: no, message: "Local repository store is malformed."}
        end
        if local_root_identity_ok(lrlc_store) is no then
            give back {ok: no, message: "Local repository root is not pinned or unsafe."}
        end
        if store_root_pin_state(lrlc_store) is "pinned" then
            if path_same_file_text(lrlc_store.root_fd, lrlc_store.list_dir) is no then
                give back {ok: no, message: "Local repository directory identity changed: " + lrlc_store.list_dir + "."}
            end
        end
        set lrlc_stat to safe_lstat(lrlc_store.list_dir)
        if lrlc_stat is nothing or not is_record(lrlc_stat) then
            give back {ok: no, message: "Cannot list local repository directory " + lrlc_store.list_dir + "."}
        end
        if lrlc_stat.is_symlink is yes or lrlc_stat.kind is "symlink" or lrlc_stat.kind is not "directory" then
            give back {ok: no, message: "Refusing unsafe local repository directory " + lrlc_store.list_dir + "."}
        end
        if path_real_text(lrlc_store.list_dir) is not lrlc_store.root_real then
            give back {ok: no, message: "Local repository directory identity changed: " + lrlc_store.list_dir + "."}
        end
        give back {ok: yes, message: ""}
    end

    to open_remote_store(ors_base, ors_mirror_uri)
        if not is_text(ors_base) then
            give back {ok: no, store: nothing, message: "Remote store base URL must be non-empty text."}
        end
        if trim(ors_base) is "" then
            give back {ok: no, store: nothing, message: "Remote store base URL must be non-empty text."}
        end
        if valid_remote_base(ors_base) is no then
            give back {ok: no, store: nothing, message: "Remote store base URL is invalid or unsafe."}
        end
        // DNS resolution-aware egress policy marker: lexical host validation
        // is not sufficient against DNS rebinding/private-address resolution,
        // so any future transport must resolve once, validate with
        // host_resolved_addresses_safe, pin, and connect only to public IPs.
        // Live remote I/O remains disabled in this module.
        set ors_store to {kind: "remote", base: ors_base, mirror: nothing, root: "", list_dir: "", list_prefix: "", egress_policy: "dns-resolve-and-pin-public", egress_verified: no, pinned_addresses: []}
        if ors_mirror_uri is not nothing and ors_mirror_uri is not "" then
            set ors_mirror to store_open(ors_mirror_uri)
            if ors_mirror.ok is no then
                give back {ok: no, store: nothing, message: ors_mirror.message}
            end
            set ors_store.mirror to ors_mirror.store
        end
        give back {ok: yes, store: ors_store, message: ""}
    end

    to store_key_path(skp_store, skp_key)
        if not is_record(skp_store) or is_safe_component(skp_key) is no then
            give back ""
        end
        if not is_text(skp_store.root) or not is_text(skp_store.list_prefix) then
            give back ""
        end
        if text_has_control_char(skp_store.root) is yes or text_has_control_char(skp_store.list_prefix) is yes then
            give back ""
        end
        if skp_store.root is "" then
            give back skp_key
        end
        if skp_store.list_prefix is "" then
            set skp_joined to path_join_text(skp_store.root, skp_key)
            if skp_joined is "" then
                give back ""
            end
            give back skp_joined
        end
        give back skp_store.root + "-" + skp_key
    end

    to remote_url(ru_base, ru_key)
        if valid_remote_base(ru_base) is no then
            give back ""
        end
        set ru_key_ok to is_safe_component(ru_key)
        if ru_key_ok is no and is_text(ru_key) and starts_with(ru_key, "delete/") then
            set ru_key_ok to is_safe_component(text.slice(ru_key, 7, length(ru_key) - 7))
        end
        if ru_key_ok is no then
            give back ""
        end
        if starts_with(ru_base, "/") or text.slice(ru_base, length(ru_base) - 1, 1) is "/" then
            give back ru_base + ru_key
        end
        give back ru_base + "/" + ru_key
    end

    to safe_local_read(slr_path, slr_max)
        if not is_text(slr_path) or slr_path is "" then
            give back {ok: no, found: no, text: "", oversized: no, message: "Repository path is unsafe."}
        end
        if valid_nonnegative_integer(slr_max, nothing) is no then
            give back {ok: no, found: no, text: "", oversized: no, message: "Repository read cap is malformed."}
        end
        set slr_stat to safe_lstat(slr_path)
        if slr_stat is nothing or not is_record(slr_stat) then
            give back {ok: yes, found: no, text: "", oversized: no, message: ""}
        end
        if slr_stat.is_symlink is yes or slr_stat.kind is "symlink" then
            give back {ok: no, found: no, text: "", oversized: no, message: "Refusing to read repository symlink " + slr_path + "."}
        end
        if slr_stat.kind is not "file" then
            give back {ok: no, found: no, text: "", oversized: no, message: "Refusing to read non-file repository object " + slr_path + "."}
        end
        if valid_nonnegative_integer(slr_stat.size, nothing) is no then
            give back {ok: no, found: no, text: "", oversized: no, message: "Cannot determine repository object size for " + slr_path + "."}
        end
        set slr_size to slr_stat.size
        if slr_size > slr_max then
            give back {ok: yes, found: yes, text: "", oversized: yes, message: "Repository object exceeds the maximum supported size."}
        end
        set slr_pre_real to path_real_text(slr_path)
        if slr_pre_real is "" then
            give back {ok: no, found: no, text: "", oversized: no, message: "Cannot resolve repository object " + slr_path + "."}
        end
        if path_same_file_text(slr_path, slr_pre_real) is no then
            give back {ok: no, found: no, text: "", oversized: no, message: "Repository object identity is unstable: " + slr_path + "."}
        end
        set slr_fds_before to []
        try
            set slr_fds_before to live_fd_names()
        catch slr_fd_before_error
            give back {ok: no, found: no, text: "", oversized: no, message: "Cannot pin repository object descriptor for " + slr_path + "."}
        end
        set slr_handle to nothing
        try
            set slr_handle to files.open_lines(slr_path)
        catch slr_open_error
            give back {ok: no, found: no, text: "", oversized: no, message: "Cannot read " + slr_path + "."}
        end
        if slr_handle is nothing then
            give back {ok: no, found: no, text: "", oversized: no, message: "Cannot read " + slr_path + "."}
        end
        set slr_fds to []
        try
            set slr_fds to live_fd_names()
        catch slr_fd_error
            try
                files.close(slr_handle)
            catch slr_close_error
            end
            give back {ok: no, found: no, text: "", oversized: no, message: "Cannot pin repository object descriptor for " + slr_path + "."}
        end
        set slr_fd_path to pinned_new_fd_path(slr_fds_before, slr_fds, slr_pre_real)
        if slr_fd_path is "" then
            try
                files.close(slr_handle)
            catch slr_close_error
            end
            give back {ok: no, found: no, text: "", oversized: no, message: "Cannot pin repository object descriptor for " + slr_path + "."}
        end
        if path_real_text(slr_fd_path) is not slr_pre_real or path_same_file_text(slr_fd_path, slr_pre_real) is no or path_real_text(slr_path) is not slr_pre_real then
            try
                files.close(slr_handle)
            catch slr_close_error
            end
            give back {ok: no, found: no, text: "", oversized: no, message: "Repository object changed during open: " + slr_path + "."}
        end
        set slr_pre_read_stat to safe_lstat(slr_path)
        if is_record(slr_pre_read_stat) is no or slr_pre_read_stat.is_symlink is yes or slr_pre_read_stat.kind is not "file" or valid_nonnegative_integer(slr_pre_read_stat.size, nothing) is no or slr_pre_read_stat.size is not slr_size then
            try
                files.close(slr_handle)
            catch slr_close_error
            end
            give back {ok: no, found: no, text: "", oversized: no, message: "Repository object changed before read: " + slr_path + "."}
        end
        if slr_size > slr_max then
            try
                files.close(slr_handle)
            catch slr_close_error
            end
            give back {ok: yes, found: yes, text: "", oversized: yes, message: "Repository object exceeds the maximum supported size."}
        end
        set slr_text to ""
        set slr_read_ok to yes
        set slr_read_reason to ""
        set slr_read_max to slr_max
        set slr_stream to nothing
        set slr_stream_ok to yes
        try
            set slr_stream to files.open_lines(slr_fd_path)
        catch slr_stream_error
            set slr_stream_ok to no
        end
        if slr_stream_ok is no or slr_stream is nothing then
            try
                files.close(slr_handle)
            catch slr_close_error
            end
            give back {ok: no, found: no, text: "", oversized: no, message: "Cannot read " + slr_path + "."}
        end
        set slr_capped to read_handle_text_capped_verified(slr_stream, slr_fd_path, slr_size, slr_read_max)
        try
            files.close(slr_stream)
        catch slr_stream_close_error
        end
        if slr_capped.ok is yes then
            set slr_text to slr_capped.text
        else if slr_capped.fallback is yes then
            set slr_exact to read_path_text_exact_capped(slr_fd_path, slr_size, slr_read_max)
            if slr_exact.ok is yes then
                set slr_text to slr_exact.text
            else
                set slr_read_reason to slr_exact.reason
                set slr_read_ok to no
            end
        else
            set slr_read_reason to slr_capped.reason
            set slr_read_ok to no
        end
        set slr_post_fd_real to path_real_text(slr_fd_path)
        set slr_post_fd_same to path_same_file_text(slr_fd_path, slr_pre_real)
        set slr_post_path_real to path_real_text(slr_path)
        set slr_post_path_same to path_same_file_text(slr_path, slr_pre_real)
        set slr_post_stat to safe_lstat(slr_path)
        try
            files.close(slr_handle)
        catch slr_close_error
        end
        if slr_read_ok is no then
            if slr_read_reason is "cap" then
                give back {ok: yes, found: yes, text: "", oversized: yes, message: "Repository object exceeds the maximum supported size."}
            end
            if slr_read_reason is "changed" then
                give back {ok: no, found: no, text: "", oversized: no, message: "Repository object changed size during read: " + slr_path + "."}
            end
            give back {ok: no, found: no, text: "", oversized: no, message: "Cannot read " + slr_path + "."}
        end
        if slr_post_fd_real is not slr_pre_real or slr_post_fd_same is no then
            give back {ok: no, found: no, text: "", oversized: no, message: "Pinned repository object descriptor changed during read: " + slr_path + "."}
        end
        if slr_post_path_real is not slr_pre_real or slr_post_path_same is no then
            give back {ok: no, found: no, text: "", oversized: no, message: "Repository object changed during read: " + slr_path + "."}
        end
        if is_record(slr_post_stat) is no then
            give back {ok: no, found: no, text: "", oversized: no, message: "Repository object became unsafe during read: " + slr_path + "."}
        end
        if slr_post_stat.is_symlink is yes or slr_post_stat.kind is not "file" then
            give back {ok: no, found: no, text: "", oversized: no, message: "Repository object became unsafe during read: " + slr_path + "."}
        end
        if valid_nonnegative_integer(slr_post_stat.size, nothing) is no or slr_post_stat.size is not slr_size then
            give back {ok: no, found: no, text: "", oversized: no, message: "Repository object size changed during read: " + slr_path + "."}
        end
        set slr_byte_len to text_byte_length_capped(slr_text, slr_max)
        if slr_byte_len < 0 then
            give back {ok: no, found: no, text: "", oversized: no, message: "Cannot decode repository object " + slr_path + "."}
        end
        if slr_byte_len is not slr_size then
            give back {ok: no, found: no, text: "", oversized: no, message: "Repository object payload size changed during read: " + slr_path + "."}
        end
        if slr_byte_len > slr_max then
            give back {ok: yes, found: yes, text: "", oversized: yes, message: "Repository object exceeds the maximum supported size."}
        end
        give back {ok: yes, found: yes, text: slr_text, oversized: no, message: ""}
    end

    to local_parent_identity(lpi_path, lpi_root_real)
        set lpi_bad to {ok: no, parent: "", real: "", message: "Repository path is malformed."}
        if not is_text(lpi_path) or lpi_path is "" then
            give back lpi_bad
        end
        set lpi_parent_raw to nothing
        try
            set lpi_parent_raw to path.parent(lpi_path)
        catch lpi_parent_error
            set lpi_parent_raw to nothing
        end
        if lpi_parent_raw is nothing then
            give back lpi_bad
        end
        set lpi_parent to to_text(lpi_parent_raw)
        if lpi_parent is "" then
            give back lpi_bad
        end
        set lpi_stat to safe_lstat(lpi_parent)
        if lpi_stat is nothing or not is_record(lpi_stat) then
            give back {ok: no, parent: lpi_parent, real: "", message: "Repository parent is missing or unsafe: " + lpi_path + "."}
        end
        if lpi_stat.is_symlink is yes or lpi_stat.kind is "symlink" then
            give back {ok: no, parent: lpi_parent, real: "", message: "Refusing repository path with symlinked parent " + lpi_path + "."}
        end
        if lpi_stat.kind is not "directory" then
            give back {ok: no, parent: lpi_parent, real: "", message: "Refusing repository path with non-directory parent " + lpi_path + "."}
        end
        set lpi_real to path_real_text(lpi_parent)
        if lpi_real is "" then
            give back {ok: no, parent: lpi_parent, real: "", message: "Cannot resolve repository parent " + lpi_path + "."}
        end
        if is_text(lpi_root_real) and lpi_root_real is not "" then
            if path_is_under(lpi_root_real, lpi_real) is no then
                give back {ok: no, parent: lpi_parent, real: lpi_real, message: "Refusing repository path outside pinned local root: " + lpi_path + "."}
            end
        end
        if path_same_file_text(lpi_parent, lpi_real) is no then
            give back {ok: no, parent: lpi_parent, real: lpi_real, message: "Repository parent identity is unstable: " + lpi_path + "."}
        end
        give back {ok: yes, parent: lpi_parent, real: lpi_real, message: ""}
    end

    to local_parent_identity_matches(lpim_path, lpim_root_real, lpim_expected_real)
        set lpim_check to local_parent_identity(lpim_path, lpim_root_real)
        if lpim_check.ok is no then
            give back lpim_check
        end
        if lpim_check.real is not lpim_expected_real then
            give back {ok: no, parent: lpim_check.parent, real: lpim_check.real, message: "Repository parent identity changed: " + lpim_path + "."}
        end
        give back lpim_check
    end


    to rollback_committed_pinned_output(rcp_pinned_path, rcp_expected_text)
        // Remove a committed file through the still-pinned directory descriptor
        // when a post-rename identity/content check fails. Only delete when the
        // object still matches the staged payload so rollback cannot remove an
        // unrelated replacement.
        if not is_text(rcp_pinned_path) or rcp_pinned_path is "" or not is_text(rcp_expected_text) then
            give back {ok: no, message: "rollback path is malformed."}
        end
        set rcp_stat to safe_lstat(rcp_pinned_path)
        if rcp_stat is nothing then
            give back {ok: yes, message: ""}
        end
        if is_record(rcp_stat) is no or rcp_stat.is_symlink is yes or rcp_stat.kind is not "file" then
            give back {ok: no, message: "committed object became unsafe before rollback."}
        end
        set rcp_read to safe_local_read(rcp_pinned_path, length(bytes.from_text(rcp_expected_text)) + 1)
        if rcp_read.ok is no or rcp_read.found is no or rcp_read.oversized is yes or rcp_read.text is not rcp_expected_text then
            give back {ok: no, message: "committed object changed before rollback."}
        end
        try
            files.delete(rcp_pinned_path)
        catch rcp_delete_error
            give back {ok: no, message: "cannot delete committed object during rollback."}
        end
        if safe_lstat(rcp_pinned_path) is not nothing then
            give back {ok: no, message: "committed object reappeared during rollback."}
        end
        give back {ok: yes, message: ""}
    end

    to committed_read_matches(crm_read, crm_text)
        // Shared post-commit verification: bounded reader truncation/oversized
        // flags must never be accepted even when the truncated text equals the
        // staged payload prefix.
        if not is_record(crm_read) or not is_text(crm_text) then
            give back no
        end
        if crm_read.ok is not yes or crm_read.found is not yes or crm_read.oversized is not no then
            give back no
        end
        if not is_text(crm_read.text) then
            give back no
        end
        give back crm_read.text is crm_text
    end

    to pinned_parent_matches(pin_path, expected_real)
        if not is_text(pin_path) or pin_path is "" or not is_text(expected_real) or expected_real is "" then
            give back no
        end
        if path_real_text(pin_path) is not expected_real then
            give back no
        end
        if path_same_file_text(pin_path, expected_real) is no then
            give back no
        end
        give back yes
    end

    to safe_local_write_staged_in(slw_store, slw_path, slw_text)
        if is_symlink_path(slw_path) is yes then
            give back {ok: no, message: "Refusing to write repository symlink " + slw_path + "."}
        end
        set slw_root_real to ""
        if is_record(slw_store) then
            set slw_store_check to local_path_check(slw_store, slw_path)
            if slw_store_check.ok is no then
                give back {ok: no, message: slw_store_check.message}
            end
            set slw_root_real to slw_store.root_real
        end
        set slw_parent to local_parent_identity(slw_path, slw_root_real)
        if slw_parent.ok is no then
            give back {ok: no, message: slw_parent.message}
        end
        set slw_child_raw to nothing
        try
            set slw_child_raw to path.filename(slw_path)
        catch slw_child_error
            set slw_child_raw to nothing
        end
        if slw_child_raw is nothing or to_text(slw_child_raw) is "" then
            give back {ok: no, message: "Repository destination filename is malformed: " + slw_path + "."}
        end
        set slw_child to to_text(slw_child_raw)
        set slw_parent_real to slw_parent.real
        set slw_pin to pin_directory_fd(slw_parent.parent, slw_parent_real)
        if slw_pin.ok is no then
            give back {ok: no, message: slw_pin.message}
        end
        set slw_pin_fd to slw_pin.fd_path
        set slw_pin_handle to slw_pin.handle
        set slw_pinned_path to slw_pin_fd + "/" + slw_child
        set slw_rand to random_hex(8)
        if slw_rand is "" then
            try
                files.close(slw_pin_handle)
            catch slw_close_error
            end
            give back {ok: no, message: "Cannot atomically stage write " + slw_path + " (OS CSPRNG unavailable)."}
        end
        set slw_tmp to slw_pin_fd + "/" + slw_child + ".pending-" + slw_rand
        if is_symlink_path(slw_pinned_path) is yes then
            try
                files.close(slw_pin_handle)
            catch slw_close_error
            end
            give back {ok: no, message: "Refusing to write repository symlink " + slw_path + "."}
        end
        set slw_created to no
        try
            set slw_created to files.create_exclusive(slw_tmp, slw_text)
        catch slw_create_error
            set slw_created to no
        end
        if slw_created is not yes then
            try
                files.close(slw_pin_handle)
            catch slw_close_error
            end
            give back {ok: no, message: "Cannot atomically stage write " + slw_path + " (staging object already exists)."}
        end
        set slw_ok to no
        set slw_stage to "verify staged"
        set slw_tmp_stat to safe_lstat(slw_tmp)
        set slw_tmp_unsafe to no
        if is_record(slw_tmp_stat) is no then
            set slw_tmp_unsafe to yes
        else if slw_tmp_stat.is_symlink is yes or slw_tmp_stat.kind is not "file" then
            set slw_tmp_unsafe to yes
        end
        if slw_tmp_unsafe is yes then
            set slw_stage to "reject unsafe staged object"
        else
            set slw_tmp_text to nothing
            try
                set slw_tmp_read to safe_local_read(slw_tmp, length(bytes.from_text(slw_text)) + 1)
                if slw_tmp_read.ok is yes and slw_tmp_read.found is yes and slw_tmp_read.oversized is no then
                    set slw_tmp_text to slw_tmp_read.text
                end
            catch slw_read_error
                set slw_tmp_text to nothing
            end
            if slw_tmp_text is not slw_text then
                set slw_stage to "verify staged contents"
            else if is_symlink_path(slw_path) is yes or is_symlink_path(slw_pinned_path) is yes then
                set slw_stage to "reject destination symlink"
            else
                set slw_pre_parent to local_parent_identity_matches(slw_path, slw_root_real, slw_parent_real)
                if slw_pre_parent.ok is no or pinned_parent_matches(slw_pin_fd, slw_parent_real) is no then
                    set slw_stage to "reject changed parent"
                else
                    set slw_stage to "rename"
                    set slw_renamed to no
                    try
                        files.rename(slw_tmp, slw_pinned_path)
                        set slw_renamed to yes
                    catch slw_rename_error
                        set slw_renamed to no
                    end
                    if slw_renamed is yes then
                        set slw_stage to "verify committed object"
                        set slw_post_rename_parent to local_parent_identity_matches(slw_path, slw_root_real, slw_parent_real)
                        if slw_post_rename_parent.ok is no or pinned_parent_matches(slw_pin_fd, slw_parent_real) is no or is_symlink_path(slw_path) is yes or is_symlink_path(slw_pinned_path) is yes then
                            set slw_stage to "verify committed parent"
                            set slw_rollback to rollback_committed_pinned_output(slw_pinned_path, slw_text)
                            if slw_rollback.ok is no then
                                set slw_stage to "verify committed parent (rollback failed: " + slw_rollback.message + ")"
                            end
                        else
                            set slw_committed to safe_local_read(slw_pinned_path, length(bytes.from_text(slw_text)) + 1)
                            if committed_read_matches(slw_committed, slw_text) then
                                set slw_ok to yes
                            else
                                set slw_stage to "verify committed contents"
                                set slw_rollback to rollback_committed_pinned_output(slw_pinned_path, slw_text)
                                if slw_rollback.ok is no then
                                    set slw_stage to "verify committed contents (rollback failed: " + slw_rollback.message + ")"
                                end
                            end
                        end
                    end
                end
            end
        end
        if slw_ok is not yes then
            set slw_tmp_stat to safe_lstat(slw_tmp)
            if is_record(slw_tmp_stat) then
                try
                    files.delete(slw_tmp)
                catch slw_cleanup_error
                end
            end
        end
        try
            files.close(slw_pin_handle)
        catch slw_close_error
        end
        if slw_ok is yes then
            give back {ok: yes, message: ""}
        end
        give back {ok: no, message: "Cannot atomically " + slw_stage + " " + slw_path + "."}
    end

    to safe_local_write_staged(slw_path, slw_text)
        give back safe_local_write_staged_in(nothing, slw_path, slw_text)
    end

    to store_get_cap_for_key(gck_key)
        if gck_key is CONFIG_KEY then
            give back MAX_CONFIG_BYTES
        end
        if gck_key is INDEX_KEY or gck_key is INDEX_PENDING_KEY then
            give back MAX_INDEX_BYTES
        end
        if gck_key is SNAPSHOTS_KEY or gck_key is SNAPSHOTS_PENDING_KEY then
            give back MAX_SNAPSHOTS_BYTES
        end
        if gck_key is LOCK_KEY then
            give back MAX_LOCK_BYTES
        end
        if starts_with(gck_key, "snapshot-") then
            give back MAX_SNAPSHOT_TOKEN_CHARS
        end
        if starts_with(gck_key, "chunk-") then
            give back MAX_CHUNK_TOKEN_CHARS
        end
        if starts_with(gck_key, PACK_PREFIX) then
            give back MAX_PACK_BYTES
        end
        if starts_with(gck_key, UPLOAD_META_PREFIX) then
            give back MAX_UPLOAD_META_BYTES
        end
        if starts_with(gck_key, UPLOAD_PART_PREFIX) then
            give back MAX_UPLOAD_PART_SIZE + 1048576
        end
        give back MAX_SOURCE_TOTAL_BYTES
    end

    to remote_get_capped_raw(rgcr_store, rgcr_key, rgcr_max)
        if not is_record(rgcr_store) then
            give back {ok: no, found: no, text: "", oversized: no, message: "Remote repository key is unsafe."}
        end
        if rgcr_store.kind is not "remote" or is_safe_component(rgcr_key) is no then
            give back {ok: no, found: no, text: "", oversized: no, message: "Remote repository key is unsafe."}
        end
        if valid_nonnegative_integer(rgcr_max, nothing) is no then
            give back {ok: no, found: no, text: "", oversized: no, message: "Remote read cap is malformed."}
        end
        set rgcr_url to remote_url(rgcr_store.base, rgcr_key)
        if rgcr_url is "" then
            give back {ok: no, found: no, text: "", oversized: no, message: "Remote repository key is unsafe."}
        end
        // Redblue network.get buffers the complete body before returning and
        // exposes no streaming/range cap, so a remote response cannot be
        // bounded before allocation. The cap is validated here at the
        // transport boundary, but live reads must fail closed before any
        // network call or body materialization. Local mirrors remain bounded
        // reads. Logged as RESTIC-007 in the core ledger.
        give back {ok: no, found: no, text: "", oversized: no, message: "Live remote reads are disabled because the network API cannot stream-cap responses; use a local mirror."}
    end

    to remote_get_raw(rgr_store, rgr_key)
        if not is_record(rgr_store) then
            give back {ok: no, found: no, text: "", oversized: no, message: "Remote repository key is unsafe."}
        end
        if rgr_store.kind is not "remote" or is_safe_component(rgr_key) is no then
            give back {ok: no, found: no, text: "", oversized: no, message: "Remote repository key is unsafe."}
        end
        give back remote_get_capped_raw(rgr_store, rgr_key, store_get_cap_for_key(rgr_key))
    end

    to remote_put_raw(rpr_store, rpr_key, rpr_text)
        if not is_record(rpr_store) then
            give back {ok: no, message: "Remote repository key is unsafe."}
        end
        if rpr_store.kind is not "remote" or is_safe_component(rpr_key) is no then
            give back {ok: no, message: "Remote repository key is unsafe."}
        end
        set rpr_url to remote_url(rpr_store.base, rpr_key)
        if rpr_url is "" then
            give back {ok: no, message: "Remote repository key is unsafe."}
        end
        // The network API has no conditional create/CAS or status/header
        // primitive, so a blind POST could overwrite another writer's object.
        // Fail closed and keep the local mirror as a degraded result.
        give back {ok: no, message: "Remote writes require a server-side conditional/CAS primitive unavailable in the network API."}
    end

    to remote_delete_raw(rdr_store, rdr_key)
        if not is_record(rdr_store) then
            give back {ok: no, removed: no, message: "Remote repository key is unsafe."}
        end
        if rdr_store.kind is not "remote" or is_safe_component(rdr_key) is no then
            give back {ok: no, removed: no, message: "Remote repository key is unsafe."}
        end
        set rdr_url to remote_url(rdr_store.base, "delete/" + rdr_key)
        if rdr_url is "" then
            give back {ok: no, removed: no, message: "Remote repository key is unsafe."}
        end
        give back {ok: no, removed: no, message: "Remote deletes require a conditional primitive unavailable in the network API."}
    end

    to store_get_local(sgl_store, sgl_key)
        set sgl_path to store_key_path(sgl_store, sgl_key)
        if sgl_path is "" then
            give back {ok: no, found: no, text: "", message: "Repository key is not a safe local object name."}
        end
        set sgl_check to local_path_check(sgl_store, sgl_path)
        if sgl_check.ok is no then
            give back {ok: no, found: no, text: "", message: sgl_check.message}
        end
        give back safe_local_read(sgl_path, store_get_cap_for_key(sgl_key))
    end

    to store_put_local(spl_store, spl_key, spl_text)
        set spl_path to store_key_path(spl_store, spl_key)
        if spl_path is "" then
            give back {ok: no, message: "Repository key is not a safe local object name."}
        end
        set spl_check to local_path_check(spl_store, spl_path)
        if spl_check.ok is no then
            give back {ok: no, message: spl_check.message}
        end
        give back safe_local_write_staged_in(spl_store, spl_path, spl_text)
    end

    to store_delete_local(sdl_store, sdl_key)
        set sdl_path to store_key_path(sdl_store, sdl_key)
        if sdl_path is "" then
            give back {ok: no, removed: no, message: "Repository key is not a safe local object name."}
        end
        set sdl_check to local_path_check(sdl_store, sdl_path)
        if sdl_check.ok is no then
            give back {ok: no, removed: no, message: sdl_check.message}
        end
        if is_symlink_path(sdl_path) is yes then
            give back {ok: no, removed: no, message: "Refusing to delete repository symlink " + sdl_path + "."}
        end
        set sdl_stat to safe_lstat(sdl_path)
        if sdl_stat is nothing then
            give back {ok: yes, removed: no, message: ""}
        end
        if is_record(sdl_stat) is no then
            give back {ok: no, removed: no, message: "Refusing to delete unsafe repository object " + sdl_path + "."}
        end
        if sdl_stat.is_symlink is yes or sdl_stat.kind is not "file" then
            give back {ok: no, removed: no, message: "Refusing to delete unsafe repository object " + sdl_path + "."}
        end
        set sdl_parent to local_parent_identity(sdl_path, sdl_store.root_real)
        if sdl_parent.ok is no then
            give back {ok: no, removed: no, message: sdl_parent.message}
        end
        set sdl_child_raw to nothing
        try
            set sdl_child_raw to path.filename(sdl_path)
        catch sdl_child_error
            set sdl_child_raw to nothing
        end
        if sdl_child_raw is nothing or to_text(sdl_child_raw) is "" then
            give back {ok: no, removed: no, message: "Repository delete filename is malformed: " + sdl_path + "."}
        end
        set sdl_child to to_text(sdl_child_raw)
        set sdl_pin to pin_directory_fd(sdl_parent.parent, sdl_parent.real)
        if sdl_pin.ok is no then
            give back {ok: no, removed: no, message: sdl_pin.message}
        end
        set sdl_pin_handle to sdl_pin.handle
        set sdl_pinned_path to sdl_pin.fd_path + "/" + sdl_child
        set sdl_pre_parent to local_parent_identity_matches(sdl_path, sdl_store.root_real, sdl_parent.real)
        if sdl_pre_parent.ok is no then
            close_quiet(sdl_pin_handle)
            give back {ok: no, removed: no, message: sdl_pre_parent.message}
        end
        set sdl_pre_stat to safe_lstat(sdl_pinned_path)
        if is_record(sdl_pre_stat) is no or sdl_pre_stat.is_symlink is yes or sdl_pre_stat.kind is not "file" then
            close_quiet(sdl_pin_handle)
            give back {ok: no, removed: no, message: "Repository object changed before delete " + sdl_path + "."}
        end
        set sdl_pre_real to path_real_text(sdl_pinned_path)
        if sdl_pre_real is "" or path_same_file_text(sdl_pinned_path, sdl_pre_real) is no or path_real_text(sdl_path) is not sdl_pre_real or path_same_file_text(sdl_path, sdl_pre_real) is no then
            close_quiet(sdl_pin_handle)
            give back {ok: no, removed: no, message: "Repository object identity changed before delete " + sdl_path + "."}
        end
        set sdl_pre_parent2 to local_parent_identity_matches(sdl_path, sdl_store.root_real, sdl_parent.real)
        if sdl_pre_parent2.ok is no then
            close_quiet(sdl_pin_handle)
            give back {ok: no, removed: no, message: sdl_pre_parent2.message}
        end
        try
            files.delete(sdl_pinned_path)
        catch sdl_delete_error
            close_quiet(sdl_pin_handle)
            give back {ok: no, removed: no, message: "Cannot delete " + sdl_path + "."}
        end
        set sdl_post_parent to local_parent_identity_matches(sdl_path, sdl_store.root_real, sdl_parent.real)
        set sdl_post_stat to safe_lstat(sdl_pinned_path)
        set sdl_post_fd_real to path_real_text(sdl_pin.fd_path)
        close_quiet(sdl_pin_handle)
        if sdl_post_parent.ok is no then
            give back {ok: no, removed: no, message: "Repository parent changed during delete " + sdl_path + "."}
        end
        if sdl_post_fd_real is not sdl_parent.real then
            give back {ok: no, removed: no, message: "Repository pinned parent changed during delete " + sdl_path + "."}
        end
        if sdl_post_stat is not nothing then
            give back {ok: no, removed: no, message: "Repository object reappeared during delete " + sdl_path + "."}
        end
        give back {ok: yes, removed: yes, message: ""}
    end

    to store_put_exclusive_local(sel_store, sel_key, sel_text)
        set sel_path to store_key_path(sel_store, sel_key)
        if sel_path is "" then
            give back {ok: no, message: "Repository key is not a safe local object name."}
        end
        set sel_check to local_path_check(sel_store, sel_path)
        if sel_check.ok is no then
            give back {ok: no, message: sel_check.message}
        end
        if is_symlink_path(sel_path) is yes then
            give back {ok: no, message: "Refusing to create lock through a symlink " + sel_path + "."}
        end
        set sel_parent to local_parent_identity(sel_path, sel_store.root_real)
        if sel_parent.ok is no then
            give back {ok: no, message: sel_parent.message}
        end
        set sel_child_raw to nothing
        try
            set sel_child_raw to path.filename(sel_path)
        catch sel_child_error
            set sel_child_raw to nothing
        end
        if sel_child_raw is nothing or to_text(sel_child_raw) is "" then
            give back {ok: no, message: "Repository create filename is malformed: " + sel_path + "."}
        end
        set sel_child to to_text(sel_child_raw)
        set sel_pin to pin_directory_fd(sel_parent.parent, sel_parent.real)
        if sel_pin.ok is no then
            give back {ok: no, message: sel_pin.message}
        end
        set sel_pin_handle to sel_pin.handle
        set sel_pinned_path to sel_pin.fd_path + "/" + sel_child
        set sel_pre_parent to local_parent_identity_matches(sel_path, sel_store.root_real, sel_parent.real)
        if sel_pre_parent.ok is no then
            close_quiet(sel_pin_handle)
            give back {ok: no, message: sel_pre_parent.message}
        end
        if is_symlink_path(sel_pinned_path) is yes then
            close_quiet(sel_pin_handle)
            give back {ok: no, message: "Refusing to create lock through a symlink " + sel_path + "."}
        end
        set sel_created to no
        try
            set sel_created to files.create_exclusive(sel_pinned_path, sel_text)
        catch sel_create_error
            close_quiet(sel_pin_handle)
            give back {ok: no, message: "Cannot exclusively create " + sel_path + "."}
        end
        if sel_created is not yes then
            close_quiet(sel_pin_handle)
            give back {ok: no, message: "Repository key already exists: " + sel_key + "."}
        end
        set sel_post_parent to local_parent_identity_matches(sel_path, sel_store.root_real, sel_parent.real)
        if sel_post_parent.ok is no then
            try
                files.delete(sel_pinned_path)
            catch sel_cleanup_error
            end
            close_quiet(sel_pin_handle)
            give back {ok: no, message: sel_post_parent.message}
        end
        set sel_readback to safe_local_read(sel_pinned_path, length(bytes.from_text(sel_text)) + 1)
        if committed_read_matches(sel_readback, sel_text) is no then
            set sel_cleanup_ok to yes
            try
                files.delete(sel_pinned_path)
            catch sel_cleanup_error
                set sel_cleanup_ok to no
            end
            close_quiet(sel_pin_handle)
            if sel_cleanup_ok is no then
                give back {ok: no, message: "Cannot verify " + sel_path + " and rollback cleanup failed."}
            end
            give back {ok: no, message: "Cannot verify exclusively written " + sel_path + "."}
        end
        set sel_post_parent2 to local_parent_identity_matches(sel_path, sel_store.root_real, sel_parent.real)
        if sel_post_parent2.ok is no then
            try
                files.delete(sel_pinned_path)
            catch sel_cleanup_error
            end
            close_quiet(sel_pin_handle)
            give back {ok: no, message: sel_post_parent2.message}
        end
        close_quiet(sel_pin_handle)
        give back {ok: yes, message: ""}
    end

    to store_put_atomic_local(sal_store, sal_key, sal_text)
        set sal_path to store_key_path(sal_store, sal_key)
        if sal_path is "" then
            give back {ok: no, message: "Repository key is not a safe local object name."}
        end
        set sal_check to local_path_check(sal_store, sal_path)
        if sal_check.ok is no then
            give back {ok: no, message: sal_check.message}
        end
        if is_symlink_path(sal_path) is yes then
            give back {ok: no, message: "Refusing atomic write through a repository symlink for " + sal_key + "."}
        end
        give back safe_local_write_staged_in(sal_store, sal_path, sal_text)
    end

    to store_local_backend(slb_store, slb_no_mirror_message)
        set slb_remotes to []
        set slb_current to slb_store
        while is_record(slb_current)
            if slb_current.kind is "remote" then
                if slb_current.mirror is nothing then
                    give back {ok: no, target: nothing, remotes: [], message: slb_no_mirror_message}
                end
                append("slb_remotes", slb_current)
                set slb_current to slb_current.mirror
            else
                give back {ok: yes, target: slb_current, remotes: slb_remotes, message: ""}
            end
        end
        give back {ok: no, target: nothing, remotes: slb_remotes, message: slb_no_mirror_message}
    end

    to store_get(sg_store, sg_key)
        if not is_record(sg_store) or is_safe_component(sg_key) is no then
            give back {ok: no, found: no, text: "", message: "Repository key is not a safe object name."}
        end
        set sg_current to sg_store
        set sg_primary_msg to ""
        while is_record(sg_current)
            if sg_current.kind is not "remote" then
                set sg_local_result to store_get_local(sg_current, sg_key)
                if sg_primary_msg is not "" and sg_local_result.ok is yes and sg_local_result.found is yes then
                    give back {ok: yes, found: yes, text: sg_local_result.text, message: "Remote read failed; using local mirror. " + sg_primary_msg}
                end
                give back sg_local_result
            end
            set sg_primary to remote_get_capped_raw(sg_current, sg_key, store_get_cap_for_key(sg_key))
            if sg_primary.ok is yes then
                give back sg_primary
            end
            set sg_primary_msg to sg_primary.message
            if sg_current.mirror is nothing then
                give back sg_primary
            end
            set sg_current to sg_current.mirror
        end
        give back {ok: no, found: no, text: "", message: "Repository store is malformed."}
    end

    to store_get_capped(sgc_store, sgc_key, sgc_max)
        if not is_record(sgc_store) or is_safe_component(sgc_key) is no then
            give back {ok: no, found: no, text: "", message: "Repository key is not a safe object name."}
        end
        if valid_nonnegative_integer(sgc_max, nothing) is no then
            give back {ok: no, found: no, text: "", message: "Repository read cap is malformed."}
        end
        set sgc_current to sgc_store
        set sgc_primary_msg to ""
        while is_record(sgc_current)
            if sgc_current.kind is not "remote" then
                set sgc_path to store_key_path(sgc_current, sgc_key)
                if sgc_path is "" then
                    give back {ok: no, found: no, text: "", message: "Repository key is not a safe local object name."}
                end
                set sgc_check to local_path_check(sgc_current, sgc_path)
                if sgc_check.ok is no then
                    give back {ok: no, found: no, text: "", message: sgc_check.message}
                end
                set sgc_read to safe_local_read(sgc_path, sgc_max)
                if sgc_primary_msg is not "" and sgc_read.ok is yes and sgc_read.found is yes then
                    set sgc_read.message to "Remote read failed; using local mirror. " + sgc_primary_msg
                end
                give back sgc_read
            end
            set sgc_primary to remote_get_capped_raw(sgc_current, sgc_key, sgc_max)
            if sgc_primary.ok is yes then
                if sgc_primary.oversized is yes then
                    give back {ok: yes, found: yes, text: "", oversized: yes, message: "Repository object exceeds the maximum supported size."}
                end
                set sgc_primary_len to safe_text_byte_length_capped(sgc_primary.text, sgc_max)
                if sgc_primary_len < 0 then
                    give back {ok: no, found: yes, text: "", oversized: no, message: "Repository object is not valid UTF-8."}
                end
                if sgc_primary_len > sgc_max then
                    give back {ok: yes, found: yes, text: "", oversized: yes, message: "Repository object exceeds the maximum supported size."}
                end
                give back sgc_primary
            end
            set sgc_primary_msg to sgc_primary.message
            if sgc_current.mirror is nothing then
                give back sgc_primary
            end
            set sgc_current to sgc_current.mirror
        end
        give back {ok: no, found: no, text: "", message: "Repository store is malformed."}
    end

    to store_put(sp_store, sp_key, sp_text)
        if not is_record(sp_store) or is_safe_component(sp_key) is no then
            give back {ok: no, message: "Repository key is not a safe object name."}
        end
        if not is_text(sp_text) then
            give back {ok: no, message: "Repository object content must be text."}
        end
        if sp_store.kind is "remote" then
            set sp_backend to store_local_backend(sp_store, "Remote store mutations require an atomic conditional backend; refusing write for " + sp_key + ".")
            if sp_backend.ok is no then
                give back {ok: no, message: sp_backend.message}
            end
            set sp_mirror to store_put_local(sp_backend.target, sp_key, sp_text)
            if sp_mirror.ok is no then
                give back {ok: no, message: sp_mirror.message}
            end
            set sp_remote_failed to no
            set sp_remote_msg to ""
            for each sp_remote_level in sp_backend.remotes
                set sp_remote to remote_put_raw(sp_remote_level, sp_key, sp_text)
                if sp_remote.ok is no then
                    set sp_remote_failed to yes
                    set sp_remote_msg to sp_remote.message
                end
            end
            if sp_remote_failed is yes then
                give back {ok: no, partial: yes, local_ok: yes, remote_ok: no, degraded: yes, message: "Remote write failed; local mirror updated. " + sp_remote_msg}
            end
            give back {ok: yes, message: ""}
        end
        give back store_put_local(sp_store, sp_key, sp_text)
    end

    to store_delete(sd_store, sd_key)
        if not is_record(sd_store) or is_safe_component(sd_key) is no then
            give back {ok: no, removed: no, message: "Repository key is not a safe object name."}
        end
        if sd_store.kind is "remote" then
            set sd_backend to store_local_backend(sd_store, "Remote store mutations require an atomic conditional backend; refusing delete for " + sd_key + ".")
            if sd_backend.ok is no then
                give back {ok: no, removed: no, message: sd_backend.message}
            end
            set sd_mirror to store_delete_local(sd_backend.target, sd_key)
            if sd_mirror.ok is no then
                give back {ok: no, removed: no, message: sd_mirror.message}
            end
            set sd_remote_failed to no
            set sd_remote_msg to ""
            for each sd_remote_level in sd_backend.remotes
                set sd_remote to remote_delete_raw(sd_remote_level, sd_key)
                if sd_remote.ok is no then
                    set sd_remote_failed to yes
                    set sd_remote_msg to sd_remote.message
                end
            end
            if sd_remote_failed is yes then
                give back {ok: no, partial: yes, local_ok: yes, removed: sd_mirror.removed, remote_ok: no, degraded: yes, message: "Remote delete failed; local mirror updated. " + sd_remote_msg}
            end
            give back sd_mirror
        end
        give back store_delete_local(sd_store, sd_key)
    end

    to store_put_exclusive(pe_store, pe_key, pe_text)
        if not is_record(pe_store) or is_safe_component(pe_key) is no then
            give back {ok: no, message: "Repository key is not a safe object name."}
        end
        if not is_text(pe_text) then
            give back {ok: no, message: "Repository object content must be text."}
        end
        if pe_store.kind is "remote" then
            // A local mirror can provide an atomic conditional create.  A
            // bare remote endpoint has no conditional-create/CAS primitive, so
            // fail closed rather than racing non-atomic read/check/write.
            set pe_backend to store_local_backend(pe_store, "Remote store does not support atomic conditional create; refusing exclusive write for " + pe_key + ".")
            if pe_backend.ok is no then
                give back {ok: no, message: pe_backend.message}
            end
            set pe_mirror to store_put_exclusive_local(pe_backend.target, pe_key, pe_text)
            if pe_mirror.ok is no then
                give back pe_mirror
            end
            set pe_remote_failed to no
            set pe_remote_msg to ""
            for each pe_remote_level in pe_backend.remotes
                set pe_remote_write to remote_put_raw(pe_remote_level, pe_key, pe_text)
                if pe_remote_write.ok is no then
                    set pe_remote_failed to yes
                    set pe_remote_msg to pe_remote_write.message
                end
            end
            if pe_remote_failed is yes then
                give back {ok: no, partial: yes, local_ok: yes, remote_ok: no, degraded: yes, message: "Local mirror claimed key; remote write failed. " + pe_remote_msg}
            end
            give back {ok: yes, message: ""}
        end
        give back store_put_exclusive_local(pe_store, pe_key, pe_text)
    end

    to store_put_atomic(spa_store, spa_key, spa_text)
        if not is_record(spa_store) or is_safe_component(spa_key) is no then
            give back {ok: no, message: "Repository key is not a safe object name."}
        end
        if not is_text(spa_text) then
            give back {ok: no, message: "Repository object content must be text."}
        end
        if spa_store.kind is "remote" then
            set spa_backend to store_local_backend(spa_store, "Remote store does not support atomic conditional writes; refusing atomic write for " + spa_key + ".")
            if spa_backend.ok is no then
                give back {ok: no, message: spa_backend.message}
            end
            set spa_mirror to store_put_atomic_local(spa_backend.target, spa_key, spa_text)
            if spa_mirror.ok is no then
                give back spa_mirror
            end
            set spa_remote_failed to no
            set spa_remote_msg to ""
            for each spa_remote_level in spa_backend.remotes
                set spa_remote_write to remote_put_raw(spa_remote_level, spa_key, spa_text)
                if spa_remote_write.ok is no then
                    set spa_remote_failed to yes
                    set spa_remote_msg to spa_remote_write.message
                end
            end
            if spa_remote_failed is yes then
                give back {ok: no, partial: yes, local_ok: yes, remote_ok: no, degraded: yes, message: "Remote atomic write failed; local mirror updated. " + spa_remote_msg}
            end
            give back {ok: yes, message: ""}
        end
        give back store_put_atomic_local(spa_store, spa_key, spa_text)
    end

    to store_has(sh_store, sh_key)
        set sh_result to store_get(sh_store, sh_key)
        give back sh_result.ok is yes and sh_result.found is yes
    end

    to store_list(sl_store, sl_prefix)
        set sl_current to sl_store
        while is_record(sl_current)
            if sl_current.kind is not "remote" then
                set sl_root_check to local_root_listing_check(sl_current)
                if sl_root_check.ok is no then
                    give back {ok: no, keys: [], message: sl_root_check.message}
                end
                set sl_names to []
                try
                    set sl_names to path.list(sl_current.list_dir)
                catch sl_list_error
                    give back {ok: no, keys: [], message: "Cannot list " + sl_current.list_dir + "."}
                end
                set sl_keys to []
                for each sl_name in sort(sl_names)
                    set sl_keep to no
                    set sl_key to sl_name
                    if sl_current.list_prefix is "" then
                        set sl_keep to yes
                    else if starts_with(sl_name, sl_current.list_prefix) then
                        set sl_keep to yes
                        set sl_key to text.slice(sl_name, length(sl_current.list_prefix), length(sl_name) - length(sl_current.list_prefix))
                    end
                    if sl_keep is yes and starts_with(sl_key, sl_prefix) then
                        append("sl_keys", sl_key)
                    end
                end
                give back {ok: yes, keys: sl_keys, message: ""}
            end
            if sl_current.mirror is nothing then
                give back {ok: no, keys: [], message: "Remote stores cannot be listed without a manifest."}
            end
            set sl_current to sl_current.mirror
        end
        give back {ok: no, keys: [], message: "Remote stores cannot be listed without a manifest."}
    end

    to store_clear(sc_store)
        set sc_listed to store_list(sc_store, "")
        if sc_listed.ok is no then
            give back {ok: no, removed: 0, errors: [sc_listed.message], message: sc_listed.message}
        end
        set sc_removed to 0
        set sc_errors to []
        set sc_remote_ok to yes
        set sc_remote_msg to ""
        for each sc_key in sc_listed.keys
            set sc_deleted to store_delete(sc_store, sc_key)
            if result_locally_ok(sc_deleted) then
                if sc_deleted.removed is yes then
                    set sc_removed to sc_removed + 1
                end
                if sc_deleted.remote_ok is no then
                    set sc_remote_ok to no
                    set sc_remote_msg to sc_deleted.message
                end
            else
                append("sc_errors", sc_deleted.message)
            end
        end
        if length(sc_errors) > 0 then
            give back {ok: no, removed: sc_removed, errors: sc_errors, message: join(sc_errors, " ")}
        end
        if sc_remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, removed: sc_removed, remote_ok: no, degraded: yes, message: "Remote delete failed; local mirror updated. " + sc_remote_msg}
        end
        give back {ok: yes, removed: sc_removed, message: ""}
    end

    to is_repo_base_owned_key(irb_key)
        if not is_text(irb_key) or irb_key is "" then
            give back no
        end
        if irb_key is CONFIG_KEY or irb_key is INDEX_KEY or irb_key is SNAPSHOTS_KEY or irb_key is LOCK_KEY or irb_key is INDEX_PENDING_KEY or irb_key is SNAPSHOTS_PENDING_KEY then
            give back yes
        end
        if starts_with(irb_key, "chunk-") then
            if is_valid_id(text.slice(irb_key, 6, length(irb_key) - 6)) then
                give back yes
            end
        end
        if starts_with(irb_key, PACK_PREFIX) then
            if is_valid_id(text.slice(irb_key, length(PACK_PREFIX), length(irb_key) - length(PACK_PREFIX))) then
                give back yes
            end
        end
        if starts_with(irb_key, "snapshot-") then
            if is_valid_id(text.slice(irb_key, 9, length(irb_key) - 9)) then
                give back yes
            end
        end
        if starts_with(irb_key, UPLOAD_META_PREFIX) then
            if is_safe_component(text.slice(irb_key, length(UPLOAD_META_PREFIX), length(irb_key) - length(UPLOAD_META_PREFIX))) then
                give back yes
            end
        end
        if starts_with(irb_key, UPLOAD_PART_PREFIX) then
            set irb_rest to text.slice(irb_key, length(UPLOAD_PART_PREFIX), length(irb_key) - length(UPLOAD_PART_PREFIX))
            set irb_sep to -1
            set irb_i to 0
            while irb_i < length(irb_rest)
                if text.slice(irb_rest, irb_i, 1) is "-" then
                    set irb_sep to irb_i
                end
                set irb_i to irb_i + 1
            end
            if irb_sep > 0 then
                set irb_id_part to text.slice(irb_rest, 0, irb_sep)
                set irb_index_part to text.slice(irb_rest, irb_sep + 1, length(irb_rest) - irb_sep - 1)
                if is_safe_component(irb_id_part) then
                    if length(irb_index_part) > 0 then
                        set irb_all_digits to yes
                        set irb_j to 0
                        while irb_j < length(irb_index_part)
                            if contains("0123456789", text.slice(irb_index_part, irb_j, 1)) is no then
                                set irb_all_digits to no
                            end
                            set irb_j to irb_j + 1
                        end
                        if irb_all_digits is yes then
                            if length(irb_index_part) is 1 or starts_with(irb_index_part, "0") is no then
                                give back yes
                            end
                        end
                    end
                end
            end
        end
        give back no
    end

    to is_repo_owned_key(iro_key)
        if not is_text(iro_key) then
            give back no
        end
        if is_repo_base_owned_key(iro_key) is yes then
            give back yes
        end
        if length(iro_key) < 18 then
            give back no
        end
        set iro_prefix_len to length(iro_key) - 17
        if text.slice(iro_key, iro_prefix_len, 9) is not ".pending-" then
            give back no
        end
        if is_hex_text(text.slice(iro_key, length(iro_key) - 8, 8), 8) is no then
            give back no
        end
        give back is_repo_base_owned_key(text.slice(iro_key, 0, iro_prefix_len))
    end

    to is_repo_pending_key(irp_key)
        if not is_text(irp_key) or irp_key is "" then
            give back no
        end
        if irp_key is INDEX_PENDING_KEY or irp_key is SNAPSHOTS_PENDING_KEY then
            give back yes
        end
        if is_repo_owned_key(irp_key) is yes then
            if length(irp_key) >= 18 then
                set irp_marker_pos to length(irp_key) - 17
                if text.slice(irp_key, irp_marker_pos, 9) is ".pending-" then
                    if is_hex_text(text.slice(irp_key, length(irp_key) - 8, 8), 8) is yes then
                        if is_repo_base_owned_key(text.slice(irp_key, 0, irp_marker_pos)) is yes then
                            give back yes
                        end
                    end
                end
            end
        end
        // Any leftover under a repository-owned object name with a pending
        // marker (for example "index.pending-stale" written by a past crash or
        // manual fault injection) is an uncommitted write.
        set irp_dot to -1
        set irp_i to 0
        while irp_i < length(irp_key)
            if text.slice(irp_key, irp_i, 1) is "." then
                if text.slice(irp_key, irp_i, 8) is ".pending" then
                    set irp_dot to irp_i
                    set irp_i to length(irp_key)
                end
            end
            set irp_i to irp_i + 1
        end
        if irp_dot <= 0 then
            give back no
        end
        give back is_repo_base_owned_key(text.slice(irp_key, 0, irp_dot))
    end

    // ---- Repository metadata and lifecycle --------------------------------

    to index_generation(ig_index)
        if ig_index is nothing then
            give back 0
        end
        if not is_record(ig_index) then
            give back 0
        end
        if valid_nonnegative_integer(ig_index.generation, MAX_SAFE_INTEGER) is no then
            give back 0
        end
        give back ig_index.generation
    end

    to index_packs(ip_index)
        if ip_index is nothing then
            give back []
        end
        if not is_record(ip_index) then
            give back []
        end
        if not is_list(ip_index.packs) then
            give back []
        end
        give back ip_index.packs
    end

    to index_payload(ipd_index)
        set ipd_chunks to []
        if is_record(ipd_index) then
            if is_list(ipd_index.chunks) then
                set ipd_chunks to ipd_index.chunks
            end
        end
        give back {version: FORMAT_VERSION, generation: index_generation(ipd_index), chunks: ipd_chunks, packs: index_packs(ipd_index)}
    end

    to index_digest(idg_index)
        give back hash.sha256(json.stringify(index_payload(idg_index)))
    end

    to index_mac(im_index, im_master)
        if not is_text(im_master) then
            give back ""
        end
        if valid_master_hex(im_master) is no then
            give back ""
        end
        give back hmac_hex(hex.decode(im_master), bytes.from_text("app-restic:index-mac:" + json.stringify(index_payload(im_index))))
    end

    to index_normalized(in_index)
        set in_chunks to []
        if is_record(in_index) then
            if is_list(in_index.chunks) then
                set in_chunks to in_index.chunks
            end
        end
        set in_base to {version: FORMAT_VERSION, generation: index_generation(in_index), chunks: in_chunks, packs: index_packs(in_index), checksum: "", mac: ""}
        set in_base.checksum to index_digest(in_base)
        give back in_base
    end

    to index_with_mac(iwm_index, iwm_master)
        set iwm_out to index_normalized(iwm_index)
        set iwm_out.mac to index_mac(iwm_out, iwm_master)
        give back iwm_out
    end

    to empty_index()
        give back index_normalized({version: FORMAT_VERSION, generation: 0, chunks: [], packs: []})
    end

    to snapshots_digest(sdg_ids)
        give back hash.sha256(json.stringify({version: FORMAT_VERSION, ids: sdg_ids}))
    end

    to snapshots_mac(sm_ids, sm_master)
        if not is_text(sm_master) then
            give back ""
        end
        if valid_master_hex(sm_master) is no then
            give back ""
        end
        give back hmac_hex(hex.decode(sm_master), bytes.from_text("app-restic:snapshots-mac:" + json.stringify({version: FORMAT_VERSION, ids: sm_ids})))
    end

    to snapshots_normalized(sn_ids)
        set sn_list to []
        if is_list(sn_ids) then
            set sn_list to sn_ids
        end
        give back {version: FORMAT_VERSION, ids: sn_list, checksum: snapshots_digest(sn_list), mac: ""}
    end

    to snapshots_with_mac(swm_ids, swm_master)
        set swm_out to snapshots_normalized(swm_ids)
        set swm_out.mac to snapshots_mac(swm_out.ids, swm_master)
        give back swm_out
    end

    to empty_snapshots()
        give back snapshots_normalized([])
    end

    to config_payload(cp_config)
        give back {version: cp_config.version, crypto_format: cp_config.crypto_format, repo_id: cp_config.repo_id, key_id: cp_config.key_id, salt: cp_config.salt, iterations: cp_config.iterations, key: cp_config.key, check: cp_config.check, chunker: cp_config.chunker, created: cp_config.created}
    end

    to config_mac(cm_config, cm_master)
        if not is_text(cm_master) then
            give back ""
        end
        if valid_master_hex(cm_master) is no then
            give back ""
        end
        give back hmac_hex(hex.decode(cm_master), bytes.from_text("app-restic:config-mac:" + json.stringify(config_payload(cm_config))))
    end


    to new_repo_base_token()
        // Fail closed on OS CSPRNG failure rather than using uuid.generate()
        // which exposes no failure signal in this runtime. 32 hex chars gives
        // a 128-bit process-local repository handle token.
        give back random_hex(32)
    end

    to register_repo_base(rb_repo, rb_index_checksum, rb_snapshots_checksum)
        if not is_record(rb_repo) then
            give back rb_repo
        end
        set rb_repo.index_base_checksum to rb_index_checksum
        set rb_repo.snapshots_base_checksum to rb_snapshots_checksum
        give back rb_repo
    end

    to expected_repo_base(rb_repo, rb_kind, rb_fallback)
        if is_record(rb_repo) then
            if rb_kind is "index" and is_text(rb_repo.index_base_checksum) then
                give back rb_repo.index_base_checksum
            end
            if rb_kind is "snapshots" and is_text(rb_repo.snapshots_base_checksum) then
                give back rb_repo.snapshots_base_checksum
            end
        end
        if is_text(rb_fallback) then
            give back rb_fallback
        end
        give back ""
    end

    to update_repo_base(rb_repo, rb_kind, rb_checksum)
        if not is_record(rb_repo) then
            give back no
        end
        if rb_kind is "index" then
            set rb_repo.index_base_checksum to rb_checksum
        else
            set rb_repo.snapshots_base_checksum to rb_checksum
        end
        give back yes
    end

    to init_rollback_keys(irk_store, irk_keys)
        // Rollback partial initialization writes. Retry each delete and fail
        // explicitly if any object cannot be removed, rather than silently
        // leaving a half-initialized repository behind.
        set irk_errors to []
        for each irk_key in irk_keys
            set irk_removed to no
            set irk_attempt to 0
            while irk_attempt < 3 and irk_removed is no
                set irk_result to store_delete(irk_store, irk_key)
                if result_locally_ok(irk_result) then
                    set irk_removed to yes
                else
                    set irk_attempt to irk_attempt + 1
                    if irk_attempt >= 3 then
                        append("irk_errors", irk_key + ": " + irk_result.message)
                    end
                end
            end
            if irk_removed is no then
                // Final read-back guards against an unobserved delete failure.
                if store_has(irk_store, irk_key) is no then
                    // Remove the recorded error only if the object is really gone.
                    if length(irk_errors) > 0 then
                        set irk_errors to take(irk_errors, length(irk_errors) - 1)
                    end
                end
            end
        end
        if length(irk_errors) > 0 then
            give back {ok: no, message: "Initialization rollback cleanup failed: " + join(irk_errors, "; ")}
        end
        give back {ok: yes, message: ""}
    end

    to init_repo(ir_store, ir_password, ir_options)
        if not is_text(ir_password) then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Password must be text."}
        end
        if trim(ir_password) is "" then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Password must not be empty or blank."}
        end
        set ir_options_check to option_record_validate(ir_options, ["salt", "iterations", "master_key", "chunker", "created", "unsafe_unaudited_crypto"], "init")
        if ir_options_check.ok is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: ir_options_check.message}
        end
        if store_has(ir_store, CONFIG_KEY) then
            give back {ok: no, repo: nothing, code: "already_exists", message: "Repository already exists."}
        end
        set ir_salt to option_get(ir_options, "salt", random_hex(32))
        if not is_text(ir_salt) or ir_salt is "" then
            give back {ok: no, repo: nothing, code: "csprng_unavailable", message: "Cannot generate repository salt from the OS CSPRNG."}
        end
        if valid_salt_hex(ir_salt) is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Salt must be a hexadecimal string of " + to_text(MIN_SALT_HEX) + "-" + to_text(MAX_SALT_HEX) + " characters."}
        end
        set ir_iterations_raw to option_get(ir_options, "iterations", DEFAULT_ITERATIONS)
        if finite_integer(ir_iterations_raw) is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Iterations must be a finite whole number."}
        end
        set ir_iterations to ir_iterations_raw
        if ir_iterations < MIN_CREATION_ITERATIONS or ir_iterations > MAX_ITERATIONS then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Iterations are outside the production creation range (" + to_text(MIN_CREATION_ITERATIONS) + "-" + to_text(MAX_ITERATIONS) + "); legacy configs below " + to_text(MIN_CREATION_ITERATIONS) + " remain readable only."}
        end
        set ir_master to option_get(ir_options, "master_key", random_hex(64))
        if not is_text(ir_master) or ir_master is "" then
            give back {ok: no, repo: nothing, code: "csprng_unavailable", message: "Cannot generate repository master key from the OS CSPRNG."}
        end
        if valid_master_hex(ir_master) is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Master key must be a 64-character hexadecimal string."}
        end
        set ir_chunker_checked to normalize_chunker(option_get(ir_options, "chunker", default_chunker()))
        if ir_chunker_checked.ok is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: ir_chunker_checked.message}
        end
        if chunker_pack_invariant_ok(ir_chunker_checked.chunker) is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Repository chunker maximum cannot fit in a pack."}
        end
        set ir_chunker to ir_chunker_checked.chunker
        set ir_created to option_get(ir_options, "created", time.now().seconds)
        if valid_nonnegative_integer(ir_created, nothing) is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Created time must be a finite non-negative whole number."}
        end
        if crypto_unsafe_opt_in_enabled(ir_options) is no then
            set ir_crypto_blocked to crypto_require_audited_primitive()
            give back {ok: no, repo: nothing, code: ir_crypto_blocked.code, message: ir_crypto_blocked.message}
        end
        set ir_kek to derive_key(ir_password, ir_salt, ir_iterations)
        if ir_kek is "" then
            set ir_kek to drop_secret_reference_text(ir_kek)
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Repository key derivation parameters are invalid."}
        end
        set ir_key_sealed to seal_object_with_nonce(ir_kek, ir_master, fresh_nonce(), "config:key")
        set ir_check_sealed to seal_object_with_nonce(ir_kek, CHECK_PLAINTEXT, fresh_nonce(), "config:check")
        set ir_kek to drop_secret_reference_text(ir_kek)
        if ir_key_sealed is "" or ir_check_sealed is "" then
            give back {ok: no, repo: nothing, code: "csprng_unavailable", message: "Cannot generate repository sealed tokens from the OS CSPRNG."}
        end
        if valid_sealed_token(ir_key_sealed) is no or valid_sealed_token(ir_check_sealed) is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: "Repository sealed token generation failed."}
        end
        set ir_config to {version: FORMAT_VERSION, crypto_format: CRYPTO_FORMAT_VERSION, repo_id: slice_hex(hash.sha256("app-restic:repo:" + ir_salt + ":" + ir_master), 0, 32), key_id: slice_hex(hash.sha256("app-restic:key:" + ir_master), 0, 32), salt: ir_salt, iterations: ir_iterations, key: ir_key_sealed, check: ir_check_sealed, chunker: ir_chunker, created: ir_created}
        set ir_config.mac to config_mac(ir_config, ir_master)
        if length(bytes.from_text(json.stringify(ir_config))) > MAX_CONFIG_BYTES then
            give back {ok: no, repo: nothing, code: "config_too_large", message: "Repository config exceeds the maximum supported size."}
        end
        set ir_index to index_with_mac(empty_index(), ir_master)
        set ir_snapshots to snapshots_with_mac([], ir_master)
        set ir_base_id to new_repo_base_token()
        if not is_text(ir_base_id) or ir_base_id is "" then
            give back {ok: no, repo: nothing, code: "csprng_unavailable", message: "Cannot generate repository handle token from the OS CSPRNG."}
        end
        set ir_remote_ok to yes
        set ir_remote_msg to ""
        // Claim config exclusively first. A concurrent init observer either
        // sees config or fails the exclusive create before touching shared
        // index/snapshots. Roll back every object created here on failure.
        set ir_config_written to store_put_exclusive(ir_store, CONFIG_KEY, json.stringify(ir_config))
        if result_locally_failed(ir_config_written) then
            if contains(ir_config_written.message, "already exists") then
                give back {ok: no, repo: nothing, code: "already_exists", message: "Repository already exists."}
            end
            give back {ok: no, repo: nothing, code: "write_failed", message: ir_config_written.message}
        end
        if ir_config_written.remote_ok is no then
            set ir_remote_ok to no
            set ir_remote_msg to ir_config_written.message
        end
        set ir_index_written to store_put_atomic(ir_store, INDEX_KEY, json.stringify(ir_index))
        if result_locally_failed(ir_index_written) then
            set ir_rollback to init_rollback_keys(ir_store, [CONFIG_KEY])
            if result_locally_failed(ir_rollback) then
                give back {ok: no, repo: nothing, code: "init_rollback_failed", message: ir_index_written.message + " " + ir_rollback.message}
            end
            give back {ok: no, repo: nothing, code: "write_failed", message: ir_index_written.message}
        end
        if ir_index_written.remote_ok is no then
            set ir_remote_ok to no
            set ir_remote_msg to ir_index_written.message
        end
        set ir_snapshots_written to store_put_atomic(ir_store, SNAPSHOTS_KEY, json.stringify(ir_snapshots))
        if result_locally_failed(ir_snapshots_written) then
            set ir_rollback to init_rollback_keys(ir_store, [INDEX_KEY, CONFIG_KEY])
            if result_locally_failed(ir_rollback) then
                give back {ok: no, repo: nothing, code: "init_rollback_failed", message: ir_snapshots_written.message + " " + ir_rollback.message}
            end
            give back {ok: no, repo: nothing, code: "write_failed", message: ir_snapshots_written.message}
        end
        if ir_snapshots_written.remote_ok is no then
            set ir_remote_ok to no
            set ir_remote_msg to ir_snapshots_written.message
        end
        set ir_repo to {store: ir_store, config: ir_config, master_key: ir_master, index: ir_index, snapshots: ir_snapshots, index_base_generation: ir_index.generation, index_base_checksum: index_digest(ir_index), snapshots_base_checksum: snapshots_digest(ir_snapshots.ids), _base_id: ir_base_id}
        set ir_repo to register_repo_base(ir_repo, index_digest(ir_index), snapshots_digest(ir_snapshots.ids))
        if ir_remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, repo: ir_repo, remote_ok: no, degraded: yes, code: "", message: "Remote write failed; local mirror updated. " + ir_remote_msg}
        end
        give back {ok: yes, repo: ir_repo, remote_ok: yes, code: "", message: ""}
    end

    to list_add_unique(lau_list, lau_value)
        for each lau_item in lau_list
            if lau_item is lau_value then
                give back lau_list
            end
        end
        give back push(lau_list, lau_value)
    end

    to list_contains(lc_list, lc_value)
        for each lc_item in lc_list
            if lc_item is lc_value then
                give back yes
            end
        end
        give back no
    end

    to load_index(li_repo)
        set li_read to store_get_capped(li_repo.store, INDEX_KEY, MAX_INDEX_BYTES)
        if li_read.ok is no or li_read.found is no then
            give back {ok: no, index: empty_index(), code: "index_missing", message: "Repository index is missing."}
        end
        set li_text_len to safe_text_byte_length_capped(li_read.text, MAX_INDEX_BYTES + 1)
        if li_read.oversized is yes or (li_text_len >= 0 and li_text_len > MAX_INDEX_BYTES) then
            give back {ok: no, index: empty_index(), code: "index_corrupt", message: "Repository index exceeds the maximum supported size."}
        end
        if li_text_len < 0 then
            give back {ok: no, index: empty_index(), code: "index_corrupt", message: "Repository index is not valid UTF-8."}
        end
        set li_parsed to nothing
        try
            set li_parsed to json.parse(li_read.text)
        catch li_parse_error
            give back {ok: no, index: empty_index(), code: "index_corrupt", message: "Repository index is not valid JSON."}
        end
        if not is_record(li_parsed) then
            give back {ok: no, index: empty_index(), code: "index_corrupt", message: "Repository index is malformed."}
        end
        if li_parsed.version is not FORMAT_VERSION then
            give back {ok: no, index: empty_index(), code: "index_version", message: "Unsupported index version."}
        end
        if li_parsed.generation is not nothing then
            if valid_nonnegative_integer(li_parsed.generation, nothing) is no then
                give back {ok: no, index: empty_index(), code: "index_corrupt", message: "Repository index generation is malformed."}
            end
        end
        if not is_list(li_parsed.chunks) then
            give back {ok: no, index: empty_index(), code: "index_corrupt", message: "Repository index has no chunk list."}
        end
        if li_parsed.packs is not nothing and not is_list(li_parsed.packs) then
            give back {ok: no, index: empty_index(), code: "index_corrupt", message: "Repository index has a malformed pack list."}
        end
        if length(li_parsed.chunks) > MAX_INDEX_ENTRIES or length(index_packs(li_parsed)) > MAX_INDEX_ENTRIES then
            give back {ok: no, index: empty_index(), code: "index_corrupt", message: "Repository index contains too many entries."}
        end
        set li_budget to validation_budget_new()
        set li_master_res to valid_master_hex_budget(li_repo.master_key, li_budget)
        set li_budget to li_master_res.budget
        if li_master_res.ok is no then
            give back {ok: no, index: empty_index(), code: "index_tampered", message: "Repository index cannot be authenticated without a valid master key."}
        end
        if secure_text_equal_fixed(li_parsed.mac, index_mac(li_parsed, li_repo.master_key), 64) is no then
            give back {ok: no, index: empty_index(), code: "index_tampered", message: "Repository index authentication code does not match its contents."}
        end
        if li_parsed.checksum is not nothing and li_parsed.checksum is not "" then
            if li_parsed.checksum is not index_digest(li_parsed) then
                give back {ok: no, index: empty_index(), code: "index_tampered", message: "Repository index checksum does not match its contents."}
            end
        end
        set li_bad_entry to no
        set li_chunk_ids to []
        for each li_chunk in li_parsed.chunks
            set li_chunk_res to valid_chunk_record_budget(li_chunk, li_budget)
            set li_budget to li_chunk_res.budget
            if li_chunk_res.ok is no then
                set li_bad_entry to yes
                break
            else
                append("li_chunk_ids", li_chunk.id)
            end
        end
        set li_pack_ids to []
        if li_bad_entry is no then
            for each li_pack in index_packs(li_parsed)
                set li_pack_res to valid_pack_record_budget(li_pack, li_budget)
                set li_budget to li_pack_res.budget
                if li_pack_res.ok is no then
                    set li_bad_entry to yes
                    break
                else
                    append("li_pack_ids", li_pack.id)
                end
            end
        end
        if has_duplicates(li_chunk_ids) is yes or has_duplicates(li_pack_ids) is yes then
            set li_bad_entry to yes
        end
        if li_bad_entry is yes then
            give back {ok: no, index: empty_index(), code: "index_corrupt", message: "Repository index contains an invalid chunk or pack entry (malformed or duplicate)."}
        end
        give back {ok: yes, index: index_with_mac(li_parsed, li_repo.master_key), code: "", message: ""}
    end

    to load_snapshots(ls_repo)
        set ls_read to store_get_capped(ls_repo.store, SNAPSHOTS_KEY, MAX_SNAPSHOTS_BYTES)
        if ls_read.ok is no or ls_read.found is no then
            give back {ok: no, snapshots: empty_snapshots(), code: "snapshots_missing", message: "Snapshot list is missing."}
        end
        set ls_text_len to safe_text_byte_length_capped(ls_read.text, MAX_SNAPSHOTS_BYTES + 1)
        if ls_read.oversized is yes or (ls_text_len >= 0 and ls_text_len > MAX_SNAPSHOTS_BYTES) then
            give back {ok: no, snapshots: empty_snapshots(), code: "snapshots_corrupt", message: "Snapshot list exceeds the maximum supported size."}
        end
        if ls_text_len < 0 then
            give back {ok: no, snapshots: empty_snapshots(), code: "snapshots_corrupt", message: "Snapshot list is not valid UTF-8."}
        end
        set ls_parsed to nothing
        try
            set ls_parsed to json.parse(ls_read.text)
        catch ls_parse_error
            give back {ok: no, snapshots: empty_snapshots(), code: "snapshots_corrupt", message: "Snapshot list is not valid JSON."}
        end
        if not is_record(ls_parsed) then
            give back {ok: no, snapshots: empty_snapshots(), code: "snapshots_corrupt", message: "Snapshot list is malformed."}
        end
        if not is_list(ls_parsed.ids) then
            give back {ok: no, snapshots: empty_snapshots(), code: "snapshots_corrupt", message: "Snapshot list is malformed."}
        end
        if ls_parsed.version is not FORMAT_VERSION then
            give back {ok: no, snapshots: empty_snapshots(), code: "snapshots_corrupt", message: "Snapshot list has an unsupported version."}
        end
        if length(ls_parsed.ids) > MAX_SNAPSHOT_IDS then
            give back {ok: no, snapshots: empty_snapshots(), code: "snapshots_corrupt", message: "Snapshot list contains too many ids."}
        end
        set ls_budget to validation_budget_new()
        set ls_master_res to valid_master_hex_budget(ls_repo.master_key, ls_budget)
        set ls_budget to ls_master_res.budget
        if ls_master_res.ok is no then
            give back {ok: no, snapshots: empty_snapshots(), code: "snapshots_tampered", message: "Snapshot list cannot be authenticated without a valid master key."}
        end
        if secure_text_equal_fixed(ls_parsed.mac, snapshots_mac(ls_parsed.ids, ls_repo.master_key), 64) is no then
            give back {ok: no, snapshots: empty_snapshots(), code: "snapshots_tampered", message: "Snapshot list authentication code does not match its contents."}
        end
        if ls_parsed.checksum is not nothing and ls_parsed.checksum is not "" then
            if ls_parsed.checksum is not snapshots_digest(ls_parsed.ids) then
                give back {ok: no, snapshots: empty_snapshots(), code: "snapshots_tampered", message: "Snapshot list checksum does not match its contents."}
            end
        end
        set ls_bad_entry to no
        for each ls_id in ls_parsed.ids
            set ls_id_res to is_valid_id_budget(ls_id, ls_budget)
            set ls_budget to ls_id_res.budget
            if ls_id_res.ok is no then
                set ls_bad_entry to yes
                break
            end
        end
        if has_duplicates(ls_parsed.ids) is yes then
            set ls_bad_entry to yes
        end
        if ls_bad_entry is yes then
            give back {ok: no, snapshots: empty_snapshots(), code: "snapshots_corrupt", message: "Snapshot list contains an invalid or duplicate snapshot id."}
        end
        give back {ok: yes, snapshots: snapshots_with_mac(ls_parsed.ids, ls_repo.master_key), code: "", message: ""}
    end

    to merge_records_by_id(mr_left, mr_right)
        set mr_out to []
        set mr_seen to collections.defaultdict(no)
        if is_list(mr_left) then
            for each mr_item in mr_left
                if is_record(mr_item) then
                    if is_valid_id(mr_item.id) then
                        if collections.get(mr_seen, mr_item.id).value is no then
                            append("mr_out", mr_item)
                            set mr_seen to collections.put(mr_seen, mr_item.id, yes)
                        end
                    end
                end
            end
        end
        if is_list(mr_right) then
            for each mr_item in mr_right
                if is_record(mr_item) then
                    if is_valid_id(mr_item.id) then
                        if collections.get(mr_seen, mr_item.id).value is no then
                            append("mr_out", mr_item)
                            set mr_seen to collections.put(mr_seen, mr_item.id, yes)
                        end
                    end
                end
            end
        end
        give back mr_out
    end

    to merge_records_by_id_prefer_right(mrpr_left, mrpr_right)
        set mrpr_order to []
        set mrpr_values to collections.defaultdict(nothing)
        if is_list(mrpr_left) then
            for each mrpr_left_item in mrpr_left
                if is_record(mrpr_left_item) then
                    if is_valid_id(mrpr_left_item.id) then
                        if collections.get(mrpr_values, mrpr_left_item.id).value is nothing then
                            append("mrpr_order", mrpr_left_item.id)
                        end
                        set mrpr_values to collections.put(mrpr_values, mrpr_left_item.id, mrpr_left_item)
                    end
                end
            end
        end
        if is_list(mrpr_right) then
            for each mrpr_right_item in mrpr_right
                if is_record(mrpr_right_item) then
                    if is_valid_id(mrpr_right_item.id) then
                        if collections.get(mrpr_values, mrpr_right_item.id).value is nothing then
                            append("mrpr_order", mrpr_right_item.id)
                        end
                        set mrpr_values to collections.put(mrpr_values, mrpr_right_item.id, mrpr_right_item)
                    end
                end
            end
        end
        set mrpr_out to []
        for each mrpr_id in mrpr_order
            append("mrpr_out", collections.get(mrpr_values, mrpr_id).value)
        end
        give back mrpr_out
    end

    to index_write_problem(iwp_index)
        if not is_record(iwp_index) then
            give back "Repository index is malformed."
        end
        if length(index_payload(iwp_index).chunks) > MAX_INDEX_ENTRIES or length(index_packs(iwp_index)) > MAX_INDEX_ENTRIES then
            give back "Repository index would exceed the maximum entry count."
        end
        if length(bytes.from_text(json.stringify(iwp_index))) > MAX_INDEX_BYTES then
            give back "Repository index exceeds the maximum supported size."
        end
        give back ""
    end

    to snapshots_write_problem(swp_snapshots)
        if not is_record(swp_snapshots) or not is_list(swp_snapshots.ids) then
            give back "Snapshot list is malformed."
        end
        if length(swp_snapshots.ids) > MAX_SNAPSHOT_IDS then
            give back "Snapshot list would exceed the maximum entry count."
        end
        if length(bytes.from_text(json.stringify(swp_snapshots))) > MAX_SNAPSHOTS_BYTES then
            give back "Snapshot list exceeds the maximum supported size."
        end
        give back ""
    end

    // ---- Repository locks -------------------------------------------------

    to valid_lock_record(vlr_lock)
        if not is_record(vlr_lock) then
            give back no
        end
        if vlr_lock.version is not FORMAT_VERSION then
            give back no
        end
        if not is_text(vlr_lock.owner) then
            give back no
        end
        if vlr_lock.owner is "" or text_has_control_char(vlr_lock.owner) is yes then
            give back no
        end
        if length(bytes.from_text(vlr_lock.owner)) > MAX_LOCK_TEXT_BYTES then
            give back no
        end
        if finite_integer(vlr_lock.pid) is no then
            give back no
        end
        if floor(vlr_lock.pid) < 1 or floor(vlr_lock.pid) > MAX_PROCESS_PID then
            give back no
        end
        if not is_text(vlr_lock.host) then
            give back no
        end
        if vlr_lock.host is "" or text_has_control_char(vlr_lock.host) is yes then
            give back no
        end
        if length(bytes.from_text(vlr_lock.host)) > MAX_LOCK_TEXT_BYTES then
            give back no
        end
        if finite_integer(vlr_lock.time) is no then
            give back no
        end
        if floor(vlr_lock.time) <= 0 then
            give back no
        end
        if floor(vlr_lock.time) > time.now().seconds + 300 then
            give back no
        end
        if not is_text(vlr_lock.token) then
            give back no
        end
        if vlr_lock.token is "" or text_has_control_char(vlr_lock.token) is yes then
            give back no
        end
        if length(bytes.from_text(vlr_lock.token)) > MAX_LOCK_TEXT_BYTES then
            give back no
        end
        if vlr_lock.note is not nothing then
            if not is_text(vlr_lock.note) then
                give back no
            end
            if text_has_control_char(vlr_lock.note) is yes then
                give back no
            end
            if length(bytes.from_text(vlr_lock.note)) > MAX_LOCK_NOTE_BYTES then
                give back no
            end
        end
        if vlr_lock.start_time is not nothing then
            if not is_text(vlr_lock.start_time) or length(vlr_lock.start_time) > 64 then
                give back no
            end
            set vlr_st to vlr_lock.start_time
            if vlr_st is "" then
                give back no
            end
            set vlr_i to 0
            while vlr_i < length(vlr_st)
                if contains("0123456789", text.slice(vlr_st, vlr_i, 1)) is no then
                    give back no
                end
                set vlr_i to vlr_i + 1
            end
        end
        give back yes
    end

    to lock_load(ll_store)
        set ll_read to store_get_capped(ll_store, LOCK_KEY, MAX_LOCK_BYTES)
        if ll_read.ok is no then
            give back {ok: no, locked: no, lock: nothing, malformed: no, code: "lock_read_failed", message: ll_read.message}
        end
        if ll_read.found is no then
            give back {ok: yes, locked: no, lock: nothing, malformed: no, code: "", message: ""}
        end
        set ll_text_len to safe_text_byte_length_capped(ll_read.text, MAX_LOCK_BYTES + 1)
        if ll_read.oversized is yes or ll_text_len < 0 or ll_text_len > MAX_LOCK_BYTES then
            set ll_preview to ""
            if is_text(ll_read.text) and ll_read.text is not "" then
                set ll_preview to text.slice(ll_read.text, 0, MAX_LOCK_BYTES)
            end
            give back {ok: yes, locked: yes, lock: {raw: ll_preview}, malformed: yes, code: "", message: ""}
        end
        set ll_parsed to nothing
        try
            set ll_parsed to json.parse(ll_read.text)
        catch ll_parse_error
            give back {ok: yes, locked: yes, lock: {raw: ll_read.text}, malformed: yes, code: "", message: ""}
        end
        if valid_lock_record(ll_parsed) is no then
            give back {ok: yes, locked: yes, lock: ll_parsed, malformed: yes, code: "", message: ""}
        end
        give back {ok: yes, locked: yes, lock: ll_parsed, malformed: no, code: "", message: ""}
    end

    to lock_is_stale_with_proc(lis_lock, lis_seconds, lis_proc_root)
        if valid_nonnegative_integer(lis_seconds, 315360000) is no then
            give back no
        end
        if floor(lis_seconds) < MIN_LOCK_STALE_SECONDS then
            give back no
        end
        if lis_lock is nothing then
            give back no
        end
        if not is_record(lis_lock) then
            give back no
        end
        // Reject malformed/missing owners and pid zero before any host or age
        // shortcut: an untrusted pid can never establish staleness, even for a
        // foreign-host lock or when procfs is unavailable.
        if lis_lock.pid is nothing then
            give back no
        end
        if finite_integer(lis_lock.pid) is no then
            give back no
        end
        set lis_pid to floor(lis_lock.pid)
        if lis_pid < 1 or lis_pid > MAX_PROCESS_PID then
            give back no
        end
        if not is_text(lis_lock.host) then
            give back no
        end
        if lis_lock.host is "" or text_has_control_char(lis_lock.host) is yes then
            give back no
        end
        if length(bytes.from_text(lis_lock.host)) > MAX_LOCK_TEXT_BYTES then
            give back no
        end
        set lis_host to lis_lock.host
        set lis_local to yes
        if lis_host is not current_host() then
            set lis_local to no
        end
        if starts_with(lis_host, "unknown-host-") then
            // Unknown or fail-closed local identity can never be reclaimed
            // solely from an untrusted age or synthetic pid.
            give back no
        end
        if lis_local is yes then
            if proc_liveness_trusted(lis_proc_root) is no then
                // Missing/untrusted procfs means liveness is unknown; fail
                // closed instead of treating the owner as dead.
                give back no
            end
            set lis_declared_start to nothing
            if lis_lock.start_time is not nothing then
                if not is_text(lis_lock.start_time) or lis_lock.start_time is "" then
                    give back no
                end
                set lis_declared_start to lis_lock.start_time
            end
            set lis_state to proc_liveness_state_in(lis_pid, lis_declared_start, lis_proc_root)
            if lis_state is "dead" or lis_state is "recycled" then
                give back yes
            end
            // Alive or unknown: never reclaim a lock from an owner that may
            // still be running or whose identity cannot be proven.
            give back no
        end
        if lis_seconds < MIN_FOREIGN_LOCK_STALE_SECONDS then
            // Non-local locks cannot be verified via procfs; require a sane
            // minimum stale window to avoid immediate theft of active locks.
            give back no
        end
        if lis_lock.time is not nothing then
            if finite_integer(lis_lock.time) is no then
                give back no
            end
            if floor(lis_lock.time) <= 0 then
                give back no
            end
            set lis_now to time.now().seconds
            if floor(lis_lock.time) > lis_now then
                give back no
            end
            set lis_age to lis_now - floor(lis_lock.time)
            if lis_age > lis_seconds then
                give back yes
            end
        end
        give back no
    end

    to lock_is_stale(lis_lock, lis_seconds)
        give back lock_is_stale_with_proc(lis_lock, lis_seconds, "/proc")
    end

    to lock_is_mine(lim_lock, lim_owner)
        if not is_record(lim_lock) then
            give back no
        end
        if lim_lock.owner is nothing or to_text(lim_lock.owner) is not lim_owner then
            give back no
        end
        if finite_integer(lim_lock.pid) is no then
            give back no
        end
        set lim_pid_value to floor(lim_lock.pid)
        if lim_pid_value < 1 or lim_pid_value > MAX_PROCESS_PID then
            give back no
        end
        if lim_pid_value is not current_pid() then
            give back no
        end
        if not is_text(lim_lock.host) or lim_lock.host is "" then
            give back no
        end
        if to_text(lim_lock.host) is not current_host() then
            give back no
        end
        if lim_lock.start_time is not nothing then
            if not is_text(lim_lock.start_time) or lim_lock.start_time is "" then
                give back no
            end
            set lim_current_start to current_process_start_time()
            if lim_current_start is not "" and lim_current_start is not lim_lock.start_time then
                give back no
            end
        end
        give back yes
    end

    to lock_inspect(li_store, li_options)
        set li_options_check to option_record_validate(li_options, ["stale_seconds", "force", "owner", "note"], "lock")
        if li_options_check.ok is no then
            give back {ok: no, locked: no, stale: no, lock: nothing, code: "invalid_argument", message: li_options_check.message}
        end
        set li_loaded to lock_load(li_store)
        if li_loaded.ok is no then
            give back {ok: no, locked: no, stale: no, lock: nothing, code: li_loaded.code, message: li_loaded.message}
        end
        set li_seconds to option_get(li_options, "stale_seconds", DEFAULT_LOCK_STALE_SECONDS)
        if valid_nonnegative_integer(li_seconds, 315360000) is no then
            give back {ok: no, locked: li_loaded.locked, stale: no, lock: li_loaded.lock, malformed: li_loaded.malformed, code: "invalid_argument", message: "stale_seconds must be a finite non-negative integer number of seconds."}
        end
        if li_seconds < MIN_LOCK_STALE_SECONDS then
            give back {ok: no, locked: li_loaded.locked, stale: no, lock: li_loaded.lock, malformed: li_loaded.malformed, code: "invalid_argument", message: "stale_seconds must be at least 1 second."}
        end
        set li_force to option_bool(li_options, "force", no)
        if li_force.ok is no then
            give back {ok: no, locked: li_loaded.locked, stale: no, lock: li_loaded.lock, malformed: li_loaded.malformed, code: "invalid_argument", message: li_force.message}
        end
        if li_loaded.locked is no then
            give back {ok: yes, locked: no, stale: no, lock: nothing, code: "", message: ""}
        end
        set li_stale to lock_is_stale(li_loaded.lock, floor(li_seconds))
        give back {ok: yes, locked: yes, stale: li_stale, lock: li_loaded.lock, malformed: li_loaded.malformed, code: "", message: ""}
    end

    to lock_guard(lg_store, lg_options)
        set lg_options_check to option_record_validate(lg_options, ["stale_seconds", "force", "owner", "note"], "lock")
        if lg_options_check.ok is no then
            give back {ok: no, code: "invalid_argument", lock: nothing, message: lg_options_check.message}
        end
        set lg_inspected to lock_inspect(lg_store, lg_options)
        if lg_inspected.ok is no then
            set lg_code to "lock_read_failed"
            if lg_inspected.code is not "" then
                set lg_code to lg_inspected.code
            end
            give back {ok: no, code: lg_code, lock: lg_inspected.lock, message: lg_inspected.message}
        end
        if lg_inspected.locked is no then
            give back {ok: yes, code: "", lock: nothing, message: ""}
        end
        if lg_inspected.malformed is yes then
            give back {ok: no, code: "lock_contention", lock: lg_inspected.lock, message: "Repository lock file is malformed; remove it only after confirming no writer is active."}
        end
        set lg_owner to to_text(option_get(lg_options, "owner", current_owner()))
        set lg_pid to 0
        if lg_inspected.lock.pid is not nothing and finite_integer(lg_inspected.lock.pid) is yes then
            set lg_pid to floor(lg_inspected.lock.pid)
        end
        set lg_lock_owner to ""
        if lg_inspected.lock.owner is not nothing then
            set lg_lock_owner to to_text(lg_inspected.lock.owner)
        end
        set lg_force_check to option_bool(lg_options, "force", no)
        if lg_force_check.ok is no then
            give back {ok: no, code: "invalid_argument", lock: lg_inspected.lock, message: lg_force_check.message}
        end
        if lg_force_check.value is yes then
            give back {ok: yes, code: "", lock: lg_inspected.lock, message: ""}
        end
        if lg_inspected.stale is yes then
            give back {ok: yes, code: "", lock: lg_inspected.lock, stale: yes, message: ""}
        end
        if lock_is_mine(lg_inspected.lock, lg_owner) is yes then
            give back {ok: yes, code: "", lock: lg_inspected.lock, message: ""}
        end
        give back {ok: no, code: "lock_contention", lock: lg_inspected.lock, message: "Repository is locked by " + lg_lock_owner + " (pid " + to_text(lg_pid) + "); retry after the holder finishes or remove a stale lock."}
    end

    to lock_release(lr_store, lr_token)
        set lr_loaded to lock_load(lr_store)
        if lr_loaded.ok is no then
            give back {ok: no, code: "lock_read_failed", released: no, message: lr_loaded.message}
        end
        if lr_loaded.locked is no then
            give back {ok: yes, code: "", released: no, message: ""}
        end
        if not is_text(lr_token) or lr_token is "" then
            give back {ok: no, code: "lock_contention", released: no, message: "A non-empty lock token is required to release a lock."}
        end
        if lr_loaded.malformed is yes or not is_record(lr_loaded.lock) then
            give back {ok: no, code: "lock_contention", released: no, message: "Lock has no token; use lock_force_release only after confirming no writer is active."}
        end
        if lr_loaded.lock.token is nothing or not is_text(lr_loaded.lock.token) or lr_loaded.lock.token is "" then
            give back {ok: no, code: "lock_contention", released: no, message: "Lock has no token; use lock_force_release only after confirming no writer is active."}
        end
        if secure_text_equal(lr_loaded.lock.token, lr_token) is no then
            give back {ok: no, code: "lock_contention", released: no, message: "Refusing to release a lock held by another writer."}
        end
        // Serialize release with lock reclamation using the same exclusive
        // token-keyed guard.  Re-check the token while holding the guard and
        // only then delete the lock, so a stale/forced reclaim that replaced
        // LOCK_KEY cannot make the old holder erase the new owner's lock.
        set lr_guard_key to LOCK_KEY + ".pending-" + slice_hex(hash.sha256("app-restic:lock-reclaim:" + lr_token), 0, 8)
        set lr_remote_ok to yes
        set lr_remote_msg to ""
        set lr_guard to store_put_exclusive(lr_store, lr_guard_key, "release:" + lr_token)
        if result_locally_failed(lr_guard) then
            give back {ok: no, code: "lock_contention", released: no, message: "Cannot acquire token-guarded lock release claim; another writer may be reclaiming the lock. " + lr_guard.message}
        end
        if lr_guard.remote_ok is no then
            set lr_remote_ok to no
            set lr_remote_msg to lr_guard.message
        end
        set lr_recheck to lock_load(lr_store)
        if lr_recheck.ok is no then
            set lr_guard_cleanup to store_delete(lr_store, lr_guard_key)
            give back {ok: no, code: "lock_release_failed", released: no, message: lr_recheck.message}
        end
        if lr_recheck.locked is no then
            set lr_guard_cleanup to store_delete(lr_store, lr_guard_key)
            if result_locally_failed(lr_guard_cleanup) then
                give back {ok: no, code: "lock_release_failed", released: no, message: "Lock was already released but reclaim guard cleanup failed: " + lr_guard_cleanup.message}
            end
            if lr_guard_cleanup.remote_ok is no then
                set lr_remote_ok to no
                set lr_remote_msg to lr_guard_cleanup.message
            end
            if lr_remote_ok is no then
                give back {ok: no, partial: yes, local_ok: yes, code: "", released: no, remote_ok: no, degraded: yes, message: "Remote lock cleanup failed; local mirror updated. " + lr_remote_msg}
            end
            give back {ok: yes, code: "", released: no, message: ""}
        end
        if lr_recheck.malformed is yes or not is_record(lr_recheck.lock) then
            set lr_guard_cleanup to store_delete(lr_store, lr_guard_key)
            give back {ok: no, code: "lock_contention", released: no, message: "Lock became malformed during release; use lock_force_release only after confirming no writer is active."}
        end
        if lr_recheck.lock.token is nothing or not is_text(lr_recheck.lock.token) or secure_text_equal(lr_recheck.lock.token, lr_token) is no then
            set lr_guard_cleanup to store_delete(lr_store, lr_guard_key)
            give back {ok: no, code: "lock_contention", released: no, message: "Lock changed to another writer during release."}
        end
        set lr_deleted to store_delete(lr_store, LOCK_KEY)
        set lr_guard_cleanup to store_delete(lr_store, lr_guard_key)
        if result_locally_failed(lr_deleted) then
            give back {ok: no, code: "lock_release_failed", released: no, message: lr_deleted.message}
        end
        if lr_deleted.remote_ok is no then
            set lr_remote_ok to no
            set lr_remote_msg to lr_deleted.message
        end
        if result_locally_failed(lr_guard_cleanup) then
            give back {ok: no, code: "lock_release_failed", released: yes, message: "Lock released but reclaim guard cleanup failed: " + lr_guard_cleanup.message}
        end
        if lr_guard_cleanup.remote_ok is no then
            set lr_remote_ok to no
            set lr_remote_msg to lr_guard_cleanup.message
        end
        if lr_remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, code: "", released: yes, remote_ok: no, degraded: yes, message: "Remote lock delete failed; local mirror updated. " + lr_remote_msg}
        end
        give back {ok: yes, code: "", released: yes, message: ""}
    end

    to lock_acquire_with_token(la_store, la_options, la_supplied_token)
        set la_options_check to option_record_validate(la_options, ["stale_seconds", "force", "owner", "note"], "lock")
        if la_options_check.ok is no then
            give back {ok: no, code: "invalid_argument", lock: nothing, message: la_options_check.message}
        end
        if not is_record(la_store) then
            give back {ok: no, code: "invalid_argument", lock: nothing, message: "Repository store is malformed."}
        end
        if la_store.kind is "remote" then
            if la_store.mirror is nothing then
                give back {ok: no, code: "lock_write_failed", lock: nothing, message: "Remote store does not support atomic conditional lock acquisition; refusing lock."}
            end
        end
        if not is_text(la_supplied_token) then
            give back {ok: no, code: "csprng_unavailable", lock: nothing, message: "Cannot generate a valid lock token from the OS CSPRNG; refusing to acquire the repository lock."}
        end
        if la_supplied_token is "" or length(la_supplied_token) > 128 or is_hex_text(la_supplied_token, 32) is no then
            give back {ok: no, code: "csprng_unavailable", lock: nothing, message: "Cannot generate a valid lock token from the OS CSPRNG; refusing to acquire the repository lock."}
        end
        set la_force_check to option_bool(la_options, "force", no)
        if la_force_check.ok is no then
            give back {ok: no, code: "invalid_argument", lock: nothing, message: la_force_check.message}
        end
        set la_force to la_force_check.value
        set la_owner_option to option_get(la_options, "owner", current_owner())
        if not is_text(la_owner_option) then
            give back {ok: no, code: "invalid_argument", lock: nothing, message: "Lock owner must be text."}
        end
        set la_note_option to option_get(la_options, "note", "")
        if not is_text(la_note_option) then
            give back {ok: no, code: "invalid_argument", lock: nothing, message: "Lock note must be text."}
        end
        set la_inspected to lock_inspect(la_store, la_options)
        if la_inspected.ok is no then
            set la_code to "lock_read_failed"
            if la_inspected.code is not "" then
                set la_code to la_inspected.code
            end
            give back {ok: no, code: la_code, lock: la_inspected.lock, message: la_inspected.message}
        end
        if la_inspected.locked is yes then
            if la_inspected.malformed is yes then
                give back {ok: no, code: "lock_contention", lock: la_inspected.lock, message: "Repository lock file is malformed; remove it only after confirming no writer is active."}
            end
            set la_owner to la_owner_option
            set la_pid to 0
            if la_inspected.lock.pid is not nothing and finite_integer(la_inspected.lock.pid) is yes then
                set la_pid to floor(la_inspected.lock.pid)
            end
            set la_lock_owner to ""
            if la_inspected.lock.owner is not nothing then
                set la_lock_owner to to_text(la_inspected.lock.owner)
            end
            set la_mine to lock_is_mine(la_inspected.lock, la_owner)
            if la_inspected.stale is no and la_mine is no and la_force is not yes then
                give back {ok: no, code: "lock_contention", lock: la_inspected.lock, message: "Repository is locked by " + la_lock_owner + " (pid " + to_text(la_pid) + "); retry after the holder finishes or remove a stale lock."}
            end
            if la_mine is yes and la_inspected.lock.token is not nothing then
                give back {ok: yes, code: "", token: la_inspected.lock.token, lock: la_inspected.lock, stolen: no, message: ""}
            end
        end
        set la_remote_ok to yes
        set la_remote_msg to ""
        set la_token to la_supplied_token
        set la_record to {version: FORMAT_VERSION, owner: la_owner_option, pid: current_pid(), host: current_host(), time: time.now().seconds, token: la_token, note: la_note_option, start_time: current_process_start_time()}
        if valid_lock_record(la_record) is no then
            give back {ok: no, code: "invalid_argument", lock: nothing, message: "Lock owner or note is malformed (single-line bounded text without control characters)."}
        end
        if la_inspected.locked is yes then
            // Serialize stale/forced lock replacement with an exclusive
            // reclaim guard keyed by the observed token. Concurrent reclaimers
            // share the same guard, and no delete happens before the guard is
            // held. The lock is re-inspected after acquiring the guard so a
            // newly acquired lock is never deleted by mistake.
            set la_expected_token to ""
            if is_record(la_inspected.lock) then
                if la_inspected.lock.token is not nothing then
                    set la_expected_token to to_text(la_inspected.lock.token)
                end
            end
            set la_guard_key to LOCK_KEY + ".pending-" + slice_hex(hash.sha256("app-restic:lock-reclaim:" + la_expected_token), 0, 8)
            set la_guard to store_put_exclusive(la_store, la_guard_key, la_token)
            if result_locally_failed(la_guard) then
                set la_guard_retry to lock_inspect(la_store, la_options)
                if la_guard_retry.locked is yes then
                    give back {ok: no, code: "lock_contention", lock: la_guard_retry.lock, message: "Another writer acquired the repository lock concurrently."}
                end
                give back {ok: no, code: "lock_write_failed", lock: la_record, message: la_guard.message}
            end
            if la_guard.remote_ok is no then
                set la_remote_ok to no
                set la_remote_msg to la_guard.message
            end
            set la_recheck to lock_inspect(la_store, la_options)
            set la_abort_guard to no
            if la_recheck.locked is yes then
                if la_recheck.malformed is yes then
                    set la_abort_guard to yes
                else if is_record(la_recheck.lock) is no then
                    set la_abort_guard to yes
                else if la_recheck.lock.token is nothing then
                    set la_abort_guard to yes
                else if secure_text_equal(to_text(la_recheck.lock.token), la_expected_token) is no then
                    set la_abort_guard to yes
                else if la_recheck.stale is no and la_force is not yes then
                    set la_abort_guard to yes
                end
            end
            if la_abort_guard is yes then
                set la_guard_cleanup to store_delete(la_store, la_guard_key)
                give back {ok: no, code: "lock_contention", lock: la_recheck.lock, message: "Another writer acquired the repository lock concurrently."}
            end
            if la_recheck.locked is yes then
                set la_removed to store_delete(la_store, LOCK_KEY)
                if result_locally_failed(la_removed) then
                    set la_guard_cleanup to store_delete(la_store, la_guard_key)
                    give back {ok: no, code: "lock_write_failed", lock: la_record, message: la_removed.message}
                end
                if la_removed.remote_ok is no then
                    set la_remote_ok to no
                    set la_remote_msg to la_removed.message
                end
            end
            set la_written to store_put_exclusive(la_store, LOCK_KEY, json.stringify(la_record))
            if result_locally_failed(la_written) then
                set la_guard_cleanup to store_delete(la_store, la_guard_key)
                set la_retry_inspect to lock_inspect(la_store, la_options)
                if la_retry_inspect.locked is yes then
                    give back {ok: no, code: "lock_contention", lock: la_retry_inspect.lock, message: "Another writer acquired the repository lock concurrently."}
                end
                give back {ok: no, code: "lock_write_failed", lock: la_record, message: la_written.message}
            end
            if la_written.remote_ok is no then
                set la_remote_ok to no
                set la_remote_msg to la_written.message
            end
            set la_guard_deleted to store_delete(la_store, la_guard_key)
            if result_locally_failed(la_guard_deleted) then
                set la_rollback to lock_release(la_store, la_token)
                give back {ok: no, code: "lock_write_failed", lock: la_record, message: "Lock acquired but reclaim guard cleanup failed: " + la_guard_deleted.message}
            end
            if la_guard_deleted.remote_ok is no then
                set la_remote_ok to no
                set la_remote_msg to la_guard_deleted.message
            end
        else
            set la_written to store_put_exclusive(la_store, LOCK_KEY, json.stringify(la_record))
            if result_locally_failed(la_written) then
                set la_retry_inspect to lock_inspect(la_store, la_options)
                if la_retry_inspect.locked is yes then
                    give back {ok: no, code: "lock_contention", lock: la_retry_inspect.lock, message: "Another writer acquired the repository lock concurrently."}
                end
                give back {ok: no, code: "lock_write_failed", lock: la_record, message: la_written.message}
            end
            if la_written.remote_ok is no then
                set la_remote_ok to no
                set la_remote_msg to la_written.message
            end
        end
        set la_verify to lock_load(la_store)
        set la_verify_ok to yes
        if la_verify.locked is no or la_verify.malformed is yes then
            set la_verify_ok to no
        else if is_record(la_verify.lock) is no then
            set la_verify_ok to no
        else if la_verify.lock.token is nothing then
            set la_verify_ok to no
        else if secure_text_equal(to_text(la_verify.lock.token), la_token) is no then
            set la_verify_ok to no
        end
        if la_verify_ok is no then
            give back {ok: no, code: "lock_contention", lock: la_verify.lock, message: "Another writer acquired the repository lock concurrently."}
        end
        if la_remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, code: "", token: la_token, lock: la_record, stolen: la_inspected.locked, remote_ok: no, degraded: yes, message: "Remote lock write failed; local mirror updated. " + la_remote_msg}
        end
        give back {ok: yes, code: "", token: la_token, lock: la_record, stolen: la_inspected.locked, message: ""}
    end

    to lock_acquire(la_store, la_options)
        set la_generated_token to random_hex(32)
        give back lock_acquire_with_token(la_store, la_options, la_generated_token)
    end

    to lock_force_release(lfr_store)
        set lfr_deleted to store_delete(lfr_store, LOCK_KEY)
        give back lfr_deleted
    end

    // Acquire a lock unless this process already owns it.  Mutating operations
    // use this so direct API callers get real mutual exclusion, while callers
    // that already hold the lock (for example the CLI) keep their outer lock.
    to lock_enter(le_store, le_options)
        set le_options_check to option_record_validate(le_options, ["stale_seconds", "force", "owner", "note"], "lock")
        if le_options_check.ok is no then
            give back {ok: no, acquired: no, token: "", lock: nothing, code: "invalid_argument", message: le_options_check.message}
        end
        set le_owner to to_text(option_get(le_options, "owner", current_owner()))
        set le_inspected to lock_inspect(le_store, le_options)
        if le_inspected.ok is no then
            set le_code to "lock_read_failed"
            if le_inspected.code is not "" then
                set le_code to le_inspected.code
            end
            give back {ok: no, acquired: no, token: "", lock: le_inspected.lock, code: le_code, message: le_inspected.message}
        end
        if le_inspected.locked is yes and le_inspected.malformed is no then
            if lock_is_mine(le_inspected.lock, le_owner) is yes then
                set le_token to ""
                if le_inspected.lock.token is not nothing then
                    set le_token to to_text(le_inspected.lock.token)
                end
                give back {ok: yes, acquired: no, token: le_token, lock: le_inspected.lock, code: "", message: ""}
            end
        end
        set le_acquired to lock_acquire(le_store, le_options)
        if result_locally_failed(le_acquired) then
            give back {ok: no, acquired: no, token: "", lock: le_acquired.lock, code: le_acquired.code, message: le_acquired.message}
        end
        if le_acquired.remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, acquired: yes, token: le_acquired.token, lock: le_acquired.lock, code: "", remote_ok: no, degraded: yes, message: le_acquired.message}
        end
        give back {ok: yes, acquired: yes, token: le_acquired.token, lock: le_acquired.lock, code: "", message: ""}
    end

    to merge_degraded(md_result, md_remote_msg)
        if not is_record(md_result) then
            give back md_result
        end
        if result_locally_failed(md_result) then
            give back md_result
        end
        if md_remote_msg is nothing then
            give back md_result
        end
        if is_text(md_remote_msg) and md_remote_msg is "" then
            give back md_result
        end
        set md_result.ok to no
        set md_result.partial to yes
        set md_result.local_ok to yes
        set md_result.remote_ok to no
        set md_result.degraded to yes
        if is_text(md_result.message) and md_result.message is not "" then
            set md_result.message to md_result.message + " " + md_remote_msg
        else
            set md_result.message to md_remote_msg
        end
        give back md_result
    end

    to lock_leave(ll_store, ll_entry)
        if ll_entry is nothing then
            give back {ok: yes, code: "", message: ""}
        end
        if ll_entry.acquired is not yes then
            give back {ok: yes, code: "", message: ""}
        end
        give back lock_release(ll_store, ll_entry.token)
    end

    to commit_remote_degraded(cm_results, cm_has_remote_failure)
        // helper is intentionally small; callers inspect remote_ok inline
        give back cm_has_remote_failure
    end

    to commit_index_retire_unlocked(ci_repo, ci_retired_pack_ids)
        if not is_record(ci_repo) then
            give back {ok: no, code: "invalid_argument", message: "Repository record is malformed."}
        end
        if not is_record(ci_repo.store) then
            give back {ok: no, code: "invalid_argument", message: "Repository record is malformed."}
        end
        if valid_master_hex(ci_repo.master_key) is no then
            give back {ok: no, code: "key_invalid", message: "Repository master key is malformed."}
        end
        set ci_retired_map to collections.defaultdict(no)
        if is_list(ci_retired_pack_ids) then
            for each ci_retired_id in ci_retired_pack_ids
                if is_text(ci_retired_id) then
                    set ci_retired_map to collections.put(ci_retired_map, ci_retired_id, yes)
                end
            end
        end
        set ci_attempt to 0
        set ci_remote_ok to yes
        set ci_remote_msg to ""
        while ci_attempt < 3
            set ci_disk_loaded to load_index(ci_repo)
            if ci_disk_loaded.ok is no then
                give back {ok: no, code: ci_disk_loaded.code, message: ci_disk_loaded.message}
            end
            set ci_disk_chunks to index_payload(ci_disk_loaded.index).chunks
            set ci_disk_packs to index_packs(ci_disk_loaded.index)
            set ci_disk_gen to index_generation(ci_disk_loaded.index)
            set ci_memory_packs to index_packs(ci_repo.index)
            set ci_memory_pack_ids to collections.defaultdict(no)
            for each ci_memory_pack in ci_memory_packs
                set ci_memory_pack_ids to collections.put(ci_memory_pack_ids, ci_memory_pack.id, yes)
            end
            set ci_kept_disk_packs to []
            for each ci_disk_pack in ci_disk_packs
                if collections.get(ci_retired_map, ci_disk_pack.id).value is yes and collections.get(ci_memory_pack_ids, ci_disk_pack.id).value is no then
                    // Retire invalid pack records from the committed index
                    // unless this backup rebuilt a valid replacement with the
                    // same deterministic id.
                else
                    append("ci_kept_disk_packs", ci_disk_pack)
                end
            end
            // Backup may have verified and repaired an existing chunk record
            // (for example a stale size); let the validated memory record
            // override the disk record while preserving disk-only chunks.
            set ci_merged_chunks to merge_records_by_id_prefer_right(ci_disk_chunks, index_payload(ci_repo.index).chunks)
            set ci_merged_packs to merge_records_by_id(ci_kept_disk_packs, ci_memory_packs)
            if length(ci_merged_chunks) > MAX_INDEX_ENTRIES or length(ci_merged_packs) > MAX_INDEX_ENTRIES then
                give back {ok: no, code: "index_too_large", message: "Repository index would exceed the maximum entry count."}
            end
            set ci_mem_gen to index_generation(ci_repo.index)
            set ci_generation to ci_mem_gen
            if ci_disk_gen > ci_generation then
                set ci_generation to ci_disk_gen
            end
            set ci_base to {version: FORMAT_VERSION, generation: ci_generation + 1, chunks: ci_merged_chunks, packs: ci_merged_packs}
            set ci_norm to index_with_mac(ci_base, ci_repo.master_key)
            set ci_problem to index_write_problem(ci_norm)
            if ci_problem is not "" then
                give back {ok: no, code: "index_too_large", message: ci_problem}
            end
            set ci_text to json.stringify(ci_norm)
            set ci_pending to store_put_atomic(ci_repo.store, INDEX_PENDING_KEY, ci_text)
            if result_locally_failed(ci_pending) then
                give back {ok: no, code: "index_write_failed", message: ci_pending.message}
            end
            if ci_pending.remote_ok is no then
                set ci_remote_ok to no
                set ci_remote_msg to ci_pending.message
            end
            set ci_written to store_put_atomic(ci_repo.store, INDEX_KEY, ci_text)
            if result_locally_failed(ci_written) then
                set ci_cleanup to store_delete(ci_repo.store, INDEX_PENDING_KEY)
                if result_locally_failed(ci_cleanup) then
                    give back {ok: no, code: "index_write_failed", message: ci_written.message + " Pending journal cleanup also failed: " + ci_cleanup.message}
                end
                give back {ok: no, code: "index_write_failed", message: ci_written.message}
            end
            if ci_written.remote_ok is no then
                set ci_remote_ok to no
                set ci_remote_msg to ci_written.message
            end
            set ci_readback to store_get(ci_repo.store, INDEX_KEY)
            if ci_readback.ok is yes and ci_readback.found is yes and ci_readback.text is ci_text then
                set ci_repo.index to ci_norm
                set ci_repo.index_base_generation to ci_norm.generation
                set ci_repo.index_base_checksum to index_digest(ci_norm)
                set ci_base_updated to update_repo_base(ci_repo, "index", index_digest(ci_norm))
                set ci_deleted to store_delete(ci_repo.store, INDEX_PENDING_KEY)
                if result_locally_failed(ci_deleted) then
                    give back {ok: no, code: "index_pending_delete_failed", message: "Index committed but pending journal cleanup failed: " + ci_deleted.message}
                end
                if ci_deleted.remote_ok is no then
                    set ci_remote_ok to no
                    set ci_remote_msg to ci_deleted.message
                end
                if ci_remote_ok is no then
                    give back {ok: no, partial: yes, local_ok: yes, generation: ci_norm.generation, code: "", repo: ci_repo, index: ci_norm, checksum: index_digest(ci_norm), remote_ok: no, degraded: yes, message: "Remote write failed; local mirror updated. " + ci_remote_msg}
                end
                give back {ok: yes, generation: ci_norm.generation, code: "", repo: ci_repo, index: ci_norm, checksum: index_digest(ci_norm), remote_ok: yes, message: ""}
            end
            set ci_conflict_cleanup to store_delete(ci_repo.store, INDEX_PENDING_KEY)
            if result_locally_failed(ci_conflict_cleanup) then
                give back {ok: no, code: "index_pending_delete_failed", message: "Concurrent index write detected and pending journal cleanup failed: " + ci_conflict_cleanup.message}
            end
            set ci_attempt to ci_attempt + 1
        end
        give back {ok: no, code: "index_conflict", message: "Repository index changed concurrently and could not be merged safely."}
    end

    to commit_index_exact_unlocked(cix_repo)
        if not is_record(cix_repo) then
            give back {ok: no, code: "invalid_argument", message: "Repository record is malformed."}
        end
        if not is_record(cix_repo.store) then
            give back {ok: no, code: "invalid_argument", message: "Repository record is malformed."}
        end
        if valid_master_hex(cix_repo.master_key) is no then
            give back {ok: no, code: "key_invalid", message: "Repository master key is malformed."}
        end
        set cix_norm to index_with_mac(cix_repo.index, cix_repo.master_key)
        set cix_problem to index_write_problem(cix_norm)
        if cix_problem is not "" then
            give back {ok: no, code: "index_too_large", message: cix_problem}
        end
        if is_text(cix_repo.index_base_checksum) or (is_record(cix_repo) and is_text(cix_repo._base_id)) then
            set cix_expected to expected_repo_base(cix_repo, "index", cix_repo.index_base_checksum)
            if cix_expected is not "" then
                set cix_disk to load_index(cix_repo)
                if cix_disk.ok is no then
                    give back {ok: no, code: "index_conflict", message: "Repository index changed or disappeared concurrently; refusing stale exact commit."}
                end
                if index_digest(cix_disk.index) is not cix_expected then
                    give back {ok: no, code: "index_conflict", message: "Repository index changed concurrently; refusing stale exact commit."}
                end
            end
        end
        set cix_text to json.stringify(cix_norm)
        set cix_pending to store_put_atomic(cix_repo.store, INDEX_PENDING_KEY, cix_text)
        if result_locally_failed(cix_pending) then
            give back {ok: no, code: "index_write_failed", message: cix_pending.message}
        end
        set cix_remote_ok to yes
        set cix_remote_msg to ""
        if cix_pending.remote_ok is no then
            set cix_remote_ok to no
            set cix_remote_msg to cix_pending.message
        end
        set cix_written to store_put_atomic(cix_repo.store, INDEX_KEY, cix_text)
        if result_locally_failed(cix_written) then
            set cix_cleanup to store_delete(cix_repo.store, INDEX_PENDING_KEY)
            if result_locally_failed(cix_cleanup) then
                give back {ok: no, code: "index_write_failed", message: cix_written.message + " Pending journal cleanup also failed: " + cix_cleanup.message}
            end
            give back {ok: no, code: "index_write_failed", message: cix_written.message}
        end
        if cix_written.remote_ok is no then
            set cix_remote_ok to no
            set cix_remote_msg to cix_written.message
        end
        set cix_readback to store_get(cix_repo.store, INDEX_KEY)
        if cix_readback.ok is no or cix_readback.found is no or cix_readback.text is not cix_text then
            set cix_conflict_cleanup to store_delete(cix_repo.store, INDEX_PENDING_KEY)
            if result_locally_failed(cix_conflict_cleanup) then
                give back {ok: no, code: "index_pending_delete_failed", message: "Concurrent index write detected and pending journal cleanup failed: " + cix_conflict_cleanup.message}
            end
            give back {ok: no, code: "index_conflict", message: "Repository index changed concurrently during exact commit."}
        end
        set cix_repo.index to cix_norm
        set cix_repo.index_base_generation to cix_norm.generation
        set cix_repo.index_base_checksum to index_digest(cix_norm)
        set cix_base_updated to update_repo_base(cix_repo, "index", index_digest(cix_norm))
        set cix_deleted to store_delete(cix_repo.store, INDEX_PENDING_KEY)
        if result_locally_failed(cix_deleted) then
            give back {ok: no, code: "index_pending_delete_failed", message: "Index committed but pending journal cleanup failed: " + cix_deleted.message}
        end
        if cix_deleted.remote_ok is no then
            set cix_remote_ok to no
            set cix_remote_msg to cix_deleted.message
        end
        if cix_remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, generation: cix_norm.generation, code: "", repo: cix_repo, index: cix_norm, checksum: index_digest(cix_norm), remote_ok: no, degraded: yes, message: "Remote write failed; local mirror updated. " + cix_remote_msg}
        end
        give back {ok: yes, generation: cix_norm.generation, code: "", repo: cix_repo, index: cix_norm, checksum: index_digest(cix_norm), remote_ok: yes, message: ""}
    end

    to commit_snapshots_exact_unlocked(csx_repo)
        if not is_record(csx_repo) then
            give back {ok: no, code: "invalid_argument", message: "Repository record is malformed."}
        end
        if not is_record(csx_repo.store) then
            give back {ok: no, code: "invalid_argument", message: "Repository record is malformed."}
        end
        if valid_master_hex(csx_repo.master_key) is no then
            give back {ok: no, code: "key_invalid", message: "Repository master key is malformed."}
        end
        set csx_ids to []
        if is_record(csx_repo.snapshots) then
            if is_list(csx_repo.snapshots.ids) then
                set csx_ids to csx_repo.snapshots.ids
            end
        end
        set csx_norm to snapshots_with_mac(csx_ids, csx_repo.master_key)
        set csx_problem to snapshots_write_problem(csx_norm)
        if csx_problem is not "" then
            give back {ok: no, code: "snapshots_too_large", message: csx_problem}
        end
        if is_text(csx_repo.snapshots_base_checksum) or (is_record(csx_repo) and is_text(csx_repo._base_id)) then
            set csx_expected to expected_repo_base(csx_repo, "snapshots", csx_repo.snapshots_base_checksum)
            if csx_expected is not "" then
                set csx_disk to load_snapshots(csx_repo)
                if csx_disk.ok is no then
                    give back {ok: no, code: "snapshots_conflict", message: "Snapshot list changed or disappeared concurrently; refusing stale exact commit."}
                end
                if snapshots_digest(csx_disk.snapshots.ids) is not csx_expected then
                    give back {ok: no, code: "snapshots_conflict", message: "Snapshot list changed concurrently; refusing stale exact commit."}
                end
            end
        end
        set csx_text to json.stringify(csx_norm)
        set csx_pending to store_put_atomic(csx_repo.store, SNAPSHOTS_PENDING_KEY, csx_text)
        if result_locally_failed(csx_pending) then
            give back {ok: no, code: "snapshots_write_failed", message: csx_pending.message}
        end
        set csx_remote_ok to yes
        set csx_remote_msg to ""
        if csx_pending.remote_ok is no then
            set csx_remote_ok to no
            set csx_remote_msg to csx_pending.message
        end
        set csx_written to store_put_atomic(csx_repo.store, SNAPSHOTS_KEY, csx_text)
        if result_locally_failed(csx_written) then
            set csx_cleanup to store_delete(csx_repo.store, SNAPSHOTS_PENDING_KEY)
            if result_locally_failed(csx_cleanup) then
                give back {ok: no, code: "snapshots_write_failed", message: csx_written.message + " Pending journal cleanup also failed: " + csx_cleanup.message}
            end
            give back {ok: no, code: "snapshots_write_failed", message: csx_written.message}
        end
        if csx_written.remote_ok is no then
            set csx_remote_ok to no
            set csx_remote_msg to csx_written.message
        end
        set csx_readback to store_get(csx_repo.store, SNAPSHOTS_KEY)
        if csx_readback.ok is no or csx_readback.found is no or csx_readback.text is not csx_text then
            set csx_conflict_cleanup to store_delete(csx_repo.store, SNAPSHOTS_PENDING_KEY)
            if result_locally_failed(csx_conflict_cleanup) then
                give back {ok: no, code: "snapshots_pending_delete_failed", message: "Concurrent snapshot list write detected and pending journal cleanup failed: " + csx_conflict_cleanup.message}
            end
            give back {ok: no, code: "snapshots_conflict", message: "Snapshot list changed concurrently during exact commit."}
        end
        set csx_repo.snapshots to csx_norm
        set csx_repo.snapshots_base_checksum to snapshots_digest(csx_norm.ids)
        set csx_base_updated to update_repo_base(csx_repo, "snapshots", snapshots_digest(csx_norm.ids))
        set csx_deleted to store_delete(csx_repo.store, SNAPSHOTS_PENDING_KEY)
        if result_locally_failed(csx_deleted) then
            give back {ok: no, code: "snapshots_pending_delete_failed", message: "Snapshot list committed but pending journal cleanup failed: " + csx_deleted.message}
        end
        if csx_deleted.remote_ok is no then
            set csx_remote_ok to no
            set csx_remote_msg to csx_deleted.message
        end
        if csx_remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, code: "", repo: csx_repo, snapshots: csx_norm, checksum: snapshots_digest(csx_norm.ids), remote_ok: no, degraded: yes, message: "Remote write failed; local mirror updated. " + csx_remote_msg}
        end
        give back {ok: yes, code: "", repo: csx_repo, snapshots: csx_norm, checksum: snapshots_digest(csx_norm.ids), remote_ok: yes, message: ""}
    end

    to commit_snapshots_unlocked(cs_repo)
        if not is_record(cs_repo) or not is_record(cs_repo.store) then
            give back {ok: no, code: "invalid_argument", message: "Repository record is malformed."}
        end
        if valid_master_hex(cs_repo.master_key) is no then
            give back {ok: no, code: "key_invalid", message: "Repository master key is malformed."}
        end
        set cs_attempt to 0
        while cs_attempt < 3
            set cs_disk to load_snapshots(cs_repo)
            if cs_disk.ok is no then
                give back {ok: no, code: cs_disk.code, message: cs_disk.message}
            end
            set cs_disk_ids to cs_disk.snapshots.ids
            set cs_mem_ids to []
            if is_record(cs_repo.snapshots) and is_list(cs_repo.snapshots.ids) then
                set cs_mem_ids to cs_repo.snapshots.ids
            end
            set cs_merged_ids to []
            set cs_seen_ids to collections.defaultdict(no)
            for each cs_id in cs_disk_ids
                if is_valid_id(cs_id) then
                    if collections.get(cs_seen_ids, cs_id).value is no then
                        append("cs_merged_ids", cs_id)
                        set cs_seen_ids to collections.put(cs_seen_ids, cs_id, yes)
                    end
                end
            end
            for each cs_id in cs_mem_ids
                if is_valid_id(cs_id) then
                    if collections.get(cs_seen_ids, cs_id).value is no then
                        append("cs_merged_ids", cs_id)
                        set cs_seen_ids to collections.put(cs_seen_ids, cs_id, yes)
                    end
                end
            end
            if length(cs_merged_ids) > MAX_SNAPSHOT_IDS then
                give back {ok: no, code: "snapshots_too_large", message: "Snapshot list would exceed the maximum entry count."}
            end
            set cs_norm to snapshots_with_mac(cs_merged_ids, cs_repo.master_key)
            set cs_problem to snapshots_write_problem(cs_norm)
            if cs_problem is not "" then
                give back {ok: no, code: "snapshots_too_large", message: cs_problem}
            end
            set cs_text to json.stringify(cs_norm)
            set cs_pending to store_put_atomic(cs_repo.store, SNAPSHOTS_PENDING_KEY, cs_text)
            if result_locally_failed(cs_pending) then
                give back {ok: no, code: "snapshots_write_failed", message: cs_pending.message}
            end
            set cs_remote_ok to yes
            set cs_remote_msg to ""
            if cs_pending.remote_ok is no then
                set cs_remote_ok to no
                set cs_remote_msg to cs_pending.message
            end
            set cs_written to store_put_atomic(cs_repo.store, SNAPSHOTS_KEY, cs_text)
            if result_locally_failed(cs_written) then
                set cs_cleanup to store_delete(cs_repo.store, SNAPSHOTS_PENDING_KEY)
                if result_locally_failed(cs_cleanup) then
                    give back {ok: no, code: "snapshots_write_failed", message: cs_written.message + " Pending journal cleanup also failed: " + cs_cleanup.message}
                end
                give back {ok: no, code: "snapshots_write_failed", message: cs_written.message}
            end
            if cs_written.remote_ok is no then
                set cs_remote_ok to no
                set cs_remote_msg to cs_written.message
            end
            set cs_readback to store_get(cs_repo.store, SNAPSHOTS_KEY)
            if cs_readback.ok is yes and cs_readback.found is yes and cs_readback.text is cs_text then
                set cs_repo.snapshots to cs_norm
                set cs_repo.snapshots_base_checksum to snapshots_digest(cs_norm.ids)
                set cs_base_updated to update_repo_base(cs_repo, "snapshots", snapshots_digest(cs_norm.ids))
                set cs_deleted to store_delete(cs_repo.store, SNAPSHOTS_PENDING_KEY)
                if result_locally_failed(cs_deleted) then
                    give back {ok: no, code: "snapshots_pending_delete_failed", message: "Snapshot list committed but pending journal cleanup failed: " + cs_deleted.message}
                end
                if cs_deleted.remote_ok is no then
                    set cs_remote_ok to no
                    set cs_remote_msg to cs_deleted.message
                end
                if cs_remote_ok is no then
                    give back {ok: no, partial: yes, local_ok: yes, code: "", repo: cs_repo, snapshots: cs_norm, checksum: snapshots_digest(cs_norm.ids), remote_ok: no, degraded: yes, message: "Remote write failed; local mirror updated. " + cs_remote_msg}
                end
                give back {ok: yes, code: "", repo: cs_repo, snapshots: cs_norm, checksum: snapshots_digest(cs_norm.ids), remote_ok: yes, message: ""}
            end
            set cs_conflict_cleanup to store_delete(cs_repo.store, SNAPSHOTS_PENDING_KEY)
            if result_locally_failed(cs_conflict_cleanup) then
                give back {ok: no, code: "snapshots_pending_delete_failed", message: "Concurrent snapshot list write detected and pending journal cleanup failed: " + cs_conflict_cleanup.message}
            end
            set cs_attempt to cs_attempt + 1
        end
        give back {ok: no, code: "snapshots_conflict", message: "Snapshot list changed concurrently and could not be merged safely."}
    end

    to commit_lock_begin(cl_repo)
        if not is_record(cl_repo) then
            give back {entry: nothing, result: nothing}
        end
        if not is_record(cl_repo.store) then
            give back {entry: nothing, result: nothing}
        end
        if valid_master_hex(cl_repo.master_key) is no then
            give back {entry: nothing, result: nothing}
        end
        set cl_owner to current_owner()
        if cl_repo._lock_owner is not nothing and is_text(cl_repo._lock_owner) then
            set cl_owner to cl_repo._lock_owner
        end
        set cl_entry to lock_enter(cl_repo.store, {owner: cl_owner, stale_seconds: DEFAULT_LOCK_STALE_SECONDS, force: no})
        if result_locally_failed(cl_entry) then
            set cl_code to "lock_contention"
            if cl_entry.code is not nothing and is_text(cl_entry.code) and cl_entry.code is not "" then
                set cl_code to cl_entry.code
            end
            give back {entry: nothing, result: {ok: no, code: cl_code, message: cl_entry.message}}
        end
        give back {entry: cl_entry, result: nothing}
    end

    to commit_lock_finish(cl_result, cl_store, cl_entry)
        if cl_entry is nothing then
            give back cl_result
        end
        if cl_entry.acquired is not yes then
            give back cl_result
        end
        set cl_release to lock_release(cl_store, cl_entry.token)
        if result_locally_failed(cl_release) then
            set cl_msg to "Repository lock release failed: " + cl_release.message
            if is_record(cl_result) and result_locally_failed(cl_result) then
                if is_text(cl_result.message) and cl_result.message is not "" then
                    set cl_result.message to cl_result.message + " " + cl_msg
                else
                    set cl_result.message to cl_msg
                end
                give back cl_result
            end
            if is_record(cl_result) and is_text(cl_result.message) and cl_result.message is not "" then
                set cl_msg to cl_result.message + " " + cl_msg
            end
            give back {ok: no, code: "lock_release_failed", message: cl_msg}
        end
        if cl_release.remote_ok is no and is_record(cl_result) then
            if result_locally_ok(cl_result) then
                set cl_result.ok to no
                set cl_result.partial to yes
                set cl_result.local_ok to yes
                set cl_result.remote_ok to no
                set cl_result.degraded to yes
                if is_text(cl_result.message) and cl_result.message is not "" then
                    set cl_result.message to cl_result.message + " " + cl_release.message
                else
                    set cl_result.message to cl_release.message
                end
            end
        end
        give back cl_result
    end

    to commit_index_retire(ci_repo, ci_retired_pack_ids)
        set ci_lock_begin to commit_lock_begin(ci_repo)
        if ci_lock_begin.result is not nothing then
            give back ci_lock_begin.result
        end
        set ci_result to commit_index_retire_unlocked(ci_repo, ci_retired_pack_ids)
        if ci_lock_begin.entry is nothing then
            give back ci_result
        end
        give back commit_lock_finish(ci_result, ci_repo.store, ci_lock_begin.entry)
    end

    to commit_index_exact(cix_repo)
        set cix_lock_begin to commit_lock_begin(cix_repo)
        if cix_lock_begin.result is not nothing then
            give back cix_lock_begin.result
        end
        set cix_result to commit_index_exact_unlocked(cix_repo)
        if cix_lock_begin.entry is nothing then
            give back cix_result
        end
        give back commit_lock_finish(cix_result, cix_repo.store, cix_lock_begin.entry)
    end

    to commit_snapshots_exact(csx_repo)
        set csx_lock_begin to commit_lock_begin(csx_repo)
        if csx_lock_begin.result is not nothing then
            give back csx_lock_begin.result
        end
        set csx_result to commit_snapshots_exact_unlocked(csx_repo)
        if csx_lock_begin.entry is nothing then
            give back csx_result
        end
        give back commit_lock_finish(csx_result, csx_repo.store, csx_lock_begin.entry)
    end

    to commit_snapshots(cs_repo)
        set cs_lock_begin to commit_lock_begin(cs_repo)
        if cs_lock_begin.result is not nothing then
            give back cs_lock_begin.result
        end
        set cs_result to commit_snapshots_unlocked(cs_repo)
        if cs_lock_begin.entry is nothing then
            give back cs_result
        end
        give back commit_lock_finish(cs_result, cs_repo.store, cs_lock_begin.entry)
    end

    to commit_index(ci_repo)
        give back commit_index_retire(ci_repo, [])
    end

    to save_index(si_repo)
        give back commit_index(si_repo)
    end

    to save_snapshots(ss_repo)
        give back commit_snapshots(ss_repo)
    end

    to open_repo_with_options(opr_store, opr_password, opr_options)
        set opr_options_check to option_record_validate(opr_options, ["unsafe_unaudited_crypto"], "open")
        if opr_options_check.ok is no then
            give back {ok: no, repo: nothing, code: "invalid_argument", message: opr_options_check.message}
        end
        set opr_read to store_get_capped(opr_store, CONFIG_KEY, MAX_CONFIG_BYTES)
        if opr_read.ok is no then
            give back {ok: no, repo: nothing, code: "config_unreadable", message: opr_read.message}
        end
        if opr_read.found is no then
            give back {ok: no, repo: nothing, code: "repo_missing", message: "Repository not found. Run init first."}
        end
        set opr_text_len to safe_text_byte_length_capped(opr_read.text, MAX_CONFIG_BYTES + 1)
        if opr_read.oversized is yes or (opr_text_len >= 0 and opr_text_len > MAX_CONFIG_BYTES) then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository config exceeds the maximum supported size."}
        end
        if opr_text_len < 0 then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository config is not valid UTF-8."}
        end
        set opr_config to nothing
        try
            set opr_config to json.parse(opr_read.text)
        catch opr_parse_error
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository config is not valid JSON."}
        end
        if not is_record(opr_config) then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository config is malformed."}
        end
        if opr_config.version is not FORMAT_VERSION or crypto_format_supported(opr_config.crypto_format) is no then
            give back {ok: no, repo: nothing, code: "repo_version", message: "Unsupported repository version or mismatched (version, crypto_format) pair."}
        end
        if valid_salt_hex(opr_config.salt) is no then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository salt is malformed."}
        end
        if finite_integer(opr_config.iterations) is no or opr_config.iterations < MIN_FIXTURE_ITERATIONS or opr_config.iterations > MAX_ITERATIONS then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository iterations are outside the supported range."}
        end
        if valid_sealed_token(opr_config.key) is no or valid_sealed_token(opr_config.check) is no then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository key material is malformed."}
        end
        if is_hex_text(opr_config.key_id, 32) is no then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository key id is missing or malformed."}
        end
        if is_hex_text(opr_config.mac, 64) is no then
            give back {ok: no, repo: nothing, code: "config_tampered", message: "Repository config authentication code is malformed."}
        end
        if opr_config.repo_id is not nothing and opr_config.repo_id is not "" and is_hex_text(opr_config.repo_id, 32) is no then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository id is malformed."}
        end
        if opr_config.iterations < MIN_PRODUCTION_ITERATIONS then
            // Production repositories must never accept a weak KDF floor from
            // attacker-controlled config. Weak-KDF fixtures are opened only
            // through AppResticTestFixture.open_repo_test.
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository iterations are below the production minimum."}
        end
        if crypto_unsafe_opt_in_enabled(opr_options) is no then
            set opr_crypto_blocked to crypto_require_audited_primitive()
            give back {ok: no, repo: nothing, code: opr_crypto_blocked.code, message: opr_crypto_blocked.message}
        end
        set opr_kek to derive_key(opr_password, opr_config.salt, opr_config.iterations)
        if opr_kek is "" then
            set opr_kek to drop_secret_reference_text(opr_kek)
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository key derivation parameters are invalid."}
        end
        set opr_opened to open_object(opr_kek, opr_config.key, "config:key")
        if opr_opened.ok is no then
            set opr_kek to drop_secret_reference_text(opr_kek)
            give back {ok: no, repo: nothing, code: "password_mismatch", message: "Wrong password or corrupted repository."}
        end
        set opr_check to open_object(opr_kek, opr_config.check, "config:check")
        set opr_kek to drop_secret_reference_text(opr_kek)
        if opr_check.ok is no or opr_check.value is not CHECK_PLAINTEXT then
            give back {ok: no, repo: nothing, code: "key_mismatch", message: "Repository key check failed (key mismatch or tampering)."}
        end
        if valid_master_hex(opr_opened.value) is no then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository master key is malformed."}
        end
        set opr_actual_key_id to slice_hex(hash.sha256("app-restic:key:" + opr_opened.value), 0, 32)
        if secure_text_equal_fixed(opr_actual_key_id, opr_config.key_id, 32) is no then
            give back {ok: no, repo: nothing, code: "key_mismatch", message: "Repository master key does not match config key id (key mismatch)."}
        end
        if secure_text_equal_fixed(opr_config.mac, config_mac(opr_config, opr_opened.value), 64) is no then
            give back {ok: no, repo: nothing, code: "config_tampered", message: "Repository config authentication code does not match its contents."}
        end
        set opr_chunker_checked to normalize_chunker(opr_config.chunker)
        if opr_chunker_checked.ok is no then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: opr_chunker_checked.message}
        end
        if chunker_pack_invariant_ok(opr_chunker_checked.chunker) is no then
            give back {ok: no, repo: nothing, code: "config_corrupt", message: "Repository chunker maximum cannot fit in a pack."}
        end
        set opr_config.chunker to opr_chunker_checked.chunker
        set opr_loaded_index to load_index({store: opr_store, config: opr_config, master_key: opr_opened.value, index: empty_index(), snapshots: empty_snapshots()})
        if opr_loaded_index.ok is no then
            give back {ok: no, repo: nothing, code: opr_loaded_index.code, message: opr_loaded_index.message}
        end
        set opr_loaded_snapshots to load_snapshots({store: opr_store, config: opr_config, master_key: opr_opened.value, index: opr_loaded_index.index, snapshots: empty_snapshots()})
        if opr_loaded_snapshots.ok is no then
            give back {ok: no, repo: nothing, code: opr_loaded_snapshots.code, message: opr_loaded_snapshots.message}
        end
        set opr_base_id to new_repo_base_token()
        if not is_text(opr_base_id) or opr_base_id is "" then
            give back {ok: no, repo: nothing, code: "csprng_unavailable", message: "Cannot generate repository handle token from the OS CSPRNG."}
        end
        set opr_repo to {store: opr_store, config: opr_config, master_key: opr_opened.value, index: opr_loaded_index.index, snapshots: opr_loaded_snapshots.snapshots, index_base_generation: index_generation(opr_loaded_index.index), index_base_checksum: index_digest(opr_loaded_index.index), snapshots_base_checksum: snapshots_digest(opr_loaded_snapshots.snapshots.ids), _base_id: opr_base_id}
        set opr_repo to register_repo_base(opr_repo, index_digest(opr_loaded_index.index), snapshots_digest(opr_loaded_snapshots.snapshots.ids))
        give back {ok: yes, repo: opr_repo, code: "", message: ""}
    end

    to open_repo(opr_store, opr_password)
        // Default production-facing entry point fails closed on the unaudited
        // bespoke crypto boundary. Callers with an explicit unsafe opt-in use
        // open_repo_with_options(..., {unsafe_unaudited_crypto: yes}).
        give back open_repo_with_options(opr_store, opr_password, {})
    end

    to remove_repo(rr_store)
        if not is_record(rr_store) then
            give back {ok: no, removed: 0, errors: ["Repository store is malformed."], message: "Repository store is malformed."}
        end
        set rr_listed to store_list(rr_store, "")
        if rr_listed.ok is no then
            store_close(rr_store)
            give back {ok: no, removed: 0, errors: [rr_listed.message], message: rr_listed.message}
        end
        set rr_removed to 0
        set rr_errors to []
        set rr_remote_ok to yes
        set rr_remote_msg to ""
        set rr_upload_meta_ids to collections.defaultdict(no)
        for each rr_meta_key in rr_listed.keys
            set rr_meta_base to rr_meta_key
            if is_repo_pending_key(rr_meta_key) is yes and is_repo_owned_key(rr_meta_key) is yes then
                if length(rr_meta_key) >= 18 then
                    if text.slice(rr_meta_key, length(rr_meta_key) - 17, 9) is ".pending-" then
                        set rr_meta_base to text.slice(rr_meta_key, 0, length(rr_meta_key) - 17)
                    end
                end
            end
            if starts_with(rr_meta_base, UPLOAD_META_PREFIX) then
                set rr_meta_id to text.slice(rr_meta_base, length(UPLOAD_META_PREFIX), length(rr_meta_base) - length(UPLOAD_META_PREFIX))
                if is_safe_component(rr_meta_id) then
                    set rr_upload_meta_ids to collections.put(rr_upload_meta_ids, rr_meta_id, yes)
                end
            end
        end
        for each rr_key in rr_listed.keys
            set rr_owned to is_repo_owned_key(rr_key)
            if rr_owned is yes then
                set rr_key_base to rr_key
                if is_repo_pending_key(rr_key) is yes and length(rr_key) >= 18 then
                    if text.slice(rr_key, length(rr_key) - 17, 9) is ".pending-" then
                        set rr_key_base to text.slice(rr_key, 0, length(rr_key) - 17)
                    end
                end
                if starts_with(rr_key_base, UPLOAD_PART_PREFIX) then
                    // Only remove upload parts associated with an upload
                    // journal present in this repository; otherwise an
                    // unrelated user file named upload-part-*-N survives.
                    set rr_part_rest to text.slice(rr_key_base, length(UPLOAD_PART_PREFIX), length(rr_key_base) - length(UPLOAD_PART_PREFIX))
                    set rr_part_sep to -1
                    set rr_part_i to 0
                    while rr_part_i < length(rr_part_rest)
                        if text.slice(rr_part_rest, rr_part_i, 1) is "-" then
                            set rr_part_sep to rr_part_i
                        end
                        set rr_part_i to rr_part_i + 1
                    end
                    if rr_part_sep <= 0 then
                        set rr_owned to no
                    else
                        set rr_part_id to text.slice(rr_part_rest, 0, rr_part_sep)
                        if collections.get(rr_upload_meta_ids, rr_part_id).value is no then
                            set rr_owned to no
                        end
                    end
                end
            end
            if rr_owned is yes then
                set rr_deleted to store_delete(rr_store, rr_key)
                if result_locally_ok(rr_deleted) and rr_deleted.removed is yes then
                    set rr_removed to rr_removed + 1
                end
                if result_locally_failed(rr_deleted) then
                    append("rr_errors", rr_deleted.message)
                else if rr_deleted.remote_ok is no then
                    set rr_remote_ok to no
                    set rr_remote_msg to rr_deleted.message
                end
            end
        end
        if length(rr_errors) > 0 then
            store_close(rr_store)
            give back {ok: no, removed: rr_removed, errors: rr_errors, message: join(rr_errors, " ")}
        end
        if rr_remote_ok is no then
            store_close(rr_store)
            give back {ok: no, partial: yes, local_ok: yes, removed: rr_removed, errors: [], remote_ok: no, degraded: yes, message: "Remote delete failed; local mirror updated. " + rr_remote_msg}
        end
        store_close(rr_store)
        give back {ok: yes, removed: rr_removed, errors: [], message: ""}
    end

    // ---- Chunk index helpers ----------------------------------------------

    to index_chunk_map(icm_index)
        if is_record(icm_index) then
            if icm_index._chunk_map is not nothing then
                give back icm_index._chunk_map
            end
        end
        set icm_map to collections.defaultdict(nothing)
        for each icm_chunk in index_payload(icm_index).chunks
            if is_record(icm_chunk) then
                if is_text(icm_chunk.id) then
                    set icm_map to collections.put(icm_map, icm_chunk.id, icm_chunk)
                end
            end
        end
        give back icm_map
    end

    to index_pack_map(ipm_index)
        if is_record(ipm_index) then
            if ipm_index._pack_map is not nothing then
                give back ipm_index._pack_map
            end
        end
        set ipm_map to collections.defaultdict(nothing)
        for each ipm_pack in index_packs(ipm_index)
            if is_record(ipm_pack) then
                if is_text(ipm_pack.id) then
                    set ipm_map to collections.put(ipm_map, ipm_pack.id, ipm_pack)
                end
            end
        end
        give back ipm_map
    end

    to index_find(ixf_index, ixf_id)
        if is_record(ixf_index) then
            if ixf_index._chunk_map is not nothing then
                set ixf_chunk to collections.get(ixf_index._chunk_map, ixf_id).value
                if ixf_chunk is not nothing then
                    give back {found: yes, chunk: ixf_chunk}
                end
                give back {found: no, chunk: nothing}
            end
        end
        for each ixf_chunk in index_payload(ixf_index).chunks
            if is_record(ixf_chunk) then
                if ixf_chunk.id is ixf_id then
                    give back {found: yes, chunk: ixf_chunk}
                end
            end
        end
        give back {found: no, chunk: nothing}
    end

    to index_add(ixa_index, ixa_id, ixa_size)
        set ixa_chunk_map to index_chunk_map(ixa_index)
        set ixa_existing to collections.get(ixa_chunk_map, ixa_id).value
        set ixa_same to no
        if is_record(ixa_existing) is yes then
            if ixa_existing.size is ixa_size then
                set ixa_same to yes
            end
        end
        if ixa_same is yes then
            give back ixa_index
        end
        set ixa_new to {id: ixa_id, size: ixa_size}
        set ixa_chunks to index_payload(ixa_index).chunks
        if is_record(ixa_existing) is no then
            append("ixa_chunks", ixa_new)
        else
            set ixa_replaced to []
            for each ixa_chunk in index_payload(ixa_index).chunks
                if is_record(ixa_chunk) and ixa_chunk.id is ixa_id then
                    append("ixa_replaced", ixa_new)
                else
                    append("ixa_replaced", ixa_chunk)
                end
            end
            set ixa_chunks to ixa_replaced
        end
        set ixa_chunk_map to collections.put(ixa_chunk_map, ixa_id, ixa_new)
        give back {version: FORMAT_VERSION, generation: index_generation(ixa_index), chunks: ixa_chunks, packs: index_packs(ixa_index), checksum: "", _chunk_map: ixa_chunk_map, _pack_map: index_pack_map(ixa_index)}
    end

    to index_remove(ixr_index, ixr_id)
        set ixr_chunks to []
        set ixr_chunk_map to collections.defaultdict(nothing)
        for each ixr_chunk in index_payload(ixr_index).chunks
            set ixr_keep to yes
            if is_record(ixr_chunk) then
                if ixr_chunk.id is ixr_id then
                    set ixr_keep to no
                end
            end
            if ixr_keep is yes then
                append("ixr_chunks", ixr_chunk)
                if is_record(ixr_chunk) then
                    if is_text(ixr_chunk.id) then
                        set ixr_chunk_map to collections.put(ixr_chunk_map, ixr_chunk.id, ixr_chunk)
                    end
                end
            end
        end
        give back {version: FORMAT_VERSION, generation: index_generation(ixr_index), chunks: ixr_chunks, packs: index_packs(ixr_index), checksum: "", _chunk_map: ixr_chunk_map, _pack_map: index_pack_map(ixr_index)}
    end

    to index_find_pack(ifp_index, ifp_id)
        if is_record(ifp_index) then
            if ifp_index._pack_map is not nothing then
                set ifp_pack to collections.get(ifp_index._pack_map, ifp_id).value
                if ifp_pack is not nothing then
                    give back {found: yes, pack: ifp_pack}
                end
                give back {found: no, pack: nothing}
            end
        end
        for each ifp_pack in index_packs(ifp_index)
            if is_record(ifp_pack) then
                if ifp_pack.id is ifp_id then
                    give back {found: yes, pack: ifp_pack}
                end
            end
        end
        give back {found: no, pack: nothing}
    end

    to index_add_pack(iap_index, iap_pack)
        set iap_pack_map to index_pack_map(iap_index)
        if collections.get(iap_pack_map, iap_pack.id).value is not nothing then
            give back iap_index
        end
        set iap_pack_map to collections.put(iap_pack_map, iap_pack.id, iap_pack)
        give back {version: FORMAT_VERSION, generation: index_generation(iap_index), chunks: index_payload(iap_index).chunks, packs: push(index_packs(iap_index), iap_pack), checksum: "", _chunk_map: index_chunk_map(iap_index), _pack_map: iap_pack_map}
    end

    to chunk_key(ck_id)
        give back "chunk-" + safe_id_text(ck_id)
    end

    to chunk_object_valid(cov_store, cov_master, cov_chunk)
        if not is_record(cov_chunk) then
            give back no
        end
        if is_valid_id(cov_chunk.id) is no then
            give back no
        end
        set cov_read to store_get_capped(cov_store, chunk_key(cov_chunk.id), MAX_CHUNK_TOKEN_CHARS)
        if cov_read.ok is no or cov_read.found is no then
            give back no
        end
        set cov_text_len to safe_text_byte_length_capped(cov_read.text, MAX_CHUNK_TOKEN_CHARS + 1)
        if cov_read.oversized is yes or cov_text_len < 0 or cov_text_len > MAX_CHUNK_TOKEN_CHARS then
            give back no
        end
        set cov_opened to open_object_bytes(cov_master, cov_read.text, "chunk:" + cov_chunk.id)
        if cov_opened.ok is no then
            give back no
        end
        if length(cov_opened.value) > MAX_CHUNK_BYTES then
            give back no
        end
        if derive_chunk_id(cov_master, cov_opened.value) is not cov_chunk.id then
            give back no
        end
        if length(cov_opened.value) is not cov_chunk.size then
            give back no
        end
        give back yes
    end

    to snapshot_key(sk_id)
        give back "snapshot-" + safe_id_text(sk_id)
    end

    to pack_key(pk_id)
        give back PACK_PREFIX + safe_id_text(pk_id)
    end

    // ---- Encrypted pack assembly ------------------------------------------

    to build_pack(bp_master, bp_chunks)
        set bp_entries to []
        set bp_ids to []
        for each bp_chunk in bp_chunks
            set bp_data to nothing
            if bp_chunk.sealed is not nothing then
                set bp_data to bp_chunk.sealed
            else
                set bp_data to seal_object_bytes_with_nonce(bp_master, bp_chunk.data, chunk_nonce(bp_chunk.id), "chunk:" + bp_chunk.id)
            end
            append("bp_entries", {id: bp_chunk.id, size: bp_chunk.size, data: bp_data})
            append("bp_ids", bp_chunk.id)
        end
        set bp_stub to {version: FORMAT_VERSION, chunks: bp_entries}
        set bp_id to hash.sha256(json.stringify(bp_stub))
        set bp_text to json.stringify({version: FORMAT_VERSION, id: bp_id, chunks: bp_entries})
        give back {id: bp_id, key: pack_key(bp_id), text: bp_text, ids: bp_ids, bytes: length(bytes.from_text(bp_text))}
    end

    to pack_id_from_key(pifk_key)
        if is_pack_key(pifk_key) is no then
            give back ""
        end
        give back text.slice(pifk_key, length(PACK_PREFIX), length(pifk_key) - length(PACK_PREFIX))
    end

    to parse_pack(pp_text, pp_expected)
        if not is_text(pp_text) then
            give back {ok: no, code: "pack_corrupt", pack: nothing, message: "Pack is not valid text."}
        end
        set pp_text_bytes to safe_text_byte_length_capped(pp_text, MAX_PACK_BYTES + 1)
        if pp_text_bytes >= 0 and pp_text_bytes > MAX_PACK_BYTES then
            give back {ok: no, code: "pack_corrupt", pack: nothing, message: "Pack exceeds the maximum supported size."}
        end
        if pp_text_bytes < 0 then
            give back {ok: no, code: "pack_corrupt", pack: nothing, message: "Pack is not valid UTF-8."}
        end
        set pp_budget to validation_budget_new()
        set pp_text_charge to validation_budget_charge(pp_budget, pp_text_bytes)
        if pp_text_charge.ok is no then
            give back {ok: no, code: "pack_corrupt", pack: nothing, message: "Pack validation exceeded the aggregate validation budget."}
        end
        set pp_budget to pp_text_charge.budget
        set pp_parsed to nothing
        try
            set pp_parsed to json.parse(pp_text)
        catch pp_parse_error
            give back {ok: no, code: "pack_corrupt", pack: nothing, message: "Pack is not valid JSON."}
        end
        if not is_record(pp_parsed) then
            give back {ok: no, code: "partial_pack", pack: nothing, message: "Pack is incomplete or malformed."}
        end
        if not is_list(pp_parsed.chunks) then
            give back {ok: no, code: "partial_pack", pack: nothing, message: "Pack is incomplete or malformed."}
        end
        if length(pp_parsed.chunks) > MAX_PACK_ENTRIES then
            give back {ok: no, code: "pack_corrupt", pack: nothing, message: "Pack contains too many chunk entries."}
        end
        if pp_parsed.version is not FORMAT_VERSION then
            give back {ok: no, code: "tampered_pack", pack: pp_parsed, message: "Pack has an unsupported version."}
        end
        set pp_bad_entry to no
        set pp_seen_ids to []
        for each pp_entry in pp_parsed.chunks
            if not is_record(pp_entry) then
                set pp_bad_entry to yes
                break
            end
            set pp_id_res to is_valid_id_budget(pp_entry.id, pp_budget)
            set pp_budget to pp_id_res.budget
            if pp_id_res.ok is no then
                set pp_bad_entry to yes
                break
            end
            if valid_nonnegative_integer(pp_entry.size, MAX_CHUNK_BYTES) is no then
                set pp_bad_entry to yes
                break
            end
            if not is_text(pp_entry.data) then
                set pp_bad_entry to yes
                break
            end
            set pp_len_res to sealed_payload_length_budget(pp_entry.data, pp_budget)
            set pp_budget to pp_len_res.budget
            if pp_len_res.ok is no or pp_len_res.length is not pp_entry.size then
                set pp_bad_entry to yes
                break
            end
            append("pp_seen_ids", pp_entry.id)
        end
        if has_duplicates(pp_seen_ids) is yes then
            set pp_bad_entry to yes
        end
        if pp_bad_entry is yes then
            give back {ok: no, code: "partial_pack", pack: nothing, message: "Pack contains a malformed chunk entry."}
        end
        set pp_digest to hash.sha256(json.stringify({version: pp_parsed.version, chunks: pp_parsed.chunks}))
        if pp_parsed.id is not pp_digest then
            give back {ok: no, code: "tampered_pack", pack: pp_parsed, message: "Pack checksum does not match its contents."}
        end
        if pp_expected is not "" and pp_expected is not pp_parsed.id then
            give back {ok: no, code: "tampered_pack", pack: pp_parsed, message: "Pack id does not match the index."}
        end
        give back {ok: yes, code: "", pack: pp_parsed, message: ""}
    end
    to validate_pack_text_for_key(vpt_key, vpt_text)
        if is_pack_key(vpt_key) is no then
            give back {ok: no, code: "invalid_argument", pack: nothing, message: "Upload pack key is malformed."}
        end
        if not is_text(vpt_text) then
            give back {ok: no, code: "invalid_argument", pack: nothing, message: "Upload pack payload is not text."}
        end
        set vpt_expected to pack_id_from_key(vpt_key)
        if vpt_expected is "" then
            give back {ok: no, code: "invalid_argument", pack: nothing, message: "Upload pack key is malformed."}
        end
        set vpt_parsed to parse_pack(vpt_text, vpt_expected)
        if vpt_parsed.ok is no then
            give back {ok: no, code: vpt_parsed.code, pack: nothing, message: vpt_parsed.message}
        end
        give back {ok: yes, code: "", pack: vpt_parsed.pack, message: ""}
    end


    to load_pack(lp_repo, lp_id)
        set lp_read to store_get_capped(lp_repo.store, pack_key(lp_id), MAX_PACK_BYTES)
        if lp_read.ok is no or lp_read.found is no then
            give back {ok: no, code: "pack_missing", pack: nothing, message: "Missing pack " + lp_id + "."}
        end
        if lp_read.oversized is yes then
            give back {ok: no, code: "pack_corrupt", pack: nothing, message: "Pack exceeds the maximum supported size."}
        end
        give back parse_pack(lp_read.text, lp_id)
    end

    to verify_pack(lp_repo, lp_pack_record)
        set vp_loaded to load_pack(lp_repo, lp_pack_record.id)
        if vp_loaded.ok is no then
            give back {ok: no, code: vp_loaded.code, chunks: 0, errors: [vp_loaded.message]}
        end
        set vp_errors to []
        set vp_count to 0
        set vp_ids to []
        for each vp_entry in vp_loaded.pack.chunks
            set vp_opened to open_object_bytes(lp_repo.master_key, vp_entry.data, "chunk:" + vp_entry.id)
            if vp_opened.ok is no then
                append("vp_errors", "Key mismatch or tampering in pack " + lp_pack_record.id + " chunk " + vp_entry.id + ".")
            else if derive_chunk_id(lp_repo.master_key, vp_opened.value) is not vp_entry.id then
                append("vp_errors", "Tampered chunk " + vp_entry.id + " inside pack " + lp_pack_record.id + ".")
            else if length(vp_opened.value) is not vp_entry.size then
                append("vp_errors", "Chunk size mismatch for " + vp_entry.id + " inside pack " + lp_pack_record.id + ".")
            else
                set vp_count to vp_count + 1
                set vp_ids to push(vp_ids, vp_entry.id)
            end
        end
        if is_record(lp_pack_record) then
            if lp_pack_record.key is not nothing then
                if not is_list(lp_pack_record.chunks) then
                    append("vp_errors", "Pack " + lp_pack_record.id + " index chunk membership list is missing or malformed.")
                end
            end
            if is_list(lp_pack_record.chunks) then
                if length(lp_pack_record.chunks) > MAX_PACK_ENTRIES then
                    append("vp_errors", "Pack " + lp_pack_record.id + " index chunk list is too large.")
                else if has_duplicates(lp_pack_record.chunks) is yes then
                    append("vp_errors", "Pack " + lp_pack_record.id + " index chunk list contains duplicates.")
                else if sorted_lists_equal(lp_pack_record.chunks, vp_ids) is no then
                    append("vp_errors", "Pack " + lp_pack_record.id + " chunk membership does not match the index.")
                end
            end
        end
        if length(vp_errors) > 0 then
            give back {ok: no, code: "tampered_pack", chunks: vp_count, errors: vp_errors}
        end
        give back {ok: yes, code: "", chunks: vp_count, errors: vp_errors}
    end

    // ---- Resumable upload journal -----------------------------------------

    to upload_meta_key(umk_id)
        if is_safe_component(umk_id) then
            give back UPLOAD_META_PREFIX + umk_id
        end
        give back UPLOAD_META_PREFIX + hash.sha256("app-restic:invalid-upload:" + json.stringify(umk_id))
    end

    to upload_part_key(upk_id, upk_index)
        if finite_integer(upk_index) is no or upk_index < 0 or upk_index >= MAX_UPLOAD_PARTS then
            give back ""
        end
        set upk_safe to hash.sha256("app-restic:invalid-upload:" + json.stringify(upk_id))
        if is_safe_component(upk_id) then
            set upk_safe to upk_id
        end
        give back UPLOAD_PART_PREFIX + upk_safe + "-" + to_text(upk_index)
    end

    to upload_part_count(upc_total, upc_size)
        if finite_number(upc_total) is no or finite_number(upc_size) is no then
            give back 1
        end
        if upc_total < 0 then
            set upc_total to 0
        end
        set upc_part to floor(upc_size)
        if upc_part < 1 then
            set upc_part to 1
        end
        if upc_part > MAX_UPLOAD_PART_SIZE then
            set upc_part to MAX_UPLOAD_PART_SIZE
        end
        set upc_count to floor((upc_total + upc_part - 1) / upc_part)
        if upc_count < 1 then
            set upc_count to 1
        end
        give back upc_count
    end

    to upload_utf8_width(uw_data, uw_pos)
        if not is_list(uw_data) or is_number(uw_pos) is no then
            give back 0
        end
        if floor(uw_pos) is not uw_pos or uw_pos < 0 or uw_pos >= length(uw_data) then
            give back 0
        end
        set uw_i to floor(uw_pos)
        set uw_b0 to uw_data[uw_i]
        if is_number(uw_b0) is no or floor(uw_b0) is not uw_b0 or uw_b0 < 0 or uw_b0 > 255 then
            give back 0
        end
        if uw_b0 < 128 then
            give back 1
        end
        if uw_b0 < 192 then
            // Stray continuation byte.
            give back 0
        end
        if uw_b0 < 194 then
            // 0xC0/0xC1 are overlong encodings and never valid UTF-8.
            give back 0
        end
        if uw_b0 <= 223 then
            if uw_i + 1 >= length(uw_data) then
                give back 0
            end
            set uw_b1 to uw_data[uw_i + 1]
            if is_number(uw_b1) is no or floor(uw_b1) is not uw_b1 or uw_b1 < 128 or uw_b1 > 191 then
                give back 0
            end
            give back 2
        end
        if uw_b0 <= 239 then
            if uw_i + 2 >= length(uw_data) then
                give back 0
            end
            set uw_b1 to uw_data[uw_i + 1]
            set uw_b2 to uw_data[uw_i + 2]
            if is_number(uw_b1) is no or floor(uw_b1) is not uw_b1 or uw_b1 < 128 or uw_b1 > 191 then
                give back 0
            end
            if is_number(uw_b2) is no or floor(uw_b2) is not uw_b2 or uw_b2 < 128 or uw_b2 > 191 then
                give back 0
            end
            if uw_b0 is 224 and uw_b1 < 160 then
                give back 0
            end
            if uw_b0 is 237 and uw_b1 > 159 then
                give back 0
            end
            give back 3
        end
        if uw_b0 <= 244 then
            if uw_i + 3 >= length(uw_data) then
                give back 0
            end
            set uw_b1 to uw_data[uw_i + 1]
            set uw_b2 to uw_data[uw_i + 2]
            set uw_b3 to uw_data[uw_i + 3]
            if is_number(uw_b1) is no or floor(uw_b1) is not uw_b1 or uw_b1 < 128 or uw_b1 > 191 then
                give back 0
            end
            if is_number(uw_b2) is no or floor(uw_b2) is not uw_b2 or uw_b2 < 128 or uw_b2 > 191 then
                give back 0
            end
            if is_number(uw_b3) is no or floor(uw_b3) is not uw_b3 or uw_b3 < 128 or uw_b3 > 191 then
                give back 0
            end
            if uw_b0 is 240 and uw_b1 < 144 then
                give back 0
            end
            if uw_b0 is 244 and uw_b1 > 143 then
                give back 0
            end
            give back 4
        end
        give back 0
    end

    to upload_part_ranges(upr_text, upr_size)
        set upr_ranges to []
        if not is_text(upr_text) or finite_number(upr_size) is no then
            give back upr_ranges
        end
        set upr_size to floor(upr_size)
        if upr_size < 1 then
            give back upr_ranges
        end
        set upr_data to []
        try
            set upr_data to bytes.from_text(upr_text)
        catch upr_bytes_error
            give back []
        end
        set upr_total to length(upr_data)
        if upr_total is 0 then
            append("upr_ranges", {index: 0, start: 0, count: 0})
            give back upr_ranges
        end
        set upr_pos to 0
        set upr_start to 0
        set upr_count to 0
        set upr_part_index to 0
        while upr_pos < upr_total
            set upr_width to upload_utf8_width(upr_data, upr_pos)
            if upr_width < 1 or upr_width > upr_size or upr_pos + upr_width > upr_total then
                give back []
            end
            if upr_count > 0 and upr_count + upr_width > upr_size then
                append("upr_ranges", {index: upr_part_index, start: upr_start, count: upr_count})
                set upr_part_index to upr_part_index + 1
                set upr_start to upr_pos
                set upr_count to 0
            end
            set upr_count to upr_count + upr_width
            set upr_pos to upr_pos + upr_width
        end
        if upr_count > 0 then
            append("upr_ranges", {index: upr_part_index, start: upr_start, count: upr_count})
        end
        set upr_expected_index to 0
        set upr_expected_start to 0
        for each upr_range in upr_ranges
            if not is_record(upr_range) then
                give back []
            end
            if upr_range.index is not upr_expected_index then
                give back []
            end
            if upr_range.start is not upr_expected_start then
                give back []
            end
            if upr_range.count < 1 or upr_range.count > upr_size then
                give back []
            end
            if upr_range.start < 0 or upr_range.start + upr_range.count > upr_total then
                give back []
            end
            set upr_expected_start to upr_expected_start + upr_range.count
            set upr_expected_index to upr_expected_index + 1
        end
        if upr_expected_start is not upr_total then
            give back []
        end
        give back upr_ranges
    end

    to upload_range_text(urt_data, urt_range)
        if not is_list(urt_data) or not is_record(urt_range) then
            give back ""
        end
        if is_number(urt_range.start) is no or is_number(urt_range.count) is no then
            give back ""
        end
        if floor(urt_range.start) is not urt_range.start or floor(urt_range.count) is not urt_range.count then
            give back ""
        end
        if urt_range.start < 0 or urt_range.count <= 0 then
            give back ""
        end
        if urt_range.start >= length(urt_data) or urt_range.start + urt_range.count > length(urt_data) then
            give back ""
        end
        set urt_slice to byte_slice(urt_data, floor(urt_range.start), floor(urt_range.count))
        try
            give back bytes.text(urt_slice)
        catch urt_text_error
            give back ""
        end
    end

    to upload_part_text(upt_text, upt_index, upt_size)
        if not is_text(upt_text) or finite_number(upt_index) is no or finite_number(upt_size) is no then
            give back ""
        end
        if upt_index < 0 or upt_size < 1 or upt_size > MAX_UPLOAD_PART_SIZE then
            give back ""
        end
        set upt_index to floor(upt_index)
        set upt_size to floor(upt_size)
        set upt_ranges to upload_part_ranges(upt_text, upt_size)
        if upt_index >= length(upt_ranges) then
            give back ""
        end
        set upt_data to []
        try
            set upt_data to bytes.from_text(upt_text)
        catch upt_bytes_error
            give back ""
        end
        give back upload_range_text(upt_data, upt_ranges[upt_index])
    end

    to upload_parts_meta(upm_text, upm_size)
        set upm_parts to []
        if not is_text(upm_text) or finite_number(upm_size) is no then
            give back upm_parts
        end
        set upm_size to floor(upm_size)
        set upm_text_len to safe_text_byte_length_capped(upm_text, MAX_PACK_BYTES + MAX_UPLOAD_PART_SIZE + 1)
        if upm_text_len < 0 then
            give back []
        end
        if upm_size < 1 then
            set upm_size to upm_text_len
        end
        if upm_size < 1 then
            set upm_size to 1
        end
        if upm_size > MAX_UPLOAD_PART_SIZE then
            set upm_size to MAX_UPLOAD_PART_SIZE
        end
        set upm_ranges to upload_part_ranges(upm_text, upm_size)
        if length(upm_ranges) is 0 then
            give back []
        end
        if length(upm_ranges) > MAX_UPLOAD_PARTS then
            give back []
        end
        set upm_data to []
        try
            set upm_data to bytes.from_text(upm_text)
        catch upm_bytes_error
            give back []
        end
        set upm_total to length(upm_data)
        set upm_expected_index to 0
        set upm_expected_start to 0
        set upm_total_meta_bytes to 0
        for each upm_range in upm_ranges
            if not is_record(upm_range) then
                give back []
            end
            if is_number(upm_range.index) is no or is_number(upm_range.start) is no or is_number(upm_range.count) is no then
                give back []
            end
            if floor(upm_range.index) is not upm_range.index or floor(upm_range.start) is not upm_range.start or floor(upm_range.count) is not upm_range.count then
                give back []
            end
            if upm_range.index is not upm_expected_index or upm_range.start is not upm_expected_start then
                give back []
            end
            if upm_range.count < 0 or upm_range.start < 0 or upm_range.start + upm_range.count > upm_total then
                give back []
            end
            if upm_total > 0 and (upm_range.count < 1 or upm_range.count > upm_size) then
                give back []
            end
            if upm_total is 0 and upm_range.count is not 0 then
                give back []
            end
            set upm_part_text to upload_range_text(upm_data, upm_range)
            if upm_range.count > 0 and upm_part_text is "" then
                give back []
            end
            set upm_part_len to safe_text_byte_length_capped(upm_part_text, upm_range.count + 1)
            if upm_part_len < 0 or upm_part_len is not upm_range.count then
                give back []
            end
            append("upm_parts", {index: upm_range.index, size: upm_range.count, hash: hash.sha256(upm_part_text)})
            set upm_expected_index to upm_expected_index + 1
            set upm_expected_start to upm_expected_start + upm_range.count
            set upm_total_meta_bytes to upm_total_meta_bytes + upm_range.count
        end
        if upm_total_meta_bytes is not upm_total then
            give back []
        end
        give back upm_parts
    end

    to valid_upload_record(vur_upload)
        if not is_record(vur_upload) then
            give back no
        end
        if not is_text(vur_upload.id) or is_safe_component(vur_upload.id) is no then
            give back no
        end
        if not is_list(vur_upload.parts) then
            give back no
        end
        if length(vur_upload.parts) > MAX_UPLOAD_PARTS then
            give back no
        end
        if finite_integer(vur_upload.part_size) is no then
            give back no
        end
        if vur_upload.part_size < 1 or vur_upload.part_size > MAX_UPLOAD_PART_SIZE then
            give back no
        end
        if finite_integer(vur_upload.total_length) is no or vur_upload.total_length < 0 then
            give back no
        end
        if finite_integer(vur_upload.total_bytes) is no or vur_upload.total_bytes < 0 then
            give back no
        end
        if vur_upload.total_bytes > MAX_PACK_BYTES then
            give back no
        end
        if vur_upload.total_length > MAX_PACK_BYTES then
            give back no
        end
        if vur_upload.total_length is not vur_upload.total_bytes then
            give back no
        end
        if finite_integer(vur_upload.total_parts) is no then
            give back no
        end
        if vur_upload.total_parts is not length(vur_upload.parts) then
            give back no
        end
        if length(vur_upload.parts) > MAX_UPLOAD_PARTS then
            give back no
        end
        if vur_upload.version is not FORMAT_VERSION then
            give back no
        end
        if vur_upload.status is not nothing and vur_upload.status is not "pending" then
            give back no
        end
        if vur_upload.created is not nothing then
            if finite_integer(vur_upload.created) is no or vur_upload.created < 0 then
                give back no
            end
        end
        if is_pack_key(vur_upload.pack_key) is no then
            give back no
        end
        if is_hex_text(vur_upload.checksum, 64) is no then
            give back no
        end
        set vur_seen to []
        set vur_total_size to 0
        set vur_expected_index to 0
        for each vur_part in vur_upload.parts
            if not is_record(vur_part) then
                give back no
            end
            if finite_integer(vur_part.index) is no then
                give back no
            end
            set vur_index to vur_part.index
            if vur_index < 0 or vur_index >= length(vur_upload.parts) then
                give back no
            end
            if vur_index is not vur_expected_index then
                give back no
            end
            set vur_expected_index to vur_expected_index + 1
            if finite_integer(vur_part.size) is no or vur_part.size < 0 then
                give back no
            end
            if vur_upload.total_length is 0 then
                if vur_part.size is not 0 then
                    give back no
                end
            else
                if vur_part.size < 1 or vur_part.size > vur_upload.part_size then
                    give back no
                end
            end
            set vur_total_size to vur_total_size + vur_part.size
            if is_hex_text(vur_part.hash, 64) is no then
                give back no
            end
            append("vur_seen", vur_index)
        end
        if has_duplicates(vur_seen) is yes then
            give back no
        end
        if vur_total_size is not vur_upload.total_bytes then
            give back no
        end
        if vur_upload.total_length is 0 and length(vur_upload.parts) is not 1 then
            give back no
        end
        give back yes
    end

    to upload_load(ul_store, ul_id)
        if is_safe_component(ul_id) is no then
            give back {ok: no, code: "upload_invalid", upload: nothing, message: "Upload id is malformed."}
        end
        set ul_read to store_get_capped(ul_store, upload_meta_key(ul_id), MAX_UPLOAD_META_BYTES)
        if ul_read.ok is no or ul_read.found is no then
            give back {ok: no, code: "upload_missing", upload: nothing, message: "Upload " + ul_id + " is not pending."}
        end
        set ul_text_len to safe_text_byte_length_capped(ul_read.text, MAX_UPLOAD_META_BYTES + 1)
        if ul_read.oversized is yes or (ul_text_len >= 0 and ul_text_len > MAX_UPLOAD_META_BYTES) then
            give back {ok: no, code: "upload_corrupt", upload: nothing, message: "Upload journal " + ul_id + " exceeds the maximum supported size."}
        end
        if ul_text_len < 0 then
            give back {ok: no, code: "upload_corrupt", upload: nothing, message: "Upload journal " + ul_id + " is not valid UTF-8."}
        end
        set ul_parsed to nothing
        try
            set ul_parsed to json.parse(ul_read.text)
        catch ul_parse_error
            give back {ok: no, code: "upload_corrupt", upload: nothing, message: "Upload journal " + ul_id + " is not valid JSON."}
        end
        if valid_upload_record(ul_parsed) is no then
            give back {ok: no, code: "upload_corrupt", upload: nothing, message: "Upload journal " + ul_id + " is malformed."}
        end
        if ul_parsed.id is not ul_id then
            give back {ok: no, code: "upload_corrupt", upload: nothing, message: "Upload journal " + ul_id + " id does not match its filename."}
        end
        give back {ok: yes, code: "", upload: ul_parsed, message: ""}
    end

    to upload_part_prefix(upp_id)
        if is_safe_component(upp_id) then
            give back UPLOAD_PART_PREFIX + upp_id + "-"
        end
        give back ""
    end

    to upload_part_key_belongs(upk_key, upk_id)
        if not is_text(upk_key) or is_safe_component(upk_id) is no then
            give back no
        end
        set upk_prefix to UPLOAD_PART_PREFIX + upk_id + "-"
        if starts_with(upk_key, upk_prefix) is no then
            give back no
        end
        set upk_suffix to text.slice(upk_key, length(upk_prefix), length(upk_key) - length(upk_prefix))
        if length(upk_suffix) < 1 then
            give back no
        end
        if length(upk_suffix) > 1 and starts_with(upk_suffix, "0") then
            give back no
        end
        set upk_i to 0
        while upk_i < length(upk_suffix)
            if contains("0123456789", text.slice(upk_suffix, upk_i, 1)) is no then
                give back no
            end
            set upk_i to upk_i + 1
        end
        give back yes
    end

    to upload_cleanup(uc_store, uc_id, uc_upload, uc_require_enum)
        // Remove all journal-listed parts and any additional orphan parts that
        // share this upload id prefix. Metadata is deleted only after every
        // part deletion succeeds so a retry can always find and finish the
        // cleanup instead of leaving untracked repository orphans.
        if not is_record(uc_store) or is_safe_component(uc_id) is no then
            give back {ok: no, code: "invalid_argument", errors: ["Upload cleanup arguments are malformed."], message: "Upload cleanup arguments are malformed."}
        end
        set uc_errors to []
        set uc_keys to []
        set uc_key_map to collections.defaultdict(no)
        if is_record(uc_upload) then
            if is_list(uc_upload.parts) then
                for each uc_part in uc_upload.parts
                    if is_record(uc_part) then
                        if is_number(uc_part.index) then
                            if floor(uc_part.index) is uc_part.index and uc_part.index >= 0 then
                                set uc_part_key to upload_part_key(uc_id, floor(uc_part.index))
                                if collections.get(uc_key_map, uc_part_key).value is no then
                                    append("uc_keys", uc_part_key)
                                    set uc_key_map to collections.put(uc_key_map, uc_part_key, yes)
                                end
                            end
                        end
                    end
                end
            end
        end
        set uc_prefix to upload_part_prefix(uc_id)
        if uc_prefix is not "" then
            set uc_listed to store_list(uc_store, uc_prefix)
            if uc_listed.ok is yes then
                for each uc_listed_key in uc_listed.keys
                    if is_text(uc_listed_key) and is_safe_component(uc_listed_key) and upload_part_key_belongs(uc_listed_key, uc_id) then
                        if collections.get(uc_key_map, uc_listed_key).value is no then
                            append("uc_keys", uc_listed_key)
                            set uc_key_map to collections.put(uc_key_map, uc_listed_key, yes)
                        end
                    end
                end
            else if uc_require_enum is yes then
                append("uc_errors", "Cannot enumerate upload parts for cleanup: " + uc_listed.message)
            end
        end
        if uc_require_enum is yes and uc_keys is [] and length(uc_errors) is 0 then
            // Successful local listing with no parts is valid; remote listing
            // failure above already recorded an error.
            set uc_enum_ok to yes
        end
        // Preflight local keys before deleting anything: a symlink in the part
        // set is a cleanup failure, and preserving all parts plus metadata
        // keeps a later retry deterministic after the obstruction is removed.
        if uc_store.kind is not "remote" then
            for each uc_preflight_key in uc_keys
                set uc_preflight_path to store_key_path(uc_store, uc_preflight_key)
                if uc_preflight_path is "" then
                    append("uc_errors", "Repository key is not a safe local object name: " + uc_preflight_key)
                else if is_symlink_path(uc_preflight_path) is yes then
                    append("uc_errors", "Refusing to delete repository symlink " + uc_preflight_path + ".")
                end
            end
        end
        if length(uc_errors) > 0 then
            give back {ok: no, code: "upload_cleanup_failed", errors: uc_errors, message: "Upload cleanup failed: " + join(uc_errors, " ")}
        end
        set uc_remote_ok to yes
        set uc_remote_msg to ""
        for each uc_key in uc_keys
            set uc_deleted to store_delete(uc_store, uc_key)
            if result_locally_failed(uc_deleted) then
                append("uc_errors", uc_deleted.message)
            else if uc_deleted.remote_ok is no then
                set uc_remote_ok to no
                set uc_remote_msg to uc_deleted.message
            end
        end
        if length(uc_errors) > 0 then
            give back {ok: no, code: "upload_cleanup_failed", errors: uc_errors, message: "Upload cleanup failed: " + join(uc_errors, " ")}
        end
        set uc_meta_deleted to store_delete(uc_store, upload_meta_key(uc_id))
        if result_locally_failed(uc_meta_deleted) then
            append("uc_errors", uc_meta_deleted.message)
        else if uc_meta_deleted.remote_ok is no then
            set uc_remote_ok to no
            set uc_remote_msg to uc_meta_deleted.message
        end
        if length(uc_errors) > 0 then
            give back {ok: no, code: "upload_cleanup_failed", errors: uc_errors, message: "Upload cleanup failed: " + join(uc_errors, " ")}
        end
        if uc_remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, code: "", errors: [], remote_ok: no, degraded: yes, message: "Remote upload cleanup delete failed; local mirror updated. " + uc_remote_msg}
        end
        give back {ok: yes, code: "", errors: [], message: ""}
    end

    to upload_begin(ub_store, ub_id, ub_pack_key, ub_text, ub_part_size)
        if is_safe_component(ub_id) is no then
            give back {ok: no, code: "invalid_argument", upload: nothing, message: "Upload id is malformed."}
        end
        if is_pack_key(ub_pack_key) is no then
            give back {ok: no, code: "invalid_argument", upload: nothing, message: "Upload pack key is malformed."}
        end
        if not is_text(ub_text) or finite_number(ub_part_size) is no then
            give back {ok: no, code: "invalid_argument", upload: nothing, message: "Upload text or part size is malformed."}
        end
        if ub_store.kind is "remote" then
            if ub_store.mirror is nothing then
                give back {ok: no, code: "upload_write_failed", upload: nothing, message: "Remote store does not support atomic upload journal claims; refusing upload " + ub_id + "."}
            end
        end
        set ub_text_len to safe_text_byte_length_capped(ub_text, MAX_PACK_BYTES + 1)
        if ub_text_len < 0 then
            give back {ok: no, code: "invalid_argument", upload: nothing, message: "Upload text is not valid UTF-8."}
        end
        if ub_text_len > MAX_PACK_BYTES then
            give back {ok: no, code: "upload_too_large", upload: nothing, message: "Upload payload exceeds the maximum supported pack size."}
        end
        set ub_size to floor(ub_part_size)
        if ub_size < 1 then
            set ub_size to 1
        end
        if ub_size > MAX_UPLOAD_PART_SIZE then
            set ub_size to MAX_UPLOAD_PART_SIZE
        end
        set ub_total_bytes to ub_text_len
        set ub_estimated_count to upload_part_count(ub_total_bytes, ub_size)
        if ub_estimated_count > MAX_UPLOAD_PARTS then
            give back {ok: no, code: "upload_too_large", upload: nothing, message: "Upload requires " + to_text(ub_estimated_count) + " parts; the maximum is " + to_text(MAX_UPLOAD_PARTS) + "."}
        end
        set ub_parts to upload_parts_meta(ub_text, ub_size)
        set ub_expected_index to 0
        set ub_expected_start to 0
        set ub_parts_bytes to 0
        for each ub_part in ub_parts
            if is_record(ub_part) is no then
                give back {ok: no, code: "invalid_argument", upload: nothing, message: "Upload payload has malformed part metadata."}
            end
            if finite_integer(ub_part.index) is no or finite_integer(ub_part.size) is no then
                give back {ok: no, code: "invalid_argument", upload: nothing, message: "Upload payload has malformed part metadata."}
            end
            if ub_part.index < 0 or ub_part.size < 0 then
                give back {ok: no, code: "invalid_argument", upload: nothing, message: "Upload payload has malformed part metadata."}
            end
            if ub_part.index is not ub_expected_index or ub_part.size < 0 then
                give back {ok: no, code: "invalid_argument", upload: nothing, message: "Upload payload has non-contiguous part metadata."}
            end
            if ub_expected_start + ub_part.size > ub_total_bytes then
                give back {ok: no, code: "invalid_argument", upload: nothing, message: "Upload part range exceeds payload bounds."}
            end
            if ub_total_bytes > 0 and (ub_part.size < 1 or ub_part.size > ub_size) then
                give back {ok: no, code: "invalid_argument", upload: nothing, message: "Upload part range is outside the requested part size."}
            end
            if ub_total_bytes is 0 and ub_part.size is not 0 then
                give back {ok: no, code: "invalid_argument", upload: nothing, message: "Empty upload payload has a non-empty part."}
            end
            set ub_expected_start to ub_expected_start + ub_part.size
            set ub_expected_index to ub_expected_index + 1
            set ub_parts_bytes to ub_parts_bytes + ub_part.size
        end
        if length(ub_parts) is 0 or ub_parts_bytes is not ub_total_bytes or ub_expected_start is not ub_total_bytes then
            give back {ok: no, code: "invalid_argument", upload: nothing, message: "Upload payload cannot be split into exact scalar-safe ranges at the requested part size."}
        end
        set ub_count to length(ub_parts)
        if ub_count > MAX_UPLOAD_PARTS then
            give back {ok: no, code: "upload_too_large", upload: nothing, message: "Upload requires " + to_text(ub_count) + " parts; the maximum is " + to_text(MAX_UPLOAD_PARTS) + "."}
        end
        set ub_meta_key to upload_meta_key(ub_id)
        set ub_existing to store_get_capped(ub_store, ub_meta_key, MAX_UPLOAD_META_BYTES)
        if ub_existing.ok is no then
            if ub_existing.message is "" then
                give back {ok: no, code: "upload_write_failed", upload: nothing, message: "Cannot read upload journal for " + ub_id + "."}
            end
            give back {ok: no, code: "upload_write_failed", upload: nothing, message: ub_existing.message}
        end
        if ub_existing.found is yes then
            give back {ok: no, code: "upload_conflict", upload: nothing, message: "Upload " + ub_id + " already has a journal; abort it or choose a new upload id."}
        end
        set ub_manifest to {version: FORMAT_VERSION, id: ub_id, pack_key: ub_pack_key, total_length: ub_total_bytes, total_bytes: ub_total_bytes, part_size: ub_size, total_parts: ub_count, checksum: hash.sha256(ub_text), status: "pending", created: time.now().seconds, parts: ub_parts}
        if valid_upload_record(ub_manifest) is no then
            give back {ok: no, code: "invalid_argument", upload: nothing, message: "Upload journal metadata failed validation."}
        end
        set ub_manifest_text to json.stringify(ub_manifest)
        if length(bytes.from_text(ub_manifest_text)) > MAX_UPLOAD_META_BYTES then
            give back {ok: no, code: "upload_too_large", upload: nothing, message: "Upload journal exceeds the maximum supported size."}
        end
        set ub_bound to validate_pack_text_for_key(ub_pack_key, ub_text)
        if ub_bound.ok is no then
            give back {ok: no, code: ub_bound.code, upload: nothing, message: "Upload pack payload does not match its key: " + ub_bound.message}
        end
        // Claim the journal with create-if-absent (local create_exclusive) so
        // two concurrent begins cannot overwrite each other's state. Remote
        // stores still fall back to their atomic write convention.
        set ub_written to store_put_exclusive(ub_store, ub_meta_key, ub_manifest_text)
        if result_locally_failed(ub_written) then
            set ub_after to store_get_capped(ub_store, ub_meta_key, MAX_UPLOAD_META_BYTES)
            if ub_after.ok is yes and ub_after.found is yes then
                give back {ok: no, code: "upload_conflict", upload: nothing, message: "Upload " + ub_id + " already has a journal; abort it or choose a new upload id."}
            end
            give back {ok: no, code: "upload_write_failed", upload: ub_manifest, message: ub_written.message}
        end
        if ub_written.remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, code: "", upload: ub_manifest, remote_ok: no, degraded: yes, message: "Remote write failed; local mirror updated. " + ub_written.message}
        end
        give back {ok: yes, code: "", upload: ub_manifest, message: ""}
    end

    to upload_status(us_store, us_id)
        set us_loaded to upload_load(us_store, us_id)
        if us_loaded.ok is no then
            give back {ok: no, code: us_loaded.code, upload: nothing, present: 0, missing: [], message: us_loaded.message}
        end
        set us_present to 0
        set us_missing to []
        set us_bad to []
        for each us_part in us_loaded.upload.parts
            set us_cap to floor(us_part.size) + 1
            set us_read to store_get_capped(us_store, upload_part_key(us_id, us_part.index), us_cap)
            if us_read.ok is no or us_read.found is no or us_read.oversized is yes then
                append("us_missing", us_part.index)
            else if safe_text_byte_length_capped(us_read.text, us_part.size + 1) is not us_part.size then
                append("us_bad", us_part.index)
                append("us_missing", us_part.index)
            else if hash.sha256(us_read.text) is not us_part.hash then
                append("us_bad", us_part.index)
                append("us_missing", us_part.index)
            else
                set us_present to us_present + 1
            end
        end
        give back {ok: yes, code: "", upload: us_loaded.upload, present: us_present, missing: us_missing, bad: us_bad, message: ""}
    end

    to upload_write_part(uwp_store, uwp_id, uwp_index, uwp_text)
        if finite_integer(uwp_index) is no then
            give back {ok: no, wrote: no, code: "invalid_argument", message: "Upload part index must be a finite integer."}
        end
        if uwp_index < 0 or uwp_index >= MAX_UPLOAD_PARTS then
            give back {ok: no, wrote: no, code: "invalid_argument", message: "Upload part index must be a finite non-negative integer within the supported range."}
        end
        if not is_text(uwp_text) then
            give back {ok: no, wrote: no, code: "invalid_argument", message: "Upload part content must be text."}
        end
        set uwp_loaded to upload_load(uwp_store, uwp_id)
        if uwp_loaded.ok is no then
            give back {ok: no, wrote: no, code: uwp_loaded.code, message: uwp_loaded.message}
        end
        set uwp_part to nothing
        for each uwp_candidate in uwp_loaded.upload.parts
            if floor(uwp_candidate.index) is floor(uwp_index) then
                set uwp_part to uwp_candidate
            end
        end
        if uwp_part is nothing then
            give back {ok: no, wrote: no, code: "upload_part_missing", message: "Upload " + uwp_id + " has no part " + to_text(uwp_index) + "."}
        end
        set uwp_data to upload_part_text(uwp_text, uwp_part.index, uwp_loaded.upload.part_size)
        set uwp_data_len to safe_text_byte_length_capped(uwp_data, floor(uwp_part.size) + 1)
        if uwp_data_len < 0 or uwp_data_len is not floor(uwp_part.size) then
            give back {ok: no, wrote: no, code: "upload_part_invalid", message: "Upload part " + to_text(uwp_part.index) + " content does not match its declared byte size."}
        end
        set uwp_key to upload_part_key(uwp_id, uwp_part.index)
        set uwp_existing to store_get_capped(uwp_store, uwp_key, floor(uwp_part.size) + 1)
        if uwp_existing.ok is yes and uwp_existing.found is yes and uwp_existing.oversized is no and hash.sha256(uwp_existing.text) is uwp_part.hash then
            give back {ok: yes, wrote: no, code: "", message: ""}
        end
        set uwp_written to store_put_atomic(uwp_store, uwp_key, uwp_data)
        if result_locally_failed(uwp_written) then
            give back {ok: no, wrote: no, code: "upload_write_failed", message: uwp_written.message}
        end
        if uwp_written.remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, wrote: yes, code: "", remote_ok: no, degraded: yes, message: "Remote upload part write failed; local mirror updated. " + uwp_written.message}
        end
        give back {ok: yes, wrote: yes, code: "", message: ""}
    end

    to upload_finish(uf_store, uf_id)
        set uf_loaded to upload_load(uf_store, uf_id)
        if uf_loaded.ok is no then
            give back {ok: no, code: uf_loaded.code, upload: nothing, message: uf_loaded.message}
        end
        set uf_remote_ok to yes
        set uf_remote_msg to ""
        set uf_pack_written to no
        set uf_existing_pack to store_get_capped(uf_store, uf_loaded.upload.pack_key, MAX_PACK_BYTES)
        if uf_existing_pack.ok is yes and uf_existing_pack.found is yes and uf_existing_pack.oversized is no and hash.sha256(uf_existing_pack.text) is uf_loaded.upload.checksum then
            set uf_existing_bound to validate_pack_text_for_key(uf_loaded.upload.pack_key, uf_existing_pack.text)
            if uf_existing_bound.ok is no then
                give back {ok: no, code: uf_existing_bound.code, upload: uf_loaded.upload, message: "Existing pack object does not match upload key: " + uf_existing_bound.message}
            end
            // A prior finish already wrote the pack but failed part cleanup.
            // Skip reassembly so retrying after cleanup repair can complete.
            set uf_pack_written to yes
        end
        if uf_pack_written is no then
            set uf_part_texts to []
            set uf_missing to []
            set uf_assembled_bytes to 0
            for each uf_part in uf_loaded.upload.parts
                set uf_read to store_get_capped(uf_store, upload_part_key(uf_id, uf_part.index), floor(uf_part.size) + 1)
                if uf_read.ok is no or uf_read.found is no or uf_read.oversized is yes then
                    append("uf_missing", uf_part.index)
                else if safe_text_byte_length_capped(uf_read.text, floor(uf_part.size) + 1) is not floor(uf_part.size) then
                    append("uf_missing", uf_part.index)
                else if hash.sha256(uf_read.text) is not uf_part.hash then
                    append("uf_missing", uf_part.index)
                else
                    set uf_assembled_bytes to uf_assembled_bytes + floor(uf_part.size)
                    append("uf_part_texts", uf_read.text)
                end
            end
            if length(uf_missing) > 0 then
                give back {ok: no, code: "partial_upload", upload: uf_loaded.upload, missing: uf_missing, message: "Upload " + uf_id + " is incomplete; " + to_text(length(uf_missing)) + " part(s) missing."}
            end
            if uf_assembled_bytes is not floor(uf_loaded.upload.total_bytes) or uf_assembled_bytes > MAX_PACK_BYTES then
                give back {ok: no, code: "upload_corrupt", upload: uf_loaded.upload, missing: [], message: "Upload " + uf_id + " assembled byte count does not match its journal."}
            end
            set uf_text to join(uf_part_texts, "")
            if hash.sha256(uf_text) is not uf_loaded.upload.checksum then
                give back {ok: no, code: "upload_corrupt", upload: uf_loaded.upload, missing: [], message: "Upload " + uf_id + " checksum does not match its parts."}
            end
            set uf_bound to validate_pack_text_for_key(uf_loaded.upload.pack_key, uf_text)
            if uf_bound.ok is no then
                give back {ok: no, code: uf_bound.code, upload: uf_loaded.upload, missing: [], message: "Upload " + uf_id + " pack payload does not match its key: " + uf_bound.message}
            end
            set uf_written to store_put_atomic(uf_store, uf_loaded.upload.pack_key, uf_text)
            if result_locally_failed(uf_written) then
                give back {ok: no, code: "upload_write_failed", upload: uf_loaded.upload, missing: [], message: uf_written.message}
            end
            if uf_written.remote_ok is no then
                set uf_remote_ok to no
                set uf_remote_msg to uf_written.message
            end
        end
        set uf_cleanup to upload_cleanup(uf_store, uf_id, uf_loaded.upload, no)
        if result_locally_failed(uf_cleanup) then
            give back {ok: no, code: "upload_cleanup_failed", upload: uf_loaded.upload, pack_key: uf_loaded.upload.pack_key, errors: uf_cleanup.errors, message: "Pack was written but upload cleanup failed: " + uf_cleanup.message}
        end
        if uf_cleanup.remote_ok is no then
            set uf_remote_ok to no
            set uf_remote_msg to uf_cleanup.message
        end
        if uf_remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, code: "", upload: uf_loaded.upload, pack_key: uf_loaded.upload.pack_key, remote_ok: no, degraded: yes, message: "Remote write failed; local mirror updated. " + uf_remote_msg}
        end
        give back {ok: yes, code: "", upload: uf_loaded.upload, pack_key: uf_loaded.upload.pack_key, message: ""}
    end

    to upload_abort(ua_store, ua_id)
        if is_safe_component(ua_id) is no then
            give back {ok: no, code: "invalid_argument", message: "Upload id is malformed."}
        end
        set ua_loaded to upload_load(ua_store, ua_id)
        set ua_upload to nothing
        set ua_require_enum to no
        if ua_loaded.ok is yes then
            set ua_upload to ua_loaded.upload
        else if ua_loaded.code is "upload_corrupt" then
            // Corrupt metadata cannot supply a trustworthy part list, so a
            // complete store enumeration is mandatory before metadata removal.
            set ua_require_enum to yes
        end
        set ua_cleanup to upload_cleanup(ua_store, ua_id, ua_upload, ua_require_enum)
        if ua_cleanup.ok is no then
            give back {ok: no, code: "upload_cleanup_failed", errors: ua_cleanup.errors, message: ua_cleanup.message}
        end
        if ua_cleanup.remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, code: "", remote_ok: no, degraded: yes, message: ua_cleanup.message}
        end
        give back {ok: yes, code: "", message: ""}
    end

    to upload_pack_resumable(upr_store, upr_pack_key, upr_text, upr_part_size, upr_id)
        if is_pack_key(upr_pack_key) is no or not is_text(upr_text) or finite_number(upr_part_size) is no then
            give back {ok: no, code: "invalid_argument", upload: nothing, resumed: 0, message: "Resumable upload arguments are malformed."}
        end
        if upr_store.kind is "remote" then
            if upr_store.mirror is nothing then
                give back {ok: no, code: "upload_write_failed", upload: nothing, resumed: 0, message: "Remote store does not support atomic upload claims; refusing resumable upload."}
            end
        end
        set upr_text_len to safe_text_byte_length_capped(upr_text, MAX_PACK_BYTES + 1)
        if upr_text_len < 0 then
            give back {ok: no, code: "invalid_argument", upload: nothing, resumed: 0, message: "Upload text is not valid UTF-8."}
        end
        if upr_text_len > MAX_PACK_BYTES then
            give back {ok: no, code: "upload_too_large", upload: nothing, resumed: 0, message: "Upload payload exceeds the maximum supported pack size."}
        end
        set upr_size to floor(upr_part_size)
        if upr_size < 1 then
            set upr_size to 1
        end
        if upr_size > MAX_UPLOAD_PART_SIZE then
            set upr_size to MAX_UPLOAD_PART_SIZE
        end
        set upr_ranges to upload_part_ranges(upr_text, upr_size)
        set upr_range_total_bytes to upr_text_len
        if upr_range_total_bytes > 0 and length(upr_ranges) is 0 then
            give back {ok: no, code: "invalid_argument", upload: nothing, resumed: 0, message: "Upload payload cannot be split on UTF-8 character boundaries at the requested part size."}
        end
        set upr_count to length(upr_ranges)
        if upr_count > MAX_UPLOAD_PARTS then
            give back {ok: no, code: "upload_too_large", upload: nothing, resumed: 0, message: "Upload requires " + to_text(upr_count) + " parts; the maximum is " + to_text(MAX_UPLOAD_PARTS) + "."}
        end
        set upr_bound to validate_pack_text_for_key(upr_pack_key, upr_text)
        if upr_bound.ok is no then
            give back {ok: no, code: upr_bound.code, upload: nothing, resumed: 0, message: "Upload pack payload does not match its key: " + upr_bound.message}
        end
        set upr_upload_id to upr_id
        if upr_upload_id is "" then
            set upr_upload_id to slice_hex(hash.sha256("app-restic:upload:" + upr_pack_key + ":" + hash.sha256(upr_text)), 0, 32)
        end
        set upr_loaded to upload_load(upr_store, upr_upload_id)
        set upr_remote_ok to yes
        set upr_remote_msg to ""
        if upr_loaded.ok is yes then
            if upr_loaded.upload.pack_key is not upr_pack_key or upr_loaded.upload.checksum is not hash.sha256(upr_text) then
                give back {ok: no, code: "upload_conflict", upload: upr_loaded.upload, resumed: 0, message: "Upload id " + upr_upload_id + " belongs to different content."}
            end
            set upr_manifest to upr_loaded.upload
        else if upr_loaded.code is not "upload_missing" then
            give back {ok: no, code: upr_loaded.code, upload: nothing, resumed: 0, message: upr_loaded.message}
        else
            set upr_started to upload_begin(upr_store, upr_upload_id, upr_pack_key, upr_text, upr_size)
            if result_locally_failed(upr_started) then
                give back {ok: no, code: upr_started.code, upload: upr_started.upload, resumed: 0, message: upr_started.message}
            end
            if upr_started.remote_ok is no then
                set upr_remote_ok to no
                set upr_remote_msg to upr_started.message
            end
            set upr_manifest to upr_started.upload
        end
        set upr_manifest_ranges to upload_part_ranges(upr_text, upr_manifest.part_size)
        set upr_data_bytes to []
        try
            set upr_data_bytes to bytes.from_text(upr_text)
        catch upr_data_bytes_error
            give back {ok: no, code: "invalid_argument", upload: upr_manifest, resumed: 0, message: "Upload text is not valid UTF-8."}
        end
        set upr_resumed to 0
        for each upr_part in upr_manifest.parts
            set upr_existing to store_get_capped(upr_store, upload_part_key(upr_upload_id, upr_part.index), floor(upr_part.size) + 1)
            if upr_existing.ok is yes and upr_existing.found is yes and upr_existing.oversized is no and hash.sha256(upr_existing.text) is upr_part.hash then
                set upr_resumed to upr_resumed + 1
            else
                set upr_data to ""
                if floor(upr_part.index) < length(upr_manifest_ranges) then
                    set upr_data to upload_range_text(upr_data_bytes, upr_manifest_ranges[floor(upr_part.index)])
                end
                set upr_written to store_put_atomic(upr_store, upload_part_key(upr_upload_id, upr_part.index), upr_data)
                if result_locally_failed(upr_written) then
                    give back {ok: no, code: "upload_failed", upload: upr_manifest, resumed: upr_resumed, message: upr_written.message}
                end
                if upr_written.remote_ok is no then
                    set upr_remote_ok to no
                    set upr_remote_msg to upr_written.message
                end
            end
        end
        set upr_finished to upload_finish(upr_store, upr_upload_id)
        if result_locally_failed(upr_finished) then
            give back {ok: no, code: upr_finished.code, upload: upr_finished.upload, resumed: upr_resumed, message: upr_finished.message}
        end
        if upr_finished.remote_ok is no then
            set upr_remote_ok to no
            set upr_remote_msg to upr_finished.message
        end
        if upr_remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, code: "", upload: upr_finished.upload, resumed: upr_resumed, pack_key: upr_pack_key, remote_ok: no, degraded: yes, message: "Remote write failed; local mirror updated. " + upr_remote_msg}
        end
        give back {ok: yes, code: "", upload: upr_finished.upload, resumed: upr_resumed, pack_key: upr_pack_key, message: ""}
    end

    to projected_pack_bytes(ppb_chunks)
        // Conservative JSON byte bound for the complete sealed pack before any
        // ciphertext/token allocation occurs: per-entry syntax overhead plus
        // the id/length fields plus the base64 token length derived from the
        // plaintext/ciphertext byte count and the 48-byte nonce+tag overhead.
        if not is_list(ppb_chunks) then
            give back MAX_PACK_BYTES + 1
        end
        if length(ppb_chunks) > MAX_PACK_ENTRIES then
            give back MAX_PACK_BYTES + 1
        end
        set ppb_total to 128
        for each ppb_chunk in ppb_chunks
            if not is_record(ppb_chunk) then
                give back MAX_PACK_BYTES + 1
            end
            set ppb_token_len to 0
            if ppb_chunk.sealed is not nothing then
                if not is_text(ppb_chunk.sealed) then
                    give back MAX_PACK_BYTES + 1
                end
                set ppb_token_len to safe_text_byte_length_capped(ppb_chunk.sealed, MAX_CHUNK_TOKEN_CHARS + 1)
                if ppb_token_len < 0 or ppb_token_len > MAX_CHUNK_TOKEN_CHARS then
                    give back MAX_PACK_BYTES + 1
                end
            else
                if not is_list(ppb_chunk.data) then
                    give back MAX_PACK_BYTES + 1
                end
                set ppb_raw_len to length(ppb_chunk.data) + 48
                set ppb_token_len to floor((ppb_raw_len + 2) / 3) * 4
            end
            set ppb_id_len to 64
            if is_text(ppb_chunk.id) then
                set ppb_id_len to safe_text_byte_length_capped(ppb_chunk.id, 128)
                if ppb_id_len < 0 then
                    give back MAX_PACK_BYTES + 1
                end
            end
            set ppb_total to ppb_total + ppb_token_len + ppb_id_len + 96
            if ppb_total > MAX_PACK_BYTES then
                give back ppb_total
            end
        end
        give back ppb_total
    end

    to write_pack(wp_store, wp_master, wp_chunks, wp_options)
        set wp_options_check to option_record_validate(wp_options, ["part_size", "upload_id"], "pack write")
        if wp_options_check.ok is no then
            give back {ok: no, code: "invalid_argument", pack: nothing, dedup: no, resumed: 0, message: wp_options_check.message}
        end
        if not is_list(wp_chunks) then
            give back {ok: no, code: "invalid_argument", pack: nothing, dedup: no, resumed: 0, message: "Pack chunks must be a list."}
        end
        if length(wp_chunks) is 0 then
            give back {ok: yes, code: "", pack: nothing, dedup: yes, resumed: 0, message: ""}
        end
        if length(wp_chunks) > MAX_PACK_ENTRIES then
            give back {ok: no, code: "pack_too_large", pack: nothing, dedup: no, resumed: 0, message: "Pack exceeds the maximum chunk entry count."}
        end
        set wp_part_raw to option_get(wp_options, "part_size", DEFAULT_PART_SIZE)
        if finite_integer(wp_part_raw) is no then
            give back {ok: no, code: "invalid_argument", pack: nothing, dedup: no, resumed: 0, message: "Pack part size must be a finite non-negative integer within the upload part cap."}
        end
        if floor(wp_part_raw) < 0 or floor(wp_part_raw) > MAX_UPLOAD_PART_SIZE then
            give back {ok: no, code: "invalid_argument", pack: nothing, dedup: no, resumed: 0, message: "Pack part size must be a finite non-negative integer within the upload part cap."}
        end
        set wp_projected to projected_pack_bytes(wp_chunks)
        if wp_projected > MAX_PACK_BYTES then
            give back {ok: no, code: "pack_too_large", pack: nothing, dedup: no, resumed: 0, message: "Pack exceeds the maximum supported size."}
        end
        set wp_built to build_pack(wp_master, wp_chunks)
        set wp_built_len to safe_text_byte_length_capped(wp_built.text, MAX_PACK_BYTES + 1)
        if wp_built.bytes > MAX_PACK_BYTES or wp_built_len < 0 or wp_built_len > MAX_PACK_BYTES then
            give back {ok: no, code: "pack_too_large", pack: nothing, dedup: no, resumed: 0, message: "Pack exceeds the maximum supported size."}
        end
        set wp_part_size to floor(wp_part_raw)
        set wp_upload_id to to_text(option_get(wp_options, "upload_id", ""))
        if wp_upload_id is "" then
            set wp_upload_id to slice_hex(hash.sha256("app-restic:upload:" + wp_built.key + ":" + hash.sha256(wp_built.text)), 0, 32)
        end
        if store_has(wp_store, wp_built.key) then
            set wp_existing_ok to no
            set wp_existing_repo to {store: wp_store, master_key: wp_master, config: nothing, index: nothing, snapshots: nothing}
            set wp_existing_loaded to load_pack(wp_existing_repo, wp_built.id)
            if wp_existing_loaded.ok is yes then
                set wp_existing_verified to verify_pack(wp_existing_repo, {id: wp_built.id, key: wp_built.key, chunks: wp_built.ids})
                if wp_existing_verified.ok is yes and wp_existing_verified.chunks is length(wp_built.ids) then
                    set wp_existing_ok to yes
                end
            end
            if wp_existing_ok is yes then
                if upload_load(wp_store, wp_upload_id).ok is yes then
                    upload_abort(wp_store, wp_upload_id)
                end
                give back {ok: yes, code: "", pack: {id: wp_built.id, key: wp_built.key, size: wp_built.bytes, chunks: wp_built.ids, checksum: hash.sha256(wp_built.text)}, dedup: yes, resumed: 0, message: ""}
            end
        end
        set wp_resumed to 0
        set wp_remote_ok to yes
        set wp_remote_msg to ""
        if wp_part_size < 1 then
            set wp_written to store_put_atomic(wp_store, wp_built.key, wp_built.text)
            if result_locally_failed(wp_written) then
                give back {ok: no, code: "pack_write_failed", pack: nothing, dedup: no, resumed: 0, message: wp_written.message}
            end
            if wp_written.remote_ok is no then
                set wp_remote_ok to no
                set wp_remote_msg to wp_written.message
            end
        else
            set wp_uploaded to upload_pack_resumable(wp_store, wp_built.key, wp_built.text, wp_part_size, wp_upload_id)
            if result_locally_failed(wp_uploaded) then
                give back {ok: no, code: wp_uploaded.code, pack: nothing, dedup: no, resumed: wp_uploaded.resumed, message: wp_uploaded.message}
            end
            set wp_resumed to wp_uploaded.resumed
            if wp_uploaded.remote_ok is no then
                set wp_remote_ok to no
                set wp_remote_msg to wp_uploaded.message
            end
        end
        set wp_record to {id: wp_built.id, key: wp_built.key, size: wp_built.bytes, chunks: wp_built.ids, checksum: hash.sha256(wp_built.text)}
        if wp_remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, code: "", pack: wp_record, dedup: no, resumed: wp_resumed, remote_ok: no, degraded: yes, message: "Remote pack write failed; local mirror updated. " + wp_remote_msg}
        end
        give back {ok: yes, code: "", pack: wp_record, dedup: no, resumed: wp_resumed, message: ""}
    end

    to pack_writer_new(pwn_store, pwn_master, pwn_target)
        if finite_integer(pwn_target) is no then
            set pwn_target to DEFAULT_PACK_SIZE
        end
        set pwn_size to floor(pwn_target)
        if pwn_size < 64 then
            set pwn_size to 64
        end
        if pwn_size > MAX_PACK_BYTES then
            set pwn_size to MAX_PACK_BYTES
        end
        give back {store: pwn_store, master: pwn_master, target: pwn_size, chunks: [], bytes: 0, packs: [], errors: [], remote_ok: yes, remote_msg: ""}
    end

    to pack_writer_flush(pwf_writer)
        if length(pwf_writer.chunks) is 0 then
            give back {ok: yes, code: "", writer: pwf_writer, pack: nothing, remote_ok: pwf_writer.remote_ok, message: ""}
        end
        set pwf_result to write_pack(pwf_writer.store, pwf_writer.master, pwf_writer.chunks, {})
        if result_locally_failed(pwf_result) then
            set pwf_writer.errors to push(pwf_writer.errors, pwf_result.message)
            give back {ok: no, code: pwf_result.code, writer: pwf_writer, pack: nothing, message: pwf_result.message}
        end
        if pwf_result.remote_ok is no then
            set pwf_writer.remote_ok to no
            set pwf_writer.remote_msg to pwf_result.message
        end
        if pwf_result.pack is not nothing then
            set pwf_writer.packs to push(pwf_writer.packs, pwf_result.pack)
        end
        set pwf_writer.chunks to []
        set pwf_writer.bytes to 0
        if pwf_writer.remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, code: "", writer: pwf_writer, pack: pwf_result.pack, remote_ok: no, degraded: yes, message: pwf_writer.remote_msg}
        end
        give back {ok: yes, code: "", writer: pwf_writer, pack: pwf_result.pack, remote_ok: yes, message: ""}
    end

    to pack_writer_add(pwa_writer, pwa_chunk, pwa_options)
        set pwa_options_check to option_record_validate(pwa_options, ["part_size", "upload_id"], "pack write")
        if pwa_options_check.ok is no then
            give back {ok: no, code: "invalid_argument", writer: pwa_writer, pack: nothing, message: pwa_options_check.message}
        end
        set pwa_writer.chunks to push(pwa_writer.chunks, pwa_chunk)
        set pwa_writer.bytes to pwa_writer.bytes + pwa_chunk.size
        if pwa_writer.bytes >= pwa_writer.target then
            set pwa_flush to write_pack(pwa_writer.store, pwa_writer.master, pwa_writer.chunks, pwa_options)
            if result_locally_failed(pwa_flush) then
                set pwa_writer.errors to push(pwa_writer.errors, pwa_flush.message)
                give back {ok: no, code: pwa_flush.code, writer: pwa_writer, pack: nothing, message: pwa_flush.message}
            end
            if pwa_flush.remote_ok is no then
                set pwa_writer.remote_ok to no
                set pwa_writer.remote_msg to pwa_flush.message
            end
            if pwa_flush.pack is not nothing then
                set pwa_writer.packs to push(pwa_writer.packs, pwa_flush.pack)
            end
            set pwa_writer.chunks to []
            set pwa_writer.bytes to 0
            if pwa_writer.remote_ok is no then
                give back {ok: no, partial: yes, local_ok: yes, code: "", writer: pwa_writer, pack: pwa_flush.pack, remote_ok: no, degraded: yes, message: pwa_writer.remote_msg}
            end
            give back {ok: yes, code: "", writer: pwa_writer, pack: pwa_flush.pack, remote_ok: yes, message: ""}
        end
        if pwa_writer.remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, code: "", writer: pwa_writer, pack: nothing, remote_ok: no, degraded: yes, message: pwa_writer.remote_msg}
        end
        give back {ok: yes, code: "", writer: pwa_writer, pack: nothing, remote_ok: yes, message: ""}
    end

    to pack_writer_finish(pwf_writer, pwf_options)
        set pwf_options_check to option_record_validate(pwf_options, ["part_size", "upload_id"], "pack write")
        if pwf_options_check.ok is no then
            give back {ok: no, code: "invalid_argument", writer: pwf_writer, pack: nothing, message: pwf_options_check.message}
        end
        set pwf_flush to write_pack(pwf_writer.store, pwf_writer.master, pwf_writer.chunks, pwf_options)
        if result_locally_failed(pwf_flush) then
            set pwf_writer.errors to push(pwf_writer.errors, pwf_flush.message)
            give back {ok: no, code: pwf_flush.code, writer: pwf_writer, pack: nothing, message: pwf_flush.message}
        end
        if pwf_flush.remote_ok is no then
            set pwf_writer.remote_ok to no
            set pwf_writer.remote_msg to pwf_flush.message
        end
        if pwf_flush.pack is not nothing then
            set pwf_writer.packs to push(pwf_writer.packs, pwf_flush.pack)
        end
        set pwf_writer.chunks to []
        set pwf_writer.bytes to 0
        if pwf_writer.remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, code: "", writer: pwf_writer, pack: pwf_flush.pack, remote_ok: no, degraded: yes, message: pwf_writer.remote_msg}
        end
        give back {ok: yes, code: "", writer: pwf_writer, pack: pwf_flush.pack, remote_ok: yes, message: ""}
    end

    // ---- Source collection ------------------------------------------------

    to path_exclusion_boundary(peb_text, peb_index, peb_len)
        // Character-indexed helper retained for direct callers.
        if peb_index < 0 or peb_index >= peb_len then
            give back yes
        end
        if contains("/._-", text.slice(peb_text, peb_index, 1)) then
            give back yes
        end
        give back no
    end

    to path_exclusion_boundary_hex(pebh_hex, pebh_index, pebh_len)
        // Byte-indexed boundary check over lowercase hex (2 chars per byte),
        // matching the byte-length validation/size caps exactly.
        if pebh_index < 0 or pebh_index >= pebh_len then
            give back yes
        end
        if not is_text(pebh_hex) then
            give back yes
        end
        set pebh_pair to text.slice(pebh_hex, pebh_index * 2, 2)
        if pebh_pair is "2f" or pebh_pair is "2e" or pebh_pair is "5f" or pebh_pair is "2d" then
            give back yes
        end
        give back no
    end

    to validate_excludes(ve_patterns)
        if ve_patterns is nothing then
            give back {ok: yes, excludes: [], message: ""}
        end
        if not is_list(ve_patterns) then
            give back {ok: no, excludes: [], message: "Backup excludes must be a list of text patterns."}
        end
        if length(ve_patterns) > MAX_EXCLUDE_PATTERNS then
            give back {ok: no, excludes: [], message: "Backup has too many exclude patterns; the maximum is " + to_text(MAX_EXCLUDE_PATTERNS) + "."}
        end
        set ve_total to 0
        set ve_out to []
        for each ve_pattern in ve_patterns
            if not is_text(ve_pattern) then
                give back {ok: no, excludes: [], message: "Backup exclude patterns must be text."}
            end
            set ve_bytes_ok to no
            set ve_bytes to 0
            try
                set ve_bytes to length(bytes.from_text(ve_pattern))
                set ve_bytes_ok to yes
            catch ve_bytes_error
                set ve_bytes_ok to no
            end
            if ve_bytes_ok is no then
                give back {ok: no, excludes: [], message: "Backup exclude pattern is not valid UTF-8."}
            end
            if ve_bytes > MAX_EXCLUDE_PATTERN_BYTES then
                give back {ok: no, excludes: [], message: "Backup exclude pattern exceeds the maximum supported size."}
            end
            if ve_pattern is "" then
                give back {ok: no, excludes: [], message: "Backup exclude patterns must not be empty."}
            end
            set ve_total to ve_total + ve_bytes
            if ve_total > MAX_EXCLUDE_BYTES then
                give back {ok: no, excludes: [], message: "Backup exclude patterns exceed the maximum total size."}
            end
            if text_has_control_char(ve_pattern) is yes then
                give back {ok: no, excludes: [], message: "Backup exclude patterns must not contain control characters."}
            end
            append("ve_out", ve_pattern)
        end
        give back {ok: yes, excludes: ve_out, message: ""}
    end

    to path_pattern_anchored_match_bounded(pmb_path, pmb_pattern, pmb_budget)
        set pmb_steps to 0
        set pmb_work to 0
        if is_record(pmb_budget) then
            if finite_integer(pmb_budget.steps) then
                set pmb_steps to floor(pmb_budget.steps)
            end
            if finite_integer(pmb_budget.work) then
                set pmb_work to floor(pmb_budget.work)
            end
        end
        if pmb_steps < 0 then
            set pmb_steps to 0
        end
        if pmb_work < 0 then
            set pmb_work to 0
        end
        if not is_text(pmb_path) or not is_text(pmb_pattern) or pmb_pattern is "" then
            give back {ok: no, matched: yes, budget: {steps: pmb_steps, work: pmb_work}, message: "Backup exclude path or pattern is malformed."}
        end
        set pmb_path_bytes to []
        set pmb_pattern_bytes to []
        try
            set pmb_path_bytes to bytes.from_text(pmb_path)
            set pmb_pattern_bytes to bytes.from_text(pmb_pattern)
        catch pmb_bytes_error
            give back {ok: no, matched: yes, budget: {steps: pmb_steps, work: pmb_work}, message: "Backup exclude path or pattern is not valid UTF-8."}
        end
        if length(pmb_pattern_bytes) is 0 then
            give back {ok: yes, matched: no, budget: {steps: pmb_steps, work: pmb_work}, message: ""}
        end
        // Normalize to UTF-8 byte offsets via hex so astral/combining/NFD
        // text never mixes character and byte index units. ASCII delimiter
        // bytes cannot occur inside multibyte UTF-8 sequences.
        set pmb_path_hex to hex.encode(pmb_path_bytes)
        set pmb_pattern_hex to hex.encode(pmb_pattern_bytes)
        set pmb_len to length(pmb_path_bytes)
        set pmb_plen to length(pmb_pattern_bytes)
        if pmb_plen > pmb_len then
            give back {ok: yes, matched: no, budget: {steps: pmb_steps, work: pmb_work}, message: ""}
        end
        set pmb_work to pmb_work + pmb_plen + 1
        if pmb_work > MAX_EXCLUDE_WORK then
            give back {ok: no, matched: yes, budget: {steps: pmb_steps, work: pmb_work}, message: "Backup exclude matching exceeded the maximum work budget."}
        end
        if pmb_steps >= MAX_EXCLUDE_MATCH_STEPS then
            give back {ok: no, matched: yes, budget: {steps: pmb_steps, work: pmb_work}, message: "Backup exclude matching exceeded the maximum step budget."}
        end
        if pmb_path_hex is pmb_pattern_hex then
            give back {ok: yes, matched: yes, budget: {steps: pmb_steps, work: pmb_work}, message: ""}
        end
        if starts_with(pmb_path_hex, pmb_pattern_hex) then
            // True containment semantics: CLI documents --exclude TEXT as
            // skipping paths containing TEXT, including non-segment matches.
            give back {ok: yes, matched: yes, budget: {steps: pmb_steps, work: pmb_work}, message: ""}
        end
        set pmb_scan to 1
        while pmb_scan < pmb_len
            set pmb_remaining to pmb_len - pmb_scan
            if pmb_steps + 1 > MAX_EXCLUDE_MATCH_STEPS then
                give back {ok: no, matched: yes, budget: {steps: pmb_steps, work: pmb_work}, message: "Backup exclude matching exceeded the maximum step budget."}
            end
            if pmb_work + pmb_remaining + pmb_plen > MAX_EXCLUDE_WORK then
                give back {ok: no, matched: yes, budget: {steps: pmb_steps, work: pmb_work}, message: "Backup exclude matching exceeded the maximum work budget."}
            end
            set pmb_steps to pmb_steps + 1
            set pmb_work to pmb_work + pmb_remaining + pmb_plen
            set pmb_rest_hex to text.slice(pmb_path_hex, pmb_scan * 2, pmb_remaining * 2)
            set pmb_rel_hex to text.index_of(pmb_rest_hex, pmb_pattern_hex)
            if pmb_rel_hex is nothing then
                break
            end
            if pmb_rel_hex % 2 is not 0 then
                // Ignore a nibble-misaligned accidental hex substring.
                set pmb_scan to pmb_scan + floor(pmb_rel_hex / 2) + 1
            else
                set pmb_pos to pmb_scan + floor(pmb_rel_hex / 2)
                give back {ok: yes, matched: yes, budget: {steps: pmb_steps, work: pmb_work}, message: ""}
            end
        end
        give back {ok: yes, matched: no, budget: {steps: pmb_steps, work: pmb_work}, message: ""}
    end

    to path_pattern_anchored_match(pam_path, pam_pattern)
        set pam_result to path_pattern_anchored_match_bounded(pam_path, pam_pattern, {steps: 0, work: 0})
        if pam_result.ok is no then
            // Fail closed on exhausted matching budgets.
            give back yes
        end
        give back pam_result.matched
    end

    to path_excluded_bounded(peb_path, peb_full, peb_patterns, peb_budget)
        set peb_steps to 0
        set peb_work to 0
        if is_record(peb_budget) then
            if finite_integer(peb_budget.steps) then
                set peb_steps to floor(peb_budget.steps)
            end
            if finite_integer(peb_budget.work) then
                set peb_work to floor(peb_budget.work)
            end
        end
        if peb_steps < 0 then
            set peb_steps to 0
        end
        if peb_work < 0 then
            set peb_work to 0
        end
        set peb_state to {steps: peb_steps, work: peb_work}
        if not is_list(peb_patterns) then
            give back {ok: no, excluded: yes, budget: peb_state, message: "Backup exclude patterns must be a list."}
        end
        if not is_text(peb_path) or not is_text(peb_full) then
            give back {ok: no, excluded: yes, budget: peb_state, message: "Backup exclude path is malformed."}
        end
        if length(peb_patterns) > MAX_EXCLUDE_PATTERNS then
            give back {ok: no, excluded: yes, budget: peb_state, message: "Backup has too many exclude patterns; the maximum is " + to_text(MAX_EXCLUDE_PATTERNS) + "."}
        end
        for each peb_pattern in peb_patterns
            if not is_text(peb_pattern) then
                give back {ok: no, excluded: yes, budget: peb_state, message: "Backup exclude patterns must be text."}
            end
            if peb_pattern is "" then
                give back {ok: no, excluded: yes, budget: peb_state, message: "Backup exclude patterns must not be empty."}
            end
            set peb_pattern_bytes_ok to no
            try
                if length(bytes.from_text(peb_pattern)) <= MAX_EXCLUDE_PATTERN_BYTES then
                    set peb_pattern_bytes_ok to yes
                end
            catch peb_pattern_bytes_error
                set peb_pattern_bytes_ok to no
            end
            if peb_pattern_bytes_ok is no then
                give back {ok: no, excluded: yes, budget: peb_state, message: "Backup exclude pattern is malformed or exceeds the maximum supported size."}
            end
            set peb_rel_result to path_pattern_anchored_match_bounded(peb_path, peb_pattern, peb_state)
            set peb_state to peb_rel_result.budget
            if peb_rel_result.ok is no then
                give back {ok: no, excluded: yes, budget: peb_state, message: peb_rel_result.message}
            end
            if peb_rel_result.matched is yes then
                give back {ok: yes, excluded: yes, budget: peb_state, message: ""}
            end
            set peb_full_result to path_pattern_anchored_match_bounded(peb_full, peb_pattern, peb_state)
            set peb_state to peb_full_result.budget
            if peb_full_result.ok is no then
                give back {ok: no, excluded: yes, budget: peb_state, message: peb_full_result.message}
            end
            if peb_full_result.matched is yes then
                give back {ok: yes, excluded: yes, budget: peb_state, message: ""}
            end
        end
        give back {ok: yes, excluded: no, budget: peb_state, message: ""}
    end

    to path_excluded(pe_path, pe_full, pe_patterns)
        set pe_result to path_excluded_bounded(pe_path, pe_full, pe_patterns, {steps: 0, work: 0})
        if pe_result.ok is no then
            // Fail closed on exhausted or malformed exclude budgets.
            give back yes
        end
        give back pe_result.excluded
    end

    to list_directory_names_sorted_capped(ldnsc_dir, ldnsc_cap)
        if not is_text(ldnsc_dir) or ldnsc_dir is "" then
            give back {ok: no, names: [], message: "Cannot list backup source directory: " + to_text(ldnsc_dir)}
        end
        if finite_integer(ldnsc_cap) is no or ldnsc_cap < 0 then
            give back {ok: no, names: [], message: "Invalid backup source directory listing cap."}
        end
        set ldnsc_raw to []
        try
            set ldnsc_raw to path.list(ldnsc_dir)
        catch ldnsc_list_error
            give back {ok: no, names: [], message: "Cannot list backup source directory: " + ldnsc_dir}
        end
        if not is_list(ldnsc_raw) then
            give back {ok: no, names: [], message: "Cannot list backup source directory: " + ldnsc_dir}
        end
        if length(ldnsc_raw) > floor(ldnsc_cap) then
            give back {ok: no, names: [], message: "Backup source tree exceeds the maximum entry count (" + to_text(MAX_SOURCE_ENTRIES) + ")."}
        end
        set ldnsc_sorted to []
        try
            set ldnsc_sorted to sort(ldnsc_raw)
        catch ldnsc_sort_error
            give back {ok: no, names: [], message: "Cannot list backup source directory: " + ldnsc_dir}
        end
        give back {ok: yes, names: ldnsc_sorted, message: ""}
    end

    to source_collection_limits()
        give back {max_entries: MAX_SOURCE_ENTRIES, max_directories: MAX_SOURCE_DIRECTORIES, max_file_bytes: MAX_SOURCE_FILE_BYTES, max_total_bytes: MAX_SOURCE_TOTAL_BYTES}
    end

    to collect_source_files(csf_sources, csf_excludes)
        set csf_entries to []
        if not is_list(csf_sources) then
            give back {ok: no, entries: [], message: "Backup sources must be a list."}
        end
        set csf_excludes_check to validate_excludes(csf_excludes)
        if csf_excludes_check.ok is no then
            give back {ok: no, entries: [], message: csf_excludes_check.message}
        end
        set csf_excludes to csf_excludes_check.excludes
        set csf_exclude_budget to {steps: 0, work: 0}
        set csf_directories to 0
        set csf_entries_seen to 0
        // Incremental pre-read byte accounting: reject as soon as declared
        // entry sizes exceed MAX_SOURCE_TOTAL_BYTES, before any file content
        // is read or hashed. This bounds collection work even for an
        // attacker-controlled tree of many maximum-size files.
        set csf_declared_total to 0
        if length(csf_sources) > MAX_SNAPSHOT_PATHS then
            give back {ok: no, entries: [], message: "Backup has too many source paths; the maximum is " + to_text(MAX_SNAPSHOT_PATHS) + "."}
        end
        for each csf_source in csf_sources
            if not is_text(csf_source) or csf_source is "" then
                give back {ok: no, entries: [], message: "Backup source path is malformed."}
            end
            set csf_source_len to safe_text_byte_length_capped(csf_source, MAX_SNAPSHOT_PATH_BYTES + 1)
            if csf_source_len < 0 then
                give back {ok: no, entries: [], message: "Backup source path is not valid UTF-8."}
            end
            if csf_source_len > MAX_SNAPSHOT_PATH_BYTES then
                give back {ok: no, entries: [], message: "Backup source path exceeds the maximum supported size."}
            end
            if text_has_control_char(csf_source) is yes then
                give back {ok: no, entries: [], message: "Backup source path contains control characters."}
            end
            set csf_source_stat to safe_lstat(csf_source)
            if csf_source_stat is nothing or not is_record(csf_source_stat) then
                give back {ok: no, entries: [], message: "Backup source not found: " + csf_source}
            end
            if csf_source_stat.is_symlink is yes or csf_source_stat.kind is "symlink" then
                give back {ok: no, entries: [], message: "Refusing symlink backup source (possible symlink cycle or escape beyond maximum depth): " + csf_source}
            end
            set csf_source_real to path_real_text(csf_source)
            if csf_source_real is "" then
                give back {ok: no, entries: [], message: "Cannot resolve backup source: " + csf_source}
            end
            if csf_source_stat.kind is "directory" then
                set csf_directories to csf_directories + 1
                if csf_directories > MAX_SOURCE_DIRECTORIES then
                    give back {ok: no, entries: [], message: "Backup source tree exceeds the maximum directory count (" + to_text(MAX_SOURCE_DIRECTORIES) + ")."}
                end
                set csf_stack to [{dir: csf_source, rel: "", depth: 0}]
                while length(csf_stack) > 0
                    set csf_frame to csf_stack[length(csf_stack) - 1]
                    set csf_stack to take(csf_stack, length(csf_stack) - 1)
                    if floor(csf_frame.depth) >= MAX_SOURCE_DEPTH then
                        give back {ok: no, entries: [], message: "Backup source tree exceeds the maximum depth (possible symlink cycle): " + csf_source}
                    end
                    // Cap and reject an oversized raw listing before sorting so
                    // an attacker-controlled directory cannot force unbounded
                    // sort work ahead of the entry-count check.
                    set csf_listed to list_directory_names_sorted_capped(csf_frame.dir, MAX_SOURCE_ENTRIES)
                    if csf_listed.ok is no then
                        give back {ok: no, entries: [], message: csf_listed.message}
                    end
                    set csf_names to csf_listed.names
                    for each csf_name in csf_names
                        if not is_text(csf_name) or csf_name is "" or csf_name is "." or csf_name is ".." or contains(csf_name, "/") or contains(csf_name, "\\") then
                            give back {ok: no, entries: [], message: "Backup source contains an unsafe child name."}
                        end
                        set csf_full to path_join_text(csf_frame.dir, csf_name)
                        if csf_full is "" then
                            give back {ok: no, entries: [], message: "Cannot resolve backup source child: " + csf_name}
                        end
                        set csf_rel to csf_name
                        if csf_frame.rel is not "" then
                            set csf_rel to csf_frame.rel + "/" + csf_name
                        end
                        // Apply excludes before entry/directory accounting and
                        // before descending. An excluded subtree is pruned so it
                        // cannot consume MAX_SOURCE_ENTRIES/MAX_SOURCE_DIRECTORIES
                        // or incur list/stat work below the excluded directory.
                        set csf_exclude_result to path_excluded_bounded(csf_rel, csf_full, csf_excludes, csf_exclude_budget)
                        set csf_exclude_budget to csf_exclude_result.budget
                        if csf_exclude_result.ok is no then
                            give back {ok: no, entries: [], message: csf_exclude_result.message}
                        end
                        if csf_exclude_result.excluded is no then
                            set csf_entries_seen to csf_entries_seen + 1
                            if csf_entries_seen > MAX_SOURCE_ENTRIES then
                                give back {ok: no, entries: [], message: "Backup source tree exceeds the maximum entry count (" + to_text(MAX_SOURCE_ENTRIES) + ")."}
                            end
                            set csf_child_stat to safe_lstat(csf_full)
                            if csf_child_stat is nothing or not is_record(csf_child_stat) then
                                give back {ok: no, entries: [], message: "Cannot inspect backup source child: " + csf_full}
                            end
                            if csf_child_stat.is_symlink is yes or csf_child_stat.kind is "symlink" then
                                give back {ok: no, entries: [], message: "Refusing symlink in backup source (possible symlink cycle or escape beyond maximum depth): " + csf_full}
                            end
                            set csf_child_real to path_real_text(csf_full)
                            if csf_child_real is "" or path_is_under(csf_source_real, csf_child_real) is no then
                                give back {ok: no, entries: [], message: "Backup source child escapes its source root: " + csf_full}
                            end
                            if csf_child_stat.kind is "directory" then
                                set csf_directories to csf_directories + 1
                                if csf_directories > MAX_SOURCE_DIRECTORIES then
                                    give back {ok: no, entries: [], message: "Backup source tree exceeds the maximum directory count (" + to_text(MAX_SOURCE_DIRECTORIES) + ")."}
                                end
                                append("csf_stack", {dir: csf_full, rel: csf_rel, depth: floor(csf_frame.depth) + 1})
                            else if csf_child_stat.kind is "file" then
                                if valid_nonnegative_integer(csf_child_stat.size, MAX_SOURCE_FILE_BYTES) is no then
                                    give back {ok: no, entries: [], message: "Backup source file exceeds the maximum supported size or has an invalid size: " + csf_full + "."}
                                end
                                set csf_declared_total to csf_declared_total + floor(csf_child_stat.size)
                                if csf_declared_total > MAX_SOURCE_TOTAL_BYTES then
                                    give back {ok: no, entries: [], message: "Backup sources exceed the maximum total size (" + to_text(MAX_SOURCE_TOTAL_BYTES) + " bytes)."}
                                end
                                append("csf_entries", {path: csf_rel, source: csf_full, root_real: csf_source_real, real: csf_child_real, size: csf_child_stat.size, digest: ""})
                            else
                                give back {ok: no, entries: [], message: "Refusing unsupported backup source entry type: " + csf_full}
                            end
                        end
                    end
                end
            else if csf_source_stat.kind is "file" then
                set csf_name to path.filename(csf_source)
                if csf_name is nothing then
                    set csf_name to csf_source
                end
                set csf_exclude_result to path_excluded_bounded(to_text(csf_name), csf_source, csf_excludes, csf_exclude_budget)
                set csf_exclude_budget to csf_exclude_result.budget
                if csf_exclude_result.ok is no then
                    give back {ok: no, entries: [], message: csf_exclude_result.message}
                end
                if csf_exclude_result.excluded is no then
                    if valid_nonnegative_integer(csf_source_stat.size, MAX_SOURCE_FILE_BYTES) is no then
                        give back {ok: no, entries: [], message: "Backup source file exceeds the maximum supported size or has an invalid size: " + csf_source + "."}
                    end
                    set csf_declared_total to csf_declared_total + floor(csf_source_stat.size)
                    if csf_declared_total > MAX_SOURCE_TOTAL_BYTES then
                        give back {ok: no, entries: [], message: "Backup sources exceed the maximum total size (" + to_text(MAX_SOURCE_TOTAL_BYTES) + " bytes)."}
                    end
                    append("csf_entries", {path: to_text(csf_name), source: csf_source, root_real: csf_source_real, real: csf_source_real, size: csf_source_stat.size, digest: ""})
                end
            else
                give back {ok: no, entries: [], message: "Refusing unsupported backup source type: " + csf_source}
            end
        end
        set csf_sorted to sort(csf_entries, "path")
        set csf_seen_keys to []
        for each csf_entry in csf_sorted
            append("csf_seen_keys", canonical_restore_path_key(csf_entry.path))
        end
        if has_duplicates(csf_seen_keys) is yes then
            give back {ok: no, entries: [], message: "Duplicate backup path detected."}
        end
        if canonical_paths_have_prefix_conflict(csf_seen_keys) is yes then
            give back {ok: no, entries: [], message: "Backup source path is the parent of another source path (canonical path prefix conflict)."}
        end
        if length(csf_sorted) > MAX_SNAPSHOT_FILES then
            give back {ok: no, entries: [], message: "Backup contains too many files; the maximum is " + to_text(MAX_SNAPSHOT_FILES) + "."}
        end
        set csf_total_size to 0
        for each csf_entry in csf_sorted
            if valid_snapshot_path_text(csf_entry.path) is no then
                give back {ok: no, entries: [], message: "Backup source contains an unsafe path: " + to_text(csf_entry.path)}
            end
            if valid_nonnegative_integer(csf_entry.size, MAX_SOURCE_FILE_BYTES) is no then
                give back {ok: no, entries: [], message: "Backup source file exceeds the maximum supported size or has an invalid size: " + csf_entry.path + "."}
            end
            set csf_total_size to csf_total_size + floor(csf_entry.size)
            if csf_total_size > MAX_SOURCE_TOTAL_BYTES then
                give back {ok: no, entries: [], message: "Backup sources exceed the maximum total size (" + to_text(MAX_SOURCE_TOTAL_BYTES) + " bytes)."}
            end
        end
        // Compute collection-time content digests only after every path and
        // aggregate-size invariant passed. Accepted trees are bounded by
        // MAX_SOURCE_TOTAL_BYTES, so hashing work is bounded as well. Build a
        // new entry list because records/lists have value semantics.
        set csf_digested to []
        for each csf_digest_entry in csf_sorted
            set csf_digest_value to source_collect_digest(csf_digest_entry.source, csf_digest_entry.size)
            append("csf_digested", {path: csf_digest_entry.path, source: csf_digest_entry.source, root_real: csf_digest_entry.root_real, real: csf_digest_entry.real, size: csf_digest_entry.size, digest: csf_digest_value})
        end
        give back {ok: yes, entries: csf_digested, message: ""}
    end

    // ---- Snapshots --------------------------------------------------------

    to snapshot_unsigned(su_snapshot)
        give back {version: su_snapshot.version, parent: su_snapshot.parent, time: su_snapshot.time, host: su_snapshot.host, tags: su_snapshot.tags, paths: su_snapshot.paths, summary: su_snapshot.summary, files: su_snapshot.files}
    end

    to snapshot_digest(sd_snapshot)
        give back hash.sha256(json.stringify(snapshot_unsigned(sd_snapshot)))
    end

    to valid_snapshot_metadata(vsm_meta)
        if vsm_meta is nothing then
            give back yes
        end
        if not is_record(vsm_meta) then
            give back no
        end
        set vsm_size to 0
        try
            set vsm_size to length(bytes.from_text(json.stringify(vsm_meta)))
        catch vsm_size_error
            give back no
        end
        if vsm_size > MAX_SNAPSHOT_TAG_BYTES * 4 then
            give back no
        end
        set vsm_path to vsm_meta.path
        if vsm_path is not nothing then
            if is_text(vsm_path) is no then
                give back no
            end
            if valid_snapshot_path_text(vsm_path) is no then
                give back no
            end
        end
        set vsm_mode to vsm_meta.mode
        if vsm_mode is not nothing then
            if is_text(vsm_mode) is no then
                give back no
            end
            if vsm_mode is "" then
                give back no
            end
            set vsm_mode_len to safe_text_byte_length_capped(vsm_mode, 33)
            if vsm_mode_len < 0 or vsm_mode_len > 32 then
                give back no
            end
            if text_has_control_char(vsm_mode) is yes then
                give back no
            end
        end
        set vsm_owner to vsm_meta.owner
        if vsm_owner is not nothing then
            if is_text(vsm_owner) is no then
                give back no
            end
            set vsm_owner_len to safe_text_byte_length_capped(vsm_owner, MAX_SNAPSHOT_TAG_BYTES + 1)
            if vsm_owner_len < 0 or vsm_owner_len > MAX_SNAPSHOT_TAG_BYTES then
                give back no
            end
            if text_has_control_char(vsm_owner) is yes then
                give back no
            end
        end
        set vsm_mtime to vsm_meta.mtime
        if vsm_mtime is not nothing then
            if valid_nonnegative_integer(vsm_mtime, MAX_SAFE_INTEGER) is no then
                give back no
            end
        end
        give back yes
    end

    to load_snapshot_budget(lsr_repo, lsr_id, lsr_input_budget)
        set lsr_budget to lsr_input_budget
        if not is_record(lsr_budget) then
            set lsr_budget to validation_budget_new()
        end
        set lsr_id_res to is_valid_id_budget(lsr_id, lsr_budget)
        set lsr_budget to lsr_id_res.budget
        if lsr_id_res.ok is no then
            give back {ok: no, snapshot: nothing, message: "Snapshot id is malformed.", budget: lsr_budget}
        end
        set lsr_read to store_get_capped(lsr_repo.store, snapshot_key(lsr_id), MAX_SNAPSHOT_TOKEN_CHARS)
        if lsr_read.ok is no or lsr_read.found is no then
            give back {ok: no, snapshot: nothing, message: "Snapshot not found: " + lsr_id, budget: lsr_budget}
        end
        set lsr_token_len to safe_text_byte_length_capped(lsr_read.text, MAX_SNAPSHOT_TOKEN_CHARS)
        if lsr_read.oversized is yes or lsr_token_len < 0 or lsr_token_len > MAX_SNAPSHOT_TOKEN_CHARS then
            give back {ok: no, snapshot: nothing, message: "Snapshot exceeds the maximum supported size: " + lsr_id, budget: lsr_budget}
        end
        set lsr_token_charge to validation_budget_charge(lsr_budget, lsr_token_len)
        if lsr_token_charge.ok is no then
            give back {ok: no, snapshot: nothing, message: "Snapshot validation exceeded the aggregate validation budget: " + lsr_id, budget: lsr_budget}
        end
        set lsr_budget to lsr_token_charge.budget
        set lsr_opened to open_object(lsr_repo.master_key, lsr_read.text, "snapshot:" + lsr_id)
        if lsr_opened.ok is no then
            give back {ok: no, snapshot: nothing, message: "Cannot decrypt snapshot " + lsr_id + " (filename or object identity mismatch).", budget: lsr_budget}
        end
        set lsr_snapshot_bytes to safe_text_byte_length_capped(lsr_opened.value, MAX_SNAPSHOT_BYTES + 1)
        if lsr_snapshot_bytes < 0 then
            give back {ok: no, snapshot: nothing, message: "Snapshot plaintext is not valid UTF-8: " + lsr_id, budget: lsr_budget}
        end
        if lsr_snapshot_bytes > MAX_SNAPSHOT_BYTES then
            give back {ok: no, snapshot: nothing, message: "Snapshot exceeds the maximum supported size: " + lsr_id, budget: lsr_budget}
        end
        set lsr_text_charge to validation_budget_charge(lsr_budget, lsr_snapshot_bytes)
        if lsr_text_charge.ok is no then
            give back {ok: no, snapshot: nothing, message: "Snapshot validation exceeded the aggregate validation budget: " + lsr_id, budget: lsr_budget}
        end
        set lsr_budget to lsr_text_charge.budget
        set lsr_snapshot to nothing
        try
            set lsr_snapshot to json.parse(lsr_opened.value)
        catch lsr_parse_error
            give back {ok: no, snapshot: nothing, message: "Snapshot is not valid JSON: " + lsr_id, budget: lsr_budget}
        end
        if not is_record(lsr_snapshot) then
            give back {ok: no, snapshot: nothing, message: "Snapshot is malformed: " + lsr_id, budget: lsr_budget}
        end
        if lsr_snapshot.version is not FORMAT_VERSION then
            give back {ok: no, snapshot: nothing, message: "Unsupported snapshot version: " + lsr_id, budget: lsr_budget}
        end
        if not is_list(lsr_snapshot.files) or not is_record(lsr_snapshot.summary) then
            give back {ok: no, snapshot: nothing, message: "Snapshot is malformed: " + lsr_id, budget: lsr_budget}
        end
        if length(lsr_snapshot.files) > MAX_SNAPSHOT_FILES then
            give back {ok: no, snapshot: nothing, message: "Snapshot contains too many files; the maximum is " + to_text(MAX_SNAPSHOT_FILES) + ": " + lsr_id, budget: lsr_budget}
        end
        if valid_nonnegative_integer(lsr_snapshot.summary.files, nothing) is no or valid_nonnegative_integer(lsr_snapshot.summary.bytes, nothing) is no or valid_nonnegative_integer(lsr_snapshot.summary.chunks, nothing) is no then
            give back {ok: no, snapshot: nothing, message: "Snapshot summary is malformed: " + lsr_id, budget: lsr_budget}
        end
        if lsr_snapshot.summary.files > MAX_SNAPSHOT_FILES or lsr_snapshot.summary.chunks > MAX_SNAPSHOT_CHUNKS or lsr_snapshot.summary.bytes > MAX_SOURCE_TOTAL_BYTES then
            give back {ok: no, snapshot: nothing, message: "Snapshot summary exceeds supported limits: " + lsr_id, budget: lsr_budget}
        end
        if not is_list(lsr_snapshot.paths) then
            give back {ok: no, snapshot: nothing, message: "Snapshot paths are malformed: " + lsr_id, budget: lsr_budget}
        end
        if length(lsr_snapshot.paths) > MAX_SNAPSHOT_PATHS then
            give back {ok: no, snapshot: nothing, message: "Snapshot contains too many paths; the maximum is " + to_text(MAX_SNAPSHOT_PATHS) + ": " + lsr_id, budget: lsr_budget}
        end
        for each lsr_path in lsr_snapshot.paths
            if not is_text(lsr_path) or lsr_path is "" then
                give back {ok: no, snapshot: nothing, message: "Snapshot paths are malformed: " + lsr_id, budget: lsr_budget}
            end
            set lsr_path_len to safe_text_byte_length_capped(lsr_path, MAX_SNAPSHOT_PATH_BYTES + 1)
            if lsr_path_len < 0 then
                give back {ok: no, snapshot: nothing, message: "Snapshot path is not valid UTF-8: " + lsr_id, budget: lsr_budget}
            end
            if lsr_path_len > MAX_SNAPSHOT_PATH_BYTES then
                give back {ok: no, snapshot: nothing, message: "Snapshot path exceeds the maximum supported size: " + lsr_id, budget: lsr_budget}
            end
            if text_has_control_char(lsr_path) is yes then
                give back {ok: no, snapshot: nothing, message: "Snapshot path contains control characters: " + lsr_id, budget: lsr_budget}
            end
        end
        if lsr_snapshot.tags is not nothing and not is_list(lsr_snapshot.tags) then
            give back {ok: no, snapshot: nothing, message: "Snapshot tags are malformed: " + lsr_id, budget: lsr_budget}
        end
        if is_list(lsr_snapshot.tags) then
            if length(lsr_snapshot.tags) > MAX_SNAPSHOT_TAGS then
                give back {ok: no, snapshot: nothing, message: "Snapshot contains too many tags; the maximum is " + to_text(MAX_SNAPSHOT_TAGS) + ": " + lsr_id, budget: lsr_budget}
            end
            for each lsr_tag in lsr_snapshot.tags
                if not is_text(lsr_tag) then
                    give back {ok: no, snapshot: nothing, message: "Snapshot tags are malformed: " + lsr_id, budget: lsr_budget}
                end
                set lsr_tag_len to safe_text_byte_length_capped(lsr_tag, MAX_SNAPSHOT_TAG_BYTES + 1)
                if lsr_tag_len < 0 then
                    give back {ok: no, snapshot: nothing, message: "Snapshot tag is not valid UTF-8: " + lsr_id, budget: lsr_budget}
                end
                if lsr_tag_len > MAX_SNAPSHOT_TAG_BYTES then
                    give back {ok: no, snapshot: nothing, message: "Snapshot tag exceeds the maximum supported size: " + lsr_id, budget: lsr_budget}
                end
                if text_has_control_char(lsr_tag) is yes then
                    give back {ok: no, snapshot: nothing, message: "Snapshot tag contains control characters: " + lsr_id, budget: lsr_budget}
                end
            end
        end
        if not is_text(lsr_snapshot.host) or is_number(lsr_snapshot.time) is no then
            give back {ok: no, snapshot: nothing, message: "Snapshot metadata is malformed: " + lsr_id, budget: lsr_budget}
        end
        if valid_snapshot_text_field(lsr_snapshot.host, MAX_SNAPSHOT_TAG_BYTES, no) is no then
            give back {ok: no, snapshot: nothing, message: "Snapshot host is malformed or contains control characters: " + lsr_id, budget: lsr_budget}
        end
        if valid_nonnegative_integer(lsr_snapshot.time, nothing) is no then
            give back {ok: no, snapshot: nothing, message: "Snapshot metadata is malformed: " + lsr_id, budget: lsr_budget}
        end
        if lsr_snapshot.parent is not nothing and lsr_snapshot.parent is not "" then
            set lsr_parent_res to is_valid_id_budget(lsr_snapshot.parent, lsr_budget)
            set lsr_budget to lsr_parent_res.budget
            if lsr_parent_res.ok is no then
                give back {ok: no, snapshot: nothing, message: "Snapshot parent id is malformed: " + lsr_id, budget: lsr_budget}
            end
        end
        set lsr_bad_entry to no
        set lsr_total_files to 0
        set lsr_total_bytes to 0
        set lsr_total_chunks to 0
        set lsr_seen_paths to collections.defaultdict(no)
        set lsr_seen_keys to []
        for each lsr_file in lsr_snapshot.files
            set lsr_total_files to lsr_total_files + 1
            if is_record(lsr_file) and is_text(lsr_file.path) and valid_snapshot_path_text(lsr_file.path) is yes then
                set lsr_path_key to canonical_restore_path_key(lsr_file.path)
                if collections.get(lsr_seen_paths, lsr_path_key).value is yes then
                    give back {ok: no, snapshot: nothing, message: "Duplicate restore path " + lsr_file.path + " in snapshot: " + lsr_id, budget: lsr_budget}
                end
                set lsr_seen_paths to collections.put(lsr_seen_paths, lsr_path_key, yes)
                append("lsr_seen_keys", lsr_path_key)
            end
            if not is_record(lsr_file) then
                set lsr_bad_entry to yes
            else if not is_text(lsr_file.path) then
                set lsr_bad_entry to yes
            else if valid_snapshot_path_text(lsr_file.path) is no then
                give back {ok: no, snapshot: nothing, message: "Snapshot contains a malformed file entry or unsafe restore path: " + lsr_id, budget: lsr_budget}
            else if valid_snapshot_metadata(lsr_file.metadata) is no then
                set lsr_bad_entry to yes
            else if valid_nonnegative_integer(lsr_file.size, MAX_SOURCE_FILE_BYTES) is no then
                set lsr_bad_entry to yes
            else if not is_list(lsr_file.chunks) then
                set lsr_bad_entry to yes
            else
                set lsr_file_bytes to 0
                for each lsr_chunk in lsr_file.chunks
                    set lsr_total_chunks to lsr_total_chunks + 1
                    if lsr_total_chunks > MAX_SNAPSHOT_CHUNKS then
                        set lsr_bad_entry to yes
                    end
                    if not is_record(lsr_chunk) then
                        set lsr_bad_entry to yes
                    else
                        set lsr_chunk_id_res to is_valid_id_budget(lsr_chunk.id, lsr_budget)
                        set lsr_budget to lsr_chunk_id_res.budget
                        if lsr_chunk_id_res.ok is no then
                            set lsr_bad_entry to yes
                        else if valid_nonnegative_integer(lsr_chunk.size, MAX_CHUNK_BYTES) is no then
                            set lsr_bad_entry to yes
                        else
                            set lsr_file_bytes to lsr_file_bytes + lsr_chunk.size
                        end
                    end
                end
                if lsr_file_bytes is not lsr_file.size then
                    set lsr_bad_entry to yes
                end
                set lsr_total_bytes to lsr_total_bytes + lsr_file.size
                if lsr_total_bytes > MAX_SOURCE_TOTAL_BYTES then
                    set lsr_bad_entry to yes
                end
            end
        end
        if canonical_paths_have_prefix_conflict(lsr_seen_keys) is yes then
            give back {ok: no, snapshot: nothing, message: "Conflicting restore paths (one path is the parent of another) in snapshot: " + lsr_id, budget: lsr_budget}
        end
        if lsr_bad_entry is yes then
            give back {ok: no, snapshot: nothing, message: "Snapshot contains a malformed file or chunk entry: " + lsr_id, budget: lsr_budget}
        end
        if lsr_total_files is not floor(lsr_snapshot.summary.files) or lsr_total_bytes is not floor(lsr_snapshot.summary.bytes) or lsr_total_chunks is not floor(lsr_snapshot.summary.chunks) then
            give back {ok: no, snapshot: nothing, message: "Snapshot summary does not match its files: " + lsr_id, budget: lsr_budget}
        end
        if lsr_snapshot.id is not lsr_id then
            give back {ok: no, snapshot: nothing, message: "Snapshot id does not match its filename: " + lsr_id, budget: lsr_budget}
        end
        if snapshot_digest(lsr_snapshot) is not lsr_snapshot.id then
            give back {ok: no, snapshot: nothing, message: "Snapshot id does not match its content: " + lsr_id, budget: lsr_budget}
        end
        give back {ok: yes, snapshot: lsr_snapshot, message: "", budget: lsr_budget}
    end


    to load_snapshot(lsr_repo, lsr_id)
        set lsr_wrapped to load_snapshot_budget(lsr_repo, lsr_id, validation_budget_new())
        give back {ok: lsr_wrapped.ok, snapshot: lsr_wrapped.snapshot, message: lsr_wrapped.message}
    end

    to key_id_for(kif_master_hex)
        give back slice_hex(hash.sha256("app-restic:key:" + to_text(kif_master_hex)), 0, 32)
    end

    to repo_key_matches(rkm_repo)
        if not is_record(rkm_repo) then
            give back no
        end
        if not is_record(rkm_repo.config) then
            give back no
        end
        if is_hex_text(rkm_repo.config.key_id, 32) is no then
            give back no
        end
        if valid_master_hex(rkm_repo.master_key) is no then
            give back no
        end
        give back secure_text_equal_fixed(key_id_for(rkm_repo.master_key), rkm_repo.config.key_id, 32)
    end

    // Re-read and authenticate the config from the store instead of trusting
    // the in-memory record.  This catches a config tampered after open.
    to check_config_with_floor(cc_repo, cc_floor)
        set cc_read to store_get_capped(cc_repo.store, CONFIG_KEY, MAX_CONFIG_BYTES)
        if cc_read.ok is no or cc_read.found is no then
            give back {ok: no, code: "config_missing", errors: ["Repository config is missing or unreadable."]}
        end
        set cc_text_len to safe_text_byte_length_capped(cc_read.text, MAX_CONFIG_BYTES + 1)
        if cc_read.oversized is yes or (cc_text_len >= 0 and cc_text_len > MAX_CONFIG_BYTES) then
            give back {ok: no, code: "config_corrupt", errors: ["Repository config exceeds the maximum supported size."]}
        end
        if cc_text_len < 0 then
            give back {ok: no, code: "config_corrupt", errors: ["Repository config is not valid UTF-8."]}
        end
        set cc_parsed to nothing
        try
            set cc_parsed to json.parse(cc_read.text)
        catch cc_parse_error
            give back {ok: no, code: "config_corrupt", errors: ["Repository config is not valid JSON."]}
        end
        if not is_record(cc_parsed) then
            give back {ok: no, code: "config_corrupt", errors: ["Repository config is malformed."]}
        end
        set cc_errors to []
        if cc_parsed.version is not FORMAT_VERSION then
            append("cc_errors", "Repository config has an unsupported version.")
        end
        if crypto_format_supported(cc_parsed.crypto_format) is no then
            append("cc_errors", "Repository config has an unsupported crypto_format for its version.")
        end
        if valid_salt_hex(cc_parsed.salt) is no then
            append("cc_errors", "Repository config salt is malformed.")
        end
        if is_number(cc_parsed.iterations) is no then
            append("cc_errors", "Repository config iterations are outside the supported range.")
        else if floor(cc_parsed.iterations) is not cc_parsed.iterations then
            append("cc_errors", "Repository config iterations are outside the supported range.")
        else if floor(cc_parsed.iterations) < cc_floor then
            append("cc_errors", "Repository config iterations are below the production minimum.")
        else if floor(cc_parsed.iterations) > MAX_ITERATIONS then
            append("cc_errors", "Repository config iterations are outside the supported range.")
        end
        if valid_sealed_token(cc_parsed.key) is no or valid_sealed_token(cc_parsed.check) is no then
            append("cc_errors", "Repository config key material is malformed.")
        end
        if cc_parsed.repo_id is not nothing and cc_parsed.repo_id is not "" and is_hex_text(cc_parsed.repo_id, 32) is no then
            append("cc_errors", "Repository config repo id is malformed.")
        end
        if is_hex_text(cc_parsed.key_id, 32) is no then
            append("cc_errors", "Repository config key id is missing or malformed.")
        end
        set cc_chunker to normalize_chunker(cc_parsed.chunker)
        if cc_chunker.ok is no then
            append("cc_errors", "Repository config chunker is malformed.")
        else if chunker_pack_invariant_ok(cc_chunker.chunker) is no then
            append("cc_errors", "Repository config chunker maximum cannot fit in a pack.")
        end
        if valid_master_hex(cc_repo.master_key) is yes then
            if secure_text_equal_fixed(cc_parsed.mac, config_mac(cc_parsed, cc_repo.master_key), 64) is no then
                append("cc_errors", "Repository config authentication code does not match its contents.")
            end
            if is_hex_text(cc_parsed.key_id, 32) is yes then
                if secure_text_equal_fixed(key_id_for(cc_repo.master_key), cc_parsed.key_id, 32) is no then
                    append("cc_errors", "Repository config key id does not match the master key (key mismatch).")
                end
            end
        else
            append("cc_errors", "Repository master key is malformed.")
        end
        if length(cc_errors) > 0 then
            give back {ok: no, code: "config_tampered", errors: cc_errors}
        end
        give back {ok: yes, code: "", errors: []}
    end

    to check_config_for_repo(cc_repo)
        // Internal operations honor only the explicit fixture repo marker so
        // deterministic low-cost test repos keep functioning; callers cannot
        // opt into this via production options or serialized config.
        set ccfr_floor to MIN_PRODUCTION_ITERATIONS
        if is_record(cc_repo) and cc_repo._fixture_weak_kdf is yes then
            set ccfr_floor to MIN_FIXTURE_ITERATIONS
        end
        give back check_config_with_floor(cc_repo, ccfr_floor)
    end

    to check_config(cc_repo)
        // Exported defense-in-depth validation always enforces the single
        // production KDF floor, including for fixture-created weak configs.
        give back check_config_with_floor(cc_repo, MIN_PRODUCTION_ITERATIONS)
    end

    to metadata_for(metadata_value, metadata_path)
        if metadata_value is nothing then
            give back nothing
        end
        if is_record(metadata_value) then
            give back metadata_value
        end
        if is_list(metadata_value) then
            for each metadata_item in metadata_value
                if is_record(metadata_item) then
                    if metadata_item.path is metadata_path then
                        give back metadata_item
                    end
                end
            end
        end
        give back nothing
    end

    to backup_impl(bk_repo, bk_sources, bk_options)
        set bk_options_check to option_record_validate(bk_options, ["time", "host", "tags", "excludes", "dry_run", "force", "min", "max", "divisor", "pack_size", "part_size", "parent", "metadata", "owner", "stale_seconds"], "backup")
        if bk_options_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_options_check.message], message: bk_options_check.message}
        end
        if repo_key_matches(bk_repo) is no then
            give back {ok: no, code: "key_mismatch", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Repository master key does not match config key id (key mismatch)."], message: "Repository master key does not match config key id (key mismatch)."}
        end
        set bk_config_checked to check_config_for_repo(bk_repo)
        if bk_config_checked.ok is no then
            give back {ok: no, code: bk_config_checked.code, repo: bk_repo, snapshot: nothing, summary: nothing, errors: bk_config_checked.errors, message: join(bk_config_checked.errors, " ")}
        end
        set bk_time_opt to option_get(bk_options, "time", time.now().seconds)
        if valid_nonnegative_integer(bk_time_opt, nothing) is no then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Backup time must be a finite non-negative integer."], message: "Backup time must be a finite non-negative integer."}
        end
        set bk_host_opt to option_get(bk_options, "host", DEFAULT_HOST)
        if not is_text(bk_host_opt) then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Backup host must be text."], message: "Backup host must be text."}
        end
        if valid_snapshot_text_field(bk_host_opt, MAX_SNAPSHOT_TAG_BYTES, no) is no then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Backup host is empty, too large, or contains control characters."], message: "Backup host is empty, too large, or contains control characters."}
        end
        set bk_tags_opt to option_get(bk_options, "tags", [])
        if not is_list(bk_tags_opt) then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Backup tags must be a list."], message: "Backup tags must be a list."}
        end
        if length(bk_tags_opt) > MAX_SNAPSHOT_TAGS then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Backup tags exceed the maximum count."], message: "Backup tags exceed the maximum count."}
        end
        for each bk_tag_opt in bk_tags_opt
            if not is_text(bk_tag_opt) then
                give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Backup tags must be text."], message: "Backup tags must be text."}
            end
            set bk_tag_len to safe_text_byte_length_capped(bk_tag_opt, MAX_SNAPSHOT_TAG_BYTES + 1)
            if bk_tag_len < 0 then
                give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Backup tag is not valid UTF-8."], message: "Backup tag is not valid UTF-8."}
            end
            if bk_tag_len > MAX_SNAPSHOT_TAG_BYTES then
                give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Backup tag exceeds the maximum supported size."], message: "Backup tag exceeds the maximum supported size."}
            end
            if text_has_control_char(bk_tag_opt) is yes then
                give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Backup tag contains control characters."], message: "Backup tag contains control characters."}
            end
        end
        set bk_dry_check to option_bool(bk_options, "dry_run", no)
        if bk_dry_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_dry_check.message], message: bk_dry_check.message}
        end
        set bk_force_check to option_bool(bk_options, "force", no)
        if bk_force_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_force_check.message], message: bk_force_check.message}
        end
        set bk_min_opt to option_get(bk_options, "min", nothing)
        set bk_max_opt to option_get(bk_options, "max", nothing)
        set bk_divisor_opt to option_get(bk_options, "divisor", nothing)
        if bk_min_opt is not nothing and finite_integer(bk_min_opt) is no then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Backup chunk minimum must be a finite integer."], message: "Backup chunk minimum must be a finite integer."}
        end
        if bk_max_opt is not nothing and finite_integer(bk_max_opt) is no then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Backup chunk maximum must be a finite integer."], message: "Backup chunk maximum must be a finite integer."}
        end
        if bk_divisor_opt is not nothing and finite_integer(bk_divisor_opt) is no then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Backup chunk divisor must be a finite integer."], message: "Backup chunk divisor must be a finite integer."}
        end
        set bk_pack_size_opt to option_get(bk_options, "pack_size", DEFAULT_PACK_SIZE)
        if valid_nonnegative_integer(bk_pack_size_opt, MAX_PACK_BYTES) is no then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Backup pack size must be a finite non-negative integer no larger than " + to_text(MAX_PACK_BYTES) + "."], message: "Backup pack size must be a finite non-negative integer no larger than " + to_text(MAX_PACK_BYTES) + "."}
        end
        set bk_part_size_opt to option_get(bk_options, "part_size", DEFAULT_PART_SIZE)
        if valid_nonnegative_integer(bk_part_size_opt, MAX_UPLOAD_PART_SIZE) is no then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Backup part size must be a finite non-negative integer no larger than " + to_text(MAX_UPLOAD_PART_SIZE) + "."], message: "Backup part size must be a finite non-negative integer no larger than " + to_text(MAX_UPLOAD_PART_SIZE) + "."}
        end
        set bk_excludes_opt to option_get(bk_options, "excludes", [])
        set bk_excludes_check to validate_excludes(bk_excludes_opt)
        if bk_excludes_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_excludes_check.message], message: bk_excludes_check.message}
        end
        set bk_dry to bk_dry_check.value
        set bk_disk_index to load_index(bk_repo)
        if bk_disk_index.ok is no then
            give back {ok: no, code: bk_disk_index.code, repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_disk_index.message], message: bk_disk_index.message}
        end
        set bk_repo.index to bk_disk_index.index
        set bk_repo.index_base_generation to index_generation(bk_disk_index.index)
        set bk_repo.index_base_checksum to index_digest(bk_disk_index.index)
        set bk_disk_snapshots to load_snapshots(bk_repo)
        if bk_disk_snapshots.ok is no then
            give back {ok: no, code: bk_disk_snapshots.code, repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_disk_snapshots.message], message: bk_disk_snapshots.message}
        end
        set bk_repo.snapshots to bk_disk_snapshots.snapshots
        set bk_repo.snapshots_base_checksum to snapshots_digest(bk_disk_snapshots.snapshots.ids)
        set bk_parent to option_get(bk_options, "parent", nothing)
        if bk_parent is not nothing and bk_parent is not "" then
            if is_valid_id(bk_parent) is no then
                give back {ok: no, code: "invalid_parent", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Parent snapshot id is malformed: " + to_text(bk_parent)], message: "Parent snapshot id is malformed: " + to_text(bk_parent)}
            end
            if list_contains(bk_repo.snapshots.ids, bk_parent) is no then
                give back {ok: no, code: "parent_missing", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Parent snapshot not found: " + to_text(bk_parent)], message: "Parent snapshot not found: " + to_text(bk_parent)}
            end
        end
        set bk_collected to collect_source_files(bk_sources, bk_excludes_check.excludes)
        if bk_collected.ok is no then
            give back {ok: no, code: "source_error", repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_collected.message], message: bk_collected.message}
        end
        set bk_chunker to bk_repo.config.chunker
        set bk_chunker_check to normalize_chunker({min: option_get(bk_options, "min", bk_chunker.min), max: option_get(bk_options, "max", bk_chunker.max), divisor: option_get(bk_options, "divisor", bk_chunker.divisor)})
        if bk_chunker_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_chunker_check.message], message: bk_chunker_check.message}
        end
        if chunker_pack_invariant_ok(bk_chunker_check.chunker) is no then
            set bk_invariant_message to "Repository chunker maximum cannot fit in a pack."
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_invariant_message], message: bk_invariant_message}
        end
        set bk_min to bk_chunker_check.chunker.min
        set bk_max to bk_chunker_check.chunker.max
        set bk_divisor to bk_chunker_check.chunker.divisor
        set bk_index to bk_repo.index
        // Validate existing pack records and retire any pack object or index
        // membership that is tampered or missing. Backup then rewrites any
        // missing chunks and packs, leaving check_repo clean afterward.
        set bk_verified_packs to []
        set bk_invalid_packs to []
        set bk_verify_work to 0
        for each bk_existing_pack in index_packs(bk_index)
            if is_record(bk_existing_pack) and is_list(bk_existing_pack.chunks) then
                set bk_verify_work to bk_verify_work + length(bk_existing_pack.chunks) + 1
            else
                set bk_verify_work to bk_verify_work + 1
            end
            if bk_verify_work > MAX_SCAN_CHUNKS or bk_verify_work > MAX_SCAN_WORK then
                set bk_scan_msg to "Backup pack verification exceeds the maximum global scan/work budget."
                give back {ok: no, code: "backup_failed", repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_scan_msg], message: bk_scan_msg}
            end
            set bk_existing_checked to verify_pack(bk_repo, bk_existing_pack)
            if bk_existing_checked.ok is yes then
                append("bk_verified_packs", bk_existing_pack)
            else
                append("bk_invalid_packs", bk_existing_pack.id)
            end
        end
        if length(bk_verified_packs) is not length(index_packs(bk_index)) then
            set bk_index to {version: FORMAT_VERSION, generation: index_generation(bk_index), chunks: index_payload(bk_index).chunks, packs: bk_verified_packs, checksum: ""}
        end
        // Reject adversarial source sets that could produce more chunks than
        // the snapshot limit before hashing or indexing any file contents.
        set bk_worst_chunks to 0
        for each bk_est_entry in bk_collected.entries
            set bk_est_size to floor(bk_est_entry.size)
            if bk_est_size > 0 then
                set bk_worst_chunks to bk_worst_chunks + floor((bk_est_size + bk_min - 1) / bk_min)
            end
            if bk_worst_chunks > MAX_SNAPSHOT_CHUNKS then
                set bk_limit_message to "Backup snapshot contains too many chunks; the maximum is " + to_text(MAX_SNAPSHOT_CHUNKS) + "."
                give back {ok: no, code: "backup_failed", repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_limit_message], message: bk_limit_message}
            end
        end
        set bk_index_chunks to []
        for each bk_index_chunk in index_payload(bk_index).chunks
            append("bk_index_chunks", bk_index_chunk)
        end
        set bk_index_packs to []
        for each bk_index_pack in index_packs(bk_index)
            append("bk_index_packs", bk_index_pack)
        end
        set bk_index_chunk_map to index_chunk_map(bk_index)
        set bk_index_pack_map to index_pack_map(bk_index)
        set bk_remote_ok to yes
        set bk_remote_msg to ""
        set bk_files to []
        set bk_errors to []
        set bk_total_bytes to 0
        set bk_total_chunks to 0
        set bk_new_chunks to []
        set bk_abort to no
        set bk_metadata to option_get(bk_options, "metadata", nothing)
        set bk_writer to pack_writer_new(bk_repo.store, bk_repo.master_key, bk_pack_size_opt)
        set bk_pack_options to {part_size: bk_part_size_opt}
        for each bk_entry in bk_collected.entries
            if bk_abort is yes then
                break
            end
            set bk_text to ""
            set bk_read_ok to yes
            set bk_read_entry to source_read_entry(bk_entry)
            if bk_read_entry.ok is no then
                set bk_read_ok to no
                append("bk_errors", bk_read_entry.message)
            else
                set bk_text to bk_read_entry.text
            end
            if bk_read_ok is yes then
                set bk_data to []
                try
                    set bk_data to bytes.from_text(bk_text)
                catch bk_bytes_error
                    set bk_read_ok to no
                    append("bk_errors", "Backup source file is not valid UTF-8: " + bk_entry.source + ".")
                end
            end
            if bk_read_ok is yes then
                set bk_chunks to chunk_bytes(bk_repo.master_key, bk_data, bk_min, bk_max, bk_divisor)
                set bk_file_chunks to []
                for each bk_chunk in bk_chunks
                    if bk_abort is yes then
                        break
                    end
                    if bk_total_chunks >= MAX_SNAPSHOT_CHUNKS then
                        append("bk_errors", "Backup snapshot contains too many chunks; the maximum is " + to_text(MAX_SNAPSHOT_CHUNKS) + ".")
                        set bk_abort to yes
                        break
                    end
                    set bk_found_chunk to collections.get(bk_index_chunk_map, bk_chunk.id).value
                    set bk_found to {found: no, chunk: nothing}
                    if bk_found_chunk is not nothing then
                        set bk_found to {found: yes, chunk: bk_found_chunk}
                    end
                    set bk_object_valid to no
                    if bk_dry is no then
                        set bk_object_valid to chunk_object_valid(bk_repo.store, bk_repo.master_key, bk_chunk)
                    end
                    set bk_index_stale to no
                    if bk_found.found is no then
                        set bk_index_stale to yes
                    else if is_record(bk_found.chunk) is no then
                        set bk_index_stale to yes
                    else if bk_found.chunk.size is not bk_chunk.size then
                        set bk_index_stale to yes
                    end
                    if bk_index_stale is yes then
                        if bk_found.found is no then
                            if length(bk_index_chunks) >= MAX_INDEX_ENTRIES then
                                append("bk_errors", "Repository index would exceed the maximum entry count.")
                                set bk_abort to yes
                                break
                            end
                            set bk_new_index_chunk to {id: bk_chunk.id, size: bk_chunk.size}
                            append("bk_index_chunks", bk_new_index_chunk)
                            set bk_index_chunk_map to collections.put(bk_index_chunk_map, bk_chunk.id, bk_new_index_chunk)
                        else
                            set bk_replaced_index_chunks to []
                            for each bk_old_chunk in bk_index_chunks
                                if is_record(bk_old_chunk) and bk_old_chunk.id is bk_chunk.id then
                                    append("bk_replaced_index_chunks", {id: bk_chunk.id, size: bk_chunk.size})
                                else
                                    append("bk_replaced_index_chunks", bk_old_chunk)
                                end
                            end
                            set bk_index_chunks to bk_replaced_index_chunks
                            set bk_replaced_index_chunk to {id: bk_chunk.id, size: bk_chunk.size}
                            set bk_index_chunk_map to collections.put(bk_index_chunk_map, bk_chunk.id, bk_replaced_index_chunk)
                        end
                    end
                    if bk_dry is no and (bk_found.found is no or bk_object_valid is no) then
                        set bk_sealed to nothing
                        if bk_object_valid is yes then
                            set bk_existing to store_get_capped(bk_repo.store, chunk_key(bk_chunk.id), MAX_CHUNK_TOKEN_CHARS)
                            if bk_existing.ok is yes and bk_existing.found is yes and bk_existing.oversized is not yes and safe_text_byte_length_capped(bk_existing.text, MAX_CHUNK_TOKEN_CHARS) >= 0 and safe_text_byte_length_capped(bk_existing.text, MAX_CHUNK_TOKEN_CHARS) <= MAX_CHUNK_TOKEN_CHARS then
                                set bk_sealed to bk_existing.text
                            end
                        end
                        if bk_sealed is nothing then
                            set bk_sealed to seal_object_bytes_with_nonce(bk_repo.master_key, bk_chunk.data, chunk_nonce(bk_chunk.id), "chunk:" + bk_chunk.id)
                            set bk_written to store_put_atomic(bk_repo.store, chunk_key(bk_chunk.id), bk_sealed)
                            if result_locally_failed(bk_written) then
                                append("bk_errors", bk_written.message)
                                set bk_sealed to nothing
                            else if bk_written.remote_ok is no then
                                set bk_remote_ok to no
                                set bk_remote_msg to bk_written.message
                                set bk_new_chunks to push(bk_new_chunks, bk_chunk.id)
                            else
                                set bk_new_chunks to push(bk_new_chunks, bk_chunk.id)
                            end
                        end
                        if bk_sealed is not nothing then
                            set bk_pack_chunk to {id: bk_chunk.id, size: bk_chunk.size, data: bk_chunk.data, sealed: bk_sealed}
                            set bk_packed to pack_writer_add(bk_writer, bk_pack_chunk, bk_pack_options)
                            set bk_writer to bk_packed.writer
                            if result_locally_failed(bk_packed) then
                                append("bk_errors", bk_packed.message)
                            else if bk_packed.remote_ok is no then
                                set bk_remote_ok to no
                                set bk_remote_msg to bk_packed.message
                            end
                        end
                    end
                    append("bk_file_chunks", {id: bk_chunk.id, size: bk_chunk.size})
                    set bk_total_chunks to bk_total_chunks + 1
                end
                append("bk_files", {path: bk_entry.path, size: length(bk_data), metadata: metadata_for(bk_metadata, bk_entry.path), chunks: bk_file_chunks})
                set bk_total_bytes to bk_total_bytes + length(bk_data)
            end
        end
        if length(bk_errors) is 0 and bk_total_chunks > MAX_SNAPSHOT_CHUNKS then
            append("bk_errors", "Backup snapshot contains too many chunks; the maximum is " + to_text(MAX_SNAPSHOT_CHUNKS) + ".")
        end
        if length(bk_errors) is 0 and length(bk_files) > MAX_SNAPSHOT_FILES then
            append("bk_errors", "Backup snapshot contains too many files; the maximum is " + to_text(MAX_SNAPSHOT_FILES) + ".")
        end
        if length(bk_errors) is 0 and bk_dry is no then
            set bk_flushed to pack_writer_finish(bk_writer, bk_pack_options)
            set bk_writer to bk_flushed.writer
            if result_locally_failed(bk_flushed) then
                append("bk_errors", bk_flushed.message)
            else if bk_flushed.remote_ok is no then
                set bk_remote_ok to no
                set bk_remote_msg to bk_flushed.message
            end
        end
        if length(bk_errors) > 0 then
            give back {ok: no, code: "backup_failed", repo: bk_repo, snapshot: nothing, summary: nothing, errors: bk_errors, message: join(bk_errors, " ")}
        end
        for each bk_pack in bk_writer.packs
            if collections.get(bk_index_pack_map, bk_pack.id).value is nothing then
                if length(bk_index_packs) >= MAX_INDEX_ENTRIES then
                    set bk_pack_error to "Repository index would exceed the maximum entry count."
                    give back {ok: no, code: "backup_failed", repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_pack_error], message: bk_pack_error}
                end
                append("bk_index_packs", bk_pack)
                set bk_index_pack_map to collections.put(bk_index_pack_map, bk_pack.id, bk_pack)
            end
        end
        set bk_index to {version: FORMAT_VERSION, generation: index_generation(bk_index), chunks: bk_index_chunks, packs: bk_index_packs, checksum: "", _chunk_map: bk_index_chunk_map, _pack_map: bk_index_pack_map}
        set bk_snapshot to {version: FORMAT_VERSION, id: "", parent: option_get(bk_options, "parent", nothing), time: bk_time_opt, host: bk_host_opt, tags: bk_tags_opt, paths: bk_sources, summary: {files: length(bk_files), bytes: bk_total_bytes, chunks: bk_total_chunks, new_chunks: length(bk_new_chunks), packs: length(bk_writer.packs)}, files: bk_files}
        set bk_id to snapshot_digest(bk_snapshot)
        set bk_snapshot.id to bk_id
        if bk_dry is no then
            set bk_snapshot_json to json.stringify(bk_snapshot)
            set bk_snapshot_json_len to safe_text_byte_length_capped(bk_snapshot_json, MAX_SNAPSHOT_BYTES + 1)
            if bk_snapshot_json_len < 0 or bk_snapshot_json_len > MAX_SNAPSHOT_BYTES then
                give back {ok: no, code: "snapshot_too_large", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Snapshot exceeds the maximum supported size."], message: "Snapshot exceeds the maximum supported size."}
            end
            set bk_snapshot_text to seal_object_with_nonce(bk_repo.master_key, bk_snapshot_json, fresh_nonce(), "snapshot:" + bk_id)
            set bk_snapshot_text_len to safe_text_byte_length_capped(bk_snapshot_text, MAX_SNAPSHOT_TOKEN_CHARS + 1)
            if bk_snapshot_text_len < 0 or bk_snapshot_text_len > MAX_SNAPSHOT_TOKEN_CHARS then
                give back {ok: no, code: "snapshot_too_large", repo: bk_repo, snapshot: nothing, summary: nothing, errors: ["Snapshot exceeds the maximum supported size."], message: "Snapshot exceeds the maximum supported size."}
            end
            set bk_repo.index to bk_index
            set bk_index_written to commit_index_retire(bk_repo, bk_invalid_packs)
            if result_locally_failed(bk_index_written) then
                give back {ok: no, code: bk_index_written.code, repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_index_written.message], message: bk_index_written.message}
            end
            if is_record(bk_index_written.repo) then
                set bk_repo to bk_index_written.repo
            end
            if is_record(bk_index_written.index) then
                set bk_repo.index to bk_index_written.index
            end
            set bk_repo.index_base_checksum to bk_index_written.checksum
            if bk_index_written.remote_ok is no then
                set bk_remote_ok to no
                set bk_remote_msg to bk_index_written.message
            end
            set bk_snapshot_written to store_put_atomic(bk_repo.store, snapshot_key(bk_id), bk_snapshot_text)
            if result_locally_failed(bk_snapshot_written) then
                give back {ok: no, code: "snapshot_write_failed", repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_snapshot_written.message], message: bk_snapshot_written.message}
            end
            if bk_snapshot_written.remote_ok is no then
                set bk_remote_ok to no
                set bk_remote_msg to bk_snapshot_written.message
            end
            set bk_repo.snapshots to snapshots_normalized(list_add_unique(bk_repo.snapshots.ids, bk_id))
            set bk_snapshots_written to save_snapshots(bk_repo)
            if result_locally_failed(bk_snapshots_written) then
                give back {ok: no, code: bk_snapshots_written.code, repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_snapshots_written.message], message: bk_snapshots_written.message}
            end
            if is_record(bk_snapshots_written.repo) then
                set bk_repo to bk_snapshots_written.repo
            end
            if is_record(bk_snapshots_written.snapshots) then
                set bk_repo.snapshots to bk_snapshots_written.snapshots
            end
            set bk_repo.snapshots_base_checksum to bk_snapshots_written.checksum
            if bk_snapshots_written.remote_ok is no then
                set bk_remote_ok to no
                set bk_remote_msg to bk_snapshots_written.message
            end
            if bk_remote_ok is no then
                give back {ok: no, partial: yes, local_ok: yes, code: "", repo: bk_repo, snapshot: bk_snapshot, summary: bk_snapshot.summary, errors: [], remote_ok: no, degraded: yes, message: "Remote write failed; local mirror updated. " + bk_remote_msg}
            end
        end
        give back {ok: yes, code: "", repo: bk_repo, snapshot: bk_snapshot, summary: bk_snapshot.summary, errors: [], message: ""}
    end

    to backup(bk_repo, bk_sources, bk_options)
        set bk_options_check to option_record_validate(bk_options, ["time", "host", "tags", "excludes", "dry_run", "force", "min", "max", "divisor", "pack_size", "part_size", "parent", "metadata", "owner", "stale_seconds"], "backup")
        if bk_options_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_options_check.message], message: bk_options_check.message}
        end
        set bk_dry_check to option_bool(bk_options, "dry_run", no)
        if bk_dry_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_dry_check.message], message: bk_dry_check.message}
        end
        set bk_force_check to option_bool(bk_options, "force", no)
        if bk_force_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_force_check.message], message: bk_force_check.message}
        end
        if bk_dry_check.value is yes then
            give back backup_impl(bk_repo, bk_sources, bk_options)
        end
        set bk_entry to lock_enter(bk_repo.store, {owner: option_get(bk_options, "owner", current_owner()), stale_seconds: option_get(bk_options, "stale_seconds", DEFAULT_LOCK_STALE_SECONDS), force: bk_force_check.value})
        if result_locally_failed(bk_entry) then
            give back {ok: no, code: bk_entry.code, repo: bk_repo, snapshot: nothing, summary: nothing, errors: [bk_entry.message], lock: bk_entry.lock, message: bk_entry.message}
        end
        set bk_repo._lock_owner to to_text(option_get(bk_options, "owner", current_owner()))
        set bk_result to nothing
        set bk_left to nothing
        try
            set bk_result to backup_impl(bk_repo, bk_sources, bk_options)
        finally
            set bk_left to lock_leave(bk_repo.store, bk_entry)
        end
        if result_locally_failed(bk_left) then
            set bk_lock_msg to "Repository lock release failed: " + bk_left.message
            if result_locally_failed(bk_result) then
                set bk_lock_msg to bk_result.message + " " + bk_lock_msg
            end
            give back {ok: no, code: "lock_release_failed", repo: bk_repo, snapshot: bk_result.snapshot, summary: bk_result.summary, errors: [bk_lock_msg], lock: bk_entry.lock, message: bk_lock_msg}
        end
        if bk_entry.remote_ok is no then
            set bk_result to merge_degraded(bk_result, "Remote lock acquire failed; local mirror updated. " + bk_entry.message)
        end
        if bk_left.remote_ok is no then
            set bk_result to merge_degraded(bk_result, "Remote lock release failed; local mirror updated. " + bk_left.message)
        end
        give back bk_result
    end

    to list_snapshots(lsn_repo)
        set lsn_snapshots to []
        if not is_record(lsn_repo.snapshots) or not is_list(lsn_repo.snapshots.ids) then
            give back {ok: no, snapshots: [], message: "Snapshot list is malformed."}
        end
        if length(lsn_repo.snapshots.ids) > MAX_SNAPSHOT_IDS then
            give back {ok: no, snapshots: [], message: "Snapshot list exceeds the maximum snapshot count."}
        end
        set lsn_budget to validation_budget_new()
        set lsn_work to 0
        for each lsn_id in lsn_repo.snapshots.ids
            set lsn_work to lsn_work + 1
            if lsn_work > MAX_SNAPSHOT_IDS or lsn_work > MAX_SCAN_WORK then
                give back {ok: no, snapshots: [], message: "Snapshot listing exceeds the maximum global snapshot/work budget."}
            end
            set lsn_loaded to load_snapshot_budget(lsn_repo, lsn_id, lsn_budget)
            set lsn_budget to lsn_loaded.budget
            if lsn_loaded.ok is no then
                give back {ok: no, snapshots: [], message: lsn_loaded.message}
            end
            append("lsn_snapshots", lsn_loaded.snapshot)
        end
        set lsn_sorted to sort(lsn_snapshots, "time")
        give back {ok: yes, snapshots: lsn_sorted, message: ""}
    end

    to files_path_map(files)
        set fpm_map to collections.defaultdict(nothing)
        if is_list(files) then
            for each fpm_file in files
                if is_record(fpm_file) then
                    if is_text(fpm_file.path) then
                        if collections.get(fpm_map, fpm_file.path).value is nothing then
                            set fpm_map to collections.put(fpm_map, fpm_file.path, fpm_file)
                        end
                    end
                end
            end
        end
        give back fpm_map
    end

    to find_file(ff_files, ff_path)
        for each ff_file in ff_files
            if ff_file.path is ff_path then
                give back {found: yes, file: ff_file}
            end
        end
        give back {found: no, file: nothing}
    end

    to file_digest(fd_file)
        give back hash.sha256(json.stringify({path: fd_file.path, size: fd_file.size, metadata: fd_file.metadata, chunks: fd_file.chunks})) + ":" + to_text(fd_file.size)
    end

    to restore_path_has_symlink(rphs_base, rphs_name)
        if not is_text(rphs_base) or rphs_base is "" or not is_text(rphs_name) then
            give back yes
        end
        set rphs_base_detail to safe_lstat_detail(rphs_base)
        if rphs_base_detail.ok is no then
            // A missing or unreadable base cannot be proven symlink-free.
            give back yes
        end
        set rphs_base_stat to rphs_base_detail.stat
        if not is_record(rphs_base_stat) then
            give back yes
        end
        if rphs_base_stat.is_symlink is yes or rphs_base_stat.kind is "symlink" then
            give back yes
        end
        set rphs_current to rphs_base
        set rphs_segments to split(rphs_name, "/")
        // Validate every segment before probing the filesystem so a missing
        // early component cannot mask a later traversal or empty segment.
        for each rphs_check in rphs_segments
            if not is_text(rphs_check) or rphs_check is "" or rphs_check is "." or rphs_check is ".." then
                give back yes
            end
        end
        for each rphs_segment in rphs_segments
            set rphs_current to path_join_text(rphs_current, rphs_segment)
            if rphs_current is "" then
                give back yes
            end
            set rphs_detail to safe_lstat_detail(rphs_current)
            if rphs_detail.ok is no then
                if rphs_detail.conclusive_missing is yes then
                    give back no
                end
                // Unknown filesystem errors fail closed as unsafe/unknown.
                give back yes
            end
            set rphs_stat to rphs_detail.stat
            if not is_record(rphs_stat) then
                give back yes
            end
            if rphs_stat.is_symlink is yes or rphs_stat.kind is "symlink" then
                give back yes
            end
        end
        give back no
    end

    to unsafe_restore_path(urp_name)
        if not is_text(urp_name) or urp_name is "" then
            give back yes
        end
        set urp_byte_len to 0
        try
            set urp_byte_len to length(bytes.from_text(urp_name))
        catch urp_bytes_error
            give back yes
        end
        if urp_byte_len > MAX_SNAPSHOT_PATH_BYTES then
            give back yes
        end
        if text_has_control_char(urp_name) is yes then
            give back yes
        end
        if contains(urp_name, "\\") then
            give back yes
        end
        if starts_with(urp_name, "/") then
            give back yes
        end
        set urp_segments to split(urp_name, "/")
        for each urp_segment in urp_segments
            if platform_unsafe_path_segment(urp_segment) is yes then
                give back yes
            end
        end
        give back no
    end

    to concat_byte_parts(cbp_parts)
        set cbp_work to []
        if is_list(cbp_parts) then
            for each cbp_part in cbp_parts
                if is_list(cbp_part) then
                    if length(cbp_part) > 0 then
                        append("cbp_work", cbp_part)
                    end
                end
            end
        end
        if length(cbp_work) is 0 then
            give back []
        end
        while length(cbp_work) > 1
            set cbp_next to []
            set cbp_i to 0
            while cbp_i < length(cbp_work)
                if cbp_i + 1 < length(cbp_work) then
                    append("cbp_next", chain(cbp_work[cbp_i], cbp_work[cbp_i + 1]))
                    set cbp_i to cbp_i + 2
                else
                    append("cbp_next", cbp_work[cbp_i])
                    set cbp_i to cbp_i + 1
                end
            end
            set cbp_work to cbp_next
        end
        give back cbp_work[0]
    end

    to restore_cleanup_temp(rct_path)
        set rct_stat to safe_lstat(rct_path)
        if is_record(rct_stat) then
            if rct_stat.is_symlink is not yes and rct_stat.kind is "file" then
                try
                    files.delete(rct_path)
                catch rct_error
                end
            end
        end
    end


    to restore_rollback_pinned_output(rrpo_pin_fd, rrpo_pinned_out, rrpo_child, rrpo_expected_text, rrpo_prior_present, rrpo_prior_text)
        // Roll back a committed overwrite after post-rename verification fails.
        // If prior bytes were captured, restore them atomically through the
        // pinned parent descriptor (temp + rename); otherwise delete the
        // committed file only when it still matches the staged payload.
        if not is_text(rrpo_pin_fd) or rrpo_pin_fd is "" or not is_text(rrpo_pinned_out) or rrpo_pinned_out is "" or not is_text(rrpo_child) or rrpo_child is "" or not is_text(rrpo_expected_text) then
            give back {ok: no, message: "rollback path is malformed."}
        end
        if rrpo_prior_present is not yes and rrpo_prior_present is not no then
            give back {ok: no, message: "rollback prior flag is malformed."}
        end
        if rrpo_prior_present is yes and not is_text(rrpo_prior_text) then
            give back {ok: no, message: "rollback prior bytes are malformed."}
        end
        set rrpo_expected_len to safe_text_byte_length_capped(rrpo_expected_text, MAX_SOURCE_FILE_BYTES + 1)
        if rrpo_expected_len < 0 or rrpo_expected_len > MAX_SOURCE_FILE_BYTES then
            give back {ok: no, message: "rollback expected bytes are malformed."}
        end
        set rrpo_prior_len to 0
        if rrpo_prior_present is yes then
            set rrpo_prior_len to safe_text_byte_length_capped(rrpo_prior_text, MAX_SOURCE_FILE_BYTES + 1)
            if rrpo_prior_len < 0 or rrpo_prior_len > MAX_SOURCE_FILE_BYTES then
                give back {ok: no, message: "rollback prior bytes are malformed."}
            end
        end
        set rrpo_stat to safe_lstat(rrpo_pinned_out)
        if rrpo_stat is not nothing then
            if is_record(rrpo_stat) is no or rrpo_stat.is_symlink is yes or rrpo_stat.kind is not "file" then
                give back {ok: no, message: "committed object became unsafe before rollback."}
            end
        end
        if rrpo_prior_present is no then
            if rrpo_stat is nothing then
                give back {ok: yes, message: ""}
            end
            set rrpo_current to safe_local_read(rrpo_pinned_out, rrpo_expected_len + 1)
            if rrpo_current.ok is no or rrpo_current.found is no or rrpo_current.oversized is yes or rrpo_current.text is not rrpo_expected_text then
                give back {ok: no, message: "committed object changed before rollback."}
            end
            try
                files.delete(rrpo_pinned_out)
            catch rrpo_delete_error
                give back {ok: no, message: "cannot delete committed object during rollback."}
            end
            if safe_lstat(rrpo_pinned_out) is not nothing then
                give back {ok: no, message: "committed object reappeared during rollback."}
            end
            give back {ok: yes, message: ""}
        end
        // Prior destination bytes were captured before the atomic rename.
        // Restore them through the pinned parent even if post-rename
        // verification failed because the committed bytes no longer match the
        // staged payload; overwriting an already-committed destination must
        // never lose the pre-existing file.
        set rrpo_rand to random_hex(32)
        if rrpo_rand is "" then
            give back {ok: no, message: "cannot generate rollback staging name."}
        end
        // Use a fixed-length random sibling name instead of appending to the
        // destination basename so near-NAME_MAX filenames remain restorable.
        set rrpo_tmp to rrpo_pin_fd + "/.restic-undo-" + rrpo_rand
        set rrpo_created to no
        try
            set rrpo_created to files.create_exclusive(rrpo_tmp, rrpo_prior_text)
        catch rrpo_create_error
            set rrpo_created to no
        end
        if rrpo_created is not yes then
            give back {ok: no, message: "cannot stage prior destination bytes for rollback."}
        end
        set rrpo_tmp_stat to safe_lstat(rrpo_tmp)
        if is_record(rrpo_tmp_stat) is no or rrpo_tmp_stat.is_symlink is yes or rrpo_tmp_stat.kind is not "file" then
            restore_cleanup_temp(rrpo_tmp)
            give back {ok: no, message: "rollback staging file is unsafe."}
        end
        set rrpo_tmp_read to safe_local_read(rrpo_tmp, rrpo_prior_len + 1)
        if rrpo_tmp_read.ok is no or rrpo_tmp_read.found is no or rrpo_tmp_read.oversized is yes or rrpo_tmp_read.text is not rrpo_prior_text then
            restore_cleanup_temp(rrpo_tmp)
            give back {ok: no, message: "rollback staging verification failed."}
        end
        set rrpo_dest_now to safe_lstat(rrpo_pinned_out)
        if rrpo_dest_now is not nothing then
            if is_record(rrpo_dest_now) is no or rrpo_dest_now.is_symlink is yes or rrpo_dest_now.kind is not "file" then
                restore_cleanup_temp(rrpo_tmp)
                give back {ok: no, message: "committed object became unsafe before rollback."}
            end
        end
        set rrpo_renamed to no
        try
            files.rename(rrpo_tmp, rrpo_pinned_out)
            set rrpo_renamed to yes
        catch rrpo_rename_error
            set rrpo_renamed to no
        end
        if rrpo_renamed is no then
            restore_cleanup_temp(rrpo_tmp)
            give back {ok: no, message: "cannot commit prior destination bytes during rollback."}
        end
        set rrpo_post_stat to safe_lstat(rrpo_pinned_out)
        if is_record(rrpo_post_stat) is no or rrpo_post_stat.is_symlink is yes or rrpo_post_stat.kind is not "file" then
            give back {ok: no, message: "restored prior destination is unsafe."}
        end
        set rrpo_post_read to safe_local_read(rrpo_pinned_out, rrpo_prior_len + 1)
        if rrpo_post_read.ok is no or rrpo_post_read.found is no or rrpo_post_read.oversized is yes or rrpo_post_read.text is not rrpo_prior_text then
            give back {ok: no, message: "restored prior destination verification failed."}
        end
        give back {ok: yes, message: ""}
    end

    to restore_write_staged(rws_target, rws_target_real, rws_name, rws_content)
        set rws_out to path_join_text(rws_target, rws_name)
        if rws_out is "" then
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "destination path is malformed."}
        end
        set rws_content_len to safe_text_byte_length_capped(rws_content, MAX_SOURCE_FILE_BYTES + 1)
        if rws_content_len < 0 or rws_content_len > MAX_SOURCE_FILE_BYTES then
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "staged content is malformed."}
        end
        set rws_parent to nothing
        try
            set rws_parent to path.parent(rws_out)
        catch rws_parent_error
            set rws_parent to nothing
        end
        if rws_parent is nothing then
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "destination parent is malformed."}
        end
        set rws_parent_text to to_text(rws_parent)
        if restore_path_has_symlink(rws_target, rws_name) is yes then
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "destination path contains a symlink."}
        end
        if is_directory(rws_parent_text) is no then
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "destination directory is missing or unsafe."}
        end
        set rws_parent_real to path_real_text(rws_parent_text)
        if rws_parent_real is "" or path_is_under(rws_target_real, rws_parent_real) is no then
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "destination escapes the restore target via symlink."}
        end
        if path_same_file_text(rws_parent_text, rws_parent_real) is no then
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "destination directory identity changed during staging."}
        end
        set rws_dest_stat to safe_lstat(rws_out)
        if is_record(rws_dest_stat) then
            if rws_dest_stat.is_symlink is yes or rws_dest_stat.kind is "symlink" then
                give back {ok: no, rollback_failed: no, dirty_paths: [], message: "destination is a symlink."}
            end
        end
        set rws_child_raw to nothing
        try
            set rws_child_raw to path.filename(rws_out)
        catch rws_child_error
            set rws_child_raw to nothing
        end
        if rws_child_raw is nothing or to_text(rws_child_raw) is "" then
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "destination path is malformed."}
        end
        set rws_child to to_text(rws_child_raw)
        set rws_pin to pin_directory_fd(rws_parent_text, rws_parent_real)
        if rws_pin.ok is no then
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: rws_pin.message}
        end
        set rws_pin_fd to rws_pin.fd_path
        set rws_pin_handle to rws_pin.handle
        set rws_pinned_out to rws_pin_fd + "/" + rws_child
        set rws_rand to random_hex(8)
        if rws_rand is "" then
            try
                files.close(rws_pin_handle)
            catch rws_close_error
            end
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "cannot stage write (OS CSPRNG unavailable)."}
        end
        // Use a fixed-length random sibling name so appending a staging suffix
        // cannot push near-NAME_MAX destination filenames over the component limit.
        set rws_tmp to rws_pin_fd + "/.restic-tmp-" + rws_rand
        set rws_created to no
        try
            set rws_created to files.create_exclusive(rws_tmp, rws_content)
        catch rws_create_error
            set rws_created to no
        end
        if rws_created is not yes then
            try
                files.close(rws_pin_handle)
            catch rws_close_error
            end
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "cannot create staging file."}
        end
        set rws_tmp_stat to safe_lstat(rws_tmp)
        set rws_tmp_safe to yes
        if is_record(rws_tmp_stat) is no then
            set rws_tmp_safe to no
        else if rws_tmp_stat.is_symlink is yes or rws_tmp_stat.kind is not "file" then
            set rws_tmp_safe to no
        end
        if rws_tmp_safe is no then
            restore_cleanup_temp(rws_tmp)
            try
                files.close(rws_pin_handle)
            catch rws_close_error
            end
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "staging file is unsafe."}
        end
        set rws_stage_text to nothing
        try
            set rws_stage_read to safe_local_read(rws_tmp, rws_content_len + 1)
            if rws_stage_read.ok is yes and rws_stage_read.found is yes and rws_stage_read.oversized is no then
                set rws_stage_text to rws_stage_read.text
            end
        catch rws_stage_error
            set rws_stage_text to nothing
        end
        if rws_stage_text is not rws_content then
            restore_cleanup_temp(rws_tmp)
            try
                files.close(rws_pin_handle)
            catch rws_close_error
            end
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "staged content verification failed."}
        end
        if restore_path_has_symlink(rws_target, rws_name) is yes then
            restore_cleanup_temp(rws_tmp)
            try
                files.close(rws_pin_handle)
            catch rws_close_error
            end
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "destination path gained a symlink during staging."}
        end
        set rws_parent_real2 to path_real_text(rws_parent_text)
        if rws_parent_real2 is not rws_parent_real or pinned_parent_matches(rws_pin_fd, rws_parent_real) is no or path_is_under(rws_target_real, rws_parent_real2) is no or path_same_file_text(rws_parent_text, rws_parent_real2) is no then
            restore_cleanup_temp(rws_tmp)
            try
                files.close(rws_pin_handle)
            catch rws_close_error
            end
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "destination directory identity changed during staging."}
        end
        set rws_dest_stat2 to safe_lstat(rws_pinned_out)
        if is_record(rws_dest_stat2) then
            if rws_dest_stat2.is_symlink is yes or rws_dest_stat2.kind is "symlink" then
                restore_cleanup_temp(rws_tmp)
                try
                    files.close(rws_pin_handle)
                catch rws_close_error
                end
                give back {ok: no, rollback_failed: no, dirty_paths: [], message: "destination became a symlink during staging."}
            end
        end
        // Capture the exact prior destination bytes before rename so a
        // post-commit verification failure can restore an overwrite instead of
        // deleting the pre-existing file. Refuse to overwrite if prior bytes
        // cannot be bounded-read safely.
        set rws_prior_present to no
        set rws_prior_text to ""
        if is_record(rws_dest_stat2) then
            if rws_dest_stat2.kind is not "file" then
                restore_cleanup_temp(rws_tmp)
                try
                    files.close(rws_pin_handle)
                catch rws_close_error
                end
                give back {ok: no, rollback_failed: no, dirty_paths: [], message: "destination is not a regular file."}
            end
            set rws_prior_read to safe_local_read(rws_pinned_out, MAX_SOURCE_FILE_BYTES)
            if rws_prior_read.ok is no or rws_prior_read.found is no or rws_prior_read.oversized is yes then
                restore_cleanup_temp(rws_tmp)
                try
                    files.close(rws_pin_handle)
                catch rws_close_error
                end
                give back {ok: no, rollback_failed: no, dirty_paths: [], message: "cannot read existing destination before commit."}
            end
            set rws_prior_present to yes
            set rws_prior_text to rws_prior_read.text
        end
        set rws_renamed to no
        try
            files.rename(rws_tmp, rws_pinned_out)
            set rws_renamed to yes
        catch rws_rename_error
            set rws_renamed to no
        end
        if rws_renamed is no then
            restore_cleanup_temp(rws_tmp)
            try
                files.close(rws_pin_handle)
            catch rws_close_error
            end
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "cannot atomically commit staged file."}
        end
        set rws_post_parent_real to path_real_text(rws_parent_text)
        if rws_post_parent_real is not rws_parent_real or pinned_parent_matches(rws_pin_fd, rws_parent_real) is no or path_same_file_text(rws_parent_text, rws_parent_real) is no then
            set rws_rollback to restore_rollback_pinned_output(rws_pin_fd, rws_pinned_out, rws_child, rws_content, rws_prior_present, rws_prior_text)
            try
                files.close(rws_pin_handle)
            catch rws_close_error
            end
            if rws_rollback.ok is no then
                give back {ok: no, rollback_failed: yes, dirty_paths: [rws_out], message: "destination parent identity changed during commit; rollback failed: " + rws_rollback.message}
            end
            give back {ok: no, rollback_failed: no, dirty_paths: [], message: "destination parent identity changed during commit."}
        end
        set rws_committed to safe_local_read(rws_pinned_out, rws_content_len + 1)
        if committed_read_matches(rws_committed, rws_content) then
            try
                files.close(rws_pin_handle)
            catch rws_close_error
            end
            give back {ok: yes, message: "", prior_present: rws_prior_present, prior_text: rws_prior_text, rollback_failed: no, dirty_paths: []}
        end
        set rws_rollback to restore_rollback_pinned_output(rws_pin_fd, rws_pinned_out, rws_child, rws_content, rws_prior_present, rws_prior_text)
        try
            files.close(rws_pin_handle)
        catch rws_close_error
        end
        if rws_rollback.ok is no then
            give back {ok: no, rollback_failed: yes, dirty_paths: [rws_out], message: "committed file verification failed; rollback failed: " + rws_rollback.message}
        end
        give back {ok: no, rollback_failed: no, dirty_paths: [], message: "committed file verification failed."}
    end

    to restore_delete_committed(rdc_target, rdc_target_real, rdc_name, rdc_expected_text)
        set rdc_out to path_join_text(rdc_target, rdc_name)
        if rdc_out is "" or not is_text(rdc_expected_text) then
            give back {ok: no, message: "rollback path is malformed."}
        end
        set rdc_expected_len to safe_text_byte_length_capped(rdc_expected_text, MAX_SOURCE_FILE_BYTES + 1)
        if rdc_expected_len < 0 or rdc_expected_len > MAX_SOURCE_FILE_BYTES then
            give back {ok: no, message: "rollback expected bytes are malformed."}
        end
        set rdc_parent to nothing
        try
            set rdc_parent to path.parent(rdc_out)
        catch rdc_parent_error
            set rdc_parent to nothing
        end
        if rdc_parent is nothing then
            give back {ok: no, message: "rollback parent is malformed."}
        end
        set rdc_parent_text to to_text(rdc_parent)
        if restore_path_has_symlink(rdc_target, rdc_name) is yes then
            give back {ok: no, message: "rollback path contains a symlink."}
        end
        if is_directory(rdc_parent_text) is no then
            give back {ok: no, message: "rollback parent is missing or unsafe."}
        end
        set rdc_parent_real to path_real_text(rdc_parent_text)
        if rdc_parent_real is "" or path_is_under(rdc_target_real, rdc_parent_real) is no or path_same_file_text(rdc_parent_text, rdc_parent_real) is no then
            give back {ok: no, message: "rollback parent identity changed."}
        end
        set rdc_child_raw to nothing
        try
            set rdc_child_raw to path.filename(rdc_out)
        catch rdc_child_error
            set rdc_child_raw to nothing
        end
        if rdc_child_raw is nothing or to_text(rdc_child_raw) is "" then
            give back {ok: no, message: "rollback path is malformed."}
        end
        set rdc_pin to pin_directory_fd(rdc_parent_text, rdc_parent_real)
        if rdc_pin.ok is no then
            give back {ok: no, message: rdc_pin.message}
        end
        set rdc_pinned_out to rdc_pin.fd_path + "/" + to_text(rdc_child_raw)
        set rdc_stat to safe_lstat(rdc_pinned_out)
        set rdc_deleted to no
        if is_record(rdc_stat) then
            if rdc_stat.is_symlink is not yes and rdc_stat.kind is "file" then
                set rdc_current to safe_local_read(rdc_pinned_out, rdc_expected_len + 1)
                if rdc_current.ok is yes and rdc_current.found is yes and rdc_current.oversized is no and rdc_current.text is rdc_expected_text then
                    try
                        files.delete(rdc_pinned_out)
                        set rdc_deleted to yes
                    catch rdc_delete_error
                        set rdc_deleted to no
                    end
                end
            end
        end
        set rdc_still_exists to files.exists(rdc_pinned_out)
        set rdc_parent_stable to path_real_text(rdc_parent_text) is rdc_parent_real and pinned_parent_matches(rdc_pin.fd_path, rdc_parent_real) is yes
        try
            files.close(rdc_pin.handle)
        catch rdc_close_error
        end
        if rdc_deleted is no or rdc_still_exists is yes or rdc_parent_stable is no then
            give back {ok: no, message: "cannot roll back committed restore file."}
        end
        give back {ok: yes, message: ""}
    end

    to restore_decode_file(rd_repo, rd_file, rd_name)
        set rd_errors to []
        set rd_parts to []
        set rd_chunk_ok to yes
        set rd_declared_total to 0
        if not is_record(rd_file) or not is_text(rd_name) or rd_name is "" then
            append("rd_errors", "Restore file entry is malformed.")
            set rd_chunk_ok to no
        else if valid_nonnegative_integer(rd_file.size, MAX_SOURCE_FILE_BYTES) is no then
            append("rd_errors", "Restore file size is malformed for " + rd_name + ".")
            set rd_chunk_ok to no
        else if not is_list(rd_file.chunks) then
            append("rd_errors", "Restore file chunk list is malformed for " + rd_name + ".")
            set rd_chunk_ok to no
        else if length(rd_file.chunks) > MAX_SNAPSHOT_CHUNKS then
            append("rd_errors", "Restore file chunk list is too large for " + rd_name + ".")
            set rd_chunk_ok to no
        end
        if rd_chunk_ok is yes then
            for each rd_chunk in rd_file.chunks
                if length(rd_errors) >= MAX_RESTORE_CHUNK_ERRORS - 1 then
                    append("rd_errors", "Restore chunk error limit (" + to_text(MAX_RESTORE_CHUNK_ERRORS) + ") exceeded for " + rd_name + ".")
                    set rd_chunk_ok to no
                    break
                end
                set rd_chunk_msg to ""
                set rd_chunk_data to nothing
                if not is_record(rd_chunk) or is_valid_id(rd_chunk.id) is no then
                    set rd_chunk_msg to "Restore chunk entry is malformed for " + rd_name + "."
                else if valid_nonnegative_integer(rd_chunk.size, MAX_CHUNK_BYTES) is no then
                    set rd_chunk_msg to "Restore chunk size is malformed for " + rd_chunk.id + " in " + rd_name + "."
                else
                    set rd_declared_total to rd_declared_total + rd_chunk.size
                    if rd_declared_total > MAX_SOURCE_FILE_BYTES then
                        set rd_chunk_msg to "Restore chunk sizes exceed the maximum supported file size for " + rd_name + "."
                    else
                        set rd_read to store_get_capped(rd_repo.store, chunk_key(rd_chunk.id), MAX_CHUNK_TOKEN_CHARS)
                        if rd_read.ok is no or rd_read.found is no then
                            set rd_chunk_msg to "Missing chunk " + rd_chunk.id + " for " + rd_name + "."
                        else if rd_read.oversized is yes or safe_text_byte_length_capped(rd_read.text, MAX_CHUNK_TOKEN_CHARS + 1) > MAX_CHUNK_TOKEN_CHARS then
                            set rd_chunk_msg to "Chunk " + rd_chunk.id + " for " + rd_name + " exceeds the maximum supported size."
                        else if safe_text_byte_length_capped(rd_read.text, MAX_CHUNK_TOKEN_CHARS + 1) < 0 then
                            set rd_chunk_msg to "Chunk " + rd_chunk.id + " for " + rd_name + " is not valid UTF-8."
                        else
                            set rd_opened to open_object_bytes(rd_repo.master_key, rd_read.text, "chunk:" + rd_chunk.id)
                            if rd_opened.ok is no then
                                set rd_chunk_msg to "Cannot decrypt chunk " + rd_chunk.id + " for " + rd_name + " (key mismatch or tampered chunk)."
                            else if length(rd_opened.value) > MAX_CHUNK_BYTES then
                                set rd_chunk_msg to "Chunk " + rd_chunk.id + " for " + rd_name + " exceeds the maximum supported size."
                            else if derive_chunk_id(rd_repo.master_key, rd_opened.value) is not rd_chunk.id then
                                set rd_chunk_msg to "Chunk content does not match id " + rd_chunk.id + " for " + rd_name + " (tampered chunk)."
                            else if length(rd_opened.value) is not rd_chunk.size then
                                set rd_chunk_msg to "Chunk size does not match index for " + rd_chunk.id + " in " + rd_name + "."
                            else
                                set rd_chunk_data to rd_opened.value
                                append("rd_parts", rd_chunk_data)
                            end
                        end
                    end
                end
                if rd_chunk_msg is not "" then
                    append("rd_errors", rd_chunk_msg)
                    set rd_chunk_ok to no
                end
            end
            if rd_chunk_ok is yes and rd_declared_total is not rd_file.size then
                append("rd_errors", "Chunk sizes do not add up to the declared size for " + rd_name + ".")
                set rd_chunk_ok to no
            end
        end
        if rd_chunk_ok is yes then
            set rd_data to concat_byte_parts(rd_parts)
            if length(rd_data) > MAX_SOURCE_FILE_BYTES then
                append("rd_errors", "Reassembled file exceeds the maximum supported file size for " + rd_name + ".")
                set rd_chunk_ok to no
            else if length(rd_data) is not rd_file.size then
                append("rd_errors", "Reassembled file length does not match the snapshot size for " + rd_name + ".")
                set rd_chunk_ok to no
            end
        end
        if rd_chunk_ok is yes then
            set rd_text to nothing
            try
                set rd_text to bytes.text(rd_data)
            catch rd_text_error
                set rd_text to nothing
            end
            if rd_text is nothing then
                append("rd_errors", "Refusing to restore non-UTF-8 file " + rd_name + " (binary data is not supported).")
            else
                give back {ok: yes, text: rd_text, errors: []}
            end
        end
        give back {ok: no, text: "", errors: rd_errors}
    end

    to restore_snapshot(rs_repo, rs_id, rs_target, rs_options)
        set rs_options_check to option_record_validate(rs_options, ["flat"], "restore")
        if rs_options_check.ok is no then
            give back {ok: no, restored: [], errors: [rs_options_check.message], message: rs_options_check.message, rollback_failed: no, dirty_paths: []}
        end
        if not is_text(rs_target) or rs_target is "" or is_directory(rs_target) is no then
            give back {ok: no, restored: [], errors: ["Restore target is not an existing directory: " + to_text(rs_target)], message: "Restore target is not an existing directory.", rollback_failed: no, dirty_paths: []}
        end
        set rs_target_real to path_real_text(rs_target)
        if rs_target_real is "" then
            give back {ok: no, restored: [], errors: ["Cannot resolve restore target: " + rs_target], message: "Cannot resolve restore target.", rollback_failed: no, dirty_paths: []}
        end
        set rs_loaded to load_snapshot(rs_repo, rs_id)
        if rs_loaded.ok is no then
            give back {ok: no, restored: [], errors: [rs_loaded.message], message: rs_loaded.message, rollback_failed: no, dirty_paths: []}
        end
        set rs_flat_check to option_bool(rs_options, "flat", no)
        if rs_flat_check.ok is no then
            give back {ok: no, restored: [], errors: [rs_flat_check.message], message: rs_flat_check.message, rollback_failed: no, dirty_paths: []}
        end
        set rs_flat to rs_flat_check.value
        set rs_restored to []
        set rs_errors to []
        // Preflight every destination path, including unsafe names, before
        // writing anything. Mixed snapshots with one unsafe entry must not
        // partially restore safe files before failing.
        set rs_planned to []
        set rs_planned_keys to []
        set rs_planned_seen to collections.defaultdict(no)
        set rs_plan_errors to []
        for each rs_plan_file in rs_loaded.snapshot.files
            set rs_plan_name to rs_plan_file.path
            if rs_flat is yes then
                set rs_flat_plan to path.filename(rs_plan_file.path)
                if rs_flat_plan is nothing then
                    set rs_plan_name to ""
                else
                    set rs_plan_name to to_text(rs_flat_plan)
                end
            end
            if unsafe_restore_path(rs_plan_name) is yes then
                append("rs_plan_errors", "Refusing unsafe restore path " + rs_plan_name + ".")
            else
                set rs_plan_key to canonical_restore_path_key(rs_plan_name)
                if collections.get(rs_planned_seen, rs_plan_key).value is yes then
                    append("rs_plan_errors", "Duplicate restore path " + rs_plan_name + ".")
                else
                    set rs_planned_seen to collections.put(rs_planned_seen, rs_plan_key, yes)
                    append("rs_planned_keys", rs_plan_key)
                    append("rs_planned", rs_plan_name)
                end
                set rs_plan_out to path_join_text(rs_target, rs_plan_name)
                set rs_plan_parent to nothing
                if rs_plan_out is not "" then
                    try
                        set rs_plan_parent to path.parent(rs_plan_out)
                    catch rs_plan_parent_error
                        set rs_plan_parent to nothing
                    end
                end
                if rs_plan_out is "" or rs_plan_parent is nothing then
                    append("rs_plan_errors", "Restore path is malformed: " + rs_plan_name + ".")
                else
                    set rs_plan_parent_text to to_text(rs_plan_parent)
                    if restore_path_has_symlink(rs_target, rs_plan_name) is yes then
                        append("rs_plan_errors", "Refusing symlink in restore path " + rs_plan_name + ".")
                    else if is_directory(rs_plan_parent_text) is no then
                        append("rs_plan_errors", "Missing directory for " + rs_plan_name + ". Redblue has no mkdir API.")
                    else
                        set rs_plan_parent_real to path_real_text(rs_plan_parent_text)
                        if rs_plan_parent_real is "" or path_is_under(rs_target_real, rs_plan_parent_real) is no then
                            append("rs_plan_errors", "Restore path escapes target via symlink " + rs_plan_name + ".")
                        end
                    end
                    set rs_plan_dest_stat to safe_lstat(rs_plan_out)
                    if rs_plan_dest_stat is not nothing and is_record(rs_plan_dest_stat) then
                        if rs_plan_dest_stat.is_symlink is yes or rs_plan_dest_stat.kind is "symlink" then
                            append("rs_plan_errors", "Refusing to overwrite restore destination symlink " + rs_plan_name + ".")
                        end
                    end
                end
            end
        end
        if canonical_paths_have_prefix_conflict(rs_planned_keys) is yes then
            append("rs_plan_errors", "Conflicting restore paths (one path is the parent of another).")
        end
        if length(rs_plan_errors) > 0 then
            give back {ok: no, restored: [], errors: rs_plan_errors, message: join(rs_plan_errors, " "), rollback_failed: no, dirty_paths: []}
        end
        // Decode, decrypt, authenticate, size-check, and UTF-8-validate every
        // file before committing any destination path. A later bad chunk or
        // non-UTF-8 file therefore cannot leave an earlier file restored.
        // Aggregate decoded and prior-destination memory is bounded so a
        // snapshot with many files cannot exhaust interpreter memory during
        // preflight/rollback staging.
        set rs_prepared to []
        set rs_prepared_bytes to 0
        set rs_prior_bytes to 0
        for each rs_file in rs_loaded.snapshot.files
            if length(rs_errors) >= MAX_RESTORE_ERRORS then
                append("rs_errors", "Restore error limit (" + to_text(MAX_RESTORE_ERRORS) + ") exceeded.")
                break
            end
            set rs_name to rs_file.path
            if rs_flat is yes then
                set rs_flat_name to path.filename(rs_file.path)
                if rs_flat_name is nothing then
                    set rs_name to ""
                else
                    set rs_name to to_text(rs_flat_name)
                end
            end
            set rs_out to path_join_text(rs_target, rs_name)
            set rs_decoded to restore_decode_file(rs_repo, rs_file, rs_name)
            if rs_decoded.ok is no then
                for each rs_decode_error in rs_decoded.errors
                    if length(rs_errors) >= MAX_RESTORE_ERRORS then
                        break
                    end
                    append("rs_errors", rs_decode_error)
                end
            else
                set rs_decoded_bytes to safe_text_byte_length_capped(rs_decoded.text, MAX_SOURCE_FILE_BYTES + 1)
                if rs_decoded_bytes < 0 then
                    append("rs_errors", "Decoded restore content for " + rs_name + " is not valid UTF-8.")
                    break
                end
                if rs_prepared_bytes + rs_decoded_bytes > MAX_RESTORE_TOTAL_BYTES then
                    append("rs_errors", "Restore aggregate decoded size exceeds the maximum supported limit (" + to_text(MAX_RESTORE_TOTAL_BYTES) + " bytes).")
                    break
                end
                set rs_prepared_bytes to rs_prepared_bytes + rs_decoded_bytes
                // Snapshot any existing destination before the first commit so
                // a later staging failure can roll back to the exact prior bytes.
                set rs_prior to {present: no, text: ""}
                set rs_existing_stat to safe_lstat(rs_out)
                if is_record(rs_existing_stat) then
                    if rs_existing_stat.is_symlink is yes or rs_existing_stat.kind is "symlink" then
                        append("rs_errors", "Refusing to overwrite restore destination symlink " + rs_name + ".")
                    else if rs_existing_stat.kind is not "file" then
                        append("rs_errors", "Restore destination is not a regular file " + rs_name + ".")
                    else
                        set rs_existing_read to safe_local_read(rs_out, MAX_SOURCE_FILE_BYTES)
                        if rs_existing_read.ok is no or rs_existing_read.found is no or rs_existing_read.oversized is yes then
                            append("rs_errors", "Cannot read existing destination before commit " + rs_name + ".")
                        else
                            set rs_prior_len to safe_text_byte_length_capped(rs_existing_read.text, MAX_RESTORE_PRIOR_BYTES + 1)
                            if rs_prior_len < 0 then
                                append("rs_errors", "Existing restore destination is not valid UTF-8 " + rs_name + ".")
                                break
                            end
                            set rs_prior_bytes to rs_prior_bytes + rs_prior_len
                            if rs_prior_bytes > MAX_RESTORE_PRIOR_BYTES then
                                append("rs_errors", "Restore aggregate rollback snapshot size exceeds the maximum supported limit (" + to_text(MAX_RESTORE_PRIOR_BYTES) + " bytes).")
                                break
                            end
                            set rs_prior to {present: yes, text: rs_existing_read.text}
                        end
                    end
                end
                append("rs_prepared", {name: rs_name, out: rs_out, text: rs_decoded.text, prior: rs_prior})
            end
        end
        if length(rs_errors) > 0 then
            give back {ok: no, restored: [], errors: rs_errors, message: join(rs_errors, " "), rollback_failed: no, dirty_paths: []}
        end
        set rs_committed to []
        set rs_dirty_paths to []
        set rs_rollback_failed to no
        for each rs_item in rs_prepared
            set rs_written to restore_write_staged(rs_target, rs_target_real, rs_item.name, rs_item.text)
            if rs_written.ok is yes then
                append("rs_committed", {name: rs_item.name, out: rs_item.out, prior_present: rs_written.prior_present, prior_text: rs_written.prior_text, expected_text: rs_item.text})
            else
                append("rs_errors", "Cannot write " + rs_item.out + ": " + rs_written.message)
                set rs_write_rf to no
                try
                    set rs_write_rf to rs_written.rollback_failed
                catch rs_write_rf_error
                    set rs_write_rf to no
                end
                if rs_write_rf is yes then
                    set rs_rollback_failed to yes
                    if contains(rs_dirty_paths, rs_item.out) is no then
                        append("rs_dirty_paths", rs_item.out)
                    end
                end
                set rs_write_dirty to []
                try
                    if is_list(rs_written.dirty_paths) then
                        set rs_write_dirty to rs_written.dirty_paths
                    end
                catch rs_write_dirty_error
                    set rs_write_dirty to []
                end
                for each rs_write_dirty_path in rs_write_dirty
                    set rs_rollback_failed to yes
                    if contains(rs_dirty_paths, rs_write_dirty_path) is no then
                        append("rs_dirty_paths", rs_write_dirty_path)
                    end
                end
            end
        end
        if length(rs_errors) > 0 then
            set rs_rollback_errors to []
            set rs_rollback_i to length(rs_committed) - 1
            while rs_rollback_i >= 0
                set rs_undo to rs_committed[rs_rollback_i]
                if rs_undo.prior_present is yes then
                    set rs_restored_prior to restore_write_staged(rs_target, rs_target_real, rs_undo.name, rs_undo.prior_text)
                    if rs_restored_prior.ok is no then
                        append("rs_rollback_errors", "Rollback failed for " + rs_undo.name + ": " + rs_restored_prior.message)
                        set rs_rollback_failed to yes
                        if contains(rs_dirty_paths, rs_undo.out) is no then
                            append("rs_dirty_paths", rs_undo.out)
                        end
                    end
                else
                    set rs_removed to restore_delete_committed(rs_target, rs_target_real, rs_undo.name, rs_undo.expected_text)
                    if rs_removed.ok is no then
                        append("rs_rollback_errors", "Rollback failed for " + rs_undo.name + ": " + rs_removed.message)
                        set rs_rollback_failed to yes
                        if contains(rs_dirty_paths, rs_undo.out) is no then
                            append("rs_dirty_paths", rs_undo.out)
                        end
                    end
                end
                set rs_rollback_i to rs_rollback_i - 1
            end
            for each rs_rollback_error in rs_rollback_errors
                append("rs_errors", rs_rollback_error)
            end
            give back {ok: no, restored: [], errors: rs_errors, message: join(rs_errors, " "), rollback_failed: rs_rollback_failed, dirty_paths: rs_dirty_paths}
        end
        for each rs_item in rs_prepared
            append("rs_restored", rs_item.out)
        end
        give back {ok: yes, restored: rs_restored, errors: [], message: "", rollback_failed: no, dirty_paths: []}
    end

    // Report objects that exist in the store but are not described by the
    // committed index or snapshot list.  These are safe to delete with prune,
    // but their presence signals an interrupted write.
    to check_orphans(co_repo, co_index_ok, co_snapshots_ok)
        set co_errors to []
        if co_index_ok is no then
            give back {errors: co_errors}
        end
        set co_index_ids to collections.defaultdict(no)
        for each co_chunk in index_payload(co_repo.index).chunks
            set co_index_ids to collections.put(co_index_ids, co_chunk.id, yes)
        end
        set co_index_pack_ids to collections.defaultdict(no)
        for each co_pack in index_packs(co_repo.index)
            set co_index_pack_ids to collections.put(co_index_pack_ids, co_pack.id, yes)
        end
        set co_chunk_list to store_list(co_repo.store, "chunk-")
        if co_chunk_list.ok is yes then
            for each co_key in co_chunk_list.keys
                set co_id to text.slice(co_key, 6, length(co_key) - 6)
                if is_valid_id(co_id) is yes and collections.get(co_index_ids, co_id).value is no then
                    append("co_errors", "Orphan chunk object " + co_id + " is not referenced by the index; run prune to remove it.")
                end
            end
        end
        set co_pack_list to store_list(co_repo.store, "pack-")
        if co_pack_list.ok is yes then
            for each co_key in co_pack_list.keys
                set co_id to text.slice(co_key, 5, length(co_key) - 5)
                if is_valid_id(co_id) is yes and collections.get(co_index_pack_ids, co_id).value is no then
                    append("co_errors", "Orphan pack object " + co_id + " is not referenced by the index; run prune to remove it.")
                end
            end
        end
        if co_snapshots_ok is yes then
            set co_snapshot_ids to collections.defaultdict(no)
            for each co_snap_id in co_repo.snapshots.ids
                set co_snapshot_ids to collections.put(co_snapshot_ids, co_snap_id, yes)
            end
            set co_snapshot_list to store_list(co_repo.store, "snapshot-")
            if co_snapshot_list.ok is yes then
                for each co_key in co_snapshot_list.keys
                    set co_id to text.slice(co_key, 9, length(co_key) - 9)
                    if is_valid_id(co_id) is yes and collections.get(co_snapshot_ids, co_id).value is no then
                        append("co_errors", "Orphan snapshot object " + co_id + " is not referenced by the snapshot list; run prune to remove it.")
                    end
                end
            end
        end
        give back {errors: co_errors}
    end

    to check_lock_errors(cl_repo)
        set cl_errors to []
        set cl_info to lock_inspect(cl_repo.store, {})
        if cl_info.locked is yes then
            if cl_info.malformed is yes then
                append("cl_errors", "Repository lock file is malformed; another writer may be active.")
            else
                set cl_pid to 0
                if cl_info.lock.pid is not nothing then
                    set cl_pid to floor(number_value(cl_info.lock.pid, 0))
                end
                set cl_owner to ""
                if cl_info.lock.owner is not nothing then
                    set cl_owner to to_text(cl_info.lock.owner)
                end
                if cl_info.stale is no and lock_is_mine(cl_info.lock, current_owner()) is no then
                    append("cl_errors", "Repository is locked by " + cl_owner + " (pid " + to_text(cl_pid) + ").")
                end
            end
        end
        give back {errors: cl_errors, info: cl_info}
    end

    to check_repo(ck_repo)
        set ck_errors to []
        set ck_code to ""
        set ck_chunks to 0
        set ck_snapshots to 0
        set ck_packs to 0
        set ck_pack_chunks to 0
        set ck_auth_failures to 0
        set ck_partial_uploads to []
        set ck_lock to check_lock_errors(ck_repo)
        for each ck_lock_error in ck_lock.errors
            append("ck_errors", ck_lock_error)
        end
        set ck_config to check_config_for_repo(ck_repo)
        for each ck_config_error in ck_config.errors
            append("ck_errors", ck_config_error)
        end
        if ck_code is "" and ck_config.code is not "" then
            set ck_code to ck_config.code
        end
        set ck_disk_index to load_index(ck_repo)
        if ck_disk_index.ok is no then
            append("ck_errors", ck_disk_index.message)
            if ck_code is "" then
                set ck_code to ck_disk_index.code
            end
            set ck_repo.index to empty_index()
        else
            set ck_repo.index to ck_disk_index.index
        end
        set ck_disk_snapshots to load_snapshots(ck_repo)
        if ck_disk_snapshots.ok is no then
            append("ck_errors", ck_disk_snapshots.message)
            if ck_code is "" then
                set ck_code to ck_disk_snapshots.code
            end
            set ck_repo.snapshots to empty_snapshots()
        else
            set ck_repo.snapshots to ck_disk_snapshots.snapshots
        end
        set ck_key_ok to repo_key_matches(ck_repo)
        if ck_key_ok is no then
            append("ck_errors", "Repository master key does not match config key id (key mismatch).")
        end
        if ck_repo.index.checksum is not nothing and ck_repo.index.checksum is not "" then
            if ck_repo.index.checksum is not index_digest(ck_repo.index) then
                append("ck_errors", "Repository index checksum does not match its contents.")
            end
        end
        set ck_index_map to collections.defaultdict(no)
        set ck_object_exists to collections.defaultdict(no)
        set ck_scan_work to 0
        set ck_scan_abort to no
        for each ck_chunk in index_payload(ck_repo.index).chunks
            set ck_scan_work to ck_scan_work + 1
            if ck_scan_work > MAX_SCAN_CHUNKS then
                append("ck_errors", "Repository check exceeds the maximum global chunk/scan budget.")
                set ck_scan_abort to yes
                break
            end
            set ck_index_map to collections.put(ck_index_map, ck_chunk.id, yes)
            set ck_read to store_get_capped(ck_repo.store, chunk_key(ck_chunk.id), MAX_CHUNK_TOKEN_CHARS)
            if ck_read.ok is no or ck_read.found is no then
                append("ck_errors", "Missing chunk " + ck_chunk.id + ".")
            else if ck_read.oversized is yes or safe_text_byte_length_capped(ck_read.text, MAX_CHUNK_TOKEN_CHARS + 1) > MAX_CHUNK_TOKEN_CHARS then
                append("ck_errors", "Chunk " + ck_chunk.id + " exceeds the maximum supported size.")
            else if safe_text_byte_length_capped(ck_read.text, MAX_CHUNK_TOKEN_CHARS + 1) < 0 then
                append("ck_errors", "Chunk " + ck_chunk.id + " is not valid UTF-8.")
            else
                set ck_object_exists to collections.put(ck_object_exists, ck_chunk.id, yes)
                set ck_opened to open_object_bytes(ck_repo.master_key, ck_read.text, "chunk:" + ck_chunk.id)
                if ck_opened.ok is no then
                    set ck_auth_failures to ck_auth_failures + 1
                    append("ck_errors", "Cannot decrypt chunk " + ck_chunk.id + " (key mismatch or tampered chunk).")
                else if length(ck_opened.value) > MAX_CHUNK_BYTES then
                    append("ck_errors", "Chunk " + ck_chunk.id + " exceeds the maximum supported size.")
                else if derive_chunk_id(ck_repo.master_key, ck_opened.value) is not ck_chunk.id then
                    append("ck_errors", "Chunk content does not match id " + ck_chunk.id + " (tampered chunk).")
                else if length(ck_opened.value) is not ck_chunk.size then
                    append("ck_errors", "Chunk size does not match index for " + ck_chunk.id + ".")
                else
                    set ck_chunks to ck_chunks + 1
                end
            end
        end
        for each ck_pack in index_packs(ck_repo.index)
            if ck_scan_abort is yes then
                break
            end
            if is_record(ck_pack) and is_list(ck_pack.chunks) then
                set ck_scan_work to ck_scan_work + length(ck_pack.chunks)
            else
                set ck_scan_work to ck_scan_work + 1
            end
            if ck_scan_work > MAX_SCAN_CHUNKS or ck_scan_work > MAX_SCAN_WORK then
                append("ck_errors", "Repository check exceeds the maximum global pack/scan budget.")
                set ck_scan_abort to yes
                break
            end
            set ck_pack_result to verify_pack(ck_repo, ck_pack)
            if ck_pack_result.ok is no then
                for each ck_pack_error in ck_pack_result.errors
                    append("ck_errors", ck_pack_error)
                end
                if ck_code is "" and ck_pack_result.code is not "" then
                    set ck_code to ck_pack_result.code
                end
            else
                set ck_packs to ck_packs + 1
                set ck_pack_chunks to ck_pack_chunks + ck_pack_result.chunks
            end
        end
        if length(ck_repo.snapshots.ids) > MAX_SNAPSHOT_IDS then
            append("ck_errors", "Snapshot list exceeds the maximum snapshot count.")
            set ck_scan_abort to yes
        end
        set ck_budget to validation_budget_new()
        for each ck_id in ck_repo.snapshots.ids
            if ck_scan_abort is yes then
                break
            end
            set ck_loaded to load_snapshot_budget(ck_repo, ck_id, ck_budget)
            set ck_budget to ck_loaded.budget
            if ck_loaded.ok is no then
                append("ck_errors", ck_loaded.message)
                if contains(ck_loaded.message, "budget") then
                    set ck_scan_abort to yes
                    break
                end
            else
                set ck_snapshots to ck_snapshots + 1
                for each ck_file in ck_loaded.snapshot.files
                    if ck_scan_abort is yes then
                        break
                    end
                    for each ck_ref in ck_file.chunks
                        set ck_scan_work to ck_scan_work + 1
                        if ck_scan_work > MAX_SCAN_CHUNKS or ck_scan_work > MAX_SCAN_WORK then
                            append("ck_errors", "Repository check exceeds the maximum global snapshot/scan budget.")
                            set ck_scan_abort to yes
                            break
                        end
                        if collections.get(ck_index_map, ck_ref.id).value is no then
                            append("ck_errors", "Snapshot " + ck_id + " references missing index entry " + ck_ref.id + ".")
                        end
                        if collections.get(ck_index_map, ck_ref.id).value is yes then
                            if collections.get(ck_object_exists, ck_ref.id).value is no then
                                append("ck_errors", "Snapshot " + ck_id + " references missing chunk object " + ck_ref.id + ".")
                            end
                        else if store_has(ck_repo.store, chunk_key(ck_ref.id)) is no then
                            append("ck_errors", "Snapshot " + ck_id + " references missing chunk object " + ck_ref.id + ".")
                        end
                    end
                end
            end
        end
        set ck_uploads to store_list(ck_repo.store, UPLOAD_META_PREFIX)
        if ck_uploads.ok is yes then
            for each ck_upload_key in ck_uploads.keys
                set ck_upload_id to text.slice(ck_upload_key, length(UPLOAD_META_PREFIX), length(ck_upload_key) - length(UPLOAD_META_PREFIX))
                set ck_upload_status to upload_status(ck_repo.store, ck_upload_id)
                if ck_upload_status.ok is yes and length(ck_upload_status.missing) > 0 then
                    append("ck_partial_uploads", ck_upload_id)
                    append("ck_errors", "Incomplete upload " + ck_upload_id + " (" + to_text(length(ck_upload_status.missing)) + " part(s) missing); rerun backup to resume it.")
                    if ck_code is "" then
                        set ck_code to "partial_upload"
                    end
                else if ck_upload_status.ok is no then
                    append("ck_errors", "Upload journal " + ck_upload_id + " is invalid: " + ck_upload_status.message)
                    if ck_code is "" then
                        set ck_code to ck_upload_status.code
                    end
                end
            end
        end
        set ck_all_keys to store_list(ck_repo.store, "")
        if ck_all_keys.ok is yes then
            for each ck_pending_key in ck_all_keys.keys
                if is_repo_pending_key(ck_pending_key) is yes then
                    append("ck_errors", "Uncommitted write " + ck_pending_key + " remains in the repository; rerun the interrupted operation or remove it after verifying no writer is active.")
                    if ck_code is "" then
                        set ck_code to "partial_write"
                    end
                end
            end
        end
        // Unreferenced objects are safe garbage left by an interrupted
        // commit, not corruption.  Surface them for prune without failing
        // check, since a crash can leave a fully-written pack before its
        // index commit.
        set ck_orphans to check_orphans(ck_repo, ck_disk_index.ok, ck_disk_snapshots.ok)
        set ck_orphan_notes to ck_orphans.errors
        if length(ck_errors) = 0 and ck_key_ok is no then
            append("ck_errors", "Repository key verification failed.")
        end
        if length(ck_errors) > 0 then
            if ck_code is "" then
                set ck_code to "integrity_error"
            end
            if ck_key_ok is no then
                set ck_code to "key_mismatch"
            end
        end
        give back {ok: length(ck_errors) is 0, code: ck_code, chunks: ck_chunks, snapshots: ck_snapshots, packs: ck_packs, pack_chunks: ck_pack_chunks, key_ok: ck_key_ok, auth_failures: ck_auth_failures, partial_uploads: ck_partial_uploads, orphans: ck_orphan_notes, lock: ck_lock.info.lock, locked: ck_lock.info.locked, lock_stale: ck_lock.info.stale, errors: ck_errors, message: ""}
    end

    to referenced_chunks(rc_repo)
        set rc_refs to []
        set rc_seen to collections.defaultdict(no)
        set rc_error to ""
        set rc_work to 0
        set rc_budget to validation_budget_new()
        if not is_record(rc_repo.snapshots) or not is_list(rc_repo.snapshots.ids) then
            give back {ok: no, refs: [], message: "Snapshot list is malformed."}
        end
        if length(rc_repo.snapshots.ids) > MAX_SNAPSHOT_IDS then
            give back {ok: no, refs: [], message: "Snapshot list exceeds the maximum snapshot count."}
        end
        for each rc_id in rc_repo.snapshots.ids
            if rc_error is not "" then
                break
            end
            set rc_loaded to load_snapshot_budget(rc_repo, rc_id, rc_budget)
            set rc_budget to rc_loaded.budget
            if rc_loaded.ok is no then
                set rc_error to rc_loaded.message
            else
                for each rc_file in rc_loaded.snapshot.files
                    for each rc_chunk in rc_file.chunks
                        set rc_work to rc_work + 1
                        if rc_work > MAX_SCAN_CHUNKS or rc_work > MAX_SCAN_WORK then
                            set rc_error to "Repository snapshot reference scan exceeds the maximum global work budget."
                            break
                        end
                        if collections.get(rc_seen, rc_chunk.id).value is no then
                            append("rc_refs", rc_chunk.id)
                            set rc_seen to collections.put(rc_seen, rc_chunk.id, yes)
                        end
                    end
                    if rc_error is not "" then
                        break
                    end
                end
            end
        end
        give back {ok: rc_error is "", refs: rc_refs, message: rc_error}
    end

    to pack_has_reference(phr_pack, phr_refs)
        if not is_record(phr_pack) then
            give back no
        end
        if not is_list(phr_pack.chunks) then
            give back no
        end
        set phr_ref_map to collections.defaultdict(no)
        if is_list(phr_refs) then
            for each phr_ref in phr_refs
                if is_text(phr_ref) then
                    set phr_ref_map to collections.put(phr_ref_map, phr_ref, yes)
                end
            end
        end
        for each phr_id in phr_pack.chunks
            if is_text(phr_id) and collections.get(phr_ref_map, phr_id).value is yes then
                give back yes
            end
        end
        give back no
    end

    to prune_impl(pr_repo, pr_options)
        set pr_options_check to option_record_validate(pr_options, ["defer_delete", "force", "owner", "stale_seconds", "note"], "prune")
        if pr_options_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: pr_repo, removed: 0, kept: 0, removed_packs: 0, kept_packs: 0, message: pr_options_check.message}
        end
        set pr_defer_check to option_bool(pr_options, "defer_delete", no)
        if pr_defer_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: pr_repo, removed: 0, kept: 0, removed_packs: 0, kept_packs: 0, message: pr_defer_check.message}
        end
        set pr_remote_ok to yes
        set pr_remote_msg to ""
        if repo_key_matches(pr_repo) is no then
            give back {ok: no, code: "key_mismatch", repo: pr_repo, removed: 0, kept: 0, removed_packs: 0, kept_packs: 0, message: "Repository master key does not match config key id (key mismatch)."}
        end
        set pr_config_checked to check_config_for_repo(pr_repo)
        if pr_config_checked.ok is no then
            give back {ok: no, code: pr_config_checked.code, repo: pr_repo, removed: 0, kept: 0, removed_packs: 0, kept_packs: 0, errors: pr_config_checked.errors, message: join(pr_config_checked.errors, " ")}
        end
        set pr_disk_index to load_index(pr_repo)
        if pr_disk_index.ok is no then
            give back {ok: no, code: pr_disk_index.code, repo: pr_repo, removed: 0, kept: 0, removed_packs: 0, kept_packs: 0, message: pr_disk_index.message}
        end
        set pr_repo.index to pr_disk_index.index
        set pr_repo.index_base_generation to index_generation(pr_disk_index.index)
        set pr_repo.index_base_checksum to index_digest(pr_disk_index.index)
        set pr_disk_snapshots to load_snapshots(pr_repo)
        if pr_disk_snapshots.ok is no then
            give back {ok: no, code: pr_disk_snapshots.code, repo: pr_repo, removed: 0, kept: 0, removed_packs: 0, kept_packs: 0, message: pr_disk_snapshots.message}
        end
        set pr_repo.snapshots to pr_disk_snapshots.snapshots
        set pr_repo.snapshots_base_checksum to snapshots_digest(pr_disk_snapshots.snapshots.ids)
        set pr_refs to referenced_chunks(pr_repo)
        if pr_refs.ok is no then
            give back {ok: no, code: "snapshot_corrupt", repo: pr_repo, removed: 0, kept: 0, removed_packs: 0, kept_packs: 0, message: pr_refs.message}
        end
        set pr_ref_map to collections.defaultdict(no)
        for each pr_ref in pr_refs.refs
            set pr_ref_map to collections.put(pr_ref_map, pr_ref, yes)
        end
        set pr_index_map to collections.defaultdict(no)
        for each pr_index_chunk in index_payload(pr_repo.index).chunks
            set pr_index_map to collections.put(pr_index_map, pr_index_chunk.id, pr_index_chunk)
        end
        // Refuse to prune when a snapshot references a chunk the index does
        // not describe, otherwise the garbage pass below could delete live data.
        set pr_missing_index to []
        for each pr_ref in pr_refs.refs
            if collections.get(pr_index_map, pr_ref).value is nothing then
                append("pr_missing_index", pr_ref)
            end
        end
        if length(pr_missing_index) > 0 then
            give back {ok: no, code: "index_inconsistent", repo: pr_repo, removed: 0, kept: 0, removed_packs: 0, kept_packs: 0, message: "Snapshot references " + to_text(length(pr_missing_index)) + " chunk(s) missing from the index; refusing to prune."}
        end
        // Verify every referenced chunk object exists before touching anything.
        set pr_missing_objects to []
        for each pr_ref in pr_refs.refs
            if store_has(pr_repo.store, chunk_key(pr_ref)) is no then
                append("pr_missing_objects", pr_ref)
            end
        end
        if length(pr_missing_objects) > 0 then
            give back {ok: no, code: "chunk_missing", repo: pr_repo, removed: 0, kept: 0, removed_packs: 0, kept_packs: 0, message: "Repository is missing " + to_text(length(pr_missing_objects)) + " referenced chunk object(s); run check before pruning."}
        end
        // Verify every referenced chunk object before deleting anything so a
        // tampered standalone chunk cannot survive prune unnoticed.
        set pr_bad_objects to []
        for each pr_ref in pr_refs.refs
            set pr_ref_record to collections.get(pr_index_map, pr_ref).value
            if chunk_object_valid(pr_repo.store, pr_repo.master_key, pr_ref_record) is no then
                append("pr_bad_objects", "Referenced chunk " + pr_ref + " is tampered or cannot be authenticated.")
            end
        end
        if length(pr_bad_objects) > 0 then
            give back {ok: no, code: "tampered_chunk", repo: pr_repo, removed: 0, kept: 0, removed_packs: 0, kept_packs: 0, errors: pr_bad_objects, message: join(pr_bad_objects, " ")}
        end
        set pr_kept_packs to []
        set pr_pre_errors to []
        set pr_error_code to "tampered_pack"
        for each pr_pack in index_packs(pr_repo.index)
            set pr_pack_used to no
            if is_record(pr_pack) and is_list(pr_pack.chunks) then
                for each pr_pack_chunk in pr_pack.chunks
                    if collections.get(pr_ref_map, pr_pack_chunk).value is yes then
                        set pr_pack_used to yes
                    end
                end
            end
            if pr_pack_used is yes then
                set pr_verified to verify_pack(pr_repo, pr_pack)
                if pr_verified.ok is no then
                    for each pr_pack_error in pr_verified.errors
                        append("pr_pre_errors", pr_pack_error)
                    end
                    if pr_verified.code is not "" then
                        set pr_error_code to pr_verified.code
                    end
                else
                    append("pr_kept_packs", pr_pack)
                end
            end
        end
        if length(pr_pre_errors) > 0 then
            give back {ok: no, code: pr_error_code, repo: pr_repo, removed: 0, kept: 0, removed_packs: 0, kept_packs: 0, errors: pr_pre_errors, message: join(pr_pre_errors, " ")}
        end
        set pr_kept to []
        for each pr_chunk in index_payload(pr_repo.index).chunks
            if collections.get(pr_ref_map, pr_chunk.id).value is yes then
                append("pr_kept", pr_chunk)
            end
        end
        // Commit the smaller, consistent index BEFORE deleting any object.  A
        // crash here leaves only unreferenced garbage, never a dangling index.
        set pr_repo.index to {version: FORMAT_VERSION, generation: index_generation(pr_repo.index), chunks: pr_kept, packs: pr_kept_packs, checksum: ""}
        set pr_saved to commit_index_exact(pr_repo)
        if result_locally_failed(pr_saved) then
            give back {ok: no, code: pr_saved.code, repo: pr_repo, removed: 0, kept: length(pr_kept), removed_packs: 0, kept_packs: length(pr_kept_packs), message: pr_saved.message}
        end
        if is_record(pr_saved.repo) then
            set pr_repo to pr_saved.repo
        end
        if is_record(pr_saved.index) then
            set pr_repo.index to pr_saved.index
        end
        set pr_repo.index_base_checksum to pr_saved.checksum
        if pr_saved.remote_ok is no then
            set pr_remote_ok to no
            set pr_remote_msg to pr_saved.message
        end
        if pr_defer_check.value is yes then
            if pr_remote_ok is no then
                give back {ok: no, partial: yes, local_ok: yes, code: "", repo: pr_repo, removed: 0, kept: length(pr_kept), removed_packs: 0, kept_packs: length(pr_kept_packs), deferred: yes, remote_ok: no, degraded: yes, message: "Remote index write failed; local mirror updated. " + pr_remote_msg}
            end
            give back {ok: yes, code: "", repo: pr_repo, removed: 0, kept: length(pr_kept), removed_packs: 0, kept_packs: length(pr_kept_packs), deferred: yes, message: ""}
        end
        set pr_kept_ids to collections.defaultdict(no)
        for each pr_chunk in pr_kept
            set pr_kept_ids to collections.put(pr_kept_ids, pr_chunk.id, yes)
        end
        set pr_kept_pack_ids to collections.defaultdict(no)
        for each pr_pack in pr_kept_packs
            set pr_kept_pack_ids to collections.put(pr_kept_pack_ids, pr_pack.id, yes)
        end
        set pr_snapshot_ids to collections.defaultdict(no)
        for each pr_snap_id in pr_repo.snapshots.ids
            set pr_snapshot_ids to collections.put(pr_snapshot_ids, pr_snap_id, yes)
        end
        set pr_removed to 0
        set pr_removed_packs to 0
        set pr_removed_snapshots to 0
        set pr_errors to []
        set pr_listed_chunks to store_list(pr_repo.store, "chunk-")
        if pr_listed_chunks.ok is yes then
            for each pr_key in pr_listed_chunks.keys
                set pr_id to text.slice(pr_key, 6, length(pr_key) - 6)
                if is_valid_id(pr_id) is yes and collections.get(pr_kept_ids, pr_id).value is no then
                    set pr_deleted to store_delete(pr_repo.store, pr_key)
                    if result_locally_failed(pr_deleted) then
                        append("pr_errors", pr_deleted.message)
                    else
                        if pr_deleted.remote_ok is no then
                            set pr_remote_ok to no
                            set pr_remote_msg to pr_deleted.message
                        end
                        if pr_deleted.removed is yes then
                            set pr_removed to pr_removed + 1
                        end
                    end
                end
            end
        end
        set pr_listed_packs to store_list(pr_repo.store, "pack-")
        if pr_listed_packs.ok is yes then
            for each pr_key in pr_listed_packs.keys
                set pr_id to text.slice(pr_key, 5, length(pr_key) - 5)
                if is_valid_id(pr_id) is yes and collections.get(pr_kept_pack_ids, pr_id).value is no then
                    set pr_deleted to store_delete(pr_repo.store, pr_key)
                    if result_locally_failed(pr_deleted) then
                        append("pr_errors", pr_deleted.message)
                    else
                        if pr_deleted.remote_ok is no then
                            set pr_remote_ok to no
                            set pr_remote_msg to pr_deleted.message
                        end
                        if pr_deleted.removed is yes then
                            set pr_removed_packs to pr_removed_packs + 1
                        end
                    end
                end
            end
        end
        set pr_listed_snapshots to store_list(pr_repo.store, "snapshot-")
        if pr_listed_snapshots.ok is yes then
            for each pr_key in pr_listed_snapshots.keys
                set pr_id to text.slice(pr_key, 9, length(pr_key) - 9)
                if is_valid_id(pr_id) is yes and collections.get(pr_snapshot_ids, pr_id).value is no then
                    set pr_deleted to store_delete(pr_repo.store, pr_key)
                    if result_locally_failed(pr_deleted) then
                        append("pr_errors", pr_deleted.message)
                    else
                        if pr_deleted.remote_ok is no then
                            set pr_remote_ok to no
                            set pr_remote_msg to pr_deleted.message
                        end
                        if pr_deleted.removed is yes then
                            set pr_removed_snapshots to pr_removed_snapshots + 1
                        end
                    end
                end
            end
        end
        if length(pr_errors) > 0 then
            give back {ok: no, code: "prune_partial", repo: pr_repo, removed: pr_removed, kept: length(pr_kept), removed_packs: pr_removed_packs, kept_packs: length(pr_kept_packs), removed_snapshots: pr_removed_snapshots, errors: pr_errors, message: "Index committed, but some garbage objects could not be deleted: " + join(pr_errors, " ")}
        end
        if pr_remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, code: "", repo: pr_repo, removed: pr_removed, kept: length(pr_kept), removed_packs: pr_removed_packs, kept_packs: length(pr_kept_packs), removed_snapshots: pr_removed_snapshots, remote_ok: no, degraded: yes, message: "Remote delete failed; local mirror updated. " + pr_remote_msg}
        end
        give back {ok: yes, code: "", repo: pr_repo, removed: pr_removed, kept: length(pr_kept), removed_packs: pr_removed_packs, kept_packs: length(pr_kept_packs), removed_snapshots: pr_removed_snapshots, message: ""}
    end

    to prune_repo_with(pr_repo, pr_options)
        set pr_options_check to option_record_validate(pr_options, ["defer_delete", "force", "owner", "stale_seconds", "note"], "prune")
        if pr_options_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: pr_repo, removed: 0, kept: 0, removed_packs: 0, kept_packs: 0, errors: [pr_options_check.message], message: pr_options_check.message}
        end
        set pr_force_check to option_bool(pr_options, "force", no)
        if pr_force_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: pr_repo, removed: 0, kept: 0, removed_packs: 0, kept_packs: 0, errors: [pr_force_check.message], message: pr_force_check.message}
        end
        set pr_entry to lock_enter(pr_repo.store, {owner: option_get(pr_options, "owner", current_owner()), stale_seconds: option_get(pr_options, "stale_seconds", DEFAULT_LOCK_STALE_SECONDS), force: pr_force_check.value})
        if result_locally_failed(pr_entry) then
            give back {ok: no, code: pr_entry.code, repo: pr_repo, removed: 0, kept: 0, removed_packs: 0, kept_packs: 0, lock: pr_entry.lock, message: pr_entry.message}
        end
        set pr_repo._lock_owner to to_text(option_get(pr_options, "owner", current_owner()))
        set pr_result to nothing
        set pr_left to nothing
        try
            set pr_result to prune_impl(pr_repo, pr_options)
        finally
            set pr_left to lock_leave(pr_repo.store, pr_entry)
        end
        if result_locally_failed(pr_left) then
            set pr_lock_msg to "Repository lock release failed: " + pr_left.message
            if result_locally_failed(pr_result) then
                set pr_lock_msg to pr_result.message + " " + pr_lock_msg
            end
            give back {ok: no, code: "lock_release_failed", repo: pr_repo, removed: pr_result.removed, kept: pr_result.kept, removed_packs: pr_result.removed_packs, kept_packs: pr_result.kept_packs, errors: [pr_lock_msg], lock: pr_entry.lock, message: pr_lock_msg}
        end
        if pr_entry.remote_ok is no then
            set pr_result to merge_degraded(pr_result, "Remote lock acquire failed; local mirror updated. " + pr_entry.message)
        end
        if pr_left.remote_ok is no then
            set pr_result to merge_degraded(pr_result, "Remote lock release failed; local mirror updated. " + pr_left.message)
        end
        give back pr_result
    end

    to prune_repo(pr_repo)
        give back prune_repo_with(pr_repo, {})
    end

    to forget_impl(fs_repo, fs_id, fs_options)
        set fs_options_check to option_record_validate(fs_options, ["keep_file", "defer_delete", "force", "owner", "stale_seconds", "note"], "forget")
        if fs_options_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: fs_repo, message: fs_options_check.message}
        end
        set fs_keep_check to option_bool(fs_options, "keep_file", no)
        if fs_keep_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: fs_repo, message: fs_keep_check.message}
        end
        set fs_defer_check to option_bool(fs_options, "defer_delete", no)
        if fs_defer_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: fs_repo, message: fs_defer_check.message}
        end
        set fs_disk to load_snapshots(fs_repo)
        if fs_disk.ok is no then
            give back {ok: no, code: fs_disk.code, repo: fs_repo, message: fs_disk.message}
        end
        set fs_repo.snapshots to fs_disk.snapshots
        set fs_repo.snapshots_base_checksum to snapshots_digest(fs_disk.snapshots.ids)
        if list_contains(fs_repo.snapshots.ids, fs_id) is no then
            give back {ok: no, code: "snapshot_missing", repo: fs_repo, message: "Snapshot not found: " + to_text(fs_id)}
        end
        set fs_ids to []
        for each fs_existing in fs_repo.snapshots.ids
            if fs_existing is not fs_id then
                append("fs_ids", fs_existing)
            end
        end
        // Commit the new snapshot list first so a crash can only leave an
        // orphan snapshot object, never a list that points at a missing one.
        set fs_repo.snapshots to snapshots_normalized(fs_ids)
        set fs_remote_ok to yes
        set fs_remote_msg to ""
        set fs_saved to commit_snapshots_exact(fs_repo)
        if result_locally_failed(fs_saved) then
            give back {ok: no, code: fs_saved.code, repo: fs_repo, message: fs_saved.message}
        end
        if is_record(fs_saved.repo) then
            set fs_repo to fs_saved.repo
        end
        if is_record(fs_saved.snapshots) then
            set fs_repo.snapshots to fs_saved.snapshots
        end
        set fs_repo.snapshots_base_checksum to fs_saved.checksum
        if fs_saved.remote_ok is no then
            set fs_remote_ok to no
            set fs_remote_msg to fs_saved.message
        end
        if fs_keep_check.value is yes or fs_defer_check.value is yes then
            if fs_remote_ok is no then
                give back {ok: no, partial: yes, local_ok: yes, code: "", repo: fs_repo, remote_ok: no, degraded: yes, message: "Remote write failed; local mirror updated. " + fs_remote_msg}
            end
            give back {ok: yes, code: "", repo: fs_repo, message: ""}
        end
        set fs_deleted to store_delete(fs_repo.store, snapshot_key(fs_id))
        if result_locally_failed(fs_deleted) then
            give back {ok: no, code: "snapshot_delete_failed", repo: fs_repo, message: "Snapshot list was updated but the snapshot object could not be deleted; run prune to finish cleanup. " + fs_deleted.message}
        end
        if fs_deleted.remote_ok is no then
            set fs_remote_ok to no
            set fs_remote_msg to fs_deleted.message
        end
        if fs_remote_ok is no then
            give back {ok: no, partial: yes, local_ok: yes, code: "", repo: fs_repo, remote_ok: no, degraded: yes, message: "Remote snapshot delete failed; local mirror updated. " + fs_remote_msg}
        end
        give back {ok: yes, code: "", repo: fs_repo, message: ""}
    end

    to forget_snapshot(fs_repo, fs_id, fs_options)
        set fs_options_check to option_record_validate(fs_options, ["keep_file", "defer_delete", "force", "owner", "stale_seconds", "note"], "forget")
        if fs_options_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: fs_repo, lock: nothing, message: fs_options_check.message}
        end
        set fs_force_check to option_bool(fs_options, "force", no)
        if fs_force_check.ok is no then
            give back {ok: no, code: "invalid_argument", repo: fs_repo, lock: nothing, message: fs_force_check.message}
        end
        set fs_entry to lock_enter(fs_repo.store, {owner: option_get(fs_options, "owner", current_owner()), stale_seconds: option_get(fs_options, "stale_seconds", DEFAULT_LOCK_STALE_SECONDS), force: fs_force_check.value})
        if result_locally_failed(fs_entry) then
            give back {ok: no, code: fs_entry.code, repo: fs_repo, lock: fs_entry.lock, message: fs_entry.message}
        end
        set fs_repo._lock_owner to to_text(option_get(fs_options, "owner", current_owner()))
        set fs_result to nothing
        set fs_left to nothing
        try
            set fs_result to forget_impl(fs_repo, fs_id, fs_options)
        finally
            set fs_left to lock_leave(fs_repo.store, fs_entry)
        end
        if result_locally_failed(fs_left) then
            set fs_lock_msg to "Repository lock release failed: " + fs_left.message
            if result_locally_failed(fs_result) then
                set fs_lock_msg to fs_result.message + " " + fs_lock_msg
            end
            give back {ok: no, code: "lock_release_failed", repo: fs_repo, errors: [fs_lock_msg], lock: fs_entry.lock, message: fs_lock_msg}
        end
        if fs_entry.remote_ok is no then
            set fs_result to merge_degraded(fs_result, "Remote lock acquire failed; local mirror updated. " + fs_entry.message)
        end
        if fs_left.remote_ok is no then
            set fs_result to merge_degraded(fs_result, "Remote lock release failed; local mirror updated. " + fs_left.message)
        end
        give back fs_result
    end

    to stats_repo(st_repo)
        if not is_record(st_repo) then
            give back {ok: no, snapshots: 0, files: 0, bytes: 0, chunks: 0, chunk_bytes: 0, errors: ["Repository record is malformed."], repo_id: "", message: "Repository record is malformed."}
        end
        set st_snapshots to 0
        set st_files to 0
        set st_bytes to 0
        set st_errors to []
        set st_ids to []
        if is_record(st_repo.snapshots) then
            if is_list(st_repo.snapshots.ids) then
                set st_ids to st_repo.snapshots.ids
            else if st_repo.snapshots.ids is not nothing then
                append("st_errors", "Snapshot list is malformed.")
            end
        end
        if length(st_ids) > MAX_SNAPSHOT_IDS then
            append("st_errors", "Snapshot list exceeds the maximum snapshot count.")
        end
        set st_snapshot_work to 0
        set st_budget to validation_budget_new()
        for each st_id in st_ids
            set st_snapshot_work to st_snapshot_work + 1
            if st_snapshot_work > MAX_SNAPSHOT_IDS or st_snapshot_work > MAX_SCAN_WORK then
                append("st_errors", "Repository scan exceeds the maximum snapshot/work budget.")
                break
            end
            set st_loaded to load_snapshot_budget(st_repo, st_id, st_budget)
            set st_budget to st_loaded.budget
            if st_loaded.ok is no then
                append("st_errors", st_loaded.message)
                if contains(st_loaded.message, "budget") then
                    break
                end
            else
                set st_snapshots to st_snapshots + 1
                set st_files to st_files + st_loaded.snapshot.summary.files
                set st_bytes to st_bytes + st_loaded.snapshot.summary.bytes
                if st_files > MAX_SCAN_FILES then
                    append("st_errors", "Repository scan exceeds the maximum global file budget.")
                    break
                end
            end
        end
        set st_chunk_bytes to 0
        set st_chunks to []
        if is_record(st_repo.index) then
            set st_chunks to index_payload(st_repo.index).chunks
        end
        if not is_list(st_chunks) then
            append("st_errors", "Repository index chunks are malformed.")
            set st_chunks to []
        end
        if length(st_chunks) > MAX_SCAN_CHUNKS then
            append("st_errors", "Repository scan exceeds the maximum global chunk budget.")
        end
        for each st_chunk in st_chunks
            if is_record(st_chunk) then
                if valid_nonnegative_integer(st_chunk.size, MAX_CHUNK_BYTES) is yes then
                    set st_chunk_bytes to st_chunk_bytes + floor(st_chunk.size)
                else
                    append("st_errors", "Repository index contains a malformed chunk size.")
                end
            else
                append("st_errors", "Repository index contains a malformed chunk record.")
            end
        end
        set st_repo_id to ""
        if is_record(st_repo.config) then
            if is_text(st_repo.config.repo_id) then
                set st_repo_id to st_repo.config.repo_id
            end
        end
        give back {ok: length(st_errors) is 0, snapshots: st_snapshots, files: st_files, bytes: st_bytes, chunks: length(st_chunks), chunk_bytes: st_chunk_bytes, errors: st_errors, repo_id: st_repo_id, message: join(st_errors, " ")}
    end

    to diff_snapshots(df_repo, df_first_id, df_second_id)
        set df_first to load_snapshot(df_repo, df_first_id)
        if df_first.ok is no then
            give back {ok: no, added: [], removed: [], changed: [], message: df_first.message}
        end
        set df_second to load_snapshot(df_repo, df_second_id)
        if df_second.ok is no then
            give back {ok: no, added: [], removed: [], changed: [], message: df_second.message}
        end
        set df_added to []
        set df_removed to []
        set df_changed to []
        set df_first_map to files_path_map(df_first.snapshot.files)
        set df_second_map to files_path_map(df_second.snapshot.files)
        for each df_file in df_second.snapshot.files
            set df_old_file to collections.get(df_first_map, df_file.path).value
            if df_old_file is nothing then
                append("df_added", df_file.path)
            else if file_digest(df_old_file) is not file_digest(df_file) then
                append("df_changed", df_file.path)
            end
        end
        for each df_file in df_first.snapshot.files
            if collections.get(df_second_map, df_file.path).value is nothing then
                append("df_removed", df_file.path)
            end
        end
        give back {ok: yes, added: sort(df_added), removed: sort(df_removed), changed: sort(df_changed), message: ""}
    end

    to find_files(ff_repo, ff_pattern)
        if not is_text(ff_pattern) then
            give back {ok: no, files: [], errors: ["Find pattern must be text."], message: "Find pattern must be text."}
        end
        set ff_pattern_bytes to safe_text_byte_length_capped(ff_pattern, MAX_FIND_PATTERN_BYTES + 1)
        if ff_pattern_bytes < 0 then
            give back {ok: no, files: [], errors: ["Find pattern is not valid UTF-8."], message: "Find pattern is not valid UTF-8."}
        end
        if ff_pattern_bytes > MAX_FIND_PATTERN_BYTES then
            give back {ok: no, files: [], errors: ["Find pattern exceeds the maximum supported size."], message: "Find pattern exceeds the maximum supported size."}
        end
        if not is_record(ff_repo.snapshots) or not is_list(ff_repo.snapshots.ids) then
            give back {ok: no, files: [], errors: ["Snapshot list is malformed."], message: "Snapshot list is malformed."}
        end
        if length(ff_repo.snapshots.ids) > MAX_SNAPSHOT_IDS then
            give back {ok: no, files: [], errors: ["Snapshot list exceeds the maximum snapshot count."], message: "Snapshot list exceeds the maximum snapshot count."}
        end
        set ffr_results to []
        set ffr_lower to lowercase(ff_pattern)
        set ffr_errors to []
        set ffr_file_work to 0
        set ffr_char_work to ff_pattern_bytes
        set ffr_scan_abort to no
        set ffr_budget to validation_budget_new()
        for each ffr_id in ff_repo.snapshots.ids
            if ffr_scan_abort is yes then
                break
            end
            set ffr_loaded to load_snapshot_budget(ff_repo, ffr_id, ffr_budget)
            set ffr_budget to ffr_loaded.budget
            if ffr_loaded.ok is no then
                append("ffr_errors", ffr_loaded.message)
                if contains(ffr_loaded.message, "budget") then
                    set ffr_scan_abort to yes
                    break
                end
            else
                for each ffr_file in ffr_loaded.snapshot.files
                    set ffr_file_work to ffr_file_work + 1
                    if ffr_file_work > MAX_SCAN_FILES or ffr_file_work > MAX_SCAN_WORK then
                        append("ffr_errors", "Repository scan exceeds the maximum global file/work budget.")
                        set ffr_scan_abort to yes
                        break
                    end
                    set ffr_path_bytes to safe_text_byte_length_capped(ffr_file.path, MAX_SNAPSHOT_PATH_BYTES)
                    if ffr_path_bytes < 0 then
                        append("ffr_errors", "Repository snapshot path is not valid UTF-8.")
                        set ffr_scan_abort to yes
                        break
                    end
                    set ffr_char_work to ffr_char_work + ffr_path_bytes + ff_pattern_bytes
                    if ffr_char_work > MAX_FIND_WORK then
                        append("ffr_errors", "Repository scan exceeds the maximum global find character/work budget.")
                        set ffr_scan_abort to yes
                        break
                    end
                    if contains(lowercase(ffr_file.path), ffr_lower) then
                        append("ffr_results", {snapshot: ffr_id, path: ffr_file.path, size: ffr_file.size})
                    end
                end
            end
        end
        set ffr_sorted to sort(ffr_results, "path")
        if length(ffr_errors) > 0 then
            give back {ok: no, files: ffr_sorted, errors: ffr_errors, message: join(ffr_errors, " ")}
        end
        give back {ok: yes, files: ffr_sorted, errors: ffr_errors, message: ""}
    end

    to cat_chunk(cc_repo, cc_id)
        if is_valid_id(cc_id) is no then
            give back {ok: no, value: nothing, message: "Chunk id is malformed."}
        end
        set cc_read to store_get_capped(cc_repo.store, chunk_key(cc_id), MAX_CHUNK_TOKEN_CHARS)
        if cc_read.ok is no or cc_read.found is no then
            give back {ok: no, value: nothing, message: "Chunk not found: " + cc_id}
        end
        set cc_text_len to safe_text_byte_length_capped(cc_read.text, MAX_CHUNK_TOKEN_CHARS + 1)
        if cc_read.oversized is yes or (cc_text_len >= 0 and cc_text_len > MAX_CHUNK_TOKEN_CHARS) then
            give back {ok: no, value: nothing, message: "Chunk exceeds the maximum supported size: " + cc_id}
        end
        if cc_text_len < 0 then
            give back {ok: no, value: nothing, message: "Chunk token is not valid UTF-8: " + cc_id}
        end
        set cc_opened to open_object_bytes(cc_repo.master_key, cc_read.text, "chunk:" + cc_id)
        if cc_opened.ok is no then
            give back {ok: no, value: nothing, message: cc_opened.error}
        end
        if length(cc_opened.value) > MAX_CHUNK_BYTES then
            give back {ok: no, value: nothing, message: "Chunk exceeds the maximum supported size: " + cc_id}
        end
        if derive_chunk_id(cc_repo.master_key, cc_opened.value) is not cc_id then
            give back {ok: no, value: nothing, message: "Chunk content does not match id " + cc_id + " (tampered chunk)."}
        end
        set cc_text to nothing
        try
            set cc_text to bytes.text(cc_opened.value)
        catch cc_text_error
            give back {ok: no, value: nothing, message: "Chunk is not valid text."}
        end
        give back {ok: yes, value: cc_text, message: ""}
    end

    to cat_snapshot(cs_repo, cs_id)
        set cs_loaded to load_snapshot(cs_repo, cs_id)
        if cs_loaded.ok is no then
            give back {ok: no, value: nothing, message: cs_loaded.message}
        end
        give back {ok: yes, value: json.stringify(cs_loaded.snapshot), message: ""}
    end

    // ---- CLI --------------------------------------------------------------

    to usage()
        set us_lines to ["app-restic - encrypted, deduplicated backups with local and remote repositories", "", "Usage:", "  rb run src/app-restic.rb --repo URI --password-file FILE <command> [options]", "  rb run src/app-restic.rb --help", "", "Global options:", "  --repo URI, -r URI       local:DIR or remote:http://host/repo", "  --password-file FILE     read the password from FILE (raw --password/-p is rejected)", "", "Commands:", "  init                     create a repository", "  backup PATH...           snapshot files and directories", "  snapshots                list snapshots", "  ls SNAPSHOT              list files in a snapshot", "  restore SNAPSHOT --target DIR [--flat]", "  check                    verify chunk and snapshot integrity", "  forget SNAPSHOT [--prune] [--keep-file]", "  prune                    delete unreferenced chunks", "  stats                    show repository statistics", "  find PATTERN             find files across snapshots", "  diff SNAP1 SNAP2         compare two snapshots", "  cat chunk ID | cat snapshot ID", "  help                     show this help", "", "Backup options:", "  --tag TAG                attach a tag (repeatable)", "  --host NAME              host label (default: localhost)", "  --time SECONDS           snapshot time", "  --parent ID              parent snapshot id", "  --exclude TEXT           skip paths containing TEXT (repeatable)", "  --dry-run                compute without writing", "  --pack-size BYTES        flush a pack after this many chunk bytes", "  --part-size BYTES        resumable upload part size (0 disables parts)", "", "Locking:", "  backup, prune, and forget take an advisory repository lock.", "  A lock records owner, pid, host, time, and token; stale locks are", "  reclaimable and live foreign locks fail with actionable errors.", "", "Local repositories may be an existing directory or a file prefix.", "Redblue has no mkdir or binary file reader, so nested restore targets and", "files that are not valid UTF-8 must already exist or are refused."]
        give back join(us_lines, "\n")
    end

    to command_error(ce_message)
        give back {ok: no, output: "", message: ce_message}
    end

    to command_success(cs_output)
        give back {ok: yes, output: cs_output, message: ""}
    end

    to degraded_command_error(dce_action, dce_result)
        set dce_message to dce_action + ": Remote persistence failed."
        if is_record(dce_result) and is_text(dce_result.message) and dce_result.message is not "" then
            set dce_message to dce_action + ": " + dce_result.message
        end
        give back command_error(dce_message)
    end

    to parse_number_option(pno_raw, pno_label)
        if not is_text(pno_raw) then
            give back {ok: no, value: 0, message: pno_label + " must be a number."}
        end
        set pno_value to nothing
        try
            set pno_value to to_number(pno_raw)
        catch pno_error
            give back {ok: no, value: 0, message: pno_label + " must be a number."}
        end
        if finite_number(pno_value) is no then
            give back {ok: no, value: 0, message: pno_label + " must be a finite number."}
        end
        if floor(pno_value) is not pno_value then
            give back {ok: no, value: 0, message: pno_label + " must be a whole number."}
        end
        give back {ok: yes, value: pno_value, message: ""}
    end

    to strip_password_line_ending(spl_text)
        // Password files commonly end with one line ending. Strip at most a
        // single trailing LF/CRLF/CR so leading/trailing spaces and additional
        // newlines stay part of the actual password.
        if not is_text(spl_text) then
            give back ""
        end
        if ends_with(spl_text, "\r\n") then
            give back text.slice(spl_text, 0, length(spl_text) - 2)
        end
        if ends_with(spl_text, "\n") or ends_with(spl_text, "\r") then
            give back text.slice(spl_text, 0, length(spl_text) - 1)
        end
        give back spl_text
    end

    to parse_init_options(pi_arguments)
        set pi_options to {}
        set pi_i to 0
        while pi_i < length(pi_arguments)
            set pi_token to pi_arguments[pi_i]
            if pi_token is "--iterations" and pi_i + 1 < length(pi_arguments) then
                set pi_number to parse_number_option(pi_arguments[pi_i + 1], "--iterations")
                if pi_number.ok is no then
                    give back {ok: no, options: {}, message: pi_number.message}
                end
                if finite_integer(pi_number.value) is no then
                    give back {ok: no, options: {}, message: "--iterations must be a finite whole number."}
                end
                if floor(pi_number.value) < MIN_CREATION_ITERATIONS or floor(pi_number.value) > MAX_ITERATIONS then
                    give back {ok: no, options: {}, message: "--iterations is outside the production creation range (" + to_text(MIN_CREATION_ITERATIONS) + "-" + to_text(MAX_ITERATIONS) + ")."}
                end
                set pi_options.iterations to floor(pi_number.value)
                set pi_i to pi_i + 2
            else if pi_token is "--salt" then
                if pi_i + 1 >= length(pi_arguments) then
                    give back {ok: no, options: {}, message: "--salt needs a hexadecimal value."}
                end
                if valid_salt_hex(pi_arguments[pi_i + 1]) is no then
                    give back {ok: no, options: {}, message: "--salt must be a hexadecimal string of " + to_text(MIN_SALT_HEX) + "-" + to_text(MAX_SALT_HEX) + " characters."}
                end
                set pi_options.salt to pi_arguments[pi_i + 1]
                set pi_i to pi_i + 2
            else if pi_token is "--master-key" or starts_with(pi_token, "--master-key=") then
                give back {ok: no, options: {}, message: "Raw master key flags (--master-key) are not supported because they expose the key in argv; use --master-key-file instead."}
            else if pi_token is "--master-key-file" then
                if pi_i + 1 >= length(pi_arguments) then
                    give back {ok: no, options: {}, message: "--master-key-file needs a path."}
                end
                set pi_key_path to pi_arguments[pi_i + 1]
                set pi_key_read to safe_local_read(pi_key_path, MAX_PASSWORD_FILE_BYTES)
                if pi_key_read.ok is no then
                    give back {ok: no, options: {}, message: "Refusing unsafe master key file " + to_text(pi_key_path) + ": " + pi_key_read.message}
                end
                if pi_key_read.found is no then
                    give back {ok: no, options: {}, message: "Master key file not found: " + to_text(pi_key_path)}
                end
                if pi_key_read.oversized is yes then
                    give back {ok: no, options: {}, message: "Master key file exceeds the maximum supported size (" + to_text(MAX_PASSWORD_FILE_BYTES) + " bytes): " + to_text(pi_key_path)}
                end
                set pi_master to strip_password_line_ending(pi_key_read.text)
                set pi_key_read.text to drop_secret_reference_text(pi_key_read.text)
                if is_hex_string(pi_master) is no then
                    give back {ok: no, options: {}, message: "--master-key-file must contain an even-length hexadecimal string."}
                end
                if valid_master_hex(pi_master) is no then
                    give back {ok: no, options: {}, message: "--master-key-file must contain a 64-character hexadecimal master key that is not all-zero or trivially weak."}
                end
                set pi_options.master_key to pi_master
                set pi_i to pi_i + 2
            else if pi_token is "--created" and pi_i + 1 < length(pi_arguments) then
                set pi_number to parse_number_option(pi_arguments[pi_i + 1], "--created")
                if pi_number.ok is no then
                    give back {ok: no, options: {}, message: pi_number.message}
                end
                set pi_options.created to pi_number.value
                set pi_i to pi_i + 2
            else
                give back {ok: no, options: {}, message: "Unknown init option: " + pi_token}
            end
        end
        give back {ok: yes, options: pi_options, message: ""}
    end

    to parse_backup_options(pb_arguments)
        set pb_options to {tags: [], excludes: [], host: DEFAULT_HOST, time: nothing, parent: nothing, dry_run: no}
        set pb_sources to []
        set pb_i to 0
        while pb_i < length(pb_arguments)
            set pb_token to pb_arguments[pb_i]
            if pb_token is "--tag" or pb_token is "-t" then
                if pb_i + 1 >= length(pb_arguments) then
                    give back {ok: no, sources: [], options: pb_options, message: pb_token + " needs a tag."}
                end
                set pb_options.tags to push(pb_options.tags, pb_arguments[pb_i + 1])
                set pb_i to pb_i + 2
            else if pb_token is "--host" then
                if pb_i + 1 >= length(pb_arguments) then
                    give back {ok: no, sources: [], options: pb_options, message: "--host needs a value."}
                end
                set pb_options.host to pb_arguments[pb_i + 1]
                set pb_i to pb_i + 2
            else if pb_token is "--time" then
                if pb_i + 1 >= length(pb_arguments) then
                    give back {ok: no, sources: [], options: pb_options, message: "--time needs a number."}
                end
                set pb_number to parse_number_option(pb_arguments[pb_i + 1], "--time")
                if pb_number.ok is no then
                    give back {ok: no, sources: [], options: pb_options, message: pb_number.message}
                end
                set pb_options.time to pb_number.value
                set pb_i to pb_i + 2
            else if pb_token is "--parent" then
                if pb_i + 1 >= length(pb_arguments) then
                    give back {ok: no, sources: [], options: pb_options, message: "--parent needs an id."}
                end
                set pb_options.parent to pb_arguments[pb_i + 1]
                set pb_i to pb_i + 2
            else if pb_token is "--exclude" then
                if pb_i + 1 >= length(pb_arguments) then
                    give back {ok: no, sources: [], options: pb_options, message: "--exclude needs a value."}
                end
                set pb_options.excludes to push(pb_options.excludes, pb_arguments[pb_i + 1])
                set pb_i to pb_i + 2
            else if pb_token is "--dry-run" then
                set pb_options.dry_run to yes
                set pb_i to pb_i + 1
            else if pb_token is "--pack-size" then
                if pb_i + 1 >= length(pb_arguments) then
                    give back {ok: no, sources: [], options: pb_options, message: "--pack-size needs a number."}
                end
                set pb_number to parse_number_option(pb_arguments[pb_i + 1], "--pack-size")
                if pb_number.ok is no then
                    give back {ok: no, sources: [], options: pb_options, message: pb_number.message}
                end
                if finite_integer(pb_number.value) is no or pb_number.value < 0 or pb_number.value > MAX_PACK_BYTES then
                    give back {ok: no, sources: [], options: pb_options, message: "--pack-size must be a finite non-negative integer no larger than " + to_text(MAX_PACK_BYTES) + "."}
                end
                set pb_options.pack_size to pb_number.value
                set pb_i to pb_i + 2
            else if pb_token is "--part-size" then
                if pb_i + 1 >= length(pb_arguments) then
                    give back {ok: no, sources: [], options: pb_options, message: "--part-size needs a number."}
                end
                set pb_number to parse_number_option(pb_arguments[pb_i + 1], "--part-size")
                if pb_number.ok is no then
                    give back {ok: no, sources: [], options: pb_options, message: pb_number.message}
                end
                if finite_integer(pb_number.value) is no or pb_number.value < 0 or pb_number.value > MAX_UPLOAD_PART_SIZE then
                    give back {ok: no, sources: [], options: pb_options, message: "--part-size must be a finite non-negative integer no larger than " + to_text(MAX_UPLOAD_PART_SIZE) + "."}
                end
                set pb_options.part_size to pb_number.value
                set pb_i to pb_i + 2
            else if pb_token is "--" then
                set pb_sources to chain(pb_sources, skip(pb_arguments, pb_i + 1))
                set pb_i to length(pb_arguments)
            else if starts_with(pb_token, "-") then
                give back {ok: no, sources: [], options: pb_options, message: "Unknown backup option: " + pb_token}
            else
                append("pb_sources", pb_token)
                set pb_i to pb_i + 1
            end
        end
        if length(pb_sources) is 0 then
            give back {ok: no, sources: [], options: pb_options, message: "backup needs at least one path."}
        end
        give back {ok: yes, sources: pb_sources, options: pb_options, message: ""}
    end

    to parse_no_argument_options(pna_arguments, pna_command)
        if length(pna_arguments) is 0 then
            give back {ok: yes, message: ""}
        end
        if length(pna_arguments) is 1 and pna_arguments[0] is "--" then
            give back {ok: yes, message: ""}
        end
        set pna_token to pna_arguments[0]
        if starts_with(pna_token, "-") then
            give back {ok: no, message: "Unknown " + pna_command + " option: " + pna_token}
        end
        give back {ok: no, message: pna_command + " takes no arguments."}
    end

    to parse_prune_options(ppo_arguments)
        // prune deletes data, so its option surface is an explicit empty
        // allowlist. Unknown flags (including --help/--dry-run/--keep-last)
        // must fail before any lock is taken or objects are removed.
        if length(ppo_arguments) is 0 then
            give back {ok: yes, message: ""}
        end
        if length(ppo_arguments) is 1 and ppo_arguments[0] is "--" then
            give back {ok: yes, message: ""}
        end
        set ppo_token to ppo_arguments[0]
        if starts_with(ppo_token, "-") then
            give back {ok: no, message: "Unknown prune option: " + ppo_token}
        end
        give back {ok: no, message: "prune takes no arguments: " + ppo_token}
    end

    to parse_positional_arguments(ppa_arguments, ppa_label)
        set ppa_values to []
        set ppa_i to 0
        set ppa_end_options to no
        while ppa_i < length(ppa_arguments)
            set ppa_token to ppa_arguments[ppa_i]
            if ppa_end_options is no and ppa_token is "--" then
                set ppa_end_options to yes
                set ppa_i to ppa_i + 1
            else if ppa_end_options is no and starts_with(ppa_token, "-") then
                give back {ok: no, values: [], message: "Unknown " + ppa_label + " option: " + ppa_token}
            else
                append("ppa_values", ppa_token)
                set ppa_i to ppa_i + 1
            end
        end
        give back {ok: yes, values: ppa_values, message: ""}
    end

    to parse_restore_options(pr_arguments)
        if length(pr_arguments) < 1 then
            give back {ok: no, id: "", target: "", options: {}, message: "restore needs a snapshot id."}
        end
        set pr_options to {flat: no}
        set pr_target to ""
        set pr_target_seen to no
        set pr_flat_seen to no
        set pr_id to pr_arguments[0]
        set pr_i to 1
        if pr_id is "--" then
            if length(pr_arguments) < 2 then
                give back {ok: no, id: "", target: "", options: pr_options, message: "restore needs a snapshot id."}
            end
            set pr_id to pr_arguments[1]
            set pr_i to 2
        else if starts_with(pr_id, "-") then
            give back {ok: no, id: "", target: "", options: pr_options, message: "Unknown restore option: " + pr_id}
        end
        while pr_i < length(pr_arguments)
            set pr_token to pr_arguments[pr_i]
            if pr_token is "--target" or pr_token is "-d" then
                if pr_i + 1 >= length(pr_arguments) then
                    give back {ok: no, id: pr_id, target: "", options: pr_options, message: "--target needs a directory."}
                end
                if pr_target_seen is yes then
                    give back {ok: no, id: pr_id, target: pr_target, options: pr_options, message: "Duplicate --target option."}
                end
                set pr_target to pr_arguments[pr_i + 1]
                set pr_target_seen to yes
                set pr_i to pr_i + 2
            else if pr_token is "--flat" then
                if pr_flat_seen is yes then
                    give back {ok: no, id: pr_id, target: pr_target, options: pr_options, message: "Duplicate --flat option."}
                end
                set pr_options.flat to yes
                set pr_flat_seen to yes
                set pr_i to pr_i + 1
            else if pr_token is "--" then
                if pr_i + 1 < length(pr_arguments) then
                    give back {ok: no, id: pr_id, target: pr_target, options: pr_options, message: "Unexpected restore argument: " + pr_arguments[pr_i + 1]}
                end
                set pr_i to pr_i + 1
            else
                give back {ok: no, id: pr_id, target: pr_target, options: pr_options, message: "Unknown restore option: " + pr_token}
            end
        end
        if pr_target is "" then
            give back {ok: no, id: pr_id, target: "", options: pr_options, message: "restore needs --target DIR."}
        end
        give back {ok: yes, id: pr_id, target: pr_target, options: pr_options, message: ""}
    end

    to format_snapshot_line(fs_line)
        set fsl_tags to ""
        if is_list(fs_line.tags) and length(fs_line.tags) > 0 then
            set fsl_tags to " [" + join(fs_line.tags, ",") + "]"
        end
        give back slice_hex(fs_line.id, 0, 12) + "  " + to_text(fs_line.time) + "  " + fs_line.host + fsl_tags + "  files: " + to_text(fs_line.summary.files) + " bytes: " + to_text(fs_line.summary.bytes)
    end

    to command_finish_store(cfs_store, cfs_result)
        store_close(cfs_store)
        give back cfs_result
    end

    to run_command(rc_arguments)
        set rc_repo_uri to ""
        set rc_repo_seen to no
        set rc_password to ""
        set rc_password_file to ""
        set rc_password_file_seen to no
        set rc_unsafe_crypto to no
        set rc_unsafe_crypto_seen to no
        set rc_rest to []
        // Global options are recognized only in the pre-command segment.
        // Once the command token is seen, every remaining token is passed to
        // that command parser verbatim (so paths named --repo, --password-file,
        // etc. are not stripped or reinterpreted). A bare "--" ends global
        // option parsing and is consumed rather than becoming the command.
        set rc_i to 0
        set rc_command_seen to no
        while rc_i < length(rc_arguments) and rc_command_seen is no
            set rc_token to rc_arguments[rc_i]
            if rc_token is "--" then
                set rc_i to rc_i + 1
                set rc_command_seen to yes
            else if rc_token is "--repo" or rc_token is "-r" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back command_error(rc_token + " needs a repository URI.")
                end
                if rc_repo_seen is yes then
                    give back command_error("Duplicate repository option: " + rc_token)
                end
                set rc_repo_uri to rc_arguments[rc_i + 1]
                set rc_repo_seen to yes
                set rc_i to rc_i + 2
            else if rc_token is "--password-file" then
                if rc_i + 1 >= length(rc_arguments) then
                    give back command_error("--password-file needs a path.")
                end
                if rc_password_file_seen is yes then
                    give back command_error("Duplicate --password-file option.")
                end
                set rc_password_file to rc_arguments[rc_i + 1]
                set rc_password_file_seen to yes
                set rc_i to rc_i + 2
            else if rc_token is "--unsafe-unaudited-crypto" then
                if rc_unsafe_crypto_seen is yes then
                    give back command_error("Duplicate --unsafe-unaudited-crypto option.")
                end
                set rc_unsafe_crypto to yes
                set rc_unsafe_crypto_seen to yes
                set rc_i to rc_i + 1
            else if rc_token is "--password" or rc_token is "-p" or starts_with(rc_token, "--password=") then
                give back command_error("Raw password flags (--password/-p) are not supported because they expose the password in argv; use --password-file instead.")
            else if starts_with(rc_token, "-") and rc_token is not "--help" and rc_token is not "-h" then
                give back command_error("Unknown global option: " + rc_token)
            else
                set rc_command_seen to yes
            end
        end
        if rc_i < length(rc_arguments) then
            set rc_rest to skip(rc_arguments, rc_i)
        end
        if rc_password_file_seen is yes then
            set rc_pw_read to safe_local_read(rc_password_file, MAX_PASSWORD_FILE_BYTES)
            if rc_pw_read.ok is no then
                give back command_error("Refusing unsafe password file " + rc_password_file + ": " + rc_pw_read.message)
            end
            if rc_pw_read.found is no then
                give back command_error("Password file not found: " + rc_password_file)
            end
            if rc_pw_read.oversized is yes then
                give back command_error("Password file exceeds the maximum supported size (" + to_text(MAX_PASSWORD_FILE_BYTES) + " bytes): " + rc_password_file)
            end
            set rc_password to strip_password_line_ending(rc_pw_read.text)
            set rc_pw_read.text to ""
        end
        if length(rc_rest) is 0 then
            give back command_error("No command. Try 'help'.")
        end
        set rc_command to lowercase(rc_rest[0])
        set rc_args to skip(rc_rest, 1)
        if rc_command is "help" or rc_command is "--help" or rc_command is "-h" then
            give back command_success(usage())
        end
        if rc_password is "" then
            give back command_error("Missing --password-file; raw --password is not supported.")
        end
        if rc_repo_uri is "" then
            give back command_error("Missing --repo URI.")
        end
        set rc_opened_store to store_open(rc_repo_uri)
        if rc_opened_store.ok is no then
            give back command_error(rc_opened_store.message)
        end
        set rc_store to rc_opened_store.store
        if rc_command is "init" then
            set rc_init_parsed to parse_init_options(rc_args)
            if rc_init_parsed.ok is no then
                give back command_finish_store(rc_store, command_error(rc_init_parsed.message))
            end
            set rc_init_options to rc_init_parsed.options
            if rc_unsafe_crypto is yes then
                set rc_init_options.unsafe_unaudited_crypto to yes
            end
            set rc_initialized to init_repo(rc_store, rc_password, rc_init_options)
            set rc_password to drop_secret_reference_text(rc_password)
            if rc_initialized.remote_ok is no or rc_initialized.degraded is yes then
                give back command_finish_store(rc_store, degraded_command_error("Repository was initialized only in the local mirror", rc_initialized))
            end
            if result_locally_failed(rc_initialized) then
                give back command_finish_store(rc_store, command_error(rc_initialized.message))
            end
            give back command_finish_store(rc_store, command_success("Created restic repository " + rc_initialized.repo.config.repo_id + " at " + rc_repo_uri + "."))
        end
        set rc_opened_repo to open_repo_with_options(rc_store, rc_password, {unsafe_unaudited_crypto: rc_unsafe_crypto})
        set rc_password to drop_secret_reference_text(rc_password)
        if rc_opened_repo.ok is no then
            give back command_finish_store(rc_store, command_error(rc_opened_repo.message))
        end
        set rc_repo to rc_opened_repo.repo
        if rc_command is "backup" then
            set rc_parsed to parse_backup_options(rc_args)
            if rc_parsed.ok is no then
                give back command_finish_store(rc_store, command_error(rc_parsed.message))
            end
            set rc_result to nothing
            if rc_parsed.options.dry_run is yes then
                set rc_result to backup(rc_repo, rc_parsed.sources, rc_parsed.options)
            else
                set rc_lock to lock_acquire(rc_store, {owner: current_owner()})
                if result_locally_failed(rc_lock) then
                    give back command_finish_store(rc_store, command_error(rc_lock.message))
                end
                set rc_unlock to nothing
                try
                    set rc_result to backup(rc_repo, rc_parsed.sources, rc_parsed.options)
                finally
                    set rc_unlock to lock_release(rc_store, rc_lock.token)
                end
                if result_locally_failed(rc_unlock) then
                    set rc_unlock_msg to "Repository lock release failed: " + rc_unlock.message
                    if result_locally_failed(rc_result) then
                        set rc_unlock_msg to rc_result.message + " " + rc_unlock_msg
                    end
                    give back command_finish_store(rc_store, command_error(rc_unlock_msg))
                end
            end
            if rc_result.remote_ok is no or rc_result.degraded is yes then
                give back command_finish_store(rc_store, degraded_command_error("Snapshot was saved only in the local mirror", rc_result))
            end
            if result_locally_failed(rc_result) then
                give back command_finish_store(rc_store, command_error(rc_result.message))
            end
            set rc_summary to rc_result.summary
            give back command_finish_store(rc_store, command_success("snapshot " + rc_result.snapshot.id + " saved: " + to_text(rc_summary.files) + " files, " + to_text(rc_summary.bytes) + " bytes, " + to_text(rc_summary.new_chunks) + " new chunks, " + to_text(rc_summary.packs) + " new pack(s)."))
        end
        if rc_command is "snapshots" or rc_command is "snapshot" then
            set rc_no_args to parse_no_argument_options(rc_args, rc_command)
            if rc_no_args.ok is no then
                give back command_finish_store(rc_store, command_error(rc_no_args.message))
            end
            set rc_listed to list_snapshots(rc_repo)
            if rc_listed.ok is no then
                give back command_finish_store(rc_store, command_error(rc_listed.message))
            end
            if length(rc_listed.snapshots) is 0 then
                give back command_finish_store(rc_store, command_success("No snapshots."))
            end
            set rc_lines to []
            for each rc_snapshot in rc_listed.snapshots
                append("rc_lines", format_snapshot_line(rc_snapshot))
            end
            give back command_finish_store(rc_store, command_success(join(rc_lines, "\n")))
        end
        if rc_command is "ls" then
            set rc_ls_parsed to parse_positional_arguments(rc_args, "ls")
            if rc_ls_parsed.ok is no then
                give back command_finish_store(rc_store, command_error(rc_ls_parsed.message))
            end
            set rc_ls_args to rc_ls_parsed.values
            if length(rc_ls_args) < 1 then
                give back command_finish_store(rc_store, command_error("ls needs a snapshot id."))
            end
            if length(rc_ls_args) > 1 then
                give back command_finish_store(rc_store, command_error("ls takes exactly one snapshot id."))
            end
            set rc_loaded to load_snapshot(rc_repo, rc_ls_args[0])
            if rc_loaded.ok is no then
                give back command_finish_store(rc_store, command_error(rc_loaded.message))
            end
            set rc_lines to []
            for each rc_file in rc_loaded.snapshot.files
                append("rc_lines", to_text(rc_file.size) + "\t" + rc_file.path)
            end
            if length(rc_lines) is 0 then
                give back command_finish_store(rc_store, command_success("No files."))
            end
            give back command_finish_store(rc_store, command_success(join(rc_lines, "\n")))
        end
        if rc_command is "restore" then
            set rc_parsed to parse_restore_options(rc_args)
            if rc_parsed.ok is no then
                give back command_finish_store(rc_store, command_error(rc_parsed.message))
            end
            set rc_restored to restore_snapshot(rc_repo, rc_parsed.id, rc_parsed.target, rc_parsed.options)
            if rc_restored.ok is no then
                give back command_finish_store(rc_store, command_error(rc_restored.message))
            end
            give back command_finish_store(rc_store, command_success("Restored " + to_text(length(rc_restored.restored)) + " file(s) into " + rc_parsed.target + "."))
        end
        if rc_command is "check" then
            set rc_no_args to parse_no_argument_options(rc_args, "check")
            if rc_no_args.ok is no then
                give back command_finish_store(rc_store, command_error(rc_no_args.message))
            end
            set rc_checked to check_repo(rc_repo)
            if rc_checked.ok is no then
                give back command_finish_store(rc_store, command_error("Check found " + to_text(length(rc_checked.errors)) + " error(s): " + join(rc_checked.errors, " ")))
            end
            give back command_finish_store(rc_store, command_success("No errors: " + to_text(rc_checked.chunks) + " chunk(s), " + to_text(rc_checked.snapshots) + " snapshot(s) verified."))
        end
        if rc_command is "forget" then
            if length(rc_args) < 1 then
                give back command_finish_store(rc_store, command_error("forget needs a snapshot id."))
            end
            if starts_with(rc_args[0], "-") then
                give back command_finish_store(rc_store, command_error("Unknown forget option: " + rc_args[0]))
            end
            set rc_forget_options to {keep_file: no}
            set rc_prune to no
            set rc_i to 1
            while rc_i < length(rc_args)
                if rc_args[rc_i] is "--prune" then
                    set rc_prune to yes
                    set rc_i to rc_i + 1
                else if rc_args[rc_i] is "--keep-file" then
                    set rc_forget_options.keep_file to yes
                    set rc_i to rc_i + 1
                else if rc_args[rc_i] is "--" then
                    if rc_i + 1 < length(rc_args) then
                        give back command_finish_store(rc_store, command_error("Unexpected forget argument: " + rc_args[rc_i + 1]))
                    end
                    set rc_i to rc_i + 1
                else
                    give back command_finish_store(rc_store, command_error("Unknown forget option: " + rc_args[rc_i]))
                end
            end
            if rc_prune is yes and rc_forget_options.keep_file is yes then
                give back command_finish_store(rc_store, command_error("forget --prune cannot be combined with --keep-file; prune would delete the preserved snapshot object."))
            end
            set rc_lock to lock_acquire(rc_store, {owner: current_owner()})
            if result_locally_failed(rc_lock) then
                give back command_finish_store(rc_store, command_error(rc_lock.message))
            end
            set rc_forgotten to nothing
            set rc_pruned to nothing
            set rc_unlock to nothing
            try
                set rc_forgotten to forget_snapshot(rc_repo, rc_args[0], rc_forget_options)
                if result_locally_failed(rc_forgotten) is no and rc_prune is yes then
                    set rc_pruned to prune_repo(rc_forgotten.repo)
                end
            finally
                set rc_unlock to lock_release(rc_store, rc_lock.token)
            end
            if result_locally_failed(rc_forgotten) then
                if result_locally_failed(rc_unlock) then
                    give back command_finish_store(rc_store, command_error(rc_forgotten.message + " Repository lock release failed: " + rc_unlock.message))
                end
                give back command_finish_store(rc_store, command_error(rc_forgotten.message))
            end
            if rc_prune is yes then
                if result_locally_failed(rc_unlock) then
                    set rc_unlock_msg to "Repository lock release failed: " + rc_unlock.message
                    if result_locally_failed(rc_pruned) then
                        set rc_unlock_msg to rc_pruned.message + " " + rc_unlock_msg
                    end
                    give back command_finish_store(rc_store, command_error(rc_unlock_msg))
                end
                if rc_forgotten.remote_ok is no or rc_forgotten.degraded is yes or rc_pruned.remote_ok is no or rc_pruned.degraded is yes then
                    give back command_finish_store(rc_store, degraded_command_error("Forget and prune completed only in the local mirror", rc_pruned))
                end
                if result_locally_failed(rc_pruned) then
                    give back command_finish_store(rc_store, command_error(rc_pruned.message))
                end
                give back command_finish_store(rc_store, command_success("Forgot " + rc_args[0] + " and removed " + to_text(rc_pruned.removed) + " chunk(s) and " + to_text(rc_pruned.removed_packs) + " pack(s)."))
            end
            if result_locally_failed(rc_unlock) then
                give back command_finish_store(rc_store, command_error("Repository lock release failed: " + rc_unlock.message))
            end
            if rc_forgotten.remote_ok is no or rc_forgotten.degraded is yes or rc_unlock.remote_ok is no or rc_unlock.degraded is yes then
                give back command_finish_store(rc_store, degraded_command_error("Forget completed only in the local mirror", rc_forgotten))
            end
            give back command_finish_store(rc_store, command_success("Forgot " + rc_args[0] + "."))
        end
        if rc_command is "prune" then
            set rc_prune_parsed to parse_prune_options(rc_args)
            if rc_prune_parsed.ok is no then
                give back command_finish_store(rc_store, command_error(rc_prune_parsed.message))
            end
            set rc_lock to lock_acquire(rc_store, {owner: current_owner()})
            if result_locally_failed(rc_lock) then
                give back command_finish_store(rc_store, command_error(rc_lock.message))
            end
            set rc_pruned to nothing
            set rc_unlock to nothing
            try
                set rc_pruned to prune_repo(rc_repo)
            finally
                set rc_unlock to lock_release(rc_store, rc_lock.token)
            end
            if result_locally_failed(rc_unlock) then
                set rc_unlock_msg to "Repository lock release failed: " + rc_unlock.message
                if result_locally_failed(rc_pruned) then
                    set rc_unlock_msg to rc_pruned.message + " " + rc_unlock_msg
                end
                give back command_finish_store(rc_store, command_error(rc_unlock_msg))
            end
            if rc_pruned.remote_ok is no or rc_pruned.degraded is yes then
                give back command_finish_store(rc_store, degraded_command_error("Prune completed only in the local mirror", rc_pruned))
            end
            if result_locally_failed(rc_pruned) then
                give back command_finish_store(rc_store, command_error(rc_pruned.message))
            end
            give back command_finish_store(rc_store, command_success("Removed " + to_text(rc_pruned.removed) + " unreferenced chunk(s) and " + to_text(rc_pruned.removed_packs) + " pack(s), kept " + to_text(rc_pruned.kept) + " chunk(s)."))
        end
        if rc_command is "stats" then
            set rc_no_args to parse_no_argument_options(rc_args, "stats")
            if rc_no_args.ok is no then
                give back command_finish_store(rc_store, command_error(rc_no_args.message))
            end
            set rc_stats to stats_repo(rc_repo)
            if rc_stats.ok is no then
                give back command_finish_store(rc_store, command_error(join(rc_stats.errors, " ")))
            end
            set rc_lines to ["repository: " + rc_stats.repo_id, "snapshots: " + to_text(rc_stats.snapshots), "files: " + to_text(rc_stats.files), "bytes: " + to_text(rc_stats.bytes), "chunks: " + to_text(rc_stats.chunks), "chunk bytes: " + to_text(rc_stats.chunk_bytes)]
            give back command_finish_store(rc_store, command_success(join(rc_lines, "\n")))
        end
        if rc_command is "find" then
            set rc_find_parsed to parse_positional_arguments(rc_args, "find")
            if rc_find_parsed.ok is no then
                give back command_finish_store(rc_store, command_error(rc_find_parsed.message))
            end
            set rc_find_args to rc_find_parsed.values
            if length(rc_find_args) < 1 then
                give back command_finish_store(rc_store, command_error("find needs a pattern."))
            end
            if length(rc_find_args) > 1 then
                give back command_finish_store(rc_store, command_error("find takes exactly one pattern."))
            end
            set rc_found to find_files(rc_repo, rc_find_args[0])
            if rc_found.ok is no then
                give back command_finish_store(rc_store, command_error(join(rc_found.errors, " ")))
            end
            if length(rc_found.files) is 0 then
                give back command_finish_store(rc_store, command_success("No matching files."))
            end
            set rc_lines to []
            for each rc_file in rc_found.files
                append("rc_lines", slice_hex(rc_file.snapshot, 0, 12) + "  " + rc_file.path)
            end
            give back command_finish_store(rc_store, command_success(join(rc_lines, "\n")))
        end
        if rc_command is "diff" then
            set rc_diff_parsed to parse_positional_arguments(rc_args, "diff")
            if rc_diff_parsed.ok is no then
                give back command_finish_store(rc_store, command_error(rc_diff_parsed.message))
            end
            set rc_diff_args to rc_diff_parsed.values
            if length(rc_diff_args) < 2 then
                give back command_finish_store(rc_store, command_error("diff needs two snapshot ids."))
            end
            if length(rc_diff_args) > 2 then
                give back command_finish_store(rc_store, command_error("diff takes exactly two snapshot ids."))
            end
            set rc_diff to diff_snapshots(rc_repo, rc_diff_args[0], rc_diff_args[1])
            if rc_diff.ok is no then
                give back command_finish_store(rc_store, command_error(rc_diff.message))
            end
            set rc_lines to []
            for each rc_path in rc_diff.added
                append("rc_lines", "+ " + rc_path)
            end
            for each rc_path in rc_diff.removed
                append("rc_lines", "- " + rc_path)
            end
            for each rc_path in rc_diff.changed
                append("rc_lines", "M " + rc_path)
            end
            if length(rc_lines) is 0 then
                give back command_finish_store(rc_store, command_success("No changes."))
            end
            give back command_finish_store(rc_store, command_success(join(rc_lines, "\n")))
        end
        if rc_command is "cat" then
            set rc_cat_parsed to parse_positional_arguments(rc_args, "cat")
            if rc_cat_parsed.ok is no then
                give back command_finish_store(rc_store, command_error(rc_cat_parsed.message))
            end
            set rc_cat_args to rc_cat_parsed.values
            if length(rc_cat_args) < 2 then
                give back command_finish_store(rc_store, command_error("cat needs 'chunk ID' or 'snapshot ID'."))
            end
            if length(rc_cat_args) > 2 then
                give back command_finish_store(rc_store, command_error("cat takes exactly 'chunk ID' or 'snapshot ID'."))
            end
            if rc_cat_args[0] is "chunk" then
                set rc_cat to cat_chunk(rc_repo, rc_cat_args[1])
            else if rc_cat_args[0] is "snapshot" then
                set rc_cat to cat_snapshot(rc_repo, rc_cat_args[1])
            else
                give back command_finish_store(rc_store, command_error("cat needs 'chunk' or 'snapshot'."))
            end
            if rc_cat.ok is no then
                give back command_finish_store(rc_store, command_error(rc_cat.message))
            end
            give back command_finish_store(rc_store, command_success(rc_cat.value))
        end
        give back command_finish_store(rc_store, command_error("Unknown command '" + rc_command + "'. Try 'help'."))
    end

    to main_result(mn_arguments)
        set mn_result to run_command(mn_arguments)
        if mn_result.ok is yes then
            if mn_result.output is not "" then
                say mn_result.output
            end
        else
            console.error("Error: " + mn_result.message)
        end
        give back mn_result
    end

    to main(mn_arguments)
        set mn_result to main_result(mn_arguments)
    end

    export auth_tag, drop_secret_reference_bytes, drop_secret_reference_text, auth_tag_bound, constant_time_status, crypto_boundary_status, crypto_format_supported, open_repo_with_options, crypto_unsafe_opt_in_enabled, crypto_production_use_allowed, crypto_require_audited_primitive, default_iterations, min_creation_iterations, min_production_iterations, max_iterations, backup, backup_impl, build_pack, byte_slice, canonical_marks_sorted, canonical_restore_path_key, canonical_sealed_token_bytes, canonical_unicode_fold, cat_chunk, cat_snapshot, check_config, check_lock_errors, check_orphans, check_repo, chunk_bytes, chunk_key, chunk_nonce, chunk_object_valid, chunk_sealed_token_chars, chunk_table_value, chunk_text, chunker_pack_invariant_ok, collect_source_files, command_error, command_success, commit_index, commit_index_exact, commit_index_retire, commit_snapshots, commit_snapshots_exact, committed_read_matches, concat_byte_parts, config_mac, config_payload, constant_time_equal_bytes, counter_bytes, crypto_format_version, current_host, current_host_from_proc, current_host_useable, current_owner, current_pid, current_pid_from_proc, current_process_start_time, default_chunker, degraded_command_error, derive_chunk_id, derive_key, derive_key_rounds, derive_seal_nonce, diff_snapshots, empty_index, empty_snapshots, equal_bytes, equal_bytes_fixed, fallback_host_identity, fallback_process_pid, file_digest, files_path_map, find_file, find_files, finite_integer, finite_number, forget_impl, forget_snapshot, format_snapshot_line, fresh_nonce, has_duplicates, hmac_bytes, hmac_bytes_with_pads, hmac_bytes_with_pads_unchecked, hmac_hex, hmac_pads, host_is_safe_remote, host_resolved_addresses_safe, ipv6_public_remote, parsed_ipv4_public, remote_egress_policy, remote_store_egress_allowed, remote_store_pin_resolution, resolved_address_is_public, index_add, index_add_pack, index_chunk_map, index_digest, index_find, index_find_pack, index_generation, index_mac, index_normalized, index_pack_map, index_packs, index_payload, index_remove, index_with_mac, index_write_problem, init_repo, init_rollback_keys, is_directory, is_hex_string, is_hex_text, is_pack_key, is_pinned_fd_path_text, is_repo_base_owned_key, is_repo_owned_key, is_repo_pending_key, is_safe_component, is_symlink_path, is_valid_id, kernel_random_uuid, key_id_for, list_add_unique, list_contains, list_directory_names_sorted_capped, list_snapshots, live_fd_names, load_index, load_pack, load_snapshot, load_snapshots, local_parent_identity, local_parent_identity_matches, local_parent_real, local_path_check, local_root_identity_ok, local_root_listing_check, lock_acquire, lock_acquire_with_token, lock_enter, lock_force_release, lock_guard, lock_inspect, lock_is_mine, lock_is_stale, lock_is_stale_with_proc, lock_leave, lock_load, lock_release, main, main_result, merge_degraded, merge_records_by_id, merge_records_by_id_prefer_right, metadata_for, new_repo_base_token, normalize_chunker, number_value, open, open_object, open_object_bytes, open_remote_store, open_repo, option_bool, option_get, option_record_validate, pack_has_reference, pack_id_from_key, pack_key, pack_writer_add, pack_writer_finish, pack_writer_flush, pack_writer_new, parse_backup_options, parse_init_options, parse_no_argument_options, parse_number_option, parse_pack, parse_positional_arguments, parse_prune_options, parse_restore_options, path_excluded, path_excluded_bounded, path_exclusion_boundary, path_exclusion_boundary_hex, path_is_under, path_join_text, path_pattern_anchored_match, path_pattern_anchored_match_bounded, path_real_text, path_same_file_text, pin_directory_fd, pinned_new_fd_path, pinned_parent_matches, platform_unsafe_path_segment, positive_mod, proc_identity_from_root, proc_liveness_state_in, proc_liveness_trusted, proc_start_text_valid, proc_start_time_from_root, proc_start_time_from_text, proc_stat_pid_from_text, process_alive, process_alive_in, process_alive_with_start_in, projected_pack_bytes, prune_impl, prune_repo, prune_repo_with, random_hex, random_hex_from_draws, read_handle_text_capped, read_path_text_exact_capped, referenced_chunks, register_repo_base, remote_delete_raw, remote_get_capped_raw, remote_get_raw, remote_put_raw, remote_url, remove_repo, repo_key_matches, restore_cleanup_temp, restore_decode_file, restore_delete_committed, restore_path_has_symlink, restore_rollback_pinned_output, restore_snapshot, restore_write_staged, result_locally_failed, result_locally_ok, restore_limits, rollback_committed_pinned_output, run_command, secret_lifecycle_status, zeroize_secret_bytes, zeroize_secret_text, safe_id_text, safe_local_read, safe_local_write_staged_in, safe_lstat, safe_lstat_detail, save_index, save_snapshots, seal, seal_bytes_with_nonce, seal_object_bytes_with_nonce, seal_with_nonce, sealed_payload_length, secure_text_equal, secure_text_equal_fixed, slice_hex, snapshot_digest, snapshot_key, snapshot_nonce, snapshot_unsigned, snapshots_digest, snapshots_mac, snapshots_normalized, snapshots_with_mac, snapshots_write_problem, sorted_contains, sorted_lists_equal, sorted_unique_list, source_read_entry, stats_repo, store_clear, store_close, store_delete, store_delete_local, store_get, store_get_capped, store_get_local, store_has, store_key_path, store_list, store_local_backend, store_open, store_put, store_put_atomic, store_put_atomic_local, store_put_exclusive, store_put_exclusive_local, store_put_local, store_root_pin_state, strict_bool, strip_password_line_ending, subkey_text, temp_zero_nonce_check, text_byte_length_capped, text_char_codepoint, text_char_from_codepoint, text_has_control_char, text_has_non_ascii, text_line_endings_uniform, unicode_ccc, unsafe_restore_path, upload_abort, upload_begin, upload_cleanup, upload_finish, upload_load, upload_meta_key, upload_pack_resumable, upload_part_count, upload_part_key, upload_part_key_belongs, upload_part_prefix, upload_part_ranges, upload_part_text, upload_parts_meta, upload_range_text, upload_status, upload_utf8_width, upload_write_part, url_segments_safe, usage, valid_byte_list, valid_byte_or_text, valid_byte_value, valid_chunk_record, valid_lock_record, valid_master_hex, valid_nonce_hex, valid_nonnegative_integer, valid_pack_record, valid_random_hex_count, valid_remote_base, valid_s3_bucket, valid_salt_hex, valid_sealed_token, valid_snapshot_metadata, valid_snapshot_path_text, valid_snapshot_text_field, valid_upload_record, validate_excludes, validate_pack_text_for_key, verify_pack, write_pack, xor_byte, xor_bytes_result, xor_keystream, exact_path_scan_bounded, exact_path_scan_bounded_budget, exact_temp_cleanup, byte_table_allowed_budgeted, canonical_sealed_token_bytes_budget, is_hex_string_budget, is_hex_text_budget, is_pack_key_budget, is_safe_component_budget, is_valid_id_budget, sealed_payload_length_budget, source_collect_digest, source_collection_limits, source_content_digest, store_root_path_identity_matches, text_has_compatibility_char, unicode_has_compat_decomposition, valid_chunk_record_budget, valid_master_hex_budget, valid_nonce_hex_budget, valid_pack_record_budget, valid_salt_hex_budget, valid_sealed_token_budget, validation_budget_charge, validation_budget_get, validation_budget_new, validation_charge
end
