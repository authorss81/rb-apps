// app-git: a content-addressable object store with blob, tree and commit
// objects, refs, history and checkout.
//
// The store keeps one immutable object per SHA-256 content id in a single
// append-only object database.  A repository root may be an existing directory
// (metadata files are written inside it as .app-git-*) or a path prefix when
// the directory does not exist yet.  Redblue does not expose a directory
// creation call, so init and checkout require their target directories to
// already exist.
module AppGit

    constant DEFAULT_HEAD to "refs/heads/main"
    constant DEFAULT_AUTHOR to "Redblue <redblue@example.invalid>"

    constant OBJECT_BLOB to "blob"
    constant OBJECT_TREE to "tree"
    constant OBJECT_COMMIT to "commit"

    constant MODE_FILE to "100644"
    constant MODE_EXEC to "100755"
    constant MODE_LINK to "120000"
    constant MODE_TREE to "40000"
    constant MODE_TREE_ALT to "040000"
    constant MODE_SUBMODULE to "160000"

    constant APP_VERSION to "0.3.0"
    constant MAX_TREE_DEPTH to 256
    constant MAX_TREE_ENTRIES to 100000
    constant MAX_TREE_NAME_BYTES to 4096
    constant MAX_TARGET_PATH_BYTES to 65536
    constant MAX_OBJECT_ID_BYTES to 4096
    constant MAX_SCAN_DEPTH to 32
    constant MAX_SCAN_FILES to 100000
    constant FALLBACK_LOCK_PID to 2147483647
    constant LOCK_STALE_AGE to 300
    constant MAX_OBJECT_DB_BYTES to 67108864
    constant MAX_OBJECT_RECORD_BYTES to 16777216
    constant MAX_COMMIT_MESSAGE_BYTES to 1048576
    constant MAX_OBJECT_RECORDS to 100000
    constant MAX_HISTORY_COMMITS to 10000
    constant MAX_REV_LIST_COMMITS to 10000
    constant MAX_REF_RECORDS to 10000
    constant MAX_INDEX_BYTES to 67108864
    constant MAX_REF_BYTES to 16777216
    constant MAX_REF_NAME_BYTES to 1024
    constant MAX_LOCK_BYTES to 65536
    constant MAX_BUNDLE_BYTES to 67108864
    // time_format can represent dates through 9999-12-31T23:59:59Z.
    constant MAX_TIMESTAMP to 253402300799
    constant BUNDLE_FORMAT to "app-git-bundle"
    constant BUNDLE_VERSION to 1
    // Complete Unicode Format (Cf) and bidi/line-separator rejection table
    // (Unicode 15.1), plus the legacy invisible/filler characters that have no
    // place in persisted names, refs, HEAD targets or commit messages.
    constant INVISIBLE_CONTROL_RANGES to [
            [127, 159],
            [173, 173],
            [847, 847],
            [1536, 1541],
            [1564, 1564],
            [1757, 1757],
            [1807, 1807],
            [2192, 2193],
            [2274, 2274],
            [4447, 4448],
            [6068, 6069],
            [6155, 6159],
            [8203, 8207],
            [8232, 8238],
            [8288, 8303],
            [12644, 12644],
            [65279, 65279],
            [65440, 65440],
            [65529, 65531],
            [69821, 69821],
            [69837, 69837],
            [78896, 78911],
            [113824, 113827],
            [119155, 119162],
            [917505, 917505],
            [917536, 917631]
        ]
    constant COMBINING_MARK_RANGES to [
            [768, 879],
            [1155, 1161],
            [1425, 1469],
            [1471, 1471],
            [1473, 1474],
            [1476, 1477],
            [1479, 1479],
            [1552, 1562],
            [1611, 1631],
            [1648, 1648],
            [1750, 1773],
            [1809, 1809],
            [1840, 1866],
            [1958, 1968],
            [2027, 2037],
            [2070, 2093],
            [2137, 2139],
            [2200, 2220],
            [2250, 2307],
            [2364, 2381],
            [2385, 2391],
            [2402, 2403],
            [2433, 2435],
            [2492, 2500],
            [2503, 2504],
            [2507, 2509],
            [2519, 2519],
            [2530, 2531],
            [2558, 2558],
            [2561, 2563],
            [2620, 2620],
            [2622, 2626],
            [2631, 2632],
            [2635, 2637],
            [2641, 2641],
            [2672, 2673],
            [2677, 2677],
            [2689, 2691],
            [2748, 2757],
            [2759, 2761],
            [2763, 2765],
            [2786, 2787],
            [2810, 2815],
            [2817, 2819],
            [2876, 2884],
            [2887, 2888],
            [2891, 2893],
            [2902, 2903],
            [2914, 2915],
            [2946, 2946],
            [3006, 3010],
            [3014, 3016],
            [3018, 3021],
            [3031, 3031],
            [3072, 3076],
            [3134, 3140],
            [3142, 3144],
            [3146, 3149],
            [3157, 3158],
            [3170, 3171],
            [3201, 3203],
            [3260, 3268],
            [3270, 3272],
            [3274, 3277],
            [3285, 3286],
            [3298, 3299],
            [3328, 3331],
            [3387, 3388],
            [3390, 3396],
            [3398, 3400],
            [3402, 3405],
            [3415, 3415],
            [3457, 3459],
            [3530, 3530],
            [3535, 3540],
            [3542, 3542],
            [3544, 3551],
            [3570, 3571],
            [3633, 3633],
            [3636, 3642],
            [3655, 3662],
            [3761, 3761],
            [3764, 3772],
            [3784, 3790],
            [3864, 3865],
            [3893, 3893],
            [3895, 3895],
            [3897, 3897],
            [3902, 3903],
            [3953, 3972],
            [3974, 3975],
            [3981, 3991],
            [3993, 4028],
            [4038, 4038],
            [4139, 4158],
            [4182, 4185],
            [4190, 4192],
            [4194, 4196],
            [4199, 4205],
            [4209, 4212],
            [4226, 4237],
            [4239, 4239],
            [4250, 4253],
            [4352, 4607],
            [4957, 4959],
            [5906, 5909],
            [5938, 5940],
            [5970, 5971],
            [6002, 6003],
            [6068, 6069],
            [6070, 6099],
            [6103, 6103],
            [6108, 6109],
            [6155, 6159],
            [6176, 6264],
            [6277, 6278],
            [6313, 6313],
            [6432, 6443],
            [6448, 6459],
            [6679, 6683],
            [6741, 6750],
            [6752, 6780],
            [6783, 6793],
            [6800, 6809],
            [6832, 6845],
            [6912, 6916],
            [6964, 6980],
            [7019, 7027],
            [7040, 7042],
            [7073, 7085],
            [7204, 7223],
            [7376, 7378],
            [7380, 7418],
            [7616, 7679],
            [8203, 8203],
            [8204, 8205],
            [8239, 8239],
            [8288, 8288],
            [8400, 8432],
            [11503, 11505],
            [11647, 11647],
            [11744, 11775],
            [12330, 12335],
            [12441, 12442],
            [42607, 42610],
            [42612, 42621],
            [42654, 42655],
            [42736, 42737],
            [43010, 43010],
            [43014, 43014],
            [43019, 43019],
            [43045, 43046],
            [43052, 43052],
            [43204, 43205],
            [43232, 43249],
            [43263, 43263],
            [43302, 43309],
            [43335, 43345],
            [43392, 43394],
            [43443, 43449],
            [43493, 43493],
            [43561, 43574],
            [43587, 43587],
            [43596, 43596],
            [43644, 43644],
            [43696, 43696],
            [43698, 43700],
            [43703, 43704],
            [43710, 43711],
            [43713, 43713],
            [43756, 43757],
            [43766, 43766],
            [44005, 44005],
            [44008, 44008],
            [44013, 44013],
            [64286, 64286],
            [65024, 65039],
            [65056, 65071],
            [65438, 65439],
            [66045, 66045],
            [66272, 66272],
            [66422, 66426],
            [68097, 68099],
            [68101, 68102],
            [68108, 68111],
            [68152, 68154],
            [68159, 68159],
            [68325, 68326],
            [68900, 68903],
            [69291, 69292],
            [69373, 69375],
            [69446, 69456],
            [69506, 69509],
            [69633, 69633],
            [69688, 69702],
            [69744, 69744],
            [69747, 69748],
            [69759, 69761],
            [69811, 69814],
            [69817, 69818],
            [69826, 69826],
            [69888, 69890],
            [69927, 69931],
            [69933, 69940],
            [70003, 70003],
            [70016, 70017],
            [70070, 70078],
            [70089, 70092],
            [70095, 70095],
            [70191, 70193],
            [70196, 70196],
            [70198, 70199],
            [70206, 70206],
            [70367, 70367],
            [70371, 70378],
            [70400, 70401],
            [70459, 70460],
            [70464, 70464],
            [70502, 70508],
            [70512, 70516],
            [70712, 70719],
            [70722, 70724],
            [70726, 70726],
            [70750, 70750],
            [70835, 70840],
            [70842, 70842],
            [70847, 70848],
            [70850, 70851],
            [71090, 71093],
            [71100, 71101],
            [71103, 71104],
            [71132, 71133],
            [71219, 71226],
            [71229, 71229],
            [71231, 71232],
            [71339, 71339],
            [71341, 71341],
            [71344, 71349],
            [71351, 71351],
            [71453, 71455],
            [71458, 71461],
            [71463, 71467],
            [71727, 71735],
            [71737, 71738],
            [71995, 71996],
            [71998, 71998],
            [72003, 72003],
            [72148, 72151],
            [72154, 72155],
            [72160, 72160],
            [72193, 72202],
            [72243, 72248],
            [72251, 72254],
            [72263, 72263],
            [72273, 72278],
            [72281, 72283],
            [72330, 72342],
            [72344, 72345],
            [72752, 72758],
            [72760, 72765],
            [72767, 72767],
            [72850, 72871],
            [72874, 72880],
            [72882, 72883],
            [72885, 72886],
            [73009, 73014],
            [73018, 73018],
            [73020, 73021],
            [73023, 73029],
            [73031, 73031],
            [73104, 73105],
            [73109, 73109],
            [73111, 73111],
            [73459, 73460],
            [73472, 73473],
            [73526, 73530],
            [73536, 73536],
            [73538, 73538],
            [73562, 73562],
            [78912, 78912],
            [78919, 78933],
            [90398, 90409],
            [90413, 90415],
            [92912, 92916],
            [92976, 92982],
            [94031, 94031],
            [94033, 94087],
            [94095, 94098],
            [94180, 94180],
            [94192, 94193],
            [94208, 94208],
            [113821, 113822],
            [113824, 113827],
            [119141, 119145],
            [119149, 119154],
            [119163, 119170],
            [119173, 119179],
            [119210, 119213],
            [119362, 119364],
            [121344, 121398],
            [121403, 121452],
            [121461, 121461],
            [121476, 121476],
            [121499, 121503],
            [121505, 121519],
            [122880, 122886],
            [122888, 122904],
            [122907, 122913],
            [122915, 122916],
            [122918, 122922],
            [123184, 123190],
            [123566, 123566],
            [123628, 123631],
            [125136, 125142],
            [125252, 125258],
            [917760, 917999]
        ]

    // ---- path helpers -------------------------------------------------------

    to is_blank_text(ibt_value)
        if not is_text(ibt_value) then
            give back yes
        end
        if trim(ibt_value) is "" then
            give back yes
        end
        give back no
    end

    to text_byte_length(tbl_value)
        if not is_text(tbl_value) then
            give back 0
        end
        give back length(bytes_from_text(tbl_value))
    end

    to text_exceeds_bytes(teb_value, teb_limit)
        if not is_number(teb_limit) or teb_limit < 0 then
            give back yes
        end
        if text_byte_length(teb_value) > teb_limit then
            give back yes
        end
        give back no
    end

    // Slice text by UTF-8 byte offsets. Redblue's text.slice() indexes
    // characters, so object-index offsets/lengths must use this helper when
    // seeking into the on-disk byte stream.
    to text_byte_range(tbr_text, tbr_offset, tbr_length)
        if not is_text(tbr_text) or not is_number(tbr_offset) or not is_number(tbr_length) then
            give back ""
        end
        if floor(tbr_offset) is not tbr_offset or floor(tbr_length) is not tbr_length then
            give back ""
        end
        if tbr_offset < 0 or tbr_length <= 0 then
            give back ""
        end
        set tbr_bytes to bytes_from_text(tbr_text)
        set tbr_total to length(tbr_bytes)
        if tbr_offset >= tbr_total then
            give back ""
        end
        set tbr_end to tbr_offset + tbr_length
        if tbr_end > tbr_total then
            set tbr_end to tbr_total
        end
        // Slice the byte list in one native pass. Pushing bytes one at a time
        // copies immutable lists per element and made byte-range reads
        // quadratic in object-database size.
        set tbr_slice to take(skip(tbr_bytes, tbr_offset), tbr_end - tbr_offset)
        give back bytes.text(tbr_slice)
    end

    to text_byte_slice_from(tbsf_text, tbsf_offset)
        if not is_text(tbsf_text) or not is_number(tbsf_offset) then
            give back ""
        end
        if floor(tbsf_offset) is not tbsf_offset or tbsf_offset < 0 then
            give back ""
        end
        set tbsf_bytes to bytes_from_text(tbsf_text)
        set tbsf_total to length(tbsf_bytes)
        if tbsf_offset >= tbsf_total then
            give back ""
        end
        give back bytes.text(skip(tbsf_bytes, tbsf_offset))
    end

    // Compare two ownership tokens without short-circuiting on the first
    // differing byte. Ownership tokens are fixed-width 64-character SHA-256
    // hex strings, so callers compare equal-length values and the loop runs a
    // fixed number of iterations. Type/length guards run before the byte loop
    // and are not secret-dependent; the loop itself has no data-dependent
    // branch. Do NOT hash variable-length inputs here: hash_sha256 runtime
    // scales with input length and is not a constant-time operation. The
    // cooperative lock is not an authentication boundary, but token checks
    // should still avoid leaking prefix information.
    to constant_time_text_equal(ctte_left, ctte_right)
        if not is_text(ctte_left) or not is_text(ctte_right) then
            give back no
        end
        set ctte_left_bytes to bytes_from_text(ctte_left)
        set ctte_right_bytes to bytes_from_text(ctte_right)
        if length(ctte_left_bytes) is not length(ctte_right_bytes) then
            give back no
        end
        set ctte_limit to length(ctte_left_bytes)
        set ctte_diff to 0
        set ctte_index to 0
        while ctte_index < ctte_limit
            set ctte_delta to ctte_left_bytes[ctte_index] - ctte_right_bytes[ctte_index]
            set ctte_diff to ctte_diff + ctte_delta * ctte_delta
            set ctte_index to ctte_index + 1
        end
        if ctte_diff is 0 then
            give back yes
        end
        give back no
    end

    // Windows and macOS reserve device names and reject trailing dots or
    // spaces. Rejecting them at tree/index write time keeps a repository
    // portable instead of failing later on a case-insensitive or Windows host.
    to has_reserved_platform_name(hrn_name)
        if not is_text(hrn_name) then
            give back no
        end
        if ends_with(hrn_name, ".") or ends_with(hrn_name, " ") then
            give back yes
        end
        set hrn_base to hrn_name
        set hrn_dot to text.index_of(hrn_base, ".")
        if hrn_dot is not nothing then
            set hrn_base to text.slice(hrn_base, 0, hrn_dot)
        end
        while length(hrn_base) > 0 and (ends_with(hrn_base, " ") or ends_with(hrn_base, ".")) do
            set hrn_base to text.slice(hrn_base, 0, length(hrn_base) - 1)
        end
        set hrn_upper to text.uppercase(hrn_base)
        if hrn_upper is "CON" or hrn_upper is "PRN" or hrn_upper is "AUX" or hrn_upper is "NUL" then
            give back yes
        end
        if hrn_upper is "CLOCK$" or hrn_upper is "CONIN$" or hrn_upper is "CONOUT$" then
            give back yes
        end
        if length(hrn_upper) is 4 then
            if starts_with(hrn_upper, "COM") or starts_with(hrn_upper, "LPT") then
                set hrn_digit to text.slice(hrn_upper, 3, 1)
                if text.index_of("123456789", hrn_digit) is not nothing then
                    give back yes
                end
                // Windows also treats superscript digits as device-name
                // variants (COM¹, COM², COM³, LPT¹ and Unicode superscripts).
                if text.index_of("\u00b9\u00b2\u00b3\u2070\u2074\u2075\u2076\u2077\u2078\u2079", hrn_digit) is not nothing then
                    give back yes
                end
            end
        end
        give back no
    end

    to has_short_name_alias(hsna_name)
        // Windows 8.3 short aliases such as GIT~1 or APP-GI~1 can resolve to
        // repository metadata even though the long name differs. Reject any
        // tilde-number alias spelling of a metadata root.
        if not is_text(hsna_name) then
            give back no
        end
        set hsna_lower to lowercase(hsna_name)
        set hsna_tilde to text.index_of(hsna_lower, "~")
        if hsna_tilde is nothing then
            give back no
        end
        if hsna_tilde + 1 >= length(hsna_lower) then
            give back no
        end
        set hsna_digit to text.slice(hsna_lower, hsna_tilde + 1, 1)
        if text.index_of("0123456789", hsna_digit) is nothing then
            give back no
        end
        set hsna_prefix to text.slice(hsna_lower, 0, hsna_tilde)
        if hsna_prefix is ".git" or hsna_prefix is "git" then
            give back yes
        end
        if hsna_prefix is ".app-git" or hsna_prefix is "app-git" then
            give back yes
        end
        if starts_with(hsna_prefix, ".app-gi") or starts_with(hsna_prefix, "app-gi") then
            give back yes
        end
        if starts_with(hsna_prefix, ".git") or starts_with(hsna_prefix, "git.") then
            give back yes
        end
        give back no
    end

    // Git's own repository metadata and this implementation's persisted
    // .app-git-* files must never be representable as tree/index paths or a
    // checkout could overwrite the repository database or another tool's
    // configuration through a crafted tree.
    to has_internal_path_name(hip_name)
        if not is_text(hip_name) then
            give back no
        end
        set hip_lower to lowercase(hip_name)
        if hip_lower is ".git" then
            give back yes
        end
        if hip_lower is ".app-git" then
            give back yes
        end
        if starts_with(hip_lower, ".app-git-") then
            give back yes
        end
        if starts_with(hip_lower, ".app-git.") then
            give back yes
        end
        if has_short_name_alias(hip_name) then
            give back yes
        end
        give back no
    end

    to path_collision_key(pck_name)
        if not is_text(pck_name) then
            give back ""
        end
        // Unicode lowercase plus simple case-fold equivalences that
        // lowercase() leaves distinct: Turkish dotted I vs ASCII i, final
        // sigma vs normal sigma, long s vs s, and Kelvin sign vs k.
        set pck_folded to lowercase(pck_name)
        set pck_folded to replace(pck_folded, "i\u0307", "i")
        set pck_folded to replace(pck_folded, "\u03c2", "\u03c3")
        set pck_folded to replace(pck_folded, "\u017f", "s")
        set pck_folded to replace(pck_folded, "\u212a", "k")
        set pck_folded to replace(pck_folded, "\u0130", "i")
        give back pck_folded
    end

    to lookup_new()
        give back collections.defaultdict(no)
    end

    to lookup_add(lkp_map, lkp_key)
        give back collections.put(lkp_map, lkp_key, yes)
    end

    to lookup_has(lkh_map, lkh_key)
        if not is_record(lkh_map) then
            give back no
        end
        if collections.get(lkh_map, lkh_key).value is yes then
            give back yes
        end
        give back no
    end

    to lookup_set(lks_map, lks_key, lks_value)
        give back collections.put(lks_map, lks_key, lks_value)
    end

    to lookup_get(lkg_map, lkg_key)
        if not is_record(lkg_map) then
            give back nothing
        end
        set lkg_value to collections.get(lkg_map, lkg_key).value
        if lkg_value is no or lkg_value is nothing then
            give back nothing
        end
        give back lkg_value
    end

    to join_path(jp_left, jp_right)
        if jp_left is "" then
            give back jp_right
        end
        if ends_with(jp_left, "/") then
            give back jp_left + jp_right
        end
        give back jp_left + "/" + jp_right
    end

    // Detect whether a directory entry exists (including a dangling symlink)
    // using the non-mutating lstat primitive exposed by core 0.17.
    to path_entry_exists(pee_path)
        if not is_text(pee_path) or pee_path is "" then
            give back no
        end
        try
            set pee_stat to path.lstat(pee_path)
            if is_record(pee_stat) then
                give back yes
            end
        catch error
            give back no
        end
        give back no
    end

    to path_lstat_safe(pls_path)
        if not is_text(pls_path) or pls_path is "" then
            give back nothing
        end
        try
            set pls_stat to path.lstat(pls_path)
            if is_record(pls_stat) then
                give back pls_stat
            end
        catch error
            give back nothing
        end
        give back nothing
    end

    to path_stat_is_regular_file(psr_stat)
        // Missing paths are not classified here; callers decide whether
        // absence is allowed. Every existing special file (symlink, FIFO,
        // socket, device, directory) is rejected fail-closed.
        if psr_stat is nothing then
            give back no
        end
        if psr_stat.is_symlink is yes or psr_stat.kind is "symlink" then
            give back no
        end
        if psr_stat.kind is not "file" then
            give back no
        end
        give back yes
    end

    to path_text_size_bounded(pts_path, pts_max_bytes)
        // Returns yes only when the path is absent (writes may create it) or
        // is an existing regular non-symlink file whose lstat-reported size
        // fits the cap. Special files can block reads or alias devices, so
        // they are never size-bounded and must be rejected before reading.
        if not is_text(pts_path) or pts_path is "" then
            give back yes
        end
        set pts_stat to path_lstat_safe(pts_path)
        if pts_stat is nothing then
            give back yes
        end
        if path_stat_is_regular_file(pts_stat) is no then
            give back no
        end
        if not is_number(pts_stat.size) or pts_stat.size < 0 then
            give back no
        end
        if pts_stat.size > pts_max_bytes then
            give back no
        end
        give back yes
    end

    to path_appears_symlink(pal_path, pal_parent_listing)
        if not is_text(pal_path) or pal_path is "" then
            give back no
        end
        set pal_stat to path_lstat_safe(pal_path)
        if pal_stat is nothing then
            give back no
        end
        if pal_stat.is_symlink is yes or pal_stat.kind is "symlink" then
            give back yes
        end
        give back no
    end

    to current_pid(cp_root)
        if path_text_size_bounded(cp_root + "/self/stat", 1048576) is no then
            give back FALLBACK_LOCK_PID
        end
        set cp_text to ""
        try
            set cp_text to files.read(cp_root + "/self/stat")
        catch error of Error cp_problem
            give back FALLBACK_LOCK_PID
        end
        set cp_space to text.index_of(cp_text, " ")
        if cp_space is nothing then
            give back FALLBACK_LOCK_PID
        end
        set cp_value to 0
        try
            set cp_value to to_number(text.slice(cp_text, 0, cp_space))
        catch error of Error cp_error
            give back FALLBACK_LOCK_PID
        end
        if floor(cp_value) is not cp_value then
            give back FALLBACK_LOCK_PID
        end
        if cp_value <= 0 then
            give back FALLBACK_LOCK_PID
        end
        give back cp_value
    end

    // Linux /proc/<pid>/stat starttime (field 22) distinguishes a reused pid
    // from the process that actually wrote a lock record.
    to proc_stat_start_time(pss_stat)
        if not is_text(pss_stat) then
            give back ""
        end
        // `comm` (field 2) is parenthesized but may itself contain ')' and
        // spaces, so the reliable delimiter is the last ')' in the record.
        set pss_close to text.last_index_of(pss_stat, ")")
        if pss_close is nothing then
            give back ""
        end
        set pss_rest to trim(text.slice(pss_stat, pss_close + 1, length(pss_stat) - pss_close - 1))
        set pss_fields to []
        for each pss_token in text.split(pss_rest, " ")
            if pss_token is not "" then
                set pss_fields to push(pss_fields, pss_token)
            end
        end
        // Fields 3..52 follow the comm; starttime is field 22, i.e. index 19.
        // Require the full field set so a truncated or shifted record is never
        // mistaken for a live owner.
        if length(pss_fields) < 20 then
            give back ""
        end
        set pss_raw to trim(pss_fields[19])
        if pss_raw is "" then
            give back ""
        end
        set pss_value to nothing
        try
            set pss_value to to_number(pss_raw)
        catch error
            give back ""
        end
        if not is_number(pss_value) or floor(pss_value) is not pss_value then
            give back ""
        end
        if pss_value < 0 or pss_value > 9007199254740991 then
            give back ""
        end
        give back to_text(pss_value)
    end

    to valid_positive_integer(vpi_value)
        if not is_number(vpi_value) then
            give back no
        end
        if (vpi_value - vpi_value) is not 0 then
            give back no
        end
        if floor(vpi_value) is not vpi_value then
            give back no
        end
        if vpi_value <= 0 then
            give back no
        end
        if vpi_value > 9007199254740991 then
            give back no
        end
        give back yes
    end

    to proc_read_stat(pread_root, pread_entry)
        if not is_text(pread_root) or pread_root is "" or not is_text(pread_entry) or pread_entry is "" then
            give back {ok: no, text: ""}
        end
        set pread_path to pread_root + "/" + pread_entry + "/stat"
        if path_text_size_bounded(pread_path, 1048576) is no then
            give back {ok: no, text: ""}
        end
        set pread_text to ""
        try
            set pread_text to files.read(pread_path)
        catch error
            give back {ok: no, text: ""}
        end
        give back {ok: yes, text: pread_text}
    end

    to proc_stat_pid(psp_stat)
        if not is_text(psp_stat) then
            give back nothing
        end
        set psp_space to text.index_of(psp_stat, " ")
        if psp_space is nothing then
            give back nothing
        end
        set psp_value to nothing
        try
            set psp_value to to_number(text.slice(psp_stat, 0, psp_space))
        catch error
            give back nothing
        end
        if not is_number(psp_value) then
            give back nothing
        end
        if floor(psp_value) is not psp_value or psp_value <= 0 then
            give back nothing
        end
        give back floor(psp_value)
    end

    to proc_visibility_trusted(pvt_root)
        // /proc/<pid> disappearing is only evidence of death when the mount
        // actually exposes other processes. Under hidepid=1/2 (or transient
        // proc failures) the sentinel pid 1 stat is unreadable/missing, so
        // fail closed instead of stealing a live lease.
        if not is_text(pvt_root) or pvt_root is "" then
            give back no
        end
        set pvt_self to proc_read_stat(pvt_root, "self")
        if pvt_self.ok is no then
            give back no
        end
        if proc_stat_pid(pvt_self.text) is nothing then
            give back no
        end
        set pvt_init to proc_read_stat(pvt_root, "1")
        if pvt_init.ok is no then
            give back no
        end
        set pvt_init_pid to proc_stat_pid(pvt_init.text)
        if pvt_init_pid is nothing then
            give back no
        end
        if pvt_init_pid is not 1 then
            give back no
        end
        give back yes
    end

    to process_start_time_in(pst_pid, pst_root)
        if valid_positive_integer(pst_pid) is no then
            give back ""
        end
        set pst_read to proc_read_stat(pst_root, to_text(floor(pst_pid)))
        if pst_read.ok is no then
            give back ""
        end
        give back proc_stat_start_time(pst_read.text)
    end

    to process_start_time(pst_pid)
        give back process_start_time_in(pst_pid, "/proc")
    end

    to unique_temp_path(utp_base, utp_tag)
        if is_blank_text(utp_base) then
            give back ""
        end
        // A temporary name carries a pid/time/uuid suffix, so reject a base
        // that could push the final path past the supported byte limit. An
        // unbounded tag is rejected for the same reason.
        if not is_text(utp_base) or text_byte_length(utp_base) > MAX_TARGET_PATH_BYTES - 256 then
            give back ""
        end
        if is_text(utp_tag) and text_byte_length(utp_tag) > 256 then
            give back ""
        end
        set utp_now to time_now()
        // Include a CSPRNG uuid slug so temporary names are not predictable
        // from pid, clock and path alone and cannot be pre-squatted.
        set utp_seed to to_text(current_pid("/proc")) + "." + to_text(utp_now.seconds) + "." + to_text(utp_now.nanoseconds) + "." + uuid.generate()
        set utp_counter to 0
        set utp_candidate to utp_base + "." + to_text(utp_tag) + "." + utp_seed
        while (path_entry_exists(utp_candidate) or files.exists(utp_candidate) or path_appears_symlink(utp_candidate, nothing)) and utp_counter < 100
            set utp_counter to utp_counter + 1
            set utp_candidate to utp_base + "." + to_text(utp_tag) + "." + utp_seed + "." + to_text(utp_counter)
        end
        if path_entry_exists(utp_candidate) or files.exists(utp_candidate) or path_appears_symlink(utp_candidate, nothing) then
            give back ""
        end
        // The fixed base/tag caps above leave room for the usual seed, but
        // combined maximum-length inputs can still exceed the target path
        // limit; never hand back a path the rest of the repository rejects.
        if text_byte_length(utp_candidate) > MAX_TARGET_PATH_BYTES then
            give back ""
        end
        give back utp_candidate
    end

    to path_ancestor_unsafe(pau_path)
        // Returns yes when any existing ancestor is a symlink or a
        // non-directory (FIFO, device, regular file), or when the path is too
        // deep to validate completely. Missing intermediate components are
        // allowed only so existence checks/removal of absent metadata work;
        // writes will still fail if the immediate parent does not exist.
        if not is_text(pau_path) or pau_path is "" then
            give back no
        end
        set pau_current to pau_path
        set pau_steps to 0
        while pau_steps < 4097
            set pau_steps to pau_steps + 1
            set pau_parent_result to path.parent(pau_current)
            if pau_parent_result is nothing then
                give back no
            end
            set pau_parent to to_text(pau_parent_result)
            if pau_parent is "" or pau_parent is "." or pau_parent is pau_current then
                give back no
            end
            set pau_stat to path_lstat_safe(pau_parent)
            if pau_stat is not nothing then
                if pau_stat.is_symlink is yes or pau_stat.kind is "symlink" then
                    give back yes
                end
                if is_text(pau_stat.kind) and pau_stat.kind is not "directory" then
                    give back yes
                end
            end
            if pau_parent is "/" then
                give back no
            end
            set pau_current to pau_parent
        end
        give back yes
    end

    to path_has_symlink_ancestor(psa_path)
        give back path_ancestor_unsafe(psa_path)
    end

    to temp_cleanup(tc_path)
        if not is_text(tc_path) or tc_path is "" then
            give back {ok: yes, removed: no, message: ""}
        end
        if path_entry_exists(tc_path) and path_appears_symlink(tc_path, nothing) then
            give back {ok: no, removed: no, message: "Refusing to remove symlinked temporary path: " + tc_path}
        end
        if path_has_symlink_ancestor(tc_path) then
            give back {ok: no, removed: no, message: "Refusing to remove temporary path through a symlinked ancestor: " + tc_path}
        end
        if path_entry_exists(tc_path) then
            set tc_stat to path_lstat_safe(tc_path)
            if tc_stat is nothing or tc_stat.is_symlink is yes or tc_stat.kind is "symlink" then
                give back {ok: no, removed: no, message: "Refusing to remove non-regular temporary path: " + tc_path}
            end
            if path_stat_is_regular_file(tc_stat) is no then
                give back {ok: no, removed: no, message: "Refusing to remove non-regular temporary path: " + tc_path}
            end
            // Core exposes no unlinkat/openat handle, so repeat the checks as
            // close to the syscall as possible and document the residual race
            // window in docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md (GIT-003).
            if path_appears_symlink(tc_path, nothing) or path_has_symlink_ancestor(tc_path) then
                give back {ok: no, removed: no, message: "Refusing to remove temporary path that became unsafe: " + tc_path}
            end
            try
                files.delete(tc_path)
            catch error of Error tc_problem
                give back {ok: no, removed: no, message: "Cannot remove temporary file: " + tc_path + ": " + tc_problem.message}
            end
            give back {ok: yes, removed: yes, message: ""}
        end
        give back {ok: yes, removed: no, message: ""}
    end

    // Write a temporary file and read it back before it can be renamed into
    // place. Core has no O_EXCL, so this narrows symlink/squatting races and
    // guarantees the staged payload is exactly what the caller requested.
    to write_temp_verified(wtv_path, wtv_text)
        if not is_text(wtv_path) or wtv_path is "" then
            give back no
        end
        if path_entry_exists(wtv_path) or path_appears_symlink(wtv_path, nothing) then
            give back no
        end
        set wtv_created to no
        try
            // O_CREAT|O_EXCL prevents clobbering or following a symlink planted
            // between the existence check and the write.
            if files.create_exclusive(wtv_path, wtv_text) is yes then
                set wtv_created to yes
            end
        catch error
            temp_cleanup(wtv_path)
            give back no
        end
        if wtv_created is no then
            give back no
        end
        if path_appears_symlink(wtv_path, nothing) then
            temp_cleanup(wtv_path)
            give back no
        end
        set wtv_stat to path_lstat_safe(wtv_path)
        if wtv_stat is nothing or path_stat_is_regular_file(wtv_stat) is no then
            temp_cleanup(wtv_path)
            give back no
        end
        set wtv_readback to ""
        try
            set wtv_readback to files.read(wtv_path)
        catch error
            temp_cleanup(wtv_path)
            give back no
        end
        if wtv_readback is not wtv_text then
            temp_cleanup(wtv_path)
            give back no
        end
        give back yes
    end

    to parent_directories(pdr_path)
        set pdr_result to []
        if not is_text(pdr_path) or pdr_path is "" then
            give back pdr_result
        end
        set pdr_current to pdr_path
        set pdr_steps to 0
        // Walk to the filesystem root without the old 512-level cutoff that
        // let deeply nested symlink ancestors escape validation.
        while pdr_steps < 4096
            set pdr_steps to pdr_steps + 1
            set pdr_parent_result to path.parent(pdr_current)
            if pdr_parent_result is nothing then
                give back pdr_result
            end
            set pdr_parent to to_text(pdr_parent_result)
            if pdr_parent is "" or pdr_parent is "." or pdr_parent is pdr_current or pdr_parent is "/" then
                give back pdr_result
            end
            set pdr_result to push(pdr_result, pdr_parent)
            set pdr_current to pdr_parent
        end
        // Fail closed marker for paths deeper than the supported limit.
        set pdr_result to push(pdr_result, "")
        give back pdr_result
    end

    to value_or(vo_value, vo_fallback)
        if vo_value is nothing then
            give back vo_fallback
        end
        give back vo_value
    end

    to is_directory(isd_path)
        if not is_text(isd_path) then
            give back no
        end
        if not files.exists(isd_path) then
            give back no
        end
        try
            path.list(isd_path)
            give back yes
        catch error
            give back no
        end
    end

    to has_symlink_component(hsc_root, hsc_rel_path)
        set hsc_parts to text.split(hsc_rel_path, "/")
        set hsc_current to hsc_root
        set hsc_index to 0
        while hsc_index < length(hsc_parts)
            set hsc_part to hsc_parts[hsc_index]
            if hsc_part is not "" then
                set hsc_current to join_path(hsc_current, hsc_part)
                if path_appears_symlink(hsc_current, nothing) then
                    give back {ok: yes, path: hsc_current}
                end
            end
            set hsc_index to hsc_index + 1
        end
        give back {ok: no, path: ""}
    end

    to store_paths(sps_root)
        set sps_base to ""
        if is_text(sps_root) and is_directory(sps_root) then
            set sps_base to join_path(sps_root, ".app-git")
        else if is_text(sps_root) then
            set sps_base to sps_root + ".app-git"
        end
        give back {root: sps_root, work_tree: sps_root, base: sps_base, objects_path: sps_base + "-objects", refs_path: sps_base + "-refs", head_path: sps_base + "-head", index_path: sps_base + "-index", lock_path: sps_base + "-lock", object_index_path: sps_base + "-objects.idx"}
    end

    to metadata_path_safe(mps_repo)
        set mps_paths to [mps_repo.objects_path, mps_repo.object_index_path, mps_repo.refs_path, mps_repo.head_path, mps_repo.index_path, mps_repo.lock_path]
        for each mps_path in mps_paths
            if path_entry_exists(mps_path) then
                set mps_stat to path_lstat_safe(mps_path)
                if mps_stat is not nothing then
                    if mps_stat.is_symlink is yes or mps_stat.kind is "symlink" then
                        give back {ok: no, message: "Refusing to use symlinked repository metadata path: " + mps_path}
                    end
                    if path_stat_is_regular_file(mps_stat) is no then
                        give back {ok: no, message: "Refusing to use non-regular repository metadata path: " + mps_path}
                    end
                end
            end
            set mps_parent to to_text(path.parent(mps_path))
            if path_appears_symlink(mps_parent, nothing) then
                give back {ok: no, message: "Refusing to use repository metadata through a symlinked parent: " + mps_parent}
            end
            if path_has_symlink_ancestor(mps_path) then
                give back {ok: no, message: "Refusing to use repository metadata through an unsafe ancestor: " + mps_parent}
            end
        end
        give back {ok: yes, message: ""}
    end

    to remove_if_exists(rie_path)
        if not is_text(rie_path) or rie_path is "" then
            give back no
        end
        if path_appears_symlink(rie_path, nothing) then
            give back no
        end
        if path_has_symlink_ancestor(rie_path) then
            give back no
        end
        if path_entry_exists(rie_path) then
            set rie_stat to path_lstat_safe(rie_path)
            if rie_stat is nothing then
                give back no
            end
            if rie_stat.is_symlink is yes or rie_stat.kind is "symlink" then
                give back no
            end
            if path_stat_is_regular_file(rie_stat) is no then
                give back no
            end
            // Re-check immediately before unlink and again after.
            if path_appears_symlink(rie_path, nothing) or path_has_symlink_ancestor(rie_path) then
                give back no
            end
            try
                files.delete(rie_path)
            catch error
                give back no
            end
            if path_entry_exists(rie_path) then
                give back no
            end
            if path_has_symlink_ancestor(rie_path) then
                give back no
            end
        end
        give back yes
    end


    to restore_quarantined_path(rqp_dest, rqp_hold)
        // Restore an isolated lock payload without ever clobbering a lock that
        // a concurrent owner installed at rqp_dest. The payload is validated
        // as a regular bounded file before reading and installed with
        // create_exclusive so a racing owner cannot be overwritten.
        if path_appears_symlink(rqp_hold, nothing) or path_has_symlink_ancestor(rqp_hold) then
            give back {ok: no, message: "quarantined payload is or became a symlink: " + rqp_hold}
        end
        set rqp_stat to path_lstat_safe(rqp_hold)
        if path_stat_is_regular_file(rqp_stat) is no then
            give back {ok: no, message: "quarantined payload is not a regular file: " + rqp_hold}
        end
        if path_text_size_bounded(rqp_hold, MAX_LOCK_BYTES) is no then
            give back {ok: no, message: "quarantined payload exceeds the maximum lock size: " + rqp_hold}
        end
        set rqp_text to ""
        try
            set rqp_text to files.read(rqp_hold)
        catch error of Error rqp_read_problem
            give back {ok: no, message: "cannot read quarantined payload " + rqp_hold + ": " + rqp_read_problem.message}
        end
        set rqp_created to no
        try
            if files.create_exclusive(rqp_dest, rqp_text) is yes then
                set rqp_created to yes
            end
        catch error of Error rqp_create_problem
            give back {ok: no, message: "cannot restore quarantined payload to " + rqp_dest + ": " + rqp_create_problem.message + "; payload remains at " + rqp_hold}
        end
        if rqp_created is no then
            give back {ok: no, message: "destination lock was replaced concurrently; quarantined payload remains at " + rqp_hold}
        end
        if remove_if_exists(rqp_hold) is no then
            give back {ok: no, message: "restored lock but could not remove quarantined payload " + rqp_hold}
        end
        give back {ok: yes, message: ""}
    end


    to atomic_write_text(awt_path, awt_text)
        if path_entry_exists(awt_path) then
            set awt_dest_stat to path_lstat_safe(awt_path)
            if awt_dest_stat is not nothing then
                if awt_dest_stat.is_symlink is yes or awt_dest_stat.kind is "symlink" then
                    give back {ok: no, message: "Refusing to write through symlink: " + awt_path}
                end
                if path_stat_is_regular_file(awt_dest_stat) is no then
                    give back {ok: no, message: "Refusing to write non-regular destination: " + awt_path}
                end
            end
        end
        set awt_parent to to_text(path.parent(awt_path))
        if path_appears_symlink(awt_parent, nothing) then
            give back {ok: no, message: "Refusing to write through symlinked parent: " + awt_parent}
        end
        if path_has_symlink_ancestor(awt_path) then
            give back {ok: no, message: "Refusing to write through an unsafe ancestor: " + awt_path}
        end
        set awt_tmp to unique_temp_path(awt_path, "tmp")
        if awt_tmp is "" then
            give back {ok: no, message: "Cannot choose a temporary path for " + awt_path}
        end
        if write_temp_verified(awt_tmp, awt_text) is no then
            give back {ok: no, message: "Cannot stage temporary file for " + awt_path}
        end
        try
            // Re-check destination, temp and ancestors at rename time to
            // narrow the symlink-swap race window as much as core allows.
            set awt_tmp_stat to path_lstat_safe(awt_tmp)
            if awt_tmp_stat is nothing then
                temp_cleanup(awt_tmp)
                give back {ok: no, message: "Temporary file disappeared before rename: " + awt_tmp}
            end
            if awt_tmp_stat.is_symlink is yes or awt_tmp_stat.kind is "symlink" or path_stat_is_regular_file(awt_tmp_stat) is no then
                temp_cleanup(awt_tmp)
                give back {ok: no, message: "Temporary path became non-regular before rename: " + awt_tmp}
            end
            if path_entry_exists(awt_path) then
                set awt_recheck_stat to path_lstat_safe(awt_path)
                if awt_recheck_stat is nothing then
                    temp_cleanup(awt_tmp)
                    give back {ok: no, message: "Write destination disappeared during validation: " + awt_path}
                end
                if awt_recheck_stat.is_symlink is yes or awt_recheck_stat.kind is "symlink" then
                    temp_cleanup(awt_tmp)
                    give back {ok: no, message: "Refusing to write through symlink: " + awt_path}
                end
                if path_stat_is_regular_file(awt_recheck_stat) is no then
                    temp_cleanup(awt_tmp)
                    give back {ok: no, message: "Refusing to write non-regular destination: " + awt_path}
                end
            end
            if path_has_symlink_ancestor(awt_path) then
                temp_cleanup(awt_tmp)
                give back {ok: no, message: "Refusing to write through an unsafe ancestor: " + awt_path}
            end
            // Core has no openat/renameat anchored handles; re-check lstat
            // immediately before the path-based rename. The remaining
            // check-to-syscall window is bounded and documented in
            // docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md (GIT-003); parent
            // directories must be trusted/not writable by untrusted users.
            set awt_parent_recheck to path_lstat_safe(to_text(path.parent(awt_path)))
            if awt_parent_recheck is nothing then
                temp_cleanup(awt_tmp)
                give back {ok: no, message: "Write parent disappeared before rename: " + awt_path}
            end
            if awt_parent_recheck.is_symlink is yes or awt_parent_recheck.kind is "symlink" then
                temp_cleanup(awt_tmp)
                give back {ok: no, message: "Write parent became a symlink before rename: " + awt_path}
            end
            if is_text(awt_parent_recheck.kind) and awt_parent_recheck.kind is not "directory" then
                temp_cleanup(awt_tmp)
                give back {ok: no, message: "Write parent is not a directory before rename: " + awt_path}
            end
            files.rename(awt_tmp, awt_path)
        catch error of Error awt_problem
            temp_cleanup(awt_tmp)
            give back {ok: no, message: "Cannot write " + awt_path + ": " + awt_problem.message}
        end
        // Verify the installed file is still a regular file that carries the
        // exact payload and no ancestor was swapped for a symlink.
        if path_has_symlink_ancestor(awt_path) then
            give back {ok: no, message: "Ancestor became unsafe during write: " + awt_path}
        end
        set awt_final_stat to path_lstat_safe(awt_path)
        if awt_final_stat is nothing then
            give back {ok: no, message: "Written file disappeared: " + awt_path}
        end
        if awt_final_stat.is_symlink is yes or awt_final_stat.kind is "symlink" then
            give back {ok: no, message: "Destination became a symlink during write: " + awt_path}
        end
        if path_stat_is_regular_file(awt_final_stat) is no then
            give back {ok: no, message: "Destination became non-regular during write: " + awt_path}
        end
        set awt_readback to ""
        try
            set awt_readback to files.read(awt_path)
        catch error of Error awt_read_problem
            give back {ok: no, message: "Cannot verify written file " + awt_path + ": " + awt_read_problem.message}
        end
        if awt_readback is not awt_text then
            give back {ok: no, message: "Written file verification failed: " + awt_path}
        end
        give back {ok: yes, message: ""}
    end



    to remove_repo(rrp_root)
        if not is_text(rrp_root) then
            give back {ok: no, root: rrp_root, message: "Repository root must be non-empty text."}
        end
        if trim(rrp_root) is "" then
            give back {ok: no, root: rrp_root, message: "Repository root must be non-empty text."}
        end
        set rrp_paths to store_paths(rrp_root)
        set rrp_safe to metadata_path_safe(rrp_paths)
        if rrp_safe.ok is no then
            give back {ok: no, root: rrp_root, message: rrp_safe.message}
        end
        set rrp_failures to []
        if remove_if_exists(rrp_paths.objects_path) is no then
            set rrp_failures to push(rrp_failures, rrp_paths.objects_path)
        end
        if remove_if_exists(rrp_paths.object_index_path) is no then
            set rrp_failures to push(rrp_failures, rrp_paths.object_index_path)
        end
        if remove_if_exists(rrp_paths.refs_path) is no then
            set rrp_failures to push(rrp_failures, rrp_paths.refs_path)
        end
        if remove_if_exists(rrp_paths.head_path) is no then
            set rrp_failures to push(rrp_failures, rrp_paths.head_path)
        end
        if remove_if_exists(rrp_paths.index_path) is no then
            set rrp_failures to push(rrp_failures, rrp_paths.index_path)
        end
        if remove_if_exists(rrp_paths.lock_path) is no then
            set rrp_failures to push(rrp_failures, rrp_paths.lock_path)
        end
        if length(rrp_failures) > 0 then
            give back {ok: no, root: rrp_root, message: "Cannot remove repository metadata: " + join(rrp_failures, ", ")}
        end
        give back {ok: yes, root: rrp_root, message: ""}
    end

    to new_lock_token(nlt_seed)
        // uuid.generate is backed by the platform CSPRNG, so tokens cannot be
        // predicted from pid, clock and repository path. This remains a
        // cooperative lock (no O_EXCL), not an authentication secret.
        set nlt_now to time_now()
        set nlt_entropy to uuid.generate() + ":" + uuid.generate()
        set nlt_text to to_text(current_pid("/proc")) + "." + to_text(nlt_now.seconds) + "." + to_text(nlt_now.nanoseconds) + "." + to_text(nlt_seed) + "." + nlt_entropy
        give back hash_sha256(nlt_text)
    end

    to lock_payload(lp_pid, lp_token)
        set lp_now to floor(time_now().seconds)
        // Core exposes no portable pid API; when /proc is unavailable (for
        // example on non-Linux hosts) use a positive placeholder rather than
        // pid 0, which would make every lease invalid and unreleasable. The
        // lease token, not the pid value, is the ownership proof.
        set lp_pid_checked to lp_pid
        if valid_positive_integer(lp_pid_checked) is no then
            set lp_pid_checked to current_pid("/proc")
        end
        if valid_positive_integer(lp_pid_checked) is no then
            set lp_pid_checked to FALLBACK_LOCK_PID
        end
        set lp_pid_final to floor(lp_pid_checked)
        set lp_start to process_start_time(lp_pid_final)
        give back {pid: lp_pid_final, time: lp_now, app: "app-git", version: APP_VERSION, token: lp_token, start: lp_start}
    end

    to is_valid_lock_number(ivn_value)
        if not is_number(ivn_value) then
            give back no
        end
        if (ivn_value - ivn_value) is not 0 then
            give back no
        end
        if ivn_value < -9007199254740991 or ivn_value > 9007199254740991 then
            give back no
        end
        give back yes
    end

    to lock_token_valid(ltv_token)
        if not is_text(ltv_token) then
            give back no
        end
        if is_blank_text(ltv_token) then
            give back no
        end
        if trim(ltv_token) is not ltv_token then
            give back no
        end
        if text_byte_length(ltv_token) > 256 then
            give back no
        end
        if contains(ltv_token, "\n") or contains(ltv_token, "\r") or contains(ltv_token, "\t") or contains(ltv_token, " ") then
            give back no
        end
        give back yes
    end

    to lock_status_with_proc(ls_repo, ls_stale_age, ls_proc_root)
        set ls_base to {ok: yes, path: ls_repo.lock_path, exists: no, valid: no, stale: no, pid: 0, time: 0, age: 0, alive: no, probe_available: files.exists("/proc/self/stat"), probe_trusted: no, probe_complete: no, token: "", owner: nothing, message: ""}
        if not files.exists(ls_repo.lock_path) then
            give back ls_base
        end
        if path_appears_symlink(ls_repo.lock_path, nothing) then
            set ls_base.exists to yes
            set ls_base.message to "Lock path is a symlink."
            give back ls_base
        end
        if path_text_size_bounded(ls_repo.lock_path, MAX_LOCK_BYTES) is no then
            set ls_base.exists to yes
            set ls_base.message to "Lock payload exceeds the maximum size."
            give back ls_base
        end
        set ls_text to ""
        try
            set ls_text to files.read(ls_repo.lock_path)
        catch error of Error ls_problem
            set ls_base.exists to yes
            set ls_base.message to "Cannot read lock: " + ls_problem.message
            give back ls_base
        end
        if text_byte_length(ls_text) > MAX_LOCK_BYTES then
            set ls_base.exists to yes
            set ls_base.message to "Lock payload exceeds the maximum size."
            give back ls_base
        end
        set ls_text to trim(ls_text)
        set ls_owner to nothing
        try
            set ls_owner to json.parse(ls_text)
        catch error
            set ls_owner to nothing
        end
        if not is_record(ls_owner) then
            set ls_base.exists to yes
            set ls_base.message to "Lock payload is not valid JSON."
            give back ls_base
        end
        if not is_valid_lock_number(ls_owner.pid) or not is_valid_lock_number(ls_owner.time) then
            set ls_base.exists to yes
            set ls_base.message to "Lock payload has a non-finite or out-of-range pid or time."
            give back ls_base
        end
        if floor(ls_owner.pid) is not ls_owner.pid or floor(ls_owner.time) is not ls_owner.time then
            set ls_base.exists to yes
            set ls_base.message to "Lock payload pid and time must be whole numbers."
            give back ls_base
        end
        set ls_pid to floor(ls_owner.pid)
        if ls_pid <= 0 or ls_pid > 9007199254740991 then
            set ls_base.exists to yes
            set ls_base.message to "Lock payload has an invalid pid."
            give back ls_base
        end
        set ls_time to floor(ls_owner.time)
        if ls_time < 0 or ls_time > 9007199254740991 then
            set ls_base.exists to yes
            set ls_base.message to "Lock payload has an invalid time."
            give back ls_base
        end
        set ls_token to ""
        if ls_owner.token is not nothing then
            if not lock_token_valid(ls_owner.token) then
                set ls_base.exists to yes
                set ls_base.message to "Lock payload has an invalid token."
                give back ls_base
            end
            set ls_token to ls_owner.token
        end
        set ls_start to ""
        if ls_owner.start is not nothing then
            if not is_text(ls_owner.start) or text_byte_length(ls_owner.start) > 64 or contains(ls_owner.start, "\n") or contains(ls_owner.start, "\r") then
                set ls_base.exists to yes
                set ls_base.message to "Lock payload has an invalid process start marker."
                give back ls_base
            end
            set ls_start to trim(ls_owner.start)
        end
        set ls_now to floor(time_now().seconds)
        set ls_age to ls_now - ls_time
        if ls_age < 0 then
            set ls_age to 0
        end
        set ls_alive to no
        set ls_probe_available to files.exists(ls_proc_root + "/self/stat")
        set ls_probe_trusted to no
        set ls_probe_complete to no
        if ls_probe_available is yes then
            set ls_probe_trusted to proc_visibility_trusted(ls_proc_root)
        end
        if ls_probe_available is yes then
            if ls_probe_trusted is no then
                // Visibility is unreliable: never conclude a live owner died.
                set ls_alive to yes
            else
                set ls_proc_path to ls_proc_root + "/" + to_text(ls_pid)
                if not path_entry_exists(ls_proc_path) then
                    // Missing /proc entry is only proof of death when the
                    // lease carries a readable process start marker.
                    if ls_start is not "" then
                        set ls_probe_complete to yes
                        set ls_alive to no
                    else
                        set ls_alive to yes
                    end
                else
                    set ls_read to proc_read_stat(ls_proc_root, to_text(ls_pid))
                    if ls_read.ok is no then
                        // pid directory exists but stat is unreadable: fail closed.
                        set ls_alive to yes
                    else
                        set ls_stat_pid to proc_stat_pid(ls_read.text)
                        if ls_stat_pid is nothing or ls_stat_pid is not ls_pid then
                            // Unexpected/reused/malformed pid record: fail closed.
                            set ls_alive to yes
                        else
                            set ls_probe_complete to yes
                            set ls_alive to yes
                            if ls_start is not "" then
                                set ls_actual_start to proc_stat_start_time(ls_read.text)
                                if ls_actual_start is "" then
                                    // Could not verify the private start marker.
                                    set ls_alive to yes
                                    set ls_probe_complete to no
                                else if ls_actual_start is not ls_start then
                                    // The pid now belongs to a different process.
                                    set ls_alive to no
                                end
                            end
                        end
                    end
                end
            end
        end
        set ls_stale to no
        if ls_probe_available is yes and ls_probe_trusted is yes and ls_probe_complete is yes then
            if ls_alive is no and ls_start is not "" then
                set ls_stale to yes
            end
            // Age-based reclaim only when liveness was actually probed and
            // the lease has a private start marker to detect pid reuse.
            if is_valid_lock_number(ls_stale_age) and ls_start is not "" then
                if floor(ls_stale_age) is ls_stale_age and ls_stale_age >= 0 and ls_stale_age <= 31536000 then
                    if ls_stale_age > 0 and ls_age > ls_stale_age then
                        set ls_stale to yes
                    end
                end
            end
        end
        give back {ok: yes, path: ls_repo.lock_path, exists: yes, valid: yes, stale: ls_stale, pid: ls_pid, time: ls_time, age: ls_age, alive: ls_alive, probe_available: ls_probe_available, probe_trusted: ls_probe_trusted, probe_complete: ls_probe_complete, token: ls_token, start: ls_start, owner: ls_owner, message: ""}
    end

    to lock_status(ls_repo, ls_stale_age)
        give back lock_status_with_proc(ls_repo, ls_stale_age, "/proc")
    end

    to lock_info(ls_repo)
        give back lock_status(ls_repo, LOCK_STALE_AGE)
    end

    to acquire_lock_aged(acl_repo, acl_stale_age)
        set acl_status to lock_status(acl_repo, acl_stale_age)
        if acl_status.exists is yes then
            if acl_status.valid is yes and acl_status.stale is yes then
                // Re-read to narrow TOCTOU: only take over if the same stale lock is still present.
                set acl_recheck to lock_status(acl_repo, acl_stale_age)
                if acl_recheck.exists is yes and acl_recheck.valid is yes and acl_recheck.stale is yes and constant_time_text_equal(acl_recheck.token, acl_status.token) and acl_recheck.pid is acl_status.pid then
                    // Atomically isolate the lock before validating its payload.
                    // Never unlink the live path directly: a concurrent owner
                    // could have replaced it between the recheck and unlink.
                    set acl_hold to unique_temp_path(acl_repo.lock_path, "stale")
                    if acl_hold is "" then
                        give back {ok: no, stale: no, token: "", message: "Cannot choose a quarantine path for stale lock: " + acl_repo.lock_path}
                    end
                    try
                        files.rename(acl_repo.lock_path, acl_hold)
                    catch error of Error acl_isolate_problem
                        if not files.exists(acl_repo.lock_path) then
                            give back {ok: no, stale: no, token: "", message: "Repository lock disappeared during stale takeover; retry."}
                        end
                        give back {ok: no, stale: no, token: "", message: "Cannot isolate stale lock: " + acl_isolate_problem.message}
                    end
                    set acl_hold_repo to {root: acl_repo.root, work_tree: acl_repo.work_tree, base: acl_repo.base, objects_path: acl_repo.objects_path, refs_path: acl_repo.refs_path, head_path: acl_repo.head_path, index_path: acl_repo.index_path, lock_path: acl_hold, object_index_path: acl_repo.object_index_path}
                    set acl_held to lock_status(acl_hold_repo, acl_stale_age)
                    set acl_held_matches to no
                    if acl_held.exists is yes and acl_held.valid is yes and acl_held.stale is yes and constant_time_text_equal(acl_held.token, acl_status.token) and acl_held.pid is acl_status.pid then
                        set acl_held_matches to yes
                    end
                    if acl_held_matches is no then
                        set acl_restore to restore_quarantined_path(acl_repo.lock_path, acl_hold)
                        if acl_restore.ok is yes then
                            give back {ok: no, stale: no, token: "", message: "Repository lock changed during stale takeover; restored it; retry."}
                        end
                        give back {ok: no, stale: no, token: "", message: "Repository lock changed during stale takeover; " + acl_restore.message}
                    end
                    set acl_removed to remove_if_exists(acl_hold)
                    if acl_removed is no then
                        set acl_restore to restore_quarantined_path(acl_repo.lock_path, acl_hold)
                        if acl_restore.ok is no then
                            give back {ok: no, stale: no, token: "", message: "Cannot remove stale lock: " + acl_repo.lock_path + "; " + acl_restore.message}
                        end
                        give back {ok: no, stale: no, token: "", message: "Cannot remove stale lock: " + acl_repo.lock_path}
                    end
                else
                    give back {ok: no, stale: no, token: "", message: "Repository lock changed during stale takeover; retry."}
                end
            else
                set acl_attempts to 0
                while acl_attempts < 200
                    if not files.exists(acl_repo.lock_path) then
                        set acl_attempts to 200
                    else
                        set acl_attempts to acl_attempts + 1
                    end
                end
                if files.exists(acl_repo.lock_path) then
                    set acl_reason to "Repository is locked: " + acl_repo.lock_path
                    if acl_status.valid is no then
                        set acl_reason to acl_reason + " (unreadable lock; use 'unlock' to remove it)"
                    end
                    give back {ok: no, stale: no, token: "", message: acl_reason}
                end
            end
        end
        set acl_token to new_lock_token(acl_repo.lock_path)
        set acl_payload to lock_payload(current_pid("/proc"), acl_token)
        if path_appears_symlink(acl_repo.lock_path, nothing) then
            give back {ok: no, stale: no, token: "", message: "Refusing to replace symlinked lock: " + acl_repo.lock_path}
        end
        if path_has_symlink_ancestor(acl_repo.lock_path) then
            give back {ok: no, stale: no, token: "", message: "Refusing to write lock through a symlinked ancestor: " + acl_repo.lock_path}
        end
        set acl_payload_text to json.stringify(acl_payload) + "\n"
        set acl_created to no
        try
            // Core 0.17 exposes create_exclusive, which is O_CREAT|O_EXCL and
            // cannot clobber an existing lock or follow a symlink.
            if files.create_exclusive(acl_repo.lock_path, acl_payload_text) is yes then
                set acl_created to yes
            end
        catch error of Error acl_problem
            give back {ok: no, stale: no, token: "", message: "Cannot write lock: " + acl_problem.message}
        end
        if acl_created is no then
            give back {ok: no, stale: no, token: "", message: "Repository is locked (lock appeared during acquisition): " + acl_repo.lock_path}
        end
        // Read the installed record back and only report success when it
        // carries our token, so a filesystem race cannot run a command unlocked.
        set acl_verified to lock_status(acl_repo, 0)
        if acl_verified.exists is yes and acl_verified.valid is yes and not constant_time_text_equal(acl_verified.token, acl_token) then
            give back {ok: no, stale: no, token: "", message: "Lost the repository lock race to another writer; retry the command."}
        end
        if acl_verified.exists is no then
            give back {ok: no, stale: no, token: "", message: "Repository lock disappeared during acquisition; retry the command."}
        end
        if acl_verified.valid is no then
            give back {ok: no, stale: no, token: "", message: "Installed repository lock is unreadable: " + acl_verified.message}
        end
        if not constant_time_text_equal(acl_verified.token, acl_token) then
            give back {ok: no, stale: no, token: "", message: "Lost the repository lock race to another writer; retry the command."}
        end
        give back {ok: yes, stale: (acl_status.valid is yes and acl_status.stale is yes), token: acl_token, message: ""}
    end

    to acquire_lock(acl_repo)
        give back acquire_lock_aged(acl_repo, 0)
    end

    to release_lock_owned(rlo_repo, rlo_token)
        if not files.exists(rlo_repo.lock_path) then
            give back {ok: yes, removed: no, message: ""}
        end
        set rlo_status to lock_status(rlo_repo, 0)
        if rlo_status.exists is no then
            give back {ok: yes, removed: no, message: ""}
        end
        if rlo_status.valid is no then
            give back {ok: no, removed: no, message: "Lock is unreadable; not releasing it automatically."}
        end
        if not lock_token_valid(rlo_token) then
            give back {ok: no, removed: no, message: "A valid lock token is required to release a lock safely."}
        end
        if not lock_token_valid(rlo_status.token) then
            give back {ok: no, removed: no, message: "Lock has no valid ownership token; refusing to release it automatically."}
        end
        if not constant_time_text_equal(rlo_status.token, rlo_token) then
            give back {ok: no, removed: no, message: "Lock is owned by another process; refusing to release it."}
        end
        // Move the lock aside before deleting so a concurrent re-acquisition
        // that replaces it between the token check and the unlink is restored
        // instead of being silently destroyed.
        set rlo_hold to unique_temp_path(rlo_repo.lock_path, "unlock")
        if rlo_hold is "" then
            give back {ok: no, removed: no, message: "Cannot choose a temporary path to release lock: " + rlo_repo.lock_path}
        end
        try
            files.rename(rlo_repo.lock_path, rlo_hold)
        catch error of Error rlo_hold_problem
            if not files.exists(rlo_repo.lock_path) then
                give back {ok: yes, removed: no, message: ""}
            end
            give back {ok: no, removed: no, message: "Cannot isolate lock before release: " + rlo_hold_problem.message}
        end
        if path_text_size_bounded(rlo_hold, MAX_LOCK_BYTES) is no then
            give back {ok: no, removed: no, message: "Lock payload exceeds the maximum size."}
        end
        set rlo_held_text to ""
        try
            set rlo_held_text to files.read(rlo_hold)
        catch error
            set rlo_held_text to ""
        end
        set rlo_held_owner to nothing
        try
            set rlo_held_owner to json.parse(rlo_held_text)
        catch error
            set rlo_held_owner to nothing
        end
        set rlo_owned to no
        if is_record(rlo_held_owner) and is_text(rlo_held_owner.token) then
            if constant_time_text_equal(rlo_held_owner.token, rlo_token) then
                set rlo_owned to yes
            end
        end
        if rlo_owned is no then
            set rlo_restore to restore_quarantined_path(rlo_repo.lock_path, rlo_hold)
            if rlo_restore.ok is no then
                give back {ok: no, removed: no, message: "Lock changed during release; refusing to remove another owner's lock; " + rlo_restore.message}
            end
            give back {ok: no, removed: no, message: "Lock changed during release; refusing to remove another owner's lock and restored the isolated payload."}
        end
        try
            files.delete(rlo_hold)
        catch error
            give back {ok: no, removed: no, message: "Cannot remove isolated lock: " + rlo_hold}
        end
        give back {ok: yes, removed: yes, message: ""}
    end

    to release_lock(rll_repo, rll_token)
        // Compatibility wrapper that still requires the exact ownership token;
        // unauthenticated lock removal would break mutual exclusion.
        if not lock_token_valid(rll_token) then
            give back {ok: no, removed: no, message: "A valid lock token is required to release a lock safely."}
        end
        give back release_lock_owned(rll_repo, rll_token)
    end

    // ---- cooperative mutation guards ----------------------------------------

    to mutation_begin(mbg_repo)
        set mbg_status to lock_status(mbg_repo, 0)
        if mbg_status.exists is no then
            set mbg_acquired to acquire_lock(mbg_repo)
            if mbg_acquired.ok is no then
                give back {ok: no, owned: no, token: "", message: mbg_acquired.message}
            end
            // Propagate the token on the repo record so nested helpers in the
            // same operation (checkout -> write_index, ref_set -> save_refs)
            // recognize that this process already owns the lease.
            set mbg_repo.write_token to mbg_acquired.token
            give back {ok: yes, owned: yes, token: mbg_acquired.token, message: ""}
        end
        if mbg_status.valid is no then
            give back {ok: no, owned: no, token: "", message: "Repository is locked: " + mbg_repo.lock_path + " (unreadable lock; use 'unlock' to remove it)"}
        end
        // A caller that explicitly presents the exact valid lease token is the
        // current owner (CLI dispatch or a nested API wrapper).
        set mbg_caller to ""
        if is_text(mbg_repo.write_token) then
            set mbg_caller to mbg_repo.write_token
        end
        if lock_token_valid(mbg_caller) and lock_token_valid(mbg_status.token) and constant_time_text_equal(mbg_caller, mbg_status.token) then
            give back {ok: yes, owned: no, token: mbg_status.token, message: ""}
        end
        // Reclaim locks whose owner process is gone, matching acquire_lock.
        // Tokenless/corrupt active locks remain blocked below.
        if mbg_status.stale is yes then
            set mbg_reclaimed to acquire_lock(mbg_repo)
            if mbg_reclaimed.ok is no then
                give back {ok: no, owned: no, token: "", message: mbg_reclaimed.message}
            end
            set mbg_repo.write_token to mbg_reclaimed.token
            give back {ok: yes, owned: yes, token: mbg_reclaimed.token, message: ""}
        end
        if not lock_token_valid(mbg_status.token) then
            give back {ok: no, owned: no, token: "", message: "Repository is locked: " + mbg_repo.lock_path + " (lock has no valid ownership token; use 'unlock' to remove it)"}
        end
        give back {ok: no, owned: no, token: "", message: "Repository is locked: " + mbg_repo.lock_path}
    end

    to mutation_finish(mfn_repo, mfn_guard, mfn_result)
        if mfn_guard.owned is no then
            give back mfn_result
        end
        set mfn_released to release_lock_owned(mfn_repo, mfn_guard.token)
        if mfn_released.ok is no then
            if mfn_result.ok is yes then
                set mfn_result.ok to no
                if mfn_result.message is "" then
                    set mfn_result.message to "Command completed but the repository lock could not be released: " + mfn_released.message
                else
                    set mfn_result.message to mfn_result.message + " (also: lock release failed: " + mfn_released.message + ")"
                end
            else
                set mfn_result.message to mfn_result.message + " (also: lock release failed: " + mfn_released.message + ")"
            end
        end
        give back mfn_result
    end

    // ---- repository lifecycle ----------------------------------------------

    to init_rollback_created(irc_paths)
        set irc_failures to []
        set irc_index to length(irc_paths) - 1
        while irc_index >= 0
            if path_entry_exists(irc_paths[irc_index]) then
                if remove_if_exists(irc_paths[irc_index]) is no then
                    set irc_failures to push(irc_failures, irc_paths[irc_index])
                end
            end
            set irc_index to irc_index - 1
        end
        give back irc_failures
    end

    to init(in_root)
        if not is_text(in_root) then
            give back {ok: no, repo: nothing, created: no, message: "Repository root must be text."}
        end
        if trim(in_root) is "" then
            give back {ok: no, repo: nothing, created: no, message: "Repository root must not be empty."}
        end
        set in_paths to store_paths(in_root)
        set in_safe to metadata_path_safe(in_paths)
        if in_safe.ok is no then
            give back {ok: no, repo: nothing, created: no, message: in_safe.message}
        end
        set in_created to no
        set in_created_paths to []
        set in_entries to [
            {path: in_paths.objects_path, text: "", label: "object database"},
            {path: in_paths.refs_path, text: "[]", label: "refs file"},
            {path: in_paths.head_path, text: DEFAULT_HEAD, label: "HEAD"},
            {path: in_paths.index_path, text: "[]", label: "index"}
        ]
        for each in_entry in in_entries
            // Re-check immediately before each write and publish through the
            // atomic temp+rename helper instead of following an existing link.
            set in_recheck to metadata_path_safe(in_paths)
            if in_recheck.ok is no then
                set in_rolled to init_rollback_created(in_created_paths)
                if length(in_rolled) > 0 then
                    set in_recheck.message to in_recheck.message + " (rollback incomplete for " + join(in_rolled, ", ") + ")"
                end
                give back {ok: no, repo: nothing, created: no, message: in_recheck.message}
            end
            if not path_entry_exists(in_entry.path) then
                set in_written to atomic_write_text(in_entry.path, in_entry.text)
                if in_written.ok is no then
                    set in_rolled to init_rollback_created(in_created_paths)
                    set in_message to "Cannot create " + in_entry.label + ": " + in_written.message
                    if length(in_rolled) > 0 then
                        set in_message to in_message + " (rollback incomplete for " + join(in_rolled, ", ") + ")"
                    end
                    give back {ok: no, repo: nothing, created: no, message: in_message}
                end
                set in_created to yes
                set in_created_paths to push(in_created_paths, in_entry.path)
            end
        end
        give back {ok: yes, repo: in_paths, created: in_created, message: ""}
    end

    to open_repo(opr_root)
        if not is_text(opr_root) then
            give back {ok: no, repo: nothing, message: "Repository root must be text."}
        end
        set opr_paths to store_paths(opr_root)
        if not files.exists(opr_paths.objects_path) then
            give back {ok: no, repo: nothing, message: "Not an app-git repository: " + opr_root}
        end
        set opr_safe to metadata_path_safe(opr_paths)
        if opr_safe.ok is no then
            give back {ok: no, repo: nothing, message: opr_safe.message}
        end
        give back {ok: yes, repo: opr_paths, message: ""}
    end

    to repo_exists(rpe_root)
        if not is_text(rpe_root) then
            give back no
        end
        give back files.exists(store_paths(rpe_root).objects_path)
    end

    // ---- object serialization ----------------------------------------------

    to tree_kind(tkd_mode)
        if tkd_mode is MODE_TREE or tkd_mode is MODE_TREE_ALT then
            give back OBJECT_TREE
        end
        if tkd_mode is MODE_SUBMODULE then
            give back OBJECT_COMMIT
        end
        give back OBJECT_BLOB
    end

    to valid_mode(vmd_mode)
        if not is_text(vmd_mode) then
            give back no
        end
        if vmd_mode is MODE_FILE then
            give back yes
        end
        if vmd_mode is MODE_EXEC then
            give back yes
        end
        if vmd_mode is MODE_LINK then
            give back yes
        end
        if vmd_mode is MODE_TREE or vmd_mode is MODE_TREE_ALT then
            give back yes
        end
        if vmd_mode is MODE_SUBMODULE then
            give back yes
        end
        give back no
    end

    // Decode UTF-8 text into a list of code points. Invalid input (overlong
    // forms, lone continuation bytes, truncated sequences, surrogates and
    // code points above U+10FFFF) is represented by the sentinel -1 so every
    // caller can fail closed instead of validating attacker-chosen bytes as
    // ordinary characters.
    to utf8_code_points(ucp_value)
        set ucp_points to []
        if not is_text(ucp_value) then
            give back ucp_points
        end
        set ucp_bytes to bytes_from_text(ucp_value)
        set ucp_index to 0
        while ucp_index < length(ucp_bytes)
            set ucp_b0 to ucp_bytes[ucp_index]
            if ucp_b0 < 128 then
                set ucp_points to push(ucp_points, ucp_b0)
                set ucp_index to ucp_index + 1
            else
            set ucp_cp to ucp_b0
            set ucp_need to 0
            set ucp_valid to yes
            if ucp_b0 >= 194 and ucp_b0 <= 223 then
                set ucp_cp to ucp_b0 - 192
                set ucp_need to 1
            else if ucp_b0 >= 224 and ucp_b0 <= 239 then
                set ucp_cp to ucp_b0 - 224
                set ucp_need to 2
            else if ucp_b0 >= 240 and ucp_b0 <= 244 then
                set ucp_cp to ucp_b0 - 240
                set ucp_need to 3
            else
                set ucp_valid to no
            end
            if ucp_valid is yes and ucp_need > 0 then
                if ucp_index + ucp_need >= length(ucp_bytes) then
                    set ucp_valid to no
                else
                    set ucp_k to 0
                    while ucp_k < ucp_need and ucp_valid is yes
                        set ucp_cont to ucp_bytes[ucp_index + 1 + ucp_k]
                        if ucp_cont < 128 or ucp_cont > 191 then
                            set ucp_valid to no
                        else
                            set ucp_cp to ucp_cp * 64 + (ucp_cont - 128)
                        end
                        set ucp_k to ucp_k + 1
                    end
                end
            end
            if ucp_valid is yes then
                if ucp_need is 2 and ucp_cp < 2048 then
                    set ucp_valid to no
                end
                if ucp_need is 3 and ucp_cp < 65536 then
                    set ucp_valid to no
                end
                if ucp_cp > 1114111 then
                    set ucp_valid to no
                end
                if ucp_cp >= 55296 and ucp_cp <= 57343 then
                    set ucp_valid to no
                end
            end
            if ucp_valid is no then
                set ucp_points to push(ucp_points, -1)
                set ucp_index to ucp_index + 1
            else
                set ucp_points to push(ucp_points, ucp_cp)
                set ucp_index to ucp_index + 1 + ucp_need
            end
            end
        end
        give back ucp_points
    end

    to has_invalid_utf8(hiu_value)
        if not is_text(hiu_value) then
            give back yes
        end
        // Native regex fast path: pure ASCII is always valid UTF-8.
        if regex.is_match(hiu_value, "^[\\x00-\\x7F]*$") then
            give back no
        end
        for each hiu_cp in utf8_code_points(hiu_value)
            if hiu_cp < 0 then
                give back yes
            end
        end
        give back no
    end

    to codepoint_in_ranges(cir_cp, cir_ranges)
        if not is_number(cir_cp) or not is_list(cir_ranges) then
            give back no
        end
        set cir_high to length(cir_ranges) - 1
        if cir_high < 0 then
            give back no
        end
        // Fast reject for common ASCII/low code points before binary search.
        if cir_cp < cir_ranges[0][0] or cir_cp > cir_ranges[cir_high][1] then
            give back no
        end
        set cir_low to 0
        while cir_low <= cir_high
            set cir_mid to floor((cir_low + cir_high) / 2)
            set cir_pair to cir_ranges[cir_mid]
            if cir_cp < cir_pair[0] then
                set cir_high to cir_mid - 1
            else if cir_cp > cir_pair[1] then
                set cir_low to cir_mid + 1
            else
                give back yes
            end
        end
        give back no
    end

    // Invisible / format characters that have no place in a file name, ref
    // name or HEAD target: C0/C1 controls, soft hyphen, grapheme joiner,
    // bidi marks and isolates, word joiner and the invisible operators,
    // Mongolian/Tag format characters and Unicode fillers.
    to invisible_control_ranges()
        give back INVISIBLE_CONTROL_RANGES
    end

    to has_control_char(hcc_value)
        if not is_text(hcc_value) then
            give back no
        end
        if regex.is_match(hcc_value, "[\\x00-\\x1F\\x7F]") then
            give back yes
        end
        // Strip ASCII in native code so long ASCII messages do not decode
        // byte-by-byte through the interpreter loop.
        set hcc_nonascii to regex.replace(hcc_value, "[\\x00-\\x7F]+", "")
        if hcc_nonascii is "" then
            give back no
        end
        set hcc_ranges to INVISIBLE_CONTROL_RANGES
        for each hcc_cp in utf8_code_points(hcc_nonascii)
            if hcc_cp < 0 then
                give back yes
            end
            if codepoint_in_ranges(hcc_cp, hcc_ranges) then
                give back yes
            end
        end
        give back no
    end

    // Full Unicode Mark (M*) coverage for the scripts a repository is likely
    // to contain. Decomposed (non-NFC) text always contains a mark, so this
    // is the load-bearing check behind the NFC boundary enforcement.
    to combining_mark_ranges()
        give back COMBINING_MARK_RANGES
    end

    to has_combining_mark(hcm_value)
        if not is_text(hcm_value) then
            give back no
        end
        set hcm_nonascii to regex.replace(hcm_value, "[\\x00-\\x7F]+", "")
        if hcm_nonascii is "" then
            give back no
        end
        set hcm_ranges to COMBINING_MARK_RANGES
        for each hcm_cp in utf8_code_points(hcm_nonascii)
            if codepoint_in_ranges(hcm_cp, hcm_ranges) then
                give back yes
            end
        end
        give back no
    end

    // Reject text that is not in NFC. Composed text never contains a combining
    // mark, and decomposed Hangul uses conjoining jamo, so those two families
    // (plus the canonical-equivalence singletons) cover the normalization
    // collisions that alias paths on macOS and Windows.
    to has_non_nfc_char(hnc_value)
        if not is_text(hnc_value) then
            give back no
        end
        set hnc_nonascii to regex.replace(hnc_value, "[\\x00-\\x7F]+", "")
        if hnc_nonascii is "" then
            give back no
        end
        if has_combining_mark(hnc_nonascii) then
            give back yes
        end
        for each hnc_cp in utf8_code_points(hnc_nonascii)
            if hnc_cp >= 4352 and hnc_cp <= 4607 then
                give back yes
            end
            if hnc_cp >= 43360 and hnc_cp <= 43391 then
                give back yes
            end
            if hnc_cp >= 55216 and hnc_cp <= 55243 then
                give back yes
            end
            if hnc_cp is 8486 or hnc_cp is 8490 or hnc_cp is 8491 then
                give back yes
            end
        end
        give back no
    end

    to has_platform_separator(hps_value)
        if not is_text(hps_value) then
            give back no
        end
        if contains(hps_value, "\\") then
            give back yes
        end
        if length(hps_value) >= 2 then
            if text.index_of("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", text.slice(hps_value, 0, 1)) is not nothing then
                if text.slice(hps_value, 1, 1) is ":" then
                    give back yes
                end
            end
        end
        give back no
    end

    // Defined after the Unicode helpers so that the control/combining checks
    // are resolvable at call time (Redblue resolves module functions in
    // declaration order).
    to safe_target_path(stp_repo, stp_target)
        set stp_destination to stp_repo.work_tree
        if stp_target is not nothing then
            if not is_text(stp_target) then
                give back {ok: no, path: "", message: "Checkout target must be non-empty text."}
            end
            if trim(stp_target) is "" then
                give back {ok: no, path: "", message: "Checkout target must be non-empty text."}
            end
            if trim(stp_target) is not stp_target then
                give back {ok: no, path: "", message: "Checkout target must not have leading or trailing whitespace."}
            end
            set stp_destination to stp_target
        end
        if not is_text(stp_destination) then
            give back {ok: no, path: "", message: "Checkout target must be non-empty text."}
        end
        if trim(stp_destination) is "" then
            give back {ok: no, path: "", message: "Checkout target must be non-empty text."}
        end
        if has_control_char(stp_destination) or has_invalid_utf8(stp_destination) then
            give back {ok: no, path: "", message: "Checkout target must not contain control characters or invalid UTF-8."}
        end
        if has_non_nfc_char(stp_destination) or has_platform_separator(stp_destination) then
            give back {ok: no, path: "", message: "Checkout target must not contain combining marks, backslashes or drive prefixes."}
        end
        if text_byte_length(stp_destination) > MAX_TARGET_PATH_BYTES then
            give back {ok: no, path: "", message: "Checkout target exceeds the maximum path length."}
        end
        if starts_with(stp_destination, "/") then
            give back {ok: no, path: "", message: "Checkout target must be a relative path inside the work tree: " + stp_destination}
        end
        // Reject traversal, empty and dot segments, internal metadata names,
        // and over-deep or oversized segments so checkout cannot overwrite
        // repository state or create unrepresentable trees.
        set stp_segments to text.split(stp_destination, "/")
        if length(stp_segments) > MAX_TREE_DEPTH then
            give back {ok: no, path: "", message: "Checkout target exceeds the maximum depth of " + to_text(MAX_TREE_DEPTH) + "."}
        end
        for each stp_seg in stp_segments
            if stp_seg is "" then
                give back {ok: no, path: "", message: "Checkout target must not contain empty path segments: " + stp_destination}
            end
            if stp_seg is "." or stp_seg is ".." then
                give back {ok: no, path: "", message: "Checkout target must not contain '.' or '..' segments: " + stp_destination}
            end
            if text_byte_length(stp_seg) > MAX_TREE_NAME_BYTES then
                give back {ok: no, path: "", message: "Checkout target has a path segment that is too long: " + stp_destination}
            end
            if has_internal_path_name(stp_seg) then
                give back {ok: no, path: "", message: "Checkout target must not include repository metadata names: " + stp_destination}
            end
            if contains(stp_seg, ":") then
                give back {ok: no, path: "", message: "Checkout target segments must not contain ':': " + stp_destination}
            end
            if has_reserved_platform_name(stp_seg) then
                give back {ok: no, path: "", message: "Checkout target has a platform-reserved segment or a trailing dot/space: " + stp_destination}
            end
        end
        give back {ok: yes, path: stp_destination, message: ""}
    end

    to identity_field_valid(ifv_value)
        if not is_text(ifv_value) then
            give back no
        end
        if trim(ifv_value) is "" then
            give back no
        end
        if has_control_char(ifv_value) then
            give back no
        end
        give back yes
    end

    to identity_email_valid(iev_value)
        if not identity_field_valid(iev_value) then
            give back no
        end
        if contains(iev_value, "<") or contains(iev_value, ">") then
            give back no
        end
        give back yes
    end

    to identity_name_valid(inv_value)
        if not identity_field_valid(inv_value) then
            give back no
        end
        if contains(inv_value, "<") or contains(inv_value, ">") then
            give back no
        end
        give back yes
    end

    to format_identity(fid_identity)
        if not is_record(fid_identity) then
            give back "Redblue <redblue@example.invalid> 0 +0000"
        end
        set fid_name to "Redblue"
        set fid_email to "redblue@example.invalid"
        set fid_time to 0
        // Missing fields fall back to the default identity so display helpers
        // can format partial records; present but invalid values are reported
        // instead of being silently replaced with a different identity.
        if fid_identity.name is not nothing then
            if not is_text(fid_identity.name) or not identity_name_valid(fid_identity.name) then
                give back "invalid identity"
            end
            set fid_name to fid_identity.name
        end
        if fid_identity.email is not nothing then
            if not is_text(fid_identity.email) or not identity_email_valid(fid_identity.email) then
                give back "invalid identity"
            end
            set fid_email to fid_identity.email
        end
        if fid_identity.time is not nothing then
            if not is_number(fid_identity.time) then
                give back "invalid identity"
            end
            if (fid_identity.time - fid_identity.time) is not 0 then
                give back "invalid identity"
            end
            if fid_identity.time < 0 or fid_identity.time > MAX_TIMESTAMP then
                give back "invalid identity"
            end
            set fid_time to floor(fid_identity.time)
        end
        give back fid_name + " <" + fid_email + "> " + to_text(fid_time) + " +0000"
    end

    to tree_body(tbd_entries)
        if not is_list(tbd_entries) or length(tbd_entries) > MAX_TREE_ENTRIES then
            give back nothing
        end
        set tbd_text to ""
        for each tbd_entry in tbd_entries
            if not is_record(tbd_entry) then
                give back nothing
            end
            if not is_text(tbd_entry.mode) or not is_text(tbd_entry.id) or not is_text(tbd_entry.name) then
                give back nothing
            end
            set tbd_text to tbd_text + tbd_entry.mode + " " + tree_kind(tbd_entry.mode) + " " + tbd_entry.id + "\t" + tbd_entry.name + "\n"
        end
        give back tbd_text
    end

    to commit_body(cbd_commit)
        if not is_record(cbd_commit) then
            give back nothing
        end
        if not is_text(cbd_commit.tree) or not is_text(cbd_commit.message) then
            give back nothing
        end
        if not is_list(cbd_commit.parents) then
            give back nothing
        end
        if not is_record(cbd_commit.author) or not is_record(cbd_commit.committer) then
            give back nothing
        end
        set cbd_text to "tree " + cbd_commit.tree + "\n"
        for each cbd_parent in cbd_commit.parents
            if not is_text(cbd_parent) then
                give back nothing
            end
            set cbd_text to cbd_text + "parent " + cbd_parent + "\n"
        end
        set cbd_text to cbd_text + "author " + format_identity(cbd_commit.author) + "\n"
        set cbd_text to cbd_text + "committer " + format_identity(cbd_commit.committer) + "\n\n"
        set cbd_text to cbd_text + cbd_commit.message
        give back cbd_text
    end

    to object_body(obd_object)
        if not is_record(obd_object) then
            give back nothing
        end
        if not is_text(obd_object.type) then
            give back nothing
        end
        if obd_object.type is OBJECT_BLOB then
            if not is_text(obd_object.content) then
                give back nothing
            end
            give back obd_object.content
        end
        if obd_object.type is OBJECT_TREE then
            give back tree_body(obd_object.entries)
        end
        if obd_object.type is OBJECT_COMMIT then
            give back commit_body(obd_object)
        end
        give back nothing
    end

    to object_payload(opd_object)
        set opd_body to object_body(opd_object)
        if not is_text(opd_body) then
            give back ""
        end
        if not is_record(opd_object) or not is_text(opd_object.type) then
            give back ""
        end
        give back opd_object.type + " " + to_text(length(bytes_from_text(opd_body))) + "\n" + opd_body
    end

    to object_id(oid_object)
        if not is_record(oid_object) then
            give back ""
        end
        if not is_text(oid_object.type) then
            give back ""
        end
        if oid_object.type is not OBJECT_BLOB and oid_object.type is not OBJECT_TREE and oid_object.type is not OBJECT_COMMIT then
            give back ""
        end
        set oid_body to object_body(oid_object)
        if not is_text(oid_body) then
            give back ""
        end
        // Pre-limit the serialized payload before hashing so an oversized
        // in-memory object cannot consume a hash walk or exceed what the
        // object database will ever accept.
        set oid_payload to oid_object.type + " " + to_text(text_byte_length(oid_body)) + "\n" + oid_body
        if text_byte_length(oid_payload) > MAX_OBJECT_RECORD_BYTES then
            give back ""
        end
        give back hash_sha256(oid_payload)
    end

    to object_size(osz_object)
        set osb_body to object_body(osz_object)
        if not is_text(osb_body) then
            give back 0
        end
        give back length(bytes_from_text(osb_body))
    end

    to object_type(otp_object)
        if not is_record(otp_object) then
            give back ""
        end
        if not is_text(otp_object.type) then
            give back ""
        end
        give back otp_object.type
    end

    // content_hash returns the raw SHA-256 digest of plain text. It is NOT a
    // repository object id: blob/tree/commit ids hash the framed payload
    // "<type> <byte-length>\n<body>" produced by object_payload()/object_id().
    // Use object_id({type: "blob", content: text}) or write_blob().id when a
    // stored object id is required.
    to content_hash(chs_text)
        if not is_text(chs_text) then
            give back ""
        end
        give back hash_sha256(chs_text)
    end

    to object_id_sha256_valid(oiv_id)
        if not is_text(oiv_id) then
            give back no
        end
        set oiv_bytes to bytes_from_text(oiv_id)
        if length(oiv_bytes) is not 64 then
            give back no
        end
        set oiv_index to 0
        while oiv_index < 64
            set oiv_byte to oiv_bytes[oiv_index]
            if not ((oiv_byte >= 48 and oiv_byte <= 57) or (oiv_byte >= 97 and oiv_byte <= 102)) then
                give back no
            end
            set oiv_index to oiv_index + 1
        end
        give back yes
    end

    to tree_entry_valid(tev_entry)
        if not is_record(tev_entry) then
            give back {ok: no, message: "Tree entry must be an object."}
        end
        if not is_text(tev_entry.name) then
            give back {ok: no, message: "Tree entry has no name."}
        end
        if length(bytes_from_text(tev_entry.name)) > MAX_TREE_NAME_BYTES then
            give back {ok: no, message: "Tree entry name is too long."}
        end
        if trim(tev_entry.name) is "" then
            give back {ok: no, message: "Tree entry name must not be empty."}
        end
        if tev_entry.name is "." or tev_entry.name is ".." then
            give back {ok: no, message: "Tree entry name must not be a dot segment."}
        end
        if contains(tev_entry.name, "/") then
            give back {ok: no, message: "Tree entry name must not contain a slash."}
        end
        if has_platform_separator(tev_entry.name) or contains(tev_entry.name, ":") then
            give back {ok: no, message: "Tree entry name must not contain a platform separator or drive prefix."}
        end
        if has_control_char(tev_entry.name) or has_invalid_utf8(tev_entry.name) then
            give back {ok: no, message: "Tree entry name must not contain control characters or invalid UTF-8."}
        end
        if has_non_nfc_char(tev_entry.name) then
            give back {ok: no, message: "Tree entry name must not contain combining marks or non-NFC text."}
        end
        if has_reserved_platform_name(tev_entry.name) then
            give back {ok: no, message: "Tree entry name is reserved or ends with a dot or space on a supported platform."}
        end
        if has_internal_path_name(tev_entry.name) then
            give back {ok: no, message: "Tree entry name is reserved for repository metadata: " + tev_entry.name}
        end
        if is_blank_text(tev_entry.id) then
            give back {ok: no, message: "Tree entry has no object id."}
        end
        if not is_text(tev_entry.id) or length(bytes_from_text(tev_entry.id)) > MAX_OBJECT_ID_BYTES then
            give back {ok: no, message: "Tree entry id is invalid."}
        end
        if not object_id_sha256_valid(tev_entry.id) then
            give back {ok: no, message: "Tree entry id must be a 64-character lowercase SHA-256 hex id."}
        end
        if not valid_mode(tev_entry.mode) then
            give back {ok: no, message: "Tree entry has an invalid mode: " + to_text(tev_entry.mode)}
        end
        give back {ok: yes, message: ""}
    end

    to identity_record_valid(irv_identity, irv_label)
        if not is_record(irv_identity) then
            give back {ok: no, message: irv_label + " must be an object."}
        end
        if not identity_name_valid(irv_identity.name) then
            give back {ok: no, message: irv_label + " name is invalid."}
        end
        if not identity_email_valid(irv_identity.email) then
            give back {ok: no, message: irv_label + " email is invalid."}
        end
        if not is_number(irv_identity.time) then
            give back {ok: no, message: irv_label + " time must be a number."}
        end
        if (irv_identity.time - irv_identity.time) is not 0 then
            give back {ok: no, message: irv_label + " time must be finite."}
        end
        if irv_identity.time < 0 or irv_identity.time > MAX_TIMESTAMP then
            give back {ok: no, message: irv_label + " time is out of range."}
        end
        if floor(irv_identity.time) is not irv_identity.time then
            give back {ok: no, message: irv_label + " time must be a whole number."}
        end
        give back {ok: yes, message: ""}
    end

    to validate_tree_entry_strict(vtes_entry)
        give back tree_entry_valid(vtes_entry)
    end

    // Commit messages may contain readable multi-line text, but terminal
    // escape/control sequences (CSI, OSC, BEL, CR, C1, bidi controls) are
    // rejected so persisted history cannot inject output into a terminal.
    to validate_commit_message_strict(vcms_message)
        if not is_text(vcms_message) then
            give back {ok: no, message: "Commit message must be text."}
        end
        if text_byte_length(vcms_message) > MAX_COMMIT_MESSAGE_BYTES then
            give back {ok: no, message: "Commit message exceeds the maximum size of " + to_text(MAX_COMMIT_MESSAGE_BYTES) + " bytes."}
        end
        if regex.is_match(vcms_message, "[\\x00-\\x08\\x0B-\\x1F\\x7F]") then
            give back {ok: no, message: "Commit message must not contain terminal control characters."}
        end
        set vcms_nonascii to regex.replace(vcms_message, "[\\x00-\\x7F]+", "")
        if vcms_nonascii is "" then
            give back {ok: yes, message: ""}
        end
        set vcms_ranges to INVISIBLE_CONTROL_RANGES
        for each vcms_cp in utf8_code_points(vcms_nonascii)
            if vcms_cp < 0 then
                give back {ok: no, message: "Commit message must be valid UTF-8 text."}
            end
            if vcms_cp is 9 or vcms_cp is 10 then
                // Horizontal tab and line feed are printable layout whitespace.
            else if vcms_cp < 32 then
                give back {ok: no, message: "Commit message must not contain terminal control characters."}
            else if codepoint_in_ranges(vcms_cp, vcms_ranges) then
                give back {ok: no, message: "Commit message must not contain terminal control characters."}
            end
        end
        give back {ok: yes, message: ""}
    end

    to object_valid(ovd_object)
        if not is_record(ovd_object) then
            give back {ok: no, message: "Object must be an object."}
        end
        if not is_text(ovd_object.type) then
            give back {ok: no, message: "Object has no type."}
        end
        if ovd_object.type is OBJECT_BLOB then
            if not is_text(ovd_object.content) then
                give back {ok: no, message: "Blob content must be text."}
            end
            give back {ok: yes, message: ""}
        end
        if ovd_object.type is OBJECT_TREE then
            if not is_list(ovd_object.entries) then
                give back {ok: no, message: "Tree entries must be a list."}
            end
            if length(ovd_object.entries) > MAX_TREE_ENTRIES then
                give back {ok: no, message: "Tree has too many entries."}
            end
            set ovd_names to lookup_new()
            set ovd_keys to lookup_new()
            for each ovd_entry in ovd_object.entries
                set ovd_checked to validate_tree_entry_strict(ovd_entry)
                if ovd_checked.ok is no then
                    give back ovd_checked
                end
                if lookup_has(ovd_names, ovd_entry.name) then
                    give back {ok: no, message: "Tree has a duplicate name: " + ovd_entry.name}
                end
                set ovd_key to path_collision_key(ovd_entry.name)
                if lookup_has(ovd_keys, ovd_key) then
                    give back {ok: no, message: "Tree has a case-insensitive name collision: " + ovd_entry.name}
                end
                set ovd_names to lookup_add(ovd_names, ovd_entry.name)
                set ovd_keys to lookup_add(ovd_keys, ovd_key)
            end
            give back {ok: yes, message: ""}
        end
        if ovd_object.type is OBJECT_COMMIT then
            if is_blank_text(ovd_object.tree) then
                give back {ok: no, message: "Commit has no tree."}
            end
            if not is_text(ovd_object.tree) or has_control_char(ovd_object.tree) then
                give back {ok: no, message: "Commit tree id is invalid."}
            end
            if text_byte_length(ovd_object.tree) > MAX_OBJECT_ID_BYTES then
                give back {ok: no, message: "Commit tree id is too long."}
            end
            if not object_id_sha256_valid(ovd_object.tree) then
                give back {ok: no, message: "Commit tree id must be a 64-character lowercase SHA-256 hex id."}
            end
            if not is_list(ovd_object.parents) then
                give back {ok: no, message: "Commit parents must be a list."}
            end
            for each ovd_parent in ovd_object.parents
                if is_blank_text(ovd_parent) then
                    give back {ok: no, message: "Commit parent must be a non-empty id."}
                end
                if not is_text(ovd_parent) or has_control_char(ovd_parent) then
                    give back {ok: no, message: "Commit parent id is invalid."}
                end
                if text_byte_length(ovd_parent) > MAX_OBJECT_ID_BYTES then
                    give back {ok: no, message: "Commit parent id is too long."}
                end
                if not object_id_sha256_valid(ovd_parent) then
                    give back {ok: no, message: "Commit parent id must be a 64-character lowercase SHA-256 hex id."}
                end
            end
            set ovd_author_valid to identity_record_valid(ovd_object.author, "Commit author")
            if ovd_author_valid.ok is no then
                give back ovd_author_valid
            end
            set ovd_committer_valid to identity_record_valid(ovd_object.committer, "Commit committer")
            if ovd_committer_valid.ok is no then
                give back ovd_committer_valid
            end
            set ovd_message_valid to validate_commit_message_strict(ovd_object.message)
            if ovd_message_valid.ok is no then
                give back ovd_message_valid
            end
            give back {ok: yes, message: ""}
        end
        give back {ok: no, message: "Unknown object type: " + to_text(ovd_object.type)}
    end

    to ref_name_safe(rns_name)
        if not is_text(rns_name) or is_blank_text(rns_name) then
            give back no
        end
        if text_byte_length(rns_name) > MAX_REF_NAME_BYTES then
            give back no
        end
        if trim(rns_name) is not rns_name then
            give back no
        end
        if has_control_char(rns_name) or has_invalid_utf8(rns_name) then
            give back no
        end
        if has_non_nfc_char(rns_name) then
            give back no
        end
        if contains(rns_name, " ") or contains(rns_name, "~") or contains(rns_name, "^") then
            give back no
        end
        if contains(rns_name, ":") or contains(rns_name, "?") or contains(rns_name, "*") then
            give back no
        end
        if contains(rns_name, "\\") or contains(rns_name, "[") or contains(rns_name, "@{") then
            give back no
        end
        if contains(rns_name, "..") then
            give back no
        end
        if ends_with(rns_name, ".") then
            give back no
        end
        if ends_with(rns_name, "/") or contains(rns_name, "//") then
            give back no
        end
        for each rns_part in text.split(rns_name, "/")
            if rns_part is "" or rns_part is "." or rns_part is ".." then
                give back no
            end
            if starts_with(rns_part, ".") then
                give back no
            end
            if ends_with(rns_part, ".lock") then
                give back no
            end
        end
        give back yes
    end

    to valid_ref_name(vrn_name)
        if not ref_name_safe(vrn_name) then
            give back no
        end
        if not starts_with(vrn_name, "refs/") then
            give back no
        end
        give back yes
    end

    to validate_ref_name_strict(vrns_name)
        if not is_text(vrns_name) or is_blank_text(vrns_name) then
            give back {ok: no, name: "", message: "Ref name must be non-empty text."}
        end
        if text_byte_length(vrns_name) > MAX_REF_NAME_BYTES then
            give back {ok: no, name: "", message: "Ref name is too long."}
        end
        if trim(vrns_name) is not vrns_name then
            give back {ok: no, name: "", message: "Ref name must not have surrounding whitespace."}
        end
        if has_control_char(vrns_name) or has_invalid_utf8(vrns_name) or has_non_nfc_char(vrns_name) then
            give back {ok: no, name: "", message: "Ref name contains invalid characters."}
        end
        if not valid_ref_name(vrns_name) then
            give back {ok: no, name: "", message: "Invalid ref name: " + vrns_name}
        end
        give back {ok: yes, name: vrns_name, message: ""}
    end

    to validate_ref_id_strict(vrid_id)
        if not is_text(vrid_id) or is_blank_text(vrid_id) then
            give back {ok: no, id: "", message: "Ref id must be non-empty text."}
        end
        if text_byte_length(vrid_id) > MAX_OBJECT_ID_BYTES then
            give back {ok: no, id: "", message: "Ref id is too long."}
        end
        if has_control_char(vrid_id) or has_combining_mark(vrid_id) or has_invalid_utf8(vrid_id) then
            give back {ok: no, id: "", message: "Ref id must be non-empty text without control characters."}
        end
        give back {ok: yes, id: vrid_id, message: ""}
    end

    to validate_head_target_strict(vhts_target)
        if not is_text(vhts_target) then
            give back {ok: no, head: "", is_ref: no, message: "HEAD target must be text."}
        end
        if is_blank_text(vhts_target) then
            give back {ok: no, head: "", is_ref: no, message: "HEAD target must be non-empty text."}
        end
        if trim(vhts_target) is not vhts_target then
            give back {ok: no, head: "", is_ref: no, message: "HEAD target must not have surrounding whitespace."}
        end
        if text_byte_length(vhts_target) > MAX_REF_NAME_BYTES then
            give back {ok: no, head: "", is_ref: no, message: "HEAD target is too long."}
        end
        if has_control_char(vhts_target) or has_invalid_utf8(vhts_target) or has_non_nfc_char(vhts_target) then
            give back {ok: no, head: "", is_ref: no, message: "HEAD target must not contain control characters or non-NFC text."}
        end
        if starts_with(vhts_target, "refs/") then
            set vhts_ref to validate_ref_name_strict(vhts_target)
            if vhts_ref.ok is no then
                give back {ok: no, head: "", is_ref: no, message: "HEAD metadata has an invalid ref name: " + vhts_target}
            end
            give back {ok: yes, head: vhts_target, is_ref: yes, message: ""}
        end
        if contains(vhts_target, " ") or contains(vhts_target, "\t") or contains(vhts_target, "\\") then
            give back {ok: no, head: "", is_ref: no, message: "Detached HEAD target must not contain whitespace or backslashes."}
        end
        if contains(vhts_target, "/") or contains(vhts_target, ":") then
            give back {ok: no, head: "", is_ref: no, message: "Detached HEAD target is invalid: " + vhts_target}
        end
        give back {ok: yes, head: vhts_target, is_ref: no, message: ""}
    end

    to valid_relative_path(vrp_path)
        if is_blank_text(vrp_path) then
            give back {ok: no, parts: [], message: "path must be non-empty text."}
        end
        if text_byte_length(vrp_path) > MAX_TARGET_PATH_BYTES then
            give back {ok: no, parts: [], message: "path exceeds the maximum length of " + to_text(MAX_TARGET_PATH_BYTES) + " bytes."}
        end
        if has_control_char(vrp_path) or has_invalid_utf8(vrp_path) then
            give back {ok: no, parts: [], message: "path must not contain control characters or invalid UTF-8."}
        end
        if has_non_nfc_char(vrp_path) then
            give back {ok: no, parts: [], message: "path must not contain combining marks."}
        end
        if has_platform_separator(vrp_path) then
            give back {ok: no, parts: [], message: "path must not contain a platform separator or drive prefix: " + vrp_path}
        end
        if starts_with(vrp_path, "/") or ends_with(vrp_path, "/") then
            give back {ok: no, parts: [], message: "path must not start or end with a slash: " + vrp_path}
        end
        set vrp_parts to text.split(vrp_path, "/")
        if length(vrp_parts) > MAX_TREE_DEPTH then
            give back {ok: no, parts: [], message: "path exceeds the maximum depth of " + to_text(MAX_TREE_DEPTH) + "."}
        end
        for each vrp_part in vrp_parts
            if vrp_part is "" then
                give back {ok: no, parts: [], message: "path has an empty segment: " + vrp_path}
            end
            if vrp_part is "." or vrp_part is ".." then
                give back {ok: no, parts: [], message: "path has a dot segment: " + vrp_path}
            end
            if text_byte_length(vrp_part) > MAX_TREE_NAME_BYTES then
                give back {ok: no, parts: [], message: "path segment is too long: " + vrp_path}
            end
            // Match tree_entry_valid so an index path can always be materialized
            // as a tree: colons are invalid on Windows and rejected in trees.
            if contains(vrp_part, ":") then
                give back {ok: no, parts: [], message: "path segment must not contain ':': " + vrp_path}
            end
            if has_reserved_platform_name(vrp_part) then
                give back {ok: no, parts: [], message: "path has a platform-reserved segment or a trailing dot/space: " + vrp_path}
            end
            if has_internal_path_name(vrp_part) then
                give back {ok: no, parts: [], message: "path has a segment reserved for repository metadata: " + vrp_path}
            end
        end
        give back {ok: yes, parts: vrp_parts, message: ""}
    end

    to normalize_tree_entry(nte_entry)
        if not is_record(nte_entry) then
            give back {ok: no, entry: nothing, message: "Tree entry must be an object."}
        end
        set nte_mode to MODE_FILE
        if is_text(nte_entry.mode) then
            set nte_mode to nte_entry.mode
        end
        set nte_normalized to {mode: nte_mode, name: nte_entry.name, id: nte_entry.id}
        set nte_checked to validate_tree_entry_strict(nte_normalized)
        if nte_checked.ok is no then
            give back {ok: no, entry: nothing, message: nte_checked.message}
        end
        give back {ok: yes, entry: nte_normalized, message: ""}
    end

    to parse_object_line(pol_line)
        if trim(pol_line) is "" then
            give back {ok: no, id: "", obj: nothing, message: "blank object line"}
        end
        set pol_separator to text.index_of(pol_line, " ")
        if pol_separator is nothing then
            give back {ok: no, id: "", obj: nothing, message: "object line has no separator"}
        end
        if pol_separator is 0 then
            give back {ok: no, id: "", obj: nothing, message: "object line has an empty id"}
        end
        set pol_id to text.slice(pol_line, 0, pol_separator)
        set pol_json to text.slice(pol_line, pol_separator + 1, length(pol_line) - pol_separator - 1)
        set pol_object to nothing
        try
            set pol_object to json.parse(pol_json)
        catch error
            give back {ok: no, id: "", obj: nothing, message: "object line is not valid JSON"}
        end
        set pol_checked to object_valid(pol_object)
        if pol_checked.ok is no then
            give back {ok: no, id: "", obj: nothing, message: pol_checked.message}
        end
        if object_id(pol_object) is not pol_id then
            give back {ok: no, id: "", obj: nothing, message: "object id does not match its content"}
        end
        give back {ok: yes, id: pol_id, obj: pol_object, message: ""}
    end

    to write_object_index_state(wois_repo, wois_ids, wois_length, wois_offsets)
        // Append-only text index: "<id> <offset> <length>" per object.
        // Offsets/lengths are UTF-8 byte offsets into the object database so
        // lookups remain correct after multibyte records. Validate offsets
        // strictly before persisting anything; malformed or non-monotonic
        // input fails closed instead of being clamped into a corrupt index.
        set wois_lines to []
        set wois_has_offsets to no
        if not is_list(wois_ids) or not is_list(wois_offsets) then
            give back {ok: no, ids: [], message: "Object index ids and offsets must be lists."}
        end
        if length(wois_offsets) > 0 then
            if length(wois_offsets) is not length(wois_ids) or length(wois_ids) is 0 then
                give back {ok: no, ids: wois_ids, message: "Object index offsets must match the id list."}
            end
            if not is_number(wois_length) or floor(wois_length) is not wois_length or wois_length < 0 or wois_length > 9007199254740991 then
                give back {ok: no, ids: wois_ids, message: "Object index length must be a non-negative whole number."}
            end
            set wois_has_offsets to yes
            set wois_prev to -1
            set wois_check to 0
            while wois_check < length(wois_ids)
                set wois_offset to wois_offsets[wois_check]
                if not is_number(wois_offset) or floor(wois_offset) is not wois_offset or wois_offset < 0 or wois_offset > 9007199254740991 then
                    give back {ok: no, ids: wois_ids, message: "Object index offset must be a non-negative whole number."}
                end
                if wois_offset <= wois_prev then
                    give back {ok: no, ids: wois_ids, message: "Object index offsets must be strictly increasing."}
                end
                if wois_offset >= wois_length then
                    give back {ok: no, ids: wois_ids, message: "Object index offset is outside the object database."}
                end
                if wois_prev >= 0 then
                    set wois_gap to wois_offset - wois_prev
                    if wois_gap <= 0 or wois_gap > MAX_OBJECT_RECORD_BYTES then
                        give back {ok: no, ids: wois_ids, message: "Object index record length is out of range."}
                    end
                end
                set wois_prev to wois_offset
                set wois_check to wois_check + 1
            end
            set wois_last_len to wois_length - wois_prev
            if wois_last_len <= 0 or wois_last_len > MAX_OBJECT_RECORD_BYTES then
                give back {ok: no, ids: wois_ids, message: "Object index final record length is out of range."}
            end
        end
        set wois_pos to 0
        while wois_pos < length(wois_ids)
            if wois_has_offsets is yes then
                set wois_record_len to wois_length - wois_offsets[wois_pos]
                if wois_pos + 1 < length(wois_ids) then
                    set wois_record_len to wois_offsets[wois_pos + 1] - wois_offsets[wois_pos]
                end
                set wois_lines to push(wois_lines, wois_ids[wois_pos] + " " + to_text(wois_offsets[wois_pos]) + " " + to_text(wois_record_len))
            else
                set wois_lines to push(wois_lines, wois_ids[wois_pos])
            end
            set wois_pos to wois_pos + 1
        end
        set wois_text to ""
        if length(wois_lines) > 0 then
            set wois_text to join(wois_lines, "\n") + "\n"
        end
        set wois_written to atomic_write_text(wois_repo.object_index_path, wois_text)
        if wois_written.ok is no then
            give back {ok: no, ids: wois_ids, message: wois_written.message}
        end
        give back {ok: yes, ids: wois_ids, message: ""}
    end

    to object_db_layout(odl_raw)
        // Walk the raw database once and return absolute UTF-8 byte
        // offsets/lengths for every parseable record, in file order. Used to
        // rebuild a complete index without guessing.
        set odl_ids to []
        set odl_offsets to []
        set odl_lengths to []
        if not is_text(odl_raw) or odl_raw is "" then
            give back {ids: odl_ids, offsets: odl_offsets, lengths: odl_lengths}
        end
        set odl_parts to text.split(odl_raw, "\n")
        set odl_cursor to 0
        set odl_index to 0
        while odl_index < length(odl_parts)
            set odl_line to odl_parts[odl_index]
            set odl_line_bytes to text_byte_length(odl_line)
            if trim(odl_line) is not "" then
                set odl_parsed to parse_object_line(odl_line)
                if odl_parsed.ok is yes then
                    set odl_ids to push(odl_ids, odl_parsed.id)
                    set odl_offsets to push(odl_offsets, odl_cursor)
                    if odl_index + 1 < length(odl_parts) then
                        set odl_lengths to push(odl_lengths, odl_line_bytes + 1)
                    else
                        set odl_lengths to push(odl_lengths, odl_line_bytes)
                    end
                end
            end
            if odl_index + 1 < length(odl_parts) then
                set odl_cursor to odl_cursor + odl_line_bytes + 1
            end
            set odl_index to odl_index + 1
        end
        give back {ids: odl_ids, offsets: odl_offsets, lengths: odl_lengths}
    end

    to write_object_index(woi_repo, woi_ids)
        // Rebuild a complete index when the object database is available so
        // readers keep using offset lookups; otherwise fall back to a plain id
        // list that still lets the reader validate and scan.
        set woi_raw to ""
        if files.exists(woi_repo.objects_path) and not path_appears_symlink(woi_repo.objects_path, nothing) then
            if path_text_size_bounded(woi_repo.objects_path, MAX_OBJECT_DB_BYTES) is no then
                give back {ok: no, ids: woi_ids, message: "Object database exceeds the maximum size."}
            end
            try
                set woi_raw to files.read(woi_repo.objects_path)
            catch error
                set woi_raw to ""
            end
        end
        if text_byte_length(woi_raw) > MAX_OBJECT_DB_BYTES then
            give back {ok: no, ids: woi_ids, message: "Object database exceeds the maximum size."}
        end
        set woi_layout to object_db_layout(woi_raw)
        set woi_matches to no
        if length(woi_layout.ids) is length(woi_ids) and length(woi_ids) > 0 then
            set woi_matches to yes
            set woi_index to 0
            while woi_index < length(woi_ids)
                if woi_layout.ids[woi_index] is not woi_ids[woi_index] then
                    set woi_matches to no
                end
                set woi_index to woi_index + 1
            end
        end
        if woi_matches is yes then
            give back write_object_index_state(woi_repo, woi_ids, text_byte_length(woi_raw), woi_layout.offsets)
        end
        give back write_object_index_state(woi_repo, woi_ids, 0, [])
    end

    to parse_uint_text(put_text)
        if not is_text(put_text) then
            give back nothing
        end
        if put_text is "" then
            give back nothing
        end
        // Canonical non-negative decimal integer only. Using builtins plus a
        // round-trip check avoids a per-character interpreter loop while still
        // rejecting signs, whitespace, exponents, leading zeros and junk.
        set put_value to nothing
        try
            set put_value to to_number(put_text)
        catch error
            give back nothing
        end
        if not is_number(put_value) or put_value < 0 or put_value > 9007199254740991 then
            give back nothing
        end
        if (put_value - put_value) is not 0 then
            give back nothing
        end
        if floor(put_value) is not put_value then
            give back nothing
        end
        if to_text(put_value) is not put_text then
            give back nothing
        end
        give back put_value
    end

    to read_object_index(roi_repo)
        if not files.exists(roi_repo.object_index_path) then
            give back {ok: yes, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: no, message: ""}
        end
        if path_appears_symlink(roi_repo.object_index_path, nothing) then
            give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: no, message: "Object index is a symlink."}
        end
        if path_text_size_bounded(roi_repo.object_index_path, MAX_OBJECT_DB_BYTES) is no then
            give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: no, message: "Object index is too large."}
        end
        set roi_raw to ""
        try
            set roi_raw to files.read(roi_repo.object_index_path)
        catch error of Error roi_problem
            give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: no, message: "Cannot read object index: " + roi_problem.message}
        end
        if text_byte_length(roi_raw) > MAX_OBJECT_DB_BYTES then
            give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: no, message: "Object index is too large."}
        end
        set roi_ends_newline to no
        if ends_with(roi_raw, "\n") then
            set roi_ends_newline to yes
        end
        set roi_text to trim(roi_raw)
        if roi_text is "" then
            give back {ok: yes, ids: [], present: yes, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: ""}
        end
        set roi_ids to []
        set roi_offsets to []
        set roi_lengths to []
        set roi_length to 0
        set roi_has_length to no
        set roi_has_offsets to no
        if starts_with(roi_text, "[") or starts_with(roi_text, "{") then
            set roi_parsed to nothing
            try
                set roi_parsed to json.parse(roi_text)
            catch error
                give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index is not valid JSON."}
            end
            set roi_ids_value to roi_parsed
            set roi_json_offsets to []
            if is_record(roi_parsed) then
                if is_number(roi_parsed.length) and roi_parsed.length >= 0 and floor(roi_parsed.length) is roi_parsed.length then
                    set roi_length to roi_parsed.length
                    set roi_has_length to yes
                end
                if is_list(roi_parsed.offsets) then
                    set roi_json_offsets to roi_parsed.offsets
                end
                set roi_ids_value to roi_parsed.ids
            end
            if not is_list(roi_ids_value) then
                give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index must hold a list."}
            end
            if length(roi_ids_value) > MAX_OBJECT_RECORDS then
                give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index has too many entries."}
            end
            for each roi_id in roi_ids_value
                if not is_text(roi_id) or is_blank_text(roi_id) or has_control_char(roi_id) then
                    give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index has an invalid id."}
                end
            end
            if length(roi_json_offsets) is length(roi_ids_value) and length(roi_json_offsets) > 0 then
                set roi_offsets_ok to yes
                for each roi_offset in roi_json_offsets
                    if not is_number(roi_offset) or roi_offset < 0 or floor(roi_offset) is not roi_offset then
                        set roi_offsets_ok to no
                    end
                end
                if roi_offsets_ok is yes then
                    set roi_offsets to roi_json_offsets
                    set roi_has_offsets to yes
                end
            end
            set roi_ids to roi_ids_value
        else
            set roi_line_count to 0
            set roi_has_plain to no
            for each roi_line_raw in text.split(roi_text, "\n")
                set roi_line to trim(roi_line_raw)
                if roi_line is not "" then
                    set roi_line_count to roi_line_count + 1
                    if roi_line_count > MAX_OBJECT_RECORDS then
                        give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index has too many entries."}
                    end
                    set roi_space1 to text.index_of(roi_line, " ")
                    if roi_space1 is nothing then
                        if is_blank_text(roi_line) or has_control_char(roi_line) then
                            give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index has an invalid id."}
                        end
                        set roi_ids to push(roi_ids, roi_line)
                        set roi_has_plain to yes
                    else
                        set roi_id to text.slice(roi_line, 0, roi_space1)
                        if is_blank_text(roi_id) or has_control_char(roi_id) then
                            give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index has an invalid id."}
                        end
                        set roi_rest to text.slice(roi_line, roi_space1 + 1, length(roi_line) - roi_space1 - 1)
                        set roi_space2 to text.index_of(roi_rest, " ")
                        set roi_offset_text to roi_rest
                        set roi_len_text to ""
                        if roi_space2 is not nothing then
                            set roi_offset_text to text.slice(roi_rest, 0, roi_space2)
                            set roi_len_text to text.slice(roi_rest, roi_space2 + 1, length(roi_rest) - roi_space2 - 1)
                        end
                        set roi_offset to parse_uint_text(roi_offset_text)
                        if roi_offset is nothing then
                            give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index has an invalid offset."}
                        end
                        set roi_record_len to 0
                        if roi_len_text is not "" then
                            set roi_len_val to parse_uint_text(roi_len_text)
                            if roi_len_val is nothing then
                                give back {ok: no, ids: [], present: no, length: 0, has_length: no, offsets: [], lengths: [], has_offsets: no, ends_newline: roi_ends_newline, message: "Object index has an invalid length."}
                            end
                            set roi_record_len to roi_len_val
                        end
                        set roi_ids to push(roi_ids, roi_id)
                        set roi_offsets to push(roi_offsets, roi_offset)
                        set roi_lengths to push(roi_lengths, roi_record_len)
                    end
                end
            end
            if length(roi_ids) is 0 then
                set roi_has_offsets to no
            else if roi_has_plain is yes then
                // Plain id-only fallback index: the ids are validated but
                // there are no offset or record-length hints to trust.
                set roi_has_offsets to no
                set roi_offsets to []
                set roi_lengths to []
            else
                set roi_has_offsets to yes
                set roi_last_pos to length(roi_ids) - 1
                if roi_lengths[roi_last_pos] > 0 then
                    set roi_length to roi_offsets[roi_last_pos] + roi_lengths[roi_last_pos]
                    set roi_has_length to yes
                end
            end
        end
        give back {ok: yes, ids: roi_ids, present: yes, length: roi_length, has_length: roi_has_length, offsets: roi_offsets, lengths: roi_lengths, has_offsets: roi_has_offsets, ends_newline: roi_ends_newline, message: ""}
    end

    to object_db_from_text(odft_raw)
        set odft_records to []
        set odft_ids to []
        set odft_offsets to []
        set odft_lengths to []
        set odft_seen to lookup_new()
        set odft_errors to []
        set odft_count to 0
        set odft_cursor to 0
        set odft_parts to text.split(odft_raw, "\n")
        set odft_index to 0
        while odft_index < length(odft_parts)
            set odft_line to odft_parts[odft_index]
            set odft_line_bytes to text_byte_length(odft_line)
            if trim(odft_line) is not "" then
                set odft_count to odft_count + 1
                if odft_count > MAX_OBJECT_RECORDS then
                    give back {ok: no, records: [], ids: [], text: odft_raw, errors: odft_errors, offsets: [], lengths: [], message: "Object database has too many records."}
                end
                if text_byte_length(odft_line) > MAX_OBJECT_RECORD_BYTES then
                    set odft_errors to push(odft_errors, "Corrupt object database: object record is too large.")
                else
                    set odft_parsed to parse_object_line(odft_line)
                    if odft_parsed.ok is no then
                        set odft_errors to push(odft_errors, "Corrupt object database: " + odft_parsed.message)
                    else if lookup_has(odft_seen, odft_parsed.id) then
                        set odft_errors to push(odft_errors, "Duplicate object record: " + odft_parsed.id)
                    else
                        set odft_seen to lookup_add(odft_seen, odft_parsed.id)
                        set odft_ids to push(odft_ids, odft_parsed.id)
                        set odft_offsets to push(odft_offsets, odft_cursor)
                        if odft_index + 1 < length(odft_parts) then
                            set odft_lengths to push(odft_lengths, odft_line_bytes + 1)
                        else
                            set odft_lengths to push(odft_lengths, odft_line_bytes)
                        end
                        set odft_records to push(odft_records, {id: odft_parsed.id, obj: odft_parsed.obj, ok: odft_parsed.ok})
                    end
                end
            end
            if odft_index + 1 < length(odft_parts) then
                set odft_cursor to odft_cursor + odft_line_bytes + 1
            end
            set odft_index to odft_index + 1
        end
        give back {ok: yes, records: odft_records, ids: odft_ids, text: odft_raw, errors: odft_errors, offsets: odft_offsets, lengths: odft_lengths, message: ""}
    end

    to read_object_db_lenient(rdb_repo)
        if not files.exists(rdb_repo.objects_path) then
            give back {ok: yes, records: [], ids: [], text: "", errors: [], offsets: [], lengths: [], message: ""}
        end
        if path_text_size_bounded(rdb_repo.objects_path, MAX_OBJECT_DB_BYTES) is no then
            give back {ok: no, records: [], ids: [], text: "", errors: [], offsets: [], lengths: [], message: "Object database exceeds the maximum size."}
        end
        set rdb_raw to ""
        try
            set rdb_raw to files.read(rdb_repo.objects_path)
        catch error of Error rdb_problem
            give back {ok: no, records: [], ids: [], text: "", errors: [], offsets: [], lengths: [], message: "Cannot read object database: " + rdb_problem.message}
        end
        if text_byte_length(rdb_raw) > MAX_OBJECT_DB_BYTES then
            give back {ok: no, records: [], ids: [], text: "", errors: [], offsets: [], lengths: [], message: "Object database exceeds the maximum size."}
        end
        set rdb_parsed to object_db_from_text(rdb_raw)
        if rdb_parsed.ok is no then
            give back {ok: no, records: [], ids: [], text: rdb_raw, errors: rdb_parsed.errors, offsets: [], lengths: [], message: rdb_parsed.message}
        end
        give back {ok: yes, records: rdb_parsed.records, ids: rdb_parsed.ids, text: rdb_raw, errors: rdb_parsed.errors, offsets: rdb_parsed.offsets, lengths: rdb_parsed.lengths, message: ""}
    end

    to read_object_db(rdb_repo)
        set rdb_lenient to read_object_db_lenient(rdb_repo)
        if rdb_lenient.ok is no then
            give back {ok: no, records: [], ids: [], text: "", message: rdb_lenient.message}
        end
        if length(rdb_lenient.errors) > 0 then
            give back {ok: no, records: [], ids: [], text: rdb_lenient.text, message: rdb_lenient.errors[0]}
        end
        give back {ok: yes, records: rdb_lenient.records, ids: rdb_lenient.ids, text: rdb_lenient.text, message: ""}
    end

    to find_object_record(for_repo, for_id, for_strict)
        if not files.exists(for_repo.objects_path) then
            give back {ok: no, id: for_id, obj: nothing, message: "Object not found: " + for_id}
        end
        if path_text_size_bounded(for_repo.objects_path, MAX_OBJECT_DB_BYTES) is no then
            give back {ok: no, id: for_id, obj: nothing, message: "Object database exceeds the maximum size."}
        end
        set for_raw to ""
        try
            set for_raw to files.read(for_repo.objects_path)
        catch error of Error for_problem
            give back {ok: no, id: for_id, obj: nothing, message: "Cannot read object database: " + for_problem.message}
        end
        if text_byte_length(for_raw) > MAX_OBJECT_DB_BYTES then
            give back {ok: no, id: for_id, obj: nothing, message: "Object database exceeds the maximum size."}
        end
        set for_seen to lookup_new()
        set for_count to 0
        for each for_line in text.split(for_raw, "\n")
            if trim(for_line) is not "" then
                set for_count to for_count + 1
                if for_count > MAX_OBJECT_RECORDS then
                    give back {ok: no, id: for_id, obj: nothing, message: "Object database has too many records."}
                end
                if text_byte_length(for_line) > MAX_OBJECT_RECORD_BYTES then
                    if for_strict is yes then
                        give back {ok: no, id: for_id, obj: nothing, message: "Corrupt object database: object record is too large."}
                    end
                else
                    set for_parsed to parse_object_line(for_line)
                    if for_parsed.ok is no then
                        set for_line_sep to text.index_of(for_line, " ")
                        set for_line_id to ""
                        if for_line_sep is not nothing and for_line_sep > 0 then
                            set for_line_id to text.slice(for_line, 0, for_line_sep)
                        end
                        if for_strict is yes or for_line_id is for_id then
                            give back {ok: no, id: for_id, obj: nothing, message: "Corrupt object database: " + for_parsed.message}
                        end
                    else if lookup_has(for_seen, for_parsed.id) then
                        if for_strict is yes or for_parsed.id is for_id then
                            give back {ok: no, id: for_id, obj: nothing, message: "Duplicate object record: " + for_parsed.id}
                        end
                    else
                        set for_seen to lookup_add(for_seen, for_parsed.id)
                        if for_parsed.id is for_id then
                            give back {ok: yes, id: for_id, obj: for_parsed.obj, message: ""}
                        end
                    end
                end
            end
        end
        give back {ok: no, id: for_id, obj: nothing, message: "Object not found: " + for_id}
    end

    to lookup_object_indexed(lui_repo, lui_id, lui_strict)
        set lui_index to read_object_index(lui_repo)
        if lui_index.ok is yes and lui_index.present is yes then
            set lui_raw to ""
            set lui_usable to yes
            if files.exists(lui_repo.objects_path) then
                if path_text_size_bounded(lui_repo.objects_path, MAX_OBJECT_DB_BYTES) is no then
                    give back {ok: no, id: lui_id, obj: nothing, message: "Object database exceeds the maximum size."}
                end
                try
                    set lui_raw to files.read(lui_repo.objects_path)
                catch error of Error lui_problem
                    give back {ok: no, id: lui_id, obj: nothing, message: "Cannot read object database: " + lui_problem.message}
                end
            end
            if text_byte_length(lui_raw) > MAX_OBJECT_DB_BYTES then
                give back {ok: no, id: lui_id, obj: nothing, message: "Object database exceeds the maximum size."}
            end
            if lui_index.has_length is yes then
                if lui_index.length is not text_byte_length(lui_raw) then
                    set lui_usable to no
                end
            else
                set lui_usable to no
            end
            if lui_usable is yes then
                if lui_index.has_offsets is yes then
                    set lui_pos to 0
                    while lui_pos < length(lui_index.ids)
                        if lui_index.ids[lui_pos] is lui_id then
                            set lui_offset to lui_index.offsets[lui_pos]
                            if lui_offset >= 0 and lui_offset < text_byte_length(lui_raw) then
                                set lui_rest to text_byte_slice_from(lui_raw, lui_offset)
                                set lui_nl to text.index_of(lui_rest, "\n")
                                set lui_line to lui_rest
                                if lui_nl is not nothing then
                                    set lui_line to text.slice(lui_rest, 0, lui_nl)
                                end
                                if trim(lui_line) is not "" and text_byte_length(lui_line) <= MAX_OBJECT_RECORD_BYTES then
                                    set lui_parsed to parse_object_line(lui_line)
                                    if lui_parsed.ok is yes and lui_parsed.id is lui_id then
                                        give back {ok: yes, id: lui_id, obj: lui_parsed.obj, message: ""}
                                    end
                                end
                            end
                            // Stale or corrupt index entry: fall back to a full scan.
                            give back find_object_record(lui_repo, lui_id, lui_strict)
                        end
                        set lui_pos to lui_pos + 1
                    end
                    give back find_object_record(lui_repo, lui_id, lui_strict)
                end
                // No offsets recorded: use only the validated negative cache.
                give back find_object_record(lui_repo, lui_id, lui_strict)
            end
        end
        give back find_object_record(lui_repo, lui_id, lui_strict)
    end

    to read_object_lenient(rol_repo, rol_id)
        if not is_text(rol_id) then
            give back {ok: no, id: "", obj: nothing, message: "Object id must be text."}
        end
        if is_blank_text(rol_id) or has_control_char(rol_id) then
            give back {ok: no, id: "", obj: nothing, message: "Object id must be non-empty text without control characters."}
        end
        set rol_found to lookup_object_indexed(rol_repo, rol_id, no)
        if rol_found.ok is no then
            give back {ok: no, id: rol_id, obj: nothing, message: rol_found.message}
        end
        give back {ok: yes, id: rol_id, obj: rol_found.obj, message: ""}
    end

    to object_exists(oex_repo, oex_id)
        if not is_text(oex_id) or is_blank_text(oex_id) or has_control_char(oex_id) then
            give back no
        end
        // Existence checks tolerate torn records so callers can still see and
        // repair valid objects; mutation uses read_object_db, which is strict.
        set oex_found to lookup_object_indexed(oex_repo, oex_id, no)
        give back oex_found.ok
    end

    to finish_object_write(fow_repo, fow_owned, fow_token, fow_result)
        if fow_owned is no then
            give back fow_result
        end
        set fow_released to release_lock_owned(fow_repo, fow_token)
        if fow_released.ok is no then
            if fow_result.ok is yes then
                set fow_result.ok to no
                if fow_result.message is "" then
                    set fow_result.message to "Object write completed but the repository lock could not be released: " + fow_released.message
                else
                    set fow_result.message to fow_result.message + " (also: lock release failed: " + fow_released.message + ")"
                end
            else
                set fow_result.message to fow_result.message + " (also: lock release failed: " + fow_released.message + ")"
            end
        end
        give back fow_result
    end

    to write_object(wob_repo, wob_object)
        set wob_checked to object_valid(wob_object)
        if wob_checked.ok is no then
            give back {ok: no, id: "", obj: wob_object, created: no, message: wob_checked.message}
        end
        set wob_id to object_id(wob_object)
        if wob_id is "" then
            give back {ok: no, id: "", obj: wob_object, created: no, message: "Object cannot be serialized or exceeds the maximum size of " + to_text(MAX_OBJECT_RECORD_BYTES) + " bytes."}
        end
        // Reuse a matching caller lease (CLI dispatch or a nested API
        // wrapper), reclaim dead-owner locks, and release only a lock this
        // call acquired itself.
        set wob_guard to mutation_begin(wob_repo)
        if wob_guard.ok is no then
            give back {ok: no, id: wob_id, obj: wob_object, created: no, message: wob_guard.message}
        end
        set wob_repo.write_token to wob_guard.token
        set wob_own_lock to wob_guard.owned
        set wob_lock_token to wob_guard.token
        // Fast path: trust the persisted index only when its digest still
        // matches the raw database. Any mismatch falls back to strict parsing
        // so corrupt records are never silently appended over.
        set wob_raw to ""
        if files.exists(wob_repo.objects_path) then
            if path_text_size_bounded(wob_repo.objects_path, MAX_OBJECT_DB_BYTES) is no then
                give back finish_object_write(wob_repo, wob_own_lock, wob_lock_token, {ok: no, id: wob_id, obj: wob_object, created: no, message: "Object database exceeds the maximum size."})
            end
            try
                set wob_raw to files.read(wob_repo.objects_path)
            catch error of Error wob_read_problem
                give back finish_object_write(wob_repo, wob_own_lock, wob_lock_token, {ok: no, id: wob_id, obj: wob_object, created: no, message: "Cannot read object database: " + wob_read_problem.message})
            end
        end
        if text_byte_length(wob_raw) > MAX_OBJECT_DB_BYTES then
            give back finish_object_write(wob_repo, wob_own_lock, wob_lock_token, {ok: no, id: wob_id, obj: wob_object, created: no, message: "Object database exceeds the maximum size."})
        end
        // Parse the database once from the exact bytes just read and treat the
        // persisted index as a cache only when every id, offset and record
        // length matches the parsed layout. A forged index can neither hide an
        // existing id nor claim an id exists without writing the object.
        set wob_index to read_object_index(wob_repo)
        set wob_db to object_db_from_text(wob_raw)
        if wob_db.ok is no then
            give back finish_object_write(wob_repo, wob_own_lock, wob_lock_token, {ok: no, id: wob_id, obj: wob_object, created: no, message: wob_db.message})
        end
        if length(wob_db.errors) > 0 then
            give back finish_object_write(wob_repo, wob_own_lock, wob_lock_token, {ok: no, id: wob_id, obj: wob_object, created: no, message: wob_db.errors[0]})
        end
        set wob_ids to wob_db.ids
        set wob_offsets to wob_db.offsets
        set wob_trusted to no
        if wob_index.ok is yes and wob_index.present is yes and wob_index.has_length is yes and wob_index.has_offsets is yes then
            if wob_index.length is text_byte_length(wob_raw) and length(wob_index.ids) is length(wob_ids) and length(wob_index.offsets) is length(wob_offsets) then
                set wob_index_matches to yes
                set wob_check to 0
                while wob_check < length(wob_ids)
                    if wob_index.ids[wob_check] is not wob_ids[wob_check] then
                        set wob_index_matches to no
                    end
                    if wob_index.offsets[wob_check] is not wob_offsets[wob_check] then
                        set wob_index_matches to no
                    end
                    if length(wob_index.lengths) is not length(wob_db.lengths) then
                        set wob_index_matches to no
                    else if wob_index.lengths[wob_check] is not wob_db.lengths[wob_check] then
                        set wob_index_matches to no
                    end
                    set wob_check to wob_check + 1
                end
                if wob_index_matches is yes then
                    set wob_trusted to yes
                end
            end
        end
        set wob_ids_lookup to lookup_new()
        for each wob_existing_id in wob_ids
            set wob_ids_lookup to lookup_add(wob_ids_lookup, wob_existing_id)
        end
        if lookup_has(wob_ids_lookup, wob_id) then
            // Heal missing/stale index and report a failed rewrite honestly.
            set wob_healed to write_object_index(wob_repo, wob_ids)
            if wob_healed.ok is no then
                give back finish_object_write(wob_repo, wob_own_lock, wob_lock_token, {ok: no, id: wob_id, obj: wob_object, created: no, message: "Cannot write object index: " + wob_healed.message})
            end
            give back finish_object_write(wob_repo, wob_own_lock, wob_lock_token, {ok: yes, id: wob_id, obj: wob_object, created: no, message: ""})
        end
        set wob_prefix to ""
        if wob_raw is not "" and not ends_with(wob_raw, "\n") then
            set wob_prefix to "\n"
        end
        set wob_line to wob_prefix + wob_id + " " + json.stringify(wob_object) + "\n"
        // Reject records that readers would skip as corrupt. Writing them
        // would report success while making the object permanently unreadable.
        if text_byte_length(wob_line) > MAX_OBJECT_RECORD_BYTES then
            give back finish_object_write(wob_repo, wob_own_lock, wob_lock_token, {ok: no, id: wob_id, obj: wob_object, created: no, message: "Object record exceeds the maximum size of " + to_text(MAX_OBJECT_RECORD_BYTES) + " bytes."})
        end
        if text_byte_length(wob_raw) + text_byte_length(wob_line) > MAX_OBJECT_DB_BYTES then
            give back finish_object_write(wob_repo, wob_own_lock, wob_lock_token, {ok: no, id: wob_id, obj: wob_object, created: no, message: "Object database would exceed the maximum size of " + to_text(MAX_OBJECT_DB_BYTES) + " bytes."})
        end
        try
            files.append(wob_repo.objects_path, wob_line)
        catch error of Error wob_problem
            give back finish_object_write(wob_repo, wob_own_lock, wob_lock_token, {ok: no, id: wob_id, obj: wob_object, created: no, message: "Cannot write obj: " + wob_problem.message})
        end
        set wob_new_ids to push(wob_ids, wob_id)
        set wob_new_length to text_byte_length(wob_raw) + text_byte_length(wob_line)
        set wob_new_offsets to []
        set wob_new_record_len to 0
        if length(wob_offsets) is length(wob_ids) then
            set wob_new_offset to text_byte_length(wob_raw) + text_byte_length(wob_prefix)
            set wob_new_offsets to push(wob_offsets, wob_new_offset)
            set wob_new_record_len to text_byte_length(wob_line) - text_byte_length(wob_prefix)
        end
        set wob_index_appended to no
        if wob_new_record_len > 0 and wob_trusted is yes and wob_index.ends_newline is yes and files.exists(wob_repo.object_index_path) then
            if not path_appears_symlink(wob_repo.object_index_path, nothing) then
                try
                    files.append(wob_repo.object_index_path, wob_id + " " + to_text(wob_new_offset) + " " + to_text(wob_new_record_len) + "\n")
                    set wob_index_appended to yes
                catch error
                    set wob_index_appended to no
                end
            end
        end
        if wob_index_appended is no then
            set wob_rewritten to write_object_index_state(wob_repo, wob_new_ids, wob_new_length, wob_new_offsets)
            if wob_rewritten.ok is no then
                give back finish_object_write(wob_repo, wob_own_lock, wob_lock_token, {ok: no, id: wob_id, obj: wob_object, created: yes, message: "Cannot write object index: " + wob_rewritten.message})
            end
        end
        give back finish_object_write(wob_repo, wob_own_lock, wob_lock_token, {ok: yes, id: wob_id, obj: wob_object, created: yes, message: ""})
    end

    to read_object(rob_repo, rob_id)
        if not is_text(rob_id) then
            give back {ok: no, id: "", obj: nothing, message: "Object id must be text."}
        end
        if is_blank_text(rob_id) or has_control_char(rob_id) then
            give back {ok: no, id: "", obj: nothing, message: "Object id must be non-empty text without control characters."}
        end
        set rob_found to lookup_object_indexed(rob_repo, rob_id, no)
        if rob_found.ok is no then
            give back {ok: no, id: rob_id, obj: nothing, message: rob_found.message}
        end
        give back {ok: yes, id: rob_id, obj: rob_found.obj, message: ""}
    end

    to list_objects(lob_repo)
        set lob_db to read_object_db(lob_repo)
        if lob_db.ok is no then
            give back {ok: no, ids: [], message: lob_db.message}
        end
        give back {ok: yes, ids: sort(lob_db.ids), message: ""}
    end

    to object_stats(ost_repo)
        set ost_db to read_object_db(ost_repo)
        if ost_db.ok is no then
            give back {ok: no, total: 0, blobs: 0, trees: 0, commits: 0, path: ost_repo.objects_path, message: ost_db.message}
        end
        set ost_blobs to 0
        set ost_trees to 0
        set ost_commits to 0
        for each ost_record in ost_db.records
            if ost_record.ok is yes and is_record(ost_record.obj) then
                if ost_record.obj.type is OBJECT_BLOB then
                    set ost_blobs to ost_blobs + 1
                else if ost_record.obj.type is OBJECT_TREE then
                    set ost_trees to ost_trees + 1
                else if ost_record.obj.type is OBJECT_COMMIT then
                    set ost_commits to ost_commits + 1
                end
            end
        end
        give back {ok: yes, total: length(ost_db.ids), blobs: ost_blobs, trees: ost_trees, commits: ost_commits, path: ost_repo.objects_path, message: ""}
    end

    // ---- blobs, trees and commits ------------------------------------------

    to write_blob(wbl_repo, wbl_content)
        if not is_text(wbl_content) then
            give back {ok: no, id: "", size: 0, message: "Blob content must be text."}
        end
        if text_byte_length(wbl_content) > MAX_OBJECT_RECORD_BYTES then
            give back {ok: no, id: "", size: text_byte_length(wbl_content), message: "Blob content exceeds the maximum size of " + to_text(MAX_OBJECT_RECORD_BYTES) + " bytes."}
        end
        set wbl_result to write_object(wbl_repo, {type: OBJECT_BLOB, content: wbl_content})
        give back {ok: wbl_result.ok, id: wbl_result.id, size: length(bytes_from_text(wbl_content)), created: wbl_result.created, message: wbl_result.message}
    end

    to read_blob(rbl_repo, rbl_id)
        set rbl_read to read_object_lenient(rbl_repo, rbl_id)
        if rbl_read.ok is no then
            give back {ok: no, id: rbl_id, content: "", message: rbl_read.message}
        end
        if rbl_read.obj.type is not OBJECT_BLOB then
            give back {ok: no, id: rbl_id, content: "", message: "Object is not a blob: " + rbl_id}
        end
        give back {ok: yes, id: rbl_id, content: rbl_read.obj.content, message: ""}
    end

    to write_tree(wtr_repo, wtr_entries)
        if not is_list(wtr_entries) then
            give back {ok: no, id: "", entries: [], message: "Tree entries must be a list."}
        end
        if length(wtr_entries) > MAX_TREE_ENTRIES then
            give back {ok: no, id: "", entries: [], message: "Tree has too many entries."}
        end
        set wtr_normalized to []
        set wtr_names to lookup_new()
        set wtr_keys to lookup_new()
        for each wtr_entry in wtr_entries
            set wtr_result to normalize_tree_entry(wtr_entry)
            if wtr_result.ok is no then
                give back {ok: no, id: "", entries: [], message: wtr_result.message}
            end
            if lookup_has(wtr_names, wtr_result.entry.name) then
                give back {ok: no, id: "", entries: [], message: "Tree has a duplicate name: " + wtr_result.entry.name}
            end
            set wtr_key to path_collision_key(wtr_result.entry.name)
            if lookup_has(wtr_keys, wtr_key) then
                give back {ok: no, id: "", entries: [], message: "Tree has a case-insensitive name collision: " + wtr_result.entry.name}
            end
            set wtr_names to lookup_add(wtr_names, wtr_result.entry.name)
            set wtr_keys to lookup_add(wtr_keys, wtr_key)
            set wtr_normalized to push(wtr_normalized, wtr_result.entry)
        end
        set wtr_sorted to sort(wtr_normalized, "name")
        set wtr_written to write_object(wtr_repo, {type: OBJECT_TREE, entries: wtr_sorted})
        give back {ok: wtr_written.ok, id: wtr_written.id, entries: wtr_sorted, created: wtr_written.created, message: wtr_written.message}
    end

    to read_tree(rtd_repo, rtd_id)
        set rtd_read to read_object(rtd_repo, rtd_id)
        if rtd_read.ok is no then
            give back {ok: no, id: rtd_id, entries: [], message: rtd_read.message}
        end
        if rtd_read.obj.type is not OBJECT_TREE then
            give back {ok: no, id: rtd_id, entries: [], message: "Object is not a tree: " + rtd_id}
        end
        give back {ok: yes, id: rtd_id, entries: rtd_read.obj.entries, message: ""}
    end

    to path_parts(pps_path)
        give back valid_relative_path(pps_path)
    end

    to lookup_built(lkb_built, lkb_prefix)
        for each lkb_item in lkb_built
            if lkb_item.prefix is lkb_prefix then
                give back lkb_item.id
            end
        end
        give back nothing
    end

    to build_tree(btr_repo, btr_entries)
        set btr_stack to [{prefix: "", entries: btr_entries, state: "enter"}]
        set btr_built to []
        set btr_final to ""
        set btr_final_entries to []
        while length(btr_stack) > 0
            set btr_task to btr_stack[length(btr_stack) - 1]
            set btr_stack to take(btr_stack, length(btr_stack) - 1)
            set btr_names to []
            set btr_names_lookup to lookup_new()
            set btr_name_keys to lookup_new()
            for each btr_entry in btr_task.entries
                set btr_parts to text.split(btr_entry.path, "/")
                set btr_first to btr_parts[0]
                set btr_first_key to path_collision_key(btr_first)
                if lookup_has(btr_name_keys, btr_first_key) and not lookup_has(btr_names_lookup, btr_first) then
                    give back {ok: no, id: "", entries: [], message: "Case-insensitive path collision: " + btr_first}
                end
                if not lookup_has(btr_names_lookup, btr_first) then
                    set btr_names to push(btr_names, btr_first)
                    set btr_names_lookup to lookup_add(btr_names_lookup, btr_first)
                    set btr_name_keys to lookup_add(btr_name_keys, btr_first_key)
                end
            end
            set btr_names to sort(btr_names)
            if btr_task.state is "enter" then
                set btr_stack to push(btr_stack, {prefix: btr_task.prefix, entries: btr_task.entries, state: "exit"})
                for each btr_name in btr_names
                    set btr_file_entry to nothing
                    set btr_child_entries to []
                    for each btr_entry in btr_task.entries
                        set btr_parts to text.split(btr_entry.path, "/")
                        if btr_parts[0] is btr_name then
                            if length(btr_parts) is 1 then
                                if btr_file_entry is not nothing then
                                    give back {ok: no, id: "", entries: [], message: "Duplicate path: " + btr_entry.path}
                                end
                                set btr_file_entry to btr_entry
                            else
                                set btr_child_path to join(skip(btr_parts, 1), "/")
                                set btr_child_entries to push(btr_child_entries, {path: btr_child_path, id: btr_entry.id, mode: btr_entry.mode})
                            end
                        end
                    end
                    if btr_file_entry is not nothing and length(btr_child_entries) > 0 then
                        give back {ok: no, id: "", entries: [], message: "Path is both a file and a directory: " + btr_name}
                    end
                    if length(btr_child_entries) > 0 then
                        set btr_stack to push(btr_stack, {prefix: btr_task.prefix + btr_name + "/", entries: btr_child_entries, state: "enter"})
                    end
                end
            else
                set btr_tree_entries to []
                for each btr_name in btr_names
                    set btr_file_entry to nothing
                    set btr_child_entries to []
                    for each btr_entry in btr_task.entries
                        set btr_parts to text.split(btr_entry.path, "/")
                        if btr_parts[0] is btr_name then
                            if length(btr_parts) is 1 then
                                set btr_file_entry to btr_entry
                            else
                                set btr_child_path to join(skip(btr_parts, 1), "/")
                                set btr_child_entries to push(btr_child_entries, {path: btr_child_path, id: btr_entry.id, mode: btr_entry.mode})
                            end
                        end
                    end
                    if btr_file_entry is not nothing then
                        set btr_tree_entries to push(btr_tree_entries, {mode: btr_file_entry.mode, name: btr_name, id: btr_file_entry.id})
                    else
                        set btr_child_prefix to btr_task.prefix + btr_name + "/"
                        set btr_child_id to lookup_built(btr_built, btr_child_prefix)
                        if btr_child_id is nothing then
                            give back {ok: no, id: "", entries: [], message: "Missing built subtree: " + btr_child_prefix}
                        end
                        set btr_tree_entries to push(btr_tree_entries, {mode: MODE_TREE, name: btr_name, id: btr_child_id})
                    end
                end
                set btr_written to write_tree(btr_repo, btr_tree_entries)
                if btr_written.ok is no then
                    give back btr_written
                end
                set btr_built to push(btr_built, {prefix: btr_task.prefix, id: btr_written.id})
                if btr_task.prefix is "" then
                    set btr_final to btr_written.id
                    set btr_final_entries to btr_tree_entries
                end
            end
        end
        give back {ok: yes, id: btr_final, entries: btr_final_entries, message: ""}
    end

    to path_entries_precheck(ppe_entries)
        set ppe_exact to lookup_new()
        set ppe_file_exact to lookup_new()
        set ppe_file_keys to lookup_new()
        set ppe_dir_exact to lookup_new()
        set ppe_dir_keys to lookup_new()
        for each ppe_entry in ppe_entries
            set ppe_parts to valid_relative_path(ppe_entry.path)
            if ppe_parts.ok is no then
                give back {ok: no, message: ppe_parts.message}
            end
            if ppe_entry.mode is MODE_TREE or ppe_entry.mode is MODE_TREE_ALT then
                give back {ok: no, message: "File path cannot use a tree mode: " + ppe_entry.path}
            end
            if not valid_mode(ppe_entry.mode) then
                give back {ok: no, message: "Path entry has an invalid mode: " + to_text(ppe_entry.mode)}
            end
            if lookup_has(ppe_exact, ppe_entry.path) then
                give back {ok: no, message: "Duplicate path: " + ppe_entry.path}
            end
            set ppe_prefix to ""
            set ppe_count to length(ppe_parts.parts)
            set ppe_index to 0
            for each ppe_part in ppe_parts.parts
                set ppe_index to ppe_index + 1
                if ppe_prefix is "" then
                    set ppe_prefix to ppe_part
                else
                    set ppe_prefix to ppe_prefix + "/" + ppe_part
                end
                set ppe_key to path_collision_key(ppe_prefix)
                if ppe_index < ppe_count then
                    if lookup_has(ppe_file_exact, ppe_prefix) or lookup_has(ppe_file_keys, ppe_key) then
                        give back {ok: no, message: "Path is both a file and a directory: " + ppe_prefix}
                    end
                    if not lookup_has(ppe_dir_exact, ppe_prefix) then
                        if lookup_has(ppe_dir_keys, ppe_key) then
                            give back {ok: no, message: "Case-insensitive path collision: " + ppe_prefix}
                        end
                        set ppe_dir_exact to lookup_add(ppe_dir_exact, ppe_prefix)
                        set ppe_dir_keys to lookup_add(ppe_dir_keys, ppe_key)
                    end
                else
                    if lookup_has(ppe_file_keys, ppe_key) then
                        give back {ok: no, message: "Case-insensitive path collision: " + ppe_entry.path}
                    end
                    if lookup_has(ppe_dir_exact, ppe_prefix) or lookup_has(ppe_dir_keys, ppe_key) then
                        give back {ok: no, message: "Path is both a file and a directory: " + ppe_entry.path}
                    end
                    set ppe_file_exact to lookup_add(ppe_file_exact, ppe_prefix)
                    set ppe_file_keys to lookup_add(ppe_file_keys, ppe_key)
                end
            end
            set ppe_exact to lookup_add(ppe_exact, ppe_entry.path)
        end
        give back {ok: yes, message: ""}
    end

    to write_tree_from_paths(wtp_repo, wtp_entries)
        if not is_list(wtp_entries) then
            give back {ok: no, id: "", entries: [], message: "Path entries must be a list."}
        end
        if length(wtp_entries) > MAX_TREE_ENTRIES then
            give back {ok: no, id: "", entries: [], message: "Tree has too many entries."}
        end
        set wtp_checked to []
        for each wtp_entry in wtp_entries
            if not is_record(wtp_entry) then
                give back {ok: no, id: "", entries: [], message: "Path entry must be an object."}
            end
            set wtp_parts to path_parts(wtp_entry.path)
            if wtp_parts.ok is no then
                give back {ok: no, id: "", entries: [], message: wtp_parts.message}
            end
            if tree_kind(wtp_entry.mode) is OBJECT_TREE then
                give back {ok: no, id: "", entries: [], message: "File path cannot use a tree mode: " + wtp_entry.path}
            end
            set wtp_mode to MODE_FILE
            if is_text(wtp_entry.mode) then
                set wtp_mode to wtp_entry.mode
            end
            if not valid_mode(wtp_mode) then
                give back {ok: no, id: "", entries: [], message: "Path entry has an invalid mode: " + to_text(wtp_entry.mode)}
            end
            set wtp_checked to push(wtp_checked, {path: wtp_entry.path, mode: wtp_mode})
        end
        set wtp_pre to path_entries_precheck(wtp_checked)
        if wtp_pre.ok is no then
            give back {ok: no, id: "", entries: [], message: wtp_pre.message}
        end
        give back build_tree(wtp_repo, wtp_entries)
    end

    to write_tree_from_files(wtf_repo, wtf_files)
        if not is_list(wtf_files) then
            give back {ok: no, id: "", entries: [], blobs: [], message: "Files must be a list."}
        end
        if length(wtf_files) > MAX_TREE_ENTRIES then
            give back {ok: no, id: "", entries: [], blobs: [], message: "Tree has too many entries."}
        end
        set wtf_entries to []
        set wtf_plan to []
        set wtf_blobs to []
        // Validate every path, mode and structural collision before writing
        // any blob so rejected requests cannot consume object database quota.
        for each wtf_file in wtf_files
            if not is_record(wtf_file) then
                give back {ok: no, id: "", entries: [], blobs: [], message: "File entry must be an object."}
            end
            if not is_text(wtf_file.path) or not is_text(wtf_file.content) then
                give back {ok: no, id: "", entries: [], blobs: [], message: "File entry needs a text path and text content."}
            end
            set wtf_mode to MODE_FILE
            if is_text(wtf_file.mode) then
                set wtf_mode to wtf_file.mode
            end
            if not valid_mode(wtf_mode) then
                give back {ok: no, id: "", entries: [], blobs: [], message: "Path entry has an invalid mode: " + to_text(wtf_mode)}
            end
            if tree_kind(wtf_mode) is OBJECT_TREE then
                give back {ok: no, id: "", entries: [], blobs: [], message: "File path cannot use a tree mode: " + wtf_file.path}
            end
            set wtf_plan to push(wtf_plan, {path: wtf_file.path, mode: wtf_mode})
        end
        set wtf_pre to path_entries_precheck(wtf_plan)
        if wtf_pre.ok is no then
            give back {ok: no, id: "", entries: [], blobs: [], message: wtf_pre.message}
        end
        for each wtf_file in wtf_files
            set wtf_mode to MODE_FILE
            if is_text(wtf_file.mode) then
                set wtf_mode to wtf_file.mode
            end
            set wtf_written to write_blob(wtf_repo, wtf_file.content)
            if wtf_written.ok is no then
                give back {ok: no, id: "", entries: [], blobs: [], message: wtf_written.message}
            end
            set wtf_entries to push(wtf_entries, {path: wtf_file.path, id: wtf_written.id, mode: wtf_mode})
            set wtf_blobs to push(wtf_blobs, {path: wtf_file.path, id: wtf_written.id})
        end
        set wtf_tree to write_tree_from_paths(wtf_repo, wtf_entries)
        give back {ok: wtf_tree.ok, id: wtf_tree.id, entries: wtf_tree.entries, blobs: wtf_blobs, message: wtf_tree.message}
    end

    to flatten_tree(flt_repo, flt_id)
        if not is_text(flt_id) or is_blank_text(flt_id) or has_control_char(flt_id) then
            give back {ok: no, id: flt_id, entries: [], message: "Tree id must be non-empty text (maximum depth " + to_text(MAX_TREE_DEPTH) + ")."}
        end
        set flt_stack to [{id: flt_id, prefix: "", depth: 0, ancestors: []}]
        set flt_result to []
        set flt_visited to 0
        while length(flt_stack) > 0
            set flt_item to flt_stack[length(flt_stack) - 1]
            set flt_stack to take(flt_stack, length(flt_stack) - 1)
            if flt_item.depth > MAX_TREE_DEPTH then
                give back {ok: no, id: flt_id, entries: [], message: "Tree nesting exceeds the maximum depth of " + to_text(MAX_TREE_DEPTH) + "."}
            end
            set flt_visited to flt_visited + 1
            if flt_visited > MAX_TREE_ENTRIES then
                give back {ok: no, id: flt_id, entries: [], message: "Tree has too many nodes."}
            end
            set flt_read to read_tree(flt_repo, flt_item.id)
            if flt_read.ok is no then
                give back {ok: no, id: flt_id, entries: [], message: flt_read.message}
            end
            for each flt_entry in flt_read.entries
                set flt_kind to tree_kind(flt_entry.mode)
                if flt_kind is OBJECT_TREE then
                    if flt_entry.id is in flt_item.ancestors then
                        give back {ok: no, id: flt_id, entries: [], message: "Tree contains a cycle: " + flt_entry.id}
                    end
                    set flt_child_prefix to flt_item.prefix + flt_entry.name + "/"
                    if text_byte_length(flt_child_prefix) > MAX_TARGET_PATH_BYTES then
                        give back {ok: no, id: flt_id, entries: [], message: "Tree path exceeds the maximum length of " + to_text(MAX_TARGET_PATH_BYTES) + " bytes: " + flt_child_prefix}
                    end
                    set flt_ancestors to push(flt_item.ancestors, flt_item.id)
                    set flt_stack to push(flt_stack, {id: flt_entry.id, prefix: flt_child_prefix, depth: flt_item.depth + 1, ancestors: flt_ancestors})
                else
                    set flt_full_path to flt_item.prefix + flt_entry.name
                    if text_byte_length(flt_full_path) > MAX_TARGET_PATH_BYTES then
                        give back {ok: no, id: flt_id, entries: [], message: "Tree path exceeds the maximum length of " + to_text(MAX_TARGET_PATH_BYTES) + " bytes: " + flt_full_path}
                    end
                    set flt_result to push(flt_result, {path: flt_full_path, id: flt_entry.id, mode: flt_entry.mode, type: flt_kind})
                    if length(flt_result) > MAX_TREE_ENTRIES then
                        give back {ok: no, id: flt_id, entries: [], message: "Tree has too many entries."}
                    end
                end
            end
        end
        give back {ok: yes, id: flt_id, entries: sort(flt_result, "path"), message: ""}
    end

    to number_or_nothing(non_text)
        if not is_text(non_text) then
            give back nothing
        end
        set non_trimmed to trim(non_text)
        if non_trimmed is "" then
            give back nothing
        end
        // Reject leading/trailing whitespace and non-canonical numeric forms so
        // CLI/API callers cannot smuggle NaN/Infinity/1e309-style values.
        if non_trimmed is not non_text then
            give back nothing
        end
        set non_index to 0
        set non_seen_digit to no
        set non_seen_dot to no
        while non_index < length(non_trimmed)
            set non_ch to text.slice(non_trimmed, non_index, 1)
            if non_ch is "-" then
                if non_index is not 0 then
                    give back nothing
                end
                if length(non_trimmed) < 2 then
                    give back nothing
                end
            else if non_ch is "." then
                if non_seen_dot is yes or non_index is 0 then
                    give back nothing
                end
                if text.slice(non_trimmed, non_index - 1, 1) is "-" then
                    give back nothing
                end
                if non_index + 1 >= length(non_trimmed) then
                    give back nothing
                end
                if text.index_of("0123456789", text.slice(non_trimmed, non_index + 1, 1)) is nothing then
                    give back nothing
                end
                set non_seen_dot to yes
            else if text.index_of("0123456789", non_ch) is not nothing then
                if non_ch is "0" and non_seen_digit is no then
                    if non_index + 1 < length(non_trimmed) then
                        if text.slice(non_trimmed, non_index + 1, 1) is not "." then
                            give back nothing
                        end
                    end
                end
                set non_seen_digit to yes
            else
                give back nothing
            end
            set non_index to non_index + 1
        end
        if non_seen_digit is no then
            give back nothing
        end
        set non_value to nothing
        try
            set non_value to to_number(non_trimmed)
        catch error
            give back nothing
        end
        if not is_number(non_value) then
            give back nothing
        end
        // Reject non-finite values (Infinity/-Infinity/NaN) and absurd magnitudes.
        if non_value > 9007199254740991 then
            give back nothing
        end
        if non_value < -9007199254740991 then
            give back nothing
        end
        if (non_value - non_value) is not 0 then
            give back nothing
        end
        if non_value is 0 and starts_with(non_trimmed, "-") then
            give back nothing
        end
        give back non_value
    end

    to normalize_author(naa_author, naa_timestamp)
        set naa_name to "Redblue"
        set naa_email to "redblue@example.invalid"
        set naa_time to 0
        if is_number(naa_timestamp) then
            if (naa_timestamp - naa_timestamp) is not 0 then
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp must be a finite number."}
            end
            if naa_timestamp < 0 or naa_timestamp > MAX_TIMESTAMP then
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp is out of range."}
            end
            if floor(naa_timestamp) is not naa_timestamp then
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp must be a whole number."}
            end
            set naa_time to floor(naa_timestamp)
        else if naa_timestamp is nothing then
            // Omitted timestamp from the CLI means "now"; any other non-number
            // is a validation error instead of a silent time substitution.
            set naa_time to floor(time_now().seconds)
        else
            give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp must be a number."}
        end
        if is_text(naa_author) then
            set naa_clean to trim(naa_author)
            if naa_clean is "" then
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author must not be empty."}
            end
            if has_control_char(naa_clean) then
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author must not contain control characters."}
            end
            set naa_open to text.index_of(naa_clean, "<")
            set naa_close to text.index_of(naa_clean, ">")
            if naa_open is nothing then
                if contains(naa_clean, ">") then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author is malformed."}
                end
                set naa_name to naa_clean
            else
                if naa_close is nothing or naa_close <= naa_open then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author is malformed."}
                end
                if text.index_of(text.slice(naa_clean, naa_open + 1, length(naa_clean) - naa_open - 1), "<") is not nothing then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author is malformed."}
                end
                if text.index_of(text.slice(naa_clean, naa_close + 1, length(naa_clean) - naa_close - 1), ">") is not nothing then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author is malformed."}
                end
                set naa_name to trim(text.slice(naa_clean, 0, naa_open))
                set naa_email to trim(text.slice(naa_clean, naa_open + 1, naa_close - naa_open - 1))
                set naa_tail to trim(text.slice(naa_clean, naa_close + 1, length(naa_clean) - naa_close - 1))
                if naa_tail is not "" then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author is malformed."}
                end
            end
        else if is_record(naa_author) then
            if is_text(naa_author.name) then
                set naa_name to naa_author.name
            else
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author name must be text."}
            end
            if is_text(naa_author.email) then
                set naa_email to naa_author.email
            else
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author email must be text."}
            end
            if is_number(naa_author.time) then
                if (naa_author.time - naa_author.time) is not 0 then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp must be a finite number."}
                end
                if naa_author.time < 0 or naa_author.time > MAX_TIMESTAMP then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp is out of range."}
                end
                if floor(naa_author.time) is not naa_author.time then
                    give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp must be a whole number."}
                end
                set naa_time to floor(naa_author.time)
            else if naa_author.time is not nothing then
                give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author timestamp must be a number."}
            end
        else
            give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author must be text or an identity object."}
        end
        if not identity_name_valid(naa_name) then
            give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author name is invalid."}
        end
        if not identity_email_valid(naa_email) then
            give back {ok: no, identity: nothing, name: naa_name, email: naa_email, time: naa_time, message: "Author email is invalid."}
        end
        give back {ok: yes, identity: {name: naa_name, email: naa_email, time: naa_time}, name: naa_name, email: naa_email, time: naa_time, message: ""}
    end

    to write_commit(wcm_repo, wcm_tree, wcm_parents, wcm_author, wcm_message, wcm_timestamp)
        if is_blank_text(wcm_tree) then
            give back {ok: no, id: "", commit: nothing, message: "Commit tree id must be non-empty text."}
        end
        if not is_text(wcm_tree) or has_control_char(wcm_tree) then
            give back {ok: no, id: "", commit: nothing, message: "Commit tree id is invalid."}
        end
        if text_byte_length(wcm_tree) > MAX_OBJECT_ID_BYTES then
            give back {ok: no, id: "", commit: nothing, message: "Commit tree id is too long."}
        end
        if not object_id_sha256_valid(wcm_tree) then
            give back {ok: no, id: "", commit: nothing, message: "Commit tree id must be a 64-character lowercase SHA-256 hex id."}
        end
        set wcm_tree_read to read_tree(wcm_repo, wcm_tree)
        if wcm_tree_read.ok is no then
            give back {ok: no, id: "", commit: nothing, message: "Cannot read commit tree: " + wcm_tree_read.message}
        end
        if not is_list(wcm_parents) then
            give back {ok: no, id: "", commit: nothing, message: "Commit parents must be a list."}
        end
        for each wcm_parent in wcm_parents
            if is_blank_text(wcm_parent) then
                give back {ok: no, id: "", commit: nothing, message: "Commit parent must be a non-empty id."}
            end
            if not is_text(wcm_parent) or has_control_char(wcm_parent) then
                give back {ok: no, id: "", commit: nothing, message: "Commit parent id is invalid."}
            end
            if text_byte_length(wcm_parent) > MAX_OBJECT_ID_BYTES then
                give back {ok: no, id: "", commit: nothing, message: "Commit parent id is too long."}
            end
            if not object_id_sha256_valid(wcm_parent) then
                give back {ok: no, id: "", commit: nothing, message: "Commit parent id must be a 64-character lowercase SHA-256 hex id."}
            end
            set wcm_parent_read to read_object(wcm_repo, wcm_parent)
            if wcm_parent_read.ok is no then
                give back {ok: no, id: "", commit: nothing, message: "Cannot read commit parent: " + wcm_parent_read.message}
            end
            if wcm_parent_read.obj.type is not OBJECT_COMMIT then
                give back {ok: no, id: "", commit: nothing, message: "Parent is not a commit: " + wcm_parent}
            end
        end
        if not is_text(wcm_message) then
            give back {ok: no, id: "", commit: nothing, message: "Commit message must be text."}
        end
        set wcm_message_checked to validate_commit_message_strict(wcm_message)
        if wcm_message_checked.ok is no then
            give back {ok: no, id: "", commit: nothing, message: wcm_message_checked.message}
        end
        set wcm_identity_result to normalize_author(wcm_author, wcm_timestamp)
        if wcm_identity_result.ok is no then
            give back {ok: no, id: "", commit: nothing, message: wcm_identity_result.message}
        end
        set wcm_identity to wcm_identity_result.identity
        set wcm_object to {type: OBJECT_COMMIT, tree: wcm_tree, parents: wcm_parents, author: wcm_identity, committer: wcm_identity, message: wcm_message}
        set wcm_written to write_object(wcm_repo, wcm_object)
        give back {ok: wcm_written.ok, id: wcm_written.id, commit: wcm_object, created: wcm_written.created, message: wcm_written.message}
    end

    to commit_tree(ctr_repo, ctr_tree, ctr_parents, ctr_author, ctr_message, ctr_timestamp)
        give back write_commit(ctr_repo, ctr_tree, ctr_parents, ctr_author, ctr_message, ctr_timestamp)
    end

    to read_commit(rcm_repo, rcm_id)
        set rcm_read to read_object(rcm_repo, rcm_id)
        if rcm_read.ok is no then
            give back {ok: no, id: rcm_id, commit: nothing, message: rcm_read.message}
        end
        if rcm_read.obj.type is not OBJECT_COMMIT then
            give back {ok: no, id: rcm_id, commit: nothing, message: "Object is not a commit: " + rcm_id}
        end
        give back {ok: yes, id: rcm_id, commit: rcm_read.obj, message: ""}
    end

    // ---- refs and HEAD ------------------------------------------------------

    to load_refs(lrf_repo)
        if not files.exists(lrf_repo.refs_path) then
            give back {ok: yes, refs: [], message: ""}
        end
        if path_text_size_bounded(lrf_repo.refs_path, MAX_REF_BYTES) is no then
            give back {ok: no, refs: [], message: "Refs file exceeds the maximum size."}
        end
        set lrf_text to ""
        try
            set lrf_text to files.read(lrf_repo.refs_path)
        catch error of Error lrf_problem
            give back {ok: no, refs: [], message: "Cannot read refs: " + lrf_problem.message}
        end
        if text_byte_length(lrf_text) > MAX_REF_BYTES then
            give back {ok: no, refs: [], message: "Refs file exceeds the maximum size."}
        end
        if trim(lrf_text) is "" then
            give back {ok: yes, refs: [], message: ""}
        end
        set lrf_parsed to nothing
        try
            set lrf_parsed to json.parse(lrf_text)
        catch error
            give back {ok: no, refs: [], message: "Refs file is not valid JSON."}
        end
        if not is_list(lrf_parsed) then
            give back {ok: no, refs: [], message: "Refs file must hold a list."}
        end
        if length(lrf_parsed) > MAX_REF_RECORDS then
            give back {ok: no, refs: [], message: "Refs file has too many entries."}
        end
        set lrf_seen to lookup_new()
        for each lrf_ref in lrf_parsed
            if not is_record(lrf_ref) then
                give back {ok: no, refs: [], message: "Refs file has an invalid entry."}
            end
            if not is_text(lrf_ref.name) then
                give back {ok: no, refs: [], message: "Refs file has an invalid entry."}
            end
            if not is_text(lrf_ref.id) then
                give back {ok: no, refs: [], message: "Refs file has an invalid entry."}
            end
            // Keep syntactically safe names outside refs/ loadable so fsck can
            // report them explicitly instead of hiding them behind a parse error.
            if not ref_name_safe(lrf_ref.name) then
                give back {ok: no, refs: [], message: "Refs file has an invalid ref name."}
            end
            if lookup_has(lrf_seen, lrf_ref.name) then
                give back {ok: no, refs: [], message: "Duplicate ref: " + lrf_ref.name}
            end
            set lrf_seen to lookup_add(lrf_seen, lrf_ref.name)
            set lrf_id_checked to validate_ref_id_strict(lrf_ref.id)
            if lrf_id_checked.ok is no then
                give back {ok: no, refs: [], message: "Refs file has an invalid ref id."}
            end
        end
        give back {ok: yes, refs: lrf_parsed, message: ""}
    end

    to refresh_lock(rfl_repo, rfl_token)
        set rfl_status to lock_status(rfl_repo, 0)
        if rfl_status.exists is no then
            give back {ok: no, token: "", time: 0, message: "No lock present."}
        end
        if rfl_status.valid is no then
            give back {ok: no, token: "", time: 0, message: "Lock is unreadable."}
        end
        if not lock_token_valid(rfl_token) then
            give back {ok: no, token: "", time: 0, message: "A valid lock token is required to refresh a lock."}
        end
        if not lock_token_valid(rfl_status.token) or not constant_time_text_equal(rfl_status.token, rfl_token) then
            give back {ok: no, token: "", time: 0, message: "Lock is owned by another process; refusing to refresh it."}
        end
        set rfl_payload to lock_payload(rfl_status.pid, rfl_token)
        set rfl_written to atomic_write_text(rfl_repo.lock_path, json.stringify(rfl_payload) + "\n")
        if rfl_written.ok is no then
            give back {ok: no, token: "", time: 0, message: rfl_written.message}
        end
        set rfl_after to lock_status(rfl_repo, 0)
        if rfl_after.exists is no or rfl_after.valid is no or not constant_time_text_equal(rfl_after.token, rfl_token) then
            give back {ok: no, token: "", time: 0, message: "Lost the repository lock while refreshing it."}
        end
        give back {ok: yes, token: rfl_token, time: rfl_payload.time, message: ""}
    end

    to repair_repo_unlocked(rep_repo)
        if not files.exists(rep_repo.objects_path) then
            give back {ok: yes, before: 0, after: 0, dropped: 0, duplicates: 0, repaired: no, message: ""}
        end
        if path_text_size_bounded(rep_repo.objects_path, MAX_OBJECT_DB_BYTES) is no then
            give back {ok: no, before: 0, after: 0, dropped: 0, duplicates: 0, repaired: no, message: "Object database exceeds the maximum size."}
        end
        set rep_raw to ""
        try
            set rep_raw to files.read(rep_repo.objects_path)
        catch error of Error rep_problem
            give back {ok: no, before: 0, after: 0, dropped: 0, duplicates: 0, repaired: no, message: "Cannot read object database: " + rep_problem.message}
        end
        if text_byte_length(rep_raw) > MAX_OBJECT_DB_BYTES then
            give back {ok: no, before: 0, after: 0, dropped: 0, duplicates: 0, repaired: no, message: "Object database exceeds the maximum size."}
        end
        set rep_before to 0
        set rep_dropped to 0
        set rep_duplicates to 0
        set rep_seen to lookup_new()
        set rep_ids to []
        set rep_lines to []
        for each rep_line in text.split(rep_raw, "\n")
            if trim(rep_line) is not "" then
                set rep_before to rep_before + 1
                if rep_before > MAX_OBJECT_RECORDS then
                    give back {ok: no, before: rep_before, after: length(rep_ids), dropped: rep_dropped, duplicates: rep_duplicates, repaired: no, message: "Object database has too many records."}
                end
                if text_byte_length(rep_line) > MAX_OBJECT_RECORD_BYTES then
                    set rep_dropped to rep_dropped + 1
                else
                    set rep_parsed to parse_object_line(rep_line)
                    if rep_parsed.ok is no then
                        set rep_dropped to rep_dropped + 1
                    else if lookup_has(rep_seen, rep_parsed.id) then
                        set rep_duplicates to rep_duplicates + 1
                    else
                        set rep_seen to lookup_add(rep_seen, rep_parsed.id)
                        set rep_ids to push(rep_ids, rep_parsed.id)
                        set rep_lines to push(rep_lines, rep_parsed.id + " " + json.stringify(rep_parsed.obj))
                    end
                end
            end
        end
        set rep_text to ""
        if length(rep_lines) > 0 then
            set rep_text to join(rep_lines, "\n") + "\n"
        end
        set rep_written to atomic_write_text(rep_repo.objects_path, rep_text)
        if rep_written.ok is no then
            give back {ok: no, before: rep_before, after: length(rep_ids), dropped: rep_dropped, duplicates: rep_duplicates, repaired: no, message: rep_written.message}
        end
        set rep_index to write_object_index(rep_repo, rep_ids)
        if rep_index.ok is no then
            give back {ok: no, before: rep_before, after: length(rep_ids), dropped: rep_dropped, duplicates: rep_duplicates, repaired: no, message: "Cannot write object index: " + rep_index.message}
        end
        set rep_repaired to no
        if rep_dropped > 0 or rep_duplicates > 0 then
            set rep_repaired to yes
        end
        give back {ok: yes, before: rep_before, after: length(rep_ids), dropped: rep_dropped, duplicates: rep_duplicates, repaired: rep_repaired, message: ""}
    end

    to repair_repo(rep_repo)
        set rep_guard to mutation_begin(rep_repo)
        if rep_guard.ok is no then
            give back {ok: no, before: 0, after: 0, dropped: 0, duplicates: 0, repaired: no, message: rep_guard.message}
        end
        set rep_repo.write_token to rep_guard.token
        set rep_result to repair_repo_unlocked(rep_repo)
        give back mutation_finish(rep_repo, rep_guard, rep_result)
    end

    to recover_repo(rcv_repo)
        give back repair_repo(rcv_repo)
    end

    to save_refs_unlocked(srf_repo, srf_refs)
        if not is_list(srf_refs) then
            give back {ok: no, refs: srf_refs, message: "Refs must be a list."}
        end
        if length(srf_refs) > MAX_REF_RECORDS then
            give back {ok: no, refs: srf_refs, message: "Refs file has too many entries."}
        end
        set srf_seen to lookup_new()
        for each srf_ref in srf_refs
            if not is_record(srf_ref) then
                give back {ok: no, refs: srf_refs, message: "Refs file has an invalid entry."}
            end
            if not is_text(srf_ref.name) or not ref_name_safe(srf_ref.name) then
                give back {ok: no, refs: srf_refs, message: "Refs file has an invalid ref name."}
            end
            if lookup_has(srf_seen, srf_ref.name) then
                give back {ok: no, refs: srf_refs, message: "Duplicate ref: " + srf_ref.name}
            end
            set srf_seen to lookup_add(srf_seen, srf_ref.name)
            set srf_id_checked to validate_ref_id_strict(srf_ref.id)
            if srf_id_checked.ok is no then
                give back {ok: no, refs: srf_refs, message: "Refs file has an invalid ref id."}
            end
        end
        set srf_written to atomic_write_text(srf_repo.refs_path, json.stringify(srf_refs))
        if srf_written.ok is no then
            give back {ok: no, refs: srf_refs, message: "Cannot write refs: " + srf_written.message}
        end
        give back {ok: yes, refs: srf_refs, message: ""}
    end

    to save_refs(srf_repo, srf_refs)
        set srf_guard to mutation_begin(srf_repo)
        if srf_guard.ok is no then
            give back {ok: no, refs: srf_refs, message: srf_guard.message}
        end
        set srf_repo.write_token to srf_guard.token
        set srf_result to save_refs_unlocked(srf_repo, srf_refs)
        give back mutation_finish(srf_repo, srf_guard, srf_result)
    end

    to ref_get(rfg_repo, rfg_name)
        set rfg_loaded to load_refs(rfg_repo)
        if rfg_loaded.ok is no then
            give back {ok: no, name: rfg_name, id: nothing, message: rfg_loaded.message}
        end
        for each rfg_ref in rfg_loaded.refs
            if rfg_ref.name is rfg_name then
                give back {ok: yes, name: rfg_name, id: rfg_ref.id, message: ""}
            end
        end
        give back {ok: yes, name: rfg_name, id: nothing, message: ""}
    end

    to ref_set_unlocked(rst_repo, rst_name, rst_id)
        if is_blank_text(rst_name) then
            give back {ok: no, refs: [], message: "Ref name must be non-empty text."}
        end
        set rst_name_checked to validate_ref_name_strict(rst_name)
        if rst_name_checked.ok is no then
            give back {ok: no, refs: [], message: rst_name_checked.message}
        end
        if not is_text(rst_id) then
            give back {ok: no, refs: [], message: "Ref id must be text."}
        end
        set rst_id_checked to validate_ref_id_strict(rst_id)
        if rst_id_checked.ok is no then
            give back {ok: no, refs: [], message: rst_id_checked.message}
        end
        if not object_exists(rst_repo, rst_id) then
            give back {ok: no, refs: [], message: "Ref id does not reference an existing object: " + rst_id}
        end
        if starts_with(rst_name, "refs/heads/") then
            set rst_target to read_object_lenient(rst_repo, rst_id)
            if rst_target.ok is no then
                give back {ok: no, refs: [], message: "Ref id does not reference an existing object: " + rst_id}
            end
            if rst_target.obj.type is not OBJECT_COMMIT then
                give back {ok: no, refs: [], message: "Branch ref must point to a commit: " + rst_name}
            end
        end
        set rst_loaded to load_refs(rst_repo)
        if rst_loaded.ok is no then
            give back {ok: no, refs: [], message: rst_loaded.message}
        end
        set rst_refs to []
        set rst_found to no
        for each rst_ref in rst_loaded.refs
            if rst_ref.name is rst_name then
                set rst_refs to push(rst_refs, {name: rst_name, id: rst_id})
                set rst_found to yes
            else
                set rst_refs to push(rst_refs, rst_ref)
            end
        end
        if rst_found is no then
            set rst_refs to push(rst_refs, {name: rst_name, id: rst_id})
        end
        give back save_refs(rst_repo, sort(rst_refs, "name"))
    end

    to ref_set(rst_repo, rst_name, rst_id)
        set rst_guard to mutation_begin(rst_repo)
        if rst_guard.ok is no then
            give back {ok: no, refs: [], message: rst_guard.message}
        end
        set rst_repo.write_token to rst_guard.token
        set rst_result to ref_set_unlocked(rst_repo, rst_name, rst_id)
        give back mutation_finish(rst_repo, rst_guard, rst_result)
    end

    to ref_delete_unlocked(rdl_repo, rdl_name)
        set rdl_loaded to load_refs(rdl_repo)
        if rdl_loaded.ok is no then
            give back {ok: no, refs: [], message: rdl_loaded.message}
        end
        set rdl_refs to []
        set rdl_found to no
        for each rdl_ref in rdl_loaded.refs
            if rdl_ref.name is rdl_name then
                set rdl_found to yes
            else
                set rdl_refs to push(rdl_refs, rdl_ref)
            end
        end
        set rdl_saved to save_refs(rdl_repo, rdl_refs)
        give back {ok: rdl_saved.ok, refs: rdl_refs, found: rdl_found, message: rdl_saved.message}
    end

    to ref_delete(rdl_repo, rdl_name)
        set rdl_guard to mutation_begin(rdl_repo)
        if rdl_guard.ok is no then
            give back {ok: no, refs: [], found: no, message: rdl_guard.message}
        end
        set rdl_repo.write_token to rdl_guard.token
        set rdl_result to ref_delete_unlocked(rdl_repo, rdl_name)
        give back mutation_finish(rdl_repo, rdl_guard, rdl_result)
    end

    to head_ref_status(hrs_repo)
        if not files.exists(hrs_repo.head_path) then
            give back {ok: no, head: "", message: "HEAD metadata does not exist: " + hrs_repo.head_path}
        end
        if path_appears_symlink(hrs_repo.head_path, nothing) then
            give back {ok: no, head: "", message: "Refusing to read symlinked HEAD: " + hrs_repo.head_path}
        end
        if path_text_size_bounded(hrs_repo.head_path, MAX_REF_BYTES) is no then
            give back {ok: no, head: "", message: "HEAD metadata is invalid."}
        end
        set hrs_raw to ""
        try
            set hrs_raw to files.read(hrs_repo.head_path)
        catch error of Error hrs_problem
            give back {ok: no, head: "", message: "Cannot read HEAD: " + hrs_problem.message}
        end
        if not is_text(hrs_raw) or text_byte_length(hrs_raw) > MAX_REF_BYTES then
            give back {ok: no, head: "", message: "HEAD metadata is invalid."}
        end
        if hrs_raw is "" then
            give back {ok: no, head: "", message: "HEAD metadata is empty."}
        end
        set hrs_checked to validate_head_target_strict(hrs_raw)
        if hrs_checked.ok is no then
            give back {ok: no, head: "", message: "HEAD metadata is invalid: " + hrs_checked.message}
        end
        give back {ok: yes, head: hrs_checked.head, message: ""}
    end

    to head_ref(hrf_repo)
        set hrf_status to head_ref_status(hrf_repo)
        if hrf_status.ok is no then
            give back DEFAULT_HEAD
        end
        give back hrf_status.head
    end

    to set_head_unlocked(sth_repo, sth_target)
        if not is_text(sth_target) then
            give back {ok: no, head: "", message: "HEAD target must be text."}
        end
        if is_blank_text(sth_target) then
            give back {ok: no, head: "", message: "HEAD target must be non-empty text."}
        end
        set sth_checked to validate_head_target_strict(sth_target)
        if sth_checked.ok is no then
            give back {ok: no, head: "", message: sth_checked.message}
        end
        set sth_clean to sth_checked.head
        set sth_written to atomic_write_text(sth_repo.head_path, sth_clean)
        if sth_written.ok is no then
            give back {ok: no, head: "", message: "Cannot write HEAD: " + sth_written.message}
        end
        give back {ok: yes, head: sth_clean, message: ""}
    end

    to set_head(sth_repo, sth_target)
        set sth_guard to mutation_begin(sth_repo)
        if sth_guard.ok is no then
            give back {ok: no, head: "", message: sth_guard.message}
        end
        set sth_repo.write_token to sth_guard.token
        set sth_result to set_head_unlocked(sth_repo, sth_target)
        give back mutation_finish(sth_repo, sth_guard, sth_result)
    end

    to head_commit(hcm_repo)
        set hcm_head_status to head_ref_status(hcm_repo)
        if hcm_head_status.ok is no then
            give back {ok: no, name: "", id: nothing, message: hcm_head_status.message}
        end
        set hcm_target to hcm_head_status.head
        if starts_with(hcm_target, "refs/") then
            set hcm_found to ref_get(hcm_repo, hcm_target)
            if hcm_found.ok is no then
                give back {ok: no, name: hcm_target, id: nothing, message: hcm_found.message}
            end
            give back {ok: yes, name: hcm_target, id: hcm_found.id, message: ""}
        end
        if object_exists(hcm_repo, hcm_target) then
            give back {ok: yes, name: "HEAD", id: hcm_target, message: ""}
        end
        give back {ok: yes, name: "HEAD", id: nothing, message: ""}
    end

    to is_object_id_text(iot_value)
        if not is_text(iot_value) then
            give back no
        end
        if length(iot_value) is not 64 then
            give back no
        end
        set iot_index to 0
        while iot_index < 64
            if text.index_of("0123456789abcdef", text.slice(iot_value, iot_index, 1)) is nothing then
                give back no
            end
            set iot_index to iot_index + 1
        end
        give back yes
    end

    to resolve_ref(rrf_repo, rrf_name)
        if not is_text(rrf_name) or rrf_name is "" then
            give back {ok: no, name: rrf_name, id: nothing, message: "Ref name must be non-empty text."}
        end
        if rrf_name is "HEAD" then
            give back head_commit(rrf_repo)
        end
        // Ref names are exact: no trimming or implicit aliases. A full object
        // id wins over any branch or tag that happens to use the same text.
        if not starts_with(rrf_name, "refs/") and is_object_id_text(rrf_name) then
            if object_exists(rrf_repo, rrf_name) then
                give back {ok: yes, name: rrf_name, id: rrf_name, message: ""}
            end
        end
        set rrf_found to ref_get(rrf_repo, rrf_name)
        if rrf_found.ok is yes and rrf_found.id is not nothing then
            give back {ok: yes, name: rrf_name, id: rrf_found.id, message: ""}
        end
        if not starts_with(rrf_name, "refs/") then
            set rrf_branch to ref_get(rrf_repo, "refs/heads/" + rrf_name)
            if rrf_branch.ok is yes and rrf_branch.id is not nothing then
                give back {ok: yes, name: "refs/heads/" + rrf_name, id: rrf_branch.id, message: ""}
            end
            set rrf_tag to ref_get(rrf_repo, "refs/tags/" + rrf_name)
            if rrf_tag.ok is yes and rrf_tag.id is not nothing then
                give back {ok: yes, name: "refs/tags/" + rrf_name, id: rrf_tag.id, message: ""}
            end
        end
        give back {ok: no, name: rrf_name, id: nothing, message: "Ref not found: " + rrf_name}
    end

    to update_head_unlocked(uph_repo, uph_id)
        if is_blank_text(uph_id) then
            give back {ok: no, id: uph_id, message: "Commit id must be non-empty text."}
        end
        set uph_status to head_ref_status(uph_repo)
        if uph_status.ok is no then
            give back {ok: no, id: uph_id, ref: "", message: uph_status.message}
        end
        set uph_target to uph_status.head
        if starts_with(uph_target, "refs/") then
            set uph_saved to ref_set(uph_repo, uph_target, uph_id)
            give back {ok: uph_saved.ok, id: uph_id, ref: uph_target, message: uph_saved.message}
        end
        set uph_head to set_head(uph_repo, uph_id)
        give back {ok: uph_head.ok, id: uph_id, ref: "HEAD", message: uph_head.message}
    end

    to update_head(uph_repo, uph_id)
        set uph_guard to mutation_begin(uph_repo)
        if uph_guard.ok is no then
            give back {ok: no, id: uph_id, ref: "", message: uph_guard.message}
        end
        set uph_repo.write_token to uph_guard.token
        set uph_result to update_head_unlocked(uph_repo, uph_id)
        give back mutation_finish(uph_repo, uph_guard, uph_result)
    end

    to list_refs(lrs_repo)
        set lrs_loaded to load_refs(lrs_repo)
        if lrs_loaded.ok is no then
            give back lrs_loaded
        end
        set lrs_head_status to head_ref_status(lrs_repo)
        if lrs_head_status.ok is no then
            give back {ok: no, refs: [], head: "", message: lrs_head_status.message}
        end
        give back {ok: yes, refs: sort(lrs_loaded.refs, "name"), head: lrs_head_status.head, message: ""}
    end

    // ---- index --------------------------------------------------------------

    to index_entry_valid(iev_entry)
        if not is_record(iev_entry) then
            give back {ok: no, message: "entry must be an object."}
        end
        if is_blank_text(iev_entry.path) then
            give back {ok: no, message: "entry has no path."}
        end
        set iev_path to valid_relative_path(iev_entry.path)
        if iev_path.ok is no then
            give back {ok: no, message: "entry path must be relative and must not contain '..' or dot segments: " + iev_path.message}
        end
        if not is_text(iev_entry.id) or is_blank_text(iev_entry.id) then
            give back {ok: no, message: "entry has no object id."}
        end
        if text_byte_length(iev_entry.id) > MAX_OBJECT_ID_BYTES then
            give back {ok: no, message: "entry object id is too long."}
        end
        if has_control_char(iev_entry.id) or has_combining_mark(iev_entry.id) then
            give back {ok: no, message: "entry object id is invalid."}
        end
        if not valid_mode(iev_entry.mode) then
            give back {ok: no, message: "entry has an invalid mode: " + to_text(iev_entry.mode)}
        end
        give back {ok: yes, message: ""}
    end

    to read_index(rid_repo)
        if not files.exists(rid_repo.index_path) then
            give back {ok: yes, entries: [], message: ""}
        end
        if path_text_size_bounded(rid_repo.index_path, MAX_INDEX_BYTES) is no then
            give back {ok: no, entries: [], message: "Index exceeds the maximum size."}
        end
        set rid_text to ""
        try
            set rid_text to files.read(rid_repo.index_path)
        catch error of Error rid_problem
            give back {ok: no, entries: [], message: "Cannot read index: " + rid_problem.message}
        end
        if text_byte_length(rid_text) > MAX_INDEX_BYTES then
            give back {ok: no, entries: [], message: "Index exceeds the maximum size."}
        end
        if trim(rid_text) is "" then
            give back {ok: yes, entries: [], message: ""}
        end
        set rid_parsed to nothing
        try
            set rid_parsed to json.parse(rid_text)
        catch error
            give back {ok: no, entries: [], message: "Index is not valid JSON."}
        end
        if not is_list(rid_parsed) then
            give back {ok: no, entries: [], message: "Index must hold a list."}
        end
        if length(rid_parsed) > MAX_TREE_ENTRIES then
            give back {ok: no, entries: [], message: "Index has too many entries."}
        end
        set rid_paths to lookup_new()
        set rid_keys to lookup_new()
        for each rid_entry in rid_parsed
            set rid_checked to index_entry_valid(rid_entry)
            if rid_checked.ok is no then
                give back {ok: no, entries: [], message: "Index has an invalid entry: " + rid_checked.message}
            end
            if lookup_has(rid_paths, rid_entry.path) then
                give back {ok: no, entries: [], message: "Index has a duplicate path: " + rid_entry.path}
            end
            set rid_key to path_collision_key(rid_entry.path)
            if lookup_has(rid_keys, rid_key) then
                give back {ok: no, entries: [], message: "Index has a case-insensitive path collision: " + rid_entry.path}
            end
            set rid_paths to lookup_add(rid_paths, rid_entry.path)
            set rid_keys to lookup_add(rid_keys, rid_key)
        end
        give back {ok: yes, entries: rid_parsed, message: ""}
    end

    to write_index_unlocked(wid_repo, wid_entries)
        if not is_list(wid_entries) then
            give back {ok: no, entries: [], message: "Index entries must be a list."}
        end
        if length(wid_entries) > MAX_TREE_ENTRIES then
            give back {ok: no, entries: wid_entries, message: "Cannot write index: too many entries."}
        end
        set wid_paths to lookup_new()
        set wid_keys to lookup_new()
        for each wid_entry in wid_entries
            set wid_checked to index_entry_valid(wid_entry)
            if wid_checked.ok is no then
                give back {ok: no, entries: wid_entries, message: "Cannot write index: " + wid_checked.message}
            end
            if lookup_has(wid_paths, wid_entry.path) then
                give back {ok: no, entries: wid_entries, message: "Cannot write index: duplicate path: " + wid_entry.path}
            end
            set wid_key to path_collision_key(wid_entry.path)
            if lookup_has(wid_keys, wid_key) then
                give back {ok: no, entries: wid_entries, message: "Cannot write index: case-insensitive path collision: " + wid_entry.path}
            end
            set wid_paths to lookup_add(wid_paths, wid_entry.path)
            set wid_keys to lookup_add(wid_keys, wid_key)
        end
        set wid_written to atomic_write_text(wid_repo.index_path, json.stringify(wid_entries))
        if wid_written.ok is no then
            give back {ok: no, entries: wid_entries, message: "Cannot write index: " + wid_written.message}
        end
        give back {ok: yes, entries: wid_entries, message: ""}
    end

    // ---- work tree scanning and checkout ------------------------------------

    to write_index(wid_repo, wid_entries)
        set wid_guard to mutation_begin(wid_repo)
        if wid_guard.ok is no then
            give back {ok: no, entries: wid_entries, message: wid_guard.message}
        end
        set wid_repo.write_token to wid_guard.token
        set wid_result to write_index_unlocked(wid_repo, wid_entries)
        give back mutation_finish(wid_repo, wid_guard, wid_result)
    end

    to should_ignore(sig_name)
        if not is_text(sig_name) then
            give back yes
        end
        if starts_with(sig_name, ".") then
            give back yes
        end
        give back no
    end

    to ignored_hidden_needs_warning(ihn_name)
        if not is_text(ihn_name) or not starts_with(ihn_name, ".") then
            give back no
        end
        if ihn_name is ".git" or ihn_name is ".gitignore" or ihn_name is ".gitattributes" or ihn_name is ".gitkeep" or ihn_name is ".keep" or ihn_name is ".DS_Store" then
            give back no
        end
        if starts_with(ihn_name, ".app-git") then
            give back no
        end
        give back yes
    end

    to scan_directory(scd_directory, scd_prefix, scd_files)
        set scd_stack to [{dir: scd_directory, prefix: scd_prefix, depth: 0, listing: nothing}]
        set scd_result to scd_files
        set scd_dir_count to 1
        set scd_warnings to []
        set scd_ignored to []
        while length(scd_stack) > 0
            set scd_item to scd_stack[length(scd_stack) - 1]
            set scd_stack to take(scd_stack, length(scd_stack) - 1)
            if scd_item.depth > MAX_SCAN_DEPTH then
                give back {ok: no, files: scd_result, warnings: scd_warnings, ignored: scd_ignored, message: "Directory nesting exceeds the maximum depth of " + to_text(MAX_SCAN_DEPTH) + "."}
            end
            set scd_names to []
            try
                set scd_names to path.list(scd_item.dir)
            catch error of Error scd_problem
                give back {ok: no, files: scd_result, warnings: scd_warnings, ignored: scd_ignored, message: "Cannot list directory " + scd_item.dir + ": " + scd_problem.message}
            end
            for each scd_name in scd_names
                if should_ignore(scd_name) is yes then
                    set scd_ignored_path to scd_item.prefix + scd_name
                    set scd_ignored to push(scd_ignored, scd_ignored_path)
                    // Surface ignored hidden paths such as .env instead of
                    // silently omitting them from commits, while skipping
                    // app-git's own metadata and common VCS scaffolding.
                    if ignored_hidden_needs_warning(scd_name) is yes then
                        set scd_warnings to push(scd_warnings, "Ignored hidden path: " + scd_ignored_path)
                    end
                else
                    set scd_full to join_path(scd_item.dir, scd_name)
                    if path_appears_symlink(scd_full, scd_names) then
                        give back {ok: no, files: scd_result, warnings: scd_warnings, ignored: scd_ignored, message: "Refusing to follow symlink in work tree: " + scd_item.prefix + scd_name}
                    end
                    if is_directory(scd_full) then
                        // Enforce the depth limit before pushing a child so
                        // the stack can never exceed MAX_SCAN_DEPTH.
                        if scd_item.depth + 1 > MAX_SCAN_DEPTH then
                            give back {ok: no, files: scd_result, warnings: scd_warnings, ignored: scd_ignored, message: "Directory nesting exceeds the maximum depth of " + to_text(MAX_SCAN_DEPTH) + "."}
                        end
                        set scd_dir_count to scd_dir_count + 1
                        if scd_dir_count + length(scd_result) > MAX_SCAN_FILES then
                            give back {ok: no, files: scd_result, warnings: scd_warnings, ignored: scd_ignored, message: "Work tree has too many entries."}
                        end
                        set scd_stack to push(scd_stack, {dir: scd_full, prefix: scd_item.prefix + scd_name + "/", depth: scd_item.depth + 1, listing: nothing})
                    else
                        if path_entry_exists(scd_full) and path_stat_is_regular_file(path_lstat_safe(scd_full)) is no then
                            give back {ok: no, files: scd_result, warnings: scd_warnings, ignored: scd_ignored, message: "Refusing to read non-regular work tree file: " + scd_item.prefix + scd_name}
                        end
                        if path_text_size_bounded(scd_full, MAX_OBJECT_RECORD_BYTES) is no then
                            give back {ok: no, files: scd_result, warnings: scd_warnings, ignored: scd_ignored, message: "Work tree file exceeds the maximum size: " + scd_item.prefix + scd_name}
                        end
                        set scd_content to ""
                        try
                            set scd_content to files.read(scd_full)
                        catch error of Error scd_read_problem
                            give back {ok: no, files: scd_result, warnings: scd_warnings, ignored: scd_ignored, message: "Cannot read file " + scd_full + ": " + scd_read_problem.message}
                        end
                        set scd_result to push(scd_result, {path: scd_item.prefix + scd_name, content: scd_content, mode: MODE_FILE})
                        if length(scd_result) + scd_dir_count > MAX_SCAN_FILES then
                            give back {ok: no, files: scd_result, warnings: scd_warnings, ignored: scd_ignored, message: "Work tree has too many files."}
                        end
                    end
                end
            end
        end
        give back {ok: yes, files: scd_result, warnings: scd_warnings, ignored: scd_ignored, message: ""}
    end

    to scan_work_tree(scw_directory)
        if not is_directory(scw_directory) then
            give back {ok: no, files: [], warnings: [], ignored: [], message: "Work tree directory does not exist: " + scw_directory}
        end
        if path_appears_symlink(scw_directory, nothing) then
            give back {ok: no, files: [], warnings: [], ignored: [], message: "Refusing to scan symlinked work tree: " + scw_directory}
        end
        give back scan_directory(scw_directory, "", [])
    end

    // Roll back work-tree entries with no-follow atomic replacement. Never
    // write through a symlink an attacker may have swapped in during checkout.
    to restore_checkout_path(rcp_full, rcp_existed, rcp_previous)
        if rcp_existed is yes then
            set rcp_written to atomic_write_text(rcp_full, rcp_previous)
            give back {ok: rcp_written.ok, message: rcp_written.message}
        end
        if path_entry_exists(rcp_full) then
            if remove_if_exists(rcp_full) is no then
                give back {ok: no, message: "Cannot remove newly created checkout file: " + rcp_full}
            end
        end
        give back {ok: yes, message: ""}
    end

    to rollback_checkout_state(rbs_done, rbs_removed, rbs_index_path, rbs_index_existed, rbs_index_text)
        set rbs_errors to []
        for each rbs_undo in rbs_done
            set rbs_restored to restore_checkout_path(rbs_undo.full, rbs_undo.existed, rbs_undo.previous)
            if rbs_restored.ok is no then
                set rbs_errors to push(rbs_errors, rbs_undo.full)
            end
        end
        for each rbs_restore in rbs_removed
            set rbs_restored_stale to atomic_write_text(rbs_restore.full, rbs_restore.content)
            if rbs_restored_stale.ok is no then
                set rbs_errors to push(rbs_errors, rbs_restore.full)
            end
        end
        if rbs_index_path is not "" then
            if rbs_index_existed is yes then
                set rbs_index_written to atomic_write_text(rbs_index_path, rbs_index_text)
                if rbs_index_written.ok is no then
                    set rbs_errors to push(rbs_errors, rbs_index_path)
                end
            else if path_entry_exists(rbs_index_path) then
                if remove_if_exists(rbs_index_path) is no then
                    set rbs_errors to push(rbs_errors, rbs_index_path)
                end
            end
        end
        give back rbs_errors
    end

    to rollback_suffix(rbs_errors)
        if length(rbs_errors) is 0 then
            give back " (checkout rolled back)"
        end
        give back " (checkout rollback incomplete for " + join(rbs_errors, ", ") + ")"
    end

    to metadata_write_path_safe(mwp_path)
        if path_entry_exists(mwp_path) and path_appears_symlink(mwp_path, nothing) then
            give back {ok: no, message: "Refusing to write through symlink: " + mwp_path}
        end
        set mwp_parent to to_text(path.parent(mwp_path))
        if path_appears_symlink(mwp_parent, nothing) then
            give back {ok: no, message: "Refusing to write through symlinked parent: " + mwp_parent}
        end
        if path_has_symlink_ancestor(mwp_path) then
            give back {ok: no, message: "Refusing to write through a symlinked ancestor: " + mwp_path}
        end
        give back {ok: yes, message: ""}
    end

    to commit_objects_rollback(cor_repo, cor_existed, cor_text, cor_index_existed, cor_index_text)
        set cor_errors to []
        if cor_existed is yes then
            set cor_restored to atomic_write_text(cor_repo.objects_path, cor_text)
            if cor_restored.ok is no then
                set cor_errors to push(cor_errors, "objects database")
            end
        else if path_entry_exists(cor_repo.objects_path) then
            if remove_if_exists(cor_repo.objects_path) is no then
                set cor_errors to push(cor_errors, "objects database")
            end
        end
        if cor_index_existed is yes then
            set cor_index_restored to atomic_write_text(cor_repo.object_index_path, cor_index_text)
            if cor_index_restored.ok is no then
                set cor_errors to push(cor_errors, "object index")
            end
        else if path_entry_exists(cor_repo.object_index_path) then
            if remove_if_exists(cor_repo.object_index_path) is no then
                set cor_errors to push(cor_errors, "object index")
            end
        end
        give back cor_errors
    end

    to commit_rollback_message(crm_message, crm_errors)
        if length(crm_errors) is 0 then
            give back crm_message
        end
        give back crm_message + " (object rollback failed for " + join(crm_errors, ", ") + ")"
    end

    to commit_head_rollback(chr_repo, chr_head)
        set chr_errors to []
        if chr_head.name is "HEAD" then
            if chr_head.id is nothing then
                set chr_restored to set_head(chr_repo, DEFAULT_HEAD)
            else
                set chr_restored to set_head(chr_repo, chr_head.id)
            end
            if chr_restored.ok is no then
                set chr_errors to push(chr_errors, "HEAD")
            end
        else
            if chr_head.id is nothing then
                set chr_removed to ref_delete(chr_repo, chr_head.name)
                if chr_removed.ok is no then
                    set chr_errors to push(chr_errors, chr_head.name)
                end
            else
                set chr_restored_ref to ref_set(chr_repo, chr_head.name, chr_head.id)
                if chr_restored_ref.ok is no then
                    set chr_errors to push(chr_errors, chr_head.name)
                end
            end
        end
        give back chr_errors
    end

    to commit_work_tree_unlocked(cwt_repo, cwt_message, cwt_author, cwt_timestamp)
        // Validate HEAD, author and metadata write paths before appending
        // objects so predictable failures leave no unreachable objects behind.
        set cwt_head to head_commit(cwt_repo)
        if cwt_head.ok is no then
            give back {ok: no, id: "", tree: "", commit: nothing, files: [], message: cwt_head.message}
        end
        set cwt_author_checked to normalize_author(cwt_author, cwt_timestamp)
        if cwt_author_checked.ok is no then
            give back {ok: no, id: "", tree: "", commit: nothing, files: [], message: cwt_author_checked.message}
        end
        if not is_text(cwt_message) then
            give back {ok: no, id: "", tree: "", commit: nothing, files: [], message: "Commit message must be text."}
        end
        set cwt_path_checks to [cwt_repo.index_path, cwt_repo.refs_path, cwt_repo.head_path]
        for each cwt_meta_path in cwt_path_checks
            set cwt_path_safe to metadata_write_path_safe(cwt_meta_path)
            if cwt_path_safe.ok is no then
                give back {ok: no, id: "", tree: "", commit: nothing, files: [], message: cwt_path_safe.message}
            end
        end
        set cwt_scan to scan_work_tree(cwt_repo.work_tree)
        if cwt_scan.ok is no then
            give back {ok: no, id: "", tree: "", commit: nothing, files: [], message: cwt_scan.message}
        end
        set cwt_objects_existed to no
        set cwt_objects_before to ""
        if files.exists(cwt_repo.objects_path) then
            if path_text_size_bounded(cwt_repo.objects_path, MAX_OBJECT_DB_BYTES) is no then
                give back {ok: no, id: "", tree: "", commit: nothing, files: cwt_scan.files, message: "Object database exceeds the maximum size."}
            end
            set cwt_objects_existed to yes
            try
                set cwt_objects_before to files.read(cwt_repo.objects_path)
            catch error of Error cwt_snap_problem
                give back {ok: no, id: "", tree: "", commit: nothing, files: cwt_scan.files, message: "Cannot snapshot object database: " + cwt_snap_problem.message}
            end
        end
        set cwt_obj_index_existed to no
        set cwt_obj_index_before to ""
        if files.exists(cwt_repo.object_index_path) then
            if path_text_size_bounded(cwt_repo.object_index_path, MAX_OBJECT_DB_BYTES) is no then
                give back {ok: no, id: "", tree: "", commit: nothing, files: cwt_scan.files, message: "Object index exceeds the maximum size."}
            end
            set cwt_obj_index_existed to yes
            try
                set cwt_obj_index_before to files.read(cwt_repo.object_index_path)
            catch error of Error cwt_snap_idx_problem
                give back {ok: no, id: "", tree: "", commit: nothing, files: cwt_scan.files, message: "Cannot snapshot object index: " + cwt_snap_idx_problem.message}
            end
        end
        set cwt_tree to write_tree_from_files(cwt_repo, cwt_scan.files)
        if cwt_tree.ok is no then
            set cwt_rb to commit_objects_rollback(cwt_repo, cwt_objects_existed, cwt_objects_before, cwt_obj_index_existed, cwt_obj_index_before)
            give back {ok: no, id: "", tree: "", commit: nothing, files: cwt_scan.files, message: commit_rollback_message(cwt_tree.message, cwt_rb)}
        end
        set cwt_parents to []
        if cwt_head.id is not nothing then
            set cwt_parents to [cwt_head.id]
        end
        set cwt_commit to write_commit(cwt_repo, cwt_tree.id, cwt_parents, cwt_author, cwt_message, cwt_timestamp)
        if cwt_commit.ok is no then
            set cwt_rb to commit_objects_rollback(cwt_repo, cwt_objects_existed, cwt_objects_before, cwt_obj_index_existed, cwt_obj_index_before)
            give back {ok: no, id: "", tree: cwt_tree.id, commit: nothing, files: cwt_scan.files, message: commit_rollback_message(cwt_commit.message, cwt_rb)}
        end
        set cwt_updated to update_head(cwt_repo, cwt_commit.id)
        if cwt_updated.ok is no then
            set cwt_rb to commit_head_rollback(cwt_repo, cwt_head)
            set cwt_obj_rb to commit_objects_rollback(cwt_repo, cwt_objects_existed, cwt_objects_before, cwt_obj_index_existed, cwt_obj_index_before)
            set cwt_rb_all to cwt_rb
            for each cwt_obj_err in cwt_obj_rb
                set cwt_rb_all to push(cwt_rb_all, cwt_obj_err)
            end
            give back {ok: no, id: cwt_commit.id, tree: cwt_tree.id, commit: cwt_commit.commit, files: cwt_scan.files, message: commit_rollback_message(cwt_updated.message, cwt_rb_all)}
        end
        set cwt_flat to flatten_tree(cwt_repo, cwt_tree.id)
        if cwt_flat.ok is no then
            set cwt_rb to commit_head_rollback(cwt_repo, cwt_head)
            set cwt_obj_rb to commit_objects_rollback(cwt_repo, cwt_objects_existed, cwt_objects_before, cwt_obj_index_existed, cwt_obj_index_before)
            set cwt_rb_all to cwt_rb
            for each cwt_obj_err in cwt_obj_rb
                set cwt_rb_all to push(cwt_rb_all, cwt_obj_err)
            end
            give back {ok: no, id: cwt_commit.id, tree: cwt_tree.id, commit: cwt_commit.commit, files: cwt_scan.files, message: commit_rollback_message(cwt_flat.message, cwt_rb_all)}
        end
        set cwt_indexed to write_index(cwt_repo, cwt_flat.entries)
        if cwt_indexed.ok is no then
            set cwt_rb to commit_head_rollback(cwt_repo, cwt_head)
            set cwt_obj_rb to commit_objects_rollback(cwt_repo, cwt_objects_existed, cwt_objects_before, cwt_obj_index_existed, cwt_obj_index_before)
            set cwt_rb_all to cwt_rb
            for each cwt_obj_err in cwt_obj_rb
                set cwt_rb_all to push(cwt_rb_all, cwt_obj_err)
            end
            give back {ok: no, id: cwt_commit.id, tree: cwt_tree.id, commit: cwt_commit.commit, files: cwt_scan.files, message: commit_rollback_message(cwt_indexed.message, cwt_rb_all)}
        end
        give back {ok: yes, id: cwt_commit.id, tree: cwt_tree.id, commit: cwt_commit.commit, files: cwt_scan.files, warnings: cwt_scan.warnings, message: ""}
    end

    to commit_work_tree(cwt_repo, cwt_message, cwt_author, cwt_timestamp)
        set cwt_guard to mutation_begin(cwt_repo)
        if cwt_guard.ok is no then
            give back {ok: no, id: "", tree: "", commit: nothing, files: [], message: cwt_guard.message}
        end
        set cwt_repo.write_token to cwt_guard.token
        set cwt_result to commit_work_tree_unlocked(cwt_repo, cwt_message, cwt_author, cwt_timestamp)
        give back mutation_finish(cwt_repo, cwt_guard, cwt_result)
    end

    to commit(cmt_repo, cmt_message, cmt_author, cmt_timestamp)
        give back commit_work_tree(cmt_repo, cmt_message, cmt_author, cmt_timestamp)
    end

    to checkout_unlocked(cko_repo, cko_id, cko_target)
        set cko_read to read_object(cko_repo, cko_id)
        if cko_read.ok is no then
            give back {ok: no, id: cko_id, target: "", files: 0, paths: [], entries: [], message: cko_read.message}
        end
        set cko_tree_id to cko_id
        set cko_is_commit to no
        if cko_read.obj.type is OBJECT_COMMIT then
            set cko_tree_id to cko_read.obj.tree
            set cko_is_commit to yes
        else if cko_read.obj.type is not OBJECT_TREE then
            give back {ok: no, id: cko_id, target: "", files: 0, paths: [], entries: [], message: "Checkout needs a commit or tree obj: " + cko_id}
        end
        set cko_flat to flatten_tree(cko_repo, cko_tree_id)
        if cko_flat.ok is no then
            give back {ok: no, id: cko_id, target: "", files: 0, paths: [], entries: [], message: cko_flat.message}
        end
        set cko_safe_target to safe_target_path(cko_repo, cko_target)
        if cko_safe_target.ok is no then
            give back {ok: no, id: cko_id, target: "", files: 0, paths: [], entries: cko_flat.entries, message: cko_safe_target.message}
        end
        set cko_destination to cko_safe_target.path
        if not is_directory(cko_destination) then
            give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Checkout target directory does not exist: " + cko_destination}
        end
        if path_appears_symlink(cko_destination, nothing) then
            give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Refusing to check out into symlinked target: " + cko_destination}
        end
        if path_has_symlink_ancestor(cko_destination) then
            give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Refusing to check out through a symlinked ancestor: " + cko_destination}
        end
        // Validate every file and parent directory before touching the
        // work tree so a bad tree cannot leave a half-written checkout.
        set cko_plan to []
        set cko_planned_paths to []
        set cko_planned_lookup to lookup_new()
        for each cko_entry in cko_flat.entries
            if cko_entry.mode is MODE_SUBMODULE then
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot check out submodule entry " + cko_entry.path + ": core submodule support is unavailable."}
            end
            if cko_entry.type is not OBJECT_TREE and cko_entry.type is not OBJECT_COMMIT then
                // Redblue exposes no symlink-creation API. Writing a MODE_LINK
                // blob as a regular file would silently change its meaning, so
                // fail the whole checkout during preflight instead.
                if cko_entry.mode is MODE_LINK then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot check out symlink entry " + cko_entry.path + ": core symlink creation is unavailable."}
                end
                set cko_full to join_path(cko_destination, cko_entry.path)
                set cko_parent to to_text(path.parent(cko_full))
                if not is_directory(cko_parent) then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot check out " + cko_entry.path + ": directory does not exist: " + cko_parent}
                end
                if path_appears_symlink(cko_parent, nothing) then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot check out " + cko_entry.path + ": parent directory is a symlink: " + cko_parent}
                end
                set cko_comp to has_symlink_component(cko_destination, cko_entry.path)
                if cko_comp.ok is yes then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot check out " + cko_entry.path + ": symlink in path: " + cko_comp.path}
                end
                if files.exists(cko_full) and is_directory(cko_full) then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot check out " + cko_entry.path + ": a directory already exists at " + cko_full}
                end
                if files.exists(cko_full) and path_appears_symlink(cko_full, nothing) then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot check out " + cko_entry.path + ": refusing to overwrite symlink: " + cko_full}
                end
                if path_entry_exists(cko_full) and path_stat_is_regular_file(path_lstat_safe(cko_full)) is no then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot check out " + cko_entry.path + ": refusing to overwrite non-regular file: " + cko_full}
                end
                set cko_blob to read_blob(cko_repo, cko_entry.id)
                if cko_blob.ok is no then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: cko_blob.message}
                end
                set cko_existed to no
                set cko_previous to ""
                if files.exists(cko_full) then
                    if path_text_size_bounded(cko_full, MAX_OBJECT_RECORD_BYTES) is no then
                        give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot read existing file " + cko_full + ": file exceeds the maximum size"}
                    end
                    set cko_existed to yes
                    try
                        set cko_previous to files.read(cko_full)
                    catch error of Error cko_previous_problem
                        give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot read existing file " + cko_full + ": " + cko_previous_problem.message}
                    end
                end
                set cko_plan to push(cko_plan, {path: cko_entry.path, full: cko_full, content: cko_blob.content, mode: cko_entry.mode, existed: cko_existed, previous: cko_previous})
                set cko_planned_paths to push(cko_planned_paths, cko_entry.path)
                set cko_planned_lookup to lookup_add(cko_planned_lookup, cko_entry.path)
            end
        end
        // Plan stale-file removal only inside the repository work tree and
        // only for paths that were tracked in the previous index. Untracked
        // files keep their contents, and external checkout targets are never
        // pruned.
        set cko_stale to []
        set cko_target_clean to trim(cko_destination)
        set cko_work_clean to trim(cko_repo.work_tree)
        while length(cko_target_clean) > 1 and ends_with(cko_target_clean, "/")
            set cko_target_clean to text.slice(cko_target_clean, 0, length(cko_target_clean) - 1)
        end
        while length(cko_work_clean) > 1 and ends_with(cko_work_clean, "/")
            set cko_work_clean to text.slice(cko_work_clean, 0, length(cko_work_clean) - 1)
        end
        set cko_in_work_tree to no
        if cko_target_clean is cko_work_clean or starts_with(cko_target_clean, cko_work_clean + "/") then
            set cko_in_work_tree to yes
        end
        set cko_old_paths to []
        set cko_old_lookup to lookup_new()
        if cko_in_work_tree is yes then
            set cko_old_index to read_index(cko_repo)
            if cko_old_index.ok is yes then
                for each cko_old_entry in cko_old_index.entries
                    set cko_old_paths to push(cko_old_paths, cko_old_entry.path)
                    set cko_old_lookup to lookup_add(cko_old_lookup, cko_old_entry.path)
                end
            end
        end
        set cko_scan to scan_directory(cko_destination, "", [])
        if cko_scan.ok is no then
            give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot scan checkout target: " + cko_scan.message}
        end
        for each cko_existing in cko_scan.files
            if cko_in_work_tree is yes and lookup_has(cko_old_lookup, cko_existing.path) and not lookup_has(cko_planned_lookup, cko_existing.path) then
                set cko_stale_full to join_path(cko_destination, cko_existing.path)
                if files.exists(cko_stale_full) and path_appears_symlink(cko_stale_full, nothing) then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Refusing to remove symlink during checkout: " + cko_stale_full}
                end
                if path_entry_exists(cko_stale_full) and path_stat_is_regular_file(path_lstat_safe(cko_stale_full)) is no then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Refusing to remove non-regular file during checkout: " + cko_stale_full}
                end
                set cko_stale_parent to to_text(path.parent(cko_stale_full))
                if path_appears_symlink(cko_stale_parent, nothing) then
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Refusing to remove file through symlinked parent during checkout: " + cko_stale_parent}
                end
                set cko_stale to push(cko_stale, {path: cko_existing.path, full: cko_stale_full, content: cko_existing.content})
            end
        end
        set cko_old_index_existed to files.exists(cko_repo.index_path)
        set cko_old_index_text to ""
        if cko_old_index_existed is yes then
            if path_text_size_bounded(cko_repo.index_path, MAX_INDEX_BYTES) is no then
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot snapshot existing index: file exceeds the maximum size"}
            end
            if path_appears_symlink(cko_repo.index_path, nothing) then
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Refusing to update symlinked index: " + cko_repo.index_path}
            end
            try
                set cko_old_index_text to files.read(cko_repo.index_path)
            catch error of Error cko_old_index_problem
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot snapshot index before checkout: " + cko_old_index_problem.message}
            end
        end
        set cko_paths to []
        set cko_done to []
        set cko_removed to []
        // Remove stale files first, but record content for rollback.
        for each cko_stale_item in cko_stale
            // Re-validate the lstat kind, symlink state and ancestors immediately
            // before deletion through remove_if_exists; a path swapped after
            // preflight must not be unlinked outside the intended work tree.
            if path_appears_symlink(cko_stale_item.full, nothing) then
                set cko_rb to rollback_checkout_state([], cko_removed, "", no, "")
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Refusing to remove symlink during checkout: " + cko_stale_item.full + rollback_suffix(cko_rb)}
            end
            if path_entry_exists(cko_stale_item.full) and path_stat_is_regular_file(path_lstat_safe(cko_stale_item.full)) is no then
                set cko_rb to rollback_checkout_state([], cko_removed, "", no, "")
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Refusing to remove non-regular file during checkout: " + cko_stale_item.full + rollback_suffix(cko_rb)}
            end
            if path_has_symlink_ancestor(cko_stale_item.full) then
                set cko_rb to rollback_checkout_state([], cko_removed, "", no, "")
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Refusing to remove stale file through unsafe ancestor: " + cko_stale_item.full + rollback_suffix(cko_rb)}
            end
            if remove_if_exists(cko_stale_item.full) is no then
                set cko_rb to rollback_checkout_state([], cko_removed, "", no, "")
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot remove stale file " + cko_stale_item.full + rollback_suffix(cko_rb)}
            end
            set cko_removed to push(cko_removed, cko_stale_item)
        end
        for each cko_item in cko_plan
            // Re-check symlink at write time to narrow TOCTOU window.
            if files.exists(cko_item.full) and path_appears_symlink(cko_item.full, nothing) then
                set cko_rb to rollback_checkout_state(cko_done, cko_removed, "", no, "")
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Refusing to overwrite symlink: " + cko_item.full + rollback_suffix(cko_rb)}
            end
            set cko_tmp to unique_temp_path(cko_item.full, "checkout")
            if cko_tmp is "" then
                set cko_rb to rollback_checkout_state(cko_done, cko_removed, "", no, "")
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot choose temporary path for " + cko_item.full + rollback_suffix(cko_rb)}
            end
            if write_temp_verified(cko_tmp, cko_item.content) is no then
                set cko_rb to rollback_checkout_state(cko_done, cko_removed, "", no, "")
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot stage temporary file for " + cko_item.full + rollback_suffix(cko_rb)}
            end
            try
                if path_entry_exists(cko_item.full) and path_appears_symlink(cko_item.full, nothing) then
                    temp_cleanup(cko_tmp)
                    set cko_rb to rollback_checkout_state(cko_done, cko_removed, "", no, "")
                    give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Refusing to overwrite symlink: " + cko_item.full + rollback_suffix(cko_rb)}
                end
                // rename replaces the destination name atomically; it does not follow
                // a symlink target, which prevents write-through-symlink escapes.
                files.rename(cko_tmp, cko_item.full)
            catch error of Error cko_problem
                temp_cleanup(cko_tmp)
                set cko_rb to rollback_checkout_state(cko_done, cko_removed, "", no, "")
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot write " + cko_item.full + ": " + cko_problem.message + rollback_suffix(cko_rb)}
            end
            set cko_done to push(cko_done, cko_item)
            if path_text_size_bounded(cko_item.full, MAX_OBJECT_RECORD_BYTES) is no then
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot verify checkout file " + cko_item.full + ": file exceeds the maximum size"}
            end
            set cko_installed to ""
            try
                set cko_installed to files.read(cko_item.full)
            catch error of Error cko_verify_problem
                set cko_rb to rollback_checkout_state(cko_done, cko_removed, "", no, "")
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Cannot verify checked out file " + cko_item.full + ": " + cko_verify_problem.message + rollback_suffix(cko_rb)}
            end
            if path_appears_symlink(cko_item.full, nothing) or cko_installed is not cko_item.content then
                set cko_rb to rollback_checkout_state(cko_done, cko_removed, "", no, "")
                give back {ok: no, id: cko_id, target: cko_destination, files: 0, paths: [], entries: cko_flat.entries, message: "Checkout verification failed for " + cko_item.full + rollback_suffix(cko_rb)}
            end
            set cko_paths to push(cko_paths, cko_item.path)
        end
        set cko_indexed to write_index(cko_repo, cko_flat.entries)
        if cko_indexed.ok is no then
            // Roll back work tree and the previous index so a failed final
            // commit point cannot leave a mixed checkout state.
            set cko_rb to rollback_checkout_state(cko_done, cko_removed, cko_repo.index_path, cko_old_index_existed, cko_old_index_text)
            give back {ok: no, id: cko_id, target: cko_destination, files: length(cko_paths), paths: cko_paths, entries: cko_flat.entries, message: cko_indexed.message + rollback_suffix(cko_rb)}
        end
        if cko_is_commit is yes then
            set cko_updated to update_head(cko_repo, cko_id)
            if cko_updated.ok is no then
                set cko_rb to rollback_checkout_state(cko_done, cko_removed, cko_repo.index_path, cko_old_index_existed, cko_old_index_text)
                give back {ok: no, id: cko_id, target: cko_destination, files: length(cko_paths), paths: cko_paths, entries: cko_flat.entries, message: cko_updated.message + rollback_suffix(cko_rb)}
            end
        end
        give back {ok: yes, id: cko_id, target: cko_destination, files: length(cko_paths), paths: cko_paths, entries: cko_flat.entries, message: ""}
    end

    to checkout(cko_repo, cko_id, cko_target)
        set cko_guard to mutation_begin(cko_repo)
        if cko_guard.ok is no then
            give back {ok: no, id: cko_id, target: "", files: 0, paths: [], entries: [], message: cko_guard.message}
        end
        set cko_repo.write_token to cko_guard.token
        set cko_result to checkout_unlocked(cko_repo, cko_id, cko_target)
        give back mutation_finish(cko_repo, cko_guard, cko_result)
    end

    to restore_tree(rst_repo, rst_tree_id, rst_target)
        give back checkout(rst_repo, rst_tree_id, rst_target)
    end

    // ---- history and status ------------------------------------------------

    to history_limited(lgh_repo, lgh_start, lgh_limit)
        set lgh_effective to MAX_HISTORY_COMMITS
        set lgh_explicit to no
        if lgh_limit is not nothing then
            if not is_number(lgh_limit) or (lgh_limit - lgh_limit) is not 0 then
                give back {ok: no, commits: [], message: "History limit must be a finite whole number."}
            end
            if floor(lgh_limit) is not lgh_limit then
                give back {ok: no, commits: [], message: "History limit must be a whole number."}
            end
            if lgh_limit < 0 then
                give back {ok: no, commits: [], message: "History limit must be non-negative."}
            end
            if lgh_limit > MAX_HISTORY_COMMITS then
                give back {ok: no, commits: [], message: "History limit exceeds maximum of " + to_text(MAX_HISTORY_COMMITS) + " commits."}
            end
            set lgh_effective to floor(lgh_limit)
            set lgh_explicit to yes
        end
        if lgh_explicit is yes and lgh_effective is 0 then
            give back {ok: yes, commits: [], message: ""}
        end
        set lg_current to lgh_start
        if lg_current is nothing then
            set lg_head to head_commit(lgh_repo)
            if lg_head.ok is no then
                give back {ok: no, commits: [], message: lg_head.message}
            end
            set lg_current to lg_head.id
        else if is_text(lg_current) and not object_exists(lgh_repo, lg_current) then
            // History callers may name a branch, tag, HEAD or abbreviated ref
            // instead of an exact commit id, so resolve those names first.
            set lg_resolved to resolve_ref(lgh_repo, lg_current)
            if lg_resolved.ok is yes and lg_resolved.id is not nothing then
                set lg_current to lg_resolved.id
            end
        end
        set lg_commits to []
        set lg_seen to lookup_new()
        while lg_current is not nothing
            if lookup_has(lg_seen, lg_current) then
                set lg_current to nothing
            else
                set lg_seen to lookup_add(lg_seen, lg_current)
                set lg_read to read_commit(lgh_repo, lg_current)
                if lg_read.ok is no then
                    give back {ok: no, commits: lg_commits, message: lg_read.message}
                end
                set lg_commits to push(lg_commits, {id: lg_current, tree: lg_read.commit.tree, parents: lg_read.commit.parents, author: lg_read.commit.author, committer: lg_read.commit.committer, message: lg_read.commit.message})
                set lg_parents to lg_read.commit.parents
                if length(lg_commits) >= lgh_effective then
                    if lgh_explicit is yes then
                        give back {ok: yes, commits: lg_commits, message: ""}
                    end
                    if length(lg_parents) > 0 and not lookup_has(lg_seen, lg_parents[0]) then
                        give back {ok: no, commits: lg_commits, message: "History exceeds maximum of " + to_text(MAX_HISTORY_COMMITS) + " commits."}
                    end
                    set lg_current to nothing
                else if length(lg_parents) > 0 then
                    set lg_current to lg_parents[0]
                else
                    set lg_current to nothing
                end
            end
        end
        give back {ok: yes, commits: lg_commits, message: ""}
    end

    to history(lg_repo, lg_start)
        give back history_limited(lg_repo, lg_start, nothing)
    end

    to rev_list(rvl_repo, rvl_start, rvl_limit)
        set rvl_effective to MAX_REV_LIST_COMMITS
        set rvl_explicit to no
        if rvl_limit is not nothing then
            if not is_number(rvl_limit) or (rvl_limit - rvl_limit) is not 0 then
                give back {ok: no, ids: [], message: "rev-list limit must be a finite whole number."}
            end
            if floor(rvl_limit) is not rvl_limit then
                give back {ok: no, ids: [], message: "rev-list limit must be a whole number."}
            end
            if rvl_limit < 0 then
                give back {ok: no, ids: [], message: "rev-list limit must be non-negative."}
            end
            if rvl_limit > MAX_REV_LIST_COMMITS then
                give back {ok: no, ids: [], message: "rev-list limit exceeds maximum of " + to_text(MAX_REV_LIST_COMMITS) + " commits."}
            end
            set rvl_effective to floor(rvl_limit)
            set rvl_explicit to yes
        end
        if rvl_explicit is yes and rvl_effective is 0 then
            give back {ok: yes, ids: [], message: ""}
        end
        set rvl_start_id to nothing
        if rvl_start is nothing then
            set rvl_head to head_commit(rvl_repo)
            if rvl_head.ok is no then
                give back {ok: no, ids: [], message: rvl_head.message}
            end
            if rvl_head.id is not nothing then
                set rvl_start_id to rvl_head.id
            end
        else
            set rvl_resolved to resolve_ref(rvl_repo, rvl_start)
            if rvl_resolved.ok is no then
                give back {ok: no, ids: [], message: rvl_resolved.message}
            end
            set rvl_start_id to rvl_resolved.id
        end
        set rvl_ids to []
        if rvl_start_id is nothing then
            give back {ok: yes, ids: [], message: ""}
        end
        set rvl_stack to [rvl_start_id]
        set rvl_seen to lookup_new()
        while length(rvl_stack) > 0
            set rvl_id to rvl_stack[length(rvl_stack) - 1]
            set rvl_stack to take(rvl_stack, length(rvl_stack) - 1)
            if not lookup_has(rvl_seen, rvl_id) then
                set rvl_seen to lookup_add(rvl_seen, rvl_id)
                set rvl_read to read_commit(rvl_repo, rvl_id)
                if rvl_read.ok is no then
                    give back {ok: no, ids: rvl_ids, message: rvl_read.message}
                end
                set rvl_ids to push(rvl_ids, rvl_id)
                if length(rvl_ids) >= rvl_effective then
                    if rvl_explicit is yes then
                        give back {ok: yes, ids: rvl_ids, message: ""}
                    end
                    set rvl_more to no
                    for each rvl_pending in rvl_stack
                        if not lookup_has(rvl_seen, rvl_pending) then
                            set rvl_more to yes
                        end
                    end
                    for each rvl_parent in rvl_read.commit.parents
                        if not lookup_has(rvl_seen, rvl_parent) then
                            set rvl_more to yes
                        end
                    end
                    if rvl_more is yes then
                        give back {ok: no, ids: rvl_ids, message: "rev-list exceeds maximum of " + to_text(MAX_REV_LIST_COMMITS) + " commits."}
                    end
                    give back {ok: yes, ids: rvl_ids, message: ""}
                end
                set rvl_parents to rvl_read.commit.parents
                set rvl_parent_index to length(rvl_parents) - 1
                while rvl_parent_index >= 0
                    set rvl_stack to push(rvl_stack, rvl_parents[rvl_parent_index])
                    set rvl_parent_index to rvl_parent_index - 1
                end
            end
        end
        give back {ok: yes, ids: rvl_ids, message: ""}
    end

    to find_entry_by_path(feb_entries, feb_path)
        for each feb_entry in feb_entries
            if feb_entry.path is feb_path then
                give back feb_entry
            end
        end
        give back nothing
    end

    to find_file_by_path(ffb_files, ffb_path)
        for each ffb_file in ffb_files
            if ffb_file.path is ffb_path then
                give back ffb_file
            end
        end
        give back nothing
    end

    to status(sts_repo)
        set sts_head to head_commit(sts_repo)
        if sts_head.ok is no then
            give back {ok: no, head: nothing, changed: [], missing: [], untracked: [], clean: no, message: sts_head.message}
        end
        set sts_committed to []
        if sts_head.id is not nothing then
            set sts_read to read_commit(sts_repo, sts_head.id)
            if sts_read.ok is no then
                give back {ok: no, head: sts_head.id, changed: [], missing: [], untracked: [], clean: no, message: sts_read.message}
            end
            set sts_flat to flatten_tree(sts_repo, sts_read.commit.tree)
            if sts_flat.ok is no then
                give back {ok: no, head: sts_head.id, changed: [], missing: [], untracked: [], clean: no, message: sts_flat.message}
            end
            set sts_committed to sts_flat.entries
        end
        set sts_index to read_index(sts_repo)
        if sts_index.ok is no then
            give back {ok: no, head: sts_head.id, changed: [], missing: [], untracked: [], clean: no, message: sts_index.message}
        end
        set sts_scan to scan_work_tree(sts_repo.work_tree)
        if sts_scan.ok is no then
            give back {ok: no, head: sts_head.id, changed: [], missing: [], untracked: [], clean: no, message: sts_scan.message}
        end
        set sts_changed to []
        set sts_untracked to []
        set sts_committed_lookup to lookup_new()
        for each sts_committed_entry in sts_committed
            set sts_committed_lookup to lookup_set(sts_committed_lookup, sts_committed_entry.path, sts_committed_entry)
        end
        set sts_index_lookup to lookup_new()
        for each sts_index_entry in sts_index.entries
            set sts_index_lookup to lookup_set(sts_index_lookup, sts_index_entry.path, sts_index_entry)
        end
        set sts_scan_lookup to lookup_new()
        for each sts_scan_entry in sts_scan.files
            set sts_scan_lookup to lookup_set(sts_scan_lookup, sts_scan_entry.path, sts_scan_entry)
        end
        for each sts_file in sts_scan.files
            set sts_blob_id to object_id({type: OBJECT_BLOB, content: sts_file.content})
            set sts_existing to lookup_get(sts_committed_lookup, sts_file.path)
            set sts_indexed to lookup_get(sts_index_lookup, sts_file.path)
            if sts_existing is nothing then
                if sts_indexed is nothing then
                    set sts_untracked to push(sts_untracked, sts_file.path)
                else
                    // A path staged in the index is tracked even before the
                    // first commit, so it is a modification rather than untracked.
                    set sts_changed to push(sts_changed, sts_file.path)
                end
            else if sts_indexed is not nothing then
                // Report both work-tree edits and index-only staged changes.
                if sts_existing.id is not sts_blob_id or sts_indexed.id is not sts_existing.id then
                    set sts_changed to push(sts_changed, sts_file.path)
                end
            end
        end
        set sts_missing to []
        set sts_missing_lookup to lookup_new()
        for each sts_entry in sts_committed
            if sts_entry.type is not OBJECT_TREE then
                if lookup_get(sts_scan_lookup, sts_entry.path) is nothing or lookup_get(sts_index_lookup, sts_entry.path) is nothing then
                    set sts_missing to push(sts_missing, sts_entry.path)
                    set sts_missing_lookup to lookup_add(sts_missing_lookup, sts_entry.path)
                end
            end
        end
        for each sts_idx_entry in sts_index.entries
            if lookup_get(sts_committed_lookup, sts_idx_entry.path) is nothing then
                if lookup_get(sts_scan_lookup, sts_idx_entry.path) is nothing then
                    if not lookup_has(sts_missing_lookup, sts_idx_entry.path) then
                        set sts_missing to push(sts_missing, sts_idx_entry.path)
                        set sts_missing_lookup to lookup_add(sts_missing_lookup, sts_idx_entry.path)
                    end
                end
            end
        end
        set sts_clean to no
        if length(sts_changed) is 0 and length(sts_missing) is 0 and length(sts_untracked) is 0 then
            set sts_clean to yes
        end
        give back {ok: yes, head: sts_head.id, changed: sort(sts_changed), missing: sort(sts_missing), untracked: sort(sts_untracked), clean: sts_clean, message: ""}
    end

    // ---- diffs --------------------------------------------------------------

    to diff_tree_id(dti_repo, dti_id)
        if is_blank_text(dti_id) then
            give back {ok: no, id: "", message: "Tree or commit id must be non-empty text."}
        end
        set dti_object_id to dti_id
        set dti_read to read_object(dti_repo, dti_id)
        if dti_read.ok is no then
            // Accept branch, tag and HEAD names in addition to raw object
            // ids so diff works with the same specifiers as log and rev-list.
            set dti_resolved to resolve_ref(dti_repo, dti_id)
            if dti_resolved.ok is yes and dti_resolved.id is not nothing then
                set dti_object_id to dti_resolved.id
                set dti_read to read_object(dti_repo, dti_resolved.id)
            end
        end
        if dti_read.ok is no then
            give back {ok: no, id: "", message: dti_read.message}
        end
        if dti_read.obj.type is OBJECT_TREE then
            give back {ok: yes, id: dti_object_id, message: ""}
        end
        if dti_read.obj.type is OBJECT_COMMIT then
            give back {ok: yes, id: dti_read.obj.tree, message: ""}
        end
        give back {ok: no, id: "", message: "Diff needs a commit or tree: " + dti_id}
    end

    to diff_flat_entries(dfe_from, dfe_to)
        set dfe_result to []
        set dfe_added to 0
        set dfe_deleted to 0
        set dfe_modified to 0
        set dfe_from_lookup to lookup_new()
        for each dfe_from_entry in dfe_from
            set dfe_from_lookup to lookup_set(dfe_from_lookup, dfe_from_entry.path, dfe_from_entry)
        end
        set dfe_to_lookup to lookup_new()
        for each dfe_to_entry in dfe_to
            set dfe_to_lookup to lookup_set(dfe_to_lookup, dfe_to_entry.path, dfe_to_entry)
        end
        for each dfe_entry in dfe_to
            set dfe_old to lookup_get(dfe_from_lookup, dfe_entry.path)
            if dfe_old is nothing then
                set dfe_result to push(dfe_result, {status: "A", path: dfe_entry.path, old_id: "", new_id: dfe_entry.id, old_mode: "", mode: dfe_entry.mode})
                set dfe_added to dfe_added + 1
            else if dfe_old.id is not dfe_entry.id or dfe_old.mode is not dfe_entry.mode then
                set dfe_result to push(dfe_result, {status: "M", path: dfe_entry.path, old_id: dfe_old.id, new_id: dfe_entry.id, old_mode: dfe_old.mode, mode: dfe_entry.mode})
                set dfe_modified to dfe_modified + 1
            end
        end
        for each dfe_entry in dfe_from
            if lookup_get(dfe_to_lookup, dfe_entry.path) is nothing then
                set dfe_result to push(dfe_result, {status: "D", path: dfe_entry.path, old_id: dfe_entry.id, new_id: "", old_mode: dfe_entry.mode, mode: ""})
                set dfe_deleted to dfe_deleted + 1
            end
        end
        give back {ok: yes, entries: sort(dfe_result, "path"), added: dfe_added, deleted: dfe_deleted, modified: dfe_modified, message: ""}
    end

    to diff_tree_ids(dtt_repo, dtt_from, dtt_to)
        set dtt_from_entries to []
        set dtt_from_label to ""
        if dtt_from is not nothing then
            set dtt_from_tree to diff_tree_id(dtt_repo, dtt_from)
            if dtt_from_tree.ok is no then
                give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: "", tip: dtt_to, message: dtt_from_tree.message}
            end
            set dtt_from_flat to flatten_tree(dtt_repo, dtt_from_tree.id)
            if dtt_from_flat.ok is no then
                give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: "", tip: dtt_to, message: dtt_from_flat.message}
            end
            set dtt_from_entries to dtt_from_flat.entries
            set dtt_from_label to dtt_from
        end
        set dtt_to_tree to diff_tree_id(dtt_repo, dtt_to)
        if dtt_to_tree.ok is no then
            give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: dtt_from_label, tip: dtt_to, message: dtt_to_tree.message}
        end
        set dtt_to_flat to flatten_tree(dtt_repo, dtt_to_tree.id)
        if dtt_to_flat.ok is no then
            give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: dtt_from_label, tip: dtt_to, message: dtt_to_flat.message}
        end
        set dtt_diff to diff_flat_entries(dtt_from_entries, dtt_to_flat.entries)
        give back {ok: yes, entries: dtt_diff.entries, added: dtt_diff.added, deleted: dtt_diff.deleted, modified: dtt_diff.modified, base: dtt_from_label, tip: dtt_to, message: ""}
    end

    to diff_work_tree(dwt_repo, dwt_base)
        set dwt_from_entries to []
        set dwt_from_label to ""
        set dwt_base_id to dwt_base
        if dwt_base_id is nothing then
            set dwt_head to head_commit(dwt_repo)
            if dwt_head.ok is no then
                give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: "", tip: "worktree", message: dwt_head.message}
            end
            set dwt_base_id to dwt_head.id
        end
        if dwt_base_id is not nothing then
            set dwt_tree to diff_tree_id(dwt_repo, dwt_base_id)
            if dwt_tree.ok is no then
                give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: "", tip: "worktree", message: dwt_tree.message}
            end
            set dwt_flat to flatten_tree(dwt_repo, dwt_tree.id)
            if dwt_flat.ok is no then
                give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: "", tip: "worktree", message: dwt_flat.message}
            end
            set dwt_from_entries to dwt_flat.entries
            set dwt_from_label to dwt_base_id
        end
        set dwt_scan to scan_work_tree(dwt_repo.work_tree)
        if dwt_scan.ok is no then
            give back {ok: no, entries: [], added: 0, deleted: 0, modified: 0, base: dwt_from_label, tip: "worktree", message: dwt_scan.message}
        end
        set dwt_to_entries to []
        for each dwt_file in dwt_scan.files
            set dwt_blob_id to object_id({type: OBJECT_BLOB, content: dwt_file.content})
            set dwt_to_entries to push(dwt_to_entries, {path: dwt_file.path, id: dwt_blob_id, mode: dwt_file.mode, type: OBJECT_BLOB})
        end
        set dwt_diff to diff_flat_entries(dwt_from_entries, dwt_to_entries)
        give back {ok: yes, entries: dwt_diff.entries, added: dwt_diff.added, deleted: dwt_diff.deleted, modified: dwt_diff.modified, base: dwt_from_label, tip: "worktree", message: ""}
    end

    // ---- formatting ---------------------------------------------------------

    to short_id(shd_id)
        if not is_text(shd_id) then
            give back ""
        end
        if length(shd_id) <= 7 then
            give back shd_id
        end
        give back text.slice(shd_id, 0, 7)
    end

    to first_line(fln_text)
        if not is_text(fln_text) then
            give back ""
        end
        set fln_index to text.index_of(fln_text, "\n")
        if fln_index is nothing then
            give back fln_text
        end
        give back text.slice(fln_text, 0, fln_index)
    end

    to format_object(fob_object)
        if fob_object.type is OBJECT_BLOB then
            give back fob_object.content
        end
        if fob_object.type is OBJECT_TREE then
            set fob_lines to []
            for each fob_entry in fob_object.entries
                set fob_lines to push(fob_lines, fob_entry.mode + " " + tree_kind(fob_entry.mode) + " " + fob_entry.id + "\t" + fob_entry.name)
            end
            give back join(fob_lines, "\n")
        end
        if fob_object.type is OBJECT_COMMIT then
            give back commit_body(fob_object)
        end
        give back json.stringify(fob_object)
    end

    to format_commit(fcm_id, fcm_commit)
        set fcm_name to "Redblue"
        set fcm_email to "redblue@example.invalid"
        set fcm_time to 0
        if is_record(fcm_commit.author) then
            if is_text(fcm_commit.author.name) then
                set fcm_name to fcm_commit.author.name
            end
            if is_text(fcm_commit.author.email) then
                set fcm_email to fcm_commit.author.email
            end
            if is_number(fcm_commit.author.time) then
                if (fcm_commit.author.time - fcm_commit.author.time) is 0 and fcm_commit.author.time >= 0 and fcm_commit.author.time <= MAX_TIMESTAMP then
                    set fcm_time to floor(fcm_commit.author.time)
                end
            end
        end
        set fcm_text to "commit " + fcm_id + "\n"
        if length(fcm_commit.parents) > 0 then
            set fcm_text to fcm_text + "Parents:"
            for each fcm_parent in fcm_commit.parents
                set fcm_text to fcm_text + " " + short_id(fcm_parent)
            end
            set fcm_text to fcm_text + "\n"
        end
        set fcm_text to fcm_text + "Author: " + fcm_name + " <" + fcm_email + ">\n"
        set fcm_text to fcm_text + "Date:   " + time_format(fcm_time, "%Y-%m-%d %H:%M:%S") + "\n\n"
        set fcm_text to fcm_text + fcm_commit.message
        give back fcm_text
    end

    to format_status(fst_status)
        set fst_lines to []
        for each fst_path in fst_status.changed
            set fst_lines to push(fst_lines, "modified:   " + fst_path)
        end
        for each fst_path in fst_status.missing
            set fst_lines to push(fst_lines, "deleted:    " + fst_path)
        end
        for each fst_path in fst_status.untracked
            set fst_lines to push(fst_lines, "untracked:  " + fst_path)
        end
        if length(fst_lines) is 0 then
            give back "nothing to commit, working tree clean"
        end
        give back join(fst_lines, "\n")
    end

    to format_diff(fdf_result, fdf_mode)
        set fdf_lines to []
        for each fdf_entry in fdf_result.entries
            if fdf_mode is "name-only" then
                set fdf_lines to push(fdf_lines, fdf_entry.path)
            else if fdf_mode is "name-status" then
                set fdf_lines to push(fdf_lines, fdf_entry.status + "\t" + fdf_entry.path)
            else if fdf_entry.status is "A" then
                set fdf_lines to push(fdf_lines, "added:    " + fdf_entry.path)
            else if fdf_entry.status is "D" then
                set fdf_lines to push(fdf_lines, "deleted:  " + fdf_entry.path)
            else
                set fdf_lines to push(fdf_lines, "modified: " + fdf_entry.path)
            end
        end
        if length(fdf_lines) is 0 then
            give back "no differences"
        end
        give back join(fdf_lines, "\n")
    end

    // ---- portable repository bundles ---------------------------------------

    to read_text_or(rto_path, rto_fallback)
        if path_appears_symlink(rto_path, nothing) then
            give back rto_fallback
        end
        if path_entry_exists(rto_path) and path_stat_is_regular_file(path_lstat_safe(rto_path)) is no then
            give back rto_fallback
        end
        if not files.exists(rto_path) then
            give back rto_fallback
        end
        try
            give back files.read(rto_path)
        catch error
            give back rto_fallback
        end
    end

    // Fail-closed metadata read used by bundle export/restore. A missing file
    // is an empty repository and yields the fallback, but an unreadable,
    // oversized or symlinked file is an error the caller must not paper over.
    to read_metadata_strict(rms_path, rms_fallback, rms_max_bytes)
        if not is_text(rms_path) then
            give back {ok: no, text: "", message: "Repository metadata path is invalid."}
        end
        if path_appears_symlink(rms_path, nothing) then
            give back {ok: no, text: "", message: "Refusing to read symlinked repository metadata: " + rms_path}
        end
        set rms_parent to to_text(path.parent(rms_path))
        if path_appears_symlink(rms_parent, nothing) then
            give back {ok: no, text: "", message: "Refusing to read repository metadata through a symlinked parent: " + rms_parent}
        end
        if path_entry_exists(rms_path) then
            set rms_stat to path_lstat_safe(rms_path)
            if rms_stat is nothing or path_stat_is_regular_file(rms_stat) is no then
                give back {ok: no, text: "", message: "Refusing to read non-regular repository metadata: " + rms_path}
            end
        end
        if not files.exists(rms_path) then
            give back {ok: yes, text: rms_fallback, message: ""}
        end
        if path_text_size_bounded(rms_path, rms_max_bytes) is no then
            give back {ok: no, text: "", message: "Repository metadata exceeds the maximum size: " + rms_path}
        end
        set rms_text to ""
        try
            set rms_text to files.read(rms_path)
        catch error of Error rms_problem
            give back {ok: no, text: "", message: "Cannot read repository metadata " + rms_path + ": " + rms_problem.message}
        end
        if not is_text(rms_text) then
            give back {ok: no, text: "", message: "Repository metadata is not text: " + rms_path}
        end
        if text_byte_length(rms_text) > rms_max_bytes then
            give back {ok: no, text: "", message: "Repository metadata exceeds the maximum size: " + rms_path}
        end
        give back {ok: yes, text: rms_text, message: ""}
    end

    to bundle_count_objects(bco_text)
        set bco_count to 0
        for each bco_line in text.split(bco_text, "\n")
            if trim(bco_line) is not "" then
                set bco_count to bco_count + 1
            end
        end
        give back bco_count
    end

    to export_bundle(exb_repo)
        set exb_safe to metadata_path_safe(exb_repo)
        if exb_safe.ok is no then
            give back {ok: no, text: "", objects: 0, message: exb_safe.message}
        end
        if not files.exists(exb_repo.objects_path) then
            give back {ok: no, text: "", objects: 0, message: "Object database does not exist."}
        end
        set exb_objects to read_metadata_strict(exb_repo.objects_path, "", MAX_OBJECT_DB_BYTES)
        if exb_objects.ok is no then
            give back {ok: no, text: "", objects: 0, message: "Cannot read object database: " + exb_objects.message}
        end
        set exb_refs to read_metadata_strict(exb_repo.refs_path, "[]", MAX_REF_BYTES)
        if exb_refs.ok is no then
            give back {ok: no, text: "", objects: 0, message: "Cannot read refs: " + exb_refs.message}
        end
        set exb_head_status to head_ref_status(exb_repo)
        if exb_head_status.ok is no then
            give back {ok: no, text: "", objects: 0, message: "Cannot read HEAD: " + exb_head_status.message}
        end
        set exb_head to read_metadata_strict(exb_repo.head_path, DEFAULT_HEAD, MAX_REF_BYTES)
        if exb_head.ok is no then
            give back {ok: no, text: "", objects: 0, message: "Cannot read HEAD: " + exb_head.message}
        end
        set exb_index to read_metadata_strict(exb_repo.index_path, "[]", MAX_INDEX_BYTES)
        if exb_index.ok is no then
            give back {ok: no, text: "", objects: 0, message: "Cannot read index: " + exb_index.message}
        end
        set exb_bundle to {format: BUNDLE_FORMAT, version: BUNDLE_VERSION, objects: exb_objects.text, refs: exb_refs.text, head: exb_head.text, index: exb_index.text}
        give back {ok: yes, text: json.stringify(exb_bundle), objects: bundle_count_objects(exb_objects.text), message: ""}
    end

    to bundle_object_type(bot_types, bot_id)
        for each bot_item in bot_types
            if bot_item.id is bot_id then
                give back bot_item.type
            end
        end
        give back ""
    end

    to bundle_reference_errors(bre_objects, bre_types)
        set bre_errors to []
        set bre_maptypes to lookup_new()
        for each bre_type_item in bre_types
            set bre_maptypes to lookup_set(bre_maptypes, bre_type_item.id, bre_type_item.type)
        end
        for each bre_item in bre_objects
            set bre_id to bre_item.id
            set bre_obj to bre_item.obj
            if bre_obj.type is OBJECT_TREE then
                for each bre_entry in bre_obj.entries
                    set bre_kind to tree_kind(bre_entry.mode)
                    set bre_ref_type to value_or(lookup_get(bre_maptypes, bre_entry.id), "")
                    if bre_ref_type is "" then
                        set bre_errors to push(bre_errors, "Bundle tree " + short_id(bre_id) + " entry '" + bre_entry.name + "' references missing object: " + bre_entry.id)
                    else if bre_ref_type is not bre_kind then
                        set bre_errors to push(bre_errors, "Bundle tree " + short_id(bre_id) + " entry '" + bre_entry.name + "' expects " + bre_kind + " but points to " + bre_ref_type + ": " + bre_entry.id)
                    end
                end
            else if bre_obj.type is OBJECT_COMMIT then
                set bre_tree_type to value_or(lookup_get(bre_maptypes, bre_obj.tree), "")
                if bre_tree_type is "" then
                    set bre_errors to push(bre_errors, "Bundle commit " + short_id(bre_id) + " references missing tree: " + bre_obj.tree)
                else if bre_tree_type is not OBJECT_TREE then
                    set bre_errors to push(bre_errors, "Bundle commit " + short_id(bre_id) + " tree is not a tree: " + bre_obj.tree)
                end
                for each bre_parent in bre_obj.parents
                    set bre_parent_type to value_or(lookup_get(bre_maptypes, bre_parent), "")
                    if bre_parent_type is "" then
                        set bre_errors to push(bre_errors, "Bundle commit " + short_id(bre_id) + " references missing parent: " + bre_parent)
                    else if bre_parent_type is not OBJECT_COMMIT then
                        set bre_errors to push(bre_errors, "Bundle commit " + short_id(bre_id) + " parent is not a commit: " + bre_parent)
                    end
                end
            end
        end
        give back bre_errors
    end

    to validate_bundle_text(vbt_text)
        set vbt_empty to {ok: no, bundle: nothing, ids: [], refs: [], index: [], head: "", count: 0, message: ""}
        if is_blank_text(vbt_text) then
            set vbt_empty.message to "Bundle is empty."
            give back vbt_empty
        end
        if text_byte_length(vbt_text) > MAX_BUNDLE_BYTES then
            set vbt_empty.message to "Bundle exceeds the maximum size."
            give back vbt_empty
        end
        set vbt_parsed to nothing
        try
            set vbt_parsed to json.parse(vbt_text)
        catch error
            set vbt_empty.message to "Bundle is not valid JSON."
            give back vbt_empty
        end
        if not is_record(vbt_parsed) then
            set vbt_empty.message to "Bundle must be an object."
            give back vbt_empty
        end
        if vbt_parsed.format is not BUNDLE_FORMAT then
            set vbt_empty.message to "Bundle format is not " + BUNDLE_FORMAT + "."
            give back vbt_empty
        end
        if not is_number(vbt_parsed.version) or vbt_parsed.version is not BUNDLE_VERSION then
            set vbt_empty.message to "Unsupported bundle version."
            give back vbt_empty
        end
        if not is_text(vbt_parsed.objects) or not is_text(vbt_parsed.refs) or not is_text(vbt_parsed.head) or not is_text(vbt_parsed.index) then
            set vbt_empty.message to "Bundle is missing metadata text."
            give back vbt_empty
        end
        if text_byte_length(vbt_parsed.objects) > MAX_OBJECT_DB_BYTES then
            set vbt_empty.message to "Bundle object database exceeds the maximum size."
            give back vbt_empty
        end
        if text_byte_length(vbt_parsed.refs) > MAX_REF_BYTES then
            set vbt_empty.message to "Bundle refs exceed the maximum size."
            give back vbt_empty
        end
        if text_byte_length(vbt_parsed.index) > MAX_INDEX_BYTES then
            set vbt_empty.message to "Bundle index exceeds the maximum size."
            give back vbt_empty
        end
        if text_byte_length(vbt_parsed.head) > 4096 then
            set vbt_empty.message to "Bundle HEAD is too long."
            give back vbt_empty
        end
        set vbt_ids to []
        set vbt_types to []
        set vbt_objects to []
        set vbt_ids_lookup to lookup_new()
        set vbt_types_lookup to lookup_new()
        for each vbt_line in text.split(vbt_parsed.objects, "\n")
            if trim(vbt_line) is not "" then
                if length(vbt_ids) >= MAX_OBJECT_RECORDS then
                    set vbt_empty.message to "Bundle has too many object records."
                    give back vbt_empty
                end
                if text_byte_length(vbt_line) > MAX_OBJECT_RECORD_BYTES then
                    set vbt_empty.message to "Bundle has an oversized object record."
                    give back vbt_empty
                end
                set vbt_obj to parse_object_line(vbt_line)
                if vbt_obj.ok is no then
                    set vbt_empty.message to "Bundle has an invalid object record: " + vbt_obj.message
                    give back vbt_empty
                end
                if lookup_has(vbt_ids_lookup, vbt_obj.id) then
                    set vbt_empty.message to "Bundle has a duplicate object record: " + vbt_obj.id
                    give back vbt_empty
                end
                set vbt_ids_lookup to lookup_add(vbt_ids_lookup, vbt_obj.id)
                set vbt_types_lookup to lookup_set(vbt_types_lookup, vbt_obj.id, vbt_obj.obj.type)
                set vbt_ids to push(vbt_ids, vbt_obj.id)
                set vbt_types to push(vbt_types, {id: vbt_obj.id, type: vbt_obj.obj.type})
                set vbt_objects to push(vbt_objects, {id: vbt_obj.id, obj: vbt_obj.obj})
            end
        end
        set vbt_reference_errors to bundle_reference_errors(vbt_objects, vbt_types)
        if length(vbt_reference_errors) > 0 then
            set vbt_empty.message to join(vbt_reference_errors, "; ")
            give back vbt_empty
        end
        set vbt_refs to nothing
        try
            set vbt_refs to json.parse(vbt_parsed.refs)
        catch error
            set vbt_empty.message to "Bundle refs are not valid JSON."
            give back vbt_empty
        end
        if not is_list(vbt_refs) then
            set vbt_empty.message to "Bundle refs must be a list."
            give back vbt_empty
        end
        if length(vbt_refs) > MAX_REF_RECORDS then
            set vbt_empty.message to "Bundle has too many refs."
            give back vbt_empty
        end
        set vbt_ref_names to []
        set vbt_ref_lookup to lookup_new()
        for each vbt_ref in vbt_refs
            if not is_record(vbt_ref) then
                set vbt_empty.message to "Bundle has an invalid ref."
                give back vbt_empty
            end
            if is_blank_text(vbt_ref.name) or is_blank_text(vbt_ref.id) then
                set vbt_empty.message to "Bundle has an invalid ref."
                give back vbt_empty
            end
            set vbt_ref_id_checked to validate_ref_id_strict(vbt_ref.id)
            if vbt_ref_id_checked.ok is no then
                set vbt_empty.message to "Bundle has an invalid ref id."
                give back vbt_empty
            end
            if not starts_with(vbt_ref.name, "refs/") then
                set vbt_empty.message to "Bundle ref is not under refs/: " + vbt_ref.name
                give back vbt_empty
            end
            set vbt_ref_name_checked to validate_ref_name_strict(vbt_ref.name)
            if vbt_ref_name_checked.ok is no then
                set vbt_empty.message to "Bundle has an invalid ref name: " + vbt_ref.name
                give back vbt_empty
            end
            if lookup_has(vbt_ref_lookup, vbt_ref.name) then
                set vbt_empty.message to "Bundle has a duplicate ref: " + vbt_ref.name
                give back vbt_empty
            end
            set vbt_ref_lookup to lookup_add(vbt_ref_lookup, vbt_ref.name)
            set vbt_ref_names to push(vbt_ref_names, vbt_ref.name)
            if not lookup_has(vbt_ids_lookup, vbt_ref.id) then
                set vbt_empty.message to "Bundle ref points to a missing object: " + vbt_ref.name
                give back vbt_empty
            end
            if starts_with(vbt_ref.name, "refs/heads/") then
                if value_or(lookup_get(vbt_types_lookup, vbt_ref.id), "") is not OBJECT_COMMIT then
                    set vbt_empty.message to "Bundle branch ref does not point to a commit: " + vbt_ref.name
                    give back vbt_empty
                end
            end
        end
        set vbt_head_raw to vbt_parsed.head
        set vbt_head_checked to validate_head_target_strict(vbt_head_raw)
        if vbt_head_checked.ok is no then
            set vbt_empty.message to "Bundle " + vbt_head_checked.message
            give back vbt_empty
        end
        set vbt_head to vbt_head_checked.head
        if starts_with(vbt_head, "refs/") then
            if not lookup_has(vbt_ref_lookup, vbt_head) then
                // An empty repository has an unborn HEAD that names a branch
                // with no object yet. Allow that only when the bundle carries
                // no objects and no refs, so a non-empty bundle still cannot
                // silently lose its HEAD target.
                if length(vbt_ids) is not 0 or length(vbt_ref_names) is not 0 then
                    set vbt_empty.message to "Bundle HEAD names a missing ref: " + vbt_head
                    give back vbt_empty
                end
            else
                set vbt_head_target to nothing
                for each vbt_ref in vbt_refs
                    if vbt_ref.name is vbt_head then
                        set vbt_head_target to vbt_ref.id
                    end
                end
                if vbt_head_target is nothing then
                    set vbt_empty.message to "Bundle HEAD names a ref with no object: " + vbt_head
                    give back vbt_empty
                end
                if value_or(lookup_get(vbt_types_lookup, vbt_head_target), "") is not OBJECT_COMMIT then
                    set vbt_empty.message to "Bundle HEAD ref does not point to a commit: " + vbt_head
                    give back vbt_empty
                end
            end
        else if not lookup_has(vbt_ids_lookup, vbt_head) then
            set vbt_empty.message to "Bundle detached HEAD points to a missing object: " + vbt_head
            give back vbt_empty
        else if value_or(lookup_get(vbt_types_lookup, vbt_head), "") is not OBJECT_COMMIT then
            set vbt_empty.message to "Bundle detached HEAD does not point to a commit: " + vbt_head
            give back vbt_empty
        end
        set vbt_index to nothing
        try
            set vbt_index to json.parse(vbt_parsed.index)
        catch error
            set vbt_empty.message to "Bundle index is not valid JSON."
            give back vbt_empty
        end
        if not is_list(vbt_index) then
            set vbt_empty.message to "Bundle index must be a list."
            give back vbt_empty
        end
        if length(vbt_index) > MAX_TREE_ENTRIES then
            set vbt_empty.message to "Bundle index has too many entries."
            give back vbt_empty
        end
        set vbt_paths to lookup_new()
        set vbt_path_keys to lookup_new()
        for each vbt_entry in vbt_index
            set vbt_checked to index_entry_valid(vbt_entry)
            if vbt_checked.ok is no then
                set vbt_empty.message to "Bundle index has an invalid entry: " + vbt_checked.message
                give back vbt_empty
            end
            if lookup_has(vbt_paths, vbt_entry.path) then
                set vbt_empty.message to "Bundle index has a duplicate path: " + vbt_entry.path
                give back vbt_empty
            end
            set vbt_path_key to path_collision_key(vbt_entry.path)
            if lookup_has(vbt_path_keys, vbt_path_key) then
                set vbt_empty.message to "Bundle index has a case-insensitive path collision: " + vbt_entry.path
                give back vbt_empty
            end
            set vbt_paths to lookup_add(vbt_paths, vbt_entry.path)
            set vbt_path_keys to lookup_add(vbt_path_keys, vbt_path_key)
            if not lookup_has(vbt_ids_lookup, vbt_entry.id) then
                set vbt_empty.message to "Bundle index points to a missing object: " + vbt_entry.path
                give back vbt_empty
            end
            if value_or(lookup_get(vbt_types_lookup, vbt_entry.id), "") is not tree_kind(vbt_entry.mode) then
                set vbt_empty.message to "Bundle index entry '" + vbt_entry.path + "' expects " + tree_kind(vbt_entry.mode) + " but points to " + value_or(lookup_get(vbt_types_lookup, vbt_entry.id), "") + ": " + vbt_entry.id
                give back vbt_empty
            end
        end
        give back {ok: yes, bundle: vbt_parsed, ids: vbt_ids, refs: vbt_refs, index: vbt_index, head: vbt_head, count: length(vbt_ids), message: ""}
    end

    to restore_bundle_text_unlocked_with_faults(rbt_repo, rbt_text, rbt_force, rbt_fail_path, rbt_fail_after_effect)
        set rbt_checked to validate_bundle_text(rbt_text)
        if rbt_checked.ok is no then
            give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: rbt_checked.message}
        end
        set rbt_old_objects to read_metadata_strict(rbt_repo.objects_path, "", MAX_OBJECT_DB_BYTES)
        if rbt_old_objects.ok is no then
            give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: "Cannot read existing object database: " + rbt_old_objects.message}
        end
        set rbt_old_refs to read_metadata_strict(rbt_repo.refs_path, "[]", MAX_REF_BYTES)
        if rbt_old_refs.ok is no then
            give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: "Cannot read existing refs: " + rbt_old_refs.message}
        end
        set rbt_old_head to read_metadata_strict(rbt_repo.head_path, DEFAULT_HEAD, MAX_REF_BYTES)
        if rbt_old_head.ok is no then
            give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: "Cannot read existing HEAD: " + rbt_old_head.message}
        end
        set rbt_old_index to read_metadata_strict(rbt_repo.index_path, "[]", MAX_INDEX_BYTES)
        if rbt_old_index.ok is no then
            give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: "Cannot read existing index: " + rbt_old_index.message}
        end
        set rbt_empty to yes
        if trim(rbt_old_objects.text) is not "" then
            set rbt_empty to no
        end
        set rbt_current_refs to nothing
        try
            set rbt_current_refs to json.parse(rbt_old_refs.text)
        catch error
            set rbt_current_refs to nothing
        end
        if not is_list(rbt_current_refs) then
            set rbt_empty to no
        else if length(rbt_current_refs) > 0 then
            set rbt_empty to no
        end
        if trim(rbt_old_head.text) is not "" and trim(rbt_old_head.text) is not DEFAULT_HEAD then
            set rbt_empty to no
        end
        set rbt_current_index to nothing
        try
            set rbt_current_index to json.parse(rbt_old_index.text)
        catch error
            set rbt_current_index to nothing
        end
        if not is_list(rbt_current_index) then
            set rbt_empty to no
        else if length(rbt_current_index) > 0 then
            set rbt_empty to no
        end
        if rbt_empty is no and rbt_force is no then
            give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: "Repository is not empty; use --force to restore over it."}
        end
        set rbt_writes to [
            {path: rbt_repo.objects_path, text: rbt_checked.bundle.objects, old: rbt_old_objects.text},
            {path: rbt_repo.refs_path, text: rbt_checked.bundle.refs, old: rbt_old_refs.text},
            {path: rbt_repo.head_path, text: rbt_checked.bundle.head, old: rbt_old_head.text},
            {path: rbt_repo.index_path, text: rbt_checked.bundle.index, old: rbt_old_index.text}
        ]
        set rbt_done to []
        for each rbt_write in rbt_writes
            // Record the target before attempting it: a failed write can still
            // have renamed its staged data into place before read-back fails.
            set rbt_done to push(rbt_done, rbt_write)
            set rbt_written to nothing
            if is_text(rbt_fail_path) and rbt_fail_path is not "" and rbt_write.path is rbt_fail_path and rbt_fail_after_effect is no then
                set rbt_written to {ok: no, message: "Injected restore failure before writing " + rbt_write.path}
            else
                set rbt_written to atomic_write_text(rbt_write.path, rbt_write.text)
                if is_text(rbt_fail_path) and rbt_fail_path is not "" and rbt_write.path is rbt_fail_path then
                    set rbt_written to {ok: no, message: "Injected restore failure after writing " + rbt_write.path}
                end
            end
            if rbt_written.ok is no then
                set rbt_rollback_errors to []
                set rbt_rollback_index to length(rbt_done) - 1
                while rbt_rollback_index >= 0
                    set rbt_rollback to rbt_done[rbt_rollback_index]
                    set rbt_restored to atomic_write_text(rbt_rollback.path, rbt_rollback.old)
                    if rbt_restored.ok is no then
                        set rbt_rollback_errors to push(rbt_rollback_errors, rbt_rollback.path)
                    end
                    set rbt_rollback_index to rbt_rollback_index - 1
                end
                if length(rbt_rollback_errors) > 0 then
                    give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: "Cannot restore bundle: " + rbt_written.message + "; rollback failed for " + join(rbt_rollback_errors, ", ")}
                end
                give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: "Cannot restore bundle: " + rbt_written.message}
            end
        end
        set rbt_forced to no
        if rbt_empty is no then
            set rbt_forced to yes
        end
        give back {ok: yes, objects: length(rbt_checked.ids), refs: length(rbt_checked.refs), index: length(rbt_checked.index), forced: rbt_forced, message: ""}
    end

    to restore_bundle_text_unlocked(rbt_repo, rbt_text, rbt_force)
        give back restore_bundle_text_unlocked_with_faults(rbt_repo, rbt_text, rbt_force, "", no)
    end

    // Deterministic test seam for rolling back a failed metadata write. The
    // normal restore path passes an empty fault path and never triggers it.
    to restore_bundle_text_injected(rbt_repo, rbt_text, rbt_force, rbt_fail_path, rbt_fail_after_effect)
        set rbt_guard to mutation_begin(rbt_repo)
        if rbt_guard.ok is no then
            give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: rbt_guard.message}
        end
        set rbt_repo.write_token to rbt_guard.token
        set rbt_result to restore_bundle_text_unlocked_with_faults(rbt_repo, rbt_text, rbt_force, rbt_fail_path, rbt_fail_after_effect)
        give back mutation_finish(rbt_repo, rbt_guard, rbt_result)
    end

    // ---- command line helpers ----------------------------------------------

    to restore_bundle_text(rbt_repo, rbt_text, rbt_force)
        set rbt_guard to mutation_begin(rbt_repo)
        if rbt_guard.ok is no then
            give back {ok: no, objects: 0, refs: 0, index: 0, forced: no, message: rbt_guard.message}
        end
        set rbt_repo.write_token to rbt_guard.token
        set rbt_result to restore_bundle_text_unlocked(rbt_repo, rbt_text, rbt_force)
        give back mutation_finish(rbt_repo, rbt_guard, rbt_result)
    end

    to command_error(cer_message)
        give back {ok: no, output: "", message: cer_message, changed: no}
    end

    to command_success(csu_output, csu_changed)
        give back {ok: yes, output: csu_output, message: "", changed: csu_changed}
    end

    to version()
        give back "app-git " + APP_VERSION
    end

    to usage(usg_placeholder)
        give back "app-git - content-addressable blob/tree/commit store\n\nUsage:\n  rb run src/app-git.rbl [--repo DIR] [--stale-lock-age SECONDS] <command> [options]\n\nCommands:\n  init [DIR]                       Create a repository\n  hash-object [-w] [--text TEXT] FILE\n                                   Hash a blob, optionally store it\n  cat-file [-t|-s|-p|-e] ID        Show type, size, content, or check existence\n  write-tree [--entry MODE NAME ID]...\n                                   Build a tree from entries\n  ls-tree [-r] [--name-only] ID    List a tree, recursively with -r\n  ls-files                         List the saved index\n  add [-A|--all] [PATH...]         Stage work-tree files in the index\n  rm [-c|--cached] PATH...         Remove paths from the index and work tree\n  reset [PATH...]                  Reset the index from HEAD\n  commit-tree TREE [-p PARENT]... -m MESSAGE [--author WHO] [--time SECONDS]\n                                   Create a commit without moving HEAD\n  commit -m MESSAGE [--author WHO] [--time SECONDS] [--tree ID|--staged]\n                                   Commit the work tree, a tree, or the index\n  log [ID] [-n COUNT] [--oneline]  Show first-parent history\n  rev-list [ID] [-n COUNT] [--count]\n                                   List commits reachable from HEAD or an id\n  checkout [ID] [-b BRANCH] [--target DIR]\n                                   Write a commit or tree, optionally switching\n  status [--porcelain]             Compare HEAD with the work tree\n  diff [FROM [TO]] [--name-only|--name-status]\n                                   Compare commits, trees or the work tree\n  stats | count-objects            Show object database counts\n  fsck [--repair]                  Verify or repair object database integrity\n  repair                           Drop corrupt or duplicate object records\n  gc [--dry-run]                   Remove objects unreachable from refs, HEAD or index\n  bundle PATH                      Write all metadata to a portable JSON bundle\n  restore PATH [--force]           Restore metadata from a portable bundle\n  lock                             Show the repository lock state\n  unlock                           Remove a stale repository lock\n  refs                             List refs and HEAD\n  branch [NAME]                    List branches or create one at HEAD\n  branch -d NAME                   Delete a branch\n  branch -m OLD NEW                Rename a branch\n  branch --show-current            Print the current branch name\n  tag [NAME [ID]]                  List tags or create a lightweight tag\n  tag -d NAME                      Delete a tag\n  rev-parse [--short] [--verify] [--abbrev-ref] NAME\n                                   Resolve a ref, HEAD or object id\n  version                          Print the app-git version\n  help                             Show this help\n\nObjects are addressed by the SHA-256 of their canonical payload.  The store\nkeeps them in one append-only database file.  Because Redblue has no directory\ncreation call, init and checkout need their target directories to exist."
    end

    to cli_hash_object(cho_repo, cho_args)
        set cho_write to no
        set cho_text_set to no
        set cho_text to ""
        set cho_file to ""
        set cho_index to 0
        while cho_index < length(cho_args)
            set cho_token to cho_args[cho_index]
            if cho_token is "-w" then
                set cho_write to yes
                set cho_index to cho_index + 1
            else if cho_token is "--text" then
                if cho_index + 1 >= length(cho_args) then
                    give back command_error("--text needs a value.")
                end
                set cho_text to cho_args[cho_index + 1]
                set cho_text_set to yes
                set cho_index to cho_index + 2
            else if starts_with(cho_token, "-") then
                give back command_error("Unknown hash-object option: " + cho_token)
            else
                if cho_file is not "" then
                    give back command_error("hash-object accepts one file.")
                end
                set cho_file to cho_token
                set cho_index to cho_index + 1
            end
        end
        if cho_text_set is yes and cho_file is not "" then
            give back command_error("Use either --text or a file, not both.")
        end
        if cho_text_set is no and cho_file is "" then
            give back command_error("hash-object needs a file or --text.")
        end
        if cho_text_set is no then
            if path_appears_symlink(cho_file, nothing) then
                give back command_error("Cannot read " + cho_file + ": symlinked files are not accepted.")
            end
            if path_entry_exists(cho_file) and path_stat_is_regular_file(path_lstat_safe(cho_file)) is no then
                give back command_error("Cannot read " + cho_file + ": non-regular files are not accepted.")
            end
            if path_text_size_bounded(cho_file, MAX_OBJECT_RECORD_BYTES) is no then
                give back command_error("Cannot read " + cho_file + ": file exceeds the maximum size.")
            end
            try
                set cho_text to files.read(cho_file)
            catch error of Error cho_problem
                give back command_error("Cannot read " + cho_file + ": " + cho_problem.message)
            end
        end
        if text_byte_length(cho_text) > MAX_OBJECT_RECORD_BYTES then
            give back command_error("Cannot hash input: content exceeds the maximum size of " + to_text(MAX_OBJECT_RECORD_BYTES) + " bytes.")
        end
        if cho_write is yes then
            set cho_written to write_blob(cho_repo, cho_text)
            if cho_written.ok is no then
                give back command_error(cho_written.message)
            end
            give back command_success(cho_written.id, yes)
        end
        give back command_success(object_id({type: OBJECT_BLOB, content: cho_text}), no)
    end

    to cli_cat_file(ccf_repo, ccf_args)
        if length(ccf_args) is 0 then
            give back command_error("cat-file needs an object id.")
        end
        set ccf_mode to "pretty"
        set ccf_id to ""
        if ccf_args[0] is "-t" or ccf_args[0] is "-s" or ccf_args[0] is "-p" or ccf_args[0] is "-e" then
            if length(ccf_args) is not 2 then
                give back command_error("cat-file " + ccf_args[0] + " needs exactly one object id.")
            end
            set ccf_mode to ccf_args[0]
            set ccf_id to ccf_args[1]
        else
            if starts_with(ccf_args[0], "-") then
                give back command_error("Unknown cat-file option: " + ccf_args[0])
            end
            if length(ccf_args) is not 1 then
                give back command_error("cat-file accepts one object id.")
            end
            set ccf_id to ccf_args[0]
        end
        set ccf_read to read_object(ccf_repo, ccf_id)
        if ccf_read.ok is no then
            // Object viewers also accept branch, tag and HEAD names so a ref
            // can be inspected directly instead of first running rev-parse.
            set ccf_resolved to resolve_ref(ccf_repo, ccf_id)
            if ccf_resolved.ok is yes and ccf_resolved.id is not nothing then
                set ccf_read to read_object(ccf_repo, ccf_resolved.id)
            end
        end
        if ccf_read.ok is no then
            give back command_error(ccf_read.message)
        end
        if ccf_mode is "-e" then
            give back command_success("", no)
        end
        if ccf_mode is "-t" then
            give back command_success(ccf_read.obj.type, no)
        end
        if ccf_mode is "-s" then
            give back command_success(to_text(object_size(ccf_read.obj)), no)
        end
        give back command_success(format_object(ccf_read.obj), no)
    end

    to cli_write_tree(cwt_repo, cwt_args)
        set cwt_entries to []
        set cwt_index to 0
        while cwt_index < length(cwt_args)
            set cwt_token to cwt_args[cwt_index]
            if cwt_token is "--entry" then
                set cwt_index to cwt_index + 1
            end
            if cwt_index + 2 >= length(cwt_args) then
                give back command_error("write-tree entries need MODE NAME ID.")
            end
            set cwt_entries to push(cwt_entries, {mode: cwt_args[cwt_index], name: cwt_args[cwt_index + 1], id: cwt_args[cwt_index + 2]})
            set cwt_index to cwt_index + 3
        end
        set cwt_written to write_tree(cwt_repo, cwt_entries)
        if cwt_written.ok is no then
            give back command_error(cwt_written.message)
        end
        give back command_success(cwt_written.id, yes)
    end

    to resolve_treeish_id(tri_repo, tri_id)
        set tri_object_id to tri_id
        set tri_read to read_object(tri_repo, tri_id)
        if tri_read.ok is no then
            if is_text(tri_id) then
                set tri_resolved to resolve_ref(tri_repo, tri_id)
                if tri_resolved.ok is yes and tri_resolved.id is not nothing then
                    set tri_object_id to tri_resolved.id
                    set tri_read to read_object(tri_repo, tri_resolved.id)
                end
            end
        end
        if tri_read.ok is no then
            give back {ok: no, id: "", message: tri_read.message}
        end
        if tri_read.obj.type is OBJECT_TREE then
            give back {ok: yes, id: tri_object_id, message: ""}
        end
        if tri_read.obj.type is OBJECT_COMMIT then
            give back {ok: yes, id: tri_read.obj.tree, message: ""}
        end
        give back {ok: no, id: "", message: "ls-tree needs a tree or commit: " + to_text(tri_id)}
    end

    to cli_ls_tree(clt_repo, clt_args)
        set clt_recursive to no
        set clt_names to no
        set clt_id to ""
        set clt_index to 0
        while clt_index < length(clt_args)
            set clt_token to clt_args[clt_index]
            if clt_token is "-r" then
                set clt_recursive to yes
            else if clt_token is "--name-only" or clt_token is "--name-status" then
                set clt_names to yes
            else if starts_with(clt_token, "-") then
                give back command_error("Unknown ls-tree option: " + clt_token)
            else if clt_id is "" then
                set clt_id to clt_token
            else
                give back command_error("ls-tree accepts one tree id.")
            end
            set clt_index to clt_index + 1
        end
        if clt_id is "" then
            give back command_error("ls-tree needs a tree id.")
        end
        set clt_resolved to resolve_treeish_id(clt_repo, clt_id)
        if clt_resolved.ok is no then
            give back command_error(clt_resolved.message)
        end
        set clt_id to clt_resolved.id
        if clt_recursive is yes then
            set clt_flat to flatten_tree(clt_repo, clt_id)
            if clt_flat.ok is no then
                give back command_error(clt_flat.message)
            end
            set clt_lines to []
            for each clt_entry in clt_flat.entries
                if clt_names is yes then
                    set clt_lines to push(clt_lines, clt_entry.path)
                else
                    set clt_lines to push(clt_lines, clt_entry.mode + " " + clt_entry.type + " " + clt_entry.id + "\t" + clt_entry.path)
                end
            end
            give back command_success(join(clt_lines, "\n"), no)
        end
        set clt_read to read_tree(clt_repo, clt_id)
        if clt_read.ok is no then
            give back command_error(clt_read.message)
        end
        set clt_lines to []
        for each clt_entry in clt_read.entries
            if clt_names is yes then
                set clt_lines to push(clt_lines, clt_entry.name)
            else
                set clt_lines to push(clt_lines, clt_entry.mode + " " + tree_kind(clt_entry.mode) + " " + clt_entry.id + "\t" + clt_entry.name)
            end
        end
        give back command_success(join(clt_lines, "\n"), no)
    end

    to cli_commit_tree(cct_repo, cct_args)
        set cct_tree to ""
        set cct_parents to []
        set cct_message to ""
        set cct_message_set to no
        set cct_author to DEFAULT_AUTHOR
        set cct_timestamp to nothing
        set cct_index to 0
        while cct_index < length(cct_args)
            set cct_token to cct_args[cct_index]
            if cct_token is "-p" then
                if cct_index + 1 >= length(cct_args) then
                    give back command_error("-p needs a parent id.")
                end
                set cct_parents to push(cct_parents, cct_args[cct_index + 1])
                set cct_index to cct_index + 2
            else if cct_token is "-m" then
                if cct_index + 1 >= length(cct_args) then
                    give back command_error("-m needs a message.")
                end
                set cct_message to cct_args[cct_index + 1]
                set cct_message_set to yes
                set cct_index to cct_index + 2
            else if cct_token is "--author" then
                if cct_index + 1 >= length(cct_args) then
                    give back command_error("--author needs a value.")
                end
                set cct_author to cct_args[cct_index + 1]
                set cct_index to cct_index + 2
            else if cct_token is "--time" then
                if cct_index + 1 >= length(cct_args) then
                    give back command_error("--time needs a number.")
                end
                set cct_timestamp to number_or_nothing(cct_args[cct_index + 1])
                if cct_timestamp is nothing then
                    give back command_error("--time must be a non-negative whole number.")
                end
                if floor(cct_timestamp) is not cct_timestamp or cct_timestamp < 0 or cct_timestamp > MAX_TIMESTAMP then
                    give back command_error("--time must be a non-negative whole number no later than " + to_text(MAX_TIMESTAMP) + ".")
                end
                set cct_timestamp to floor(cct_timestamp)
                set cct_index to cct_index + 2
            else if starts_with(cct_token, "-") then
                give back command_error("Unknown commit-tree option: " + cct_token)
            else if cct_tree is "" then
                set cct_tree to cct_token
                set cct_index to cct_index + 1
            else
                give back command_error("commit-tree accepts one tree id.")
            end
        end
        if cct_tree is "" then
            give back command_error("commit-tree needs a tree id.")
        end
        if cct_message_set is no then
            give back command_error("commit-tree needs -m MESSAGE.")
        end
        set cct_written to write_commit(cct_repo, cct_tree, cct_parents, cct_author, cct_message, cct_timestamp)
        if cct_written.ok is no then
            give back command_error(cct_written.message)
        end
        give back command_success(cct_written.id, yes)
    end

    to cli_commit_unlocked(ccm_repo, ccm_args)
        set ccm_message to ""
        set ccm_message_set to no
        set ccm_author to DEFAULT_AUTHOR
        set ccm_timestamp to nothing
        set ccm_tree to ""
        set ccm_staged to no
        set ccm_index to 0
        while ccm_index < length(ccm_args)
            set ccm_token to ccm_args[ccm_index]
            if ccm_token is "-m" then
                if ccm_index + 1 >= length(ccm_args) then
                    give back command_error("-m needs a message.")
                end
                set ccm_message to ccm_args[ccm_index + 1]
                set ccm_message_set to yes
                set ccm_index to ccm_index + 2
            else if ccm_token is "--author" then
                if ccm_index + 1 >= length(ccm_args) then
                    give back command_error("--author needs a value.")
                end
                set ccm_author to ccm_args[ccm_index + 1]
                set ccm_index to ccm_index + 2
            else if ccm_token is "--time" then
                if ccm_index + 1 >= length(ccm_args) then
                    give back command_error("--time needs a number.")
                end
                set ccm_timestamp to number_or_nothing(ccm_args[ccm_index + 1])
                if ccm_timestamp is nothing then
                    give back command_error("--time must be a non-negative whole number.")
                end
                if floor(ccm_timestamp) is not ccm_timestamp or ccm_timestamp < 0 or ccm_timestamp > MAX_TIMESTAMP then
                    give back command_error("--time must be a non-negative whole number no later than " + to_text(MAX_TIMESTAMP) + ".")
                end
                set ccm_timestamp to floor(ccm_timestamp)
                set ccm_index to ccm_index + 2
            else if ccm_token is "--tree" then
                if ccm_index + 1 >= length(ccm_args) then
                    give back command_error("--tree needs a tree id.")
                end
                set ccm_tree to ccm_args[ccm_index + 1]
                set ccm_index to ccm_index + 2
            else if ccm_token is "--staged" or ccm_token is "--index" then
                set ccm_staged to yes
                set ccm_index to ccm_index + 1
            else
                give back command_error("Unknown commit option: " + ccm_token)
            end
        end
        if ccm_message_set is no then
            give back command_error("commit needs -m MESSAGE.")
        end
        if ccm_staged is yes and ccm_tree is not "" then
            give back command_error("commit --staged cannot be combined with --tree.")
        end
        if ccm_staged is yes then
            set ccm_saved_index to read_index(ccm_repo)
            if ccm_saved_index.ok is no then
                give back command_error(ccm_saved_index.message)
            end
            set ccm_path_entries to []
            for each ccm_entry in ccm_saved_index.entries
                // A staged commit must not bake a dangling or wrongly typed
                // index object into history; validate before building a tree.
                set ccm_entry_read to read_object(ccm_repo, ccm_entry.id)
                if ccm_entry_read.ok is no then
                    give back command_error("Staged index entry '" + ccm_entry.path + "' references a missing object: " + ccm_entry.id)
                end
                if ccm_entry_read.obj.type is not tree_kind(ccm_entry.mode) then
                    give back command_error("Staged index entry '" + ccm_entry.path + "' expects " + tree_kind(ccm_entry.mode) + " but points to " + ccm_entry_read.obj.type + ": " + ccm_entry.id)
                end
                set ccm_path_entries to push(ccm_path_entries, {path: ccm_entry.path, id: ccm_entry.id, mode: ccm_entry.mode})
            end
            set ccm_staged_tree to write_tree_from_paths(ccm_repo, ccm_path_entries)
            if ccm_staged_tree.ok is no then
                give back command_error(ccm_staged_tree.message)
            end
            set ccm_tree to ccm_staged_tree.id
        end
        if ccm_tree is "" then
            set ccm_result to commit(ccm_repo, ccm_message, ccm_author, ccm_timestamp)
            if ccm_result.ok is no then
                give back command_error(ccm_result.message)
            end
            set ccm_message_out to "[" + head_ref(ccm_repo) + " " + short_id(ccm_result.id) + "] " + ccm_message
            if is_list(ccm_result.warnings) then
                for each ccm_warning in ccm_result.warnings
                    set ccm_message_out to ccm_message_out + "\nWarning: " + ccm_warning
                end
            end
            give back command_success(ccm_message_out, yes)
        end
        set ccm_parents to []
        set ccm_head to head_commit(ccm_repo)
        if ccm_head.ok is no then
            give back command_error(ccm_head.message)
        end
        if ccm_head.id is not nothing then
            set ccm_parents to [ccm_head.id]
        end
        // Snapshot the mutating state before writing the commit so a failure
        // while refreshing HEAD or the index leaves no partial commit behind.
        set ccm_objects_existed to no
        set ccm_objects_before to ""
        if files.exists(ccm_repo.objects_path) then
            if path_text_size_bounded(ccm_repo.objects_path, MAX_OBJECT_DB_BYTES) is no then
                give back command_error("Object database exceeds the maximum size.")
            end
            set ccm_objects_existed to yes
            try
                set ccm_objects_before to files.read(ccm_repo.objects_path)
            catch error of Error ccm_snap_problem
                give back command_error("Cannot snapshot object database: " + ccm_snap_problem.message)
            end
        end
        set ccm_obj_index_existed to no
        set ccm_obj_index_before to ""
        if files.exists(ccm_repo.object_index_path) then
            if path_text_size_bounded(ccm_repo.object_index_path, MAX_OBJECT_DB_BYTES) is no then
                give back command_error("Object index exceeds the maximum size.")
            end
            set ccm_obj_index_existed to yes
            try
                set ccm_obj_index_before to files.read(ccm_repo.object_index_path)
            catch error of Error ccm_snap_idx_problem
                give back command_error("Cannot snapshot object index: " + ccm_snap_idx_problem.message)
            end
        end
        set ccm_index_existed to no
        set ccm_index_before to ""
        if path_entry_exists(ccm_repo.index_path) then
            if path_appears_symlink(ccm_repo.index_path, nothing) then
                give back command_error("Refusing to write through symlinked index: " + ccm_repo.index_path)
            end
            if path_text_size_bounded(ccm_repo.index_path, MAX_INDEX_BYTES) is no then
                give back command_error("Index exceeds the maximum size.")
            end
            set ccm_index_existed to yes
            try
                set ccm_index_before to files.read(ccm_repo.index_path)
            catch error of Error ccm_snap_index_problem
                give back command_error("Cannot snapshot index: " + ccm_snap_index_problem.message)
            end
        end
        set ccm_flat to flatten_tree(ccm_repo, ccm_tree)
        if ccm_flat.ok is no then
            give back command_error("Cannot update index after commit: " + ccm_flat.message)
        end
        set ccm_written to write_commit(ccm_repo, ccm_tree, ccm_parents, ccm_author, ccm_message, ccm_timestamp)
        if ccm_written.ok is no then
            set ccm_rb to commit_objects_rollback(ccm_repo, ccm_objects_existed, ccm_objects_before, ccm_obj_index_existed, ccm_obj_index_before)
            give back command_error(commit_rollback_message(ccm_written.message, ccm_rb))
        end
        set ccm_updated to update_head(ccm_repo, ccm_written.id)
        if ccm_updated.ok is no then
            set ccm_rb to commit_head_rollback(ccm_repo, ccm_head)
            set ccm_obj_rb to commit_objects_rollback(ccm_repo, ccm_objects_existed, ccm_objects_before, ccm_obj_index_existed, ccm_obj_index_before)
            for each ccm_obj_err in ccm_obj_rb
                set ccm_rb to push(ccm_rb, ccm_obj_err)
            end
            give back command_error(commit_rollback_message(ccm_updated.message, ccm_rb))
        end
        set ccm_indexed to write_index(ccm_repo, ccm_flat.entries)
        if ccm_indexed.ok is no then
            set ccm_rb to commit_head_rollback(ccm_repo, ccm_head)
            set ccm_obj_rb to commit_objects_rollback(ccm_repo, ccm_objects_existed, ccm_objects_before, ccm_obj_index_existed, ccm_obj_index_before)
            for each ccm_obj_err in ccm_obj_rb
                set ccm_rb to push(ccm_rb, ccm_obj_err)
            end
            if ccm_index_existed is yes then
                set ccm_index_restored to atomic_write_text(ccm_repo.index_path, ccm_index_before)
                if ccm_index_restored.ok is no then
                    set ccm_rb to push(ccm_rb, ccm_repo.index_path)
                end
            else if path_entry_exists(ccm_repo.index_path) then
                if remove_if_exists(ccm_repo.index_path) is no then
                    set ccm_rb to push(ccm_rb, ccm_repo.index_path)
                end
            end
            give back command_error(commit_rollback_message("Cannot write index after commit: " + ccm_indexed.message, ccm_rb))
        end
        give back command_success("[" + head_ref(ccm_repo) + " " + short_id(ccm_written.id) + "] " + ccm_message, yes)
    end

    to cli_commit(ccm_repo, ccm_args)
        // Hold one top-level lease across object write, HEAD update and index
        // refresh so concurrent commands cannot interleave halfway through.
        set ccm_guard to mutation_begin(ccm_repo)
        if ccm_guard.ok is no then
            give back command_error(ccm_guard.message)
        end
        set ccm_repo.write_token to ccm_guard.token
        set ccm_result_full to cli_commit_unlocked(ccm_repo, ccm_args)
        give back mutation_finish(ccm_repo, ccm_guard, ccm_result_full)
    end

    to cli_log(clg_repo, clg_args)
        set clg_start to nothing
        set clg_limit to nothing
        set clg_oneline to no
        set clg_index to 0
        while clg_index < length(clg_args)
            set clg_token to clg_args[clg_index]
            if clg_token is "--oneline" then
                set clg_oneline to yes
                set clg_index to clg_index + 1
            else if clg_token is "-n" or clg_token is "--max-count" then
                if clg_index + 1 >= length(clg_args) then
                    give back command_error(clg_token + " needs a count.")
                end
                set clg_parsed to number_or_nothing(clg_args[clg_index + 1])
                if clg_parsed is nothing then
                    give back command_error("log count must be a non-negative whole number.")
                end
                if clg_parsed < 0 then
                    give back command_error("log count must be a non-negative whole number.")
                end
                if floor(clg_parsed) is not clg_parsed then
                    give back command_error("log count must be a non-negative whole number.")
                end
                if clg_parsed > MAX_HISTORY_COMMITS then
                    give back command_error("log count is too large.")
                end
                set clg_limit to floor(clg_parsed)
                set clg_index to clg_index + 2
            else if starts_with(clg_token, "--max-count=") or starts_with(clg_token, "-n=") then
                set clg_prefix to "--max-count="
                if starts_with(clg_token, "-n=") then
                    set clg_prefix to "-n="
                end
                set clg_parsed to number_or_nothing(text.slice(clg_token, length(clg_prefix), length(clg_token) - length(clg_prefix)))
                if clg_parsed is nothing then
                    give back command_error("log count must be a non-negative whole number.")
                end
                if clg_parsed < 0 then
                    give back command_error("log count must be a non-negative whole number.")
                end
                if floor(clg_parsed) is not clg_parsed then
                    give back command_error("log count must be a non-negative whole number.")
                end
                if clg_parsed > MAX_HISTORY_COMMITS then
                    give back command_error("log count is too large.")
                end
                set clg_limit to floor(clg_parsed)
                set clg_index to clg_index + 1
            else if starts_with(clg_token, "-") then
                give back command_error("Unknown log option: " + clg_token)
            else if clg_start is nothing then
                set clg_start to clg_token
                set clg_index to clg_index + 1
            else
                give back command_error("log accepts one starting id.")
            end
        end
        set clg_history to history_limited(clg_repo, clg_start, clg_limit)
        if clg_history.ok is no then
            give back command_error(clg_history.message)
        end
        set clg_commits to clg_history.commits
        if length(clg_commits) is 0 then
            give back command_success("No commits.", no)
        end
        if clg_oneline is yes then
            set clg_lines to []
            for each clg_commit in clg_commits
                set clg_lines to push(clg_lines, short_id(clg_commit.id) + " " + first_line(clg_commit.message))
            end
            give back command_success(join(clg_lines, "\n"), no)
        end
        set clg_texts to []
        for each clg_commit in clg_commits
            set clg_texts to push(clg_texts, format_commit(clg_commit.id, clg_commit))
        end
        give back command_success(join(clg_texts, "\n\n"), no)
    end

    to valid_branch_name(vbn_name)
        if is_blank_text(vbn_name) then
            give back no
        end
        if starts_with(vbn_name, "-") or starts_with(vbn_name, ".") or starts_with(vbn_name, "/") then
            give back no
        end
        if has_control_char(vbn_name) then
            give back no
        end
        if has_non_nfc_char(vbn_name) then
            give back no
        end
        if has_platform_separator(vbn_name) then
            give back no
        end
        if contains(vbn_name, " ") or contains(vbn_name, "..") then
            give back no
        end
        if contains(vbn_name, "~") or contains(vbn_name, "^") or contains(vbn_name, ":") then
            give back no
        end
        if contains(vbn_name, "?") or contains(vbn_name, "*") or contains(vbn_name, "\\") then
            give back no
        end
        if contains(vbn_name, "[") or contains(vbn_name, "@{") then
            give back no
        end
        if ends_with(vbn_name, "/") or contains(vbn_name, "//") or ends_with(vbn_name, ".") then
            give back no
        end
        give back yes
    end

    to cli_diff(cdf_repo, cdf_args)
        set cdf_mode to "summary"
        set cdf_ids to []
        for each cdf_token in cdf_args
            if cdf_token is "--name-only" then
                set cdf_mode to "name-only"
            else if cdf_token is "--name-status" then
                set cdf_mode to "name-status"
            else if starts_with(cdf_token, "-") then
                give back command_error("Unknown diff option: " + cdf_token)
            else
                set cdf_ids to push(cdf_ids, cdf_token)
            end
        end
        if length(cdf_ids) > 2 then
            give back command_error("diff accepts at most two ids.")
        end
        set cdf_result to nothing
        if length(cdf_ids) is 0 then
            set cdf_result to diff_work_tree(cdf_repo, nothing)
        else if length(cdf_ids) is 1 then
            set cdf_result to diff_work_tree(cdf_repo, cdf_ids[0])
        else
            set cdf_result to diff_tree_ids(cdf_repo, cdf_ids[0], cdf_ids[1])
        end
        if cdf_result.ok is no then
            give back command_error(cdf_result.message)
        end
        give back command_success(format_diff(cdf_result, cdf_mode), no)
    end

    to cli_rev_list(crl_repo, crl_args)
        set crl_count to no
        set crl_limit to nothing
        set crl_start to nothing
        set crl_index to 0
        while crl_index < length(crl_args)
            set crl_token to crl_args[crl_index]
            if crl_token is "--count" then
                set crl_count to yes
                set crl_index to crl_index + 1
            else if crl_token is "-n" or crl_token is "--max-count" then
                if crl_index + 1 >= length(crl_args) then
                    give back command_error(crl_token + " needs a count.")
                end
                set crl_parsed to number_or_nothing(crl_args[crl_index + 1])
                if crl_parsed is nothing then
                    give back command_error("rev-list count must be a non-negative whole number.")
                end
                if crl_parsed < 0 then
                    give back command_error("rev-list count must be a non-negative whole number.")
                end
                if floor(crl_parsed) is not crl_parsed then
                    give back command_error("rev-list count must be a non-negative whole number.")
                end
                if crl_parsed > MAX_REV_LIST_COMMITS then
                    give back command_error("rev-list count is too large.")
                end
                set crl_limit to floor(crl_parsed)
                set crl_index to crl_index + 2
            else if starts_with(crl_token, "--max-count=") or starts_with(crl_token, "-n=") then
                set crl_prefix to "--max-count="
                if starts_with(crl_token, "-n=") then
                    set crl_prefix to "-n="
                end
                set crl_parsed to number_or_nothing(text.slice(crl_token, length(crl_prefix), length(crl_token) - length(crl_prefix)))
                if crl_parsed is nothing then
                    give back command_error("rev-list count must be a non-negative whole number.")
                end
                if crl_parsed < 0 then
                    give back command_error("rev-list count must be a non-negative whole number.")
                end
                if floor(crl_parsed) is not crl_parsed then
                    give back command_error("rev-list count must be a non-negative whole number.")
                end
                if crl_parsed > MAX_REV_LIST_COMMITS then
                    give back command_error("rev-list count is too large.")
                end
                set crl_limit to floor(crl_parsed)
                set crl_index to crl_index + 1
            else if starts_with(crl_token, "-") then
                give back command_error("Unknown rev-list option: " + crl_token)
            else if crl_start is nothing then
                set crl_start to crl_token
                set crl_index to crl_index + 1
            else
                give back command_error("rev-list accepts one starting id.")
            end
        end
        set crl_result to rev_list(crl_repo, crl_start, crl_limit)
        if crl_result.ok is no then
            give back command_error(crl_result.message)
        end
        if crl_count is yes then
            give back command_success(to_text(length(crl_result.ids)), no)
        end
        if length(crl_result.ids) is 0 then
            give back command_success("", no)
        end
        give back command_success(join(crl_result.ids, "\n"), no)
    end

    to cli_checkout(cck_repo, cck_args)
        set cck_id to ""
        set cck_target to nothing
        set cck_new_branch to ""
        set cck_index to 0
        while cck_index < length(cck_args)
            set cck_token to cck_args[cck_index]
            if cck_token is "--target" or cck_token is "-C" then
                if cck_index + 1 >= length(cck_args) then
                    give back command_error(cck_token + " needs a directory.")
                end
                set cck_target to cck_args[cck_index + 1]
                set cck_index to cck_index + 2
            else if cck_token is "-b" or cck_token is "--branch" then
                if cck_index + 1 >= length(cck_args) then
                    give back command_error(cck_token + " needs a branch name.")
                end
                set cck_new_branch to cck_args[cck_index + 1]
                set cck_index to cck_index + 2
            else if starts_with(cck_token, "-") then
                give back command_error("Unknown checkout option: " + cck_token)
            else if cck_id is "" then
                set cck_id to cck_token
                set cck_index to cck_index + 1
            else
                give back command_error("checkout accepts one commit or tree id.")
            end
        end
        if cck_target is not nothing then
            set cck_safe to safe_target_path(cck_repo, cck_target)
            if cck_safe.ok is no then
                give back command_error(cck_safe.message)
            end
        end
        if cck_new_branch is "" and cck_id is "" then
            give back command_error("checkout needs a commit, tree or branch.")
        end
        set cck_attach to ""
        set cck_resolved_id to cck_id
        if cck_new_branch is not "" then
            if valid_branch_name(cck_new_branch) is no then
                give back command_error("Invalid branch name: " + cck_new_branch)
            end
            set cck_existing to ref_get(cck_repo, "refs/heads/" + cck_new_branch)
            if cck_existing.ok is no then
                give back command_error(cck_existing.message)
            end
            if cck_existing.id is not nothing then
                give back command_error("Branch already exists: " + cck_new_branch)
            end
            set cck_start_id to nothing
            if cck_id is "" then
                set cck_head to head_commit(cck_repo)
                if cck_head.ok is no then
                    give back command_error(cck_head.message)
                end
                set cck_start_id to cck_head.id
            else
                set cck_start to resolve_ref(cck_repo, cck_id)
                if cck_start.ok is no then
                    give back command_error(cck_start.message)
                end
                set cck_start_id to cck_start.id
            end
            if cck_start_id is nothing then
                give back command_error("Cannot create a branch before the first commit.")
            end
            set cck_start_obj to read_object(cck_repo, cck_start_id)
            if cck_start_obj.ok is no then
                give back command_error(cck_start_obj.message)
            end
            if cck_start_obj.obj.type is not OBJECT_COMMIT then
                give back command_error("Cannot create a branch at a " + cck_start_obj.obj.type + ": " + cck_start_id)
            end
            set cck_created to ref_set(cck_repo, "refs/heads/" + cck_new_branch, cck_start_id)
            if cck_created.ok is no then
                give back command_error(cck_created.message)
            end
            set cck_attach to "refs/heads/" + cck_new_branch
            set cck_resolved_id to cck_start_id
        else
            if not object_exists(cck_repo, cck_id) then
                set cck_resolved to resolve_ref(cck_repo, cck_id)
                if cck_resolved.ok is no then
                    give back command_error(cck_resolved.message)
                end
                if cck_resolved.id is nothing then
                    give back command_error("Ref has no commit: " + cck_id)
                end
                set cck_resolved_id to cck_resolved.id
                if starts_with(cck_resolved.name, "refs/heads/") then
                    set cck_attach to cck_resolved.name
                end
            end
        end
        set cck_previous_status to head_ref_status(cck_repo)
        if cck_previous_status.ok is no then
            if cck_new_branch is not "" then
                ref_delete(cck_repo, "refs/heads/" + cck_new_branch)
            end
            give back command_error(cck_previous_status.message)
        end
        set cck_previous_head to cck_previous_status.head
        set cck_head_switched to no
        if cck_attach is not "" then
            set cck_switched to set_head(cck_repo, cck_attach)
            if cck_switched.ok is no then
                set cck_cleanup to no
                if cck_new_branch is not "" then
                    set cck_removed_early to ref_delete(cck_repo, "refs/heads/" + cck_new_branch)
                    if cck_removed_early.ok is no then
                        set cck_cleanup to yes
                    end
                end
                if cck_cleanup is yes then
                    give back command_error(cck_switched.message + " (branch rollback incomplete for refs/heads/" + cck_new_branch + ")")
                end
                give back command_error(cck_switched.message)
            end
            set cck_head_switched to yes
        end
        set cck_result to checkout(cck_repo, cck_resolved_id, cck_target)
        if cck_result.ok is no then
            set cck_rb_errors to []
            if cck_head_switched is yes then
                set cck_restored to set_head(cck_repo, cck_previous_head)
                if cck_restored.ok is no then
                    set cck_rb_errors to push(cck_rb_errors, "HEAD restore: " + cck_restored.message)
                end
            end
            if cck_new_branch is not "" then
                set cck_removed to ref_delete(cck_repo, cck_attach)
                if cck_removed.ok is no then
                    set cck_rb_errors to push(cck_rb_errors, "branch delete: " + cck_removed.message)
                end
            end
            if length(cck_rb_errors) > 0 then
                give back command_error(cck_result.message + " (checkout rollback incomplete: " + join(cck_rb_errors, "; ") + ")")
            end
            if cck_attach is not "" then
                give back command_error(cck_result.message + " (checkout rolled back)")
            end
            give back command_error(cck_result.message)
        end
        give back command_success("Checked out " + short_id(cck_resolved_id) + " (" + to_text(cck_result.files) + " files) into " + cck_result.target + ".", yes)
    end

    to cli_status(cst_repo, cst_args)
        set cst_porcelain to no
        for each cst_token in cst_args
            if cst_token is "--porcelain" or cst_token is "-s" or cst_token is "--short" then
                set cst_porcelain to yes
            else
                give back command_error("Unknown status option: " + cst_token)
            end
        end
        set cst_result to status(cst_repo)
        if cst_result.ok is no then
            give back command_error(cst_result.message)
        end
        if cst_porcelain is no then
            give back command_success(format_status(cst_result), no)
        end
        set cst_lines to []
        for each cst_path in cst_result.changed
            set cst_lines to push(cst_lines, " M " + cst_path)
        end
        for each cst_path in cst_result.missing
            set cst_lines to push(cst_lines, " D " + cst_path)
        end
        for each cst_path in cst_result.untracked
            set cst_lines to push(cst_lines, "?? " + cst_path)
        end
        give back command_success(join(cst_lines, "\n"), no)
    end

    to cli_ls_files(lsf_repo, lsf_args)
        for each lsf_token in lsf_args
            if starts_with(lsf_token, "-") then
                give back command_error("Unknown ls-files option: " + lsf_token)
            else
                give back command_error("ls-files accepts no arguments.")
            end
        end
        set lsf_index to read_index(lsf_repo)
        if lsf_index.ok is no then
            give back command_error(lsf_index.message)
        end
        if length(lsf_index.entries) is 0 then
            give back command_success("", no)
        end
        set lsf_lines to []
        for each lsf_entry in sort(lsf_index.entries, "path")
            set lsf_lines to push(lsf_lines, lsf_entry.mode + " " + lsf_entry.id + "\t" + lsf_entry.path)
        end
        give back command_success(join(lsf_lines, "\n"), no)
    end

    to index_find(ixf_entries, ixf_path)
        for each ixf_entry in ixf_entries
            if ixf_entry.path is ixf_path then
                give back ixf_entry
            end
        end
        give back nothing
    end

    to index_upsert(iup_entries, iup_entry)
        set iup_result to []
        set iup_found to no
        for each iup_item in iup_entries
            if iup_item.path is iup_entry.path then
                set iup_result to push(iup_result, iup_entry)
                set iup_found to yes
            else
                set iup_result to push(iup_result, iup_item)
            end
        end
        if iup_found is no then
            set iup_result to push(iup_result, iup_entry)
        end
        give back sort(iup_result, "path")
    end

    to index_drop(ixd_entries, ixd_path)
        set ixd_result to []
        for each ixd_entry in ixd_entries
            if ixd_entry.path is not ixd_path then
                set ixd_result to push(ixd_result, ixd_entry)
            end
        end
        give back ixd_result
    end

    to cli_add(cad_repo, cad_args)
        set cad_all to no
        set cad_paths to []
        set cad_end to no
        for each cad_token in cad_args
            if cad_end is yes then
                set cad_paths to push(cad_paths, cad_token)
            else if cad_token is "--" then
                set cad_end to yes
            else if cad_token is "-A" or cad_token is "--all" then
                set cad_all to yes
            else if starts_with(cad_token, "-") then
                give back command_error("Unknown add option: " + cad_token)
            else
                set cad_paths to push(cad_paths, cad_token)
            end
        end
        // Normalize command-line paths the way a real staging command does:
        // accept "./name", a trailing slash on directories, and "." / "./"
        // as a request to reconcile the whole work tree.
        set cad_normalized to []
        for each cad_path in cad_paths
            set cad_clean to cad_path
            while starts_with(cad_clean, "./")
                set cad_clean to text.slice(cad_clean, 2, length(cad_clean) - 2)
            end
            while ends_with(cad_clean, "/") and length(cad_clean) > 1
                set cad_clean to text.slice(cad_clean, 0, length(cad_clean) - 1)
            end
            if cad_clean is "" or cad_clean is "." then
                set cad_all to yes
            else
                set cad_normalized to push(cad_normalized, cad_clean)
            end
        end
        set cad_paths to cad_normalized
        if cad_all is no and length(cad_paths) is 0 then
            give back command_error("add needs a path or --all.")
        end
        set cad_existing to read_index(cad_repo)
        if cad_existing.ok is no then
            give back command_error(cad_existing.message)
        end
        set cad_entries to cad_existing.entries
        set cad_added to 0
        set cad_warnings to []
        if cad_all is yes then
            set cad_scan to scan_work_tree(cad_repo.work_tree)
            if cad_scan.ok is no then
                give back command_error(cad_scan.message)
            end
            set cad_warnings to cad_scan.warnings
            set cad_entries to []
            for each cad_file in cad_scan.files
                set cad_blob to write_blob(cad_repo, cad_file.content)
                if cad_blob.ok is no then
                    give back command_error(cad_blob.message)
                end
                set cad_entries to push(cad_entries, {path: cad_file.path, id: cad_blob.id, mode: cad_file.mode})
                set cad_added to cad_added + 1
            end
        else
            for each cad_path in cad_paths
                set cad_parts to path_parts(cad_path)
                if cad_parts.ok is no then
                    give back command_error(cad_parts.message)
                end
                set cad_full to join_path(cad_repo.work_tree, cad_path)
                if not files.exists(cad_full) then
                    give back command_error("Path does not exist: " + cad_path)
                end
                if path_appears_symlink(cad_full, nothing) then
                    give back command_error("Refusing to add symlink: " + cad_path)
                end
                set cad_comp to has_symlink_component(cad_repo.work_tree, cad_path)
                if cad_comp.ok is yes then
                    give back command_error("Refusing to add path through symlink: " + cad_comp.path)
                end
                if is_directory(cad_full) then
                    set cad_scan to scan_directory(cad_full, cad_path + "/", [])
                    if cad_scan.ok is no then
                        give back command_error(cad_scan.message)
                    end
                    for each cad_warning in cad_scan.warnings
                        set cad_warnings to push(cad_warnings, cad_warning)
                    end
                    for each cad_file in cad_scan.files
                        set cad_blob to write_blob(cad_repo, cad_file.content)
                        if cad_blob.ok is no then
                            give back command_error(cad_blob.message)
                        end
                        set cad_entries to index_upsert(cad_entries, {path: cad_file.path, id: cad_blob.id, mode: cad_file.mode})
                        set cad_added to cad_added + 1
                    end
                else
                    if path_entry_exists(cad_full) and path_stat_is_regular_file(path_lstat_safe(cad_full)) is no then
                        give back command_error("Cannot read " + cad_path + ": non-regular files are not accepted.")
                    end
                    if path_text_size_bounded(cad_full, MAX_OBJECT_RECORD_BYTES) is no then
                        give back command_error("Cannot read " + cad_path + ": file exceeds the maximum size.")
                    end
                    set cad_content to ""
                    try
                        set cad_content to files.read(cad_full)
                    catch error of Error cad_problem
                        give back command_error("Cannot read " + cad_path + ": " + cad_problem.message)
                    end
                    set cad_blob to write_blob(cad_repo, cad_content)
                    if cad_blob.ok is no then
                        give back command_error(cad_blob.message)
                    end
                    set cad_entries to index_upsert(cad_entries, {path: cad_path, id: cad_blob.id, mode: MODE_FILE})
                    set cad_added to cad_added + 1
                end
            end
        end
        set cad_saved to write_index(cad_repo, sort(cad_entries, "path"))
        if cad_saved.ok is no then
            give back command_error(cad_saved.message)
        end
        set cad_message to "Added " + to_text(cad_added) + " file(s)."
        for each cad_warning in cad_warnings
            set cad_message to cad_message + "\nWarning: " + cad_warning
        end
        give back command_success(cad_message, yes)
    end

    to cli_rm(crm_repo, crm_args)
        set crm_cached to no
        set crm_paths to []
        set crm_end to no
        for each crm_token in crm_args
            if crm_end is yes then
                set crm_paths to push(crm_paths, crm_token)
            else if crm_token is "--" then
                set crm_end to yes
            else if crm_token is "-c" or crm_token is "--cached" then
                set crm_cached to yes
            else if starts_with(crm_token, "-") then
                give back command_error("Unknown rm option: " + crm_token)
            else
                set crm_paths to push(crm_paths, crm_token)
            end
        end
        if length(crm_paths) is 0 then
            give back command_error("rm needs at least one path.")
        end
        set crm_unique to []
        set crm_unique_lookup to lookup_new()
        for each crm_path in crm_paths
            if lookup_has(crm_unique_lookup, crm_path) then
                give back command_error("Duplicate path: " + crm_path)
            end
            set crm_unique_lookup to lookup_add(crm_unique_lookup, crm_path)
            set crm_unique to push(crm_unique, crm_path)
        end
        set crm_existing to read_index(crm_repo)
        if crm_existing.ok is no then
            give back command_error(crm_existing.message)
        end
        set crm_entries to crm_existing.entries
        for each crm_path in crm_paths
            set crm_parts to path_parts(crm_path)
            if crm_parts.ok is no then
                give back command_error(crm_parts.message)
            end
            if index_find(crm_entries, crm_path) is nothing then
                give back command_error("Path is not in the index: " + crm_path)
            end
        end
        // Reject every directory collision before deleting anything so a bad
        // path cannot leave the work tree half-removed while the index stays
        // unchanged.
        if crm_cached is no then
            for each crm_path in crm_paths
                set crm_full to join_path(crm_repo.work_tree, crm_path)
                set crm_comp to has_symlink_component(crm_repo.work_tree, crm_path)
                if crm_comp.ok is yes then
                    give back command_error("Refusing to remove path through symlink: " + crm_comp.path)
                end
                if path_appears_symlink(crm_full, nothing) then
                    give back command_error("Refusing to remove symlink: " + crm_path)
                end
                if files.exists(crm_full) and is_directory(crm_full) then
                    give back command_error("Path is a directory: " + crm_path)
                end
            end
        end
        for each crm_path in crm_paths
            if crm_cached is no then
                set crm_full to join_path(crm_repo.work_tree, crm_path)
                if path_appears_symlink(crm_full, nothing) then
                    give back command_error("Refusing to remove symlink: " + crm_path)
                end
                if files.exists(crm_full) then
                    if is_directory(crm_full) then
                        give back command_error("Path is a directory: " + crm_path)
                    end
                    if path_entry_exists(crm_full) and path_stat_is_regular_file(path_lstat_safe(crm_full)) is no then
                        give back command_error("Refusing to remove non-regular file: " + crm_path)
                    end
                    if remove_if_exists(crm_full) is no then
                        give back command_error("Cannot remove " + crm_path + ": file changed or became unsafe")
                    end
                end
            end
            set crm_entries to index_drop(crm_entries, crm_path)
        end
        set crm_saved to write_index(crm_repo, sort(crm_entries, "path"))
        if crm_saved.ok is no then
            give back command_error(crm_saved.message)
        end
        if crm_cached is yes then
            give back command_success("Removed " + to_text(length(crm_paths)) + " path(s) from the index.", yes)
        end
        give back command_success("Removed " + to_text(length(crm_paths)) + " path(s).", yes)
    end

    to cli_reset_unlocked(csr_repo, csr_args)
        set csr_paths to []
        set csr_end to no
        for each csr_token in csr_args
            if csr_end is yes then
                set csr_paths to push(csr_paths, csr_token)
            else if csr_token is "--" then
                set csr_end to yes
            else if starts_with(csr_token, "-") then
                give back command_error("Unknown reset option: " + csr_token)
            else
                set csr_paths to push(csr_paths, csr_token)
            end
        end
        set csr_existing to read_index(csr_repo)
        if csr_existing.ok is no then
            give back command_error(csr_existing.message)
        end
        set csr_entries to csr_existing.entries
        set csr_head to head_commit(csr_repo)
        if csr_head.ok is no then
            give back command_error(csr_head.message)
        end
        set csr_base to []
        if csr_head.id is not nothing then
            set csr_commit to read_commit(csr_repo, csr_head.id)
            if csr_commit.ok is no then
                give back command_error(csr_commit.message)
            end
            set csr_flat to flatten_tree(csr_repo, csr_commit.commit.tree)
            if csr_flat.ok is no then
                give back command_error(csr_flat.message)
            end
            set csr_base to csr_flat.entries
        end
        if length(csr_paths) is 0 then
            set csr_entries to csr_base
        else
            for each csr_path in csr_paths
                set csr_parts to path_parts(csr_path)
                if csr_parts.ok is no then
                    give back command_error(csr_parts.message)
                end
                set csr_base_entry to find_entry_by_path(csr_base, csr_path)
                if csr_base_entry is nothing then
                    set csr_entries to index_drop(csr_entries, csr_path)
                else
                    set csr_entries to index_upsert(csr_entries, {path: csr_path, id: csr_base_entry.id, mode: csr_base_entry.mode})
                end
            end
        end
        set csr_saved to write_index(csr_repo, sort(csr_entries, "path"))
        if csr_saved.ok is no then
            give back command_error(csr_saved.message)
        end
        give back command_success("Reset index to " + to_text(length(csr_entries)) + " entry(ies).", yes)
    end

    to cli_reset(csr_repo, csr_args)
        // Guard the read-compute-write cycle with one lease so concurrent
        // ref/index updates cannot be lost between the read and write.
        set csr_guard to mutation_begin(csr_repo)
        if csr_guard.ok is no then
            give back command_error(csr_guard.message)
        end
        set csr_repo.write_token to csr_guard.token
        set csr_result_full to cli_reset_unlocked(csr_repo, csr_args)
        give back mutation_finish(csr_repo, csr_guard, csr_result_full)
    end

    to cli_bundle(cbu_repo, cbu_args)
        if length(cbu_args) is not 1 then
            give back command_error("bundle needs one output path.")
        end
        if starts_with(cbu_args[0], "-") then
            give back command_error("Unknown bundle option: " + cbu_args[0])
        end
        set cbu_export to export_bundle(cbu_repo)
        if cbu_export.ok is no then
            give back command_error(cbu_export.message)
        end
        set cbu_written to atomic_write_text(cbu_args[0], cbu_export.text)
        if cbu_written.ok is no then
            give back command_error(cbu_written.message)
        end
        give back command_success("Wrote bundle with " + to_text(cbu_export.objects) + " object(s) to " + cbu_args[0] + ".", no)
    end

    to cli_restore(crr_repo, crr_args)
        set crr_force to no
        set crr_path to ""
        for each crr_token in crr_args
            if crr_token is "--force" or crr_token is "-f" then
                set crr_force to yes
            else if starts_with(crr_token, "-") then
                give back command_error("Unknown restore option: " + crr_token)
            else if crr_path is "" then
                set crr_path to crr_token
            else
                give back command_error("restore accepts one bundle path.")
            end
        end
        if crr_path is "" then
            give back command_error("restore needs a bundle path.")
        end
        if path_text_size_bounded(crr_path, MAX_BUNDLE_BYTES) is no then
            give back command_error("Bundle exceeds the maximum size: " + crr_path)
        end
        set crr_text to ""
        try
            set crr_text to files.read(crr_path)
        catch error of Error crr_problem
            give back command_error("Cannot read " + crr_path + ": " + crr_problem.message)
        end
        set crr_result to restore_bundle_text(crr_repo, crr_text, crr_force)
        if crr_result.ok is no then
            give back command_error(crr_result.message)
        end
        set crr_suffix to ""
        if crr_result.forced is yes then
            set crr_suffix to " (forced)"
        end
        give back command_success("Restored " + to_text(crr_result.objects) + " object(s), " + to_text(crr_result.refs) + " ref(s) and " + to_text(crr_result.index) + " index entry(ies) from " + crr_path + crr_suffix + ".", yes)
    end

    to cli_stats(css_repo, css_args)
        for each css_token in css_args
            if starts_with(css_token, "-") then
                give back command_error("Unknown stats option: " + css_token)
            else
                give back command_error("stats accepts no arguments.")
            end
        end
        set css_stats to object_stats(css_repo)
        if css_stats.ok is no then
            give back command_error(css_stats.message)
        end
        set css_lines to []
        set css_lines to push(css_lines, "objects: " + to_text(css_stats.total))
        set css_lines to push(css_lines, "blobs: " + to_text(css_stats.blobs))
        set css_lines to push(css_lines, "trees: " + to_text(css_stats.trees))
        set css_lines to push(css_lines, "commits: " + to_text(css_stats.commits))
        set css_lines to push(css_lines, "db: " + css_stats.path)
        give back command_success(join(css_lines, "\n"), no)
    end

    // ---- deep integrity helpers --------------------------------------------

    to object_reference_errors(ore_repo, ore_id, ore_obj)
        set ore_errors to []
        if not is_record(ore_obj) then
            set ore_errors to push(ore_errors, "Object " + short_id(ore_id) + " is not a valid object record.")
            give back ore_errors
        end
        if ore_obj.type is OBJECT_TREE then
            if not is_list(ore_obj.entries) then
                set ore_errors to push(ore_errors, "Tree " + short_id(ore_id) + " has no readable entries.")
                give back ore_errors
            end
            if length(ore_obj.entries) > MAX_TREE_ENTRIES then
                set ore_errors to push(ore_errors, "Tree " + short_id(ore_id) + " has too many entries.")
                give back ore_errors
            end
            for each ore_entry in ore_obj.entries
                set ore_kind to tree_kind(ore_entry.mode)
                set ore_read to read_object_lenient(ore_repo, ore_entry.id)
                if ore_read.ok is no then
                    set ore_errors to push(ore_errors, "Tree " + short_id(ore_id) + " entry '" + ore_entry.name + "' references missing object: " + ore_entry.id)
                else if ore_read.obj.type is not ore_kind then
                    set ore_errors to push(ore_errors, "Tree " + short_id(ore_id) + " entry '" + ore_entry.name + "' expects " + ore_kind + " but points to " + ore_read.obj.type + ": " + ore_entry.id)
                end
            end
        else if ore_obj.type is OBJECT_COMMIT then
            if not is_list(ore_obj.parents) or length(ore_obj.parents) > MAX_OBJECT_RECORDS then
                set ore_errors to push(ore_errors, "Commit " + short_id(ore_id) + " has too many parents.")
                give back ore_errors
            end
            set ore_tree to read_object_lenient(ore_repo, ore_obj.tree)
            if ore_tree.ok is no then
                set ore_errors to push(ore_errors, "Commit " + short_id(ore_id) + " references missing tree: " + ore_obj.tree)
            else if ore_tree.obj.type is not OBJECT_TREE then
                set ore_errors to push(ore_errors, "Commit " + short_id(ore_id) + " tree is not a tree: " + ore_obj.tree)
            end
            for each ore_parent in ore_obj.parents
                set ore_parent_read to read_object_lenient(ore_repo, ore_parent)
                if ore_parent_read.ok is no then
                    set ore_errors to push(ore_errors, "Commit " + short_id(ore_id) + " references missing parent: " + ore_parent)
                else if ore_parent_read.obj.type is not OBJECT_COMMIT then
                    set ore_errors to push(ore_errors, "Commit " + short_id(ore_id) + " parent is not a commit: " + ore_parent)
                end
            end
        end
        give back ore_errors
    end

    to collect_reachable(cre_repo)
        set cre_pending to []
        set cre_seen to []
        set cre_seen_lookup to lookup_new()
        set cre_refs to list_refs(cre_repo)
        if cre_refs.ok is no then
            give back {ok: no, ids: [], message: cre_refs.message}
        end
        for each cre_ref in cre_refs.refs
            set cre_pending to push(cre_pending, cre_ref.id)
        end
        set cre_head_status to head_ref_status(cre_repo)
        if cre_head_status.ok is no then
            give back {ok: no, ids: [], message: cre_head_status.message}
        end
        set cre_head to cre_head_status.head
        if starts_with(cre_head, "refs/") then
            set cre_head_ref to ref_get(cre_repo, cre_head)
            if cre_head_ref.ok is no then
                give back {ok: no, ids: [], message: cre_head_ref.message}
            end
            if cre_head_ref.id is not nothing then
                set cre_pending to push(cre_pending, cre_head_ref.id)
            end
        else if trim(cre_head) is not "" then
            set cre_pending to push(cre_pending, trim(cre_head))
        end
        set cre_index to read_index(cre_repo)
        if cre_index.ok is no then
            give back {ok: no, ids: [], message: cre_index.message}
        end
        for each cre_entry in cre_index.entries
            set cre_pending to push(cre_pending, cre_entry.id)
        end
        if length(cre_pending) > MAX_OBJECT_RECORDS then
            give back {ok: no, ids: [], message: "Reachability roots exceed the maximum of " + to_text(MAX_OBJECT_RECORDS) + " objects."}
        end
        while length(cre_pending) > 0
            set cre_id to cre_pending[length(cre_pending) - 1]
            set cre_pending to take(cre_pending, length(cre_pending) - 1)
            if not lookup_has(cre_seen_lookup, cre_id) then
                if length(cre_seen) >= MAX_OBJECT_RECORDS then
                    give back {ok: no, ids: [], message: "Reachability exceeds the maximum of " + to_text(MAX_OBJECT_RECORDS) + " objects."}
                end
                if length(cre_pending) > MAX_OBJECT_RECORDS then
                    give back {ok: no, ids: [], message: "Reachability worklist exceeds the maximum."}
                end
                set cre_seen_lookup to lookup_add(cre_seen_lookup, cre_id)
                set cre_seen to push(cre_seen, cre_id)
                set cre_read to read_object_lenient(cre_repo, cre_id)
                if cre_read.ok is no then
                    give back {ok: no, ids: [], message: "Cannot reach object while collecting: " + cre_read.message}
                end
                if cre_read.obj.type is OBJECT_COMMIT then
                    if not is_list(cre_read.obj.parents) or length(cre_read.obj.parents) > MAX_OBJECT_RECORDS then
                        give back {ok: no, ids: [], message: "Commit has too many parents while collecting reachability."}
                    end
                    set cre_pending to push(cre_pending, cre_read.obj.tree)
                    for each cre_parent in cre_read.obj.parents
                        set cre_pending to push(cre_pending, cre_parent)
                    end
                else if cre_read.obj.type is OBJECT_TREE then
                    if not is_list(cre_read.obj.entries) or length(cre_read.obj.entries) > MAX_TREE_ENTRIES then
                        give back {ok: no, ids: [], message: "Tree has too many entries while collecting reachability."}
                    end
                    for each cre_child in cre_read.obj.entries
                        set cre_pending to push(cre_pending, cre_child.id)
                    end
                end
            end
        end
        give back {ok: yes, ids: sort(cre_seen), message: ""}
    end

    to gc_repo_unlocked(gcr_repo, gcr_dry_run)
        set gcr_reach to collect_reachable(gcr_repo)
        if gcr_reach.ok is no then
            give back {ok: no, before: 0, after: 0, removed: 0, dry_run: gcr_dry_run, message: gcr_reach.message}
        end
        if not files.exists(gcr_repo.objects_path) then
            give back {ok: yes, before: 0, after: 0, removed: 0, dry_run: gcr_dry_run, message: ""}
        end
        if path_text_size_bounded(gcr_repo.objects_path, MAX_OBJECT_DB_BYTES) is no then
            give back {ok: no, removed: 0, kept: 0, dry_run: gcr_dry_run, message: "Object database exceeds the maximum size."}
        end
        set gcr_raw to ""
        try
            set gcr_raw to files.read(gcr_repo.objects_path)
        catch error of Error gcr_problem
            give back {ok: no, before: 0, after: 0, removed: 0, dry_run: gcr_dry_run, message: "Cannot read object database: " + gcr_problem.message}
        end
        if text_byte_length(gcr_raw) > MAX_OBJECT_DB_BYTES then
            give back {ok: no, before: 0, after: 0, removed: 0, dry_run: gcr_dry_run, message: "Object database exceeds the maximum size."}
        end
        set gcr_keep to []
        set gcr_before to 0
        set gcr_removed to 0
        set gcr_reach_lookup to lookup_new()
        for each gcr_reach_id in gcr_reach.ids
            set gcr_reach_lookup to lookup_add(gcr_reach_lookup, gcr_reach_id)
        end
        for each gcr_line in text.split(gcr_raw, "\n")
            if trim(gcr_line) is not "" then
                set gcr_before to gcr_before + 1
                if gcr_before > MAX_OBJECT_RECORDS then
                    give back {ok: no, before: gcr_before, after: length(gcr_keep), removed: gcr_removed, dry_run: gcr_dry_run, message: "Object database has too many records."}
                end
                if text_byte_length(gcr_line) > MAX_OBJECT_RECORD_BYTES then
                    give back {ok: no, before: gcr_before, after: length(gcr_keep), removed: gcr_removed, dry_run: gcr_dry_run, message: "Object database has a corrupt record; run repair first: object record is too large."}
                end
                set gcr_parsed to parse_object_line(gcr_line)
                if gcr_parsed.ok is no then
                    give back {ok: no, before: gcr_before, after: length(gcr_keep), removed: gcr_removed, dry_run: gcr_dry_run, message: "Object database has a corrupt record; run repair first: " + gcr_parsed.message}
                end
                if lookup_has(gcr_reach_lookup, gcr_parsed.id) then
                    set gcr_keep to push(gcr_keep, gcr_parsed.id + " " + json.stringify(gcr_parsed.obj))
                else
                    set gcr_removed to gcr_removed + 1
                end
            end
        end
        if gcr_dry_run is yes then
            give back {ok: yes, before: gcr_before, after: length(gcr_keep), removed: gcr_removed, dry_run: yes, message: ""}
        end
        set gcr_text to ""
        if length(gcr_keep) > 0 then
            set gcr_text to join(gcr_keep, "\n") + "\n"
        end
        set gcr_written to atomic_write_text(gcr_repo.objects_path, gcr_text)
        if gcr_written.ok is no then
            give back {ok: no, before: gcr_before, after: length(gcr_keep), removed: gcr_removed, dry_run: no, message: gcr_written.message}
        end
        give back {ok: yes, before: gcr_before, after: length(gcr_keep), removed: gcr_removed, dry_run: no, message: ""}
    end

    to gc_repo(gcr_repo, gcr_dry_run)
        set gcr_guard to mutation_begin(gcr_repo)
        if gcr_guard.ok is no then
            give back {ok: no, before: 0, after: 0, removed: 0, dry_run: gcr_dry_run, message: gcr_guard.message}
        end
        set gcr_repo.write_token to gcr_guard.token
        set gcr_result to gc_repo_unlocked(gcr_repo, gcr_dry_run)
        give back mutation_finish(gcr_repo, gcr_guard, gcr_result)
    end

    to duplicate_object_errors(dob_repo)
        set dob_errors to []
        if not files.exists(dob_repo.objects_path) then
            give back dob_errors
        end
        if path_text_size_bounded(dob_repo.objects_path, MAX_OBJECT_DB_BYTES) is no then
            give back ["Object database exceeds the maximum size."]
        end
        set dob_raw to ""
        try
            set dob_raw to files.read(dob_repo.objects_path)
        catch error
            give back dob_errors
        end
        if text_byte_length(dob_raw) > MAX_OBJECT_DB_BYTES then
            give back ["Object database exceeds the maximum size."]
        end
        set dob_seen to lookup_new()
        set dob_count to 0
        for each dob_line in text.split(dob_raw, "\n")
            if trim(dob_line) is not "" then
                set dob_count to dob_count + 1
                if dob_count > MAX_OBJECT_RECORDS then
                    give back ["Object database has too many records."]
                end
                if text_byte_length(dob_line) <= MAX_OBJECT_RECORD_BYTES then
                    set dob_parsed to parse_object_line(dob_line)
                    if dob_parsed.ok is yes then
                    if lookup_has(dob_seen, dob_parsed.id) then
                        set dob_errors to push(dob_errors, "Duplicate object record: " + dob_parsed.id)
                    else
                        set dob_seen to lookup_add(dob_seen, dob_parsed.id)
                    end
                    end
                end
            end
        end
        give back dob_errors
    end

    to verify_repo(vfr_repo)
        set vfr_db to read_object_db_lenient(vfr_repo)
        if vfr_db.ok is no then
            give back {ok: no, errors: [vfr_db.message], checked: 0, message: vfr_db.message}
        end
        set vfr_errors to []
        for each vfr_db_error in vfr_db.errors
            set vfr_errors to push(vfr_errors, vfr_db_error)
        end
        set vfr_checked to 0
        for each vfr_record in vfr_db.records
            if vfr_record.ok is yes then
                set vfr_checked to vfr_checked + 1
                set vfr_reference_errors to object_reference_errors(vfr_repo, vfr_record.id, vfr_record.obj)
                for each vfr_reference_error in vfr_reference_errors
                    set vfr_errors to push(vfr_errors, vfr_reference_error)
                end
            end
        end
        set vfr_refs to list_refs(vfr_repo)
        if vfr_refs.ok is no then
            set vfr_errors to push(vfr_errors, vfr_refs.message)
        else
            set vfr_ref_names to []
            set vfr_ref_lookup to lookup_new()
            for each vfr_ref in vfr_refs.refs
                if not starts_with(vfr_ref.name, "refs/") then
                    set vfr_errors to push(vfr_errors, "Ref name is not under refs/: " + vfr_ref.name)
                else if not valid_ref_name(vfr_ref.name) then
                    set vfr_errors to push(vfr_errors, "Ref name is invalid: " + vfr_ref.name)
                end
                if lookup_has(vfr_ref_lookup, vfr_ref.name) then
                    set vfr_errors to push(vfr_errors, "Duplicate ref: " + vfr_ref.name)
                else
                    set vfr_ref_lookup to lookup_add(vfr_ref_lookup, vfr_ref.name)
                    set vfr_ref_names to push(vfr_ref_names, vfr_ref.name)
                end
                if not object_exists(vfr_repo, vfr_ref.id) then
                    set vfr_errors to push(vfr_errors, "Ref points to missing object: " + vfr_ref.name + " -> " + vfr_ref.id)
                else if starts_with(vfr_ref.name, "refs/heads/") then
                    set vfr_ref_read to read_object_lenient(vfr_repo, vfr_ref.id)
                    if vfr_ref_read.ok is yes and vfr_ref_read.obj.type is not OBJECT_COMMIT then
                        set vfr_errors to push(vfr_errors, "Branch ref " + vfr_ref.name + " points to a " + vfr_ref_read.obj.type + " instead of a commit: " + vfr_ref.id)
                    end
                end
            end
        end
        // Validate the raw HEAD metadata file strictly so malformed,
        // whitespace-padded or dangling HEAD cannot be normalized away.
        set vfr_head_ok to no
        set vfr_head_raw to ""
        if not path_entry_exists(vfr_repo.head_path) then
            set vfr_errors to push(vfr_errors, "HEAD metadata does not exist.")
        else if path_appears_symlink(vfr_repo.head_path, nothing) then
            set vfr_errors to push(vfr_errors, "HEAD file is a symlink.")
        else
            set vfr_head_status to head_ref_status(vfr_repo)
            if vfr_head_status.ok is no then
                set vfr_errors to push(vfr_errors, vfr_head_status.message)
            else
                set vfr_head_raw to vfr_head_status.head
                set vfr_head_ok to yes
            end
        end
        if vfr_head_ok is yes and starts_with(vfr_head_raw, "refs/") then
            if not valid_ref_name(vfr_head_raw) then
                set vfr_errors to push(vfr_errors, "HEAD ref name is invalid: " + vfr_head_raw)
            else
                set vfr_head_ref to ref_get(vfr_repo, vfr_head_raw)
                if vfr_head_ref.ok is no then
                    set vfr_errors to push(vfr_errors, "HEAD ref does not exist: " + vfr_head_raw)
                else if vfr_head_ref.id is nothing then
                    // Unborn branch HEAD is valid: a repository with no commit
                    // yet still names its future branch, as in fresh init.
                    if not starts_with(vfr_head_raw, "refs/heads/") then
                        set vfr_errors to push(vfr_errors, "HEAD ref does not exist: " + vfr_head_raw)
                    end
                else if not object_exists(vfr_repo, vfr_head_ref.id) then
                    set vfr_errors to push(vfr_errors, "HEAD ref points to missing object: " + vfr_head_raw + " -> " + vfr_head_ref.id)
                else
                    set vfr_head_read to read_object_lenient(vfr_repo, vfr_head_ref.id)
                    if vfr_head_read.ok is yes and vfr_head_read.obj.type is not OBJECT_COMMIT then
                        set vfr_errors to push(vfr_errors, "HEAD ref " + vfr_head_raw + " points to a " + vfr_head_read.obj.type + " instead of a commit: " + vfr_head_ref.id)
                    end
                end
            end
        else if vfr_head_ok is yes then
            if has_control_char(vfr_head_raw) or has_non_nfc_char(vfr_head_raw) or contains(vfr_head_raw, " ") or contains(vfr_head_raw, "\t") then
                set vfr_errors to push(vfr_errors, "Detached HEAD target is invalid: " + vfr_head_raw)
            else if not object_exists(vfr_repo, vfr_head_raw) then
                set vfr_errors to push(vfr_errors, "Detached HEAD points to missing object: " + vfr_head_raw)
            else
                set vfr_head_read to read_object_lenient(vfr_repo, vfr_head_raw)
                if vfr_head_read.ok is yes and vfr_head_read.obj.type is not OBJECT_COMMIT then
                    set vfr_errors to push(vfr_errors, "Detached HEAD points to a " + vfr_head_read.obj.type + " instead of a commit: " + vfr_head_raw)
                end
            end
        end
        set vfr_index to read_index(vfr_repo)
        if vfr_index.ok is no then
            set vfr_errors to push(vfr_errors, vfr_index.message)
        else
            for each vfr_index_entry in vfr_index.entries
                set vfr_index_kind to tree_kind(vfr_index_entry.mode)
                set vfr_index_read to read_object_lenient(vfr_repo, vfr_index_entry.id)
                if vfr_index_read.ok is no then
                    set vfr_errors to push(vfr_errors, "Index entry '" + vfr_index_entry.path + "' references missing object: " + vfr_index_entry.id)
                else if vfr_index_read.obj.type is not vfr_index_kind then
                    set vfr_errors to push(vfr_errors, "Index entry '" + vfr_index_entry.path + "' expects " + vfr_index_kind + " but points to " + vfr_index_read.obj.type + ": " + vfr_index_entry.id)
                end
            end
        end
        if length(vfr_errors) is 0 then
            give back {ok: yes, errors: [], checked: vfr_checked, message: ""}
        end
        give back {ok: no, errors: vfr_errors, checked: vfr_checked, message: join(vfr_errors, "; ")}
    end

    to cli_verify(cvf_repo, cvf_args)
        set cvf_repair to no
        for each cvf_token in cvf_args
            if cvf_token is "--repair" then
                set cvf_repair to yes
            else
                give back command_error("Unknown fsck option: " + cvf_token)
            end
        end
        set cvf_repaired to nothing
        if cvf_repair is yes then
            set cvf_repaired to repair_repo(cvf_repo)
            if cvf_repaired.ok is no then
                give back command_error("Cannot repair object database: " + cvf_repaired.message)
            end
        end
        set cvf_result to verify_repo(cvf_repo)
        if cvf_result.ok is no then
            set cvf_lines to ["Repository has integrity errors:"]
            for each cvf_error in cvf_result.errors
                set cvf_lines to push(cvf_lines, "- " + cvf_error)
            end
            give back command_error(join(cvf_lines, "\n"))
        end
        if cvf_repaired is not nothing then
            set cvf_summary to "repaired " + to_text(cvf_repaired.before) + " record(s): dropped " + to_text(cvf_repaired.dropped) + ", duplicates " + to_text(cvf_repaired.duplicates) + "; ok " + to_text(cvf_result.checked) + " objects verified"
            give back command_success(cvf_summary, cvf_repaired.repaired)
        end
        give back command_success("ok " + to_text(cvf_result.checked) + " objects verified", no)
    end

    to cli_repair(cre_repo, cre_args)
        for each cre_token in cre_args
            if starts_with(cre_token, "-") then
                give back command_error("Unknown repair option: " + cre_token)
            else
                give back command_error("repair accepts no arguments.")
            end
        end
        set cre_result to repair_repo(cre_repo)
        if cre_result.ok is no then
            give back command_error(cre_result.message)
        end
        set cre_message to "Scanned " + to_text(cre_result.before) + " record(s); dropped " + to_text(cre_result.dropped) + ", duplicates " + to_text(cre_result.duplicates) + ", kept " + to_text(cre_result.after) + "."
        give back command_success(cre_message, cre_result.repaired)
    end

    to cli_lock(clk_repo, clk_args)
        for each clk_token in clk_args
            if starts_with(clk_token, "-") then
                give back command_error("Unknown lock option: " + clk_token)
            else
                give back command_error("lock accepts no arguments.")
            end
        end
        set clk_status to lock_info(clk_repo)
        set clk_lines to []
        set clk_lines to push(clk_lines, "path: " + clk_status.path)
        set clk_lines to push(clk_lines, "locked: " + to_text(clk_status.exists))
        if clk_status.exists is yes then
            set clk_lines to push(clk_lines, "valid: " + to_text(clk_status.valid))
            set clk_lines to push(clk_lines, "stale: " + to_text(clk_status.stale))
            set clk_lines to push(clk_lines, "pid: " + to_text(clk_status.pid))
            set clk_lines to push(clk_lines, "age: " + to_text(clk_status.age))
            set clk_lines to push(clk_lines, "alive: " + to_text(clk_status.alive))
            set clk_lines to push(clk_lines, "token: " + clk_status.token)
        end
        give back command_success(join(clk_lines, "\n"), no)
    end

    to cli_refs(crf_repo, crf_args)
        for each crf_token in crf_args
            if starts_with(crf_token, "-") then
                give back command_error("Unknown refs option: " + crf_token)
            else
                give back command_error("refs accepts no arguments.")
            end
        end
        set crf_list to list_refs(crf_repo)
        if crf_list.ok is no then
            give back command_error(crf_list.message)
        end
        set crf_lines to []
        set crf_head to head_commit(crf_repo)
        if crf_head.ok is yes and crf_head.id is not nothing then
            set crf_lines to push(crf_lines, crf_head.id + " HEAD (" + head_ref(crf_repo) + ")")
        end
        for each crf_ref in crf_list.refs
            set crf_lines to push(crf_lines, crf_ref.id + " " + crf_ref.name)
        end
        give back command_success(join(crf_lines, "\n"), no)
    end

    to cli_branch(cbr_repo, cbr_args)
        if length(cbr_args) is 0 then
            set cbr_list to list_refs(cbr_repo)
            if cbr_list.ok is no then
                give back command_error(cbr_list.message)
            end
            set cbr_lines to []
            set cbr_current to head_ref(cbr_repo)
            for each cbr_ref in cbr_list.refs
                if starts_with(cbr_ref.name, "refs/heads/") then
                    set cbr_name to text.slice(cbr_ref.name, length("refs/heads/"), length(cbr_ref.name) - length("refs/heads/"))
                    set cbr_prefix to "  "
                    if cbr_ref.name is cbr_current then
                        set cbr_prefix to "* "
                    end
                    set cbr_lines to push(cbr_lines, cbr_prefix + cbr_name)
                end
            end
            give back command_success(join(cbr_lines, "\n"), no)
        end
        set cbr_mode to "create"
        set cbr_offset to 0
        if cbr_args[0] is "-d" or cbr_args[0] is "--delete" or cbr_args[0] is "-D" then
            set cbr_mode to "delete"
            set cbr_offset to 1
        else if cbr_args[0] is "-m" or cbr_args[0] is "--move" then
            set cbr_mode to "move"
            set cbr_offset to 1
        else if cbr_args[0] is "--list" or cbr_args[0] is "-l" then
            set cbr_mode to "list"
            set cbr_offset to 1
        else if cbr_args[0] is "--show-current" or cbr_args[0] is "--current" then
            set cbr_mode to "current"
            set cbr_offset to 1
        end
        if cbr_mode is "current" then
            if length(cbr_args) is not 1 then
                give back command_error("branch --show-current accepts no names.")
            end
            set cbr_target to head_ref(cbr_repo)
            set cbr_branch_prefix to "refs/heads/"
            if starts_with(cbr_target, cbr_branch_prefix) then
                give back command_success(text.slice(cbr_target, length(cbr_branch_prefix), length(cbr_target) - length(cbr_branch_prefix)), no)
            end
            give back command_success("", no)
        end
        if cbr_mode is "list" then
            if length(cbr_args) is not 1 then
                give back command_error("branch --list accepts no names.")
            end
            set cbr_list to list_refs(cbr_repo)
            if cbr_list.ok is no then
                give back command_error(cbr_list.message)
            end
            set cbr_lines to []
            set cbr_current to head_ref(cbr_repo)
            for each cbr_ref in cbr_list.refs
                if starts_with(cbr_ref.name, "refs/heads/") then
                    set cbr_name to text.slice(cbr_ref.name, length("refs/heads/"), length(cbr_ref.name) - length("refs/heads/"))
                    set cbr_prefix to "  "
                    if cbr_ref.name is cbr_current then
                        set cbr_prefix to "* "
                    end
                    set cbr_lines to push(cbr_lines, cbr_prefix + cbr_name)
                end
            end
            give back command_success(join(cbr_lines, "\n"), no)
        end
        if cbr_mode is "delete" then
            if length(cbr_args) - cbr_offset < 1 then
                give back command_error("branch -d needs a branch name.")
            end
            if length(cbr_args) - cbr_offset > 1 then
                give back command_error("branch -d accepts one branch name.")
            end
            set cbr_name to cbr_args[cbr_offset]
            set cbr_current_status to head_ref_status(cbr_repo)
            if cbr_current_status.ok is no then
                give back command_error(cbr_current_status.message)
            end
            set cbr_current to cbr_current_status.head
            if cbr_current is "refs/heads/" + cbr_name then
                give back command_error("Cannot delete the current branch: " + cbr_name)
            end
            set cbr_removed to ref_delete(cbr_repo, "refs/heads/" + cbr_name)
            if cbr_removed.ok is no then
                give back command_error(cbr_removed.message)
            end
            if cbr_removed.found is no then
                give back command_error("Branch not found: " + cbr_name)
            end
            give back command_success("Deleted branch " + cbr_name + ".", yes)
        end
        if cbr_mode is "move" then
            if length(cbr_args) - cbr_offset is not 2 then
                give back command_error("branch -m needs an old and a new name.")
            end
            set cbr_old to cbr_args[cbr_offset]
            set cbr_new to cbr_args[cbr_offset + 1]
            if valid_branch_name(cbr_new) is no then
                give back command_error("Invalid branch name: " + cbr_new)
            end
            set cbr_found to ref_get(cbr_repo, "refs/heads/" + cbr_old)
            if cbr_found.ok is no then
                give back command_error(cbr_found.message)
            end
            if cbr_found.id is nothing then
                give back command_error("Branch not found: " + cbr_old)
            end
            if cbr_old is cbr_new then
                give back command_success("Branch " + cbr_old + " is already named " + cbr_new + ".", no)
            end
            set cbr_existing to ref_get(cbr_repo, "refs/heads/" + cbr_new)
            if cbr_existing.ok is no then
                give back command_error(cbr_existing.message)
            end
            if cbr_existing.id is not nothing then
                give back command_error("Branch already exists: " + cbr_new)
            end
            set cbr_saved to ref_set(cbr_repo, "refs/heads/" + cbr_new, cbr_found.id)
            if cbr_saved.ok is no then
                give back command_error(cbr_saved.message)
            end
            set cbr_old_head_status to head_ref_status(cbr_repo)
            if cbr_old_head_status.ok is no then
                give back command_error(cbr_old_head_status.message)
            end
            set cbr_old_head to cbr_old_head_status.head
            set cbr_was_current to no
            if cbr_old_head is "refs/heads/" + cbr_old then
                set cbr_was_current to yes
            end
            set cbr_removed to ref_delete(cbr_repo, "refs/heads/" + cbr_old)
            if cbr_removed.ok is no then
                set cbr_undo to ref_delete(cbr_repo, "refs/heads/" + cbr_new)
                if cbr_undo.ok is no then
                    give back command_error("Cannot remove old branch: " + cbr_removed.message + "; rollback failed: " + cbr_undo.message)
                end
                give back command_error("Cannot remove old branch: " + cbr_removed.message)
            end
            if cbr_was_current is yes then
                set cbr_head_set to set_head(cbr_repo, "refs/heads/" + cbr_new)
                if cbr_head_set.ok is no then
                    set cbr_restore_ref to ref_set(cbr_repo, "refs/heads/" + cbr_old, cbr_found.id)
                    set cbr_undo to ref_delete(cbr_repo, "refs/heads/" + cbr_new)
                    if cbr_restore_ref.ok is no then
                        give back command_error("Cannot update HEAD for renamed branch: " + cbr_head_set.message + "; rollback failed: " + cbr_restore_ref.message)
                    end
                    if cbr_undo.ok is no then
                        give back command_error("Cannot update HEAD for renamed branch: " + cbr_head_set.message + "; rollback failed: " + cbr_undo.message)
                    end
                    give back command_error("Cannot update HEAD for renamed branch: " + cbr_head_set.message)
                end
            end
            give back command_success("Renamed branch " + cbr_old + " to " + cbr_new + ".", yes)
        end
        if length(cbr_args) - cbr_offset > 1 then
            give back command_error("branch accepts one name.")
        end
        set cbr_name to cbr_args[cbr_offset]
        if valid_branch_name(cbr_name) is no then
            give back command_error("Invalid branch name: " + cbr_name)
        end
        set cbr_existing to ref_get(cbr_repo, "refs/heads/" + cbr_name)
        if cbr_existing.ok is no then
            give back command_error(cbr_existing.message)
        end
        if cbr_existing.id is not nothing then
            give back command_error("Branch already exists: " + cbr_name)
        end
        set cbr_head to head_commit(cbr_repo)
        if cbr_head.ok is no then
            give back command_error(cbr_head.message)
        end
        if cbr_head.id is nothing then
            give back command_error("Cannot create a branch before the first commit.")
        end
        set cbr_head_obj to read_object(cbr_repo, cbr_head.id)
        if cbr_head_obj.ok is no then
            give back command_error(cbr_head_obj.message)
        end
        if cbr_head_obj.obj.type is not OBJECT_COMMIT then
            give back command_error("Cannot create a branch at a " + cbr_head_obj.obj.type + ": " + cbr_head.id)
        end
        set cbr_saved to ref_set(cbr_repo, "refs/heads/" + cbr_name, cbr_head.id)
        if cbr_saved.ok is no then
            give back command_error(cbr_saved.message)
        end
        give back command_success("Created branch " + cbr_name + " at " + short_id(cbr_head.id) + ".", yes)
    end

    to cli_rev_parse(crp_repo, crp_args)
        set crp_name to ""
        set crp_short to no
        set crp_verify to no
        set crp_abbrev to no
        for each crp_token in crp_args
            if crp_token is "--short" then
                set crp_short to yes
            else if crp_token is "--verify" then
                set crp_verify to yes
            else if crp_token is "--abbrev-ref" then
                set crp_abbrev to yes
            else if starts_with(crp_token, "-") then
                give back command_error("Unknown rev-parse option: " + crp_token)
            else if crp_name is "" then
                set crp_name to crp_token
            else
                give back command_error("rev-parse accepts one name.")
            end
        end
        if crp_name is "" then
            give back command_error("rev-parse needs a ref, HEAD or object id.")
        end
        set crp_resolved to resolve_ref(crp_repo, crp_name)
        if crp_resolved.ok is no then
            give back command_error(crp_resolved.message)
        end
        if crp_resolved.id is nothing then
            give back command_error("Ref has no commit: " + crp_name)
        end
        if crp_verify is yes then
            if not object_exists(crp_repo, crp_resolved.id) then
                give back command_error("Object not found: " + crp_resolved.id)
            end
        end
        if crp_abbrev is yes then
            set crp_branch_prefix to "refs/heads/"
            if starts_with(crp_resolved.name, crp_branch_prefix) then
                give back command_success(text.slice(crp_resolved.name, length(crp_branch_prefix), length(crp_resolved.name) - length(crp_branch_prefix)), no)
            end
            if crp_name is "HEAD" then
                set crp_head_target to head_ref(crp_repo)
                if starts_with(crp_head_target, crp_branch_prefix) then
                    give back command_success(text.slice(crp_head_target, length(crp_branch_prefix), length(crp_head_target) - length(crp_branch_prefix)), no)
                end
                give back command_success("HEAD", no)
            end
            give back command_success(crp_resolved.name, no)
        end
        if crp_short is yes then
            give back command_success(short_id(crp_resolved.id), no)
        end
        give back command_success(crp_resolved.id, no)
    end

    to cli_gc(cgc_repo, cgc_args)
        set cgc_dry_run to no
        for each cgc_token in cgc_args
            if cgc_token is "--dry-run" or cgc_token is "-n" then
                set cgc_dry_run to yes
            else
                give back command_error("Unknown gc option: " + cgc_token)
            end
        end
        set cgc_result to gc_repo(cgc_repo, cgc_dry_run)
        if cgc_result.ok is no then
            give back command_error(cgc_result.message)
        end
        if cgc_dry_run is yes then
            give back command_success("Would remove " + to_text(cgc_result.removed) + " object(s); kept " + to_text(cgc_result.after) + ".", no)
        end
        set cgc_changed to no
        if cgc_result.removed > 0 then
            set cgc_changed to yes
        end
        give back command_success("Removed " + to_text(cgc_result.removed) + " object(s); kept " + to_text(cgc_result.after) + ".", cgc_changed)
    end

    to cli_tag(ctg_repo, ctg_args)
        set ctg_list to no
        set ctg_delete to no
        set ctg_offset to 0
        if length(ctg_args) > 0 then
            if ctg_args[0] is "-l" or ctg_args[0] is "--list" then
                set ctg_list to yes
                set ctg_offset to 1
            else if ctg_args[0] is "-d" or ctg_args[0] is "--delete" then
                set ctg_delete to yes
                set ctg_offset to 1
            end
        end
        if ctg_list is yes or length(ctg_args) is 0 then
            if length(ctg_args) - ctg_offset > 0 then
                give back command_error("tag --list accepts no names.")
            end
            set ctg_refs to list_refs(ctg_repo)
            if ctg_refs.ok is no then
                give back command_error(ctg_refs.message)
            end
            set ctg_lines to []
            for each ctg_ref in ctg_refs.refs
                if starts_with(ctg_ref.name, "refs/tags/") then
                    set ctg_lines to push(ctg_lines, text.slice(ctg_ref.name, length("refs/tags/"), length(ctg_ref.name) - length("refs/tags/")))
                end
            end
            give back command_success(join(ctg_lines, "\n"), no)
        end
        if ctg_delete is yes then
            if length(ctg_args) - ctg_offset is not 1 then
                give back command_error("tag -d needs one tag name.")
            end
            set ctg_name to ctg_args[ctg_offset]
            if valid_branch_name(ctg_name) is no then
                give back command_error("Invalid tag name: " + ctg_name)
            end
            set ctg_removed to ref_delete(ctg_repo, "refs/tags/" + ctg_name)
            if ctg_removed.ok is no then
                give back command_error(ctg_removed.message)
            end
            if ctg_removed.found is no then
                give back command_error("Tag not found: " + ctg_name)
            end
            give back command_success("Deleted tag " + ctg_name + ".", yes)
        end
        if length(ctg_args) - ctg_offset < 1 or length(ctg_args) - ctg_offset > 2 then
            give back command_error("tag needs a name and an optional object id.")
        end
        set ctg_name to ctg_args[ctg_offset]
        if valid_branch_name(ctg_name) is no then
            give back command_error("Invalid tag name: " + ctg_name)
        end
        set ctg_existing to ref_get(ctg_repo, "refs/tags/" + ctg_name)
        if ctg_existing.ok is no then
            give back command_error(ctg_existing.message)
        end
        if ctg_existing.id is not nothing then
            give back command_error("Tag already exists: " + ctg_name)
        end
        set ctg_target to nothing
        if length(ctg_args) - ctg_offset is 2 then
            set ctg_resolved to resolve_ref(ctg_repo, ctg_args[ctg_offset + 1])
            if ctg_resolved.ok is no then
                give back command_error(ctg_resolved.message)
            end
            set ctg_target to ctg_resolved.id
        else
            set ctg_head to head_commit(ctg_repo)
            if ctg_head.ok is no then
                give back command_error(ctg_head.message)
            end
            set ctg_target to ctg_head.id
        end
        if ctg_target is nothing then
            give back command_error("Cannot tag before the first commit.")
        end
        set ctg_saved to ref_set(ctg_repo, "refs/tags/" + ctg_name, ctg_target)
        if ctg_saved.ok is no then
            give back command_error(ctg_saved.message)
        end
        give back command_success("Tagged " + ctg_name + " at " + short_id(ctg_target) + ".", yes)
    end

    // ---- command dispatch ---------------------------------------------------

    to run_command_ex(rcm_root, rcm_arguments, rcm_stale_age)
        if length(rcm_arguments) is 0 then
            give back command_error("No command. Try 'help'.")
        end
        set rcm_command to lowercase(rcm_arguments[0])
        set rcm_rest to skip(rcm_arguments, 1)
        if rcm_command is "help" or rcm_command is "--help" or rcm_command is "-h" then
            give back command_success(usage(0), no)
        end
        if rcm_command is "version" or rcm_command is "--version" or rcm_command is "-v" then
            give back command_success(version(), no)
        end
        if rcm_command is "init" then
            if length(rcm_rest) > 1 then
                give back command_error("init accepts at most one directory.")
            end
            set rcm_target to rcm_root
            if length(rcm_rest) > 0 then
                set rcm_target to rcm_rest[0]
            end
            set rcm_initialized to init(rcm_target)
            if rcm_initialized.ok is no then
                give back command_error(rcm_initialized.message)
            end
            if rcm_initialized.created is yes then
                give back command_success("Initialized app-git repository at " + rcm_target + ".", yes)
            end
            give back command_success("Repository already exists at " + rcm_target + ".", no)
        end
        set rcm_opened to open_repo(rcm_root)
        if rcm_opened.ok is no then
            give back command_error(rcm_opened.message)
        end
        set rcm_repo to rcm_opened.repo
        set rcm_mutating to no
        if rcm_command is "hash-object" then
            if contains(rcm_rest, "-w") then
                set rcm_mutating to yes
            end
        end
        if rcm_command is "write-tree" or rcm_command is "commit-tree" or rcm_command is "commit" or rcm_command is "checkout" or rcm_command is "branch" then
            if rcm_command is "branch" then
                if length(rcm_rest) > 0 then
                    if rcm_rest[0] is not "-l" and rcm_rest[0] is not "--list" and rcm_rest[0] is not "--show-current" and rcm_rest[0] is not "--current" then
                        set rcm_mutating to yes
                    end
                end
            else
                set rcm_mutating to yes
            end
        end
        if rcm_command is "add" or rcm_command is "rm" or rcm_command is "reset" or rcm_command is "restore" then
            set rcm_mutating to yes
        end
        if rcm_command is "repair" or rcm_command is "recover" then
            set rcm_mutating to yes
        end
        if (rcm_command is "fsck" or rcm_command is "verify") and contains(rcm_rest, "--repair") then
            set rcm_mutating to yes
        end
        if rcm_command is "gc" then
            if contains(rcm_rest, "--dry-run") is no and contains(rcm_rest, "-n") is no then
                set rcm_mutating to yes
            end
        end
        if rcm_command is "tag" then
            if length(rcm_rest) > 0 then
                if rcm_rest[0] is not "-l" and rcm_rest[0] is not "--list" then
                    set rcm_mutating to yes
                end
            end
        end
        if rcm_command is "unlock" then
            set rcm_mutating to no
        end
        set rcm_lock_token to ""
        if rcm_mutating is yes then
            set rcm_lock to acquire_lock_aged(rcm_repo, rcm_stale_age)
            if rcm_lock.ok is no then
                give back command_error(rcm_lock.message)
            end
            set rcm_lock_token to rcm_lock.token
            set rcm_repo.write_token to rcm_lock.token
        end
        set rcm_result to nothing
        if rcm_command is "hash-object" then
            set rcm_result to cli_hash_object(rcm_repo, rcm_rest)
        else if rcm_command is "cat-file" or rcm_command is "show" then
            set rcm_result to cli_cat_file(rcm_repo, rcm_rest)
        else if rcm_command is "write-tree" then
            set rcm_result to cli_write_tree(rcm_repo, rcm_rest)
        else if rcm_command is "ls-tree" then
            set rcm_result to cli_ls_tree(rcm_repo, rcm_rest)
        else if rcm_command is "ls-files" or rcm_command is "index" then
            set rcm_result to cli_ls_files(rcm_repo, rcm_rest)
        else if rcm_command is "add" then
            set rcm_result to cli_add(rcm_repo, rcm_rest)
        else if rcm_command is "rm" then
            set rcm_result to cli_rm(rcm_repo, rcm_rest)
        else if rcm_command is "reset" then
            set rcm_result to cli_reset(rcm_repo, rcm_rest)
        else if rcm_command is "commit-tree" then
            set rcm_result to cli_commit_tree(rcm_repo, rcm_rest)
        else if rcm_command is "commit" then
            set rcm_result to cli_commit(rcm_repo, rcm_rest)
        else if rcm_command is "log" then
            set rcm_result to cli_log(rcm_repo, rcm_rest)
        else if rcm_command is "rev-list" or rcm_command is "revlist" then
            set rcm_result to cli_rev_list(rcm_repo, rcm_rest)
        else if rcm_command is "diff" then
            set rcm_result to cli_diff(rcm_repo, rcm_rest)
        else if rcm_command is "checkout" then
            set rcm_result to cli_checkout(rcm_repo, rcm_rest)
        else if rcm_command is "status" then
            set rcm_result to cli_status(rcm_repo, rcm_rest)
        else if rcm_command is "stats" or rcm_command is "count-objects" then
            set rcm_result to cli_stats(rcm_repo, rcm_rest)
        else if rcm_command is "bundle" or rcm_command is "export" then
            set rcm_result to cli_bundle(rcm_repo, rcm_rest)
        else if rcm_command is "restore" then
            set rcm_result to cli_restore(rcm_repo, rcm_rest)
        else if rcm_command is "fsck" or rcm_command is "verify" then
            set rcm_result to cli_verify(rcm_repo, rcm_rest)
        else if rcm_command is "repair" or rcm_command is "recover" then
            set rcm_result to cli_repair(rcm_repo, rcm_rest)
        else if rcm_command is "gc" or rcm_command is "prune" then
            set rcm_result to cli_gc(rcm_repo, rcm_rest)
        else if rcm_command is "lock" or rcm_command is "lock-info" or rcm_command is "lock_info" then
            set rcm_result to cli_lock(rcm_repo, rcm_rest)
        else if rcm_command is "unlock" then
            if length(rcm_rest) > 0 then
                set rcm_result to command_error("unlock accepts no arguments.")
            else if files.exists(rcm_repo.lock_path) then
                set rcm_lock_status to lock_status(rcm_repo, LOCK_STALE_AGE)
                set rcm_owned_lock to no
                if rcm_lock_status.valid is yes and not is_blank_text(rcm_lock_status.token) then
                    set rcm_owned_lock to yes
                end
                if rcm_owned_lock is yes and rcm_lock_status.stale is no then
                    set rcm_result to command_error("Refusing to remove an active lock owned by pid " + to_text(rcm_lock_status.pid) + ".")
                else
                    set rcm_unlocked to remove_if_exists(rcm_repo.lock_path)
                    if rcm_unlocked is yes then
                        set rcm_result to command_success("Removed lock.", yes)
                    else
                        set rcm_result to command_error("Cannot remove lock: " + rcm_repo.lock_path)
                    end
                end
            else
                set rcm_result to command_success("No lock present.", no)
            end
        else if rcm_command is "refs" or rcm_command is "show-ref" then
            set rcm_result to cli_refs(rcm_repo, rcm_rest)
        else if rcm_command is "branch" then
            set rcm_result to cli_branch(rcm_repo, rcm_rest)
        else if rcm_command is "tag" then
            set rcm_result to cli_tag(rcm_repo, rcm_rest)
        else if rcm_command is "rev-parse" then
            set rcm_result to cli_rev_parse(rcm_repo, rcm_rest)
        else
            set rcm_result to command_error("Unknown command '" + rcm_command + "'. Try 'help'.")
        end
        if rcm_mutating is yes then
            set rcm_released to release_lock_owned(rcm_repo, rcm_lock_token)
            if rcm_released.ok is no then
                if rcm_result is nothing then
                    set rcm_result to command_error("Cannot release repository lock: " + rcm_released.message)
                else if rcm_result.ok is yes then
                    set rcm_result to command_error("Command completed but the repository lock could not be released: " + rcm_released.message)
                else
                    set rcm_result.message to rcm_result.message + " (also: lock release failed: " + rcm_released.message + ")"
                end
            end
        end
        give back rcm_result
    end

    to run_command(rcm_root, rcm_arguments)
        give back run_command_ex(rcm_root, rcm_arguments, 0)
    end

    to main_result(mna_arguments)
        set mna_root to "."
        set mna_stale_age to 0
        set mna_index to 0
        set mna_more to yes
        while mna_index < length(mna_arguments) and mna_more is yes
            set mna_token to mna_arguments[mna_index]
            if mna_token is "--repo" or mna_token is "-C" then
                if mna_index + 1 >= length(mna_arguments) then
                    set mna_problem to "Error: " + mna_token + " needs a directory."
                    console.error(mna_problem)
                    give back command_error(mna_problem)
                end
                set mna_root to mna_arguments[mna_index + 1]
                set mna_index to mna_index + 2
            else if starts_with(mna_token, "--repo=") then
                set mna_root to text.slice(mna_token, length("--repo="), length(mna_token) - length("--repo="))
                set mna_index to mna_index + 1
            else if mna_token is "--stale-lock-age" then
                if mna_index + 1 >= length(mna_arguments) then
                    set mna_problem to "Error: --stale-lock-age needs a number."
                    console.error(mna_problem)
                    give back command_error(mna_problem)
                end
                set mna_parsed to number_or_nothing(mna_arguments[mna_index + 1])
                if mna_parsed is nothing then
                    set mna_problem to "Error: --stale-lock-age must be a non-negative whole number."
                    console.error(mna_problem)
                    give back command_error(mna_problem)
                end
                if mna_parsed < 0 then
                    set mna_problem to "Error: --stale-lock-age must be a non-negative whole number."
                    console.error(mna_problem)
                    give back command_error(mna_problem)
                end
                if floor(mna_parsed) is not mna_parsed then
                    set mna_problem to "Error: --stale-lock-age must be a non-negative whole number."
                    console.error(mna_problem)
                    give back command_error(mna_problem)
                end
                set mna_stale_age to floor(mna_parsed)
                set mna_index to mna_index + 2
            else if starts_with(mna_token, "--stale-lock-age=") then
                set mna_parsed to number_or_nothing(text.slice(mna_token, length("--stale-lock-age="), length(mna_token) - length("--stale-lock-age=")))
                if mna_parsed is nothing then
                    set mna_problem to "Error: --stale-lock-age must be a non-negative whole number."
                    console.error(mna_problem)
                    give back command_error(mna_problem)
                end
                if mna_parsed < 0 then
                    set mna_problem to "Error: --stale-lock-age must be a non-negative whole number."
                    console.error(mna_problem)
                    give back command_error(mna_problem)
                end
                if floor(mna_parsed) is not mna_parsed then
                    set mna_problem to "Error: --stale-lock-age must be a non-negative whole number."
                    console.error(mna_problem)
                    give back command_error(mna_problem)
                end
                set mna_stale_age to floor(mna_parsed)
                set mna_index to mna_index + 1
            else
                set mna_more to no
            end
        end
        set mna_args to skip(mna_arguments, mna_index)
        set mna_result to run_command_ex(mna_root, mna_args, mna_stale_age)
        if mna_result.ok is yes then
            if mna_result.output is not "" then
                say mna_result.output
            end
        else
            console.error("Error: " + mna_result.message)
        end
        give back mna_result
    end

    // Keep the historical main() API returning nothing while exposing the
    // structured command result through main_result() for the CLI entry points.
    to main(mna_arguments)
        main_result(mna_arguments)
        give back nothing
    end

    export all
end
