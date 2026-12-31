module CsvInspector

    constant DEFAULT_MAX_WIDTH to 24
    constant APP_NAME to "csv_inspector"
    constant APP_VERSION to "0.3.0"
    constant SNAPSHOT_VERSION to 1
    constant DEFAULT_LOCK_SUFFIX to ".lock"
    constant DETECT_SAMPLE_CHARS to 65536
    constant LOOP_CHUNK to 200000
    constant SCAN_CHUNK to 400000
    constant MAX_LOCK_WAIT to 5
    constant MIN_LOCK_POLL to 0.001
    constant MAX_LOCK_ATTEMPTS to 5000
    constant UNSAFE_TEXT_PATTERN to "[\u0000-\u001F\u007F-\u009F\u034F\u061C\u180B-\u180F\u200B-\u200F\u2028-\u202E\u2060-\u206F\uFEFF\uFFF9-\uFFFB𝅳-𝅺󠀀-󠁿]"
    constant MAX_INPUT_BYTES to 67108864
    constant MAX_READ_BYTES to 67108864
    constant MAX_EXACT_FALLBACK_BYTES to 8388608
    constant MAX_READ_LINES to 200000
    constant MAX_SNAPSHOT_BYTES to 16777216
    constant MAX_SNAPSHOT_DEPTH to 64
    constant MAX_SNAPSHOT_ROWS to 1000000
    constant MAX_SNAPSHOT_COLUMNS to 10000
    constant MAX_SNAPSHOT_CELL_CHARS to 1000000
    constant MAX_SNAPSHOT_CELLS to 5000000
    constant MAX_JSON_NODES to 2000000
    constant MAX_COPY_NODES to 100000
    constant MAX_PARSE_RECORDS to 1000000
    constant MAX_PARSE_COLUMNS to 10000
    constant MAX_PARSE_ERRORS to 100000
    constant MAX_PARSE_CELLS to 200000
    constant MAX_PARSE_QUOTES to 500000
    constant MAX_RENDER_WIDTH to 4096
    constant MAX_RENDER_BYTES to 16777216
    constant MAX_RENDER_CELL_CHARS to 65536
    constant UNICODE_ZERO_WIDTH_RANGES to [
            [173, 173],
            [768, 879],
            [1155, 1161],
            [1425, 1469],
            [1471, 1471],
            [1473, 1474],
            [1476, 1477],
            [1479, 1479],
            [1536, 1541],
            [1552, 1562],
            [1564, 1564],
            [1611, 1631],
            [1648, 1648],
            [1750, 1757],
            [1759, 1764],
            [1767, 1768],
            [1770, 1773],
            [1807, 1807],
            [1809, 1809],
            [1840, 1866],
            [1958, 1968],
            [2027, 2035],
            [2045, 2045],
            [2070, 2073],
            [2075, 2083],
            [2085, 2087],
            [2089, 2093],
            [2137, 2139],
            [2192, 2193],
            [2199, 2207],
            [2250, 2306],
            [2362, 2362],
            [2364, 2364],
            [2369, 2376],
            [2381, 2381],
            [2385, 2391],
            [2402, 2403],
            [2433, 2433],
            [2492, 2492],
            [2497, 2500],
            [2509, 2509],
            [2530, 2531],
            [2558, 2558],
            [2561, 2562],
            [2620, 2620],
            [2625, 2626],
            [2631, 2632],
            [2635, 2637],
            [2641, 2641],
            [2672, 2673],
            [2677, 2677],
            [2689, 2690],
            [2748, 2748],
            [2753, 2757],
            [2759, 2760],
            [2765, 2765],
            [2786, 2787],
            [2810, 2815],
            [2817, 2817],
            [2876, 2876],
            [2879, 2879],
            [2881, 2884],
            [2893, 2893],
            [2901, 2902],
            [2914, 2915],
            [2946, 2946],
            [3008, 3008],
            [3021, 3021],
            [3072, 3072],
            [3076, 3076],
            [3132, 3132],
            [3134, 3136],
            [3142, 3144],
            [3146, 3149],
            [3157, 3158],
            [3170, 3171],
            [3201, 3201],
            [3260, 3260],
            [3263, 3263],
            [3270, 3270],
            [3276, 3277],
            [3298, 3299],
            [3328, 3329],
            [3387, 3388],
            [3393, 3396],
            [3405, 3405],
            [3426, 3427],
            [3457, 3457],
            [3530, 3530],
            [3538, 3540],
            [3542, 3542],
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
            [3953, 3966],
            [3968, 3972],
            [3974, 3975],
            [3981, 3991],
            [3993, 4028],
            [4038, 4038],
            [4141, 4144],
            [4146, 4151],
            [4153, 4154],
            [4157, 4158],
            [4184, 4185],
            [4190, 4192],
            [4209, 4212],
            [4226, 4226],
            [4229, 4230],
            [4237, 4237],
            [4253, 4253],
            [4447, 4607],
            [4957, 4959],
            [5906, 5908],
            [5938, 5939],
            [5970, 5971],
            [6002, 6003],
            [6068, 6069],
            [6071, 6077],
            [6086, 6086],
            [6089, 6099],
            [6109, 6109],
            [6155, 6159],
            [6277, 6278],
            [6313, 6313],
            [6432, 6434],
            [6439, 6440],
            [6450, 6450],
            [6457, 6459],
            [6679, 6680],
            [6683, 6683],
            [6742, 6742],
            [6744, 6750],
            [6752, 6752],
            [6754, 6754],
            [6757, 6764],
            [6771, 6780],
            [6783, 6783],
            [6832, 6862],
            [6912, 6915],
            [6964, 6964],
            [6966, 6970],
            [6972, 6972],
            [6978, 6978],
            [7019, 7027],
            [7040, 7041],
            [7074, 7077],
            [7080, 7081],
            [7083, 7085],
            [7142, 7142],
            [7144, 7145],
            [7149, 7149],
            [7151, 7153],
            [7212, 7219],
            [7222, 7223],
            [7376, 7378],
            [7380, 7392],
            [7394, 7400],
            [7405, 7405],
            [7412, 7412],
            [7416, 7417],
            [7616, 7679],
            [8203, 8207],
            [8232, 8239],
            [8288, 8292],
            [8294, 8303],
            [8400, 8432],
            [11503, 11505],
            [11647, 11647],
            [11744, 11775],
            [12330, 12333],
            [12441, 12442],
            [12644, 12644],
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
            [43443, 43443],
            [43446, 43449],
            [43452, 43453],
            [43493, 43493],
            [43561, 43566],
            [43569, 43570],
            [43573, 43574],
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
            [55216, 55295],
            [64286, 64286],
            [65024, 65039],
            [65056, 65071],
            [65279, 65279],
            [65440, 65440],
            [65520, 65528],
            [65529, 65531],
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
            [68969, 68973],
            [69291, 69292],
            [69372, 69375],
            [69446, 69456],
            [69506, 69509],
            [69633, 69633],
            [69688, 69702],
            [69744, 69744],
            [69747, 69748],
            [69759, 69761],
            [69811, 69814],
            [69817, 69818],
            [69821, 69821],
            [69826, 69826],
            [69837, 69837],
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
            [70209, 70209],
            [70367, 70367],
            [70371, 70378],
            [70400, 70401],
            [70459, 70460],
            [70464, 70464],
            [70502, 70508],
            [70512, 70516],
            [70587, 70592],
            [70606, 70606],
            [70608, 70608],
            [70610, 70610],
            [70625, 70626],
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
            [71453, 71453],
            [71455, 71455],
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
            [78896, 78912],
            [78919, 78933],
            [90398, 90409],
            [90413, 90415],
            [92912, 92916],
            [92976, 92982],
            [94031, 94031],
            [94095, 94098],
            [94180, 94180],
            [113821, 113822],
            [113824, 113827],
            [118528, 118573],
            [118576, 118598],
            [119143, 119145],
            [119155, 119170],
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
            [123023, 123023],
            [123184, 123190],
            [123566, 123566],
            [123628, 123631],
            [124140, 124143],
            [124398, 124399],
            [125136, 125142],
            [125252, 125258],
            [127995, 127999],
            [917504, 917535],
            [917536, 917631],
            [917760, 917999]
        ]
    constant UNICODE_FORMULA_IGNORABLE_EXTRA_RANGES to [
            [160, 160],
            [5760, 5760],
            [8192, 8202],
            [8287, 8287],
            [12288, 12288],
            [56192, 56255],
            [65532, 65533]
        ]
    constant UNICODE_WIDE_RANGES to [
            [4352, 4447],
            [8986, 8987],
            [9001, 9002],
            [9193, 9196],
            [9200, 9200],
            [9203, 9203],
            [9725, 9726],
            [9728, 10175],
            [11035, 11036],
            [11088, 11088],
            [11093, 11093],
            [11904, 11929],
            [11931, 12019],
            [12032, 12245],
            [12272, 12329],
            [12334, 12350],
            [12353, 12438],
            [12443, 12543],
            [12549, 12591],
            [12593, 12686],
            [12688, 12773],
            [12783, 12830],
            [12832, 12871],
            [12880, 42124],
            [42128, 42182],
            [43360, 43388],
            [44032, 55203],
            [63744, 64255],
            [65040, 65049],
            [65072, 65106],
            [65108, 65126],
            [65128, 65131],
            [65281, 65376],
            [65504, 65510],
            [94176, 94179],
            [94192, 94193],
            [94208, 100343],
            [100352, 101589],
            [101631, 101640],
            [110576, 110579],
            [110581, 110587],
            [110589, 110590],
            [110592, 110882],
            [110898, 110898],
            [110928, 110930],
            [110933, 110933],
            [110948, 110951],
            [110960, 111355],
            [119552, 119638],
            [119648, 119670],
            [126976, 129791],
            [131072, 196605],
            [196608, 262141]
        ]

    constant MAX_PROCENV_BYTES to 1048576
    constant MAX_PROCENV_ENTRIES to 4096
    constant MAX_PROCENV_NAME_CHARS to 256
    constant MAX_SECURE_EQUAL_CHARS to 4096
    constant MAX_HMAC_MESSAGE_BYTES to 16777472
    constant MAX_HEADER_SUFFIX_SCAN to 100000
    constant MAX_LOCK_BYTES to 65536
    constant MAX_REPEAT_COUNT to 1000000
    constant MAX_JSON_RECORD_KEYS to 4096
    constant MAX_FILTERS to 1000
    constant MIN_SNAPSHOT_KEY_BYTES to 16
    constant MAX_SNAPSHOT_OPTION_COUNT to 1000000
    constant MAX_FILTER_WORK to 100000
    constant MAX_FILTER_BYTE_WORK to 8000000
    constant MAX_FILTER_CELL_CHARS to 65536
    constant MAX_NUMERIC_TEXT_CHARS to 8192
    constant MAX_NUMERIC_DIGITS to 4096
    constant MAX_DECIMAL_WORK to 1000000
    constant MAX_DECIMAL_TOTAL_WORK to 2000000
    constant MAX_DECIMAL_ALIGN_SPAN to 1024
    constant MAX_STATS_COLUMNS to 128
    constant MAX_STATS_ROWS to 100000
    constant MAX_STATS_WORK to 1000000
    constant MAX_STATS_DECIMAL_WORK to 2000000
    constant MAX_STATS_CELL_CHARS to 65536
    constant MAX_SORT_ROWS to 100000
    constant MAX_SORT_WORK to 4000000
    constant MAX_SORT_BYTE_WORK to 8000000
    constant MAX_SORT_CELL_CHARS to 65536
    constant MAX_SELECT_COLUMNS to 256
    constant MAX_SELECT_NAMES to 4096
    constant MAX_SELECT_CELLS to 1000000
    constant MAX_SELECT_BYTES to 8000000
    constant MAX_SELECT_CELL_CHARS to 65536
    constant MAX_SANITIZE_BYTES to 16777216
    constant MAX_RENDER_CELLS to 1000000
    constant FORMULA_PREFIX_PATTERN to "^[\u0000-\u0020\u007F-\u009F\u00A0\u00AD\u034F\u061C\u115F\u1160\u1680\u17B4\u17B5\u180B-\u180F𛲠-𛲣\u2000-\u200F\u2028-\u202F\u205F-\u206F\u3000\u3164\uFE00-\uFE0F\uFEFF\uFFA0\uFFF0-\uFFF8\uFFF9-\uFFFB𝅳-𝅺󠀀-󠁿]*[=+@-]"
    constant IGNORABLE_PREFIX_PATTERN to "^[\u0000-\u0020\u007F-\u009F\u00A0\u00AD\u034F\u061C\u115F\u1160\u1680\u17B4\u17B5\u180B-\u180F𛲠-𛲣\u2000-\u200F\u2028-\u202F\u205F-\u206F\u3000\u3164\uFE00-\uFE0F\uFEFF\uFFA0\uFFF0-\uFFF8\uFFF9-\uFFFB𝅳-𝅺󠀀-󠁿]*"

    to lstat_optional(h_path)
        set h_result to nothing
        try
            set h_result to path.lstat(h_path)
        catch h_error
            set h_result to nothing
        end
        give back h_result
    end

    to close_handle_quiet(h_handle)
        if h_handle is nothing then
            give back nothing
        end
        try
            files.close(h_handle)
        catch h_close_error
        end
        give back nothing
    end

    to find_bound_descriptor(h_real)
        if not is_text(h_real) or h_real is "" then
            give back ""
        end
        set h_entries to []
        try
            set h_entries to path.list("/proc/self/fd")
        catch h_fd_list_error
            give back ""
        end
        set h_best to -1
        set h_fd_path to ""
        for each h_entry in h_entries
            set h_num to CsvInspector.valid_pid_number(h_entry)
            if h_num > 0 then
                set h_candidate to "/proc/self/fd/" + to_text(h_entry)
                set h_match to no
                try
                    set h_link to to_text(path.readlink(h_candidate))
                    if h_link is h_real then
                        if path.same_file(h_candidate, h_real) is yes then
                            set h_match to yes
                        end
                    end
                catch h_link_error
                    set h_match to no
                end
                if h_match is yes and h_num > h_best then
                    set h_best to h_num
                    set h_fd_path to h_candidate
                end
            end
        end
        give back h_fd_path
    end

    to find_new_bound_descriptor(h_real, h_before)
        if not is_text(h_real) or h_real is "" then
            give back ""
        end
        set h_entries to []
        try
            set h_entries to path.list("/proc/self/fd")
        catch h_fd_list_error
            give back ""
        end
        set h_best to -1
        set h_fd_path to ""
        for each h_entry in h_entries
            set h_seen to no
            if is_list(h_before) then
                for each h_old in h_before
                    if h_old is h_entry then
                        set h_seen to yes
                        break
                    end
                end
            end
            if h_seen is no then
                set h_num to CsvInspector.valid_pid_number(h_entry)
                if h_num > 0 then
                    set h_candidate to "/proc/self/fd/" + to_text(h_entry)
                    set h_match to no
                    try
                        set h_link to to_text(path.readlink(h_candidate))
                        if h_link is h_real then
                            if path.same_file(h_candidate, h_real) is yes then
                                set h_match to yes
                            end
                        end
                    catch h_link_error
                        set h_match to no
                    end
                    if h_match is yes and h_num > h_best then
                        set h_best to h_num
                        set h_fd_path to h_candidate
                    end
                end
            end
        end
        give back h_fd_path
    end

    to matching_bound_descriptor_entries(h_real)
        if not is_text(h_real) or h_real is "" then
            give back []
        end
        set h_entries to []
        try
            set h_entries to path.list("/proc/self/fd")
        catch h_fd_list_error
            give back []
        end
        set h_matches to []
        for each h_entry in h_entries
            set h_num to CsvInspector.valid_pid_number(h_entry)
            if h_num > 0 then
                set h_candidate to "/proc/self/fd/" + to_text(h_entry)
                set h_match to no
                try
                    set h_link to to_text(path.readlink(h_candidate))
                    if h_link is h_real then
                        if path.same_file(h_candidate, h_real) is yes then
                            set h_match to yes
                        end
                    end
                catch h_link_error
                    set h_match to no
                end
                if h_match is yes then
                    append("h_matches", to_text(h_entry))
                end
            end
        end
        give back h_matches
    end

    to find_new_matching_descriptor(h_real, h_before_matches)
        set h_after_matches to CsvInspector.matching_bound_descriptor_entries(h_real)
        if not is_list(h_after_matches) or length(h_after_matches) is 0 then
            give back ""
        end
        set h_best to -1
        set h_best_entry to ""
        for each h_entry in h_after_matches
            set h_seen to no
            if is_list(h_before_matches) then
                for each h_old in h_before_matches
                    if h_old is h_entry then
                        set h_seen to yes
                        break
                    end
                end
            end
            if h_seen is no then
                set h_num to CsvInspector.valid_pid_number(h_entry)
                if h_num > h_best then
                    set h_best to h_num
                    set h_best_entry to h_entry
                end
            end
        end
        if h_best_entry is "" then
            give back ""
        end
        give back "/proc/self/fd/" + to_text(h_best_entry)
    end

    to text_byte_length_safe(tbl_text)
        if not is_text(tbl_text) then
            give back -1
        end
        set tbl_bytes to nothing
        try
            set tbl_bytes to bytes.from_text(tbl_text)
        catch tbl_error
            give back -1
        end
        if tbl_bytes is nothing then
            give back -1
        end
        give back length(tbl_bytes)
    end

    to descriptor_identity(fd_path)
        if not is_text(fd_path) or fd_path is "" then
            give back {ok: no, ino: "", mnt_id: "", flags: "", message: "invalid descriptor path"}
        end
        set di_prefix to "/proc/self/fd/"
        if not starts_with(fd_path, di_prefix) then
            give back {ok: no, ino: "", mnt_id: "", flags: "", message: "invalid descriptor path"}
        end
        set di_fd to text.slice(fd_path, length(di_prefix), length(fd_path) - length(di_prefix))
        if not is_text(di_fd) or di_fd is "" or CsvInspector.decimal_digits_valid(di_fd) is no then
            give back {ok: no, ino: "", mnt_id: "", flags: "", message: "invalid descriptor path"}
        end
        // Descriptor 0/1/2 are valid descriptors; only reject an
        // overlong/noncanonical numeric field.
        if length(di_fd) > 9 or CsvInspector.int_text_normalize(di_fd) is "" then
            give back {ok: no, ino: "", mnt_id: "", flags: "", message: "invalid descriptor path"}
        end
        set di_info_path to "/proc/self/fdinfo/" + di_fd
        set di_info_stat to CsvInspector.lstat_optional(di_info_path)
        if di_info_stat is nothing or di_info_stat.is_symlink is yes or di_info_stat.kind is not "file" then
            give back {ok: no, ino: "", mnt_id: "", flags: "", message: "descriptor identity unavailable"}
        end
        set di_handle to nothing
        set di_ino to ""
        set di_mnt to ""
        set di_flags to ""
        set di_ok to no
        try
            set di_handle to files.open_lines(di_info_path)
            if di_handle is not nothing then
                set di_count to 0
                set di_keep to yes
                while di_keep is yes and di_count < 128
                    set di_line to files.next_line(di_handle)
                    if di_line is nothing then
                        set di_keep to no
                    else if not is_text(di_line) or length(di_line) > 4096 then
                        set di_keep to no
                    else
                        set di_t to trim(di_line)
                        set di_colon to text.index_of(di_t, ":")
                        if di_colon is not nothing then
                            set di_key to trim(text.slice(di_t, 0, di_colon))
                            set di_val to trim(text.slice(di_t, di_colon + 1, length(di_t) - di_colon - 1))
                            if di_key is "ino" then
                                set di_ino to di_val
                            else if di_key is "mnt_id" then
                                set di_mnt to di_val
                            else if di_key is "flags" then
                                set di_flags to di_val
                            end
                        end
                        set di_count to di_count + 1
                    end
                end
            end
        catch di_error
            set di_ino to ""
            set di_mnt to ""
        end
        CsvInspector.close_handle_quiet(di_handle)
        if di_ino is "" or di_mnt is "" or CsvInspector.int_text_normalize(di_ino) is "" or CsvInspector.int_text_normalize(di_mnt) is "" then
            give back {ok: no, ino: "", mnt_id: "", flags: "", message: "descriptor identity unavailable"}
        end
        give back {ok: yes, ino: CsvInspector.int_text_normalize(di_ino), mnt_id: CsvInspector.int_text_normalize(di_mnt), flags: di_flags, message: ""}
    end

    to descriptor_identity_equal(di_left, di_right)
        if not is_record(di_left) or not is_record(di_right) then
            give back no
        end
        if di_left.ok is not yes or di_right.ok is not yes then
            give back no
        end
        if not is_text(di_left.ino) or not is_text(di_right.ino) then
            give back no
        end
        if not is_text(di_left.mnt_id) or not is_text(di_right.mnt_id) then
            give back no
        end
        if di_left.ino is "" or di_right.ino is "" or di_left.mnt_id is "" or di_right.mnt_id is "" then
            give back no
        end
        give back di_left.ino is di_right.ino and di_left.mnt_id is di_right.mnt_id
    end

    to text_line_endings_uniform(le_text)
        if not is_text(le_text) then
            give back no
        end
        if length(le_text) is 0 then
            give back yes
        end
        set le_stripped to text.replace(le_text, "\r\n", "")
        set le_has_crlf to length(le_stripped) is not length(le_text)
        set le_has_lone_cr to contains(le_stripped, "\r")
        set le_has_lone_lf to contains(le_stripped, "\n")
        set le_kinds to 0
        if le_has_crlf is yes then
            set le_kinds to le_kinds + 1
        end
        if le_has_lone_cr is yes then
            set le_kinds to le_kinds + 1
        end
        if le_has_lone_lf is yes then
            set le_kinds to le_kinds + 1
        end
        if le_kinds > 1 then
            give back no
        end
        give back yes
    end

    to read_text_candidate_match(rc_lines, rc_expected_size, rc_exact, rc_safe_path)
        // Prove a streamed line list reconstructs exactly the pinned
        // descriptor content under one uniform layout. A same-size in-place
        // mutation that yields a torn or mismatched stream is rejected here.
        if not is_list(rc_lines) or not is_text(rc_exact) then
            give back {ok: no, message: "file changed while reading: " + rc_safe_path}
        end
        if not is_number(rc_expected_size) or CsvInspector.is_finite_number(rc_expected_size) is no or rc_expected_size < 0 or math.floor(rc_expected_size) is not rc_expected_size then
            give back {ok: no, message: "file changed while reading: " + rc_safe_path}
        end
        set rc_content_bytes to 0
        for each rc_line in rc_lines
            if not is_text(rc_line) then
                give back {ok: no, message: "file changed while reading: " + rc_safe_path}
            end
            set rc_line_bytes to CsvInspector.text_byte_length_safe(rc_line)
            if rc_line_bytes < 0 then
                give back {ok: no, message: "file changed while reading: " + rc_safe_path}
            end
            set rc_content_bytes to rc_content_bytes + rc_line_bytes
        end
        set rc_count to length(rc_lines)
        set rc_total_sep to rc_expected_size - rc_content_bytes
        if rc_total_sep < 0 then
            give back {ok: no, message: "file changed while reading: " + rc_safe_path}
        end
        if rc_count is not 0 and rc_total_sep < rc_count - 1 then
            give back {ok: no, message: "file changed while reading: " + rc_safe_path}
        end
        if rc_count > MAX_READ_LINES then
            give back {ok: no, message: "file exceeds line limit: " + rc_safe_path}
        end
        set rc_candidates to []
        if rc_count is 0 then
            if rc_total_sep is not 0 then
                give back {ok: no, message: "file changed while reading: " + rc_safe_path}
            end
            append("rc_candidates", "")
        else if rc_count is 1 and rc_total_sep is 0 then
            set rc_single_bytes to CsvInspector.text_byte_length_safe(rc_lines[0])
            if rc_single_bytes is not rc_expected_size then
                give back {ok: no, message: "file changed while reading: " + rc_safe_path}
            end
            if CsvInspector.text_line_endings_uniform(rc_lines[0]) is no then
                give back {ok: no, message: "file has ambiguous or mixed line endings: " + rc_safe_path}
            end
            append("rc_candidates", rc_lines[0])
        else
            set rc_sep_list to ["\n", "\r\n", "\r"]
            for each rc_sep_text in rc_sep_list
                if rc_count > 1 then
                    set rc_cand_no to join(rc_lines, rc_sep_text)
                    if CsvInspector.text_byte_length_safe(rc_cand_no) is rc_expected_size then
                        append("rc_candidates", rc_cand_no)
                    end
                end
                set rc_cand_tr to join(rc_lines, rc_sep_text) + rc_sep_text
                if CsvInspector.text_byte_length_safe(rc_cand_tr) is rc_expected_size then
                    append("rc_candidates", rc_cand_tr)
                end
            end
            if length(rc_candidates) is 0 then
                give back {ok: no, message: "file has ambiguous or mixed line endings: " + rc_safe_path}
            end
        end
        if CsvInspector.text_byte_length_safe(rc_exact) is not rc_expected_size then
            give back {ok: no, message: "file changed while reading: " + rc_safe_path}
        end
        set rc_exact_match to no
        for each rc_candidate in rc_candidates
            if rc_candidate is rc_exact then
                set rc_exact_match to yes
            end
        end
        if rc_exact_match is no then
            if CsvInspector.text_line_endings_uniform(rc_exact) is no then
                give back {ok: no, message: "file has ambiguous or mixed line endings: " + rc_safe_path}
            end
            give back {ok: no, message: "file changed while reading: " + rc_safe_path}
        end
        if CsvInspector.text_line_endings_uniform(rc_exact) is no then
            give back {ok: no, message: "file has ambiguous or mixed line endings: " + rc_safe_path}
        end
        give back {ok: yes, message: ""}
    end

    to read_text_bounded(h_path, h_max_bytes)
        if not is_text(h_path) then
            give back {ok: no, text: "", message: "no file path given"}
        end
        if trim(h_path) is "" then
            give back {ok: no, text: "", message: "no file path given"}
        end
        if not is_number(h_max_bytes) then
            give back {ok: no, text: "", message: "invalid size limit: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if CsvInspector.is_finite_number(h_max_bytes) is no then
            give back {ok: no, text: "", message: "invalid size limit: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_max_bytes < 0 or math.floor(h_max_bytes) is not h_max_bytes or h_max_bytes > MAX_READ_BYTES then
            give back {ok: no, text: "", message: "invalid size limit: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_stat to CsvInspector.lstat_optional(h_path)
        if h_stat is nothing then
            give back {ok: no, text: "", message: "file not found: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_stat.is_symlink is yes or h_stat.kind is "symlink" then
            give back {ok: no, text: "", message: "refusing to read symbolic link: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_stat.kind is not "file" then
            give back {ok: no, text: "", message: "not a regular file: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_expected_size to h_stat.size
        if h_expected_size is nothing then
            give back {ok: no, text: "", message: "cannot verify file size: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if not is_number(h_expected_size) then
            give back {ok: no, text: "", message: "cannot verify file size: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if CsvInspector.is_finite_number(h_expected_size) is no or h_expected_size < 0 then
            give back {ok: no, text: "", message: "cannot verify file size: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_expected_size > h_max_bytes then
            give back {ok: no, text: "", message: "file exceeds size limit: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_real to ""
        try
            set h_real to to_text(path.realpath(h_path))
        catch h_real_error
            give back {ok: no, text: "", message: "cannot resolve file: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_real is "" then
            give back {ok: no, text: "", message: "cannot resolve file: " + CsvInspector.escape_for_terminal(h_path)}
        end
        // Re-check immediately before opening to narrow the pre-open window.
        set h_pre to CsvInspector.lstat_optional(h_path)
        if h_pre is nothing or h_pre.is_symlink is yes or h_pre.kind is not "file" then
            give back {ok: no, text: "", message: "file changed before opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_pre.size is not h_expected_size then
            give back {ok: no, text: "", message: "file changed before opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_pre_real to ""
        try
            set h_pre_real to to_text(path.realpath(h_path))
        catch h_pre_error
            set h_pre_real to ""
        end
        if h_pre_real is not h_real then
            give back {ok: no, text: "", message: "file changed before opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        // Fail closed before opening when descriptor identity binding is
        // unavailable: core exposes no O_NOFOLLOW/O_NONBLOCK/fstat open, so
        // /proc/self/fd binding is the only post-open identity proof we have.
        set h_fd_listing to []
        try
            set h_fd_listing to path.list("/proc/self/fd")
        catch h_before_error
            set h_fd_listing to []
        end
        if not is_list(h_fd_listing) or length(h_fd_listing) is 0 then
            give back {ok: no, text: "", message: "file identity guarantees unavailable: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_before_matches to CsvInspector.matching_bound_descriptor_entries(h_real)
        set h_handle to nothing
        try
            // Open the resolved real path rather than the caller path so a
            // path-component swap after the prechecks cannot redirect the open
            // to a symlink/FIFO. Identity is still verified below.
            set h_handle to files.open_lines(h_real)
        catch h_open_error
            give back {ok: no, text: "", message: "cannot read file: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_handle is nothing then
            give back {ok: no, text: "", message: "cannot read file: " + CsvInspector.escape_for_terminal(h_path)}
        end
        // Bind the newly opened handle to the new /proc/self/fd entry that
        // was not bound to this target before the open. Never fall back to a
        // pre-existing descriptor for the same inode. Core still lacks
        // O_NOFOLLOW/O_NONBLOCK/fstat open semantics, so an open-time FIFO or
        // replacement race can still block or redirect before this check;
        // that residual is documented as BLOCKED_BY_CORE.
        set h_fd_path to CsvInspector.find_new_matching_descriptor(h_real, h_before_matches)
        if h_fd_path is "" then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file identity changed while opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_mid to CsvInspector.lstat_optional(h_path)
        if h_mid is nothing or h_mid.is_symlink is yes or h_mid.kind is not "file" then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file changed while opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_mid.size is not h_expected_size then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file changed while opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_bound to no
        try
            set h_fd_link to to_text(path.readlink(h_fd_path))
            if h_fd_link is h_real and path.same_file(h_fd_path, h_path) is yes then
                set h_bound to yes
            end
        catch h_bound_error
            set h_bound to no
        end
        if h_bound is no then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file identity changed while opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_pinned_id to CsvInspector.descriptor_identity(h_fd_path)
        if h_pinned_id.ok is not yes then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file identity unavailable: " + CsvInspector.escape_for_terminal(h_path)}
        end
        // Stream through a separate handle opened from the pinned
        // descriptor path. The reader handle auto-closes at EOF; keeping the
        // original handle open preserves /proc/self/fd/N for identity checks.
        // Verify the stream descriptor's inode/mount identity against the
        // pinned descriptor so a path/descriptor swap cannot redirect reads.
        set h_before_stream to CsvInspector.matching_bound_descriptor_entries(h_real)
        set h_stream_handle to nothing
        try
            set h_stream_handle to files.open_lines(h_fd_path)
        catch h_stream_open_error
            set h_stream_handle to nothing
        end
        if h_stream_handle is nothing then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "cannot read file: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_stream_fd_path to CsvInspector.find_new_matching_descriptor(h_real, h_before_stream)
        if h_stream_fd_path is "" then
            CsvInspector.close_handle_quiet(h_stream_handle)
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file identity changed while opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_stream_id to CsvInspector.descriptor_identity(h_stream_fd_path)
        if CsvInspector.descriptor_identity_equal(h_pinned_id, h_stream_id) is no then
            CsvInspector.close_handle_quiet(h_stream_handle)
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file identity changed while opening: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_lines to []
        set h_content_bytes to 0
        set h_stream_failed to ""
        set h_stream_active to yes
        set h_keep to yes
        while h_keep is yes
            set h_line to nothing
            try
                set h_line to files.next_line(h_stream_handle)
            catch h_next_line_error
                set h_stream_failed to "cannot read file: " + CsvInspector.escape_for_terminal(h_path)
                set h_keep to no
            end
            if h_stream_failed is "" then
                if h_line is nothing then
                    // files.next_line auto-closes the reader at EOF.
                    set h_stream_active to no
                    set h_keep to no
                else if not is_text(h_line) then
                    set h_stream_failed to "cannot read file: " + CsvInspector.escape_for_terminal(h_path)
                    set h_keep to no
                else
                    // Core still materializes a physical line before this
                    // check (BLOCKED_BY_CORE CSV-011); reject obvious
                    // over-limit lines before UTF-8 validation/conversion.
                    if length(h_line) > h_max_bytes then
                        set h_stream_failed to "file exceeds size limit: " + CsvInspector.escape_for_terminal(h_path)
                        set h_keep to no
                    else
                        set h_line_bytes to nothing
                        set h_line_roundtrip to no
                        try
                            if CsvInspector.text_strict_utf8_valid(h_line) is yes then
                                set h_line_bytes to length(bytes.from_text(h_line))
                                if bytes.text(bytes.from_text(h_line)) is h_line then
                                    set h_line_roundtrip to yes
                                end
                            end
                        catch h_line_bytes_error
                            set h_line_bytes to nothing
                        end
                        if h_line_bytes is nothing or h_line_roundtrip is no then
                            set h_stream_failed to "cannot read file: " + CsvInspector.escape_for_terminal(h_path)
                            set h_keep to no
                        else
                            set h_next_content to h_content_bytes + h_line_bytes
                            set h_next_count to length(h_lines) + 1
                            // Minimum separator footprint: one LF between lines.
                            set h_next_lower to h_next_content + h_next_count - 1
                            if h_next_count > MAX_READ_LINES then
                                set h_stream_failed to "file exceeds line limit: " + CsvInspector.escape_for_terminal(h_path)
                                set h_keep to no
                            else if h_line_bytes > h_max_bytes or h_next_content > h_max_bytes or h_next_lower > h_max_bytes then
                                set h_stream_failed to "file exceeds size limit: " + CsvInspector.escape_for_terminal(h_path)
                                set h_keep to no
                            else if h_next_lower > h_expected_size then
                                set h_stream_failed to "file changed while reading: " + CsvInspector.escape_for_terminal(h_path)
                                set h_keep to no
                            else
                                set h_content_bytes to h_next_content
                                append("h_lines", h_line)
                            end
                        end
                    end
                end
            end
        end
        if h_stream_active is yes then
            CsvInspector.close_handle_quiet(h_stream_handle)
        end
        if h_stream_failed is not "" then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: h_stream_failed}
        end
        set h_mid_stream to CsvInspector.lstat_optional(h_path)
        if h_mid_stream is nothing or h_mid_stream.is_symlink is yes or h_mid_stream.kind is not "file" then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file changed while reading: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_mid_stream.size is not h_expected_size then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file changed while reading: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_bound_still to no
        try
            set h_fd_link_still to to_text(path.readlink(h_fd_path))
            if h_fd_link_still is h_real and path.same_file(h_fd_path, h_path) is yes then
                set h_bound_still to yes
            end
        catch h_bound_still_error
            set h_bound_still to no
        end
        if h_bound_still is no then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file changed while reading: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_after_id to CsvInspector.descriptor_identity(h_fd_path)
        if CsvInspector.descriptor_identity_equal(h_pinned_id, h_after_id) is no then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file changed while reading: " + CsvInspector.escape_for_terminal(h_path)}
        end
        // Read the pinned descriptor's exact raw content, then prove the
        // streamed lines reconstruct it under one uniform layout, so a
        // same-size in-place mutation producing a torn stream is rejected at
        // every file size (LF, CRLF or CR).
        set h_safe_path to CsvInspector.escape_for_terminal(h_path)
        set h_exact to nothing
        try
            set h_exact to files.read(h_fd_path)
        catch h_exact_error
            set h_exact to nothing
        end
        if not is_text(h_exact) then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "cannot read file: " + h_safe_path}
        end
        set h_exact_bytes to CsvInspector.text_byte_length_safe(h_exact)
        if h_exact_bytes < 0 then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "cannot read file: " + h_safe_path}
        end
        if h_exact_bytes > h_max_bytes then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file exceeds size limit: " + h_safe_path}
        end
        if h_exact_bytes is not h_expected_size then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: "file changed while reading: " + h_safe_path}
        end
        set h_candidate_check to CsvInspector.read_text_candidate_match(h_lines, h_expected_size, h_exact, h_safe_path)
        if h_candidate_check.ok is no then
            CsvInspector.close_handle_quiet(h_handle)
            give back {ok: no, text: "", message: h_candidate_check.message}
        end
        set h_text to h_exact
        set h_post_bound to no
        try
            set h_fd_link_after to to_text(path.readlink(h_fd_path))
            if h_fd_link_after is h_real and path.same_file(h_fd_path, h_path) is yes then
                set h_post_bound to yes
            end
        catch h_post_error
            set h_post_bound to no
        end
        CsvInspector.close_handle_quiet(h_handle)
        if h_post_bound is no then
            give back {ok: no, text: "", message: "file changed while reading: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if CsvInspector.text_strict_utf8_valid(h_text) is no then
            give back {ok: no, text: "", message: "cannot read file: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_bytes_read to nothing
        try
            set h_bytes_read to length(bytes.from_text(h_text))
        catch h_bytes_error
            give back {ok: no, text: "", message: "cannot read file: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_bytes_read > h_max_bytes then
            give back {ok: no, text: "", message: "file exceeds size limit: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_bytes_read is not h_expected_size then
            give back {ok: no, text: "", message: "file changed while reading: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_after to CsvInspector.lstat_optional(h_path)
        if h_after is nothing or h_after.is_symlink is yes or h_after.kind is not "file" then
            give back {ok: no, text: "", message: "file changed while reading: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_after.size is not h_expected_size then
            give back {ok: no, text: "", message: "file changed while reading: " + CsvInspector.escape_for_terminal(h_path)}
        end
        if h_after.size > h_max_bytes then
            give back {ok: no, text: "", message: "file exceeds size limit: " + CsvInspector.escape_for_terminal(h_path)}
        end
        set h_after_real to ""
        try
            set h_after_real to to_text(path.realpath(h_path))
        catch h_after_error
            set h_after_real to ""
        end
        if h_after_real is not h_real then
            give back {ok: no, text: "", message: "file changed while reading: " + CsvInspector.escape_for_terminal(h_path)}
        end
        give back {ok: yes, text: h_text, message: ""}
    end

    to snapshot_security_policy_with_key(pswk_key)
        if is_text(pswk_key) and pswk_key is not "" then
            set pswk_checked to CsvInspector.snapshot_key_validate_value(pswk_key)
            if pswk_checked.ok is no then
                give back {
                    authenticated: no,
                    integrity_only: no,
                    untrusted: yes,
                    trust: "invalid",
                    algorithm: "none",
                    usable: no,
                    message: "invalid snapshot key: " + pswk_checked.message
                }
            end
            give back {
                authenticated: yes,
                integrity_only: no,
                untrusted: no,
                trust: "keyed-hmac",
                algorithm: "hmac-sha256",
                usable: yes,
                message: "snapshots are authenticated with HMAC-SHA256 using key material outside the snapshot"
            }
        end
        give back {
            authenticated: no,
            integrity_only: yes,
            untrusted: yes,
            trust: "untrusted",
            algorithm: "unkeyed-sha256",
            usable: no,
            message: "unkeyed snapshots are untrusted input: the checksum detects corruption, not deliberate forgery, and is rejected unless an explicit unkeyed opt-in is supplied; set CSV_INSPECTOR_SNAPSHOT_KEY for keyed HMAC authentication"
        }
    end

    to snapshot_security_policy()
        set ssp_status to CsvInspector.snapshot_key_status()
        if ssp_status.ok is no then
            give back {
                authenticated: no,
                integrity_only: no,
                untrusted: yes,
                trust: "invalid",
                algorithm: "none",
                usable: no,
                message: ssp_status.message
            }
        end
        give back CsvInspector.snapshot_security_policy_with_key(ssp_status.key)
    end

    to snapshot_meta_allows_unkeyed(meta_value)
        // This is only consulted for caller-supplied save metadata after the
        // caller explicitly passes allow_unkeyed: yes (the CLI sets it only
        // for --allow-unkeyed-snapshot). It is never populated from snapshot
        // payload metadata, and serialized snapshots carrying authorization
        // fields are rejected by optional_snapshot_fields_valid().
        if not is_record(meta_value) then
            give back no
        end
        if meta_value.allow_unkeyed is yes then
            give back yes
        end
        give back no
    end

    to text_has_nul(th_value)
        if not is_text(th_value) then
            give back yes
        end
        if text.index_of(th_value, "\u0000") is nothing then
            give back no
        end
        give back yes
    end

    to proc_self_environ_real_allowed(pera_path)
        if not is_text(pera_path) or pera_path is "" then
            give back no
        end
        if pera_path is "/proc/self/environ" then
            give back yes
        end
        set pera_pid_text to to_text(CsvInspector.current_pid())
        if pera_path is "/proc/" + pera_pid_text + "/environ" then
            give back yes
        end
        give back no
    end

    to preflight_bounded_lines(pbl_path, pbl_max_bytes)
        // Stream physical lines through a pinned descriptor and reject an
        // over-cap file before any whole-file raw read. The path is resolved
        // and bound to a descriptor identity before streaming so a concurrent
        // symlink/FIFO swap cannot bypass the lstat guard.
        if not is_text(pbl_path) or trim(pbl_path) is "" then
            give back {ok: no, message: "cannot read file"}
        end
        if not is_number(pbl_max_bytes) or CsvInspector.is_finite_number(pbl_max_bytes) is no or pbl_max_bytes < 0 then
            give back {ok: no, message: "invalid size limit"}
        end
        set pbl_stat to CsvInspector.lstat_optional(pbl_path)
        if pbl_stat is nothing then
            give back {ok: no, message: "cannot read file"}
        end
        if pbl_stat.is_symlink is yes or pbl_stat.kind is "symlink" then
            give back {ok: no, message: "refusing to read symbolic link"}
        end
        if pbl_stat.kind is not "file" then
            give back {ok: no, message: "not a regular file"}
        end
        set pbl_reported_size to pbl_stat.size
        if not is_number(pbl_reported_size) or CsvInspector.is_finite_number(pbl_reported_size) is no or pbl_reported_size < 0 then
            give back {ok: no, message: "cannot read file"}
        end
        if pbl_reported_size > pbl_max_bytes then
            give back {ok: no, message: "file exceeds size limit"}
        end
        set pbl_real to ""
        try
            set pbl_real to to_text(path.realpath(pbl_path))
        catch pbl_real_error
            give back {ok: no, message: "cannot read file"}
        end
        if pbl_real is "" then
            give back {ok: no, message: "cannot read file"}
        end
        // Re-check metadata and resolution immediately before opening.
        set pbl_pre to CsvInspector.lstat_optional(pbl_path)
        if pbl_pre is nothing or pbl_pre.is_symlink is yes or pbl_pre.kind is not "file" then
            give back {ok: no, message: "file changed before opening"}
        end
        if pbl_pre.size is not pbl_reported_size then
            give back {ok: no, message: "file changed before opening"}
        end
        set pbl_pre_real to ""
        try
            set pbl_pre_real to to_text(path.realpath(pbl_path))
        catch pbl_pre_real_error
            set pbl_pre_real to ""
        end
        if pbl_pre_real is not pbl_real then
            give back {ok: no, message: "file changed before opening"}
        end
        set pbl_fd_listing to []
        try
            set pbl_fd_listing to path.list("/proc/self/fd")
        catch pbl_fd_list_error
            set pbl_fd_listing to []
        end
        if not is_list(pbl_fd_listing) or length(pbl_fd_listing) is 0 then
            give back {ok: no, message: "file identity guarantees unavailable"}
        end
        set pbl_before_matches to CsvInspector.matching_bound_descriptor_entries(pbl_real)
        set pbl_handle to nothing
        try
            set pbl_handle to files.open_lines(pbl_real)
        catch pbl_open_error
            set pbl_handle to nothing
        end
        if pbl_handle is nothing then
            give back {ok: no, message: "cannot read file"}
        end
        set pbl_fd_path to CsvInspector.find_new_matching_descriptor(pbl_real, pbl_before_matches)
        if pbl_fd_path is "" then
            CsvInspector.close_handle_quiet(pbl_handle)
            give back {ok: no, message: "file identity changed while opening"}
        end
        set pbl_mid to CsvInspector.lstat_optional(pbl_path)
        if pbl_mid is nothing or pbl_mid.is_symlink is yes or pbl_mid.kind is not "file" then
            CsvInspector.close_handle_quiet(pbl_handle)
            give back {ok: no, message: "file changed while opening"}
        end
        if pbl_mid.size is not pbl_reported_size then
            CsvInspector.close_handle_quiet(pbl_handle)
            give back {ok: no, message: "file changed while opening"}
        end
        set pbl_bound to no
        try
            set pbl_fd_link to to_text(path.readlink(pbl_fd_path))
            if pbl_fd_link is pbl_real and path.same_file(pbl_fd_path, pbl_path) is yes then
                set pbl_bound to yes
            end
        catch pbl_bound_error
            set pbl_bound to no
        end
        if pbl_bound is no then
            CsvInspector.close_handle_quiet(pbl_handle)
            give back {ok: no, message: "file identity changed while opening"}
        end
        set pbl_pinned_id to CsvInspector.descriptor_identity(pbl_fd_path)
        if pbl_pinned_id.ok is not yes then
            CsvInspector.close_handle_quiet(pbl_handle)
            give back {ok: no, message: "file identity unavailable"}
        end
        // Stream through a separate handle opened from the pinned descriptor
        // path and verify its inode/mount identity against the pinned handle.
        set pbl_before_stream to CsvInspector.matching_bound_descriptor_entries(pbl_real)
        set pbl_stream_handle to nothing
        try
            set pbl_stream_handle to files.open_lines(pbl_fd_path)
        catch pbl_stream_open_error
            set pbl_stream_handle to nothing
        end
        if pbl_stream_handle is nothing then
            CsvInspector.close_handle_quiet(pbl_handle)
            give back {ok: no, message: "cannot read file"}
        end
        set pbl_stream_fd_path to CsvInspector.find_new_matching_descriptor(pbl_real, pbl_before_stream)
        if pbl_stream_fd_path is "" then
            CsvInspector.close_handle_quiet(pbl_stream_handle)
            CsvInspector.close_handle_quiet(pbl_handle)
            give back {ok: no, message: "file identity changed while opening"}
        end
        set pbl_stream_id to CsvInspector.descriptor_identity(pbl_stream_fd_path)
        if CsvInspector.descriptor_identity_equal(pbl_pinned_id, pbl_stream_id) is no then
            CsvInspector.close_handle_quiet(pbl_stream_handle)
            CsvInspector.close_handle_quiet(pbl_handle)
            give back {ok: no, message: "file identity changed while opening"}
        end
        set pbl_keep to yes
        set pbl_active to yes
        set pbl_content_bytes to 0
        set pbl_line_count to 0
        set pbl_failed to ""
        while pbl_keep is yes
            // Recheck path metadata periodically so a growing newline-free
            // file is rejected before the next unbounded line allocation.
            if pbl_line_count % 256 is 0 then
                set pbl_grown_stat to CsvInspector.lstat_optional(pbl_path)
                if pbl_grown_stat is nothing or pbl_grown_stat.is_symlink is yes or pbl_grown_stat.kind is not "file" then
                    set pbl_failed to "file changed while reading"
                    set pbl_keep to no
                else if is_number(pbl_grown_stat.size) and pbl_grown_stat.size > pbl_max_bytes then
                    set pbl_failed to "file exceeds size limit"
                    set pbl_keep to no
                end
            end
            if pbl_failed is "" then
                set pbl_line to nothing
                try
                    set pbl_line to files.next_line(pbl_stream_handle)
                catch pbl_next_error
                    set pbl_failed to "cannot read file"
                    set pbl_keep to no
                end
            end
            if pbl_failed is "" then
                if pbl_line is nothing then
                    set pbl_active to no
                    set pbl_keep to no
                else if not is_text(pbl_line) then
                    set pbl_failed to "cannot read file"
                    set pbl_keep to no
                else if length(pbl_line) > pbl_max_bytes then
                    set pbl_failed to "file exceeds size limit"
                    set pbl_keep to no
                else
                    set pbl_line_bytes to CsvInspector.text_byte_length_safe(pbl_line)
                    if pbl_line_bytes < 0 then
                        set pbl_failed to "cannot read file"
                        set pbl_keep to no
                    else
                        set pbl_content_bytes to pbl_content_bytes + pbl_line_bytes
                        set pbl_line_count to pbl_line_count + 1
                        if pbl_line_count > MAX_READ_LINES then
                            set pbl_failed to "file exceeds line limit"
                            set pbl_keep to no
                        else if pbl_content_bytes > pbl_max_bytes or pbl_content_bytes + pbl_line_count - 1 > pbl_max_bytes then
                            set pbl_failed to "file exceeds size limit"
                            set pbl_keep to no
                        end
                    end
                end
            end
        end
        if pbl_active is yes then
            CsvInspector.close_handle_quiet(pbl_stream_handle)
        end
        if pbl_failed is not "" then
            CsvInspector.close_handle_quiet(pbl_handle)
            give back {ok: no, message: pbl_failed}
        end
        set pbl_after_stat to CsvInspector.lstat_optional(pbl_path)
        if pbl_after_stat is nothing or pbl_after_stat.is_symlink is yes or pbl_after_stat.kind is not "file" then
            CsvInspector.close_handle_quiet(pbl_handle)
            give back {ok: no, message: "file changed while reading"}
        end
        if pbl_reported_size > 0 and is_number(pbl_after_stat.size) and pbl_after_stat.size is not pbl_reported_size then
            CsvInspector.close_handle_quiet(pbl_handle)
            give back {ok: no, message: "file changed while reading"}
        end
        set pbl_after_real to ""
        try
            set pbl_after_real to to_text(path.realpath(pbl_path))
        catch pbl_after_real_error
            set pbl_after_real to ""
        end
        if pbl_after_real is not pbl_real then
            CsvInspector.close_handle_quiet(pbl_handle)
            give back {ok: no, message: "file changed while reading"}
        end
        set pbl_after_bound to no
        try
            set pbl_fd_link_after to to_text(path.readlink(pbl_fd_path))
            if pbl_fd_link_after is pbl_real and path.same_file(pbl_fd_path, pbl_path) is yes then
                set pbl_after_bound to yes
            end
        catch pbl_after_bound_error
            set pbl_after_bound to no
        end
        if pbl_after_bound is no then
            CsvInspector.close_handle_quiet(pbl_handle)
            give back {ok: no, message: "file changed while reading"}
        end
        set pbl_after_id to CsvInspector.descriptor_identity(pbl_fd_path)
        CsvInspector.close_handle_quiet(pbl_handle)
        if CsvInspector.descriptor_identity_equal(pbl_pinned_id, pbl_after_id) is no then
            give back {ok: no, message: "file changed while reading"}
        end
        give back {ok: yes, message: ""}
    end

    to read_self_environ_entries()
        set rse_path to "/proc/self/environ"
        set rse_meta to CsvInspector.lstat_optional(rse_path)
        if rse_meta is nothing or rse_meta.is_symlink is yes or rse_meta.kind is not "file" then
            give back {ok: no, entries: [], message: "environment is not a regular file"}
        end
        if is_number(rse_meta.size) and rse_meta.size > MAX_PROCENV_BYTES then
            give back {ok: no, entries: [], message: "environment exceeds size limit"}
        end
        set rse_real to ""
        try
            set rse_real to to_text(path.realpath(rse_path))
        catch error
            give back {ok: no, entries: [], message: "cannot resolve environment"}
        end
        if CsvInspector.proc_self_environ_real_allowed(rse_real) is no then
            give back {ok: no, entries: [], message: "environment path is not allowed"}
        end
        set rse_preflight to CsvInspector.preflight_bounded_lines(rse_real, MAX_PROCENV_BYTES)
        if rse_preflight.ok is no then
            if contains(to_text(rse_preflight.message), "exceeds") then
                give back {ok: no, entries: [], message: "environment exceeds size limit"}
            end
            give back {ok: no, entries: [], message: "cannot read environment"}
        end
        // Core exposes no raw chunk reader, so preflight bounds multiline
        // growth above before this single raw read; then fail closed on exact
        // byte/entry caps. Unlike the line reader, this preserves embedded
        // CR/LF/NUL bytes and counts separators exactly. A single physical line
        // (the normal procfs environ layout) is still allocated by core before
        // the post-read cap can reject it (BLOCKED_BY_CORE CSV-011).
        set rse_raw to nothing
        try
            set rse_raw to files.read(rse_real)
        catch rse_read_error
            give back {ok: no, entries: [], message: "cannot read environment"}
        end
        if not is_text(rse_raw) then
            give back {ok: no, entries: [], message: "cannot read environment"}
        end
        if CsvInspector.text_byte_length_safe(rse_raw) < 0 then
            give back {ok: no, entries: [], message: "invalid environment text"}
        end
        if CsvInspector.text_strict_utf8_valid(rse_raw) is no then
            give back {ok: no, entries: [], message: "invalid environment text"}
        end
        set rse_bytes to CsvInspector.text_byte_length_safe(rse_raw)
        if rse_bytes < 0 or rse_bytes > MAX_PROCENV_BYTES then
            give back {ok: no, entries: [], message: "environment exceeds size limit"}
        end
        set rse_separators to text.count(rse_raw, "\u0000")
        if rse_separators + 1 > MAX_PROCENV_ENTRIES then
            give back {ok: no, entries: [], message: "environment exceeds entry limit"}
        end
        set rse_entries to text.split(rse_raw, "\u0000")
        if not is_list(rse_entries) then
            give back {ok: no, entries: [], message: "invalid environment content"}
        end
        if length(rse_entries) > MAX_PROCENV_ENTRIES then
            give back {ok: no, entries: [], message: "environment exceeds entry limit"}
        end
        for each rse_entry in rse_entries
            if not is_text(rse_entry) then
                give back {ok: no, entries: [], message: "invalid environment content"}
            end
        end
        // Recheck the validated path after the read; /proc/<pid>/environ is
        // process-local but this keeps the fail-closed identity contract.
        set rse_after to CsvInspector.lstat_optional(rse_path)
        if rse_after is nothing or rse_after.is_symlink is yes or rse_after.kind is not "file" then
            give back {ok: no, entries: [], message: "environment changed while reading"}
        end
        give back {ok: yes, entries: rse_entries, message: ""}
    end

    to process_env_checked(pe_name)
        if not is_text(pe_name) or pe_name is "" then
            give back {ok: no, present: no, value: "", message: "invalid environment variable name"}
        end
        if length(pe_name) > MAX_PROCENV_NAME_CHARS then
            give back {ok: no, present: no, value: "", message: "environment variable name exceeds limit"}
        end
        if CsvInspector.text_has_nul(pe_name) is yes then
            give back {ok: no, present: no, value: "", message: "environment variable name contains NUL"}
        end
        if text.index_of(pe_name, "=") is not nothing then
            give back {ok: no, present: no, value: "", message: "environment variable name contains equals"}
        end
        set pe_result to CsvInspector.read_self_environ_entries()
        if pe_result.ok is no then
            give back {ok: no, present: no, value: "", message: to_text(pe_result.message)}
        end
        set pe_entries to pe_result.entries
        if not is_list(pe_entries) or length(pe_entries) > MAX_PROCENV_ENTRIES then
            give back {ok: no, present: no, value: "", message: "environment exceeds entry limit"}
        end
        set pe_prefix to pe_name + "="
        for each pe_entry in pe_entries
            if is_text(pe_entry) and starts_with(pe_entry, pe_prefix) then
                set pe_value to text.slice(pe_entry, length(pe_prefix), length(pe_entry) - length(pe_prefix))
                if not is_text(pe_value) or CsvInspector.text_has_nul(pe_value) is yes then
                    give back {ok: no, present: yes, value: "", message: "invalid environment value"}
                end
                set pe_value_bytes to CsvInspector.text_byte_length_safe(pe_value)
                if pe_value_bytes < 0 then
                    give back {ok: no, present: yes, value: "", message: "invalid environment value"}
                end
                if pe_value_bytes > MAX_PROCENV_BYTES then
                    give back {ok: no, present: yes, value: "", message: "environment value exceeds limit"}
                end
                give back {ok: yes, present: yes, value: pe_value, message: ""}
            end
        end
        give back {ok: yes, present: no, value: "", message: ""}
    end

    to process_env(pe_name)
        set pe_checked to CsvInspector.process_env_checked(pe_name)
        if pe_checked.ok is no or pe_checked.present is no then
            give back ""
        end
        give back pe_checked.value
    end

    to snapshot_key_validate_value(skv_value)
        if not is_text(skv_value) then
            give back {ok: no, key: "", message: "snapshot key must be text"}
        end
        if skv_value is "" then
            give back {ok: no, key: "", message: "snapshot key is present but empty"}
        end
        if length(skv_value) > 4096 or CsvInspector.text_has_nul(skv_value) is yes then
            give back {ok: no, key: "", message: "snapshot key material exceeds limits or contains NUL"}
        end
        if trim(skv_value) is "" then
            give back {ok: no, key: "", message: "snapshot key material must not be empty or whitespace-only"}
        end
        if CsvInspector.text_strict_utf8_valid(skv_value) is no then
            give back {ok: no, key: "", message: "snapshot key material is not valid UTF-8"}
        end
        set skv_bytes to nothing
        try
            set skv_bytes to bytes.from_text(skv_value)
        catch skv_bytes_error
            set skv_bytes to nothing
        end
        if skv_bytes is nothing or length(skv_bytes) > 4096 then
            give back {ok: no, key: "", message: "snapshot key material exceeds byte limit"}
        end
        if length(skv_bytes) < MIN_SNAPSHOT_KEY_BYTES then
            give back {ok: no, key: "", message: "snapshot key material is too short (minimum " + to_text(MIN_SNAPSHOT_KEY_BYTES) + " bytes)"}
        end
        for each skv_byte in skv_bytes
            if not is_number(skv_byte) or skv_byte < 32 or skv_byte is 127 then
                give back {ok: no, key: "", message: "snapshot key material contains control bytes"}
            end
        end
        try
            if bytes.text(skv_bytes) is not skv_value then
                give back {ok: no, key: "", message: "snapshot key material is not valid UTF-8"}
            end
        catch skv_roundtrip_error
            give back {ok: no, key: "", message: "snapshot key material is not valid UTF-8"}
        end
        give back {ok: yes, key: skv_value, message: ""}
    end

    to snapshot_key_status_from(sks_present, sks_raw)
        if sks_present is not yes then
            give back {ok: yes, present: no, key: "", message: ""}
        end
        set sks_checked to CsvInspector.snapshot_key_validate_value(sks_raw)
        if sks_checked.ok is no then
            give back {ok: no, present: yes, key: "", message: "invalid snapshot key configuration: " + sks_checked.message}
        end
        if sks_checked.key is "" then
            give back {ok: no, present: yes, key: "", message: "invalid snapshot key configuration: snapshot key is present but empty"}
        end
        give back {ok: yes, present: yes, key: sks_checked.key, message: ""}
    end

    to snapshot_key_status()
        set sks_env to CsvInspector.process_env_checked("CSV_INSPECTOR_SNAPSHOT_KEY")
        if sks_env.ok is no then
            give back {ok: no, present: sks_env.present, key: "", message: "invalid snapshot key configuration: " + to_text(sks_env.message)}
        end
        give back CsvInspector.snapshot_key_status_from(sks_env.present, sks_env.value)
    end

    to snapshot_key()
        set sk_status to CsvInspector.snapshot_key_status()
        if sk_status.ok is no then
            give back ""
        end
        give back sk_status.key
    end

    to snapshot_hmac_xor_byte(shx_left, shx_right)
        // Fixed eight-round arithmetic XOR with no data-dependent branches or
        // loop bounds. The only branches validate argument types/ranges, not
        // secret byte values.
        if not is_number(shx_left) or CsvInspector.is_finite_number(shx_left) is no then
            give back 0
        end
        if not is_number(shx_right) or CsvInspector.is_finite_number(shx_right) is no then
            give back 0
        end
        set shx_a to math.floor(shx_left) % 256
        if shx_a < 0 then
            set shx_a to shx_a + 256
        end
        set shx_b to math.floor(shx_right) % 256
        if shx_b < 0 then
            set shx_b to shx_b + 256
        end
        set shx_result to 0
        set shx_place to 1
        set shx_round to 0
        while shx_round < 8
            set shx_a_bit to shx_a % 2
            set shx_b_bit to shx_b % 2
            set shx_xor_bit to shx_a_bit + shx_b_bit - 2 * shx_a_bit * shx_b_bit
            set shx_result to shx_result + shx_xor_bit * shx_place
            set shx_a to math.floor(shx_a / 2)
            set shx_b to math.floor(shx_b / 2)
            set shx_place to shx_place * 2
            set shx_round to shx_round + 1
        end
        give back shx_result
    end

    to text_utf8_within_limit(tul_text, tul_max_bytes)
        if not is_text(tul_text) then
            give back no
        end
        if not is_number(tul_max_bytes) or CsvInspector.is_finite_number(tul_max_bytes) is no then
            give back no
        end
        if tul_max_bytes < 0 or math.floor(tul_max_bytes) is not tul_max_bytes then
            give back no
        end
        set tul_chars to length(tul_text)
        if tul_chars > tul_max_bytes then
            give back no
        end
        if tul_chars is 0 then
            give back yes
        end
        set tul_ascii to no
        try
            if regex.is_match(tul_text, "\\A[\\u0000-\\u007F]*\\z") is yes then
                set tul_ascii to yes
            end
        catch tul_regex_error
            set tul_ascii to no
        end
        if tul_ascii is yes then
            give back yes
        end
        set tul_total to 0
        set tul_i to 0
        while tul_i < tul_chars
            set tul_char to text.slice(tul_text, tul_i, 1)
            set tul_code to CsvInspector.char_codepoint(tul_char)
            if not is_number(tul_code) or tul_code < 0 then
                give back no
            end
            if tul_code <= 127 then
                set tul_total to tul_total + 1
            else if tul_code <= 2047 then
                set tul_total to tul_total + 2
            else if tul_code <= 65535 then
                set tul_total to tul_total + 3
            else
                set tul_total to tul_total + 4
            end
            if tul_total > tul_max_bytes then
                give back no
            end
            set tul_i to tul_i + 1
        end
        give back tul_total <= tul_max_bytes
    end

    to snapshot_sha256_hex(sh_value)
        set ssh_digest to ""
        try
            set ssh_digest to to_text(hash.sha256(sh_value))
        catch ssh_error
            give back ""
        end
        if CsvInspector.is_sha256_hex(ssh_digest) is no then
            give back ""
        end
        give back lowercase(ssh_digest)
    end

    to snapshot_hmac_sha256(shm_key_text, shm_message)
        if not is_text(shm_key_text) or shm_key_text is "" or not is_text(shm_message) then
            give back ""
        end
        set shm_key_checked to CsvInspector.snapshot_key_validate_value(shm_key_text)
        if shm_key_checked.ok is no then
            give back ""
        end
        if CsvInspector.text_utf8_within_limit(shm_message, MAX_HMAC_MESSAGE_BYTES) is no then
            give back ""
        end
        set shm_key to []
        set shm_message_bytes to []
        set shm_inner_hex to ""
        try
            set shm_key to bytes.from_text(shm_key_checked.key)
            if length(shm_key) > 4096 then
                give back ""
            end
            set shm_message_bytes to bytes.from_text(shm_message)
            if length(shm_message_bytes) > MAX_HMAC_MESSAGE_BYTES then
                give back ""
            end
            if length(shm_key) > 64 then
                set shm_hashed_hex to CsvInspector.snapshot_sha256_hex(shm_key)
                if shm_hashed_hex is "" then
                    give back ""
                end
                set shm_key to hex.decode(shm_hashed_hex)
                if not is_list(shm_key) or length(shm_key) is not 32 then
                    give back ""
                end
            end
        catch shm_error
            give back ""
        end
        while length(shm_key) < 64
            append("shm_key", 0)
        end
        set shm_ipad to []
        set shm_opad to []
        set shm_i to 0
        while shm_i < 64
            append("shm_ipad", CsvInspector.snapshot_hmac_xor_byte(shm_key[shm_i], 54))
            append("shm_opad", CsvInspector.snapshot_hmac_xor_byte(shm_key[shm_i], 92))
            set shm_i to shm_i + 1
        end
        try
            set shm_inner_hex to CsvInspector.snapshot_sha256_hex(chain(shm_ipad, shm_message_bytes))
            if shm_inner_hex is "" then
                give back ""
            end
            set shm_inner to hex.decode(shm_inner_hex)
            if not is_list(shm_inner) or length(shm_inner) is not 32 then
                give back ""
            end
            set shm_tag to CsvInspector.snapshot_sha256_hex(chain(shm_opad, shm_inner))
            if shm_tag is "" then
                give back ""
            end
            give back lowercase(shm_tag)
        catch shm_error2
            give back ""
        end
    end

    to snapshot_checksum_with_key(body_text, scw_key)
        if not is_text(scw_key) or scw_key is "" then
            give back ""
        end
        set scw_checked to CsvInspector.snapshot_key_validate_value(scw_key)
        if scw_checked.ok is no then
            give back ""
        end
        give back CsvInspector.snapshot_checksum_value(body_text, scw_checked.key)
    end

    to snapshot_checksum_unkeyed(body_text)
        give back CsvInspector.snapshot_checksum_value(body_text, "")
    end

    to snapshot_checksum_value(body_text, scw_key)
        if not is_text(body_text) then
            give back ""
        end
        if not is_text(scw_key) then
            give back ""
        end
        try
            if scw_key is not "" then
                set scw_checked to CsvInspector.snapshot_key_validate_value(scw_key)
                if scw_checked.ok is no then
                    give back ""
                end
                if CsvInspector.text_utf8_within_limit(body_text, MAX_SNAPSHOT_BYTES) is no then
                    give back ""
                end
                set sc_tag to CsvInspector.snapshot_hmac_sha256(scw_checked.key, "csv_inspector-snapshot-keyed-v1\n" + body_text)
                if sc_tag is "" then
                    give back ""
                end
                give back lowercase(sc_tag)
            end
            if CsvInspector.text_utf8_within_limit(body_text, MAX_SNAPSHOT_BYTES) is no then
                give back ""
            end
            set sc_hash to CsvInspector.snapshot_sha256_hex(body_text)
            if sc_hash is "" then
                give back ""
            end
            give back sc_hash
        catch sc_error
            give back ""
        end
    end

    to snapshot_checksum(body_text)
        set sc_status to CsvInspector.snapshot_key_status()
        if sc_status.ok is no then
            give back ""
        end
        if sc_status.key is "" then
            give back ""
        end
        give back CsvInspector.snapshot_checksum_value(body_text, sc_status.key)
    end

    to snapshot_table_hash_with_key(table_text, sth_key)
        if not is_text(sth_key) or sth_key is "" then
            give back ""
        end
        set sth_checked to CsvInspector.snapshot_key_validate_value(sth_key)
        if sth_checked.ok is no then
            give back ""
        end
        give back CsvInspector.snapshot_table_hash_value(table_text, sth_checked.key)
    end

    to snapshot_table_hash_unkeyed(table_text)
        give back CsvInspector.snapshot_table_hash_value(table_text, "")
    end

    to snapshot_table_hash_value(table_text, sth_key)
        if not is_text(table_text) or not is_text(sth_key) then
            give back ""
        end
        try
            if sth_key is not "" then
                set sth_checked to CsvInspector.snapshot_key_validate_value(sth_key)
                if sth_checked.ok is no then
                    give back ""
                end
                if CsvInspector.text_utf8_within_limit(table_text, MAX_SNAPSHOT_BYTES) is no then
                    give back ""
                end
                set sth_tag to CsvInspector.snapshot_hmac_sha256(sth_checked.key, "csv_inspector-table-keyed-v1\n" + table_text)
                if sth_tag is "" then
                    give back ""
                end
                give back lowercase(sth_tag)
            end
            if CsvInspector.text_utf8_within_limit(table_text, MAX_SNAPSHOT_BYTES) is no then
                give back ""
            end
            set sth_hash to CsvInspector.snapshot_sha256_hex(table_text)
            if sth_hash is "" then
                give back ""
            end
            give back sth_hash
        catch sth_error
            give back ""
        end
    end

    to snapshot_table_hash(table_text)
        set sth_status to CsvInspector.snapshot_key_status()
        if sth_status.ok is no then
            give back ""
        end
        if sth_status.key is "" then
            give back ""
        end
        give back CsvInspector.snapshot_table_hash_value(table_text, sth_status.key)
    end

    to checksum_digest_equal(cd_left, cd_right)
        if CsvInspector.is_sha256_hex(cd_left) is no or CsvInspector.is_sha256_hex(cd_right) is no then
            give back no
        end
        set cd_l to lowercase(cd_left)
        set cd_r to lowercase(cd_right)
        set cd_lb to bytes.from_text(cd_l)
        set cd_rb to bytes.from_text(cd_r)
        if length(cd_lb) is not 64 or length(cd_rb) is not 64 then
            give back no
        end
        set cd_diff to 0
        set cd_i to 0
        while cd_i < 64
            set cd_diff to cd_diff + math.abs(cd_lb[cd_i] - cd_rb[cd_i])
            set cd_i to cd_i + 1
        end
        give back cd_diff is 0
    end

    to secure_text_equal(h_left, h_right)
        if not is_text(h_left) or not is_text(h_right) then
            give back no
        end
        // Bounded compatibility equality: reject oversized inputs before any
        // allocation, hash both bounded texts, then compare fixed-size digests.
        // Snapshot authentication uses keyed HMAC and checksum_digest_equal;
        // this helper is never an authentication primitive.
        if length(h_left) > MAX_SECURE_EQUAL_CHARS or length(h_right) > MAX_SECURE_EQUAL_CHARS then
            give back no
        end
        if CsvInspector.text_utf8_within_limit(h_left, MAX_SECURE_EQUAL_CHARS * 4) is no then
            give back no
        end
        if CsvInspector.text_utf8_within_limit(h_right, MAX_SECURE_EQUAL_CHARS * 4) is no then
            give back no
        end
        set h_ld to CsvInspector.snapshot_sha256_hex(h_left)
        set h_rd to CsvInspector.snapshot_sha256_hex(h_right)
        if h_ld is "" or h_rd is "" then
            give back no
        end
        give back CsvInspector.checksum_digest_equal(h_ld, h_rd)
    end

    to snapshot_text_equal_bounded(h_left, h_right)
        if not is_text(h_left) or not is_text(h_right) then
            give back no
        end
        if CsvInspector.text_utf8_within_limit(h_left, MAX_SNAPSHOT_BYTES) is no then
            give back no
        end
        if CsvInspector.text_utf8_within_limit(h_right, MAX_SNAPSHOT_BYTES) is no then
            give back no
        end
        set h_left_digest to CsvInspector.snapshot_sha256_hex(h_left)
        set h_right_digest to CsvInspector.snapshot_sha256_hex(h_right)
        if h_left_digest is "" or h_right_digest is "" then
            give back no
        end
        give back CsvInspector.checksum_digest_equal(h_left_digest, h_right_digest)
    end

    to is_finite_number(h_value)
        if not is_number(h_value) then
            give back no
        end
        if h_value is not h_value then
            give back no
        end
        if math.abs(h_value) > 1.7976931348623157e308 then
            give back no
        end
        give back yes
    end

    to snapshot_json_text_bytes(h_text)
        if not is_text(h_text) then
            set h_text to to_text(h_text)
        end
        if length(h_text) > MAX_SNAPSHOT_BYTES then
            give back MAX_SNAPSHOT_BYTES + 1
        end
        set h_raw to []
        try
            set h_raw to bytes.from_text(h_text)
        catch h_bytes_error
            give back MAX_SNAPSHOT_BYTES + 1
        end
        set h_raw_bytes to length(h_raw)
        if h_raw_bytes > MAX_SNAPSHOT_BYTES then
            give back MAX_SNAPSHOT_BYTES + 1
        end
        // Exact JSON string escape accounting over UTF-8 bytes with bounded
        // constant-pass regex/count aggregates (no 32x per-control scans and
        // no per-character Redblue loop on large cells).
        set h_total to h_raw_bytes + 2
        if h_total > MAX_SNAPSHOT_BYTES then
            give back MAX_SNAPSHOT_BYTES + 1
        end
        set h_needs_escape to yes
        try
            if regex.is_match(h_text, "[\\x00-\\x1F\"\\\\]") is no then
                set h_needs_escape to no
            end
        catch h_escape_probe_error
            set h_needs_escape to yes
        end
        if h_needs_escape is no then
            give back h_total
        end
        set h_total to h_total + text.count(h_text, "\"") + text.count(h_text, "\\")
        if h_total > MAX_SNAPSHOT_BYTES then
            give back MAX_SNAPSHOT_BYTES + 1
        end
        set h_control_text to ""
        set h_short_text to ""
        try
            set h_control_text to regex.replace(h_text, "[^\\x00-\\x1F]", "")
            set h_short_text to regex.replace(h_text, "[^\\x08\\x09\\x0A\\x0C\\x0D]", "")
        catch h_escape_regex_error
            give back MAX_SNAPSHOT_BYTES + 1
        end
        set h_controls to length(h_control_text)
        if h_controls > 0 then
            set h_short to length(h_short_text)
            set h_total to h_total + h_short + (h_controls - h_short) * 5
            if h_total > MAX_SNAPSHOT_BYTES then
                give back MAX_SNAPSHOT_BYTES + 1
            end
        end
        give back h_total
    end

    to json_budget(h_value, h_depth)
        if not is_number(h_depth) or CsvInspector.is_finite_number(h_depth) is no then
            give back -1
        end
        if h_depth < 0 or math.floor(h_depth) is not h_depth then
            give back -1
        end
        set jb_root_depth to math.floor(h_depth)
        if jb_root_depth > MAX_SNAPSHOT_DEPTH then
            give back -1
        end
        set jb_nodes to 1
        if jb_nodes > MAX_JSON_NODES then
            give back -1
        end
        set jb_active to no
        set jb_kind to ""
        set jb_value to nothing
        set jb_keys to []
        set jb_index to 0
        set jb_count to 0
        set jb_child_depth to jb_root_depth + 1
        if is_list(h_value) then
            set jb_active to yes
            set jb_kind to "list"
            set jb_value to h_value
            set jb_count to length(h_value)
        else if is_record(h_value) then
            set jb_active to yes
            set jb_kind to "record"
            set jb_value to h_value
            set jb_keys to keys(h_value)
            set jb_count to length(jb_keys)
        end
        // Depth-first cursor traversal: the active container cursor lives in
        // locals and only parent containers go on the stack (bounded by
        // MAX_SNAPSHOT_DEPTH), so flat 2M-node arrays do zero list copying per
        // scalar child and never materialize a pending task stack.
        set jb_stack to []
        while jb_active is yes
            set jb_chunk_steps to 0
            while jb_active is yes and jb_chunk_steps < LOOP_CHUNK
                set jb_chunk_steps to jb_chunk_steps + 1
                if jb_index >= jb_count then
                    if length(jb_stack) is 0 then
                        set jb_active to no
                    else
                        set jb_top to length(jb_stack) - 1
                        set jb_frame to jb_stack[jb_top]
                        set jb_stack to take(jb_stack, jb_top)
                        set jb_kind to jb_frame.kind
                        set jb_value to jb_frame.value
                        set jb_keys to jb_frame.keys
                        set jb_index to jb_frame.index
                        set jb_count to jb_frame.count
                        set jb_child_depth to jb_frame.child_depth
                    end
                else
                    set jb_child to nothing
                    if jb_kind is "list" then
                        set jb_child to jb_value[jb_index]
                    else
                        set jb_child to collections.field(jb_value, jb_keys[jb_index])
                    end
                    set jb_index to jb_index + 1
                    if jb_child_depth > MAX_SNAPSHOT_DEPTH then
                        give back -1
                    end
                    set jb_nodes to jb_nodes + 1
                    if jb_nodes > MAX_JSON_NODES then
                        give back -1
                    end
                    if is_list(jb_child) then
                        append("jb_stack", {kind: jb_kind, value: jb_value, keys: jb_keys, index: jb_index, count: jb_count, child_depth: jb_child_depth})
                        set jb_kind to "list"
                        set jb_value to jb_child
                        set jb_keys to []
                        set jb_index to 0
                        set jb_count to length(jb_child)
                        set jb_child_depth to jb_child_depth + 1
                    else if is_record(jb_child) then
                        append("jb_stack", {kind: jb_kind, value: jb_value, keys: jb_keys, index: jb_index, count: jb_count, child_depth: jb_child_depth})
                        set jb_kind to "record"
                        set jb_value to jb_child
                        set jb_keys to keys(jb_child)
                        set jb_index to 0
                        set jb_count to length(jb_keys)
                        set jb_child_depth to jb_child_depth + 1
                    end
                end
            end
        end
        give back jb_nodes
    end

    to json_text_within_budget(h_text, h_max_depth, h_max_nodes)
        if is_text(h_text) is no or is_text(h_max_depth) is yes or is_text(h_max_nodes) is yes then
            give back no
        end
        if not is_number(h_max_depth) or not is_number(h_max_nodes) then
            give back no
        end
        if CsvInspector.is_finite_number(h_max_depth) is no or CsvInspector.is_finite_number(h_max_nodes) is no then
            give back no
        end
        if h_max_depth <= 0 or h_max_nodes <= 0 then
            give back no
        end
        if math.floor(h_max_depth) is not h_max_depth or math.floor(h_max_nodes) is not h_max_nodes then
            give back no
        end
        if not is_number(MAX_SNAPSHOT_BYTES) or CsvInspector.is_finite_number(MAX_SNAPSHOT_BYTES) is no then
            give back no
        end
        set h_max_depth to math.floor(h_max_depth)
        set h_max_nodes to math.floor(h_max_nodes)
        if h_max_depth > MAX_SNAPSHOT_DEPTH then
            set h_max_depth to MAX_SNAPSHOT_DEPTH
        end
        if h_max_nodes > MAX_JSON_NODES then
            set h_max_nodes to MAX_JSON_NODES
        end
        set h_bytes to []
        try
            set h_bytes to bytes.from_text(h_text)
        catch h_budget_error
            give back no
        end
        set h_len to length(h_bytes)
        if h_len > MAX_SNAPSHOT_BYTES then
            give back no
        end
        // Bounded string-aware structural precheck performed before json.parse
        // so deeply nested or node-flooded snapshots never reach recursion.
        set h_in_string to no
        set h_escaped to no
        set h_depth to 0
        set h_nodes to 0
        set h_i to 0
        while h_i < h_len
            set h_stop to h_i + SCAN_CHUNK
            if h_stop > h_len then
                set h_stop to h_len
            end
            while h_i < h_stop
                set h_byte to h_bytes[h_i]
                if h_in_string is yes then
                    if h_escaped is yes then
                        set h_escaped to no
                    else if h_byte is 92 then
                        set h_escaped to yes
                    else if h_byte is 34 then
                        set h_in_string to no
                    end
                else
                    if h_byte is 34 then
                        set h_in_string to yes
                        set h_nodes to h_nodes + 1
                        if h_nodes > h_max_nodes then
                            give back no
                        end
                    else if h_byte is 123 or h_byte is 91 then
                        set h_depth to h_depth + 1
                        if h_depth > h_max_depth then
                            give back no
                        end
                        set h_nodes to h_nodes + 1
                        if h_nodes > h_max_nodes then
                            give back no
                        end
                    else if h_byte is 125 or h_byte is 93 then
                        set h_depth to h_depth - 1
                        if h_depth < 0 then
                            give back no
                        end
                    else if h_byte is 44 or h_byte is 58 then
                        set h_nodes to h_nodes + 1
                        if h_nodes > h_max_nodes then
                            give back no
                        end
                    end
                end
                set h_i to h_i + 1
            end
        end
        if h_in_string is yes or h_escaped is yes or h_depth is not 0 then
            give back no
        end
        give back yes
    end

    to parse(f0_text)
        if is_text(f0_text) is no then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "input is not text"}], message: "input is not text", delimiter: ",", record_count: 0, width: 0}
        end
        set f0_ci_table to nothing
        try
            set f0_ci_table to CsvInspector.parse_with_options(f0_text, {delimiter: ","})
        catch error
            set f0_ci_message to "cannot parse CSV: " + CsvInspector.escape_for_terminal(to_text(error))
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: f0_ci_message}], message: f0_ci_message, delimiter: ",", record_count: 0, width: 0}
        end
        if f0_ci_table is nothing or not is_record(f0_ci_table) then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "cannot parse CSV"}], message: "cannot parse CSV", delimiter: ",", record_count: 0, width: 0}
        end
        if f0_ci_table.ok is no then
            give back f0_ci_table
        end
        give back f0_ci_table
    end

    to load(f1_path)
        set f1_ci_read to CsvInspector.read_text_bounded(f1_path, MAX_INPUT_BYTES)
        if f1_ci_read.ok is no then
            set f1_ci_message to "cannot read " + CsvInspector.escape_for_terminal(to_text(f1_path)) + ": " + CsvInspector.escape_for_terminal(to_text(f1_ci_read.message))
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: f1_ci_message}], message: f1_ci_message, delimiter: ",", record_count: 0, width: 0}
        end
        set f1_ci_parsed to CsvInspector.parse(f1_ci_read.text)
        if f1_ci_parsed is nothing or not is_record(f1_ci_parsed) then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "cannot parse CSV"}], message: "cannot parse CSV", delimiter: ",", record_count: 0, width: 0}
        end
        give back f1_ci_parsed
    end

    to strip_bom(f2_text)
        if is_text(f2_text) is no then
            give back ""
        end
        if length(f2_text) is 0 then
            give back f2_text
        end
        if starts_with(f2_text, "\uFEFF") then
            give back text.slice(f2_text, 1, length(f2_text) - 1)
        end
        give back f2_text
    end

    to is_blank_row(f3_row)
        if length(f3_row) is 0 then
            give back yes
        end
        for each f3_ci_value in f3_row
            if trim(to_text(f3_ci_value)) is not "" then
                give back no
            end
        end
        give back yes
    end

    to valid_column_width(vcw_width)
        if not is_number(vcw_width) then
            give back no
        end
        if CsvInspector.is_finite_number(vcw_width) is no then
            give back no
        end
        if vcw_width < 0 or vcw_width > MAX_PARSE_COLUMNS then
            give back no
        end
        if math.floor(vcw_width) is not vcw_width then
            give back no
        end
        give back yes
    end

    to normalize_headers(f4_ci_raw, f4_ci_width)
        if CsvInspector.valid_column_width(f4_ci_width) is no then
            give back []
        end
        if not is_list(f4_ci_raw) then
            set f4_ci_raw to []
        end
        set f4_ci_headers to []
        set f4_ci_used to collections.defaultdict(no)
        set f4_ci_next to collections.defaultdict(2)
        set f4_ci_i to 0
        set f4_ci_limit to math.floor(f4_ci_width)
        while f4_ci_i < f4_ci_limit
            set f4_ci_candidate to ""
            if f4_ci_i < length(f4_ci_raw) then
                set f4_ci_candidate to trim(to_text(f4_ci_raw[f4_ci_i]))
            end
            if f4_ci_i is 0 then
                set f4_ci_candidate to CsvInspector.strip_bom(f4_ci_candidate)
            end
            if f4_ci_candidate is "" then
                set f4_ci_candidate to "column_" + to_text(f4_ci_i + 1)
            end
            set f4_ci_reserved to CsvInspector.reserve_header(f4_ci_used, f4_ci_next, f4_ci_candidate)
            append("f4_ci_headers", f4_ci_reserved.name)
            set f4_ci_used to f4_ci_reserved.used
            set f4_ci_next to f4_ci_reserved.next
            set f4_ci_i to f4_ci_i + 1
        end
        give back f4_ci_headers
    end

    to reserve_header(f5_ci_used, f5_ci_next, f5_ci_candidate)
        set f5_ci_base to lowercase(f5_ci_candidate)
        set f5_ci_name to f5_ci_candidate
        if collections.get(f5_ci_used, lowercase(f5_ci_name)).value is yes then
            set f5_ci_suffix to collections.get(f5_ci_next, f5_ci_base).value
            set f5_ci_attempts to 0
            while collections.get(f5_ci_used, lowercase(f5_ci_name)).value is yes and f5_ci_attempts < MAX_HEADER_SUFFIX_SCAN
                set f5_ci_name to f5_ci_candidate + "_" + to_text(f5_ci_suffix)
                set f5_ci_suffix to f5_ci_suffix + 1
                set f5_ci_attempts to f5_ci_attempts + 1
            end
            if collections.get(f5_ci_used, lowercase(f5_ci_name)).value is yes then
                set f5_ci_name to f5_ci_candidate + "_" + to_text(f5_ci_suffix) + "_" + to_text(f5_ci_attempts)
            end
            set f5_ci_next to collections.put(f5_ci_next, f5_ci_base, f5_ci_suffix)
        end
        set f5_ci_used to collections.put(f5_ci_used, lowercase(f5_ci_name), yes)
        give back {name: f5_ci_name, used: f5_ci_used, next: f5_ci_next}
    end

    to unique_header(f5_ci_headers, f5_ci_candidate)
        set f5_ci_used to collections.defaultdict(no)
        set f5_ci_next to collections.defaultdict(2)
        for each f5_ci_header in f5_ci_headers
            set f5_ci_used to collections.put(f5_ci_used, lowercase(f5_ci_header), yes)
        end
        give back CsvInspector.reserve_header(f5_ci_used, f5_ci_next, f5_ci_candidate).name
    end

    to header_taken(f6_ci_headers, f6_ci_name)
        for each f6_header in f6_ci_headers
            if lowercase(f6_header) is lowercase(f6_ci_name) then
                give back yes
            end
        end
        give back no
    end

    to normalize_row(f7_row, f7_ci_width)
        if CsvInspector.valid_column_width(f7_ci_width) is no then
            give back []
        end
        if not is_list(f7_row) then
            set f7_row to []
        end
        set f7_ci_out to []
        set f7_ci_i to 0
        set f7_ci_limit to math.floor(f7_ci_width)
        while f7_ci_i < f7_ci_limit
            if f7_ci_i < length(f7_row) then
                append("f7_ci_out", to_text(f7_row[f7_ci_i]))
            else
                append("f7_ci_out", "")
            end
            set f7_ci_i to f7_ci_i + 1
        end
        give back f7_ci_out
    end

    to cell(f8_row, f8_ci_index)
        if not is_list(f8_row) then
            give back ""
        end
        if f8_ci_index < length(f8_row) then
            give back f8_row[f8_ci_index]
        end
        give back ""
    end

    to column_index_unchecked(f9_ci_table, f9_ci_name)
        if not is_text(f9_ci_name) then
            give back nothing
        end
        if length(f9_ci_name) > MAX_SELECT_CELL_CHARS then
            give back nothing
        end
        set f9_ci_name_bytes to CsvInspector.text_byte_length_safe(f9_ci_name)
        if f9_ci_name_bytes < 0 or f9_ci_name_bytes > MAX_SELECT_BYTES then
            give back nothing
        end
        set f9_ci_wanted to lowercase(trim(f9_ci_name))
        if f9_ci_wanted is "" then
            give back nothing
        end
        set f9_ci_i to 0
        while f9_ci_i < length(f9_ci_table.headers)
            set f9_ci_header to f9_ci_table.headers[f9_ci_i]
            if is_text(f9_ci_header) then
                if lowercase(f9_ci_header) is f9_ci_wanted then
                    give back f9_ci_i
                end
            end
            set f9_ci_i to f9_ci_i + 1
        end
        give back nothing
    end

    to column_index(f9_ci_table, f9_ci_name)
        if CsvInspector.table_shape_valid(f9_ci_table) is no then
            give back nothing
        end
        give back CsvInspector.column_index_unchecked(f9_ci_table, f9_ci_name)
    end

    to column_values(f10_ci_table, f10_ci_name)
        if CsvInspector.table_shape_valid(f10_ci_table) is no then
            give back []
        end
        set f10_ci_index to CsvInspector.column_index_unchecked(f10_ci_table, f10_ci_name)
        if f10_ci_index is nothing then
            give back []
        end
        set f10_ci_out to []
        for each f10_row in f10_ci_table.rows
            append("f10_ci_out", CsvInspector.cell(f10_row, f10_ci_index))
        end
        give back f10_ci_out
    end

    to record_value_depth_checked(rv_value, rv_depth)
        set rv_nodes to CsvInspector.json_budget(rv_value, rv_depth)
        if rv_nodes < 0 then
            give back {ok: no, nodes: 0}
        end
        give back {ok: yes, nodes: rv_nodes}
    end

    to copy_record_value(cv_value, cv_depth)
        // Iterative deep copy with explicit depth truncation. Containers past
        // MAX_SNAPSHOT_DEPTH are replaced by empty containers instead of
        // returning the original aliased value; callers that need strict
        // metadata validation run record_value_depth_checked first.
        if not is_number(cv_depth) or CsvInspector.is_finite_number(cv_depth) is no then
            set cv_depth to 0
        else if cv_depth < 0 or math.floor(cv_depth) is not cv_depth then
            set cv_depth to 0
        else
            set cv_depth to math.floor(cv_depth)
        end
        set cv_state to {stack: [{mode: "value", value: cv_value, depth: cv_depth}], results: [], nodes: 0, failed: no}
        while length(cv_state.stack) > 0
            // Bound total traversal work so shared/cyclic container graphs with
            // branching > 1 cannot expand exponentially before truncation.
            if cv_state.nodes >= MAX_COPY_NODES then
                set cv_state.failed to yes
                break
            end
            set cv_state.nodes to cv_state.nodes + 1
            set cv_top to length(cv_state.stack) - 1
            set cv_task to cv_state.stack[cv_top]
            set cv_state.stack to take(cv_state.stack, cv_top)
            if cv_task.mode is "combine_list" then
                set cv_count to cv_task.count
                set cv_results_len to length(cv_state.results)
                set cv_start to cv_results_len - cv_count
                set cv_out to []
                if cv_start >= 0 then
                    set cv_i to cv_start
                    while cv_i < cv_results_len
                        append("cv_out", cv_state.results[cv_i])
                        set cv_i to cv_i + 1
                    end
                    set cv_state.results to take(cv_state.results, cv_start)
                else
                    set cv_state.results to []
                end
                set cv_state.results to push(cv_state.results, cv_out)
            else if cv_task.mode is "combine_record" then
                set cv_keys to cv_task.keys
                set cv_count to length(cv_keys)
                set cv_results_len to length(cv_state.results)
                set cv_start to cv_results_len - cv_count
                set cv_values to []
                if cv_start >= 0 then
                    set cv_i to 0
                    while cv_i < cv_count
                        append("cv_values", cv_state.results[cv_start + cv_i])
                        set cv_i to cv_i + 1
                    end
                    set cv_state.results to take(cv_state.results, cv_start)
                else
                    set cv_state.results to []
                end
                if cv_count is 0 then
                    set cv_state.results to push(cv_state.results, {})
                else
                    set cv_state.results to push(cv_state.results, collections.namedtuple(cv_keys, cv_values))
                end
            else
                set cv_value_now to cv_task.value
                set cv_depth_now to cv_task.depth
                if cv_depth_now > MAX_SNAPSHOT_DEPTH then
                    if is_list(cv_value_now) then
                        set cv_state.results to push(cv_state.results, [])
                    else if is_record(cv_value_now) then
                        set cv_state.results to push(cv_state.results, {})
                    else
                        set cv_state.results to push(cv_state.results, cv_value_now)
                    end
                else if is_list(cv_value_now) then
                    set cv_count_now to length(cv_value_now)
                    if cv_count_now is 0 then
                        set cv_state.results to push(cv_state.results, [])
                    else
                        set cv_state.stack to push(cv_state.stack, {mode: "combine_list", count: cv_count_now})
                        set cv_i to cv_count_now - 1
                        while cv_i >= 0
                            set cv_state.stack to push(cv_state.stack, {mode: "value", value: cv_value_now[cv_i], depth: cv_depth_now + 1})
                            set cv_i to cv_i - 1
                        end
                    end
                else if is_record(cv_value_now) then
                    set cv_keys_now to keys(cv_value_now)
                    set cv_count_now to length(cv_keys_now)
                    if cv_count_now is 0 then
                        set cv_state.results to push(cv_state.results, {})
                    else
                        set cv_state.stack to push(cv_state.stack, {mode: "combine_record", keys: cv_keys_now})
                        set cv_i to cv_count_now - 1
                        while cv_i >= 0
                            set cv_state.stack to push(cv_state.stack, {mode: "value", value: collections.field(cv_value_now, cv_keys_now[cv_i]), depth: cv_depth_now + 1})
                            set cv_i to cv_i - 1
                        end
                    end
                else
                    set cv_state.results to push(cv_state.results, cv_value_now)
                end
            end
        end
        if cv_state.failed is yes or length(cv_state.results) is not 1 then
            if is_list(cv_value) then
                give back []
            end
            if is_record(cv_value) then
                give back {}
            end
            give back cv_value
        end
        give back cv_state.results[0]
    end

    to copy_table_list(cl_list, cl_depth)
        if not is_list(cl_list) then
            give back []
        end
        set cl_out to []
        for each cl_item in cl_list
            append("cl_out", CsvInspector.copy_record_value(cl_item, cl_depth))
        end
        give back cl_out
    end

    to copy_table_rows(cr_rows)
        if not is_list(cr_rows) then
            give back []
        end
        set cr_out to []
        for each cr_row in cr_rows
            append("cr_out", CsvInspector.copy_table_list(cr_row, 1))
        end
        give back cr_out
    end

    to preserve_table_metadata(h_source, h_result)
        if not is_record(h_result) or not is_record(h_source) then
            give back h_result
        end
        set h_errors_value to nothing
        if h_result.errors is not nothing then
            set h_errors_value to h_result.errors
        else if h_source.errors is not nothing then
            set h_errors_value to h_source.errors
        end
        if h_errors_value is not nothing then
            set h_errors_checked to CsvInspector.record_value_depth_checked(h_errors_value, 0)
            if h_errors_checked.ok is no then
                give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "metadata exceeds depth or size limit"}], message: "metadata exceeds depth or size limit"}
            end
        end
        set h_out to {
            headers: CsvInspector.copy_table_list(h_result.headers, 0),
            rows: CsvInspector.copy_table_rows(h_result.rows)
        }
        if h_errors_value is not nothing then
            set h_out.errors to CsvInspector.copy_record_value(h_errors_value, 0)
        end
        if h_result.ok is not nothing then
            set h_out.ok to h_result.ok
        else if h_source.ok is not nothing then
            set h_out.ok to h_source.ok
        end
        if h_result.message is not nothing then
            set h_out.message to h_result.message
        else if h_source.message is not nothing then
            set h_out.message to h_source.message
        end
        if h_result.delimiter is not nothing then
            set h_out.delimiter to h_result.delimiter
        else if h_source.delimiter is not nothing then
            set h_out.delimiter to h_source.delimiter
        end
        give back h_out
    end

    to scalar_cell_valid(h2_value)
        if is_text(h2_value) then
            give back yes
        end
        if is_number(h2_value) then
            // Reject NaN and +/-Infinity before they reach sorting, filtering,
            // statistics, or serialization.
            give back CsvInspector.is_finite_number(h2_value)
        end
        if h2_value is yes or h2_value is no or h2_value is nothing then
            give back yes
        end
        give back no
    end

    to table_shape_valid(h2_table)
        if h2_table is nothing or not is_record(h2_table) then
            give back no
        end
        if not is_list(h2_table.headers) or not is_list(h2_table.rows) then
            give back no
        end
        set h2_headers to h2_table.headers
        set h2_rows to h2_table.rows
        set h2_header_count to length(h2_headers)
        set h2_row_count to length(h2_rows)
        if h2_header_count > MAX_SNAPSHOT_COLUMNS or h2_row_count > MAX_SNAPSHOT_ROWS then
            give back no
        end
        if h2_header_count is 0 and h2_row_count > 0 then
            give back no
        end
        if h2_header_count + h2_row_count * h2_header_count > MAX_SNAPSHOT_CELLS then
            give back no
        end
        set h2_total_bytes to 0
        set h2_i to 0
        while h2_i < h2_header_count
            set h2_header to h2_headers[h2_i]
            if not is_text(h2_header) then
                give back no
            end
            if CsvInspector.text_strict_utf8_valid(h2_header) is no then
                give back no
            end
            if trim(h2_header) is "" then
                give back no
            end
            if length(h2_header) > MAX_SNAPSHOT_CELL_CHARS then
                give back no
            end
            set h2_header_bytes to CsvInspector.text_byte_length_safe(h2_header)
            if h2_header_bytes < 0 or h2_header_bytes > MAX_SNAPSHOT_BYTES then
                give back no
            end
            set h2_total_bytes to h2_total_bytes + h2_header_bytes + 1
            if h2_total_bytes > MAX_SNAPSHOT_BYTES then
                give back no
            end
            set h2_i to h2_i + 1
        end
        if CsvInspector.snapshot_headers_unique(h2_headers) is no then
            give back no
        end
        set h2_index to 0
        set h2_total to h2_row_count
        while h2_index < h2_total
            set h2_stop to h2_index + LOOP_CHUNK
            if h2_stop > h2_total then
                set h2_stop to h2_total
            end
            while h2_index < h2_stop
                set h2_row to h2_rows[h2_index]
                if not is_list(h2_row) then
                    give back no
                end
                if length(h2_row) is not h2_header_count then
                    give back no
                end
                set h2_cell_index to 0
                while h2_cell_index < h2_header_count
                    set h2_cell_value to h2_row[h2_cell_index]
                    if CsvInspector.scalar_cell_valid(h2_cell_value) is no then
                        give back no
                    end
                    if is_text(h2_cell_value) then
                        if length(h2_cell_value) > MAX_SNAPSHOT_CELL_CHARS then
                            give back no
                        end
                        set h2_cell_bytes to CsvInspector.text_byte_length_safe(h2_cell_value)
                        if h2_cell_bytes < 0 then
                            give back no
                        end
                        set h2_total_bytes to h2_total_bytes + h2_cell_bytes + 1
                        if h2_total_bytes > MAX_SNAPSHOT_BYTES then
                            give back no
                        end
                    else
                        set h2_total_bytes to h2_total_bytes + 8
                        if h2_total_bytes > MAX_SNAPSHOT_BYTES then
                            give back no
                        end
                    end
                    set h2_cell_index to h2_cell_index + 1
                end
                set h2_index to h2_index + 1
            end
        end
        give back yes
    end

    to invalid_table_result(h2_message)
        give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: h2_message}], message: h2_message}
    end

    to table_error_result(et_table, et_message)
        give back CsvInspector.preserve_table_metadata(et_table, {headers: et_table.headers, rows: [], errors: [{row: 0, message: et_message}], ok: no, message: et_message})
    end

    to select_columns(f11_ci_table, f11_names)
        if CsvInspector.table_shape_valid(f11_ci_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for select_columns")
        end
        set f11_ci_wanted to []
        if is_text(f11_names) then
            set f11_ci_names_bytes to CsvInspector.text_byte_length_safe(f11_names)
            if length(f11_names) > MAX_SELECT_BYTES or f11_ci_names_bytes < 0 or f11_ci_names_bytes > MAX_SELECT_BYTES then
                give back CsvInspector.table_error_result(f11_ci_table, "select work budget exceeded")
            end
            // Count commas through a bounded native string pass before
            // split so an all-comma request cannot allocate one list entry
            // per comma ahead of the MAX_SELECT_NAMES budget.
            set f11_ci_without_commas to text.replace(f11_names, ",", "")
            set f11_ci_comma_count to length(f11_names) - length(f11_ci_without_commas)
            if f11_ci_comma_count >= MAX_SELECT_NAMES then
                give back CsvInspector.table_error_result(f11_ci_table, "select work budget exceeded")
            end
            set f11_ci_parts to split(f11_names, ",")
            if not is_list(f11_ci_parts) or length(f11_ci_parts) > MAX_SELECT_NAMES then
                give back CsvInspector.table_error_result(f11_ci_table, "select work budget exceeded")
            end
            for each f11_ci_part in f11_ci_parts
                set f11_ci_trimmed to trim(f11_ci_part)
                if f11_ci_trimmed is not "" then
                    append("f11_ci_wanted", f11_ci_trimmed)
                end
            end
        else if is_list(f11_names) then
            if length(f11_names) > MAX_SELECT_NAMES then
                give back CsvInspector.table_error_result(f11_ci_table, "select work budget exceeded")
            end
            // Bound aggregate request bytes before any per-name normalization.
            set f11_ci_list_bytes to 0
            for each f11_ci_list_name in f11_names
                if not is_text(f11_ci_list_name) then
                    give back CsvInspector.table_error_result(f11_ci_table, "invalid column name")
                end
                if length(f11_ci_list_name) > MAX_SELECT_CELL_CHARS then
                    give back CsvInspector.table_error_result(f11_ci_table, "select work budget exceeded")
                end
                set f11_ci_list_name_bytes to CsvInspector.text_byte_length_safe(f11_ci_list_name)
                if f11_ci_list_name_bytes < 0 then
                    give back CsvInspector.table_error_result(f11_ci_table, "select work budget exceeded")
                end
                set f11_ci_list_bytes to f11_ci_list_bytes + f11_ci_list_name_bytes
                if f11_ci_list_bytes > MAX_SELECT_BYTES then
                    give back CsvInspector.table_error_result(f11_ci_table, "select work budget exceeded")
                end
            end
            set f11_ci_wanted to f11_names
        else
            give back CsvInspector.table_error_result(f11_ci_table, "invalid column selection")
        end
        set f11_ci_indexes to []
        set f11_ci_headers to []
        for each f11_ci_name in f11_ci_wanted
            if not is_text(f11_ci_name) then
                give back CsvInspector.table_error_result(f11_ci_table, "invalid column name")
            end
            if length(f11_ci_name) > MAX_SELECT_CELL_CHARS then
                give back CsvInspector.table_error_result(f11_ci_table, "select work budget exceeded")
            end
            set f11_ci_name_bytes to CsvInspector.text_byte_length_safe(f11_ci_name)
            if f11_ci_name_bytes < 0 or f11_ci_name_bytes > MAX_SELECT_BYTES then
                give back CsvInspector.table_error_result(f11_ci_table, "select work budget exceeded")
            end
            set f11_ci_index to CsvInspector.column_index_unchecked(f11_ci_table, f11_ci_name)
            if f11_ci_index is nothing then
                set f11_ci_message to "unknown column: " + CsvInspector.escape_for_terminal(trim(f11_ci_name))
                give back CsvInspector.table_error_result(f11_ci_table, f11_ci_message)
            end
            set f11_ci_duplicate to no
            for each f11_ci_seen in f11_ci_indexes
                if f11_ci_seen is f11_ci_index then
                    set f11_ci_duplicate to yes
                    break
                end
            end
            if f11_ci_duplicate is no then
                if length(f11_ci_indexes) >= MAX_SELECT_COLUMNS then
                    give back CsvInspector.table_error_result(f11_ci_table, "select work budget exceeded")
                end
                append("f11_ci_indexes", f11_ci_index)
                append("f11_ci_headers", f11_ci_table.headers[f11_ci_index])
            end
        end
        set f11_ci_rows_total to length(f11_ci_table.rows)
        set f11_ci_selected_count to length(f11_ci_indexes)
        if f11_ci_selected_count > 0 and f11_ci_rows_total > math.floor(MAX_SELECT_CELLS / f11_ci_selected_count) then
            give back CsvInspector.table_error_result(f11_ci_table, "select work budget exceeded")
        end
        set f11_ci_rows to []
        set f11_ci_total to f11_ci_rows_total
        set f11_ci_i to 0
        set f11_ci_bytes to 0
        while f11_ci_i < f11_ci_total
            set f11_ci_stop to f11_ci_i + LOOP_CHUNK
            if f11_ci_stop > f11_ci_total then
                set f11_ci_stop to f11_ci_total
            end
            while f11_ci_i < f11_ci_stop
                set f11_row to f11_ci_table.rows[f11_ci_i]
                set f11_ci_out to []
                for each f11_ci_index in f11_ci_indexes
                    set f11_ci_cell to CsvInspector.cell(f11_row, f11_ci_index)
                    set f11_ci_cell_text to to_text(f11_ci_cell)
                    if length(f11_ci_cell_text) > MAX_SELECT_CELL_CHARS then
                        give back CsvInspector.table_error_result(f11_ci_table, "select work budget exceeded")
                    end
                    set f11_ci_cell_bytes to CsvInspector.text_byte_length_safe(f11_ci_cell_text)
                    if f11_ci_cell_bytes < 0 then
                        give back CsvInspector.table_error_result(f11_ci_table, "select work budget exceeded")
                    end
                    set f11_ci_bytes to f11_ci_bytes + f11_ci_cell_bytes + 1
                    if f11_ci_bytes > MAX_SELECT_BYTES then
                        give back CsvInspector.table_error_result(f11_ci_table, "select work budget exceeded")
                    end
                    append("f11_ci_out", f11_ci_cell)
                end
                append("f11_ci_rows", f11_ci_out)
                set f11_ci_i to f11_ci_i + 1
            end
        end
        give back CsvInspector.preserve_table_metadata(f11_ci_table, {headers: f11_ci_headers, rows: f11_ci_rows})
    end

    to max_select_names()
        give back MAX_SELECT_NAMES
    end

    to max_select_bytes()
        give back MAX_SELECT_BYTES
    end

    to max_select_cell_chars()
        give back MAX_SELECT_CELL_CHARS
    end

    to names_list(f12_names)
        if is_text(f12_names) then
            set f12_ci_text_bytes to CsvInspector.text_byte_length_safe(f12_names)
            if length(f12_names) > MAX_SELECT_BYTES or f12_ci_text_bytes < 0 or f12_ci_text_bytes > MAX_SELECT_BYTES then
                give back []
            end
            set f12_ci_without_commas to text.replace(f12_names, ",", "")
            set f12_ci_comma_count to length(f12_names) - length(f12_ci_without_commas)
            if f12_ci_comma_count >= MAX_SELECT_NAMES then
                give back []
            end
            set f12_ci_parts to split(f12_names, ",")
            if not is_list(f12_ci_parts) or length(f12_ci_parts) > MAX_SELECT_NAMES then
                give back []
            end
            set f12_ci_out to []
            for each f12_part in f12_ci_parts
                set f12_ci_trimmed to trim(f12_part)
                if f12_ci_trimmed is not "" then
                    append("f12_ci_out", f12_ci_trimmed)
                end
            end
            give back f12_ci_out
        end
        if is_list(f12_names) then
            if length(f12_names) > MAX_SELECT_NAMES then
                give back []
            end
            set f12_ci_out to []
            set f12_ci_bytes to 0
            for each f12_name in f12_names
                if not is_text(f12_name) then
                    give back []
                end
                if length(f12_name) > MAX_SELECT_CELL_CHARS then
                    give back []
                end
                set f12_ci_name_bytes to CsvInspector.text_byte_length_safe(f12_name)
                if f12_ci_name_bytes < 0 then
                    give back []
                end
                set f12_ci_bytes to f12_ci_bytes + f12_ci_name_bytes + 1
                if f12_ci_bytes > MAX_SELECT_BYTES then
                    give back []
                end
                append("f12_ci_out", f12_name)
            end
            give back f12_ci_out
        end
        give back []
    end

    to limit_rows(f13_ci_table, f13_ci_limit)
        if CsvInspector.table_shape_valid(f13_ci_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for limit_rows")
        end
        set f13_ci_number to CsvInspector.number_or_nothing(f13_ci_limit)
        if f13_ci_number is nothing then
            give back CsvInspector.table_error_result(f13_ci_table, "invalid row limit")
        end
        if not is_number(f13_ci_number) or CsvInspector.is_finite_number(f13_ci_number) is no then
            give back CsvInspector.table_error_result(f13_ci_table, "invalid row limit")
        end
        set f13_ci_count to math.floor(f13_ci_number)
        if f13_ci_count < 0 then
            set f13_ci_count to 0
        end
        set f13_ci_total to length(f13_ci_table.rows)
        if f13_ci_count > f13_ci_total then
            set f13_ci_count to f13_ci_total
        end
        set f13_ci_out to []
        set f13_ci_i to 0
        while f13_ci_i < f13_ci_count
            set f13_ci_stop to f13_ci_i + LOOP_CHUNK
            if f13_ci_stop > f13_ci_count then
                set f13_ci_stop to f13_ci_count
            end
            while f13_ci_i < f13_ci_stop
                append("f13_ci_out", f13_ci_table.rows[f13_ci_i])
                set f13_ci_i to f13_ci_i + 1
            end
        end
        give back CsvInspector.preserve_table_metadata(f13_ci_table, {headers: f13_ci_table.headers, rows: f13_ci_out})
    end

    to filter_rows(f14_ci_table, f14_ci_column, f14_ci_operator, f14_ci_value)
        if CsvInspector.table_shape_valid(f14_ci_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for filter_rows")
        end
        if not is_text(f14_ci_column) then
            set f14_ci_message to "unknown column: " + CsvInspector.escape_for_terminal(to_text(f14_ci_column))
            give back CsvInspector.table_error_result(f14_ci_table, f14_ci_message)
        end
        if CsvInspector.filter_text_bounded(f14_ci_column) is no then
            give back CsvInspector.table_error_result(f14_ci_table, "filter work budget exceeded")
        end
        set f14_ci_column_bytes to CsvInspector.text_byte_length_safe(f14_ci_column)
        if f14_ci_column_bytes < 0 then
            give back CsvInspector.table_error_result(f14_ci_table, "filter work budget exceeded")
        end
        set f14_ci_operator_checked to CsvInspector.filter_scalar_text_bounded(f14_ci_operator)
        if f14_ci_operator_checked.ok is no then
            give back CsvInspector.table_error_result(f14_ci_table, "filter work budget exceeded")
        end
        set f14_ci_operator_text to f14_ci_operator_checked.text
        set f14_ci_operator_bytes to f14_ci_operator_checked.bytes
        set f14_ci_value_checked to CsvInspector.filter_scalar_text_bounded(f14_ci_value)
        if f14_ci_value_checked.ok is no then
            give back CsvInspector.table_error_result(f14_ci_table, "filter work budget exceeded")
        end
        set f14_ci_wanted to f14_ci_value_checked.text
        set f14_ci_value_bytes to f14_ci_value_checked.bytes
        set f14_ci_overhead to f14_ci_column_bytes + f14_ci_operator_bytes + f14_ci_value_bytes + 2
        if f14_ci_overhead > MAX_FILTER_BYTE_WORK then
            give back CsvInspector.table_error_result(f14_ci_table, "filter work budget exceeded")
        end
        set f14_ci_index to CsvInspector.column_index_unchecked(f14_ci_table, f14_ci_column)
        if f14_ci_index is nothing then
            set f14_ci_message to "unknown column: " + CsvInspector.escape_for_terminal(to_text(f14_ci_column))
            give back CsvInspector.table_error_result(f14_ci_table, f14_ci_message)
        end
        set f14_ci_op to CsvInspector.normalize_operator(f14_ci_operator_text)
        give back CsvInspector.filter_rows_with_index(f14_ci_table, f14_ci_index, f14_ci_op, f14_ci_wanted, f14_ci_overhead)
    end

    to filter_text_bounded(fb_text)
        if not is_text(fb_text) then
            give back no
        end
        if length(fb_text) > MAX_FILTER_CELL_CHARS then
            give back no
        end
        set fb_bytes to CsvInspector.text_byte_length_safe(fb_text)
        if fb_bytes < 0 or fb_bytes > MAX_FILTER_BYTE_WORK then
            give back no
        end
        give back yes
    end

    to filter_scalar_text_bounded(fs_value)
        // Validate scalar type and byte/character bounds BEFORE calling
        // to_text(), so attacker-supplied containers or huge values cannot be
        // materialized into a giant string before the work budget rejects them.
        if is_text(fs_value) then
            if CsvInspector.filter_text_bounded(fs_value) is no then
                give back {ok: no, text: "", bytes: 0}
            end
            set fs_bytes to CsvInspector.text_byte_length_safe(fs_value)
            if fs_bytes < 0 then
                give back {ok: no, text: "", bytes: 0}
            end
            give back {ok: yes, text: fs_value, bytes: fs_bytes}
        end
        if is_number(fs_value) then
            set fs_text to to_text(fs_value)
        else if fs_value is yes or fs_value is no or fs_value is nothing then
            set fs_text to to_text(fs_value)
        else
            give back {ok: no, text: "", bytes: 0}
        end
        if CsvInspector.filter_text_bounded(fs_text) is no then
            give back {ok: no, text: "", bytes: 0}
        end
        set fs_text_bytes to CsvInspector.text_byte_length_safe(fs_text)
        if fs_text_bytes < 0 then
            give back {ok: no, text: "", bytes: 0}
        end
        give back {ok: yes, text: fs_text, bytes: fs_text_bytes}
    end

    to filter_rows_with_index(f14_ci_table, f14_ci_index, f14_ci_op, f14_ci_wanted, f14_ci_overhead)
        if length(f14_ci_wanted) > MAX_FILTER_CELL_CHARS then
            give back CsvInspector.table_error_result(f14_ci_table, "filter work budget exceeded")
        end
        set f14_ci_wanted_bytes to CsvInspector.text_byte_length_safe(f14_ci_wanted)
        if f14_ci_wanted_bytes < 0 then
            give back CsvInspector.table_error_result(f14_ci_table, "filter work budget exceeded")
        end
        set f14_ci_lower_wanted to lowercase(f14_ci_wanted)
        set f14_ci_out to []
        set f14_ci_total to length(f14_ci_table.rows)
        if f14_ci_total > MAX_FILTER_WORK then
            give back CsvInspector.table_error_result(f14_ci_table, "filter work budget exceeded")
        end
        if not is_number(f14_ci_overhead) or CsvInspector.is_finite_number(f14_ci_overhead) is no or f14_ci_overhead < 0 or math.floor(f14_ci_overhead) is not f14_ci_overhead or f14_ci_overhead > MAX_FILTER_BYTE_WORK then
            give back CsvInspector.table_error_result(f14_ci_table, "filter work budget exceeded")
        end
        set f14_ci_work to f14_ci_overhead
        set f14_ci_i to 0
        while f14_ci_i < f14_ci_total
            set f14_ci_stop to f14_ci_i + LOOP_CHUNK
            if f14_ci_stop > f14_ci_total then
                set f14_ci_stop to f14_ci_total
            end
            while f14_ci_i < f14_ci_stop
                set f14_row to f14_ci_table.rows[f14_ci_i]
                set f14_ci_cell to to_text(CsvInspector.cell(f14_row, f14_ci_index))
                if length(f14_ci_cell) > MAX_FILTER_CELL_CHARS then
                    give back CsvInspector.table_error_result(f14_ci_table, "filter work budget exceeded")
                end
                set f14_ci_cell_bytes to CsvInspector.text_byte_length_safe(f14_ci_cell)
                if f14_ci_cell_bytes < 0 then
                    give back CsvInspector.table_error_result(f14_ci_table, "filter work budget exceeded")
                end
                set f14_ci_work to f14_ci_work + f14_ci_cell_bytes + f14_ci_wanted_bytes + 1
                if f14_ci_work > MAX_FILTER_BYTE_WORK then
                    give back CsvInspector.table_error_result(f14_ci_table, "filter work budget exceeded")
                end
                if CsvInspector.row_matches_prepared(f14_ci_cell, f14_ci_op, f14_ci_wanted, f14_ci_lower_wanted) then
                    append("f14_ci_out", f14_row)
                end
                set f14_ci_i to f14_ci_i + 1
            end
        end
        give back CsvInspector.preserve_table_metadata(f14_ci_table, {headers: f14_ci_table.headers, rows: f14_ci_out})
    end

    to filter_spec_valid(f15_spec)
        if not is_record(f15_spec) then
            give back no
        end
        set f15_has_value to no
        for each f15_key in keys(f15_spec)
            if f15_key is "value" then
                set f15_has_value to yes
            end
        end
        if f15_has_value is no then
            give back no
        end
        if f15_spec.column is nothing or not is_text(f15_spec.column) then
            give back no
        end
        if CsvInspector.filter_text_bounded(f15_spec.column) is no then
            give back no
        end
        if trim(f15_spec.column) is "" then
            give back no
        end
        if f15_spec.operator is not nothing and not is_text(f15_spec.operator) then
            give back no
        end
        if f15_spec.operator is not nothing and CsvInspector.filter_text_bounded(f15_spec.operator) is no then
            give back no
        end
        if is_list(f15_spec.value) or is_record(f15_spec.value) then
            give back no
        end
        if is_text(f15_spec.value) and CsvInspector.filter_text_bounded(f15_spec.value) is no then
            give back no
        end
        give back yes
    end

    to apply_filters(f15_ci_table, f15_ci_filters)
        if CsvInspector.table_shape_valid(f15_ci_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for apply_filters")
        end
        set f15_ci_result to f15_ci_table
        if f15_ci_filters is nothing then
            give back CsvInspector.preserve_table_metadata(f15_ci_table, {headers: f15_ci_table.headers, rows: f15_ci_table.rows})
        end
        if not is_list(f15_ci_filters) then
            give back CsvInspector.table_error_result(f15_ci_result, "invalid filter specification")
        end
        if length(f15_ci_filters) > MAX_FILTERS then
            give back CsvInspector.table_error_result(f15_ci_result, "too many filters")
        end
        set f15_ci_work to 0
        set f15_ci_bytes to 0
        for each f15_spec in f15_ci_filters
            if is_record(f15_spec) then
                if is_text(f15_spec.column) and CsvInspector.filter_text_bounded(f15_spec.column) is no then
                    give back CsvInspector.table_error_result(f15_ci_result, "filter work budget exceeded")
                end
                if is_text(f15_spec.operator) and CsvInspector.filter_text_bounded(f15_spec.operator) is no then
                    give back CsvInspector.table_error_result(f15_ci_result, "filter work budget exceeded")
                end
                if is_text(f15_spec.value) and CsvInspector.filter_text_bounded(f15_spec.value) is no then
                    give back CsvInspector.table_error_result(f15_ci_result, "filter work budget exceeded")
                end
            end
            if CsvInspector.filter_spec_valid(f15_spec) is no then
                give back CsvInspector.table_error_result(f15_ci_result, "invalid filter specification")
            end
            set f15_ci_rows to length(f15_ci_result.rows)
            if f15_ci_work + f15_ci_rows > MAX_FILTER_WORK then
                // Fail closed rather than returning a partially filtered
                // allowlist that could leak rows.
                give back CsvInspector.table_error_result(f15_ci_result, "filter work budget exceeded")
            end
            set f15_ci_work to f15_ci_work + f15_ci_rows
            // Shape is validated once for the whole pipeline; internal lookups
            // must not re-scan every cell of the table per filter.
            set f15_ci_column_bytes to CsvInspector.text_byte_length_safe(f15_spec.column)
            if f15_ci_column_bytes < 0 then
                give back CsvInspector.table_error_result(f15_ci_result, "filter work budget exceeded")
            end
            set f15_ci_op to f15_spec.operator
            if f15_ci_op is nothing then
                set f15_ci_op to "equals"
            end
            set f15_ci_op_bytes to CsvInspector.text_byte_length_safe(f15_ci_op)
            if f15_ci_op_bytes < 0 then
                give back CsvInspector.table_error_result(f15_ci_result, "filter work budget exceeded")
            end
            set f15_ci_overhead to f15_ci_column_bytes + f15_ci_op_bytes + 2
            set f15_ci_bytes to f15_ci_bytes + f15_ci_overhead
            if f15_ci_bytes > MAX_FILTER_BYTE_WORK then
                give back CsvInspector.table_error_result(f15_ci_result, "filter work budget exceeded")
            end
            set f15_ci_index to CsvInspector.column_index_unchecked(f15_ci_result, f15_spec.column)
            set f15_ci_wanted_checked to CsvInspector.filter_scalar_text_bounded(f15_spec.value)
            if f15_ci_wanted_checked.ok is no then
                give back CsvInspector.table_error_result(f15_ci_result, "filter work budget exceeded")
            end
            set f15_ci_wanted_text to f15_ci_wanted_checked.text
            set f15_ci_wanted_bytes to f15_ci_wanted_checked.bytes
            if f15_ci_index is not nothing then
                for each f15_scan_row in f15_ci_result.rows
                    set f15_scan_cell to to_text(CsvInspector.cell(f15_scan_row, f15_ci_index))
                    if length(f15_scan_cell) > MAX_FILTER_CELL_CHARS then
                        give back CsvInspector.table_error_result(f15_ci_result, "filter work budget exceeded")
                    end
                    set f15_scan_bytes to CsvInspector.text_byte_length_safe(f15_scan_cell)
                    if f15_scan_bytes < 0 then
                        give back CsvInspector.table_error_result(f15_ci_result, "filter work budget exceeded")
                    end
                    set f15_ci_bytes to f15_ci_bytes + f15_scan_bytes + f15_ci_wanted_bytes + 1
                    if f15_ci_bytes > MAX_FILTER_BYTE_WORK then
                        give back CsvInspector.table_error_result(f15_ci_result, "filter work budget exceeded")
                    end
                end
            end
            set f15_ci_op to CsvInspector.normalize_operator(f15_ci_op)
            if f15_ci_index is nothing then
                set f15_ci_message to "unknown column: " + CsvInspector.escape_for_terminal(to_text(f15_spec.column))
                set f15_ci_result to CsvInspector.table_error_result(f15_ci_result, f15_ci_message)
            else
                set f15_ci_result to CsvInspector.filter_rows_with_index(f15_ci_result, f15_ci_index, f15_ci_op, f15_ci_wanted_text, f15_ci_overhead)
            end
            if f15_ci_result.ok is no then
                give back CsvInspector.preserve_table_metadata(f15_ci_table, f15_ci_result)
            end
        end
        give back CsvInspector.preserve_table_metadata(f15_ci_table, f15_ci_result)
    end

    to normalize_operator(f16_ci_operator)
        set f16_ci_raw to to_text(f16_ci_operator)
        if length(f16_ci_raw) > MAX_FILTER_CELL_CHARS then
            give back ""
        end
        set f16_ci_raw_bytes to CsvInspector.text_byte_length_safe(f16_ci_raw)
        if f16_ci_raw_bytes < 0 or f16_ci_raw_bytes > MAX_FILTER_BYTE_WORK then
            give back ""
        end
        set f16_ci_op to lowercase(trim(f16_ci_raw))
        if f16_ci_op is "=" or f16_ci_op is "==" or f16_ci_op is "is" or f16_ci_op is "equal" or f16_ci_op is "equals" then
            give back "equals"
        end
        if f16_ci_op is "!=" or f16_ci_op is "is not" or f16_ci_op is "not equal" or f16_ci_op is "not equals" then
            give back "not equals"
        end
        if f16_ci_op is ">" or f16_ci_op is "gt" or f16_ci_op is "greater than" then
            give back "greater than"
        end
        if f16_ci_op is "<" or f16_ci_op is "lt" or f16_ci_op is "less than" then
            give back "less than"
        end
        if f16_ci_op is ">=" or f16_ci_op is "gte" or f16_ci_op is "greater or equal" or f16_ci_op is "greater than or equal to" then
            give back "greater or equal"
        end
        if f16_ci_op is "<=" or f16_ci_op is "lte" or f16_ci_op is "less or equal" or f16_ci_op is "less than or equal to" then
            give back "less or equal"
        end
        if f16_ci_op is "contains" or f16_ci_op is "has" then
            give back "contains"
        end
        if f16_ci_op is "starts with" or f16_ci_op is "starts_with" or f16_ci_op is "prefix" then
            give back "starts with"
        end
        if f16_ci_op is "ends with" or f16_ci_op is "ends_with" or f16_ci_op is "suffix" then
            give back "ends with"
        end
        if f16_ci_op is "empty" or f16_ci_op is "is empty" or f16_ci_op is "blank" then
            give back "empty"
        end
        if f16_ci_op is "not empty" or f16_ci_op is "is not empty" or f16_ci_op is "present" then
            give back "not empty"
        end
        give back f16_ci_op
    end

    to row_matches(f17_actual, f17_ci_op, f17_ci_wanted)
        set f17_ci_wanted_text to to_text(f17_ci_wanted)
        give back CsvInspector.row_matches_prepared(f17_actual, f17_ci_op, f17_ci_wanted_text, lowercase(f17_ci_wanted_text))
    end

    to row_matches_prepared(f17_actual, f17_ci_op, f17_ci_wanted, f17_ci_wanted_lower)
        set f17_ci_value to to_text(f17_actual)
        if length(f17_ci_value) > MAX_FILTER_CELL_CHARS or length(f17_ci_wanted) > MAX_FILTER_CELL_CHARS then
            give back no
        end
        if f17_ci_op is "empty" then
            give back f17_ci_value is ""
        end
        if f17_ci_op is "not empty" then
            give back f17_ci_value is not ""
        end
        if f17_ci_op is "contains" then
            give back contains(lowercase(f17_ci_value), f17_ci_wanted_lower)
        end
        if f17_ci_op is "starts with" then
            give back starts_with(lowercase(f17_ci_value), f17_ci_wanted_lower)
        end
        if f17_ci_op is "ends with" then
            give back ends_with(lowercase(f17_ci_value), f17_ci_wanted_lower)
        end
        if f17_ci_op is "equals" then
            give back CsvInspector.cell_equals(f17_ci_value, f17_ci_wanted)
        end
        if f17_ci_op is "not equals" then
            give back not CsvInspector.cell_equals(f17_ci_value, f17_ci_wanted)
        end
        if f17_ci_value is "" then
            give back no
        end
        set f17_ci_comparison to CsvInspector.compare_values(f17_ci_value, f17_ci_wanted)
        if f17_ci_op is "greater than" then
            give back f17_ci_comparison > 0
        end
        if f17_ci_op is "less than" then
            give back f17_ci_comparison < 0
        end
        if f17_ci_op is "greater or equal" then
            give back f17_ci_comparison >= 0
        end
        if f17_ci_op is "less or equal" then
            give back f17_ci_comparison <= 0
        end
        give back no
    end

    // ---- exact decimal helpers ---------------------------------------------
    to int_text_normalize(int_raw)
        set int_checked to CsvInspector.int_text_normalize_checked(int_raw)
        if int_checked.ok is no then
            give back ""
        end
        give back int_checked.text
    end

    to int_text_normalize_checked(int_raw)
        if not is_text(int_raw) then
            give back {ok: no, text: ""}
        end
        set int_text to trim(int_raw)
        if int_text is "" then
            give back {ok: no, text: ""}
        end
        set int_negative to no
        if starts_with(int_text, "-") then
            set int_negative to yes
            set int_text to text.slice(int_text, 1, length(int_text) - 1)
        else if starts_with(int_text, "+") then
            set int_text to text.slice(int_text, 1, length(int_text) - 1)
        end
        if int_text is "" then
            give back {ok: no, text: ""}
        end
        // Strict ASCII decimal validation: reject embedded signs, whitespace,
        // fractions, Unicode digits, and arbitrary non-digit payloads.
        if CsvInspector.decimal_digits_valid(int_text) is no then
            give back {ok: no, text: ""}
        end
        set int_i to 0
        set int_len to length(int_text)
        while int_i < int_len
            if text.slice(int_text, int_i, 1) is not "0" then
                break
            end
            set int_i to int_i + 1
        end
        set int_text to text.slice(int_text, int_i, int_len - int_i)
        if int_text is "" then
            give back {ok: yes, text: "0"}
        end
        if int_negative is yes then
            give back {ok: yes, text: "-" + int_text}
        end
        give back {ok: yes, text: int_text}
    end

    to int_text_abs(int_text)
        if not is_text(int_text) then
            give back ""
        end
        if starts_with(int_text, "-") then
            give back text.slice(int_text, 1, length(int_text) - 1)
        end
        give back int_text
    end

    to digit_at(dig_text, dig_index)
        if not is_text(dig_text) then
            give back nothing
        end
        if not is_number(dig_index) or CsvInspector.is_finite_number(dig_index) is no then
            give back nothing
        end
        if math.floor(dig_index) is not dig_index or dig_index < 0 then
            give back nothing
        end
        set dig_pos to math.floor(dig_index)
        if dig_pos >= length(dig_text) then
            give back nothing
        end
        set dig_value to text.index_of("0123456789", text.slice(dig_text, dig_pos, 1))
        if dig_value is nothing then
            give back nothing
        end
        if dig_value < 0 or dig_value > 9 then
            give back nothing
        end
        give back dig_value
    end

    to numeric_ascii_bytes(ttz_text)
        if not is_text(ttz_text) then
            give back nothing
        end
        set ttz_bytes to nothing
        try
            set ttz_bytes to bytes.from_text(ttz_text)
        catch ttz_error
            give back nothing
        end
        if ttz_bytes is nothing or length(ttz_bytes) is not length(ttz_text) then
            give back nothing
        end
        give back ttz_bytes
    end

    to trim_trailing_zeros_text(ttz_text)
        if not is_text(ttz_text) or ttz_text is "" then
            give back {ok: no, text: "", removed: 0}
        end
        set ttz_len to length(ttz_text)
        if ttz_len <= 1 then
            give back {ok: yes, text: ttz_text, removed: 0}
        end
        set ttz_bytes to nothing
        try
            set ttz_bytes to bytes.from_text(ttz_text)
        catch ttz_error
            give back {ok: no, text: ttz_text, removed: 0}
        end
        if ttz_bytes is nothing or length(ttz_bytes) is not ttz_len then
            give back {ok: no, text: ttz_text, removed: 0}
        end
        set ttz_end to ttz_len
        while ttz_end > 1
            if ttz_bytes[ttz_end - 1] is not 48 then
                break
            end
            set ttz_end to ttz_end - 1
        end
        if ttz_end is ttz_len then
            give back {ok: yes, text: ttz_text, removed: 0}
        end
        give back {ok: yes, text: text.slice(ttz_text, 0, ttz_end), removed: ttz_len - ttz_end}
    end

    to unsigned_add_text(ua_left, ua_right)
        if CsvInspector.decimal_digits_valid(ua_left) is no or CsvInspector.decimal_digits_valid(ua_right) is no then
            give back ""
        end
        set ua_i to length(ua_left) - 1
        set ua_j to length(ua_right) - 1
        set ua_carry to 0
        set ua_digits to []
        while ua_i >= 0 or ua_j >= 0 or ua_carry > 0
            set ua_a to 0
            if ua_i >= 0 then
                set ua_a to CsvInspector.digit_at(ua_left, ua_i)
            end
            set ua_b to 0
            if ua_j >= 0 then
                set ua_b to CsvInspector.digit_at(ua_right, ua_j)
            end
            set ua_sum to ua_a + ua_b + ua_carry
            append("ua_digits", to_text(ua_sum % 10))
            set ua_carry to math.floor(ua_sum / 10)
            set ua_i to ua_i - 1
            set ua_j to ua_j - 1
        end
        give back CsvInspector.int_text_normalize(text.join(reverse(ua_digits), ""))
    end

    to unsigned_compare_text(uc_left, uc_right)
        if not is_text(uc_left) or not is_text(uc_right) then
            give back nothing
        end
        set uc_a to CsvInspector.int_text_abs(uc_left)
        set uc_b to CsvInspector.int_text_abs(uc_right)
        if CsvInspector.decimal_digits_valid(uc_a) is no or CsvInspector.decimal_digits_valid(uc_b) is no then
            give back nothing
        end
        set uc_a_checked to CsvInspector.int_text_normalize_checked(uc_a)
        set uc_b_checked to CsvInspector.int_text_normalize_checked(uc_b)
        if uc_a_checked.ok is no or uc_b_checked.ok is no then
            give back nothing
        end
        set uc_a to uc_a_checked.text
        set uc_b to uc_b_checked.text
        if length(uc_a) < length(uc_b) then
            give back -1
        end
        if length(uc_a) > length(uc_b) then
            give back 1
        end
        if uc_a is uc_b then
            give back 0
        end
        set uc_pair to sort([uc_a, uc_b])
        if uc_pair[0] is uc_a then
            give back -1
        end
        give back 1
    end

    to unsigned_mul_text_checked_limited(um_left, um_right, um_limit)
        if not is_number(um_limit) or CsvInspector.is_finite_number(um_limit) is no or um_limit < 0 or math.floor(um_limit) is not um_limit then
            give back {ok: no, text: nothing, work: 0}
        end
        set um_left_checked to CsvInspector.int_text_normalize_checked(um_left)
        set um_right_checked to CsvInspector.int_text_normalize_checked(um_right)
        if um_left_checked.ok is no or um_right_checked.ok is no then
            give back {ok: no, text: nothing, work: 0}
        end
        set um_a to CsvInspector.int_text_abs(um_left_checked.text)
        set um_b to CsvInspector.int_text_abs(um_right_checked.text)
        if CsvInspector.decimal_digits_valid(um_a) is no or CsvInspector.decimal_digits_valid(um_b) is no then
            give back {ok: no, text: nothing, work: 0}
        end
        if um_a is "0" or um_b is "0" then
            give back {ok: yes, text: "0", work: 1}
        end
        set um_a_len to length(um_a)
        set um_b_len to length(um_b)
        if um_a_len > MAX_NUMERIC_DIGITS or um_b_len > MAX_NUMERIC_DIGITS then
            give back {ok: no, text: nothing, work: 0}
        end
        set um_work to um_a_len * um_b_len
        if um_work > um_limit then
            give back {ok: no, text: nothing, work: um_work}
        end
        set um_result to "0"
        set um_shift to 0
        set um_li to um_a_len - 1
        while um_li >= 0
            set um_digit to CsvInspector.digit_at(um_a, um_li)
            if um_digit > 0 then
                set um_carry to 0
                set um_partial_digits to []
                set um_ri to um_b_len - 1
                while um_ri >= 0
                    set um_prod to um_digit * CsvInspector.digit_at(um_b, um_ri) + um_carry
                    append("um_partial_digits", to_text(um_prod % 10))
                    set um_carry to math.floor(um_prod / 10)
                    set um_ri to um_ri - 1
                end
                if um_carry > 0 then
                    append("um_partial_digits", to_text(um_carry))
                end
                set um_partial to text.join(reverse(um_partial_digits), "")
                if um_shift > 0 then
                    set um_partial to um_partial + CsvInspector.repeat_zero_text(um_shift)
                end
                set um_work to um_work + length(um_partial) + length(um_result) + 1
                if um_work > um_limit then
                    give back {ok: no, text: nothing, work: um_work}
                end
                set um_result to CsvInspector.unsigned_add_text(um_result, um_partial)
            end
            set um_shift to um_shift + 1
            set um_li to um_li - 1
        end
        give back {ok: yes, text: CsvInspector.int_text_normalize(um_result), work: um_work + length(um_result)}
    end

    to unsigned_mul_text_checked(um_left, um_right)
        give back CsvInspector.unsigned_mul_text_checked_limited(um_left, um_right, MAX_DECIMAL_WORK)
    end

    to unsigned_mul_text(um_left, um_right)
        // Legacy string-only compatibility wrapper. Production arithmetic uses
        // unsigned_mul_text_checked so budget/overflow failures stay explicit.
        set um_checked to CsvInspector.unsigned_mul_text_checked(um_left, um_right)
        if um_checked.ok is yes then
            give back um_checked.text
        end
        give back "0"
    end

    to unsigned_sub_text(us_left, us_right)
        // Requires left >= right as non-negative decimal integers.
        if CsvInspector.decimal_digits_valid(us_left) is no or CsvInspector.decimal_digits_valid(us_right) is no then
            give back ""
        end
        set us_i to length(us_left) - 1
        set us_j to length(us_right) - 1
        set us_borrow to 0
        set us_digits to []
        while us_i >= 0
            set us_a to CsvInspector.digit_at(us_left, us_i) - us_borrow
            set us_b to 0
            if us_j >= 0 then
                set us_b to CsvInspector.digit_at(us_right, us_j)
            end
            if us_a < us_b then
                set us_a to us_a + 10
                set us_borrow to 1
            else
                set us_borrow to 0
            end
            append("us_digits", to_text(us_a - us_b))
            set us_i to us_i - 1
            set us_j to us_j - 1
        end
        give back CsvInspector.int_text_normalize(text.join(reverse(us_digits), ""))
    end

    to int_text_add(int_left, int_right)
        set ia_checked to CsvInspector.int_text_normalize_checked(int_left)
        set ib_checked to CsvInspector.int_text_normalize_checked(int_right)
        if ia_checked.ok is no or ib_checked.ok is no then
            give back ""
        end
        set ia to ia_checked.text
        set ib to ib_checked.text
        if ia is "0" then
            give back ib
        end
        if ib is "0" then
            give back ia
        end
        set ia_neg to starts_with(ia, "-")
        set ib_neg to starts_with(ib, "-")
        set ia_mag to CsvInspector.int_text_abs(ia)
        set ib_mag to CsvInspector.int_text_abs(ib)
        if ia_neg is ib_neg then
            set ia_sum to CsvInspector.unsigned_add_text(ia_mag, ib_mag)
            if ia_neg is yes then
                give back "-" + ia_sum
            end
            give back ia_sum
        end
        set ia_cmp to CsvInspector.unsigned_compare_text(ia_mag, ib_mag)
        if ia_cmp is 0 then
            give back "0"
        end
        if ia_cmp > 0 then
            set ia_diff to CsvInspector.unsigned_sub_text(ia_mag, ib_mag)
            if ia_neg is yes then
                give back "-" + ia_diff
            end
            give back ia_diff
        end
        set ia_diff to CsvInspector.unsigned_sub_text(ib_mag, ia_mag)
        if ib_neg is yes then
            give back "-" + ia_diff
        end
        give back ia_diff
    end

    to int_text_compare_normalized(ic_left, ic_right)
        if ic_left is ic_right then
            give back 0
        end
        set ic_an to starts_with(ic_left, "-")
        set ic_bn to starts_with(ic_right, "-")
        if ic_an is yes and ic_bn is no then
            give back -1
        end
        if ic_an is no and ic_bn is yes then
            give back 1
        end
        set ic_a to CsvInspector.int_text_abs(ic_left)
        set ic_b to CsvInspector.int_text_abs(ic_right)
        if length(ic_a) < length(ic_b) then
            set ic_mag to -1
        else if length(ic_a) > length(ic_b) then
            set ic_mag to 1
        else if ic_a is ic_b then
            set ic_mag to 0
        else
            set ic_pair to sort([ic_a, ic_b])
            if ic_pair[0] is ic_a then
                set ic_mag to -1
            else
                set ic_mag to 1
            end
        end
        if ic_an is yes then
            give back -ic_mag
        end
        give back ic_mag
    end

    to int_text_compare(int_left, int_right)
        set ic_left_checked to CsvInspector.int_text_normalize_checked(int_left)
        set ic_right_checked to CsvInspector.int_text_normalize_checked(int_right)
        if ic_left_checked.ok is no or ic_right_checked.ok is no then
            give back nothing
        end
        give back CsvInspector.int_text_compare_normalized(ic_left_checked.text, ic_right_checked.text)
    end

    to repeat_zero_text(rz_count)
        // Fail closed on non-finite, fractional, negative, or oversized counts.
        // Doubling builds the padding in O(n) total character work instead of
        // quadratic one-character concatenation.
        if not is_number(rz_count) or CsvInspector.is_finite_number(rz_count) is no then
            give back ""
        end
        if math.floor(rz_count) is not rz_count then
            give back ""
        end
        if rz_count <= 0 then
            give back ""
        end
        if rz_count > MAX_NUMERIC_DIGITS then
            give back ""
        end
        set rz_chunk to "0"
        while length(rz_chunk) < rz_count
            set rz_chunk to rz_chunk + rz_chunk
        end
        if length(rz_chunk) > rz_count then
            set rz_chunk to text.slice(rz_chunk, 0, rz_count)
        end
        give back rz_chunk
    end

    to decimal_digits_valid(dv_text)
        if not is_text(dv_text) then
            give back no
        end
        set dv_i to 0
        while dv_i < length(dv_text)
            if text.index_of("0123456789", text.slice(dv_text, dv_i, 1)) is nothing then
                give back no
            end
            set dv_i to dv_i + 1
        end
        give back yes
    end

    to signed_int_text_valid(si_text)
        if not is_text(si_text) or si_text is "" then
            give back no
        end
        set si_start to 0
        if starts_with(si_text, "-") or starts_with(si_text, "+") then
            set si_start to 1
        end
        if si_start >= length(si_text) then
            give back no
        end
        set si_body to text.slice(si_text, si_start, length(si_text) - si_start)
        give back CsvInspector.decimal_digits_valid(si_body)
    end

    to decimal_parts_valid(dp_parts)
        if not is_record(dp_parts) then
            give back no
        end
        if not is_number(dp_parts.sign) or CsvInspector.is_finite_number(dp_parts.sign) is no then
            give back no
        end
        if math.floor(dp_parts.sign) is not dp_parts.sign then
            give back no
        end
        if dp_parts.sign is not -1 and dp_parts.sign is not 0 and dp_parts.sign is not 1 then
            give back no
        end
        if not is_text(dp_parts.digits) then
            give back no
        end
        if length(dp_parts.digits) > MAX_NUMERIC_DIGITS then
            give back no
        end
        if dp_parts.sign is 0 then
            if dp_parts.digits is not "" then
                give back no
            end
        else
            if dp_parts.digits is "" or CsvInspector.decimal_digits_valid(dp_parts.digits) is no then
                give back no
            end
            // Canonical nonzero records start with the most significant
            // nonzero digit. Rejecting leading zero also rejects zero values
            // carrying a negative/positive sign (negative zero).
            if starts_with(dp_parts.digits, "0") then
                give back no
            end
        end
        if not is_number(dp_parts.exp_num) or CsvInspector.is_finite_number(dp_parts.exp_num) is no then
            give back no
        end
        if math.floor(dp_parts.exp_num) is not dp_parts.exp_num then
            give back no
        end
        if math.abs(dp_parts.exp_num) > 1000000000 then
            give back no
        end
        if not is_text(dp_parts.exp_text) then
            give back no
        end
        if length(dp_parts.exp_text) > 32 or CsvInspector.signed_int_text_valid(dp_parts.exp_text) is no then
            give back no
        end
        if CsvInspector.int_text_compare(dp_parts.exp_text, to_text(dp_parts.exp_num)) is not 0 then
            give back no
        end
        give back yes
    end

    to decimal_parts_add(dpa_left, dpa_right)
        if CsvInspector.decimal_parts_valid(dpa_left) is no or CsvInspector.decimal_parts_valid(dpa_right) is no then
            give back {ok: no}
        end
        if length(dpa_left.digits) > MAX_NUMERIC_DIGITS or length(dpa_right.digits) > MAX_NUMERIC_DIGITS then
            give back {ok: no}
        end
        if dpa_left.sign is 0 then
            give back {ok: yes, sign: dpa_right.sign, digits: dpa_right.digits, exp_num: dpa_right.exp_num, exp_text: dpa_right.exp_text}
        end
        if dpa_right.sign is 0 then
            give back {ok: yes, sign: dpa_left.sign, digits: dpa_left.digits, exp_num: dpa_left.exp_num, exp_text: dpa_left.exp_text}
        end
        if dpa_left.exp_num is nothing or dpa_right.exp_num is nothing then
            give back {ok: no}
        end
        set dpa_sa to dpa_left.exp_num - (length(dpa_left.digits) - 1)
        set dpa_sb to dpa_right.exp_num - (length(dpa_right.digits) - 1)
        set dpa_min to dpa_sa
        if dpa_sb < dpa_min then
            set dpa_min to dpa_sb
        end
        set dpa_da to dpa_sa - dpa_min
        set dpa_db to dpa_sb - dpa_min
        if dpa_da < 0 or dpa_db < 0 or dpa_da > 4096 or dpa_db > 4096 then
            give back {ok: no}
        end
        set dpa_a to dpa_left.digits + CsvInspector.repeat_zero_text(dpa_da)
        set dpa_b to dpa_right.digits + CsvInspector.repeat_zero_text(dpa_db)
        set dpa_sign to 1
        set dpa_mag to ""
        if dpa_left.sign is dpa_right.sign then
            set dpa_sign to dpa_left.sign
            set dpa_mag to CsvInspector.unsigned_add_text(dpa_a, dpa_b)
        else
            set dpa_cmp to CsvInspector.unsigned_compare_text(dpa_a, dpa_b)
            if dpa_cmp is 0 then
                give back {ok: yes, sign: 0, digits: "", exp_num: 0, exp_text: "0"}
            end
            if dpa_cmp > 0 then
                set dpa_sign to dpa_left.sign
                set dpa_mag to CsvInspector.unsigned_sub_text(dpa_a, dpa_b)
            else
                set dpa_sign to dpa_right.sign
                set dpa_mag to CsvInspector.unsigned_sub_text(dpa_b, dpa_a)
            end
        end
        set dpa_mag to CsvInspector.int_text_normalize(dpa_mag)
        if dpa_mag is "0" then
            give back {ok: yes, sign: 0, digits: "", exp_num: 0, exp_text: "0"}
        end
        set dpa_trimmed to CsvInspector.trim_trailing_zeros_text(dpa_mag)
        if dpa_trimmed.ok is no then
            give back {ok: no}
        end
        set dpa_mag to dpa_trimmed.text
        set dpa_min to dpa_min + dpa_trimmed.removed
        set dpa_exp to dpa_min + length(dpa_mag) - 1
        if math.abs(dpa_exp) > 1000000000 then
            give back {ok: no}
        end
        give back {ok: yes, sign: dpa_sign, digits: dpa_mag, exp_num: dpa_exp, exp_text: to_text(dpa_exp)}
    end

    to decimal_parts_to_text(dpt_parts)
        if CsvInspector.decimal_parts_valid(dpt_parts) is no then
            give back nothing
        end
        if dpt_parts.sign is 0 then
            give back "0"
        end
        if dpt_parts.digits is "" then
            give back nothing
        end
        if length(dpt_parts.digits) > MAX_NUMERIC_DIGITS then
            give back nothing
        end
        if dpt_parts.exp_num is nothing then
            give back nothing
        end
        set dpt_scale to dpt_parts.exp_num - (length(dpt_parts.digits) - 1)
        if dpt_scale > 4096 or dpt_scale < -4096 then
            give back nothing
        end
        set dpt_body to ""
        if dpt_scale >= 0 then
            set dpt_body to dpt_parts.digits + CsvInspector.repeat_zero_text(dpt_scale)
        else
            set dpt_pos to length(dpt_parts.digits) + dpt_scale
            if dpt_pos > 0 then
                set dpt_body to text.slice(dpt_parts.digits, 0, dpt_pos) + "." + text.slice(dpt_parts.digits, dpt_pos, length(dpt_parts.digits) - dpt_pos)
            else
                set dpt_body to "0." + CsvInspector.repeat_zero_text(-dpt_pos) + dpt_parts.digits
            end
        end
        if starts_with(dpt_body, ".") then
            set dpt_body to "0" + dpt_body
        end
        if dpt_parts.sign < 0 then
            give back "-" + dpt_body
        end
        give back dpt_body
    end

    to decimal_parts_mul(dpm_left, dpm_right)
        if CsvInspector.decimal_parts_valid(dpm_left) is no or CsvInspector.decimal_parts_valid(dpm_right) is no then
            give back {ok: no}
        end
        if dpm_left.sign is 0 or dpm_right.sign is 0 then
            give back {ok: yes, sign: 0, digits: "", exp_num: 0, exp_text: "0"}
        end
        if dpm_left.exp_num is nothing or dpm_right.exp_num is nothing then
            give back {ok: no}
        end
        if dpm_left.sign is dpm_right.sign then
            set dpm_sign to 1
        else
            set dpm_sign to -1
        end
        set dpm_left_len to length(dpm_left.digits)
        set dpm_right_len to length(dpm_right.digits)
        if dpm_left_len > MAX_NUMERIC_DIGITS or dpm_right_len > MAX_NUMERIC_DIGITS then
            give back {ok: no}
        end
        if dpm_left_len * dpm_right_len > MAX_DECIMAL_WORK then
            give back {ok: no}
        end
        set dpm_mul to CsvInspector.unsigned_mul_text_checked(dpm_left.digits, dpm_right.digits)
        if dpm_mul.ok is no then
            give back {ok: no}
        end
        set dpm_digits to dpm_mul.text
        if not is_text(dpm_digits) or dpm_digits is "" then
            give back {ok: no}
        end
        if dpm_digits is "0" then
            give back {ok: yes, sign: 0, digits: "", exp_num: 0, exp_text: "0"}
        end
        set dpm_exp to dpm_left.exp_num + dpm_right.exp_num + length(dpm_digits) - dpm_left_len - dpm_right_len + 1
        set dpm_trimmed to CsvInspector.trim_trailing_zeros_text(dpm_digits)
        if dpm_trimmed.ok is no then
            give back {ok: no}
        end
        set dpm_digits to dpm_trimmed.text
        if math.abs(dpm_exp) > 1000000000 then
            give back {ok: no}
        end
        give back {ok: yes, sign: dpm_sign, digits: dpm_digits, exp_num: dpm_exp, exp_text: to_text(dpm_exp)}
    end

    to decimal_parts_negate(dpn_parts)
        if CsvInspector.decimal_parts_valid(dpn_parts) is no then
            give back {ok: no}
        end
        if dpn_parts.sign is 0 then
            give back {ok: yes, sign: 0, digits: "", exp_num: 0, exp_text: "0"}
        end
        give back {ok: yes, sign: -dpn_parts.sign, digits: dpn_parts.digits, exp_num: dpn_parts.exp_num, exp_text: dpn_parts.exp_text}
    end

    to decimal_sum_text(values)
        if not is_list(values) or length(values) is 0 then
            give back {ok: no, text: nothing}
        end
        set dsum_acc to {ok: yes, sign: 0, digits: "", exp_num: 0, exp_text: "0"}
        for each dsum_value in values
            set dsum_part to CsvInspector.numeric_parts(dsum_value)
            if dsum_part.ok is no or dsum_part.exp_num is nothing then
                give back {ok: no, text: nothing}
            end
            set dsum_acc to CsvInspector.decimal_parts_add(dsum_acc, dsum_part)
            if dsum_acc.ok is no then
                give back {ok: no, text: nothing}
            end
        end
        set dsum_text to CsvInspector.decimal_parts_to_text(dsum_acc)
        if dsum_text is nothing then
            give back {ok: no, text: nothing}
        end
        give back {ok: yes, text: dsum_text, parts: dsum_acc}
    end

    to decimal_divide_text(div_parts, div_count)
        if CsvInspector.decimal_parts_valid(div_parts) is no then
            give back {ok: no, text: nothing}
        end
        if not is_record(div_parts) then
            give back {ok: no, text: nothing}
        end
        if not is_number(div_parts.sign) then
            give back {ok: no, text: nothing}
        end
        if CsvInspector.is_finite_number(div_parts.sign) is no then
            give back {ok: no, text: nothing}
        end
        if math.floor(div_parts.sign) is not div_parts.sign then
            give back {ok: no, text: nothing}
        end
        if div_parts.sign is not -1 and div_parts.sign is not 0 and div_parts.sign is not 1 then
            give back {ok: no, text: nothing}
        end
        if not is_text(div_parts.digits) then
            give back {ok: no, text: nothing}
        end
        if length(div_parts.digits) > MAX_NUMERIC_DIGITS then
            give back {ok: no, text: nothing}
        end
        if div_parts.sign is not 0 then
            if div_parts.digits is "" then
                give back {ok: no, text: nothing}
            end
            set div_digits_ok to no
            try
                if regex.is_match(div_parts.digits, "\\A[0-9]+\\z") is yes then
                    set div_digits_ok to yes
                end
            catch div_digits_error
                set div_digits_ok to no
            end
            if div_digits_ok is no then
                give back {ok: no, text: nothing}
            end
        end
        if not is_number(div_parts.exp_num) then
            give back {ok: no, text: nothing}
        end
        if CsvInspector.is_finite_number(div_parts.exp_num) is no then
            give back {ok: no, text: nothing}
        end
        if math.floor(div_parts.exp_num) is not div_parts.exp_num then
            give back {ok: no, text: nothing}
        end
        if not is_number(div_count) then
            give back {ok: no, text: nothing}
        end
        if CsvInspector.is_finite_number(div_count) is no then
            give back {ok: no, text: nothing}
        end
        if math.floor(div_count) is not div_count then
            give back {ok: no, text: nothing}
        end
        if div_count <= 0 then
            give back {ok: no, text: nothing}
        end
        // Keep carry*10+digit inside the exact IEEE-754 integer range.
        if div_count > 900719925474099 then
            give back {ok: no, text: nothing}
        end
        if div_parts.sign is 0 then
            give back {ok: yes, text: "0"}
        end
        set div_divisor to div_count
        if div_divisor <= 0 then
            give back {ok: no, text: nothing}
        end
        set div_scale to div_parts.exp_num - (length(div_parts.digits) - 1)
        set div_frac to 18
        if -div_scale > div_frac then
            set div_frac to -div_scale
        end
        if div_scale < -4096 or div_scale > 4096 then
            give back {ok: no, text: nothing}
        end
        if div_frac < 18 or div_frac > 4096 then
            give back {ok: no, text: nothing}
        end
        if div_scale + div_frac < 0 or div_scale + div_frac > 4096 then
            give back {ok: no, text: nothing}
        end
        if length(div_parts.digits) + div_scale + div_frac > 200000 then
            give back {ok: no, text: nothing}
        end
        set div_pad_count to div_scale + div_frac
        set div_pad to CsvInspector.repeat_zero_text(div_pad_count)
        if length(div_pad) is not div_pad_count then
            give back {ok: no, text: nothing}
        end
        set div_work to div_parts.digits + div_pad
        if length(div_work) > 200000 then
            give back {ok: no, text: nothing}
        end
        set div_carry to 0
        set div_digits to []
        set div_i to 0
        while div_i < length(div_work)
            set div_value to div_carry * 10 + CsvInspector.digit_at(div_work, div_i)
            set div_digit to math.floor(div_value / div_divisor)
            set div_carry to div_value - div_digit * div_divisor
            append("div_digits", to_text(div_digit))
            set div_i to div_i + 1
        end
        set div_q to text.join(div_digits, "")
        if length(div_q) <= div_frac then
            set div_prefix_count to div_frac - length(div_q)
            set div_prefix_pad to CsvInspector.repeat_zero_text(div_prefix_count)
            if length(div_prefix_pad) is not div_prefix_count then
                give back {ok: no, text: nothing}
            end
            set div_text to "0." + div_prefix_pad + div_q
        else
            set div_pos to length(div_q) - div_frac
            set div_text to text.slice(div_q, 0, div_pos) + "." + text.slice(div_q, div_pos, length(div_q) - div_pos)
        end
        // Trim the decimal representation with single-pass index scans and
        // one slice each so long quotients stay strictly linear-time.
        set div_bytes to CsvInspector.numeric_ascii_bytes(div_text)
        if not is_list(div_bytes) then
            give back {ok: no, text: nothing}
        end
        set div_end to length(div_bytes)
        while div_end > 0 and div_bytes[div_end - 1] is 48
            set div_end to div_end - 1
        end
        if div_end > 0 and div_bytes[div_end - 1] is 46 then
            set div_end to div_end - 1
        end
        set div_text to text.slice(div_text, 0, div_end)
        if div_text is "" then
            set div_text to "0"
        end
        if not starts_with(div_text, "0.") then
            set div_start to 0
            set div_len to length(div_text)
            while div_start < div_len - 1 and div_bytes[div_start] is 48
                set div_start to div_start + 1
            end
            if div_start > 0 then
                set div_text to text.slice(div_text, div_start, div_len - div_start)
            end
        end
        if div_parts.sign < 0 and div_text is not "0" then
            set div_text to "-" + div_text
        end
        give back {ok: yes, text: div_text}
    end

    to sort_numeric_raws_checked(values)
        if not is_list(values) or length(values) < 2 then
            give back {ok: yes, values: values}
        end
        // Parse each numeric key once and compare digit strings directly, with
        // a width-aware total comparison budget that fails closed.
        set snr_items to []
        for each snr_raw in values
            set snr_parts to CsvInspector.numeric_parts(snr_raw)
            set snr_width to 1
            if snr_parts.ok is yes then
                if length(snr_parts.digits) > snr_width then
                    set snr_width to length(snr_parts.digits)
                end
            else
                set snr_width to length(to_text(snr_raw))
            end
            append("snr_items", {raw: snr_raw, parts: snr_parts, width: snr_width})
        end
        set snr_size to length(snr_items)
        set snr_work to 0
        set snr_width to 1
        while snr_width < snr_size
            set snr_next to []
            set snr_start to 0
            while snr_start < snr_size
                set snr_mid to snr_start + snr_width
                if snr_mid > snr_size then
                    set snr_mid to snr_size
                end
                set snr_stop to snr_start + snr_width * 2
                if snr_stop > snr_size then
                    set snr_stop to snr_size
                end
                set snr_l to snr_start
                set snr_r to snr_mid
                while snr_l < snr_mid and snr_r < snr_stop
                    set snr_left to snr_items[snr_l]
                    set snr_right to snr_items[snr_r]
                    set snr_cost to snr_left.width + snr_right.width + 1
                    set snr_work to snr_work + snr_cost
                    if snr_work > MAX_SORT_WORK then
                        give back {ok: no, values: values}
                    end
                    set snr_cmp to 0
                    if snr_left.parts.ok is yes and snr_right.parts.ok is yes then
                        set snr_cmp to CsvInspector.numeric_parts_compare(snr_left.parts, snr_right.parts)
                    else
                        set snr_cmp to CsvInspector.compare_text(snr_left.raw, snr_right.raw)
                    end
                    if snr_cmp <= 0 then
                        append("snr_next", snr_left)
                        set snr_l to snr_l + 1
                    else
                        append("snr_next", snr_right)
                        set snr_r to snr_r + 1
                    end
                end
                while snr_l < snr_mid
                    append("snr_next", snr_items[snr_l])
                    set snr_l to snr_l + 1
                end
                while snr_r < snr_stop
                    append("snr_next", snr_items[snr_r])
                    set snr_r to snr_r + 1
                end
                set snr_start to snr_stop
            end
            set snr_items to snr_next
            set snr_width to snr_width * 2
        end
        set snr_out to []
        for each snr_item in snr_items
            append("snr_out", snr_item.raw)
        end
        give back {ok: yes, values: snr_out}
    end

    to sort_numeric_raws(values)
        set snr_checked to CsvInspector.sort_numeric_raws_checked(values)
        if snr_checked.ok is yes then
            give back snr_checked.values
        end
        // Fail closed when the exact comparison budget is exhausted instead
        // of silently returning lexicographically misordered values.
        give back []
    end

    to numeric_parts(f18_ci_value)
        set f18_ci_text to ""
        if is_number(f18_ci_value) then
            if CsvInspector.is_finite_number(f18_ci_value) is no then
                give back {ok: no}
            end
            if f18_ci_value is 0 then
                give back {ok: yes, sign: 0, exp: 0, exp_num: 0, exp_text: "0", digits: ""}
            end
            set f18_ci_text to to_text(f18_ci_value)
        else if is_text(f18_ci_value) then
            set f18_ci_text to trim(f18_ci_value)
        else
            give back {ok: no}
        end
        if f18_ci_text is "" then
            give back {ok: no}
        end
        if length(f18_ci_text) > MAX_NUMERIC_TEXT_CHARS then
            give back {ok: no}
        end
        set f18_ci_match to nothing
        try
            set f18_ci_match to regex.match(f18_ci_text, "\\A([+-]?)([0-9]*)([.][0-9]*)?([eE][+-]?[0-9]+)?\\z")
        catch f18_ci_error
            set f18_ci_match to nothing
        end
        if f18_ci_match is nothing then
            give back {ok: no}
        end
        set f18_ci_int to f18_ci_match.groups[2]
        if f18_ci_int is nothing then
            set f18_ci_int to ""
        end
        set f18_ci_frac to ""
        if f18_ci_match.groups[3] is not nothing then
            set f18_ci_frac to f18_ci_match.groups[3]
        end
        if length(f18_ci_frac) > 0 then
            set f18_ci_frac to text.slice(f18_ci_frac, 1, length(f18_ci_frac) - 1)
        end
        set f18_ci_exp_text to "0"
        if f18_ci_match.groups[4] is not nothing then
            set f18_ci_exp_raw to text.slice(f18_ci_match.groups[4], 1, length(f18_ci_match.groups[4]) - 1)
            set f18_ci_exp_text to CsvInspector.int_text_normalize(f18_ci_exp_raw)
        end
        set f18_ci_combined to f18_ci_int + f18_ci_frac
        if length(f18_ci_combined) is 0 or length(f18_ci_combined) > MAX_NUMERIC_DIGITS then
            give back {ok: no}
        end
        set f18_ci_lead to 0
        while f18_ci_lead < length(f18_ci_combined)
            if text.slice(f18_ci_combined, f18_ci_lead, 1) is not "0" then
                break
            end
            set f18_ci_lead to f18_ci_lead + 1
        end
        if f18_ci_lead is length(f18_ci_combined) then
            give back {ok: yes, sign: 0, exp: 0, exp_num: 0, exp_text: "0", digits: ""}
        end
        set f18_ci_digits to text.slice(f18_ci_combined, f18_ci_lead, length(f18_ci_combined) - f18_ci_lead)
        set f18_ci_trimmed to CsvInspector.trim_trailing_zeros_text(f18_ci_digits)
        if f18_ci_trimmed.ok is no then
            give back {ok: no}
        end
        set f18_ci_digits to f18_ci_trimmed.text
        set f18_ci_sign to 1
        if f18_ci_match.groups[1] is "-" then
            set f18_ci_sign to -1
        end
        set f18_ci_offset to length(f18_ci_int) - f18_ci_lead - 1
        set f18_ci_sci_text to CsvInspector.int_text_add(f18_ci_exp_text, to_text(f18_ci_offset))
        set f18_ci_exp_num to nothing
        if length(CsvInspector.int_text_abs(f18_ci_sci_text)) <= 9 then
            try
                set f18_ci_candidate_exp to to_number(f18_ci_sci_text)
                if CsvInspector.is_finite_number(f18_ci_candidate_exp) is yes then
                    set f18_ci_exp_num to f18_ci_candidate_exp
                end
            catch f18_ci_error
                set f18_ci_exp_num to nothing
            end
        end
        give back {ok: yes, sign: f18_ci_sign, exp: f18_ci_exp_num, exp_num: f18_ci_exp_num, exp_text: f18_ci_sci_text, digits: f18_ci_digits}
    end

    to padded_digits(f18_ci_digits, f18_ci_width)
        if not is_text(f18_ci_digits) then
            give back ""
        end
        if not is_number(f18_ci_width) or CsvInspector.is_finite_number(f18_ci_width) is no then
            give back ""
        end
        if math.floor(f18_ci_width) is not f18_ci_width or f18_ci_width < 0 or f18_ci_width > MAX_NUMERIC_DIGITS then
            give back ""
        end
        if length(f18_ci_digits) >= f18_ci_width then
            give back f18_ci_digits
        end
        set f18_ci_pad to CsvInspector.repeat_zero_text(f18_ci_width - length(f18_ci_digits))
        if f18_ci_pad is "" then
            give back ""
        end
        give back f18_ci_digits + f18_ci_pad
    end

    to numeric_parts_compare(f18_ci_left, f18_ci_right)
        if f18_ci_left.sign < f18_ci_right.sign then
            give back -1
        end
        if f18_ci_left.sign > f18_ci_right.sign then
            give back 1
        end
        if f18_ci_left.sign is 0 then
            give back 0
        end
        set f18_ci_exp_cmp to CsvInspector.int_text_compare_normalized(f18_ci_left.exp_text, f18_ci_right.exp_text)
        if f18_ci_exp_cmp < 0 then
            if f18_ci_left.sign > 0 then
                give back -1
            end
            give back 1
        end
        if f18_ci_exp_cmp > 0 then
            if f18_ci_left.sign > 0 then
                give back 1
            end
            give back -1
        end
        // Normalized significant digits compare lexicographically against
        // implicit trailing zeros: no padded allocation is needed. A shorter
        // prefix sorts before a longer extension, matching numeric magnitude
        // because normalized digits never end in zero.
        set f18_ci_a to to_text(f18_ci_left.digits)
        set f18_ci_b to to_text(f18_ci_right.digits)
        if f18_ci_a is f18_ci_b then
            give back 0
        end
        set f18_ci_pair to sort([f18_ci_a, f18_ci_b])
        set f18_ci_mag to 1
        if f18_ci_pair[0] is f18_ci_a then
            set f18_ci_mag to -1
        end
        if f18_ci_left.sign < 0 then
            give back -f18_ci_mag
        end
        give back f18_ci_mag
    end

    to numeric_text_compare(f18_ci_left, f18_ci_right)
        set f18_ci_a to CsvInspector.numeric_parts(f18_ci_left)
        set f18_ci_b to CsvInspector.numeric_parts(f18_ci_right)
        if f18_ci_a.ok is no or f18_ci_b.ok is no then
            give back nothing
        end
        give back CsvInspector.numeric_parts_compare(f18_ci_a, f18_ci_b)
    end

    to cell_equals(f18_actual, f18_ci_wanted)
        set f18_actual_text to to_text(f18_actual)
        set f18_wanted_text to to_text(f18_ci_wanted)
        if f18_actual_text is f18_wanted_text then
            give back yes
        end
        if lowercase(f18_actual_text) is lowercase(f18_wanted_text) then
            give back yes
        end
        set f18_ci_comparison to CsvInspector.numeric_text_compare(f18_actual_text, f18_wanted_text)
        if f18_ci_comparison is not nothing then
            if f18_ci_comparison is 0 then
                give back yes
            end
        end
        give back no
    end

    to compare_values(f19_ci_left, f19_ci_right)
        set f19_ci_a to CsvInspector.numeric_parts(f19_ci_left)
        set f19_ci_b to CsvInspector.numeric_parts(f19_ci_right)
        if f19_ci_a.ok is yes and f19_ci_b.ok is yes then
            give back CsvInspector.numeric_parts_compare(f19_ci_a, f19_ci_b)
        end
        if f19_ci_a.ok is yes then
            give back -1
        end
        if f19_ci_b.ok is yes then
            give back 1
        end
        give back CsvInspector.compare_text(f19_ci_left, f19_ci_right)
    end

    to compare_text(f20_ci_left, f20_ci_right)
        set f20_ci_left_text to lowercase(to_text(f20_ci_left))
        set f20_ci_right_text to lowercase(to_text(f20_ci_right))
        if f20_ci_left_text is f20_ci_right_text then
            give back 0
        end
        set f20_ci_pair to sort([f20_ci_left_text, f20_ci_right_text])
        if f20_ci_pair[0] is f20_ci_left_text then
            give back -1
        end
        give back 1
    end

    to sort_key_for_value(h2_value)
        set h2_text to to_text(h2_value)
        set h2_bytes to CsvInspector.text_byte_length_safe(h2_text)
        give back {text: h2_text, lower: lowercase(h2_text), parts: CsvInspector.numeric_parts(h2_text), bytes: h2_bytes}
    end

    to compare_sort_keys(h2_left, h2_right, h2_descending)
        if h2_left.text is "" and h2_right.text is "" then
            give back 0
        end
        if h2_left.text is "" then
            give back 1
        end
        if h2_right.text is "" then
            give back -1
        end
        set h2_cmp to 0
        if h2_left.parts.ok is yes and h2_right.parts.ok is yes then
            set h2_cmp to CsvInspector.numeric_parts_compare(h2_left.parts, h2_right.parts)
        else if h2_left.parts.ok is yes then
            set h2_cmp to -1
        else if h2_right.parts.ok is yes then
            set h2_cmp to 1
        else if h2_left.lower is not h2_right.lower then
            set h2_pair to sort([h2_left.lower, h2_right.lower])
            if h2_pair[0] is h2_left.lower then
                set h2_cmp to -1
            else
                set h2_cmp to 1
            end
        end
        if h2_descending is yes then
            give back -h2_cmp
        end
        give back h2_cmp
    end

    to sort_rows(f21_ci_table, f21_ci_column, f21_ci_descending)
        if CsvInspector.table_shape_valid(f21_ci_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for sort_rows")
        end
        set f21_ci_index to CsvInspector.column_index(f21_ci_table, f21_ci_column)
        if f21_ci_index is nothing then
            set f21_ci_message to "unknown column: " + CsvInspector.escape_for_terminal(to_text(f21_ci_column))
            give back CsvInspector.table_error_result(f21_ci_table, f21_ci_message)
        end
        set f21_ci_descending_flag to no
        if f21_ci_descending is yes then
            set f21_ci_descending_flag to yes
        end
        set f21_ci_size to length(f21_ci_table.rows)
        if f21_ci_size > MAX_SORT_ROWS then
            give back CsvInspector.table_error_result(f21_ci_table, "sort exceeds row limit")
        end
        set f21_ci_items to []
        set f21_ci_input_bytes to 0
        for each f21_ci_row in f21_ci_table.rows
            set f21_ci_cell_text to to_text(CsvInspector.cell(f21_ci_row, f21_ci_index))
            if length(f21_ci_cell_text) > MAX_SORT_CELL_CHARS then
                give back CsvInspector.table_error_result(f21_ci_table, "sort work budget exceeded")
            end
            // Charge the full source cell width before parsing/normalizing
            // its numeric key so wide-digit inputs are budgeted up front.
            set f21_ci_cell_bytes to CsvInspector.text_byte_length_safe(f21_ci_cell_text)
            if f21_ci_cell_bytes < 0 then
                give back CsvInspector.table_error_result(f21_ci_table, "sort work budget exceeded")
            end
            set f21_ci_input_bytes to f21_ci_input_bytes + f21_ci_cell_bytes + 1
            if f21_ci_input_bytes > MAX_SORT_BYTE_WORK then
                give back CsvInspector.table_error_result(f21_ci_table, "sort work budget exceeded")
            end
            set f21_ci_key to CsvInspector.sort_key_for_value(f21_ci_cell_text)
            if f21_ci_key.bytes is not f21_ci_cell_bytes then
                give back CsvInspector.table_error_result(f21_ci_table, "sort work budget exceeded")
            end
            append("f21_ci_items", {row: f21_ci_row, key: f21_ci_key})
        end
        set f21_ci_work to 0
        set f21_ci_width to 1
        while f21_ci_width < f21_ci_size
            set f21_ci_next_items to []
            set f21_ci_start to 0
            while f21_ci_start < f21_ci_size
                set f21_ci_middle to f21_ci_start + f21_ci_width
                if f21_ci_middle > f21_ci_size then
                    set f21_ci_middle to f21_ci_size
                end
                set f21_ci_stop to f21_ci_start + f21_ci_width * 2
                if f21_ci_stop > f21_ci_size then
                    set f21_ci_stop to f21_ci_size
                end
                set f21_ci_left to f21_ci_start
                set f21_ci_right to f21_ci_middle
                while f21_ci_left < f21_ci_middle and f21_ci_right < f21_ci_stop
                    set f21_ci_left_key to f21_ci_items[f21_ci_left].key
                    set f21_ci_right_key to f21_ci_items[f21_ci_right].key
                    set f21_ci_work to f21_ci_work + f21_ci_left_key.bytes + f21_ci_right_key.bytes + 1
                    if f21_ci_work > MAX_SORT_WORK then
                        give back CsvInspector.table_error_result(f21_ci_table, "sort work budget exceeded")
                    end
                    set f21_ci_order to CsvInspector.compare_sort_keys(f21_ci_left_key, f21_ci_right_key, f21_ci_descending_flag)
                    if f21_ci_order <= 0 then
                        append("f21_ci_next_items", f21_ci_items[f21_ci_left])
                        set f21_ci_left to f21_ci_left + 1
                    else
                        append("f21_ci_next_items", f21_ci_items[f21_ci_right])
                        set f21_ci_right to f21_ci_right + 1
                    end
                end
                while f21_ci_left < f21_ci_middle
                    append("f21_ci_next_items", f21_ci_items[f21_ci_left])
                    set f21_ci_left to f21_ci_left + 1
                end
                while f21_ci_right < f21_ci_stop
                    append("f21_ci_next_items", f21_ci_items[f21_ci_right])
                    set f21_ci_right to f21_ci_right + 1
                end
                set f21_ci_start to f21_ci_stop
            end
            set f21_ci_items to f21_ci_next_items
            set f21_ci_width to f21_ci_width * 2
        end
        set f21_ci_out to []
        for each f21_ci_item in f21_ci_items
            append("f21_ci_out", f21_ci_item.row)
        end
        give back CsvInspector.preserve_table_metadata(f21_ci_table, {headers: f21_ci_table.headers, rows: f21_ci_out})
    end

    to compare_rows_for_sort(f22_left_row, f22_right_row, f22_ci_index, f22_ci_descending)
        set f22_ci_left to CsvInspector.cell(f22_left_row, f22_ci_index)
        set f22_ci_right to CsvInspector.cell(f22_right_row, f22_ci_index)
        if f22_ci_left is "" and f22_ci_right is "" then
            give back 0
        end
        if f22_ci_left is "" then
            give back 1
        end
        if f22_ci_right is "" then
            give back -1
        end
        set f22_ci_comparison to CsvInspector.compare_values(f22_ci_left, f22_ci_right)
        if f22_ci_descending is yes then
            give back -f22_ci_comparison
        end
        give back f22_ci_comparison
    end

    to stats(f23_ci_table)
        set f23_ci_out to []
        if f23_ci_table is nothing or not is_record(f23_ci_table) then
            give back f23_ci_out
        end
        if not is_list(f23_ci_table.headers) or not is_list(f23_ci_table.rows) then
            give back f23_ci_out
        end
        set f23_ci_rows to length(f23_ci_table.rows)
        if f23_ci_rows > MAX_STATS_ROWS then
            give back f23_ci_out
        end
        set f23_ci_headers to length(f23_ci_table.headers)
        if f23_ci_headers > MAX_STATS_COLUMNS then
            give back f23_ci_out
        end
        // Charge validation plus every per-column cell scan before doing any
        // full-table shape validation, so wide tables fail closed up front.
        set f23_ci_cells to 0
        for each f23_ci_check_row in f23_ci_table.rows
            if not is_list(f23_ci_check_row) then
                give back f23_ci_out
            end
            set f23_ci_cells to f23_ci_cells + length(f23_ci_check_row)
            if f23_ci_cells > MAX_STATS_WORK then
                give back f23_ci_out
            end
        end
        set f23_ci_column_cells to f23_ci_rows * f23_ci_headers
        if f23_ci_column_cells < 0 or f23_ci_column_cells > MAX_STATS_WORK then
            give back f23_ci_out
        end
        if f23_ci_cells + f23_ci_column_cells > MAX_STATS_WORK then
            give back f23_ci_out
        end
        if CsvInspector.table_shape_valid(f23_ci_table) is no then
            give back f23_ci_out
        end
        set f23_ci_i to 0
        while f23_ci_i < f23_ci_headers
            set f23_ci_column to CsvInspector.column_stats_validated(f23_ci_table, f23_ci_i)
            if f23_ci_column is nothing then
                give back []
            end
            append("f23_ci_out", f23_ci_column)
            set f23_ci_i to f23_ci_i + 1
        end
        give back f23_ci_out
    end

    to stats_for_column(f24_ci_table, f24_ci_name)
        if f24_ci_table is nothing or not is_record(f24_ci_table) then
            give back nothing
        end
        if not is_list(f24_ci_table.rows) or not is_list(f24_ci_table.headers) then
            give back nothing
        end
        if length(f24_ci_table.rows) > MAX_STATS_ROWS or length(f24_ci_table.headers) > MAX_STATS_COLUMNS then
            give back nothing
        end
        if not is_text(f24_ci_name) then
            give back nothing
        end
        set f24_ci_cells to 0
        for each f24_ci_check_row in f24_ci_table.rows
            if not is_list(f24_ci_check_row) then
                give back nothing
            end
            set f24_ci_cells to f24_ci_cells + length(f24_ci_check_row)
            if f24_ci_cells > MAX_STATS_WORK then
                give back nothing
            end
        end
        if f24_ci_cells + length(f24_ci_table.rows) > MAX_STATS_WORK then
            give back nothing
        end
        if CsvInspector.table_shape_valid(f24_ci_table) is no then
            give back nothing
        end
        set f24_ci_index to CsvInspector.column_index_unchecked(f24_ci_table, f24_ci_name)
        if f24_ci_index is nothing then
            give back nothing
        end
        give back CsvInspector.column_stats_validated(f24_ci_table, f24_ci_index)
    end

    to exact_stat_value(f25_ci_raw, f25_ci_number)
        if f25_ci_number is nothing then
            give back trim(to_text(f25_ci_raw))
        end
        set f25_ci_cmp to CsvInspector.numeric_text_compare(trim(to_text(f25_ci_raw)), to_text(f25_ci_number))
        if f25_ci_cmp is not nothing then
            if f25_ci_cmp is 0 then
                give back f25_ci_number
            end
        end
        give back trim(to_text(f25_ci_raw))
    end

    to exact_stat_numeric(f25_ci_raw)
        set f25_ci_trimmed to trim(to_text(f25_ci_raw))
        set f25_ci_num to CsvInspector.number_or_nothing(f25_ci_trimmed)
        if f25_ci_num is nothing then
            give back nothing
        end
        set f25_ci_cmp to CsvInspector.numeric_text_compare(f25_ci_trimmed, to_text(f25_ci_num))
        if f25_ci_cmp is not nothing then
            if f25_ci_cmp is 0 then
                give back f25_ci_num
            end
        end
        give back f25_ci_trimmed
    end

    to column_stats(f25_ci_table, f25_ci_index)
        if f25_ci_table is nothing or not is_record(f25_ci_table) then
            give back nothing
        end
        if not is_list(f25_ci_table.rows) or not is_list(f25_ci_table.headers) then
            give back nothing
        end
        if length(f25_ci_table.rows) > MAX_STATS_ROWS or length(f25_ci_table.headers) > MAX_STATS_COLUMNS then
            give back nothing
        end
        if not is_number(f25_ci_index) or CsvInspector.is_finite_number(f25_ci_index) is no then
            give back nothing
        end
        if math.floor(f25_ci_index) is not f25_ci_index then
            give back nothing
        end
        if f25_ci_index < 0 or f25_ci_index >= length(f25_ci_table.headers) then
            give back nothing
        end
        set f25_ci_cells to 0
        for each f25_ci_check_row in f25_ci_table.rows
            if not is_list(f25_ci_check_row) then
                give back nothing
            end
            set f25_ci_cells to f25_ci_cells + length(f25_ci_check_row)
            if f25_ci_cells > MAX_STATS_WORK then
                give back nothing
            end
        end
        if f25_ci_cells + length(f25_ci_table.rows) > MAX_STATS_WORK then
            give back nothing
        end
        if CsvInspector.table_shape_valid(f25_ci_table) is no then
            give back nothing
        end
        give back CsvInspector.column_stats_validated(f25_ci_table, f25_ci_index)
    end

    to column_stats_validated(f25_ci_table, f25_ci_index)
        // Internal trusted-shape path: callers validate the table once so
        // multi-column stats do not rescan every row per column.
        if f25_ci_table is nothing or not is_record(f25_ci_table) then
            give back nothing
        end
        if not is_list(f25_ci_table.rows) or not is_list(f25_ci_table.headers) then
            give back nothing
        end
        if length(f25_ci_table.rows) > MAX_STATS_ROWS or length(f25_ci_table.headers) > MAX_STATS_COLUMNS then
            give back nothing
        end
        if f25_ci_index is nothing or f25_ci_index < 0 or f25_ci_index >= length(f25_ci_table.headers) then
            give back nothing
        end
        set f25_ci_present to []
        set f25_ci_numbers to []
        set f25_ci_number_raws to []
        set f25_ci_bytes to 0
        set f25_ci_decimal_work to 0
        set f25_ci_max_digits to 1
        for each f25_row in f25_ci_table.rows
            set f25_ci_value to CsvInspector.cell(f25_row, f25_ci_index)
            set f25_ci_value_text to to_text(f25_ci_value)
            if length(f25_ci_value_text) > MAX_STATS_CELL_CHARS then
                give back nothing
            end
            set f25_ci_value_bytes to CsvInspector.text_byte_length_safe(f25_ci_value_text)
            if f25_ci_value_bytes < 0 then
                give back nothing
            end
            set f25_ci_bytes to f25_ci_bytes + f25_ci_value_bytes + 1
            if f25_ci_bytes > MAX_STATS_WORK then
                give back nothing
            end
            if f25_ci_value is not "" then
                append("f25_ci_present", f25_ci_value)
                set f25_ci_number to CsvInspector.number_or_nothing(f25_ci_value)
                if f25_ci_number is not nothing then
                    set f25_ci_numeric_raw to trim(to_text(f25_ci_value))
                    append("f25_ci_numbers", f25_ci_number)
                    append("f25_ci_number_raws", f25_ci_numeric_raw)
                    // Charge decimal normalization/alignment width up front,
                    // including any long-zero trimming work, before exact
                    // arithmetic can run over many wide values.
                    set f25_ci_width_part to CsvInspector.numeric_parts(f25_ci_numeric_raw)
                    set f25_ci_work_width to 1
                    if f25_ci_width_part.ok is yes then
                        set f25_ci_work_width to length(f25_ci_width_part.digits)
                        if f25_ci_work_width < 1 then
                            set f25_ci_work_width to 1
                        end
                    end
                    if f25_ci_work_width > f25_ci_max_digits then
                        set f25_ci_max_digits to f25_ci_work_width
                    end
                    set f25_ci_decimal_work to f25_ci_decimal_work + f25_ci_max_digits + 8
                    if f25_ci_decimal_work > MAX_STATS_DECIMAL_WORK then
                        give back nothing
                    end
                end
            end
        end
        set f25_ci_counter to collections.counter(f25_ci_present)
        set f25_ci_result to {
            name: f25_ci_table.headers[f25_ci_index],
            count: length(f25_ci_table.rows),
            present: length(f25_ci_present),
            missing: length(f25_ci_table.rows) - length(f25_ci_present),
            numeric: length(f25_ci_numbers),
            distinct: length(f25_ci_counter.counts),
            min: nothing,
            max: nothing,
            sum: nothing,
            mean: nothing,
            median: nothing,
            variance: nothing,
            stddev: nothing,
            top: nothing,
            top_count: 0
        }
        if length(f25_ci_numbers) > 0 then
            set f25_ci_sorted to sort(f25_ci_numbers)
            set f25_ci_sorted_checked to CsvInspector.sort_numeric_raws_checked(f25_ci_number_raws)
            if f25_ci_sorted_checked.ok is no then
                // Fail closed instead of spending unbounded wide-digit work.
                give back nothing
            end
            set f25_ci_sorted_raws to f25_ci_sorted_checked.values
            set f25_ci_min_raw to f25_ci_sorted_raws[0]
            set f25_ci_max_raw to f25_ci_sorted_raws[length(f25_ci_sorted_raws) - 1]
            set f25_ci_result.min to CsvInspector.exact_stat_value(f25_ci_min_raw, CsvInspector.number_or_nothing(f25_ci_min_raw))
            set f25_ci_result.max to CsvInspector.exact_stat_value(f25_ci_max_raw, CsvInspector.number_or_nothing(f25_ci_max_raw))
            set f25_ci_raw_count to length(f25_ci_sorted_raws)
            set f25_ci_mid to floor(f25_ci_raw_count / 2)
            set f25_ci_median_raw to f25_ci_sorted_raws[f25_ci_mid]
            if f25_ci_raw_count mod 2 is 1 then
                set f25_ci_median_exact to f25_ci_median_raw
            else
                set f25_ci_median_pair to CsvInspector.decimal_sum_text([f25_ci_sorted_raws[f25_ci_mid - 1], f25_ci_sorted_raws[f25_ci_mid]])
                set f25_ci_median_exact to nothing
                if f25_ci_median_pair.ok is yes then
                    set f25_ci_median_div to CsvInspector.decimal_divide_text(f25_ci_median_pair.parts, 2)
                    if f25_ci_median_div.ok is yes then
                        set f25_ci_median_exact to f25_ci_median_div.text
                    end
                end
            end
            if f25_ci_median_exact is not nothing then
                set f25_ci_result.median to CsvInspector.exact_stat_value(f25_ci_median_exact, CsvInspector.number_or_nothing(f25_ci_median_exact))
            else
                // Fail closed instead of falling back to lossy float division.
                set f25_ci_result.median to nothing
            end
            // Use exact decimal arithmetic across the full finite range so
            // close large values (for example 1e200 and 1e200 + 1) retain
            // their difference in sum, mean, and variance.
            set f25_ci_exact_sum to CsvInspector.decimal_sum_text(f25_ci_number_raws)
            if f25_ci_exact_sum.ok is yes then
                set f25_ci_result.sum to CsvInspector.exact_stat_numeric(f25_ci_exact_sum.text)
                set f25_ci_exact_mean to CsvInspector.decimal_divide_text(f25_ci_exact_sum.parts, length(f25_ci_number_raws))
                if f25_ci_exact_mean.ok is yes then
                    set f25_ci_result.mean to CsvInspector.exact_stat_numeric(f25_ci_exact_mean.text)
                    set f25_ci_mean_parts to CsvInspector.numeric_parts(f25_ci_exact_mean.text)
                    if f25_ci_mean_parts.ok is yes and f25_ci_mean_parts.exp_num is not nothing then
                        set f25_ci_neg_mean to CsvInspector.decimal_parts_negate(f25_ci_mean_parts)
                        set f25_ci_dev_squares to []
                        set f25_ci_dev_ok to yes
                        for each f25_ci_raw_dev in f25_ci_number_raws
                            set f25_ci_raw_parts to CsvInspector.numeric_parts(f25_ci_raw_dev)
                            if f25_ci_raw_parts.ok is no or f25_ci_raw_parts.exp_num is nothing then
                                set f25_ci_dev_ok to no
                                break
                            end
                            set f25_ci_dev_width to length(f25_ci_raw_parts.digits)
                            if f25_ci_dev_width < 1 then
                                set f25_ci_dev_width to 1
                            end
                            set f25_ci_decimal_work to f25_ci_decimal_work + f25_ci_dev_width * f25_ci_dev_width + f25_ci_dev_width * 4 + 64
                            if f25_ci_decimal_work > MAX_STATS_DECIMAL_WORK then
                                set f25_ci_dev_ok to no
                                break
                            end
                            set f25_ci_dev to CsvInspector.decimal_parts_add(f25_ci_raw_parts, f25_ci_neg_mean)
                            if f25_ci_dev.ok is no then
                                set f25_ci_dev_ok to no
                                break
                            end
                            set f25_ci_sq to CsvInspector.decimal_parts_mul(f25_ci_dev, f25_ci_dev)
                            if f25_ci_sq.ok is no then
                                set f25_ci_dev_ok to no
                                break
                            end
                            set f25_ci_sq_text to CsvInspector.decimal_parts_to_text(f25_ci_sq)
                            if f25_ci_sq_text is nothing then
                                set f25_ci_dev_ok to no
                                break
                            end
                            set f25_ci_decimal_work to f25_ci_decimal_work + length(f25_ci_sq_text) + 8
                            if f25_ci_decimal_work > MAX_STATS_DECIMAL_WORK then
                                set f25_ci_dev_ok to no
                                break
                            end
                            append("f25_ci_dev_squares", f25_ci_sq_text)
                        end
                        if f25_ci_dev_ok is yes then
                            set f25_ci_sq_sum to CsvInspector.decimal_sum_text(f25_ci_dev_squares)
                            if f25_ci_sq_sum.ok is yes then
                                set f25_ci_exact_var to CsvInspector.decimal_divide_text(f25_ci_sq_sum.parts, length(f25_ci_number_raws))
                                if f25_ci_exact_var.ok is yes then
                                    set f25_ci_exact_var_num to CsvInspector.number_or_nothing(f25_ci_exact_var.text)
                                    if f25_ci_exact_var_num is not nothing then
                                        if f25_ci_exact_var_num >= 0 then
                                            set f25_ci_exact_stddev to sqrt(f25_ci_exact_var_num)
                                            if CsvInspector.is_finite_number(f25_ci_exact_stddev) is yes then
                                                set f25_ci_result.variance to CsvInspector.exact_stat_numeric(f25_ci_exact_var.text)
                                                set f25_ci_result.stddev to f25_ci_exact_stddev
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
            // Exact arithmetic is authoritative. If a wide-exponent value
            // cannot be represented by the bounded exact helpers, emit
            // missing statistics rather than a lossy float approximation.
        end
        if length(f25_ci_counter.counts) > 0 then
            set f25_ci_common to collections.most_common(f25_ci_counter)
            set f25_ci_result.top to f25_ci_common[0][0]
            set f25_ci_result.top_count to f25_ci_common[0][1]
        end
        give back f25_ci_result
    end

    to magnitude_of(f26_ci_value)
        if f26_ci_value < 0 then
            give back -f26_ci_value
        end
        give back f26_ci_value
    end

    to number_or_nothing(f27_ci_value)
        if is_number(f27_ci_value) then
            if CsvInspector.is_finite_number(f27_ci_value) is no then
                give back nothing
            end
            give back f27_ci_value
        end
        if is_text(f27_ci_value) is no then
            give back nothing
        end
        set f27_ci_trimmed to trim(f27_ci_value)
        if f27_ci_trimmed is "" then
            give back nothing
        end
        set f27_ci_result to nothing
        try
            set f27_ci_result to to_number(f27_ci_trimmed)
        catch f27_error
            set f27_ci_result to nothing
        end
        if f27_ci_result is not nothing then
            if CsvInspector.is_finite_number(f27_ci_result) is no then
                set f27_ci_result to nothing
            end
        end
        give back f27_ci_result
    end

    to to_number_or(f28_ci_value, f28_fallback)
        set f28_ci_result to CsvInspector.number_or_nothing(f28_ci_value)
        if f28_ci_result is nothing then
            give back f28_fallback
        end
        give back f28_ci_result
    end

    to render(f29_ci_table)
        give back CsvInspector.render_with_width(f29_ci_table, DEFAULT_MAX_WIDTH)
    end

    to render_budget_error(f30_ci_table)
        if f30_ci_table is nothing or not is_record(f30_ci_table) then
            give back "Error: render exceeds cell limit"
        end
        if not is_list(f30_ci_table.headers) or not is_list(f30_ci_table.rows) then
            give back "Error: render exceeds cell limit"
        end
        set f30_ci_headers to length(f30_ci_table.headers)
        set f30_ci_rows to length(f30_ci_table.rows)
        if f30_ci_headers is 0 then
            if f30_ci_rows > MAX_RENDER_CELLS then
                give back "Error: render exceeds cell limit"
            end
        else
            if f30_ci_rows + 1 > MAX_RENDER_CELLS then
                give back "Error: render exceeds cell limit"
            end
            if f30_ci_headers > math.floor(MAX_RENDER_CELLS / (f30_ci_rows + 1)) then
                give back "Error: render exceeds cell limit"
            end
        end
        set f30_ci_bytes to 0
        for each f30_ci_header in f30_ci_table.headers
            if is_list(f30_ci_header) is no and is_record(f30_ci_header) is no then
                set f30_ci_text to to_text(f30_ci_header)
                if length(f30_ci_text) > MAX_RENDER_CELL_CHARS then
                    give back "Error: render exceeds cell limit"
                end
                set f30_ci_text_bytes to CsvInspector.text_byte_length_safe(f30_ci_text)
                if f30_ci_text_bytes < 0 then
                    give back "Error: render exceeds byte limit"
                end
                set f30_ci_bytes to f30_ci_bytes + f30_ci_text_bytes + 1
                if f30_ci_bytes > MAX_RENDER_BYTES then
                    give back "Error: render exceeds byte limit"
                end
            end
        end
        for each f30_ci_row in f30_ci_table.rows
            if is_list(f30_ci_row) is yes then
                for each f30_ci_cell in f30_ci_row
                    if is_list(f30_ci_cell) is no and is_record(f30_ci_cell) is no then
                        set f30_ci_text to to_text(f30_ci_cell)
                        if length(f30_ci_text) > MAX_RENDER_CELL_CHARS then
                            give back "Error: render exceeds cell limit"
                        end
                        set f30_ci_text_bytes to CsvInspector.text_byte_length_safe(f30_ci_text)
                        if f30_ci_text_bytes < 0 then
                            give back "Error: render exceeds byte limit"
                        end
                        set f30_ci_bytes to f30_ci_bytes + f30_ci_text_bytes + 1
                        if f30_ci_bytes > MAX_RENDER_BYTES then
                            give back "Error: render exceeds byte limit"
                        end
                    end
                end
            end
        end
        if CsvInspector.json_budget({headers: f30_ci_table.headers, rows: f30_ci_table.rows}, 0) < 0 then
            give back "Error: render exceeds cell limit"
        end
        give back ""
    end

    to render_within_budget(f30_ci_table)
        if CsvInspector.render_budget_error(f30_ci_table) is "" then
            give back yes
        end
        give back no
    end

    to render_with_width(f30_ci_table, f30_max_width)
        set f30_ci_budget_error to CsvInspector.render_budget_error(f30_ci_table)
        if f30_ci_budget_error is not "" then
            give back f30_ci_budget_error
        end
        set f30_ci_number to CsvInspector.number_or_nothing(f30_max_width)
        if f30_ci_number is nothing then
            set f30_ci_number to DEFAULT_MAX_WIDTH
        end
        set f30_ci_limit to math.floor(f30_ci_number)
        if f30_ci_limit < 4 then
            set f30_ci_limit to 4
        end
        if f30_ci_limit > MAX_RENDER_WIDTH then
            set f30_ci_limit to MAX_RENDER_WIDTH
        end
        set f30_ci_widths to CsvInspector.column_widths(f30_ci_table, f30_ci_limit)
        set f30_ci_lines to []
        set f30_ci_header_cells to []
        set f30_ci_i to 0
        while f30_ci_i < length(f30_ci_table.headers)
            append("f30_ci_header_cells", CsvInspector.pad_cell(f30_ci_table.headers[f30_ci_i], f30_ci_widths[f30_ci_i]))
            set f30_ci_i to f30_ci_i + 1
        end
        append("f30_ci_lines", text.join(f30_ci_header_cells, " | "))
        set f30_ci_separator_cells to []
        for each f30_ci_width in f30_ci_widths
            append("f30_ci_separator_cells", CsvInspector.repeat_text("-", f30_ci_width))
        end
        append("f30_ci_lines", text.join(f30_ci_separator_cells, "-+-"))
        if length(f30_ci_table.rows) is 0 then
            append("f30_ci_lines", "(no rows)")
        else
            for each f30_row in f30_ci_table.rows
                set f30_ci_cells to []
                set f30_ci_column to 0
                while f30_ci_column < length(f30_ci_table.headers)
                    append("f30_ci_cells", CsvInspector.pad_cell(CsvInspector.cell(f30_row, f30_ci_column), f30_ci_widths[f30_ci_column]))
                    set f30_ci_column to f30_ci_column + 1
                end
                append("f30_ci_lines", text.join(f30_ci_cells, " | "))
            end
        end
        give back text.join(f30_ci_lines, "\n")
    end

    to column_widths(f31_ci_table, f31_ci_limit)
        if CsvInspector.render_within_budget(f31_ci_table) is no then
            give back []
        end
        set f31_ci_widths to []
        set f31_ci_i to 0
        while f31_ci_i < length(f31_ci_table.headers)
            set f31_ci_width to CsvInspector.display_width(CsvInspector.display_cell(f31_ci_table.headers[f31_ci_i]))
            if f31_ci_width > f31_ci_limit then
                set f31_ci_width to f31_ci_limit
            end
            for each f31_row in f31_ci_table.rows
                set f31_ci_cell_width to CsvInspector.display_width(CsvInspector.display_cell(CsvInspector.cell(f31_row, f31_ci_i)))
                if f31_ci_cell_width > f31_ci_width then
                    set f31_ci_width to f31_ci_cell_width
                end
            end
            if f31_ci_width > f31_ci_limit then
                set f31_ci_width to f31_ci_limit
            end
            append("f31_ci_widths", f31_ci_width)
            set f31_ci_i to f31_ci_i + 1
        end
        give back f31_ci_widths
    end

    to display_cell(f32_ci_value)
        set f32_ci_out to CsvInspector.sanitize_control_text(to_text(f32_ci_value))
        set f32_ci_out to text.replace(f32_ci_out, "\r", " ")
        set f32_ci_out to text.replace(f32_ci_out, "\n", " ")
        set f32_ci_out to text.replace(f32_ci_out, "\t", " ")
        give back f32_ci_out
    end

    to escape_for_terminal(f32_ci_value)
        give back CsvInspector.sanitize_control_text(to_text(f32_ci_value))
    end

    to sanitize_control_text(f32_ci_text)
        give back CsvInspector.sanitize_text_model(f32_ci_text, no)
    end

    to sanitize_structured_text(f32_ci_text)
        give back CsvInspector.sanitize_text_model(f32_ci_text, yes)
    end

    to utf8_bytes_codepoint(ubc_bytes, ubc_index, ubc_width)
        set ubc_b0 to ubc_bytes[ubc_index]
        if ubc_width is 2 then
            give back (ubc_b0 - 192) * 64 + (ubc_bytes[ubc_index + 1] - 128)
        end
        if ubc_width is 3 then
            give back (ubc_b0 - 224) * 4096 + (ubc_bytes[ubc_index + 1] - 128) * 64 + (ubc_bytes[ubc_index + 2] - 128)
        end
        if ubc_width is 4 then
            give back (ubc_b0 - 240) * 262144 + (ubc_bytes[ubc_index + 1] - 128) * 4096 + (ubc_bytes[ubc_index + 2] - 128) * 64 + (ubc_bytes[ubc_index + 3] - 128)
        end
        give back ubc_b0
    end

    to sanitize_text_model(f32_ci_text, f32_ci_keep_layout)
        set f32_ci_input to f32_ci_text
        if is_text(f32_ci_input) is no then
            set f32_ci_input to ""
            try
                set f32_ci_input to to_text(f32_ci_text)
            catch f32_ci_convert_error
                give back ""
            end
        end
        if CsvInspector.text_strict_utf8_valid(f32_ci_input) is no then
            give back ""
        end
        if length(f32_ci_input) > MAX_SANITIZE_BYTES then
            give back "[unsafe text exceeds limit]"
        end
        set f32_ci_bytes to nothing
        try
            set f32_ci_bytes to bytes.from_text(f32_ci_input)
        catch f32_ci_bytes_error
            give back ""
        end
        if f32_ci_bytes is nothing then
            give back ""
        end
        set f32_ci_length to length(f32_ci_bytes)
        if f32_ci_length > MAX_SANITIZE_BYTES then
            give back "[unsafe text exceeds limit]"
        end
        try
            // Strict absolute anchors: a trailing newline or multiline value
            // must never take the printable-ASCII fast path.
            if regex.is_match(f32_ci_input, "\\A[\\u0020-\\u007E]*\\z") is yes then
                give back f32_ci_input
            end
        catch error
            set f32_ci_regex_problem to nothing
        end
        set f32_ci_chunks to []
        set f32_ci_out to []
        set f32_ci_index to 0
        while f32_ci_index < f32_ci_length
            set f32_ci_byte to f32_ci_bytes[f32_ci_index]
            set f32_ci_width to 1
            set f32_ci_keep to yes
            set f32_ci_replace to no
            set f32_ci_valid to yes
            if f32_ci_byte < 32 then
                if f32_ci_keep_layout is yes and (f32_ci_byte is 9 or f32_ci_byte is 10 or f32_ci_byte is 13) then
                    set f32_ci_keep to yes
                else
                    set f32_ci_replace to yes
                end
            else if f32_ci_byte is 127 then
                set f32_ci_keep to no
            else if f32_ci_byte < 128 then
                set f32_ci_keep to yes
            else
                if f32_ci_byte >= 194 and f32_ci_byte <= 223 then
                    set f32_ci_width to 2
                else if f32_ci_byte >= 224 and f32_ci_byte <= 239 then
                    set f32_ci_width to 3
                else if f32_ci_byte >= 240 and f32_ci_byte <= 244 then
                    set f32_ci_width to 4
                else
                    set f32_ci_valid to no
                end
                if f32_ci_valid is yes and f32_ci_index + f32_ci_width > f32_ci_length then
                    set f32_ci_valid to no
                end
                if f32_ci_valid is yes and f32_ci_width is 2 then
                    set f32_ci_c1 to f32_ci_bytes[f32_ci_index + 1]
                    if f32_ci_c1 < 128 or f32_ci_c1 > 191 then
                        set f32_ci_valid to no
                    else if f32_ci_byte is 194 and f32_ci_c1 >= 128 and f32_ci_c1 <= 159 then
                        set f32_ci_keep to no
                    else if f32_ci_byte is 216 and f32_ci_c1 is 156 then
                        set f32_ci_keep to no
                    else if f32_ci_byte is 205 and f32_ci_c1 is 143 then
                        set f32_ci_keep to no
                    end
                end
                if f32_ci_valid is yes and f32_ci_width is 3 then
                    set f32_ci_c1 to f32_ci_bytes[f32_ci_index + 1]
                    set f32_ci_c2 to f32_ci_bytes[f32_ci_index + 2]
                    if f32_ci_c1 < 128 or f32_ci_c1 > 191 or f32_ci_c2 < 128 or f32_ci_c2 > 191 then
                        set f32_ci_valid to no
                    else if f32_ci_byte is 224 and f32_ci_c1 < 160 then
                        set f32_ci_valid to no
                    else if f32_ci_byte is 237 and f32_ci_c1 > 159 then
                        set f32_ci_valid to no
                    else if f32_ci_byte is 226 and CsvInspector.is_bidi_or_separator(f32_ci_c1, f32_ci_c2) is yes then
                        set f32_ci_keep to no
                    else if f32_ci_byte is 239 and f32_ci_c1 is 191 and f32_ci_c2 >= 185 and f32_ci_c2 <= 187 then
                        set f32_ci_keep to no
                    else if f32_ci_byte is 225 and f32_ci_c1 is 160 and f32_ci_c2 >= 139 and f32_ci_c2 <= 143 then
                        set f32_ci_keep to no
                    else if f32_ci_byte is 239 and f32_ci_c1 is 187 and f32_ci_c2 is 191 then
                        set f32_ci_keep to no
                    end
                end
                if f32_ci_valid is yes and f32_ci_width is 4 then
                    set f32_ci_c1 to f32_ci_bytes[f32_ci_index + 1]
                    set f32_ci_c2 to f32_ci_bytes[f32_ci_index + 2]
                    set f32_ci_c3 to f32_ci_bytes[f32_ci_index + 3]
                    if f32_ci_c1 < 128 or f32_ci_c1 > 191 or f32_ci_c2 < 128 or f32_ci_c2 > 191 or f32_ci_c3 < 128 or f32_ci_c3 > 191 then
                        set f32_ci_valid to no
                    else if f32_ci_byte is 240 and f32_ci_c1 < 144 then
                        set f32_ci_valid to no
                    else if f32_ci_byte is 244 and f32_ci_c1 > 143 then
                        set f32_ci_valid to no
                    else if f32_ci_byte is 243 and f32_ci_c1 is 160 and f32_ci_c2 >= 128 and f32_ci_c2 <= 129 then
                        set f32_ci_keep to no
                    else if f32_ci_byte is 240 and f32_ci_c1 is 157 and f32_ci_c2 is 133 and f32_ci_c3 >= 179 and f32_ci_c3 <= 186 then
                        set f32_ci_keep to no
                    end
                end
                if f32_ci_valid is yes and f32_ci_width > 1 then
                    set f32_ci_code to CsvInspector.utf8_bytes_codepoint(f32_ci_bytes, f32_ci_index, f32_ci_width)
                    if CsvInspector.code_in_sorted_ranges(f32_ci_code, UNICODE_ZERO_WIDTH_RANGES) is yes then
                        set f32_ci_keep to no
                    end
                end
                if f32_ci_valid is no then
                    set f32_ci_keep to no
                    set f32_ci_width to 1
                end
            end
            if f32_ci_replace is yes then
                append("f32_ci_out", 32)
                if length(f32_ci_out) >= 4096 then
                    append("f32_ci_chunks", bytes.text(f32_ci_out))
                    set f32_ci_out to []
                end
                set f32_ci_index to f32_ci_index + 1
            else
                if f32_ci_keep is yes then
                    set f32_ci_j to 0
                    while f32_ci_j < f32_ci_width
                        append("f32_ci_out", f32_ci_bytes[f32_ci_index + f32_ci_j])
                        if length(f32_ci_out) >= 4096 then
                            append("f32_ci_chunks", bytes.text(f32_ci_out))
                            set f32_ci_out to []
                        end
                        set f32_ci_j to f32_ci_j + 1
                    end
                end
                set f32_ci_index to f32_ci_index + f32_ci_width
            end
        end
        if length(f32_ci_out) > 0 then
            append("f32_ci_chunks", bytes.text(f32_ci_out))
        end
        give back text.join(f32_ci_chunks, "")
    end

    to is_bidi_or_separator(f32_ci_second, f32_ci_third)
        if f32_ci_second is 128 then
            if f32_ci_third >= 139 and f32_ci_third <= 143 then
                give back yes
            end
            if f32_ci_third >= 168 and f32_ci_third <= 174 then
                give back yes
            end
        end
        if f32_ci_second is 129 then
            if f32_ci_third >= 160 and f32_ci_third <= 175 then
                give back yes
            end
        end
        give back no
    end

    to unicode_zero_width_ranges()
        give back UNICODE_ZERO_WIDTH_RANGES
    end

    to unicode_formula_ignorable_extra_ranges()
        give back UNICODE_FORMULA_IGNORABLE_EXTRA_RANGES
    end

    to code_in_sorted_ranges(csr_code, csr_ranges)
        if not is_list(csr_ranges) then
            give back no
        end
        set csr_low to 0
        set csr_high to length(csr_ranges) - 1
        while csr_low <= csr_high
            set csr_mid to math.floor((csr_low + csr_high) / 2)
            set csr_range to csr_ranges[csr_mid]
            if is_list(csr_range) and length(csr_range) >= 2 then
                if csr_code < csr_range[0] then
                    set csr_high to csr_mid - 1
                else if csr_code > csr_range[1] then
                    set csr_low to csr_mid + 1
                else
                    give back yes
                end
            else
                set csr_high to csr_mid - 1
            end
        end
        give back no
    end

    to is_regional_indicator_code(ric_code)
        if ric_code is nothing then
            give back no
        end
        if ric_code >= 127462 and ric_code <= 127487 then
            give back yes
        end
        give back no
    end

    to is_emoji_modifier_code(emc_code)
        if emc_code is nothing then
            give back no
        end
        if emc_code >= 127995 and emc_code <= 127999 then
            give back yes
        end
        give back no
    end

    to char_display_width(cdw_char)
        set cdw_code to CsvInspector.char_codepoint(cdw_char)
        if cdw_code is nothing then
            give back 1
        end
        if cdw_code < 32 or (cdw_code >= 127 and cdw_code < 160) then
            give back 0
        end
        if CsvInspector.code_in_sorted_ranges(cdw_code, UNICODE_ZERO_WIDTH_RANGES) is yes then
            give back 0
        end
        if CsvInspector.is_emoji_modifier_code(cdw_code) is yes then
            give back 0
        end
        if CsvInspector.code_in_sorted_ranges(cdw_code, UNICODE_WIDE_RANGES) is yes then
            give back 2
        end
        give back 1
    end

    to next_grapheme_cluster(ngc_value, ngc_start)
        set ngc_len to length(ngc_value)
        if ngc_start >= ngc_len then
            give back {cluster: "", next: ngc_start, width: 0}
        end
        set ngc_char to text.slice(ngc_value, ngc_start, 1)
        set ngc_code to CsvInspector.char_codepoint(ngc_char)
        set ngc_width to CsvInspector.char_display_width(ngc_char)
        set ngc_end to ngc_start + 1
        if CsvInspector.is_regional_indicator_code(ngc_code) is yes and ngc_end < ngc_len then
            set ngc_next_code to CsvInspector.char_codepoint(text.slice(ngc_value, ngc_end, 1))
            if CsvInspector.is_regional_indicator_code(ngc_next_code) is yes then
                set ngc_end to ngc_end + 1
            end
        end
        while ngc_end < ngc_len
            set ngc_next to text.slice(ngc_value, ngc_end, 1)
            set ngc_next_code to CsvInspector.char_codepoint(ngc_next)
            if ngc_next_code is 8205 then
                set ngc_end to ngc_end + 1
                if ngc_end < ngc_len then
                    set ngc_end to ngc_end + 1
                end
            else if CsvInspector.char_display_width(ngc_next) is 0 or CsvInspector.is_emoji_modifier_code(ngc_next_code) is yes then
                set ngc_end to ngc_end + 1
            else
                break
            end
        end
        give back {cluster: text.slice(ngc_value, ngc_start, ngc_end - ngc_start), next: ngc_end, width: ngc_width}
    end

    to display_width(dsw_value)
        if dsw_value is nothing then
            give back 0
        end
        set dsw_text to to_text(dsw_value)
        set dsw_total to 0
        set dsw_index to 0
        while dsw_index < length(dsw_text)
            set dsw_cluster to CsvInspector.next_grapheme_cluster(dsw_text, dsw_index)
            set dsw_total to dsw_total + dsw_cluster.width
            set dsw_index to dsw_cluster.next
        end
        give back dsw_total
    end

    to fit_display_width(fdw_value, fdw_limit)
        if fdw_limit <= 0 then
            give back ""
        end
        set fdw_text to to_text(fdw_value)
        set fdw_parts to []
        set fdw_used to 0
        set fdw_index to 0
        while fdw_index < length(fdw_text)
            set fdw_cluster to CsvInspector.next_grapheme_cluster(fdw_text, fdw_index)
            if fdw_cluster.width > 0 and fdw_used + fdw_cluster.width > fdw_limit then
                break
            end
            append("fdw_parts", fdw_cluster.cluster)
            set fdw_used to fdw_used + fdw_cluster.width
            set fdw_index to fdw_cluster.next
        end
        give back text.join(fdw_parts, "")
    end

    to truncate_text(f34_ci_value, f34_ci_width)
        set f34_ci_limit to math.floor(CsvInspector.to_number_or(f34_ci_width, 0))
        if f34_ci_limit <= 0 then
            give back ""
        end
        set f34_ci_text to to_text(f34_ci_value)
        if CsvInspector.display_width(f34_ci_text) <= f34_ci_limit then
            give back f34_ci_text
        end
        if f34_ci_limit <= 3 then
            give back CsvInspector.fit_display_width(f34_ci_text, f34_ci_limit)
        end
        give back CsvInspector.fit_display_width(f34_ci_text, f34_ci_limit - 3) + "..."
    end

    to pad_cell(f33_ci_value, f33_ci_width)
        set f33_ci_limit to math.floor(CsvInspector.to_number_or(f33_ci_width, 0))
        if f33_ci_limit < 0 then
            set f33_ci_limit to 0
        end
        if f33_ci_limit > MAX_RENDER_WIDTH then
            set f33_ci_limit to MAX_RENDER_WIDTH
        end
        set f33_ci_cell to CsvInspector.truncate_text(CsvInspector.display_cell(f33_ci_value), f33_ci_limit)
        set f33_ci_used to CsvInspector.display_width(f33_ci_cell)
        if f33_ci_used < f33_ci_limit then
            set f33_ci_cell to f33_ci_cell + CsvInspector.repeat_text(" ", f33_ci_limit - f33_ci_used)
        end
        give back f33_ci_cell
    end

    to repeat_text(f35_ci_value, f35_ci_count)
        if not is_text(f35_ci_value) then
            give back ""
        end
        if f35_ci_value is "" then
            give back ""
        end
        if not is_number(f35_ci_count) then
            give back ""
        end
        if CsvInspector.is_finite_number(f35_ci_count) is no then
            give back ""
        end
        if f35_ci_count < 0 or math.floor(f35_ci_count) is not f35_ci_count then
            give back ""
        end
        if f35_ci_count is 0 then
            give back ""
        end
        if f35_ci_count > MAX_REPEAT_COUNT then
            give back ""
        end
        set f35_ci_value_bytes to CsvInspector.text_byte_length_safe(f35_ci_value)
        if f35_ci_value_bytes < 0 then
            set f35_ci_value_bytes to MAX_SELECT_BYTES + 1
        end
        if f35_ci_value_bytes > MAX_RENDER_BYTES then
            give back ""
        end
        if f35_ci_count * f35_ci_value_bytes > MAX_RENDER_BYTES then
            give back ""
        end
        set f35_ci_parts to []
        set f35_ci_i to 0
        while f35_ci_i < f35_ci_count
            append("f35_ci_parts", f35_ci_value)
            set f35_ci_i to f35_ci_i + 1
        end
        give back text.join(f35_ci_parts, "")
    end

    to render_stats(f36_ci_table)
        set f36_ci_headers to ["column", "count", "present", "missing", "numeric", "distinct", "min", "max", "mean", "median", "stddev", "top"]
        set f36_ci_rows to []
        for each f36_stat in CsvInspector.stats(f36_ci_table)
            append("f36_ci_rows", [
                f36_stat.name,
                to_text(f36_stat.count),
                to_text(f36_stat.present),
                to_text(f36_stat.missing),
                to_text(f36_stat.numeric),
                to_text(f36_stat.distinct),
                CsvInspector.stat_text(f36_stat.min),
                CsvInspector.stat_text(f36_stat.max),
                CsvInspector.stat_text(f36_stat.mean),
                CsvInspector.stat_text(f36_stat.median),
                CsvInspector.stat_text(f36_stat.stddev),
                CsvInspector.stat_text(f36_stat.top)
            ])
        end
        give back CsvInspector.render_with_width({headers: f36_ci_headers, rows: f36_ci_rows}, 18)
    end

    to stat_text(f37_ci_value)
        if f37_ci_value is nothing then
            give back "-"
        end
        if is_number(f37_ci_value) then
            give back CsvInspector.format_number(f37_ci_value)
        end
        give back to_text(f37_ci_value)
    end

    to format_number(f38_ci_value)
        if CsvInspector.magnitude_of(f38_ci_value) > 1e150 then
            give back to_text(f38_ci_value)
        end
        set f38_ci_rounded to round(f38_ci_value * 10000) / 10000
        give back to_text(f38_ci_rounded)
    end

    to inspect_text(f39_text, f39_ci_options)
        set f39_ci_opts to f39_ci_options
        if f39_ci_opts is nothing then
            set f39_ci_opts to {}
        else if not is_record(f39_ci_opts) then
            set f39_ci_opts to {}
        end
        set f39_ci_parsed to CsvInspector.parse_with_options(f39_text, f39_ci_opts)
        set f39_ci_table to CsvInspector.transform_table(f39_ci_parsed, f39_ci_opts)
        if f39_ci_table is not nothing and is_record(f39_ci_table) then
            if f39_ci_table.ok is no then
                give back "Error: " + CsvInspector.escape_for_terminal(to_text(f39_ci_table.message))
            end
        end
        give back CsvInspector.render_output(f39_ci_table, f39_ci_opts)
    end

    to inspect_file(f40_path, f40_ci_options)
        set f40_ci_read to CsvInspector.read_text_bounded(f40_path, MAX_INPUT_BYTES)
        if f40_ci_read.ok is no then
            give back "Error: cannot read " + CsvInspector.escape_for_terminal(f40_path) + ": " + CsvInspector.escape_for_terminal(f40_ci_read.message)
        end
        give back CsvInspector.inspect_text(f40_ci_read.text, f40_ci_options)
    end

    to usage()
        set f41_ci_lines to [
            "Usage: rb run src/main.rb <file.csv> [options]",
            "  --columns a,b        show only these columns",
            "  --filter col op val  keep rows matching a column filter",
            "  --sort col           sort rows by a column",
            "  --desc               sort descending",
            "  --asc                sort ascending",
            "  --limit n            show at most n rows",
            "  --stats              print a stats summary",
            "  --max-width n        cap each rendered column width",
            "  --delimiter c        auto, comma, tab, semicolon, pipe or a character",
            "  --no-header          treat the first row as data",
            "  --output text|json|csv  choose the output format",
            "  --count              print only the number of rows",
            "  --errors             print parse errors",
            "  --unique col         keep the first row for each value in col",
            "  --offset n           skip the first n rows after sorting",
            "  --strict             fail when a row has the wrong field count",
            "  --save FILE          write a checksummed snapshot",
            "  --load FILE          read a checksummed snapshot",
            "  --allow-unkeyed-snapshot  explicitly allow unauthenticated checksum-only snapshots",
            "  --lock FILE          lock file used while saving",
            "  --no-lock            skip the cooperative save lock",
            "  --lock-timeout s     wait up to s seconds for the save lock",
            "  --lock-poll s        seconds between save lock attempts",
            "  --no-backup          keep the existing .bak instead of rotating it",
            "  --no-recover         do not fall back to .bak or quarantine a corrupt snapshot",
            "  --sanitize-csv       prefix spreadsheet formula cells on CSV export (default)",
            "  --no-sanitize-csv    export CSV cells exactly as parsed",
            "  --version            print the version",
            "  --help               show this help"
        ]
        give back text.join(f41_ci_lines, "\n")
    end

    to parse_arguments(f42_arguments)
        set f42_arguments to CsvInspector.normalize_cli_arguments(f42_arguments)
        set f42_ci_result to {path: nothing, options: nothing, error: nothing}
        set f42_ci_options to {filters: [], delimiter: nothing, has_header: yes, output: "text", count_only: no, errors_only: no, unique_column: nothing, offset: 0, snapshot_save: nothing, snapshot_load: nothing, allow_unkeyed_snapshot: no, lock_path: nothing, use_lock: yes, lock_timeout: 0, lock_poll: 0.05, no_backup: no, recover: yes, strict: no, show_stats: no, max_width: nothing, limit: nothing, columns: nothing, sort_column: nothing, descending: nothing, filter_column: nothing, filter_operator: nothing, filter_value: nothing, sanitize_csv: yes}
        if length(f42_arguments) is 0 then
            set f42_ci_result.error to "No CSV file given."
            give back f42_ci_result
        end
        set f42_ci_first to f42_arguments[0]
        if f42_ci_first is "--help" or f42_ci_first is "-h" then
            set f42_ci_result.error to "help"
            give back f42_ci_result
        end
        if f42_ci_first is "--version" or f42_ci_first is "-V" then
            set f42_ci_result.error to "version"
            give back f42_ci_result
        end
        set f42_ci_filters to []
        set f42_ci_i to 1
        if f42_ci_first is "--" then
            if length(f42_arguments) < 2 then
                set f42_ci_result.error to "No CSV file given."
                give back f42_ci_result
            end
            set f42_ci_result.path to f42_arguments[1]
            set f42_ci_i to 2
        else if starts_with(f42_ci_first, "-") then
            set f42_ci_i to 0
        else
            set f42_ci_result.path to f42_ci_first
        end
        while f42_ci_i < length(f42_arguments)
            set f42_ci_argument to f42_arguments[f42_ci_i]
            if f42_ci_argument is "--filter" then
                if f42_ci_i + 3 >= length(f42_arguments) then
                    set f42_ci_result.error to "--filter needs a column, an operator and a value."
                    give back f42_ci_result
                end
                append("f42_ci_filters", {column: f42_arguments[f42_ci_i + 1], operator: f42_arguments[f42_ci_i + 2], value: f42_arguments[f42_ci_i + 3]})
                set f42_ci_i to f42_ci_i + 4
            else if f42_ci_argument is "--sort" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--sort needs a column."
                    give back f42_ci_result
                end
                set f42_ci_options.sort_column to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--desc" then
                set f42_ci_options.descending to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--asc" then
                set f42_ci_options.descending to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--columns" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--columns needs a comma separated list."
                    give back f42_ci_result
                end
                set f42_ci_options.columns to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--limit" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--limit needs a number."
                    give back f42_ci_result
                end
                set f42_ci_number to CsvInspector.number_or_nothing(f42_arguments[f42_ci_i + 1])
                if f42_ci_number is nothing then
                    set f42_ci_result.error to "--limit must be a number."
                    give back f42_ci_result
                end
                if math.floor(f42_ci_number) is not f42_ci_number then
                    set f42_ci_result.error to "--limit must be an integer."
                    give back f42_ci_result
                end
                if f42_ci_number < 0 then
                    set f42_ci_result.error to "--limit must not be negative."
                    give back f42_ci_result
                end
                set f42_ci_options.limit to f42_ci_number
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--stats" then
                set f42_ci_options.show_stats to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--max-width" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--max-width needs a number."
                    give back f42_ci_result
                end
                set f42_ci_number to CsvInspector.number_or_nothing(f42_arguments[f42_ci_i + 1])
                if f42_ci_number is nothing then
                    set f42_ci_result.error to "--max-width must be a number."
                    give back f42_ci_result
                end
                if math.floor(f42_ci_number) is not f42_ci_number then
                    set f42_ci_result.error to "--max-width must be an integer."
                    give back f42_ci_result
                end
                set f42_ci_width to math.floor(f42_ci_number)
                if f42_ci_width < 4 then
                    set f42_ci_width to 4
                end
                if f42_ci_width > MAX_RENDER_WIDTH then
                    set f42_ci_width to MAX_RENDER_WIDTH
                end
                set f42_ci_options.max_width to f42_ci_width
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--delimiter" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--delimiter needs a character."
                    give back f42_ci_result
                end
                set f42_ci_options.delimiter to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--no-header" then
                set f42_ci_options.has_header to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--output" or f42_ci_argument is "-o" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--output needs text, json or csv."
                    give back f42_ci_result
                end
                set f42_ci_options.output to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--json" then
                set f42_ci_options.output to "json"
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--csv" then
                set f42_ci_options.output to "csv"
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--count" then
                set f42_ci_options.count_only to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--errors" then
                set f42_ci_options.errors_only to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--strict" then
                set f42_ci_options.strict to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--unique" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--unique needs a column."
                    give back f42_ci_result
                end
                set f42_ci_options.unique_column to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--offset" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--offset needs a number."
                    give back f42_ci_result
                end
                set f42_ci_number to CsvInspector.number_or_nothing(f42_arguments[f42_ci_i + 1])
                if f42_ci_number is nothing then
                    set f42_ci_result.error to "--offset must be a number."
                    give back f42_ci_result
                end
                if math.floor(f42_ci_number) is not f42_ci_number then
                    set f42_ci_result.error to "--offset must be an integer."
                    give back f42_ci_result
                end
                if f42_ci_number < 0 then
                    set f42_ci_result.error to "--offset must not be negative."
                    give back f42_ci_result
                end
                set f42_ci_options.offset to f42_ci_number
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--save" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--save needs a file."
                    give back f42_ci_result
                end
                set f42_ci_options.snapshot_save to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--load" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--load needs a file."
                    give back f42_ci_result
                end
                set f42_ci_options.snapshot_load to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--allow-unkeyed-snapshot" or f42_ci_argument is "--allow-unkeyed-snapshots" then
                set f42_ci_options.allow_unkeyed_snapshot to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--lock" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--lock needs a file."
                    give back f42_ci_result
                end
                set f42_ci_options.lock_path to f42_arguments[f42_ci_i + 1]
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--no-lock" then
                set f42_ci_options.use_lock to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--lock-timeout" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--lock-timeout needs a number."
                    give back f42_ci_result
                end
                set f42_ci_number to CsvInspector.number_or_nothing(f42_arguments[f42_ci_i + 1])
                if f42_ci_number is nothing then
                    set f42_ci_result.error to "--lock-timeout must be a number."
                    give back f42_ci_result
                end
                set f42_ci_options.lock_timeout to f42_ci_number
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--lock-poll" then
                if f42_ci_i + 1 >= length(f42_arguments) then
                    set f42_ci_result.error to "--lock-poll needs a number."
                    give back f42_ci_result
                end
                set f42_ci_number to CsvInspector.number_or_nothing(f42_arguments[f42_ci_i + 1])
                if f42_ci_number is nothing then
                    set f42_ci_result.error to "--lock-poll must be a number."
                    give back f42_ci_result
                end
                set f42_ci_options.lock_poll to f42_ci_number
                set f42_ci_i to f42_ci_i + 2
            else if f42_ci_argument is "--no-backup" then
                set f42_ci_options.no_backup to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--backup" then
                set f42_ci_options.no_backup to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--no-recover" then
                set f42_ci_options.recover to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--recover" then
                set f42_ci_options.recover to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--sanitize-csv" or f42_ci_argument is "--safe-csv" then
                set f42_ci_options.sanitize_csv to yes
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--no-sanitize-csv" or f42_ci_argument is "--unsafe-csv" then
                set f42_ci_options.sanitize_csv to no
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--" then
                if f42_ci_i + 1 < length(f42_arguments) then
                    if f42_ci_result.path is nothing then
                        set f42_ci_result.path to f42_arguments[f42_ci_i + 1]
                        set f42_ci_i to f42_ci_i + 2
                    else
                        set f42_ci_i to f42_ci_i + 1
                    end
                else
                    set f42_ci_i to f42_ci_i + 1
                end
            else if f42_ci_result.path is nothing and not starts_with(f42_ci_argument, "-") then
                set f42_ci_result.path to f42_ci_argument
                set f42_ci_i to f42_ci_i + 1
            else if f42_ci_argument is "--version" or f42_ci_argument is "-V" then
                set f42_ci_result.error to "version"
                give back f42_ci_result
            else if f42_ci_argument is "--help" or f42_ci_argument is "-h" then
                set f42_ci_result.error to "help"
                give back f42_ci_result
            else
                set f42_ci_result.error to "Unknown option: " + CsvInspector.escape_for_terminal(f42_ci_argument)
                give back f42_ci_result
            end
        end
        if length(f42_ci_filters) > MAX_FILTERS then
            set f42_ci_result.error to "too many --filter options (maximum " + to_text(MAX_FILTERS) + ")."
            give back f42_ci_result
        end
        if length(f42_ci_filters) > 0 then
            set f42_ci_options.filters to f42_ci_filters
        end
        set f42_ci_resolved_delimiter to CsvInspector.resolve_delimiter(f42_ci_options.delimiter)
        if f42_ci_resolved_delimiter is "" then
            set f42_ci_result.error to "Invalid delimiter: " + CsvInspector.escape_for_terminal(f42_ci_options.delimiter)
            give back f42_ci_result
        end
        set f42_ci_options.delimiter to f42_ci_resolved_delimiter
        set f42_ci_options.output to lowercase(trim(to_text(f42_ci_options.output)))
        if f42_ci_options.output is not "text" and f42_ci_options.output is not "json" and f42_ci_options.output is not "csv" then
            set f42_ci_result.error to "Invalid output: " + CsvInspector.escape_for_terminal(f42_ci_options.output) + " (expected text, json or csv)"
            give back f42_ci_result
        end
        if f42_ci_options.snapshot_save is not nothing then
            set f42_ci_backup to f42_ci_options.snapshot_save + ".bak"
            set f42_ci_effective_lock to f42_ci_options.lock_path
            if f42_ci_effective_lock is nothing and f42_ci_options.use_lock is yes then
                set f42_ci_effective_lock to CsvInspector.default_lock_path(f42_ci_options.snapshot_save)
            end
            if f42_ci_effective_lock is not nothing then
                if CsvInspector.paths_alias(f42_ci_options.snapshot_save, f42_ci_effective_lock) then
                    set f42_ci_result.error to "--lock must not be the same file as --save."
                    give back f42_ci_result
                end
                if CsvInspector.paths_alias(f42_ci_effective_lock, f42_ci_backup) then
                    set f42_ci_result.error to "--lock must not match the snapshot, backup, or input path."
                    give back f42_ci_result
                end
                if f42_ci_result.path is not nothing then
                    if CsvInspector.paths_alias(f42_ci_effective_lock, f42_ci_result.path) then
                        set f42_ci_result.error to "--lock must not match the snapshot, backup, or input path."
                        give back f42_ci_result
                    end
                end
                if f42_ci_options.snapshot_load is not nothing then
                    if CsvInspector.paths_alias(f42_ci_effective_lock, f42_ci_options.snapshot_load) then
                        set f42_ci_result.error to "--lock must not match the snapshot, backup, or input path."
                        give back f42_ci_result
                    end
                end
            end
            if f42_ci_result.path is not nothing then
                if CsvInspector.paths_alias(f42_ci_result.path, f42_ci_options.snapshot_save) then
                    set f42_ci_result.error to "--save must not overwrite the input file."
                    give back f42_ci_result
                end
                if CsvInspector.paths_alias(f42_ci_result.path, f42_ci_backup) then
                    set f42_ci_result.error to "--save backup must not overwrite the input file."
                    give back f42_ci_result
                end
            end
            if f42_ci_options.snapshot_load is not nothing then
                if CsvInspector.paths_alias(f42_ci_options.snapshot_load, f42_ci_options.snapshot_save) then
                    set f42_ci_result.error to "--save must not overwrite the input file."
                    give back f42_ci_result
                end
                if CsvInspector.paths_alias(f42_ci_options.snapshot_load, f42_ci_backup) then
                    set f42_ci_result.error to "--save backup must not overwrite the input file."
                    give back f42_ci_result
                end
            end
        end
        if f42_ci_options.lock_timeout < 0 then
            set f42_ci_options.lock_timeout to 0
        end
        if f42_ci_options.lock_timeout > MAX_LOCK_WAIT then
            set f42_ci_options.lock_timeout to MAX_LOCK_WAIT
        end
        if f42_ci_options.lock_poll <= 0 then
            set f42_ci_options.lock_poll to 0.05
        else if f42_ci_options.lock_poll < MIN_LOCK_POLL then
            set f42_ci_options.lock_poll to MIN_LOCK_POLL
        else if f42_ci_options.lock_poll > MAX_LOCK_WAIT then
            set f42_ci_options.lock_poll to MAX_LOCK_WAIT
        end
        set f42_ci_result.options to f42_ci_options
        give back f42_ci_result
    end

    to version_text()
        give back APP_NAME + " " + APP_VERSION
    end

    // ---- option normalization and delimiter handling -----------------------
    to option_value_count(h2_option)
        if not is_text(h2_option) then
            give back 0
        end
        if h2_option is "--filter" then
            give back 3
        end
        if h2_option is "--sort" or h2_option is "--columns" or h2_option is "--limit" then
            give back 1
        end
        if h2_option is "--max-width" or h2_option is "--delimiter" then
            give back 1
        end
        if h2_option is "--output" or h2_option is "-o" or h2_option is "--unique" then
            give back 1
        end
        if h2_option is "--offset" or h2_option is "--save" or h2_option is "--load" then
            give back 1
        end
        if h2_option is "--lock" or h2_option is "--lock-timeout" or h2_option is "--lock-poll" then
            give back 1
        end
        give back 0
    end

    to normalize_cli_arguments(h2_arguments)
        if not is_list(h2_arguments) then
            give back []
        end
        set h2_out to []
        set h2_pending to 0
        set h2_i to 0
        while h2_i < length(h2_arguments)
            set h2_raw to h2_arguments[h2_i]
            if h2_pending > 0 then
                append("h2_out", h2_raw)
                set h2_pending to h2_pending - 1
                set h2_i to h2_i + 1
            else if is_text(h2_raw) and h2_raw is "--" then
                append("h2_out", h2_raw)
                if h2_i + 1 < length(h2_arguments) then
                    append("h2_out", h2_arguments[h2_i + 1])
                    set h2_i to h2_i + 2
                else
                    set h2_i to h2_i + 1
                end
            else
                set h2_split to no
                if is_text(h2_raw) then
                    if starts_with(h2_raw, "--") or starts_with(h2_raw, "-o=") then
                        set h2_equals to text.index_of(h2_raw, "=")
                        if h2_equals is not nothing then
                            if h2_equals > 0 then
                                set h2_left to text.slice(h2_raw, 0, h2_equals)
                                set h2_left_count to CsvInspector.option_value_count(h2_left)
                                if h2_left_count > 0 then
                                    append("h2_out", h2_left)
                                    append("h2_out", text.slice(h2_raw, h2_equals + 1, length(h2_raw) - h2_equals - 1))
                                    set h2_split to yes
                                    set h2_pending to h2_left_count - 1
                                end
                            end
                        end
                    end
                end
                if h2_split is no then
                    append("h2_out", h2_raw)
                    set h2_pending to CsvInspector.option_value_count(h2_raw)
                end
                set h2_i to h2_i + 1
            end
        end
        give back h2_out
    end

    to safe_delimiter_char(h2_char)
        if not is_text(h2_char) then
            give back no
        end
        if length(h2_char) is not 1 then
            give back no
        end
        set h2_bytes to []
        try
            set h2_bytes to bytes.from_text(h2_char)
        catch h2_delim_bytes_error
            give back no
        end
        if not is_list(h2_bytes) or length(h2_bytes) is not 1 then
            give back no
        end
        set h2_code to h2_bytes[0]
        if h2_code < 32 or h2_code is 127 then
            give back no
        end
        if h2_code is 34 then
            give back no
        end
        give back yes
    end

    to resolve_delimiter(h2_value)
        if h2_value is nothing then
            give back "auto"
        end
        set h2_raw to to_text(h2_value)
        if h2_raw is "" then
            give back ""
        end
        if h2_raw is " " or h2_raw is "\t" or h2_raw is "," or h2_raw is ";" or h2_raw is "|" then
            give back h2_raw
        end
        set h2_trimmed to trim(h2_raw)
        if h2_trimmed is "" then
            give back ""
        end
        if h2_trimmed is " " then
            give back " "
        end
        set h2_text to lowercase(h2_trimmed)
        if h2_text is "auto" then
            give back "auto"
        end
        if h2_text is "comma" or h2_text is "," then
            give back ","
        end
        if h2_text is "tab" or h2_text is "\\t" or h2_text is "\t" then
            give back "\t"
        end
        if h2_text is "semicolon" or h2_text is ";" then
            give back ";"
        end
        if h2_text is "pipe" or h2_text is "|" then
            give back "|"
        end
        if h2_text is "space" then
            give back " "
        end
        // Preserve the caller's exact casing for a single custom character
        // (for example --delimiter X must not become x).
        if CsvInspector.safe_delimiter_char(h2_trimmed) then
            give back h2_trimmed
        end
        give back ""
    end

    to detect_delimiter(h2_text)
        set h2_candidates to [",", ";", "\t", "|"]
        set h2_sample to h2_text
        if is_text(h2_text) is no then
            set h2_sample to ""
        else if length(h2_text) > DETECT_SAMPLE_CHARS then
            set h2_sample to text.slice(h2_text, 0, DETECT_SAMPLE_CHARS)
            set h2_last_newline to text.last_index_of(h2_sample, "\n")
            if h2_last_newline is not nothing then
                if h2_last_newline > 0 then
                    set h2_sample to text.slice(h2_sample, 0, h2_last_newline + 1)
                end
            end
        end
        set h2_best to ","
        set h2_best_score to -1
        for each h2_candidate in h2_candidates
            set h2_scanned to CsvInspector.scan_records_checked(h2_sample, h2_candidate)
            set h2_score to CsvInspector.delimiter_score(h2_scanned.records)
            if h2_score > h2_best_score then
                set h2_best to h2_candidate
                set h2_best_score to h2_score
            end
        end
        give back h2_best
    end

    to delimiter_score(h2_records)
        set h2_width to 0
        set h2_seen to 0
        set h2_multi to 0
        set h2_max_width to 0
        set h2_total_fields to 0
        set h2_mismatches to 0
        for each h2_record in h2_records
            if h2_seen < 50 then
                if CsvInspector.is_blank_row(h2_record) is no then
                    set h2_seen to h2_seen + 1
                    set h2_length to length(h2_record)
                    set h2_total_fields to h2_total_fields + h2_length
                    if h2_length > h2_max_width then
                        set h2_max_width to h2_length
                    end
                    if h2_length > 1 then
                        set h2_multi to h2_multi + 1
                    end
                    if h2_width is 0 then
                        set h2_width to h2_length
                    else if h2_length is not h2_width then
                        set h2_mismatches to h2_mismatches + 1
                    end
                end
            end
        end
        if h2_max_width <= 1 or h2_seen is 0 then
            give back 0
        end
        give back h2_multi * 100 + (h2_max_width - 1) * 10 + (h2_total_fields - h2_seen) - h2_mismatches * 2
    end

    to scan_linebreak_over_limit(h2_text)
        if is_text(h2_text) is no then
            give back no
        end
        if contains(h2_text, "\"") is yes then
            // Quoted fields may legally contain any number of embedded line
            // breaks. The quoted scanner enforces record, column, error, and
            // cell budgets while tracking quote state.
            give back no
        end
        if text.count(h2_text, "\n") > MAX_PARSE_RECORDS then
            give back yes
        end
        if text.count(h2_text, "\r") > MAX_PARSE_RECORDS then
            give back yes
        end
        give back no
    end

    to scan_records_checked(h2_text, h2_delimiter)
        if is_text(h2_text) is no then
            give back {records: [], errors: [], limit: nothing}
        end
        if length(h2_text) is 0 then
            give back {records: [], errors: [], limit: nothing}
        end
        if CsvInspector.scan_linebreak_over_limit(h2_text) is yes then
            give back {records: [], errors: [{row: 0, message: "CSV has too many records"}], limit: "CSV has too many records"}
        end
        if contains(h2_text, "\"") is no then
            give back CsvInspector.scan_records_unquoted_checked(h2_text, h2_delimiter)
        end
        give back CsvInspector.scan_records_quoted(h2_text, h2_delimiter)
    end

    to scan_records(h2_text, h2_delimiter)
        give back CsvInspector.scan_records_checked(h2_text, h2_delimiter).records
    end

    to scan_records_unquoted(h2_text, h2_delimiter)
        give back CsvInspector.scan_records_unquoted_checked(h2_text, h2_delimiter).records
    end

    to scan_records_unquoted_checked(h2_text, h2_delimiter)
        if is_text(h2_text) is no then
            give back {records: [], errors: [], limit: nothing}
        end
        if length(h2_text) is 0 then
            give back {records: [], errors: [], limit: nothing}
        end
        if text.count(h2_text, "\n") > MAX_PARSE_RECORDS or text.count(h2_text, "\r") > MAX_PARSE_RECORDS then
            give back {records: [], errors: [{row: 0, message: "CSV has too many records"}], limit: "CSV has too many records"}
        end
        set h2_normalized to text.replace(h2_text, "\r\n", "\n")
        set h2_normalized to text.replace(h2_normalized, "\r", "\n")
        set h2_lines to text.split(h2_normalized, "\n")
        set h2_total to length(h2_lines)
        if h2_total is 0 then
            give back {records: [], errors: [], limit: nothing}
        end
        set h2_count to h2_total
        if h2_lines[h2_total - 1] is "" then
            set h2_count to h2_total - 1
        end
        if h2_count > MAX_PARSE_RECORDS then
            give back {records: [], errors: [{row: 0, message: "CSV has too many records"}], limit: "CSV has too many records"}
        end
        set h2_records to []
        set h2_cells to 0
        set h2_i to 0
        while h2_i < h2_count
            set h2_stop to h2_i + LOOP_CHUNK
            if h2_stop > h2_count then
                set h2_stop to h2_count
            end
            while h2_i < h2_stop
                set h2_line to h2_lines[h2_i]
                set h2_line_fields to text.count(h2_line, h2_delimiter) + 1
                if h2_line_fields > MAX_PARSE_COLUMNS then
                    give back {records: [], errors: [{row: h2_i + 1, message: "CSV has too many columns"}], limit: "CSV has too many columns"}
                end
                set h2_cells to h2_cells + h2_line_fields
                if h2_cells > MAX_PARSE_CELLS then
                    give back {records: [], errors: [{row: h2_i + 1, message: "CSV has too many cells"}], limit: "CSV has too many cells"}
                end
                append("h2_records", text.split(h2_line, h2_delimiter))
                set h2_i to h2_i + 1
            end
        end
        give back {records: h2_records, errors: [], limit: nothing}
    end

    to scan_records_quoted(h2_text, h2_delimiter)
        // Linear segment scanner: split on quotes in one pass, then process
        // quoted runs as whole chunks and unquoted runs with split-level
        // delimiter/newline handling. Budgets are checked before splitting
        // large runs so floods fail closed without per-character slicing or
        // quadratic string concatenation.
        set h2_records to []
        set h2_errors to []
        set h2_fields to []
        set h2_parts to []
        set h2_buffer to ""
        set h2_in_quotes to no
        set h2_just_closed to no
        set h2_started to no
        set h2_limit to nothing
        set h2_cells to 0
        if is_text(h2_text) is no then
            give back {records: [], errors: [], limit: nothing}
        end
        if length(h2_text) is 0 then
            give back {records: [], errors: [], limit: nothing}
        end
        if CsvInspector.scan_linebreak_over_limit(h2_text) is yes then
            give back {records: [], errors: [{row: 0, message: "CSV has too many records"}], limit: "CSV has too many records"}
        end
        set h2_quote_count to text.count(h2_text, "\"")
        if h2_quote_count > MAX_PARSE_QUOTES then
            give back {records: [], errors: [{row: 0, message: "CSV has too many quotes"}], limit: "CSV has too many quotes"}
        end
        set h2_delim_usable to no
        if is_text(h2_delimiter) and length(h2_delimiter) is 1 and h2_delimiter is not "\"" and h2_delimiter is not "\r" and h2_delimiter is not "\n" then
            set h2_delim_usable to yes
        end
        set h2_segments to text.split(h2_text, "\"")
        set h2_seg_count to length(h2_segments) - 1
        set h2_seg_i to 0
        while h2_seg_i <= h2_seg_count and h2_limit is nothing
            set h2_segment to h2_segments[h2_seg_i]
            if is_text(h2_segment) is no then
                set h2_segment to ""
            end
            if h2_in_quotes is yes then
                if h2_segment is not "" then
                    if length(h2_buffer) + length(h2_segment) >= 1024 then
                        if length(h2_buffer) > 0 then
                            append("h2_parts", h2_buffer + h2_segment)
                        else
                            append("h2_parts", h2_segment)
                        end
                        set h2_buffer to ""
                    else
                        set h2_buffer to h2_buffer + h2_segment
                    end
                    set h2_started to yes
                end
            else if h2_segment is not "" then
                set h2_seg_norm to h2_segment
                if text.index_of(h2_seg_norm, "\r") is not nothing then
                    set h2_seg_norm to text.replace(h2_seg_norm, "\r\n", "\n")
                    set h2_seg_norm to text.replace(h2_seg_norm, "\r", "\n")
                end
                set h2_newline_count to 0
                if text.index_of(h2_seg_norm, "\n") is not nothing then
                    set h2_newline_count to text.count(h2_seg_norm, "\n")
                end
                if h2_newline_count > 0 and length(h2_records) + h2_newline_count > MAX_PARSE_RECORDS then
                    set h2_limit to "CSV has too many records"
                end
                if h2_limit is nothing then
                    set h2_pieces to text.split(h2_seg_norm, "\n")
                    set h2_piece_i to 0
                    set h2_piece_count to length(h2_pieces)
                    while h2_piece_i < h2_piece_count and h2_limit is nothing
                        set h2_line_piece to h2_pieces[h2_piece_i]
                        set h2_piece_has_newline to h2_piece_i < h2_piece_count - 1
                        if h2_line_piece is not "" or h2_piece_has_newline is yes then
                            set h2_delim_count to 0
                            if h2_delim_usable is yes and h2_line_piece is not "" then
                                set h2_delim_count to text.count(h2_line_piece, h2_delimiter)
                            end
                            set h2_max_event to h2_delim_count
                            if h2_piece_has_newline is yes then
                                set h2_max_event to h2_delim_count + 1
                            end
                            set h2_col_trigger to MAX_PARSE_COLUMNS - length(h2_fields) + 1
                            set h2_cell_trigger to MAX_PARSE_CELLS - h2_cells + 1
                            if h2_col_trigger <= h2_max_event and h2_col_trigger <= h2_cell_trigger then
                                set h2_limit to "CSV has too many columns"
                            else if h2_cell_trigger <= h2_max_event then
                                set h2_limit to "CSV has too many cells"
                            end
                            if h2_limit is nothing then
                                if h2_delim_count > 0 then
                                    set h2_line_parts to text.split(h2_line_piece, h2_delimiter)
                                else
                                    set h2_line_parts to [h2_line_piece]
                                end
                                set h2_lp_i to 0
                                set h2_lp_count to length(h2_line_parts)
                                while h2_lp_i < h2_lp_count and h2_limit is nothing
                                    set h2_chunk to h2_line_parts[h2_lp_i]
                                    if h2_chunk is not "" then
                                        if h2_just_closed is yes then
                                            append("h2_errors", {row: length(h2_records) + 1, message: "unexpected data after closing quote"})
                                            set h2_just_closed to no
                                            if length(h2_errors) >= MAX_PARSE_ERRORS then
                                                set h2_limit to "CSV has too many parse errors"
                                            end
                                        end
                                        if h2_limit is nothing then
                                            if length(h2_buffer) + length(h2_chunk) >= 1024 then
                                                if length(h2_buffer) > 0 then
                                                    append("h2_parts", h2_buffer + h2_chunk)
                                                else
                                                    append("h2_parts", h2_chunk)
                                                end
                                                set h2_buffer to ""
                                            else
                                                set h2_buffer to h2_buffer + h2_chunk
                                            end
                                            set h2_started to yes
                                        end
                                    end
                                    if h2_limit is nothing and h2_lp_i < h2_lp_count - 1 then
                                        if length(h2_fields) >= MAX_PARSE_COLUMNS then
                                            set h2_limit to "CSV has too many columns"
                                        else if h2_cells + 1 > MAX_PARSE_CELLS then
                                            set h2_limit to "CSV has too many cells"
                                        else
                                            append("h2_fields", text.join(h2_parts, "") + h2_buffer)
                                            set h2_cells to h2_cells + 1
                                            set h2_parts to []
                                            set h2_buffer to ""
                                            set h2_just_closed to no
                                            set h2_started to yes
                                        end
                                    end
                                    set h2_lp_i to h2_lp_i + 1
                                end
                            end
                            if h2_limit is nothing and h2_piece_has_newline is yes then
                                append("h2_fields", text.join(h2_parts, "") + h2_buffer)
                                set h2_parts to []
                                set h2_buffer to ""
                                set h2_cells to h2_cells + 1
                                if length(h2_fields) > MAX_PARSE_COLUMNS then
                                    set h2_limit to "CSV has too many columns"
                                else if h2_cells > MAX_PARSE_CELLS then
                                    set h2_limit to "CSV has too many cells"
                                else if length(h2_records) >= MAX_PARSE_RECORDS then
                                    set h2_limit to "CSV has too many records"
                                else
                                    append("h2_records", h2_fields)
                                    set h2_fields to []
                                    set h2_parts to []
                                    set h2_buffer to ""
                                    set h2_just_closed to no
                                    set h2_started to no
                                end
                            end
                        end
                        set h2_piece_i to h2_piece_i + 1
                    end
                end
            end
            if h2_limit is nothing and h2_seg_i < h2_seg_count then
                if h2_in_quotes is yes and (h2_seg_i + 1) < h2_seg_count and h2_segments[h2_seg_i + 1] is "" then
                    set h2_started to yes
                    if length(h2_buffer) + 1 >= 1024 then
                        if length(h2_buffer) > 0 then
                            append("h2_parts", h2_buffer + "\"")
                        else
                            append("h2_parts", "\"")
                        end
                        set h2_buffer to ""
                    else
                        set h2_buffer to h2_buffer + "\""
                    end
                    set h2_seg_i to h2_seg_i + 2
                else
                    if h2_in_quotes is yes then
                        set h2_in_quotes to no
                        set h2_just_closed to yes
                    else if h2_just_closed is yes then
                        append("h2_errors", {row: length(h2_records) + 1, message: "unexpected data after closing quote"})
                        set h2_just_closed to no
                        if length(h2_errors) >= MAX_PARSE_ERRORS then
                            set h2_limit to "CSV has too many parse errors"
                        end
                        if h2_limit is nothing then
                            if length(h2_buffer) + 1 >= 1024 then
                                if length(h2_buffer) > 0 then
                                    append("h2_parts", h2_buffer + "\"")
                                else
                                    append("h2_parts", "\"")
                                end
                                set h2_buffer to ""
                            else
                                set h2_buffer to h2_buffer + "\""
                            end
                        end
                    else if length(h2_parts) is 0 and length(h2_buffer) is 0 then
                        set h2_in_quotes to yes
                        set h2_started to yes
                    else
                        append("h2_errors", {row: length(h2_records) + 1, message: "unexpected quote in unquoted field"})
                        if length(h2_errors) >= MAX_PARSE_ERRORS then
                            set h2_limit to "CSV has too many parse errors"
                        end
                        if h2_limit is nothing then
                            if length(h2_buffer) + 1 >= 1024 then
                                if length(h2_buffer) > 0 then
                                    append("h2_parts", h2_buffer + "\"")
                                else
                                    append("h2_parts", "\"")
                                end
                                set h2_buffer to ""
                            else
                                set h2_buffer to h2_buffer + "\""
                            end
                        end
                    end
                    set h2_seg_i to h2_seg_i + 1
                end
            else
                set h2_seg_i to h2_seg_i + 1
            end
        end
        if h2_limit is not nothing then
            set h2_limit_errors to [{row: 0, message: h2_limit}]
            give back {records: [], errors: h2_limit_errors, limit: h2_limit}
        end
        if h2_in_quotes is yes then
            append("h2_errors", {row: length(h2_records) + 1, message: "unclosed quoted field"})
            if length(h2_fields) >= MAX_PARSE_COLUMNS then
                give back {records: [], errors: [{row: 0, message: "CSV has too many columns"}], limit: "CSV has too many columns"}
            end
            if h2_cells + 1 > MAX_PARSE_CELLS then
                give back {records: [], errors: [{row: 0, message: "CSV has too many cells"}], limit: "CSV has too many cells"}
            end
            append("h2_fields", text.join(h2_parts, "") + h2_buffer)
            set h2_cells to h2_cells + 1
            if length(h2_records) >= MAX_PARSE_RECORDS then
                give back {records: [], errors: [{row: 0, message: "CSV has too many records"}], limit: "CSV has too many records"}
            end
            append("h2_records", h2_fields)
        else if h2_started is yes then
            if length(h2_fields) >= MAX_PARSE_COLUMNS then
                give back {records: [], errors: [{row: 0, message: "CSV has too many columns"}], limit: "CSV has too many columns"}
            end
            if h2_cells + 1 > MAX_PARSE_CELLS then
                give back {records: [], errors: [{row: 0, message: "CSV has too many cells"}], limit: "CSV has too many cells"}
            end
            append("h2_fields", text.join(h2_parts, "") + h2_buffer)
            set h2_cells to h2_cells + 1
            if length(h2_records) >= MAX_PARSE_RECORDS then
                give back {records: [], errors: [{row: 0, message: "CSV has too many records"}], limit: "CSV has too many records"}
            end
            append("h2_records", h2_fields)
        end
        give back {records: h2_records, errors: h2_errors, limit: nothing}
    end

    to parse_raw_checked(h2_text, h2_delimiter)
        give back CsvInspector.scan_records_checked(h2_text, h2_delimiter)
    end

    to parse_raw_text(h2_text, h2_delimiter)
        give back CsvInspector.scan_records_checked(h2_text, h2_delimiter).records
    end

    to raw_tail(h2_values)
        set h2_out to []
        set h2_total to length(h2_values)
        set h2_index to 1
        while h2_index < h2_total
            set h2_stop to h2_index + LOOP_CHUNK
            if h2_stop > h2_total then
                set h2_stop to h2_total
            end
            while h2_index < h2_stop
                append("h2_out", h2_values[h2_index])
                set h2_index to h2_index + 1
            end
        end
        give back h2_out
    end

    to build_table_from_raw(h2_raw, h2_opts)
        set h2_result to {headers: [], rows: [], errors: [], header: h2_opts.has_header, record_count: length(h2_raw), limit: nothing}
        if not is_list(h2_raw) or length(h2_raw) is 0 then
            give back h2_result
        end
        // Filter blank rows before header selection so leading blank lines do
        // not shift the real header row into the data rows.
        set h2_effective to []
        for each h2_raw_row in h2_raw
            if h2_opts.skip_blank is yes and CsvInspector.is_blank_row(h2_raw_row) is yes then
                set h2_effective to h2_effective
            else
                append("h2_effective", h2_raw_row)
            end
        end
        if length(h2_effective) is 0 then
            give back h2_result
        end
        set h2_raw_headers to []
        set h2_width to 0
        set h2_data to []
        if h2_opts.has_header is yes then
            set h2_raw_headers to h2_effective[0]
            set h2_width to length(h2_raw_headers)
            set h2_index to 1
            while h2_index < length(h2_effective)
                append("h2_data", h2_effective[h2_index])
                set h2_index to h2_index + 1
            end
        else
            set h2_data to h2_effective
        end
        for each h2_data_row in h2_data
            if length(h2_data_row) > h2_width then
                set h2_width to length(h2_data_row)
            end
        end
        if h2_width > 0 and length(h2_data) > 0 and length(h2_data) * h2_width > MAX_PARSE_CELLS then
            set h2_result.limit to "CSV has too many cells"
            set h2_result.errors to [{row: 0, message: "CSV has too many cells"}]
            give back h2_result
        end
        if h2_opts.has_header is no then
            set h2_raw_headers to []
            set h2_column_index to 0
            while h2_column_index < h2_width
                append("h2_raw_headers", "column_" + to_text(h2_column_index + 1))
                set h2_column_index to h2_column_index + 1
            end
        end
        set h2_headers to CsvInspector.normalize_headers(h2_raw_headers, h2_width)
        set h2_rows to []
        set h2_errors to []
        set h2_row_number to 0
        for each h2_data_row in h2_data
            set h2_row_number to h2_row_number + 1
            if h2_opts.report_ragged is yes and length(h2_data_row) is not h2_width then
                if length(h2_errors) >= MAX_PARSE_ERRORS then
                    set h2_result.limit to "CSV has too many parse errors"
                    set h2_result.errors to [{row: 0, message: "CSV has too many parse errors"}]
                    give back h2_result
                end
                append("h2_errors", {row: h2_row_number, message: "ragged row has " + to_text(length(h2_data_row)) + " fields, expected " + to_text(h2_width)})
            end
            append("h2_rows", CsvInspector.normalize_row(h2_data_row, h2_width))
        end
        set h2_result.headers to h2_headers
        set h2_result.rows to h2_rows
        set h2_result.errors to h2_errors
        give back h2_result
    end

    to parse_with_options(h2_text, h2_options)
        set h2_opts to {has_header: yes, skip_blank: yes, strict: no, report_ragged: yes, delimiter: "auto"}
        if h2_options is not nothing and is_record(h2_options) then
            // Option types are validated fail-closed. Redblue truthiness is
            // not boolean coercion: only yes/no are accepted for flags, and a
            // delimiter must be text rather than a number/container converted
            // by to_text.
            if h2_options.has_header is not nothing then
                if CsvInspector.snapshot_boolean_field_valid(h2_options.has_header) is no then
                    set h2_bad_option to "invalid parse option: has_header must be yes or no"
                    give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: h2_bad_option}], delimiter: ",", record_count: 0, width: 0, message: h2_bad_option}
                end
                set h2_opts.has_header to h2_options.has_header
            end
            if h2_options.skip_blank is not nothing then
                if CsvInspector.snapshot_boolean_field_valid(h2_options.skip_blank) is no then
                    set h2_bad_option to "invalid parse option: skip_blank must be yes or no"
                    give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: h2_bad_option}], delimiter: ",", record_count: 0, width: 0, message: h2_bad_option}
                end
                set h2_opts.skip_blank to h2_options.skip_blank
            end
            if h2_options.strict is not nothing then
                if CsvInspector.snapshot_boolean_field_valid(h2_options.strict) is no then
                    set h2_bad_option to "invalid parse option: strict must be yes or no"
                    give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: h2_bad_option}], delimiter: ",", record_count: 0, width: 0, message: h2_bad_option}
                end
                set h2_opts.strict to h2_options.strict
            end
            if h2_options.report_ragged is not nothing then
                if CsvInspector.snapshot_boolean_field_valid(h2_options.report_ragged) is no then
                    set h2_bad_option to "invalid parse option: report_ragged must be yes or no"
                    give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: h2_bad_option}], delimiter: ",", record_count: 0, width: 0, message: h2_bad_option}
                end
                set h2_opts.report_ragged to h2_options.report_ragged
            end
            if h2_options.delimiter is not nothing then
                if not is_text(h2_options.delimiter) then
                    set h2_bad_option to "invalid parse option: delimiter must be text"
                    give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: h2_bad_option}], delimiter: ",", record_count: 0, width: 0, message: h2_bad_option}
                end
                set h2_opts.delimiter to h2_options.delimiter
            end
            if h2_opts.strict is yes then
                set h2_opts.report_ragged to yes
            end
        end
        if is_text(h2_text) is no then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "input is not text"}], delimiter: ",", record_count: 0, width: 0, message: "input is not text"}
        end
        if CsvInspector.text_strict_utf8_valid(h2_text) is no then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "input is not valid UTF-8"}], delimiter: ",", record_count: 0, width: 0, message: "input is not valid UTF-8"}
        end
        set h2_input_bytes to CsvInspector.text_byte_length_safe(h2_text)
        if h2_input_bytes < 0 then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "input is not valid UTF-8"}], delimiter: ",", record_count: 0, width: 0, message: "input is not valid UTF-8"}
        end
        if h2_input_bytes > MAX_INPUT_BYTES then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "input exceeds maximum size"}], delimiter: ",", record_count: 0, width: 0, message: "input exceeds maximum size"}
        end
        if CsvInspector.scan_linebreak_over_limit(h2_text) is yes then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "CSV has too many records"}], delimiter: ",", record_count: 0, width: 0, message: "CSV has too many records"}
        end
        set h2_clean_text to CsvInspector.strip_bom(h2_text)
        set h2_delimiter to CsvInspector.resolve_delimiter(h2_opts.delimiter)
        if h2_delimiter is "" then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "invalid delimiter"}], delimiter: "", record_count: 0, width: 0, message: "invalid delimiter"}
        end
        if h2_delimiter is "auto" then
            set h2_delimiter to CsvInspector.detect_delimiter(h2_clean_text)
        end
        set h2_raw to []
        set h2_scan_errors to []
        set h2_problem to nothing
        set h2_scan_limit to nothing
        try
            set h2_scanned to CsvInspector.parse_raw_checked(h2_clean_text, h2_delimiter)
            set h2_raw to h2_scanned.records
            set h2_scan_errors to h2_scanned.errors
            if h2_scanned.limit is not nothing then
                set h2_scan_limit to h2_scanned.limit
            end
        catch error
            set h2_problem to CsvInspector.escape_for_terminal(to_text(error))
        end
        if h2_problem is not nothing then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "cannot parse CSV: " + h2_problem}], delimiter: h2_delimiter, record_count: 0, width: 0, message: "cannot parse CSV: " + h2_problem}
        end
        if h2_scan_limit is not nothing then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: h2_scan_limit}], delimiter: h2_delimiter, record_count: 0, width: 0, message: h2_scan_limit}
        end
        if length(h2_raw) > MAX_PARSE_RECORDS then
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "CSV has too many records"}], delimiter: h2_delimiter, record_count: length(h2_raw), width: 0, message: "CSV has too many records"}
        end
        for each h2_raw_row in h2_raw
            if length(h2_raw_row) > MAX_PARSE_COLUMNS then
                give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: "CSV has too many columns"}], delimiter: h2_delimiter, record_count: length(h2_raw), width: length(h2_raw_row), message: "CSV has too many columns"}
            end
        end
        set h2_table to CsvInspector.build_table_from_raw(h2_raw, h2_opts)
        if h2_table.limit is not nothing then
            set h2_limit_message to h2_table.limit
            give back {ok: no, headers: [], rows: [], errors: [{row: 0, message: h2_limit_message}], delimiter: h2_delimiter, record_count: length(h2_raw), width: 0, message: h2_limit_message}
        end
        set h2_all_errors to []
        for each h2_scan_error in h2_scan_errors
            append("h2_all_errors", h2_scan_error)
        end
        for each h2_table_error in h2_table.errors
            append("h2_all_errors", h2_table_error)
        end
        set h2_table.errors to h2_all_errors
        set h2_table.ok to yes
        set h2_table.delimiter to h2_delimiter
        set h2_table.message to ""
        if h2_opts.strict is yes and length(h2_table.errors) > 0 then
            set h2_table.ok to no
            set h2_table.message to "CSV has " + to_text(length(h2_table.errors)) + " malformed row(s): " + to_text(h2_table.errors[0].message)
        end
        give back h2_table
    end

    // ---- table transform helpers ------------------------------------------
    to offset_rows(h2_table, h2_count)
        if CsvInspector.table_shape_valid(h2_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for offset_rows")
        end
        set h2_number to CsvInspector.number_or_nothing(h2_count)
        if h2_number is nothing then
            give back CsvInspector.table_error_result(h2_table, "invalid row offset")
        end
        if not is_number(h2_number) or CsvInspector.is_finite_number(h2_number) is no then
            give back CsvInspector.table_error_result(h2_table, "invalid row offset")
        end
        set h2_start to math.floor(h2_number)
        if h2_start < 0 then
            set h2_start to 0
        end
        set h2_total to length(h2_table.rows)
        if h2_start > h2_total then
            set h2_start to h2_total
        end
        set h2_out to []
        set h2_index to 0
        while h2_index < h2_total
            set h2_stop to h2_index + LOOP_CHUNK
            if h2_stop > h2_total then
                set h2_stop to h2_total
            end
            while h2_index < h2_stop
                if h2_index >= h2_start then
                    append("h2_out", h2_table.rows[h2_index])
                end
                set h2_index to h2_index + 1
            end
        end
        give back CsvInspector.preserve_table_metadata(h2_table, {headers: h2_table.headers, rows: h2_out})
    end

    to list_contains_text(h2_values, h2_wanted)
        for each h2_value in h2_values
            if h2_value is h2_wanted then
                give back yes
            end
        end
        give back no
    end

    to unique_rows(h2_table, h2_column)
        if h2_table is nothing or not is_record(h2_table) then
            give back CsvInspector.invalid_table_result("invalid table for unique_rows")
        end
        if not is_list(h2_table.headers) or not is_list(h2_table.rows) then
            give back CsvInspector.invalid_table_result("invalid table for unique_rows")
        end
        set h2_rows_total to length(h2_table.rows)
        if h2_rows_total > MAX_SORT_ROWS then
            give back CsvInspector.table_error_result(h2_table, "unique exceeds row limit")
        end
        if CsvInspector.table_shape_valid(h2_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for unique_rows")
        end
        set h2_index to nothing
        set h2_whole_row to no
        if h2_column is nothing or trim(to_text(h2_column)) is "" then
            set h2_whole_row to yes
        else
            set h2_index to CsvInspector.column_index(h2_table, h2_column)
            if h2_index is nothing then
                set h2_message to "unknown column: " + CsvInspector.escape_for_terminal(to_text(h2_column))
                give back CsvInspector.table_error_result(h2_table, h2_message)
            end
        end
        set h2_keyed to []
        set h2_bytes to 0
        set h2_work to 0
        set h2_cursor to 0
        while h2_cursor < h2_rows_total
            set h2_cursor_stop to h2_cursor + LOOP_CHUNK
            if h2_cursor_stop > h2_rows_total then
                set h2_cursor_stop to h2_rows_total
            end
            while h2_cursor < h2_cursor_stop
                set h2_row to h2_table.rows[h2_cursor]
                set h2_row_bytes to 0
                set h2_key to ""
                if h2_whole_row is yes then
                    for each h2_cell in h2_row
                        set h2_cell_text to to_text(h2_cell)
                        if length(h2_cell_text) > MAX_SORT_CELL_CHARS then
                            give back CsvInspector.table_error_result(h2_table, "unique work budget exceeded")
                        end
                        set h2_row_bytes to h2_row_bytes + length(h2_cell_text) + 1
                    end
                    set h2_key to json.stringify(h2_row)
                else
                    set h2_cell_text to to_text(CsvInspector.cell(h2_row, h2_index))
                    if length(h2_cell_text) > MAX_SORT_CELL_CHARS then
                        give back CsvInspector.table_error_result(h2_table, "unique work budget exceeded")
                    end
                    set h2_row_bytes to length(h2_cell_text) + 1
                    set h2_key to h2_cell_text
                end
                if h2_bytes + h2_row_bytes > MAX_SORT_BYTE_WORK then
                    give back CsvInspector.table_error_result(h2_table, "unique work budget exceeded")
                end
                set h2_bytes to h2_bytes + h2_row_bytes
                set h2_work to h2_work + h2_row_bytes + length(h2_key) + 1
                if h2_work > MAX_SORT_WORK then
                    give back CsvInspector.table_error_result(h2_table, "unique work budget exceeded")
                end
                append("h2_keyed", {key: h2_key, index: h2_cursor})
                set h2_cursor to h2_cursor + 1
            end
        end
        set h2_ordered to sort(h2_keyed, "key")
        set h2_selected to []
        set h2_have_group to no
        set h2_group_key to ""
        set h2_group_min to 0
        set h2_ordered_total to length(h2_ordered)
        set h2_cursor to 0
        while h2_cursor < h2_ordered_total
            set h2_cursor_stop to h2_cursor + LOOP_CHUNK
            if h2_cursor_stop > h2_ordered_total then
                set h2_cursor_stop to h2_ordered_total
            end
            while h2_cursor < h2_cursor_stop
                set h2_item to h2_ordered[h2_cursor]
                if h2_have_group is no then
                    set h2_group_key to h2_item.key
                    set h2_group_min to h2_item.index
                    set h2_have_group to yes
                else if h2_item.key is h2_group_key then
                    if h2_item.index < h2_group_min then
                        set h2_group_min to h2_item.index
                    end
                else
                    append("h2_selected", h2_group_min)
                    set h2_group_key to h2_item.key
                    set h2_group_min to h2_item.index
                end
                set h2_cursor to h2_cursor + 1
            end
        end
        if h2_have_group is yes then
            append("h2_selected", h2_group_min)
        end
        set h2_selected to sort(h2_selected)
        set h2_out to []
        set h2_selected_total to length(h2_selected)
        set h2_cursor to 0
        while h2_cursor < h2_selected_total
            set h2_cursor_stop to h2_cursor + LOOP_CHUNK
            if h2_cursor_stop > h2_selected_total then
                set h2_cursor_stop to h2_selected_total
            end
            while h2_cursor < h2_cursor_stop
                append("h2_out", h2_table.rows[h2_selected[h2_cursor]])
                set h2_cursor to h2_cursor + 1
            end
        end
        give back CsvInspector.preserve_table_metadata(h2_table, {headers: h2_table.headers, rows: h2_out})
    end

    to transform_table(h2_table, h2_options)
        if CsvInspector.table_shape_valid(h2_table) is no then
            give back CsvInspector.invalid_table_result("invalid table for transform_table")
        end
        if h2_table.ok is no then
            give back CsvInspector.preserve_table_metadata(h2_table, {headers: h2_table.headers, rows: h2_table.rows})
        end
        set h2_result to h2_table
        if h2_options is nothing then
            give back CsvInspector.preserve_table_metadata(h2_table, {headers: h2_table.headers, rows: h2_table.rows})
        end
        if not is_record(h2_options) then
            give back CsvInspector.preserve_table_metadata(h2_table, {headers: h2_table.headers, rows: h2_table.rows})
        end
        if h2_options.filters is not nothing then
            set h2_result to CsvInspector.apply_filters(h2_result, h2_options.filters)
            if h2_result.ok is no then
                give back h2_result
            end
        end
        if h2_options.filter_column is not nothing then
            set h2_operator to h2_options.filter_operator
            if h2_operator is nothing then
                set h2_operator to "equals"
            end
            set h2_result to CsvInspector.filter_rows(h2_result, h2_options.filter_column, h2_operator, h2_options.filter_value)
            if h2_result.ok is no then
                give back h2_result
            end
        end
        if h2_options.sort_column is not nothing then
            set h2_descending to h2_options.descending
            if h2_descending is nothing then
                set h2_descending to no
            end
            set h2_result to CsvInspector.sort_rows(h2_result, h2_options.sort_column, h2_descending)
            if h2_result.ok is no then
                give back h2_result
            end
        end
        if h2_options.unique_column is not nothing then
            set h2_result to CsvInspector.unique_rows(h2_result, h2_options.unique_column)
            if h2_result.ok is no then
                give back h2_result
            end
        end
        if h2_options.offset is not nothing then
            set h2_result to CsvInspector.offset_rows(h2_result, h2_options.offset)
        end
        if h2_options.limit is not nothing then
            set h2_result to CsvInspector.limit_rows(h2_result, h2_options.limit)
        end
        if h2_options.columns is not nothing then
            set h2_result to CsvInspector.select_columns(h2_result, h2_options.columns)
        end
        give back CsvInspector.preserve_table_metadata(h2_table, h2_result)
    end

    // ---- output formats ----------------------------------------------------
    to char_codepoint(h2_char)
        if not is_text(h2_char) or h2_char is "" then
            give back nothing
        end
        set h2_bytes to nothing
        try
            set h2_bytes to bytes.from_text(h2_char)
        catch h2_bytes_error
            give back nothing
        end
        if h2_bytes is nothing then
            give back nothing
        end
        set h2_len to length(h2_bytes)
        if h2_len < 1 or h2_len > 4 then
            give back nothing
        end
        set h2_b0 to h2_bytes[0]
        if h2_len is 1 then
            if h2_b0 < 128 then
                give back h2_b0
            end
            give back nothing
        end
        if h2_len is 2 then
            if h2_b0 < 194 or h2_b0 > 223 then
                give back nothing
            end
            set h2_b1 to h2_bytes[1]
            if h2_b1 < 128 or h2_b1 > 191 then
                give back nothing
            end
            give back (h2_b0 - 192) * 64 + (h2_b1 - 128)
        end
        if h2_len is 3 then
            set h2_b1 to h2_bytes[1]
            set h2_b2 to h2_bytes[2]
            if h2_b0 < 224 or h2_b0 > 239 or h2_b1 < 128 or h2_b1 > 191 or h2_b2 < 128 or h2_b2 > 191 then
                give back nothing
            end
            // Reject overlong sequences and UTF-16 surrogate code points.
            if h2_b0 is 224 and h2_b1 < 160 then
                give back nothing
            end
            if h2_b0 is 237 and h2_b1 > 159 then
                give back nothing
            end
            give back (h2_b0 - 224) * 4096 + (h2_b1 - 128) * 64 + (h2_b2 - 128)
        end
        set h2_b1 to h2_bytes[1]
        set h2_b2 to h2_bytes[2]
        set h2_b3 to h2_bytes[3]
        if h2_b0 < 240 or h2_b0 > 244 or h2_b1 < 128 or h2_b1 > 191 or h2_b2 < 128 or h2_b2 > 191 or h2_b3 < 128 or h2_b3 > 191 then
            give back nothing
        end
        // Reject overlong 4-byte sequences and values above U+10FFFF.
        if h2_b0 is 240 and h2_b1 < 144 then
            give back nothing
        end
        if h2_b0 is 244 and h2_b1 > 143 then
            give back nothing
        end
        give back (h2_b0 - 240) * 262144 + (h2_b1 - 128) * 4096 + (h2_b2 - 128) * 64 + (h2_b3 - 128)
    end

    to text_strict_utf8_valid(tsu_text)
        if not is_text(tsu_text) then
            give back no
        end
        set tsu_chars to length(tsu_text)
        if tsu_chars is 0 then
            give back yes
        end
        set tsu_ascii to no
        try
            if regex.is_match(tsu_text, "\\A[\\u0000-\\u007F]*\\z") is yes then
                set tsu_ascii to yes
            end
        catch tsu_regex_error
            set tsu_ascii to no
        end
        if tsu_ascii is yes then
            give back yes
        end
        try
            set tsu_bytes to bytes.from_text(tsu_text)
            if bytes.text(tsu_bytes) is not tsu_text then
                give back no
            end
        catch tsu_bytes_error
            give back no
        end
        set tsu_i to 0
        while tsu_i < tsu_chars
            set tsu_char to text.slice(tsu_text, tsu_i, 1)
            if CsvInspector.char_codepoint(tsu_char) is nothing then
                give back no
            end
            set tsu_i to tsu_i + 1
        end
        give back yes
    end

    to is_formula_ignorable(h2_char)
        set h2_code to CsvInspector.char_codepoint(h2_char)
        if h2_code is nothing then
            give back no
        end
        if h2_code <= 32 then
            give back yes
        end
        if h2_code >= 127 and h2_code <= 159 then
            give back yes
        end
        if CsvInspector.code_in_sorted_ranges(h2_code, UNICODE_ZERO_WIDTH_RANGES) is yes then
            give back yes
        end
        if CsvInspector.code_in_sorted_ranges(h2_code, UNICODE_FORMULA_IGNORABLE_EXTRA_RANGES) is yes then
            give back yes
        end
        give back no
    end

    to first_significant_char(fsc_text)
        if not is_text(fsc_text) or fsc_text is "" then
            give back ""
        end
        // Use the same complete Unicode ignorable definition as sanitization
        // so format characters, variation selectors, and combining marks
        // cannot hide a leading spreadsheet formula character. Use a unique
        // variable prefix because char_codepoint also uses h2_ locals.
        set fsc_len to length(fsc_text)
        set fsc_i to 0
        while fsc_i < fsc_len
            set fsc_char to text.slice(fsc_text, fsc_i, 1)
            if CsvInspector.is_formula_ignorable(fsc_char) is no then
                give back fsc_char
            end
            set fsc_i to fsc_i + 1
        end
        give back ""
    end

    to csv_safe_cell(h2_value)
        set h2_text to ""
        try
            set h2_text to to_text(h2_value)
        catch h2_value_error
            give back "'"
        end
        if length(h2_text) is 0 then
            give back h2_text
        end
        set h2_dangerous to no
        if CsvInspector.text_strict_utf8_valid(h2_text) is no then
            set h2_dangerous to yes
        end
        if starts_with(h2_text, "\t") or starts_with(h2_text, "\r") or starts_with(h2_text, "\n") then
            set h2_dangerous to yes
        end
        if h2_dangerous is no then
            set h2_first to CsvInspector.first_significant_char(h2_text)
            if h2_first is "=" or h2_first is "+" or h2_first is "-" or h2_first is "@" then
                set h2_dangerous to yes
            end
        end
        if h2_dangerous is yes then
            give back "'" + h2_text
        end
        give back h2_text
    end

    to csv_quote_cell(h2_value)
        // Safe by default: callers of the quote helper always get formula
        // neutralization. Use render_csv_with_options(..., {sanitize_csv: no})
        // or csv_quote_cell_raw only when an explicit raw export is required.
        give back CsvInspector.csv_export_cell(h2_value, yes)
    end

    to csv_quote_cell_raw(h2_value)
        give back CsvInspector.csv_export_cell(h2_value, no)
    end

    to csv_export_cell(h2_value, h2_sanitize)
        set h2_text to CsvInspector.sanitize_structured_text(to_text(h2_value))
        if h2_sanitize is not no then
            set h2_text to CsvInspector.csv_safe_cell(h2_text)
        end
        if contains(h2_text, ",") or contains(h2_text, "\"") or contains(h2_text, "\n") or contains(h2_text, "\r") then
            give back "\"" + text.replace(h2_text, "\"", "\"\"") + "\""
        end
        give back h2_text
    end

    to render_csv(h2_table)
        give back CsvInspector.render_csv_with_options(h2_table, nothing)
    end

    to render_csv_with_options_result(h2_table, h2_options)
        set h2_budget_error to CsvInspector.render_budget_error(h2_table)
        if h2_budget_error is not "" then
            give back {ok: no, output: "", message: h2_budget_error}
        end
        set h2_sanitize to yes
        if h2_options is not nothing then
            if is_record(h2_options) then
                if h2_options.sanitize_csv is no then
                    set h2_sanitize to no
                end
            end
        end
        set h2_lines to []
        set h2_header_cells to []
        for each h2_header in h2_table.headers
            append("h2_header_cells", CsvInspector.csv_export_cell(h2_header, h2_sanitize))
        end
        append("h2_lines", text.join(h2_header_cells, ","))
        set h2_rows_total to length(h2_table.rows)
        set h2_row_index to 0
        while h2_row_index < h2_rows_total
            set h2_row_stop to h2_row_index + LOOP_CHUNK
            if h2_row_stop > h2_rows_total then
                set h2_row_stop to h2_rows_total
            end
            while h2_row_index < h2_row_stop
                set h2_row to h2_table.rows[h2_row_index]
                set h2_cells to []
                for each h2_cell in h2_row
                    append("h2_cells", CsvInspector.csv_export_cell(h2_cell, h2_sanitize))
                end
                append("h2_lines", text.join(h2_cells, ","))
                set h2_row_index to h2_row_index + 1
            end
        end
        give back {ok: yes, output: text.join(h2_lines, "\n"), message: ""}
    end

    to render_csv_with_options(h2_table, h2_options)
        set h2_result to {ok: no, output: "", message: "Error: render failed"}
        try
            set h2_result to CsvInspector.render_csv_with_options_result(h2_table, h2_options)
        catch h2_render_error
            set h2_result to {ok: no, output: "", message: "Error: render failed"}
        end
        if h2_result.ok is yes then
            give back h2_result.output
        end
        give back h2_result.message
    end

    to sanitize_json_text(h2_value)
        // Iterative bounded traversal: snapshots and JSON rendering may see
        // nested lists/records supplied by API callers, so every node and key
        // is sanitized without depending on host recursion depth. Returns an
        // explicit status so callers never mistake a budget failure for an
        // ordinary empty string.
        set h2_state to {ok: yes, error: "", nodes: 0, stack: [{mode: "value", value: h2_value, depth: 0}], results: []}
        while length(h2_state.stack) > 0
            if h2_state.ok is no then
                break
            end
            set h2_top to length(h2_state.stack) - 1
            set h2_task to h2_state.stack[h2_top]
            set h2_state.stack to take(h2_state.stack, h2_top)
            if h2_task.mode is "combine_list" then
                set h2_count to h2_task.count
                set h2_results_len to length(h2_state.results)
                set h2_start to h2_results_len - h2_count
                if h2_start < 0 then
                    set h2_state.ok to no
                    set h2_state.error to "JSON sanitization failed"
                    break
                end
                set h2_out to []
                set h2_i to h2_start
                while h2_i < h2_results_len
                    append("h2_out", h2_state.results[h2_i])
                    set h2_i to h2_i + 1
                end
                set h2_state.results to take(h2_state.results, h2_start)
                set h2_state.results to push(h2_state.results, h2_out)
            else if h2_task.mode is "combine_record" then
                set h2_keys to h2_task.keys
                set h2_count to length(h2_keys)
                set h2_results_len to length(h2_state.results)
                set h2_start to h2_results_len - h2_count
                if h2_start < 0 then
                    set h2_state.ok to no
                    set h2_state.error to "JSON sanitization failed"
                    break
                end
                set h2_new_keys to []
                set h2_values to []
                set h2_seen to collections.defaultdict(no)
                set h2_next_suffix to collections.defaultdict(2)
                set h2_i to 0
                while h2_i < h2_count
                    set h2_clean_key to CsvInspector.sanitize_structured_text(to_text(h2_keys[h2_i]))
                    set h2_candidate to h2_clean_key
                    if collections.get(h2_seen, h2_candidate).value is yes then
                        set h2_suffix to collections.get(h2_next_suffix, h2_clean_key).value
                        if not is_number(h2_suffix) or CsvInspector.is_finite_number(h2_suffix) is no or h2_suffix < 2 or math.floor(h2_suffix) is not h2_suffix then
                            set h2_suffix to 2
                        end
                        set h2_candidate to h2_clean_key + "_" + to_text(h2_suffix)
                        while collections.get(h2_seen, h2_candidate).value is yes
                            set h2_suffix to h2_suffix + 1
                            set h2_candidate to h2_clean_key + "_" + to_text(h2_suffix)
                        end
                        set h2_next_suffix to collections.put(h2_next_suffix, h2_clean_key, h2_suffix + 1)
                    end
                    set h2_seen to collections.put(h2_seen, h2_candidate, yes)
                    append("h2_new_keys", h2_candidate)
                    append("h2_values", h2_state.results[h2_start + h2_i])
                    set h2_i to h2_i + 1
                end
                set h2_state.results to take(h2_state.results, h2_start)
                set h2_state.results to push(h2_state.results, collections.namedtuple(h2_new_keys, h2_values))
            else
                set h2_depth to h2_task.depth
                if h2_depth > MAX_SNAPSHOT_DEPTH or h2_state.nodes >= MAX_JSON_NODES then
                    set h2_state.ok to no
                    set h2_state.error to "JSON sanitization exceeded size or depth limit"
                    break
                end
                set h2_state.nodes to h2_state.nodes + 1
                set h2_value to h2_task.value
                if is_text(h2_value) then
                    set h2_state.results to push(h2_state.results, CsvInspector.sanitize_structured_text(h2_value))
                else if is_number(h2_value) then
                    if CsvInspector.is_finite_number(h2_value) is no then
                        set h2_state.results to push(h2_state.results, "")
                    else
                        set h2_state.results to push(h2_state.results, h2_value)
                    end
                else if is_list(h2_value) then
                    set h2_count to length(h2_value)
                    set h2_state.stack to push(h2_state.stack, {mode: "combine_list", count: h2_count})
                    set h2_j to h2_count - 1
                    while h2_j >= 0
                        set h2_state.stack to push(h2_state.stack, {mode: "value", value: h2_value[h2_j], depth: h2_depth + 1})
                        set h2_j to h2_j - 1
                    end
                else if is_record(h2_value) then
                    set h2_keys to keys(h2_value)
                    set h2_count to length(h2_keys)
                    if h2_count > MAX_JSON_RECORD_KEYS then
                        set h2_state.ok to no
                        set h2_state.error to "JSON sanitization exceeded record key limit"
                        break
                    end
                    set h2_state.stack to push(h2_state.stack, {mode: "combine_record", keys: h2_keys})
                    set h2_j to h2_count - 1
                    while h2_j >= 0
                        set h2_state.stack to push(h2_state.stack, {mode: "value", value: collections.field(h2_value, h2_keys[h2_j]), depth: h2_depth + 1})
                        set h2_j to h2_j - 1
                    end
                else if h2_value is yes or h2_value is no or h2_value is nothing then
                    set h2_state.results to push(h2_state.results, h2_value)
                else
                    set h2_state.results to push(h2_state.results, CsvInspector.sanitize_structured_text(to_text(h2_value)))
                end
            end
        end
        if h2_state.ok is no then
            give back {ok: no, value: "", message: h2_state.error}
        end
        if length(h2_state.results) is not 1 then
            give back {ok: no, value: "", message: "JSON sanitization failed"}
        end
        give back {ok: yes, value: h2_state.results[0], message: ""}
    end

    to sanitize_table_for_json(h2_table)
        if not is_record(h2_table) or not is_list(h2_table.headers) or not is_list(h2_table.rows) then
            give back {ok: no, value: {headers: [], rows: []}, message: "invalid table for JSON sanitization"}
        end
        set h2_headers to []
        for each h2_header in h2_table.headers
            set h2_clean to CsvInspector.sanitize_json_text(h2_header)
            if h2_clean.ok is no then
                give back {ok: no, value: {headers: [], rows: []}, message: h2_clean.message}
            end
            append("h2_headers", h2_clean.value)
        end
        set h2_rows to []
        for each h2_row in h2_table.rows
            if not is_list(h2_row) then
                give back {ok: no, value: {headers: [], rows: []}, message: "invalid table for JSON sanitization"}
            end
            set h2_cells to []
            for each h2_cell in h2_row
                set h2_clean to CsvInspector.sanitize_json_text(h2_cell)
                if h2_clean.ok is no then
                    give back {ok: no, value: {headers: [], rows: []}, message: h2_clean.message}
                end
                append("h2_cells", h2_clean.value)
            end
            append("h2_rows", h2_cells)
        end
        give back {ok: yes, value: {headers: h2_headers, rows: h2_rows}, message: ""}
    end

    to sanitize_stats_for_json(h2_stats)
        if not is_list(h2_stats) then
            give back {ok: no, value: [], message: "invalid stats for JSON sanitization"}
        end
        set h2_out to []
        for each h2_stat in h2_stats
            if not is_record(h2_stat) then
                give back {ok: no, value: [], message: "invalid stats for JSON sanitization"}
            end
            set h2_name to CsvInspector.sanitize_json_text(h2_stat.name)
            if h2_name.ok is no then
                give back {ok: no, value: [], message: h2_name.message}
            end
            set h2_min to CsvInspector.sanitize_json_text(h2_stat.min)
            if h2_min.ok is no then
                give back {ok: no, value: [], message: h2_min.message}
            end
            set h2_max to CsvInspector.sanitize_json_text(h2_stat.max)
            if h2_max.ok is no then
                give back {ok: no, value: [], message: h2_max.message}
            end
            set h2_sum to CsvInspector.sanitize_json_text(h2_stat.sum)
            if h2_sum.ok is no then
                give back {ok: no, value: [], message: h2_sum.message}
            end
            set h2_mean to CsvInspector.sanitize_json_text(h2_stat.mean)
            if h2_mean.ok is no then
                give back {ok: no, value: [], message: h2_mean.message}
            end
            set h2_median to CsvInspector.sanitize_json_text(h2_stat.median)
            if h2_median.ok is no then
                give back {ok: no, value: [], message: h2_median.message}
            end
            set h2_variance to CsvInspector.sanitize_json_text(h2_stat.variance)
            if h2_variance.ok is no then
                give back {ok: no, value: [], message: h2_variance.message}
            end
            set h2_stddev to CsvInspector.sanitize_json_text(h2_stat.stddev)
            if h2_stddev.ok is no then
                give back {ok: no, value: [], message: h2_stddev.message}
            end
            set h2_top to CsvInspector.sanitize_json_text(h2_stat.top)
            if h2_top.ok is no then
                give back {ok: no, value: [], message: h2_top.message}
            end
            append("h2_out", {
                name: h2_name.value,
                count: h2_stat.count,
                present: h2_stat.present,
                missing: h2_stat.missing,
                numeric: h2_stat.numeric,
                distinct: h2_stat.distinct,
                min: h2_min.value,
                max: h2_max.value,
                sum: h2_sum.value,
                mean: h2_mean.value,
                median: h2_median.value,
                variance: h2_variance.value,
                stddev: h2_stddev.value,
                top: h2_top.value,
                top_count: h2_stat.top_count
            })
        end
        give back {ok: yes, value: h2_out, message: ""}
    end

    to render_json_result(h2_table, h2_options)
        set h2_budget_error to CsvInspector.render_budget_error(h2_table)
        if h2_budget_error is not "" then
            give back {ok: no, output: "", message: h2_budget_error}
        end
        set h2_clean_checked to CsvInspector.sanitize_table_for_json(h2_table)
        if h2_clean_checked.ok is no then
            give back {ok: no, output: "", message: "Error: render exceeds cell limit"}
        end
        set h2_clean to h2_clean_checked.value
        set h2_payload to {headers: h2_clean.headers, rows: h2_clean.rows, count: length(h2_clean.rows)}
        if h2_options is not nothing then
            if is_record(h2_options) then
                if h2_options.show_stats is yes then
                    set h2_stats_checked to CsvInspector.sanitize_stats_for_json(CsvInspector.stats(h2_table))
                    if h2_stats_checked.ok is no then
                        give back {ok: no, output: "", message: "Error: render exceeds cell limit"}
                    end
                    set h2_payload.stats to h2_stats_checked.value
                end
            end
        end
        set h2_json to nothing
        try
            set h2_json to json.stringify(h2_payload)
        catch h2_json_error
            give back {ok: no, output: "", message: "Error: render failed"}
        end
        if not is_text(h2_json) then
            give back {ok: no, output: "", message: "Error: render failed"}
        end
        give back {ok: yes, output: h2_json, message: ""}
    end

    to render_json(h2_table, h2_options)
        set h2_result to {ok: no, output: "", message: "Error: render failed"}
        try
            set h2_result to CsvInspector.render_json_result(h2_table, h2_options)
        catch h2_render_error
            set h2_result to {ok: no, output: "", message: "Error: render failed"}
        end
        if h2_result.ok is yes then
            give back h2_result.output
        end
        give back h2_result.message
    end

    to render_text_result(h2_table, h2_width)
        set h2_budget_error to CsvInspector.render_budget_error(h2_table)
        if h2_budget_error is not "" then
            give back {ok: no, output: "", message: h2_budget_error}
        end
        set h2_body to nothing
        try
            set h2_body to CsvInspector.render_with_width(h2_table, h2_width)
        catch h2_text_error
            give back {ok: no, output: "", message: "Error: render failed"}
        end
        if not is_text(h2_body) then
            give back {ok: no, output: "", message: "Error: render failed"}
        end
        give back {ok: yes, output: h2_body, message: ""}
    end

    to render_output_checked(h2_table, h2_options)
        set h2_opts to {}
        if h2_options is not nothing then
            if is_record(h2_options) then
                set h2_opts to h2_options
            end
        end
        if h2_opts.count_only is yes then
            if not is_record(h2_table) or not is_list(h2_table.rows) then
                give back {ok: no, output: "", message: "Error: render exceeds cell limit"}
            end
            give back {ok: yes, output: to_text(length(h2_table.rows)), message: ""}
        end
        set h2_output to "text"
        if h2_opts.output is not nothing then
            set h2_output to lowercase(trim(to_text(h2_opts.output)))
        end
        if h2_output is "json" then
            give back CsvInspector.render_json_result(h2_table, h2_opts)
        end
        if h2_output is "csv" then
            give back CsvInspector.render_csv_with_options_result(h2_table, h2_opts)
        end
        set h2_width to DEFAULT_MAX_WIDTH
        if h2_opts.max_width is not nothing then
            set h2_width to h2_opts.max_width
        end
        set h2_body_result to CsvInspector.render_text_result(h2_table, h2_width)
        if h2_body_result.ok is no then
            give back h2_body_result
        end
        set h2_body to h2_body_result.output
        if h2_opts.show_stats is yes then
            set h2_stats to CsvInspector.render_stats(h2_table)
            if not is_text(h2_stats) or starts_with(h2_stats, "Error: render ") then
                set h2_stats_message to "Error: render failed"
                if is_text(h2_stats) then
                    set h2_stats_message to h2_stats
                end
                give back {ok: no, output: "", message: h2_stats_message}
            end
            give back {ok: yes, output: h2_body + "\n\n" + h2_stats, message: ""}
        end
        give back {ok: yes, output: h2_body, message: ""}
    end

    to render_output(h2_table, h2_options)
        set h2_result to {ok: no, output: "", message: "Error: render failed"}
        try
            set h2_result to CsvInspector.render_output_checked(h2_table, h2_options)
        catch h2_render_error
            set h2_result to {ok: no, output: "", message: "Error: render failed"}
        end
        if h2_result.ok is yes then
            give back h2_result.output
        end
        give back h2_result.message
    end

    to render_errors(h2_errors)
        if length(h2_errors) is 0 then
            give back "No parse errors."
        end
        set h2_lines to []
        for each h2_error in h2_errors
            append("h2_lines", "row " + CsvInspector.escape_for_terminal(to_text(h2_error.row)) + ": " + CsvInspector.escape_for_terminal(to_text(h2_error.message)))
        end
        give back text.join(h2_lines, "\n")
    end

    // ---- crash-safe snapshots ---------------------------------------------
    to snapshot_table(h2_table)
        set h2_raw_headers to []
        for each h2_header in h2_table.headers
            append("h2_raw_headers", to_text(h2_header))
        end
        set h2_width to length(h2_raw_headers)
        for each h2_row in h2_table.rows
            if length(h2_row) > h2_width then
                set h2_width to length(h2_row)
            end
        end
        set h2_headers to CsvInspector.normalize_headers(h2_raw_headers, h2_width)
        set h2_rows to []
        for each h2_row in h2_table.rows
            append("h2_rows", CsvInspector.normalize_row(h2_row, h2_width))
        end
        give back {headers: h2_headers, rows: h2_rows}
    end

    to snapshot_boolean_field_valid(h2_value)
        if h2_value is yes or h2_value is no then
            give back yes
        end
        give back no
    end

    to snapshot_columns_field_valid(h2_value)
        if is_text(h2_value) then
            if length(h2_value) > MAX_SNAPSHOT_CELL_CHARS then
                give back no
            end
            give back yes
        end
        if is_list(h2_value) then
            if length(h2_value) > MAX_SNAPSHOT_COLUMNS then
                give back no
            end
            for each h2_col in h2_value
                if not is_text(h2_col) then
                    give back no
                end
                if length(h2_col) > MAX_SNAPSHOT_CELL_CHARS then
                    give back no
                end
            end
            give back yes
        end
        give back no
    end

    to snapshot_options_checked(h2_options)
        set h2_out to {}
        if h2_options is nothing then
            give back {ok: yes, options: h2_out, message: ""}
        end
        if not is_record(h2_options) then
            give back {ok: no, options: {}, message: "snapshot options must be an object"}
        end
        if h2_options.filters is not nothing then
            if not is_list(h2_options.filters) or length(h2_options.filters) > MAX_FILTERS then
                give back {ok: no, options: {}, message: "invalid snapshot filter options"}
            end
            for each h2_spec in h2_options.filters
                if CsvInspector.snapshot_filter_valid(h2_spec) is no then
                    give back {ok: no, options: {}, message: "invalid snapshot filter options"}
                end
            end
            set h2_out.filters to h2_options.filters
        end
        if h2_options.delimiter is not nothing then
            if not is_text(h2_options.delimiter) or CsvInspector.resolve_delimiter(h2_options.delimiter) is "" then
                give back {ok: no, options: {}, message: "invalid snapshot delimiter option"}
            end
            set h2_out.delimiter to h2_options.delimiter
        end
        if h2_options.has_header is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.has_header) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.has_header to h2_options.has_header
        end
        if h2_options.output is not nothing then
            if not is_text(h2_options.output) then
                give back {ok: no, options: {}, message: "invalid snapshot output option"}
            end
            set h2_output to lowercase(trim(h2_options.output))
            if h2_output is not "text" and h2_output is not "json" and h2_output is not "csv" then
                give back {ok: no, options: {}, message: "invalid snapshot output option"}
            end
            set h2_out.output to h2_output
        end
        if h2_options.count_only is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.count_only) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.count_only to h2_options.count_only
        end
        if h2_options.errors_only is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.errors_only) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.errors_only to h2_options.errors_only
        end
        if h2_options.unique_column is not nothing then
            if not is_text(h2_options.unique_column) then
                give back {ok: no, options: {}, message: "invalid snapshot column option"}
            end
            set h2_out.unique_column to h2_options.unique_column
        end
        if h2_options.offset is not nothing then
            set h2_offset to h2_options.offset
            if CsvInspector.is_finite_number(h2_offset) is no then
                give back {ok: no, options: {}, message: "invalid snapshot offset option"}
            end
            if h2_offset < 0 or math.floor(h2_offset) is not h2_offset or h2_offset > MAX_SNAPSHOT_OPTION_COUNT then
                give back {ok: no, options: {}, message: "invalid snapshot offset option"}
            end
            set h2_out.offset to h2_offset
        end
        if h2_options.limit is not nothing then
            set h2_limit to h2_options.limit
            if CsvInspector.is_finite_number(h2_limit) is no then
                give back {ok: no, options: {}, message: "invalid snapshot limit option"}
            end
            if h2_limit < 0 or math.floor(h2_limit) is not h2_limit or h2_limit > MAX_SNAPSHOT_OPTION_COUNT then
                give back {ok: no, options: {}, message: "invalid snapshot limit option"}
            end
            set h2_out.limit to h2_limit
        end
        if h2_options.sort_column is not nothing then
            if not is_text(h2_options.sort_column) then
                give back {ok: no, options: {}, message: "invalid snapshot column option"}
            end
            set h2_out.sort_column to h2_options.sort_column
        end
        if h2_options.descending is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.descending) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.descending to h2_options.descending
        end
        if h2_options.columns is not nothing then
            if CsvInspector.snapshot_columns_field_valid(h2_options.columns) is no then
                give back {ok: no, options: {}, message: "invalid snapshot columns option"}
            end
            set h2_out.columns to h2_options.columns
        end
        if h2_options.strict is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.strict) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.strict to h2_options.strict
        end
        if h2_options.show_stats is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.show_stats) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.show_stats to h2_options.show_stats
        end
        if h2_options.max_width is not nothing then
            set h2_width to h2_options.max_width
            if is_number(h2_width) and CsvInspector.is_finite_number(h2_width) and h2_width >= 0 then
                set h2_width to math.floor(h2_width)
                if h2_width > MAX_RENDER_WIDTH then
                    set h2_width to MAX_RENDER_WIDTH
                end
                set h2_out.max_width to h2_width
            else
                set h2_out.max_width to DEFAULT_MAX_WIDTH
            end
        end
        if h2_options.sanitize_csv is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.sanitize_csv) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.sanitize_csv to h2_options.sanitize_csv
        end
        if h2_options.no_backup is not nothing then
            if CsvInspector.snapshot_boolean_field_valid(h2_options.no_backup) is no then
                give back {ok: no, options: {}, message: "invalid snapshot boolean option"}
            end
            set h2_out.no_backup to h2_options.no_backup
        end
        if h2_options.lock_timeout is not nothing then
            set h2_timeout to h2_options.lock_timeout
            if is_number(h2_timeout) and CsvInspector.is_finite_number(h2_timeout) and h2_timeout >= 0 then
                if h2_timeout > MAX_LOCK_WAIT then
                    set h2_timeout to MAX_LOCK_WAIT
                end
                set h2_out.lock_timeout to h2_timeout
            else
                set h2_out.lock_timeout to 0
            end
        end
        if h2_options.lock_poll is not nothing then
            set h2_poll to h2_options.lock_poll
            if is_number(h2_poll) and CsvInspector.is_finite_number(h2_poll) and h2_poll > 0 then
                if h2_poll < MIN_LOCK_POLL then
                    set h2_poll to MIN_LOCK_POLL
                end
                if h2_poll > MAX_LOCK_WAIT then
                    set h2_poll to MAX_LOCK_WAIT
                end
                set h2_out.lock_poll to h2_poll
            else
                set h2_out.lock_poll to 0.05
            end
        end
        if CsvInspector.snapshot_options_valid(h2_out) is no then
            give back {ok: no, options: {}, message: "invalid snapshot options"}
        end
        give back {ok: yes, options: h2_out, message: ""}
    end

    to snapshot_options(h2_options)
        set h2_checked to CsvInspector.snapshot_options_checked(h2_options)
        if h2_checked.ok is no then
            give back {}
        end
        give back h2_checked.options
    end

    to backup_wanted(h2_options)
        if h2_options is nothing then
            give back yes
        end
        if h2_options.no_backup is yes then
            give back no
        end
        give back yes
    end

    to snapshot_payload_checked(h2_table, h2_meta)
        set spc_status to CsvInspector.snapshot_key_status()
        if spc_status.ok is no then
            give back {ok: no, payload: nothing, message: spc_status.message}
        end
        if spc_status.key is "" then
            if CsvInspector.snapshot_meta_allows_unkeyed(h2_meta) is no then
                give back {ok: no, payload: nothing, message: "authenticated snapshot key required (set CSV_INSPECTOR_SNAPSHOT_KEY or explicitly allow unkeyed snapshots)"}
            end
        end
        give back CsvInspector.snapshot_payload_checked_value(h2_table, h2_meta, spc_status.key)
    end

    to snapshot_payload_checked_with_key(h2_table, h2_meta, spck_key)
        if CsvInspector.snapshot_input_within_limits(h2_table) is no then
            give back {ok: no, payload: nothing, message: "snapshot exceeds size limit"}
        end
        if not is_text(spck_key) or spck_key is "" then
            give back {ok: no, payload: nothing, message: "invalid snapshot key: snapshot key must be non-empty"}
        end
        set spck_checked to CsvInspector.snapshot_key_validate_value(spck_key)
        if spck_checked.ok is no then
            give back {ok: no, payload: nothing, message: "invalid snapshot key: " + spck_checked.message}
        end
        give back CsvInspector.snapshot_payload_checked_value(h2_table, h2_meta, spck_checked.key)
    end

    to snapshot_payload_checked_value(h2_table, h2_meta, spck_key)
        if not is_text(spck_key) then
            give back {ok: no, payload: nothing, message: "invalid snapshot key"}
        end
        if CsvInspector.snapshot_input_within_limits(h2_table) is no then
            give back {ok: no, payload: nothing, message: "snapshot exceeds size limit"}
        end
        set h2_source to ""
        set h2_delimiter to ","
        set h2_has_header to yes
        set h2_saved_options to {}
        if h2_meta is not nothing then
            if not is_record(h2_meta) then
                give back {ok: no, payload: nothing, message: "invalid snapshot metadata"}
            end
            if h2_meta.source is not nothing then
                if not is_text(h2_meta.source) then
                    give back {ok: no, payload: nothing, message: "invalid snapshot source metadata"}
                end
                set h2_source to h2_meta.source
            end
            if h2_meta.delimiter is not nothing then
                if not is_text(h2_meta.delimiter) or CsvInspector.resolve_delimiter(h2_meta.delimiter) is "" then
                    give back {ok: no, payload: nothing, message: "invalid snapshot delimiter metadata"}
                end
                set h2_delimiter to h2_meta.delimiter
            end
            if h2_meta.has_header is not nothing then
                if CsvInspector.snapshot_boolean_field_valid(h2_meta.has_header) is no then
                    give back {ok: no, payload: nothing, message: "invalid snapshot header metadata"}
                end
                set h2_has_header to h2_meta.has_header
            end
            if h2_meta.saved_options is not nothing then
                set h2_options_checked to CsvInspector.snapshot_options_checked(h2_meta.saved_options)
                if h2_options_checked.ok is no then
                    give back {ok: no, payload: nothing, message: h2_options_checked.message}
                end
                set h2_saved_options to h2_options_checked.options
            end
        end
        set h2_table_payload to CsvInspector.snapshot_table(h2_table)
        set h2_table_json to ""
        try
            set h2_table_json to json.stringify(h2_table_payload)
        catch h2_table_json_error
            give back {ok: no, payload: nothing, message: "cannot format snapshot"}
        end
        if not is_text(h2_table_json) or CsvInspector.text_strict_utf8_valid(h2_table_json) is no then
            give back {ok: no, payload: nothing, message: "cannot format snapshot"}
        end
        set h2_table_json_bytes to CsvInspector.text_byte_length_safe(h2_table_json)
        if h2_table_json_bytes < 0 then
            give back {ok: no, payload: nothing, message: "cannot format snapshot"}
        end
        if h2_table_json_bytes > MAX_SNAPSHOT_BYTES then
            give back {ok: no, payload: nothing, message: "snapshot exceeds size limit"}
        end
        set h2_source_hash to CsvInspector.snapshot_table_hash_value(h2_table_json, spck_key)
        if h2_source_hash is "" then
            give back {ok: no, payload: nothing, message: "invalid snapshot key"}
        end
        give back {ok: yes, payload: {version: SNAPSHOT_VERSION, app: APP_NAME, app_version: APP_VERSION, saved_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"), source: h2_source, source_hash: h2_source_hash, delimiter: h2_delimiter, has_header: h2_has_header, table: h2_table_payload, options: h2_saved_options}, message: ""}
    end

    to snapshot_payload(h2_table, h2_meta)
        set h2_checked to CsvInspector.snapshot_payload_checked(h2_table, h2_meta)
        if h2_checked.ok is no then
            give back nothing
        end
        give back h2_checked.payload
    end

    to format_snapshot_checked_with_key(h2_snapshot, h2_key)
        set fsck_key_check to CsvInspector.snapshot_key_validate_value(h2_key)
        if fsck_key_check.ok is no then
            give back {ok: no, content: "", message: "invalid snapshot key: " + fsck_key_check.message}
        end
        if fsck_key_check.key is "" then
            give back {ok: no, content: "", message: "invalid snapshot key: snapshot key must be non-empty"}
        end
        give back CsvInspector.format_snapshot_checked_value(h2_snapshot, h2_key)
    end

    to format_snapshot_checked_value(h2_snapshot, h2_key)
        // With CSV_INSPECTOR_SNAPSHOT_KEY configured (or an explicit key),
        // the checksum and table hash are HMAC-SHA256 tags (key material
        // never enters the snapshot). Without a key they remain explicitly
        // untrusted corruption checks. Invalid key material fails closed
        // instead of silently downgrading to an unkeyed checksum.
        set fsck_effective_key to ""
        if is_text(h2_key) and h2_key is not "" then
            set fsck_key_checked to CsvInspector.snapshot_key_validate_value(h2_key)
            if fsck_key_checked.ok is no then
                give back {ok: no, content: "", message: "invalid snapshot key: " + fsck_key_checked.message}
            end
            set fsck_effective_key to fsck_key_checked.key
        end
        try
            set h2_body to json.stringify(h2_snapshot)
            if not is_text(h2_body) then
                give back {ok: no, content: "", message: "cannot format snapshot"}
            end
            if CsvInspector.text_strict_utf8_valid(h2_body) is no then
                give back {ok: no, content: "", message: "cannot format snapshot"}
            end
            set h2_tag to CsvInspector.snapshot_checksum_value(h2_body, fsck_effective_key)
            if h2_tag is "" then
                give back {ok: no, content: "", message: "cannot authenticate snapshot: invalid snapshot key or snapshot data"}
            end
            give back {ok: yes, content: h2_tag + " " + h2_body + "\n", message: ""}
        catch h2_format_error
            give back {ok: no, content: "", message: "cannot format snapshot"}
        end
    end

    to format_snapshot_with_key(h2_snapshot, h2_key)
        set fswk_result to CsvInspector.format_snapshot_checked_with_key(h2_snapshot, h2_key)
        if fswk_result.ok is no then
            give back ""
        end
        give back fswk_result.content
    end

    to format_snapshot_checked(h2_snapshot)
        set fsc_status to CsvInspector.snapshot_key_status()
        if fsc_status.ok is no then
            give back {ok: no, content: "", message: fsc_status.message}
        end
        if fsc_status.key is "" then
            give back {ok: no, content: "", message: "authenticated snapshot key required (set CSV_INSPECTOR_SNAPSHOT_KEY or use explicit unkeyed helpers)"}
        end
        give back CsvInspector.format_snapshot_checked_with_key(h2_snapshot, fsc_status.key)
    end

    to format_snapshot(h2_snapshot)
        set fs_result to CsvInspector.format_snapshot_checked(h2_snapshot)
        if fs_result.ok is no then
            give back ""
        end
        give back fs_result.content
    end

    to format_snapshot_unkeyed(h2_snapshot)
        set fsu_result to CsvInspector.format_snapshot_checked_value(h2_snapshot, "")
        if fsu_result.ok is no then
            give back ""
        end
        give back fsu_result.content
    end

    to unique_temp_path(h2_base, h2_tag)
        // Atomically reserve the returned path; never check-then-use.
        give back CsvInspector.reserve_exclusive_temp(h2_base, h2_tag, "")
    end

    to reserve_exclusive_temp(h2_base, h2_tag, h2_content)
        set ret_pid to CsvInspector.current_pid()
        set h2_now to time.now()
        set h2_counter to 0
        while h2_counter < 200
            set h2_candidate to h2_base + "." + h2_tag + "." + to_text(ret_pid) + "." + to_text(h2_now.seconds) + "." + to_text(h2_now.nanoseconds) + "." + to_text(h2_counter) + "." + uuid.generate() + ".tmp"
            set h2_created to no
            try
                set h2_created to files.create_exclusive(h2_candidate, h2_content)
            catch h2_error
                set h2_created to no
            end
            if h2_created is yes then
                give back h2_candidate
            end
            set h2_counter to h2_counter + 1
        end
        give back ""
    end

    to remove_file_quiet(h2_path)
        if not is_text(h2_path) then
            give back nothing
        end
        if trim(h2_path) is "" then
            give back nothing
        end
        if files.exists(h2_path) is no then
            give back nothing
        end
        try
            files.delete(h2_path)
        catch error
            give back nothing
        end
        give back nothing
    end

    to reserve_quarantine_path(h2_base, h2_content)
        if not is_text(h2_base) then
            give back ""
        end
        if trim(h2_base) is "" then
            give back ""
        end
        if not is_text(h2_content) then
            give back ""
        end
        // Reserve the destination atomically with create_exclusive. Never
        // check-then-rename, and never write over an existing path.
        if CsvInspector.lstat_optional(h2_base) is nothing then
            set h2_base_created to no
            try
                set h2_base_created to files.create_exclusive(h2_base, h2_content)
            catch h2_base_error
                set h2_base_created to no
            end
            if h2_base_created is yes then
                give back h2_base
            end
        end
        set h2_now to time.now()
        set h2_counter to 0
        while h2_counter < 1000
            set h2_candidate to h2_base + "." + to_text(h2_now.nanoseconds)
            if h2_counter > 0 then
                set h2_candidate to h2_candidate + "." + to_text(h2_counter)
            end
            set h2_created to no
            try
                set h2_created to files.create_exclusive(h2_candidate, h2_content)
            catch h2_create_error
                set h2_created to no
            end
            if h2_created is yes then
                give back h2_candidate
            end
            set h2_counter to h2_counter + 1
        end
        give back ""
    end

    to unique_quarantine_path(h2_base)
        // Atomically reserve a unique quarantine path (with empty placeholder
        // content) so callers cannot race a later check-then-use.
        give back CsvInspector.reserve_quarantine_path(h2_base, "")
    end

    to snapshot_input_within_limits(h2_table)
        if h2_table is nothing or not is_record(h2_table) then
            give back no
        end
        if not is_list(h2_table.headers) or not is_list(h2_table.rows) then
            give back no
        end
        set h2_header_count to length(h2_table.headers)
        set h2_row_count to length(h2_table.rows)
        if h2_header_count > MAX_SNAPSHOT_COLUMNS or h2_row_count > MAX_SNAPSHOT_ROWS then
            give back no
        end
        // Reject normalized-cell amplification before walking rows. Later
        // rows may widen the normalized width, which is checked below too.
        if h2_header_count + h2_row_count * h2_header_count > MAX_SNAPSHOT_CELLS then
            give back no
        end
        set h2_width to h2_header_count
        set h2_total to 1024
        for each h2_header in h2_table.headers
            set h2_text to to_text(h2_header)
            if length(h2_text) > MAX_SNAPSHOT_CELL_CHARS then
                give back no
            end
            set h2_total to h2_total + CsvInspector.snapshot_json_text_bytes(h2_text) + 1
            if h2_total > MAX_SNAPSHOT_BYTES then
                give back no
            end
        end
        for each h2_row in h2_table.rows
            if not is_list(h2_row) then
                give back no
            end
            set h2_row_width to length(h2_row)
            if h2_row_width > MAX_SNAPSHOT_COLUMNS then
                give back no
            end
            if h2_row_width > h2_width then
                set h2_width to h2_row_width
            end
            if h2_header_count + h2_row_count * h2_width > MAX_SNAPSHOT_CELLS then
                give back no
            end
        end
        if h2_header_count + h2_row_count * h2_width > MAX_SNAPSHOT_CELLS then
            give back no
        end
        // Budget the serialized UTF-8/JSON-escaped form, including cells that
        // normalize_row will pad with empty strings, before snapshot_table
        // materializes rows or any payload is hashed/formatted.
        for each h2_row in h2_table.rows
            set h2_row_width to length(h2_row)
            set h2_total to h2_total + 4
            if h2_total > MAX_SNAPSHOT_BYTES then
                give back no
            end
            for each h2_cell in h2_row
                set h2_text to to_text(h2_cell)
                if length(h2_text) > MAX_SNAPSHOT_CELL_CHARS then
                    give back no
                end
                set h2_total to h2_total + CsvInspector.snapshot_json_text_bytes(h2_text) + 1
                if h2_total > MAX_SNAPSHOT_BYTES then
                    give back no
                end
            end
            if h2_width > h2_row_width then
                set h2_total to h2_total + (h2_width - h2_row_width) * 3
                if h2_total > MAX_SNAPSHOT_BYTES then
                    give back no
                end
            end
        end
        give back yes
    end

    to save_snapshot_with_key(h2_path, h2_table, h2_meta, h2_key)
        set swk_safe_path to CsvInspector.escape_for_terminal(h2_path)
        set swk_key_checked to CsvInspector.snapshot_key_validate_value(h2_key)
        if swk_key_checked.ok is no then
            give back {ok: no, message: "cannot write snapshot " + swk_safe_path + ": invalid snapshot key: " + swk_key_checked.message}
        end
        if swk_key_checked.key is "" then
            give back {ok: no, message: "cannot write snapshot " + swk_safe_path + ": invalid snapshot key: snapshot key must be non-empty"}
        end
        give back CsvInspector.save_snapshot_with_key_value(h2_path, h2_table, h2_meta, swk_key_checked.key)
    end

    to save_snapshot(h2_path, h2_table, h2_meta)
        set ss_key_status to CsvInspector.snapshot_key_status()
        if ss_key_status.ok is no then
            if is_text(h2_path) and trim(h2_path) is not "" then
                give back {ok: no, message: "cannot write snapshot " + CsvInspector.escape_for_terminal(h2_path) + ": " + ss_key_status.message}
            end
            give back {ok: no, message: ss_key_status.message}
        end
        if ss_key_status.key is "" then
            if CsvInspector.snapshot_meta_allows_unkeyed(h2_meta) is no then
                if is_text(h2_path) and trim(h2_path) is not "" then
                    give back {ok: no, message: "cannot write snapshot " + CsvInspector.escape_for_terminal(h2_path) + ": authenticated snapshot key required (set CSV_INSPECTOR_SNAPSHOT_KEY or explicitly allow unkeyed snapshots)"}
                end
                give back {ok: no, message: "authenticated snapshot key required (set CSV_INSPECTOR_SNAPSHOT_KEY or explicitly allow unkeyed snapshots)"}
            end
        end
        give back CsvInspector.save_snapshot_with_key_value(h2_path, h2_table, h2_meta, ss_key_status.key)
    end

    to save_snapshot_unkeyed(h2_path, h2_table, h2_meta)
        // Explicit unauthenticated opt-in helper: metadata is still validated
        // exactly as on the default path.
        give back CsvInspector.save_snapshot_with_key_value(h2_path, h2_table, h2_meta, "")
    end

    to save_snapshot_with_key_value(h2_path, h2_table, h2_meta, ssk_key)
        set h2_safe_path to CsvInspector.escape_for_terminal(h2_path)
        if not is_text(h2_path) then
            give back {ok: no, message: "no snapshot path given"}
        end
        if trim(h2_path) is "" then
            give back {ok: no, message: "no snapshot path given"}
        end
        if CsvInspector.snapshot_input_within_limits(h2_table) is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": snapshot exceeds size limit"}
        end
        set h2_make_backup to yes
        if h2_meta is not nothing then
            if not is_record(h2_meta) then
                give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": invalid snapshot metadata"}
            end
            if h2_meta.backup is not nothing then
                if CsvInspector.snapshot_boolean_field_valid(h2_meta.backup) is no then
                    give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": invalid snapshot metadata"}
                end
                if h2_meta.backup is no then
                    set h2_make_backup to no
                end
            end
        end
        set h2_payload_checked to CsvInspector.snapshot_payload_checked_value(h2_table, h2_meta, ssk_key)
        if h2_payload_checked.ok is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": " + h2_payload_checked.message}
        end
        set h2_payload to h2_payload_checked.payload
        if CsvInspector.snapshot_valid(h2_payload) is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": invalid snapshot metadata"}
        end
        set h2_expected_source_hash to CsvInspector.snapshot_table_hash_value(json.stringify(h2_payload.table), ssk_key)
        if CsvInspector.checksum_digest_equal(h2_expected_source_hash, h2_payload.source_hash) is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": snapshot table hash mismatch"}
        end
        set h2_formatted to CsvInspector.format_snapshot_checked_value(h2_payload, ssk_key)
        if h2_formatted.ok is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": " + h2_formatted.message}
        end
        set h2_content to h2_formatted.content
        if CsvInspector.text_strict_utf8_valid(h2_content) is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": snapshot is not valid UTF-8"}
        end
        set h2_content_bytes to CsvInspector.text_byte_length_safe(h2_content)
        if h2_content_bytes < 0 then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": snapshot is not valid UTF-8"}
        end
        if h2_content_bytes > MAX_SNAPSHOT_BYTES then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": snapshot exceeds size limit"}
        end
        set h2_roundtrip to CsvInspector.parse_snapshot_text_value(h2_content, ssk_key)
        if h2_roundtrip.ok is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": " + h2_roundtrip.message}
        end
        if CsvInspector.snapshot_valid(h2_roundtrip.payload) is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": invalid snapshot metadata"}
        end
        if CsvInspector.checksum_digest_equal(CsvInspector.snapshot_table_hash_value(json.stringify(h2_roundtrip.payload.table), ssk_key), h2_roundtrip.payload.source_hash) is no then
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": snapshot table hash mismatch"}
        end
        set h2_existing_target to CsvInspector.lstat_optional(h2_path)
        if h2_existing_target is not nothing then
            if h2_existing_target.is_symlink is yes or h2_existing_target.kind is not "file" then
                give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": target is not a regular file"}
            end
        end
        set h2_backup to h2_path + ".bak"
        set h2_existing_backup to CsvInspector.lstat_optional(h2_backup)
        if h2_existing_backup is not nothing then
            if h2_existing_backup.is_symlink is yes or h2_existing_backup.kind is not "file" then
                give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": backup is not a regular file"}
            end
        end
        set h2_temporary to ""
        set h2_backup_temporary to ""
        try
            if h2_make_backup is yes and h2_existing_target is not nothing then
                set h2_old_read to CsvInspector.read_text_bounded(h2_path, MAX_SNAPSHOT_BYTES)
                if h2_old_read.ok is yes then
                    set h2_old_loaded to CsvInspector.parse_snapshot_text_value(h2_old_read.text, ssk_key)
                    set h2_old_valid to no
                    if h2_old_loaded.ok is yes then
                        if CsvInspector.snapshot_valid(h2_old_loaded.payload) is yes then
                            set h2_old_actual_hash to CsvInspector.snapshot_table_hash_value(json.stringify(h2_old_loaded.payload.table), ssk_key)
                            set h2_old_expected_hash to h2_old_loaded.payload.source_hash
                            if CsvInspector.checksum_digest_equal(h2_old_actual_hash, h2_old_expected_hash) is yes then
                                set h2_old_valid to yes
                            end
                        end
                    end
                    if h2_old_valid is yes then
                        set h2_backup_temporary to CsvInspector.reserve_exclusive_temp(h2_path, "backup", h2_old_read.text)
                        if h2_backup_temporary is "" then
                            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": cannot create backup temporary file"}
                        end
                        files.rename(h2_backup_temporary, h2_backup)
                    end
                end
            end
            set h2_temporary to CsvInspector.reserve_exclusive_temp(h2_path, "write", h2_content)
            if h2_temporary is "" then
                CsvInspector.remove_file_quiet(h2_backup_temporary)
                give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": cannot create temporary file"}
            end
            files.rename(h2_temporary, h2_path)
        catch error of Error h2_problem
            CsvInspector.remove_file_quiet(h2_temporary)
            CsvInspector.remove_file_quiet(h2_backup_temporary)
            give back {ok: no, message: "cannot write snapshot " + h2_safe_path + ": " + CsvInspector.escape_for_terminal(h2_problem.message)}
        end
        give back {ok: yes, message: ""}
    end

    to parse_snapshot_line_with_key(h2_line, psl_key)
        if not is_text(psl_key) or psl_key is "" then
            give back {ok: no, payload: nothing, message: "invalid snapshot key: snapshot key must be non-empty"}
        end
        give back CsvInspector.parse_snapshot_line_value(h2_line, psl_key)
    end

    to parse_snapshot_line_value(h2_line, psl_key)
        if not is_text(psl_key) then
            give back {ok: no, payload: nothing, message: "invalid snapshot key: snapshot key must be text"}
        end
        set psl_effective_key to ""
        if psl_key is not "" then
            set psl_key_checked to CsvInspector.snapshot_key_validate_value(psl_key)
            if psl_key_checked.ok is no then
                give back {ok: no, payload: nothing, message: "invalid snapshot key: " + psl_key_checked.message}
            end
            set psl_effective_key to psl_key_checked.key
        end
        if not is_text(h2_line) then
            give back {ok: no, payload: nothing, message: "snapshot is empty"}
        end
        if CsvInspector.text_strict_utf8_valid(h2_line) is no then
            give back {ok: no, payload: nothing, message: "snapshot is not valid UTF-8"}
        end
        if trim(h2_line) is "" then
            give back {ok: no, payload: nothing, message: "snapshot is empty"}
        end
        if length(h2_line) > MAX_SNAPSHOT_BYTES + 128 then
            give back {ok: no, payload: nothing, message: "snapshot exceeds size limit"}
        end
        set h2_separator to text.index_of(h2_line, " ")
        if h2_separator is nothing then
            give back {ok: no, payload: nothing, message: "snapshot has no checksum"}
        end
        if h2_separator is 0 then
            give back {ok: no, payload: nothing, message: "snapshot has no checksum"}
        end
        set h2_checksum to text.slice(h2_line, 0, h2_separator)
        set h2_body to text.slice(h2_line, h2_separator + 1, length(h2_line) - h2_separator - 1)
        if CsvInspector.is_sha256_hex(h2_checksum) is no then
            give back {ok: no, payload: nothing, message: "snapshot checksum mismatch"}
        end
        set h2_actual_checksum to CsvInspector.snapshot_checksum_value(h2_body, psl_effective_key)
        if CsvInspector.checksum_digest_equal(h2_actual_checksum, h2_checksum) is no then
            give back {ok: no, payload: nothing, message: "snapshot checksum mismatch"}
        end
        set h2_body_bytes to CsvInspector.text_byte_length_safe(h2_body)
        if h2_body_bytes < 0 then
            give back {ok: no, payload: nothing, message: "snapshot is not valid UTF-8"}
        end
        if h2_body_bytes > MAX_SNAPSHOT_BYTES then
            give back {ok: no, payload: nothing, message: "snapshot exceeds size limit"}
        end
        if CsvInspector.json_text_within_budget(h2_body, MAX_SNAPSHOT_DEPTH, MAX_JSON_NODES) is no then
            give back {ok: no, payload: nothing, message: "snapshot exceeds structure limits"}
        end
        set h2_payload to nothing
        try
            set h2_payload to json.parse(h2_body)
        catch error
            give back {ok: no, payload: nothing, message: "snapshot is not valid JSON"}
        end
        if CsvInspector.json_budget(h2_payload, 0) < 0 then
            give back {ok: no, payload: nothing, message: "snapshot exceeds structure limits"}
        end
        if not is_record(h2_payload) then
            give back {ok: no, payload: nothing, message: "snapshot payload is not an object"}
        end
        give back {ok: yes, payload: h2_payload, message: ""}
    end

    to parse_snapshot_text_with_key(h2_text, pst_key)
        if not is_text(pst_key) or pst_key is "" then
            give back {ok: no, payload: nothing, message: "invalid snapshot key: snapshot key must be non-empty"}
        end
        give back CsvInspector.parse_snapshot_text_value(h2_text, pst_key)
    end

    to parse_snapshot_text_value(h2_text, pst_key)
        if not is_text(h2_text) then
            give back {ok: no, payload: nothing, message: "snapshot is empty"}
        end
        if CsvInspector.text_strict_utf8_valid(h2_text) is no then
            give back {ok: no, payload: nothing, message: "snapshot is not valid UTF-8"}
        end
        if trim(h2_text) is "" then
            give back {ok: no, payload: nothing, message: "snapshot is empty"}
        end
        if CsvInspector.text_utf8_within_limit(h2_text, MAX_SNAPSHOT_BYTES) is no then
            give back {ok: no, payload: nothing, message: "snapshot exceeds size limit"}
        end
        // Do not split the whole payload: a newline flood inside the byte
        // limit would materialize millions of list entries. Parse the first
        // line and verify the remaining bytes are only whitespace.
        set h2_newline to text.index_of(h2_text, "\n")
        set h2_first_line to h2_text
        set h2_trailing to ""
        if h2_newline is not nothing then
            set h2_first_line to text.slice(h2_text, 0, h2_newline)
            set h2_trailing to text.slice(h2_text, h2_newline + 1, length(h2_text) - h2_newline - 1)
        end
        if trim(h2_trailing) is not "" then
            give back {ok: no, payload: nothing, message: "snapshot has trailing data"}
        end
        give back CsvInspector.parse_snapshot_line_value(trim(h2_first_line), pst_key)
    end

    to parse_snapshot_line(psnl_input_line)
        // snapshot_key_status() reads /proc/self/environ and may reuse the
        // shared h2_text/h2_line bindings, so keep this input in a distinct
        // binding that nested calls cannot clobber.
        set psnl_line_value to psnl_input_line
        set ps_line_key_status to CsvInspector.snapshot_key_status()
        if ps_line_key_status.ok is no then
            give back {ok: no, payload: nothing, message: ps_line_key_status.message}
        end
        if ps_line_key_status.key is "" then
            give back {ok: no, payload: nothing, message: "authenticated snapshot key required (set CSV_INSPECTOR_SNAPSHOT_KEY or use explicit unkeyed helpers)"}
        end
        set ps_line_key to ps_line_key_status.key
        give back CsvInspector.parse_snapshot_line_value(psnl_line_value, ps_line_key)
    end

    to parse_snapshot_line_unkeyed(psnlu_input_line)
        give back CsvInspector.parse_snapshot_line_value(psnlu_input_line, "")
    end

    to parse_snapshot_text(psnt_input_text)
        set psnt_text_value to psnt_input_text
        set ps_text_key_status to CsvInspector.snapshot_key_status()
        if ps_text_key_status.ok is no then
            give back {ok: no, payload: nothing, message: ps_text_key_status.message}
        end
        if ps_text_key_status.key is "" then
            give back {ok: no, payload: nothing, message: "authenticated snapshot key required (set CSV_INSPECTOR_SNAPSHOT_KEY or use explicit unkeyed helpers)"}
        end
        set ps_text_key to ps_text_key_status.key
        give back CsvInspector.parse_snapshot_text_value(psnt_text_value, ps_text_key)
    end

    to parse_snapshot_text_unkeyed(psntu_input_text)
        give back CsvInspector.parse_snapshot_text_value(psntu_input_text, "")
    end

    to is_sha256_hex(sv_text)
        if not is_text(sv_text) then
            give back no
        end
        if length(sv_text) is not 64 then
            give back no
        end
        try
            if regex.is_match(sv_text, "\\A[0-9a-fA-F]+\\z") is yes then
                give back yes
            end
        catch error
            give back no
        end
        give back no
    end

    to snapshot_headers_unique(sv_headers)
        set sv_seen to collections.defaultdict(no)
        for each sv_header in sv_headers
            set sv_key to lowercase(sv_header)
            if collections.get(sv_seen, sv_key).value is yes then
                give back no
            end
            set sv_seen to collections.put(sv_seen, sv_key, yes)
        end
        give back yes
    end

    to snapshot_scalar_valid(sv_value)
        if is_text(sv_value) then
            give back CsvInspector.text_strict_utf8_valid(sv_value)
        end
        if is_number(sv_value) then
            if CsvInspector.is_finite_number(sv_value) is yes then
                give back yes
            end
            give back no
        end
        if sv_value is yes or sv_value is no or sv_value is nothing then
            give back yes
        end
        give back no
    end

    to snapshot_filter_valid(sv_spec)
        if not is_record(sv_spec) then
            give back no
        end
        set sv_has_column to no
        set sv_has_value to no
        for each sv_key in keys(sv_spec)
            if sv_key is "column" then
                set sv_has_column to yes
            end
            if sv_key is "value" then
                set sv_has_value to yes
            end
            if sv_key is not "column" and sv_key is not "operator" and sv_key is not "value" then
                give back no
            end
        end
        if sv_has_column is no or sv_has_value is no then
            give back no
        end
        if sv_spec.column is nothing then
            give back no
        end
        if not is_text(sv_spec.column) then
            give back no
        end
        if trim(sv_spec.column) is "" then
            give back no
        end
        if sv_spec.operator is not nothing and not is_text(sv_spec.operator) then
            give back no
        end
        if CsvInspector.snapshot_scalar_valid(sv_spec.value) is no then
            give back no
        end
        give back yes
    end

    to snapshot_options_valid(sv_options)
        if sv_options is nothing then
            give back yes
        end
        if not is_record(sv_options) then
            give back no
        end
        set sv_keys to keys(sv_options)
        if length(sv_keys) > 64 then
            give back no
        end
        for each sv_key in sv_keys
            set sv_value to collections.field(sv_options, sv_key)
            if sv_key is "filters" then
                if not is_list(sv_value) then
                    give back no
                end
                if length(sv_value) > MAX_FILTERS then
                    give back no
                end
                for each sv_spec in sv_value
                    if CsvInspector.snapshot_filter_valid(sv_spec) is no then
                        give back no
                    end
                end
            else if sv_key is "delimiter" then
                if not is_text(sv_value) then
                    give back no
                end
                if CsvInspector.resolve_delimiter(sv_value) is "" then
                    give back no
                end
            else if sv_key is "has_header" or sv_key is "strict" or sv_key is "show_stats" or sv_key is "sanitize_csv" or sv_key is "no_backup" or sv_key is "count_only" or sv_key is "errors_only" or sv_key is "descending" then
                if sv_value is not yes and sv_value is not no then
                    give back no
                end
            else if sv_key is "output" then
                if not is_text(sv_value) then
                    give back no
                end
                set sv_output to lowercase(trim(sv_value))
                if sv_output is not "text" and sv_output is not "json" and sv_output is not "csv" then
                    give back no
                end
            else if sv_key is "columns" then
                if is_text(sv_value) then
                    set sv_columns_ok to yes
                    if length(sv_value) > MAX_SNAPSHOT_CELL_CHARS then
                        set sv_columns_ok to no
                    end
                else if is_list(sv_value) then
                    set sv_columns_ok to yes
                    if length(sv_value) > MAX_SNAPSHOT_COLUMNS then
                        set sv_columns_ok to no
                    end
                    for each sv_col in sv_value
                        if not is_text(sv_col) then
                            set sv_columns_ok to no
                        else if length(sv_col) > MAX_SNAPSHOT_CELL_CHARS then
                            set sv_columns_ok to no
                        end
                    end
                else
                    set sv_columns_ok to no
                end
                if sv_columns_ok is no then
                    give back no
                end
            else if sv_key is "unique_column" or sv_key is "sort_column" then
                if not is_text(sv_value) then
                    give back no
                end
            else if sv_key is "offset" or sv_key is "limit" then
                if CsvInspector.is_finite_number(sv_value) is no then
                    give back no
                end
                if math.floor(sv_value) is not sv_value then
                    give back no
                end
                if sv_value < 0 or sv_value > MAX_SNAPSHOT_OPTION_COUNT then
                    give back no
                end
            else if sv_key is "max_width" then
                if CsvInspector.is_finite_number(sv_value) is no then
                    give back no
                end
                if math.floor(sv_value) is not sv_value then
                    give back no
                end
                if sv_value < 0 or sv_value > MAX_RENDER_WIDTH then
                    give back no
                end
            else if sv_key is "lock_timeout" then
                if CsvInspector.is_finite_number(sv_value) is no then
                    give back no
                end
                if sv_value < 0 or sv_value > MAX_LOCK_WAIT then
                    give back no
                end
            else if sv_key is "lock_poll" then
                if CsvInspector.is_finite_number(sv_value) is no then
                    give back no
                end
                if sv_value <= 0 or sv_value > MAX_LOCK_WAIT then
                    give back no
                end
                if sv_value < MIN_LOCK_POLL then
                    give back no
                end
            else
                give back no
            end
        end
        give back yes
    end

    to optional_snapshot_fields_valid(h2_payload)
        // Untrusted snapshot metadata must never authorize its own unkeyed
        // acceptance; reject any self-authorization fields outright.
        if h2_payload.allow_unkeyed is not nothing or h2_payload.allow_unkeyed_snapshot is not nothing or h2_payload.allow_unkeyed_snapshots is not nothing then
            give back no
        end
        if h2_payload.app_version is not nothing then
            if not is_text(h2_payload.app_version) or CsvInspector.text_strict_utf8_valid(h2_payload.app_version) is no then
                give back no
            end
        end
        if h2_payload.saved_at is not nothing then
            if not is_text(h2_payload.saved_at) or CsvInspector.text_strict_utf8_valid(h2_payload.saved_at) is no then
                give back no
            end
        end
        if h2_payload.source is not nothing then
            if not is_text(h2_payload.source) or CsvInspector.text_strict_utf8_valid(h2_payload.source) is no then
                give back no
            end
        end
        if h2_payload.delimiter is not nothing then
            if not is_text(h2_payload.delimiter) or CsvInspector.text_strict_utf8_valid(h2_payload.delimiter) is no then
                give back no
            end
            if CsvInspector.resolve_delimiter(h2_payload.delimiter) is "" then
                give back no
            end
        end
        if h2_payload.has_header is not nothing then
            if h2_payload.has_header is not yes and h2_payload.has_header is not no then
                give back no
            end
        end
        if CsvInspector.snapshot_options_valid(h2_payload.options) is no then
            give back no
        end
        if h2_payload.source_hash is nothing then
            give back no
        end
        if CsvInspector.is_sha256_hex(h2_payload.source_hash) is no then
            give back no
        end
        give back yes
    end

    to snapshot_valid(h2_payload)
        if not is_record(h2_payload) then
            give back no
        end
        if CsvInspector.json_budget(h2_payload, 0) < 0 then
            give back no
        end
        if not is_number(h2_payload.version) or h2_payload.version is not SNAPSHOT_VERSION then
            give back no
        end
        if not is_text(h2_payload.app) or h2_payload.app is not APP_NAME then
            give back no
        end
        if CsvInspector.optional_snapshot_fields_valid(h2_payload) is no then
            give back no
        end
        if not is_record(h2_payload.table) then
            give back no
        end
        if not is_list(h2_payload.table.headers) or not is_list(h2_payload.table.rows) then
            give back no
        end
        set h2_header_count to length(h2_payload.table.headers)
        set h2_row_count to length(h2_payload.table.rows)
        if h2_header_count > MAX_SNAPSHOT_COLUMNS or h2_row_count > MAX_SNAPSHOT_ROWS then
            give back no
        end
        if h2_header_count is 0 and h2_row_count > 0 then
            give back no
        end
        if h2_header_count + h2_row_count * h2_header_count > MAX_SNAPSHOT_CELLS then
            give back no
        end
        for each h2_header in h2_payload.table.headers
            if not is_text(h2_header) then
                give back no
            end
            if trim(h2_header) is "" then
                give back no
            end
            if length(h2_header) > MAX_SNAPSHOT_CELL_CHARS then
                give back no
            end
        end
        if CsvInspector.snapshot_headers_unique(h2_payload.table.headers) is no then
            give back no
        end
        for each h2_row in h2_payload.table.rows
            if not is_list(h2_row) then
                give back no
            end
            if length(h2_row) is not h2_header_count then
                give back no
            end
            for each h2_cell in h2_row
                if not is_text(h2_cell) then
                    give back no
                end
                if CsvInspector.text_strict_utf8_valid(h2_cell) is no then
                    give back no
                end
                if length(h2_cell) > MAX_SNAPSHOT_CELL_CHARS then
                    give back no
                end
            end
        end
        give back yes
    end

    to read_snapshot_file_with_key(h2_path, h2_key)
        if not is_text(h2_key) or h2_key is "" then
            give back {ok: no, payload: nothing, table: nothing, message: "invalid snapshot key: snapshot key must be non-empty"}
        end
        give back CsvInspector.read_snapshot_file_value(h2_path, h2_key)
    end

    to read_snapshot_file_value(h2_path, h2_key)
        if not is_text(h2_key) then
            give back {ok: no, payload: nothing, table: nothing, message: "invalid snapshot key: snapshot key must be text"}
        end
        set rsfk_effective_key to ""
        if h2_key is not "" then
            set rsfk_key_checked to CsvInspector.snapshot_key_validate_value(h2_key)
            if rsfk_key_checked.ok is no then
                give back {ok: no, payload: nothing, table: nothing, message: "invalid snapshot key: " + rsfk_key_checked.message}
            end
            set rsfk_effective_key to rsfk_key_checked.key
        end
        if not is_text(h2_path) then
            give back {ok: no, payload: nothing, table: nothing, message: "no snapshot path given"}
        end
        if trim(h2_path) is "" then
            give back {ok: no, payload: nothing, table: nothing, message: "no snapshot path given"}
        end
        set h2_safe_path to CsvInspector.escape_for_terminal(h2_path)
        set h2_stat to CsvInspector.lstat_optional(h2_path)
        if h2_stat is nothing then
            give back {ok: no, payload: nothing, table: nothing, message: "snapshot not found: " + h2_safe_path}
        end
        if h2_stat.is_symlink is yes or h2_stat.kind is "symlink" then
            give back {ok: no, payload: nothing, table: nothing, message: "snapshot path is a symbolic link: " + h2_safe_path}
        end
        if h2_stat.kind is not "file" then
            give back {ok: no, payload: nothing, table: nothing, message: "snapshot path is not a regular file: " + h2_safe_path}
        end
        if h2_stat.size is not nothing then
            if h2_stat.size > MAX_SNAPSHOT_BYTES then
                give back {ok: no, payload: nothing, table: nothing, message: "snapshot exceeds size limit"}
            end
        end
        set h2_read to CsvInspector.read_text_bounded(h2_path, MAX_SNAPSHOT_BYTES)
        if h2_read.ok is no then
            if contains(h2_read.message, "not found") then
                give back {ok: no, payload: nothing, table: nothing, message: "snapshot not found: " + h2_safe_path}
            end
            give back {ok: no, payload: nothing, table: nothing, message: "cannot read snapshot: " + CsvInspector.escape_for_terminal(h2_read.message)}
        end
        set h2_loaded to CsvInspector.parse_snapshot_text_value(h2_read.text, rsfk_effective_key)
        if h2_loaded.ok is no then
            give back {ok: no, payload: nothing, table: nothing, message: h2_loaded.message}
        end
        if CsvInspector.snapshot_valid(h2_loaded.payload) is no then
            give back {ok: no, payload: nothing, table: nothing, message: "snapshot is not a valid csv_inspector state"}
        end
        set h2_expected_hash to h2_loaded.payload.source_hash
        set h2_actual_hash to CsvInspector.snapshot_table_hash_value(json.stringify(h2_loaded.payload.table), rsfk_effective_key)
        if CsvInspector.checksum_digest_equal(h2_actual_hash, h2_expected_hash) is no then
            give back {ok: no, payload: nothing, table: nothing, message: "snapshot table hash mismatch"}
        end
        set h2_policy to CsvInspector.snapshot_security_policy_with_key(rsfk_effective_key)
        give back {ok: yes, payload: h2_loaded.payload, table: {headers: CsvInspector.copy_table_list(h2_loaded.payload.table.headers, 0), rows: CsvInspector.copy_table_rows(h2_loaded.payload.table.rows)}, message: "", authenticated: h2_policy.authenticated, integrity_only: h2_policy.integrity_only, untrusted: h2_policy.untrusted, trust: h2_policy.trust, security: h2_policy}
    end

    to read_snapshot_file(h2_path)
        set rsf_status to CsvInspector.snapshot_key_status()
        if rsf_status.ok is no then
            give back {ok: no, payload: nothing, table: nothing, message: rsf_status.message}
        end
        if rsf_status.key is "" then
            give back {ok: no, payload: nothing, table: nothing, message: "authenticated snapshot key required (set CSV_INSPECTOR_SNAPSHOT_KEY or use explicit unkeyed helpers)"}
        end
        give back CsvInspector.read_snapshot_file_value(h2_path, rsf_status.key)
    end

    to read_snapshot_file_unkeyed(h2_path)
        give back CsvInspector.read_snapshot_file_value(h2_path, "")
    end

    to load_snapshot(h2_path)
        give back CsvInspector.read_snapshot_file(h2_path)
    end

    to load_snapshot_with_key(h2_path, h2_key)
        if not is_text(h2_key) or h2_key is "" then
            give back {ok: no, payload: nothing, table: nothing, message: "invalid snapshot key: snapshot key must be non-empty"}
        end
        give back CsvInspector.read_snapshot_file_value(h2_path, h2_key)
    end

    to load_snapshot_unkeyed(h2_path)
        give back CsvInspector.read_snapshot_file_value(h2_path, "")
    end

    to snapshot_text_looks_like(h2_text)
        if not is_text(h2_text) then
            give back no
        end
        set h2_first_newline to text.index_of(h2_text, "\n")
        set h2_first to h2_text
        if h2_first_newline is not nothing then
            set h2_first to text.slice(h2_text, 0, h2_first_newline)
        end
        if length(h2_first) < 66 then
            give back no
        end
        set h2_checksum to text.slice(h2_first, 0, 64)
        if regex.is_match(h2_checksum, "\\A[0-9a-fA-F]+\\z") is no then
            give back no
        end
        if text.slice(h2_first, 64, 1) is not " " then
            give back no
        end
        set h2_body to text.slice(h2_first, 65, length(h2_first) - 65)
        if CsvInspector.json_text_within_budget(h2_body, MAX_SNAPSHOT_DEPTH, MAX_JSON_NODES) is no then
            give back no
        end
        set h2_payload to nothing
        try
            set h2_payload to json.parse(h2_body)
        catch error
            give back no
        end
        if is_record(h2_payload) is no then
            give back no
        end
        if is_number(h2_payload.version) is no or h2_payload.version is not SNAPSHOT_VERSION then
            give back no
        end
        if is_text(h2_payload.app) is no or h2_payload.app is not APP_NAME then
            give back no
        end
        if is_record(h2_payload.table) is no then
            give back no
        end
        if is_list(h2_payload.table.headers) is no or is_list(h2_payload.table.rows) is no then
            give back no
        end
        give back yes
    end

    to looks_like_snapshot(h2_path)
        if not is_text(h2_path) then
            give back no
        end
        if trim(h2_path) is "" then
            give back no
        end
        set h2_stat to CsvInspector.lstat_optional(h2_path)
        if h2_stat is nothing then
            give back no
        end
        if h2_stat.is_symlink is yes or h2_stat.kind is not "file" then
            give back no
        end
        if h2_stat.size is not nothing then
            if h2_stat.size > MAX_SNAPSHOT_BYTES then
                give back no
            end
        end
        set h2_read to CsvInspector.read_text_bounded(h2_path, MAX_SNAPSHOT_BYTES)
        if h2_read.ok is no then
            give back no
        end
        give back CsvInspector.snapshot_text_looks_like(h2_read.text)
    end

    to pin_regular_text(h2_path, h2_max_bytes)
        if not is_text(h2_path) or trim(h2_path) is "" then
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "no file path given"}
        end
        if not is_number(h2_max_bytes) or CsvInspector.is_finite_number(h2_max_bytes) is no or h2_max_bytes < 0 then
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "invalid size limit"}
        end
        set h2_stat to CsvInspector.lstat_optional(h2_path)
        if h2_stat is nothing or h2_stat.is_symlink is yes or h2_stat.kind is not "file" then
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "not a regular file"}
        end
        if not is_number(h2_stat.size) or CsvInspector.is_finite_number(h2_stat.size) is no or h2_stat.size < 0 or h2_stat.size > h2_max_bytes then
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "file exceeds size limit"}
        end
        set h2_expected_size to h2_stat.size
        set h2_real to ""
        try
            set h2_real to to_text(path.realpath(h2_path))
        catch h2_real_error
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "cannot resolve file"}
        end
        if h2_real is "" then
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "cannot resolve file"}
        end
        set h2_pre to CsvInspector.lstat_optional(h2_path)
        if h2_pre is nothing or h2_pre.is_symlink is yes or h2_pre.kind is not "file" or h2_pre.size is not h2_expected_size then
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "file changed before opening"}
        end
        set h2_before to CsvInspector.matching_bound_descriptor_entries(h2_real)
        set h2_handle to nothing
        try
            set h2_handle to files.open_lines(h2_real)
        catch h2_open_error
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "cannot open file"}
        end
        if h2_handle is nothing then
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "cannot open file"}
        end
        set h2_fd_path to CsvInspector.find_new_matching_descriptor(h2_real, h2_before)
        if h2_fd_path is "" then
            CsvInspector.close_handle_quiet(h2_handle)
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "file identity changed while opening"}
        end
        set h2_bound to no
        try
            if path.same_file(h2_fd_path, h2_path) is yes then
                set h2_bound to yes
            end
        catch h2_bound_error
            set h2_bound to no
        end
        if h2_bound is no then
            CsvInspector.close_handle_quiet(h2_handle)
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "file identity changed while opening"}
        end
        set h2_identity to CsvInspector.descriptor_identity(h2_fd_path)
        if h2_identity.ok is not yes then
            CsvInspector.close_handle_quiet(h2_handle)
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "file identity unavailable"}
        end
        set h2_text to nothing
        try
            set h2_text to files.read(h2_fd_path)
        catch h2_read_error
            set h2_text to nothing
        end
        if not is_text(h2_text) or CsvInspector.text_strict_utf8_valid(h2_text) is no then
            CsvInspector.close_handle_quiet(h2_handle)
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "cannot read file"}
        end
        set h2_text_bytes to CsvInspector.text_byte_length_safe(h2_text)
        if h2_text_bytes < 0 or h2_text_bytes > h2_max_bytes or h2_text_bytes is not h2_expected_size then
            CsvInspector.close_handle_quiet(h2_handle)
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "file changed while reading"}
        end
        set h2_after_stat to CsvInspector.lstat_optional(h2_path)
        if h2_after_stat is nothing or h2_after_stat.is_symlink is yes or h2_after_stat.kind is not "file" or h2_after_stat.size is not h2_text_bytes then
            CsvInspector.close_handle_quiet(h2_handle)
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "file changed while reading"}
        end
        set h2_after_bound to no
        try
            if path.same_file(h2_fd_path, h2_path) is yes then
                set h2_after_bound to yes
            end
        catch h2_after_bound_error
            set h2_after_bound to no
        end
        set h2_after_identity to CsvInspector.descriptor_identity(h2_fd_path)
        if h2_after_bound is no or CsvInspector.descriptor_identity_equal(h2_identity, h2_after_identity) is no then
            CsvInspector.close_handle_quiet(h2_handle)
            give back {ok: no, text: "", handle: nothing, fd_path: "", identity: nothing, size: 0, message: "file changed while reading"}
        end
        give back {ok: yes, text: h2_text, handle: h2_handle, fd_path: h2_fd_path, identity: h2_identity, size: h2_text_bytes, message: ""}
    end

    to restore_quarantine_source(h2_backup, h2_original)
        if CsvInspector.lstat_optional(h2_original) is nothing then
            try
                files.rename(h2_backup, h2_original)
            catch h2_restore_error
                give back no
            end
            give back yes
        end
        give back no
    end

    to quarantine_pinned_source(h2_path, h2_pin)
        if not is_text(h2_path) or trim(h2_path) is "" then
            give back ""
        end
        if not is_record(h2_pin) or h2_pin.ok is not yes then
            give back ""
        end
        if not is_text(h2_pin.text) or not is_text(h2_pin.fd_path) or h2_pin.fd_path is "" then
            give back ""
        end
        if not is_record(h2_pin.identity) or h2_pin.identity.ok is not yes then
            give back ""
        end
        set h2_source_bytes to CsvInspector.text_byte_length_safe(h2_pin.text)
        if h2_source_bytes < 0 or h2_source_bytes > MAX_SNAPSHOT_BYTES then
            give back ""
        end
        set h2_backup to CsvInspector.reserve_quarantine_path(h2_path + ".corrupt." + to_text(time.now().seconds), h2_pin.text)
        if h2_backup is "" then
            give back ""
        end
        // Move the source onto the exclusively reserved destination with one
        // atomic rename, then prove the moved destination is the exact inode
        // pinned for the read. A path swap after pinning is therefore never
        // deleted: a mismatched file is restored instead of quarantined.
        set h2_pre_stat to CsvInspector.lstat_optional(h2_path)
        if h2_pre_stat is nothing or h2_pre_stat.is_symlink is yes or h2_pre_stat.kind is not "file" or h2_pre_stat.size is not h2_source_bytes then
            CsvInspector.remove_file_quiet(h2_backup)
            give back ""
        end
        set h2_pre_bound to no
        try
            if path.same_file(h2_pin.fd_path, h2_path) is yes then
                set h2_pre_bound to yes
            end
        catch h2_pre_bound_error
            set h2_pre_bound to no
        end
        set h2_pre_identity to CsvInspector.descriptor_identity(h2_pin.fd_path)
        if h2_pre_bound is no or CsvInspector.descriptor_identity_equal(h2_pin.identity, h2_pre_identity) is no then
            CsvInspector.remove_file_quiet(h2_backup)
            give back ""
        end
        try
            files.rename(h2_path, h2_backup)
        catch h2_rename_error
            CsvInspector.remove_file_quiet(h2_backup)
            give back ""
        end
        set h2_dest_bound to no
        try
            if path.same_file(h2_pin.fd_path, h2_backup) is yes then
                set h2_dest_bound to yes
            end
        catch h2_dest_bound_error
            set h2_dest_bound to no
        end
        set h2_dest_identity to CsvInspector.descriptor_identity(h2_pin.fd_path)
        set h2_dest_stat to CsvInspector.lstat_optional(h2_backup)
        if h2_dest_bound is no or CsvInspector.descriptor_identity_equal(h2_pin.identity, h2_dest_identity) is no or h2_dest_stat is nothing or h2_dest_stat.is_symlink is yes or h2_dest_stat.kind is not "file" or h2_dest_stat.size is not h2_source_bytes then
            CsvInspector.restore_quarantine_source(h2_backup, h2_path)
            give back ""
        end
        set h2_recheck to nothing
        try
            set h2_recheck to files.read(h2_pin.fd_path)
        catch h2_recheck_error
            set h2_recheck to nothing
        end
        if not is_text(h2_recheck) or CsvInspector.snapshot_text_equal_bounded(h2_recheck, h2_pin.text) is no then
            CsvInspector.restore_quarantine_source(h2_backup, h2_path)
            give back ""
        end
        give back h2_backup
    end

    to quarantine_snapshot(h2_path)
        if not is_text(h2_path) then
            give back ""
        end
        if trim(h2_path) is "" then
            give back ""
        end
        if CsvInspector.lstat_optional(h2_path) is nothing then
            give back ""
        end
        set h2_pin to CsvInspector.pin_regular_text(h2_path, MAX_SNAPSHOT_BYTES)
        if h2_pin.ok is no then
            give back ""
        end
        if CsvInspector.snapshot_text_looks_like(h2_pin.text) is no then
            CsvInspector.close_handle_quiet(h2_pin.handle)
            give back ""
        end
        set h2_backup to CsvInspector.quarantine_pinned_source(h2_path, h2_pin)
        CsvInspector.close_handle_quiet(h2_pin.handle)
        give back h2_backup
    end

    to snapshot_cli_key_status(allow_unkeyed)
        set sck_status to CsvInspector.snapshot_key_status()
        if sck_status.ok is no then
            give back {ok: no, key: "", message: sck_status.message}
        end
        if sck_status.key is "" then
            if allow_unkeyed is yes then
                give back {ok: yes, key: "", message: ""}
            end
            give back {ok: no, key: "", message: "authenticated snapshot key required (set CSV_INSPECTOR_SNAPSHOT_KEY or pass --allow-unkeyed-snapshot)"}
        end
        give back {ok: yes, key: sck_status.key, message: ""}
    end

    to load_or_recover_snapshot(h2_path)
        set lr_key_status to CsvInspector.snapshot_key_status()
        if lr_key_status.ok is no then
            give back {ok: no, payload: nothing, table: nothing, recovered: no, fresh: yes, backup: "", backup_used: no, message: lr_key_status.message}
        end
        if lr_key_status.key is "" then
            give back {ok: no, payload: nothing, table: nothing, recovered: no, fresh: yes, backup: "", backup_used: no, message: "authenticated snapshot key required (set CSV_INSPECTOR_SNAPSHOT_KEY or use explicit unkeyed helpers)"}
        end
        give back CsvInspector.load_or_recover_snapshot_value(h2_path, lr_key_status.key)
    end

    to load_or_recover_snapshot_unkeyed(h2_path)
        give back CsvInspector.load_or_recover_snapshot_value(h2_path, "")
    end

    to load_or_recover_snapshot_with_key(h2_path, lrk_key)
        if not is_text(lrk_key) or lrk_key is "" then
            give back {ok: no, payload: nothing, table: nothing, recovered: no, fresh: yes, backup: "", backup_used: no, message: "invalid snapshot key: snapshot key must be non-empty"}
        end
        give back CsvInspector.load_or_recover_snapshot_value(h2_path, lrk_key)
    end

    to load_or_recover_snapshot_value(h2_path, lrk_key)
        if not is_text(h2_path) then
            give back {ok: no, payload: nothing, table: nothing, recovered: no, fresh: yes, backup: "", backup_used: no, message: "no snapshot path given"}
        end
        if trim(h2_path) is "" then
            give back {ok: no, payload: nothing, table: nothing, recovered: no, fresh: yes, backup: "", backup_used: no, message: "no snapshot path given"}
        end
        if not is_text(lrk_key) then
            give back {ok: no, payload: nothing, table: nothing, recovered: no, fresh: yes, backup: "", backup_used: no, message: "invalid snapshot key: snapshot key must be text"}
        end
        set lrk_effective_key to ""
        if lrk_key is not "" then
            set lrk_checked to CsvInspector.snapshot_key_validate_value(lrk_key)
            if lrk_checked.ok is no then
                give back {ok: no, payload: nothing, table: nothing, recovered: no, fresh: yes, backup: "", backup_used: no, message: "invalid snapshot key: " + lrk_checked.message}
            end
            set lrk_effective_key to lrk_checked.key
        end
        set h2_backup_path to h2_path + ".bak"
        if files.exists(h2_path) is no then
            if files.exists(h2_backup_path) is yes then
                set h2_missing_backup to CsvInspector.read_snapshot_file_value(h2_backup_path, lrk_effective_key)
                if h2_missing_backup.ok is yes then
                    set h2_missing_policy to CsvInspector.snapshot_security_policy_with_key(lrk_effective_key)
                    give back {ok: yes, payload: h2_missing_backup.payload, table: h2_missing_backup.table, recovered: no, fresh: no, backup: "", backup_used: yes, message: "", authenticated: h2_missing_policy.authenticated, integrity_only: h2_missing_policy.integrity_only, trust: h2_missing_policy.trust, security: h2_missing_policy}
                end
                CsvInspector.quarantine_snapshot(h2_backup_path)
            end
            give back {ok: no, payload: nothing, table: nothing, recovered: no, fresh: yes, backup: "", backup_used: no, message: "snapshot not found: " + CsvInspector.escape_for_terminal(h2_path)}
        end
        set h2_loaded to CsvInspector.read_snapshot_file_value(h2_path, lrk_effective_key)
        if h2_loaded.ok is yes then
            set h2_loaded_policy to CsvInspector.snapshot_security_policy_with_key(lrk_effective_key)
            give back {ok: yes, payload: h2_loaded.payload, table: h2_loaded.table, recovered: no, fresh: no, backup: "", backup_used: no, message: "", authenticated: h2_loaded_policy.authenticated, integrity_only: h2_loaded_policy.integrity_only, trust: h2_loaded_policy.trust, security: h2_loaded_policy}
        end
        set h2_backup to CsvInspector.quarantine_snapshot(h2_path)
        set h2_backup_loaded to CsvInspector.read_snapshot_file_value(h2_backup_path, lrk_effective_key)
        if h2_backup_loaded.ok is yes then
            set h2_backup_policy to CsvInspector.snapshot_security_policy_with_key(lrk_effective_key)
            give back {ok: yes, payload: h2_backup_loaded.payload, table: h2_backup_loaded.table, recovered: yes, fresh: no, backup: h2_backup, backup_used: yes, message: h2_loaded.message, authenticated: h2_backup_policy.authenticated, integrity_only: h2_backup_policy.integrity_only, trust: h2_backup_policy.trust, security: h2_backup_policy}
        end
        set h2_backup_quarantine to CsvInspector.quarantine_snapshot(h2_backup_path)
        if h2_backup_quarantine is not "" then
            set h2_backup to h2_backup_quarantine
        end
        give back {ok: no, payload: nothing, table: nothing, recovered: yes, fresh: yes, backup: h2_backup, backup_used: no, message: h2_loaded.message}
    end

    // ---- cooperative single-writer lock -----------------------------------
    to path_is_windows_style(pws_path)
        if not is_text(pws_path) then
            give back no
        end
        if CsvInspector.host_path_windows_separators() is yes then
            give back yes
        end
        if starts_with(pws_path, "\\\\") or starts_with(pws_path, "//") then
            give back yes
        end
        // On POSIX a drive-looking prefix such as "a:/tmp/x" or "a:snap"
        // is a legal filename, so only a backslash-separated drive path is
        // unambiguous explicit Windows syntax there.
        if length(pws_path) >= 3 and text.slice(pws_path, 1, 1) is ":" then
            set pws_ord to CsvInspector.char_codepoint(text.slice(pws_path, 0, 1))
            set pws_third to text.slice(pws_path, 2, 1)
            if is_number(pws_ord) and ((pws_ord >= 65 and pws_ord <= 90) or (pws_ord >= 97 and pws_ord <= 122)) and pws_third is "\\" then
                give back yes
            end
        end
        give back no
    end

    to host_path_windows_separators()
        set hpw_joined to ""
        try
            set hpw_joined to to_text(path.join("a", "b"))
        catch hpw_error
            give back no
        end
        if contains(hpw_joined, "\\") and not contains(hpw_joined, "/") then
            give back yes
        end
        give back no
    end

    to host_path_case_insensitive()
        if CsvInspector.host_path_windows_separators() is yes then
            give back yes
        end
        set hpc_probes to ["/proc/self/stat", "/etc/hosts", "/usr", "/tmp"]
        set hpc_cwd to ""
        try
            set hpc_cwd to to_text(path.realpath("."))
        catch hpc_cwd_error
            set hpc_cwd to ""
        end
        if hpc_cwd is not "" then
            append("hpc_probes", hpc_cwd)
            append("hpc_probes", hpc_cwd + "/.")
        end
        try
            set hpc_resolved to to_text(path.resolve("."))
            if hpc_resolved is not "" then
                append("hpc_probes", hpc_resolved)
            end
        catch hpc_resolve_error
            set hpc_resolve_error to nothing
        end
        for each hpc_probe in hpc_probes
            if is_text(hpc_probe) and hpc_probe is not "" then
                if CsvInspector.lstat_optional(hpc_probe) is not nothing then
                    for each hpc_variant in [uppercase(hpc_probe), lowercase(hpc_probe)]
                        if hpc_variant is not hpc_probe and CsvInspector.lstat_optional(hpc_variant) is not nothing then
                            try
                                if path.same_file(hpc_probe, hpc_variant) is yes then
                                    give back yes
                                end
                            catch hpc_same_error
                                set hpc_same_error to nothing
                            end
                        end
                    end
                end
            end
        end
        give back no
    end

    to path_key_fold(pkf_text)
        if not is_text(pkf_text) then
            give back ""
        end
        if CsvInspector.host_path_case_insensitive() is yes then
            give back lowercase(pkf_text)
        end
        give back pkf_text
    end

    to normalize_path_mode(h2_path, h2_windows_style)
        if not is_text(h2_path) then
            give back ""
        end
        set h2_value to h2_path
        if h2_windows_style is yes then
            set h2_value to text.replace(h2_value, "\\", "/")
        end
        set h2_prefix to ""
        set h2_absolute to no
        // UNC paths (//server/share/...) and explicit Windows drive paths get
        // explicit roots so ".." can never escape above them. POSIX colon and
        // backslash filenames are kept verbatim.
        if starts_with(h2_value, "//") then
            set h2_prefix to "//"
            set h2_absolute to yes
            set h2_value to text.slice(h2_value, 2, length(h2_value) - 2)
        else if h2_windows_style is yes and length(h2_value) >= 2 and text.slice(h2_value, 1, 1) is ":" then
            set h2_drive_letter to text.slice(h2_value, 0, 1)
            set h2_drive_ord to CsvInspector.char_codepoint(h2_drive_letter)
            if is_number(h2_drive_ord) and ((h2_drive_ord >= 65 and h2_drive_ord <= 90) or (h2_drive_ord >= 97 and h2_drive_ord <= 122)) then
                set h2_prefix to uppercase(h2_drive_letter) + ":"
                set h2_absolute to yes
                set h2_value to text.slice(h2_value, 2, length(h2_value) - 2)
            end
        else if starts_with(h2_value, "/") then
            set h2_prefix to "/"
            set h2_absolute to yes
        end
        if h2_prefix is "" and starts_with(h2_value, "/") then
            set h2_prefix to "/"
            set h2_absolute to yes
        end
        set h2_parts to text.split(h2_value, "/")
        set h2_stack to []
        for each h2_part in h2_parts
            if h2_part is not "" and h2_part is not "." then
                if h2_part is ".." then
                    set h2_unc_floor to 0
                    if h2_prefix is "//" then
                        set h2_unc_floor to 2
                    end
                    if length(h2_stack) > h2_unc_floor then
                        if h2_stack[length(h2_stack) - 1] is not ".." then
                            set h2_stack to take(h2_stack, length(h2_stack) - 1)
                        else if h2_absolute is no then
                            set h2_stack to push(h2_stack, h2_part)
                        end
                    else if h2_absolute is no then
                        set h2_stack to push(h2_stack, h2_part)
                    end
                else
                    set h2_stack to push(h2_stack, h2_part)
                end
            end
        end
        set h2_joined to join(h2_stack, "/")
        if h2_prefix is "//" then
            give back "//" + h2_joined
        end
        if h2_prefix is "/" then
            give back "/" + h2_joined
        end
        if h2_prefix is not "" then
            if h2_joined is "" then
                give back h2_prefix + "/"
            end
            give back h2_prefix + "/" + h2_joined
        end
        if length(h2_stack) is 0 then
            give back "."
        end
        give back h2_joined
    end

    to normalize_path(h2_path)
        if not is_text(h2_path) then
            give back ""
        end
        if CsvInspector.path_is_windows_style(h2_path) is yes then
            give back CsvInspector.normalize_path_mode(h2_path, yes)
        end
        give back CsvInspector.normalize_path_mode(h2_path, no)
    end

    to normalize_path_windows(h2_path)
        if not is_text(h2_path) then
            give back ""
        end
        give back CsvInspector.normalize_path_mode(h2_path, yes)
    end

    to canonical_path_key(h2_path)
        if not is_text(h2_path) then
            give back ""
        end
        if trim(h2_path) is "" then
            give back ""
        end
        // Windows drive and UNC paths are canonicalized platform-independently
        // because Windows filesystems are case-insensitive and separator
        // agnostic; host POSIX resolution must not reinterpret them.
        if CsvInspector.path_is_windows_style(h2_path) is yes then
            set h2_windows_key to CsvInspector.normalize_path_windows(h2_path)
            if h2_windows_key is not "" then
                give back lowercase(h2_windows_key)
            end
        end
        set h2_norm to CsvInspector.normalize_path(h2_path)
        set h2_resolved to h2_norm
        try
            set h2_resolved to CsvInspector.normalize_path(to_text(path.resolve(h2_path)))
        catch h2_resolve_error
            set h2_resolved to h2_norm
        end
        set h2_real to ""
        try
            set h2_real to CsvInspector.normalize_path(to_text(path.realpath(h2_path)))
        catch h2_real_error
            set h2_real to ""
        end
        if h2_real is not "" then
            give back CsvInspector.path_key_fold(h2_real)
        end
        set h2_base to h2_resolved
        if h2_base is "" then
            set h2_base to h2_norm
        end
        if h2_base is "" then
            give back ""
        end
        set h2_parent to "."
        set h2_leaf to h2_base
        set h2_slash to text.last_index_of(h2_base, "/")
        if h2_slash is not nothing then
            if h2_slash > 0 then
                set h2_parent to text.slice(h2_base, 0, h2_slash)
                if length(h2_parent) >= 2 and text.slice(h2_parent, 1, 1) is ":" then
                    set h2_parent to h2_parent + "/"
                end
            else
                set h2_parent to "/"
            end
            set h2_leaf to text.slice(h2_base, h2_slash + 1, length(h2_base) - h2_slash - 1)
        end
        set h2_parent_real to ""
        try
            set h2_parent_real to CsvInspector.normalize_path(to_text(path.realpath(h2_parent)))
        catch h2_parent_error
            set h2_parent_real to ""
        end
        if h2_parent_real is not "" then
            if ends_with(h2_parent_real, "/") then
                give back CsvInspector.path_key_fold(h2_parent_real + h2_leaf)
            end
            give back CsvInspector.path_key_fold(h2_parent_real + "/" + h2_leaf)
        end
        give back CsvInspector.path_key_fold(h2_base)
    end

    to paths_alias(h2_left, h2_right)
        if not is_text(h2_left) or not is_text(h2_right) then
            give back no
        end
        if trim(h2_left) is "" or trim(h2_right) is "" then
            give back no
        end
        // When either side is explicit Windows syntax, compare both under
        // Windows drive/UNC/Case folding so a mixed C:\... vs c:/... alias is
        // still caught without misclassifying POSIX colon filenames.
        if CsvInspector.path_is_windows_style(h2_left) is yes or CsvInspector.path_is_windows_style(h2_right) is yes then
            set h2_left_win to CsvInspector.normalize_path_windows(h2_left)
            set h2_right_win to CsvInspector.normalize_path_windows(h2_right)
            if h2_left_win is not "" and lowercase(h2_left_win) is lowercase(h2_right_win) then
                give back yes
            end
        end
        set h2_left_key to CsvInspector.canonical_path_key(h2_left)
        set h2_right_key to CsvInspector.canonical_path_key(h2_right)
        if h2_left_key is not "" and h2_left_key is h2_right_key then
            give back yes
        end
        set h2_left_exists to CsvInspector.lstat_optional(h2_left)
        set h2_right_exists to CsvInspector.lstat_optional(h2_right)
        if h2_left_exists is not nothing then
            if h2_right_exists is not nothing then
                try
                    if path.same_file(h2_left, h2_right) is yes then
                        give back yes
                    end
                catch h2_same_error
                    set h2_same_error to nothing
                end
            end
        end
        give back no
    end

    to current_pid()
        set h2_text to ""
        set h2_handle to nothing
        set h2_ok to no
        try
            set h2_handle to files.open_lines("/proc/self/stat")
            if h2_handle is not nothing then
                set h2_line to files.next_line(h2_handle)
                if is_text(h2_line) and length(h2_line) <= MAX_LOCK_BYTES then
                    set h2_text to h2_line
                    set h2_ok to yes
                end
            end
        catch error
            set h2_ok to no
        end
        CsvInspector.close_handle_quiet(h2_handle)
        if h2_ok is no then
            give back 0
        end
        set h2_words to split(h2_text, " ")
        if length(h2_words) is 0 then
            give back 0
        end
        give back math.floor(CsvInspector.to_number_or(h2_words[0], 0))
    end

    to default_lock_path(h2_path)
        if not is_text(h2_path) then
            give back ""
        end
        if trim(h2_path) is "" then
            give back ""
        end
        give back h2_path + DEFAULT_LOCK_SUFFIX
    end

    to new_session(h2_pid)
        set h2_now to time.now()
        set h2_token to ""
        try
            set h2_token to uuid.generate()
        catch h2_token_error
            set h2_token to to_text(h2_now.nanoseconds)
        end
        give back to_text(h2_pid) + "-" + to_text(h2_now.seconds) + "-" + to_text(h2_now.nanoseconds) + "-" + h2_token
    end

    to normalized_proc_root(pr_root)
        if pr_root is nothing then
            give back "/proc"
        end
        if not is_text(pr_root) then
            give back ""
        end
        set pr_text to trim(pr_root)
        if pr_text is "" or pr_text is "/proc" or pr_text is "/proc/" then
            give back "/proc"
        end
        give back ""
    end

    to process_start_time(h2_pid, h2_root)
        set h2_pid_num to CsvInspector.valid_pid_number(h2_pid)
        if h2_pid_num <= 0 then
            give back ""
        end
        set h2_root_text to CsvInspector.normalized_proc_root(h2_root)
        if h2_root_text is "" then
            give back ""
        end
        set h2_stat_path to h2_root_text + "/" + to_text(h2_pid_num) + "/stat"
        set h2_stat_text to ""
        set h2_stat_ok to no
        set h2_handle to nothing
        try
            set h2_handle to files.open_lines(h2_stat_path)
            if h2_handle is not nothing then
                set h2_line to files.next_line(h2_handle)
                if is_text(h2_line) and length(h2_line) <= MAX_LOCK_BYTES then
                    set h2_stat_text to h2_line
                    set h2_stat_ok to yes
                end
            end
        catch h2_stat_error
            set h2_stat_ok to no
        end
        CsvInspector.close_handle_quiet(h2_handle)
        if h2_stat_ok is no then
            give back ""
        end
        set h2_close to text.last_index_of(h2_stat_text, ")")
        if h2_close is nothing then
            give back ""
        end
        if h2_close + 2 >= length(h2_stat_text) then
            give back ""
        end
        set h2_rest to text.slice(h2_stat_text, h2_close + 2, length(h2_stat_text) - h2_close - 2)
        set h2_parts to split(h2_rest, " ")
        if length(h2_parts) <= 19 then
            give back ""
        end
        give back h2_parts[19]
    end

    to valid_pid_number(h2_pid)
        set h2_num to CsvInspector.number_or_nothing(h2_pid)
        if h2_num is nothing then
            give back 0
        end
        if CsvInspector.is_finite_number(h2_num) is no then
            give back 0
        end
        if h2_num <= 0 then
            give back 0
        end
        if math.floor(h2_num) is not h2_num then
            give back 0
        end
        give back math.floor(h2_num)
    end

    to lock_payload(h2_pid, h2_session)
        give back CsvInspector.lock_payload_for(h2_pid, h2_session, "/proc")
    end

    to lock_payload_for(h2_pid, h2_session, h2_root)
        set h2_start to CsvInspector.process_start_time(h2_pid, h2_root)
        give back {pid: h2_pid, session: h2_session, pid_start: h2_start, started_at: time.format(time.now().seconds, "%Y-%m-%d %H:%M:%S"), app: APP_NAME, version: APP_VERSION}
    end

    to read_lock(h2_path)
        if not is_text(h2_path) then
            give back {ok: no, owner: nothing, message: "no lock path given"}
        end
        if trim(h2_path) is "" then
            give back {ok: no, owner: nothing, message: "no lock path given"}
        end
        set h2_stat to CsvInspector.lstat_optional(h2_path)
        if h2_stat is nothing then
            give back {ok: no, owner: nothing, message: "lock not found"}
        end
        if h2_stat.is_symlink is yes or h2_stat.kind is "symlink" then
            give back {ok: no, owner: nothing, message: "lock is a symbolic link"}
        end
        if h2_stat.kind is not "file" then
            give back {ok: no, owner: nothing, message: "lock is not a regular file"}
        end
        if h2_stat.size is not nothing then
            if h2_stat.size > MAX_LOCK_BYTES then
                give back {ok: no, owner: nothing, message: "lock exceeds size limit"}
            end
        end
        set h2_read to CsvInspector.read_text_bounded(h2_path, MAX_LOCK_BYTES)
        if h2_read.ok is no then
            give back {ok: no, owner: nothing, message: "cannot read lock: " + CsvInspector.escape_for_terminal(h2_read.message)}
        end
        if CsvInspector.json_text_within_budget(trim(h2_read.text), MAX_SNAPSHOT_DEPTH, 4096) is no then
            give back {ok: no, owner: nothing, message: "lock exceeds structure limits"}
        end
        set h2_owner to nothing
        try
            set h2_owner to json.parse(trim(h2_read.text))
        catch error
            give back {ok: no, owner: nothing, message: "lock is not valid JSON"}
        end
        if not is_record(h2_owner) then
            give back {ok: no, owner: nothing, message: "lock payload is not an object"}
        end
        give back {ok: yes, owner: h2_owner, message: ""}
    end

    to valid_lock_owner(h2_owner)
        if not is_record(h2_owner) then
            give back no
        end
        if CsvInspector.valid_pid_number(h2_owner.pid) <= 0 then
            give back no
        end
        if h2_owner.session is nothing or not is_text(h2_owner.session) then
            give back no
        end
        if trim(h2_owner.session) is "" then
            give back no
        end
        if h2_owner.pid_start is not nothing then
            if not is_text(h2_owner.pid_start) then
                give back no
            end
            set h2_start_text to trim(h2_owner.pid_start)
            if h2_start_text is "" or length(h2_start_text) > 128 then
                give back no
            end
            if CsvInspector.text_has_nul(h2_start_text) is yes then
                give back no
            end
        end
        give back yes
    end

    to pid_alive(h2_pid, h2_root)
        set h2_number to CsvInspector.valid_pid_number(h2_pid)
        if h2_number <= 0 then
            give back no
        end
        set h2_proc_root to CsvInspector.normalized_proc_root(h2_root)
        if h2_proc_root is "" then
            give back no
        end
        give back files.exists(path.join(h2_proc_root, to_text(h2_number)))
    end

    to pid_alive_with_start(h2_pid, h2_expected_start, h2_root)
        if CsvInspector.pid_alive(h2_pid, h2_root) is no then
            give back no
        end
        if h2_expected_start is nothing then
            give back no
        end
        if not is_text(h2_expected_start) then
            give back no
        end
        if trim(h2_expected_start) is "" then
            give back no
        end
        set h2_actual_start to CsvInspector.process_start_time(h2_pid, h2_root)
        if h2_actual_start is "" then
            give back no
        end
        give back h2_actual_start is trim(h2_expected_start)
    end

    to lock_stale(h2_path, h2_root)
        set h2_current to CsvInspector.read_lock(h2_path)
        if h2_current.ok is no then
            give back yes
        end
        if CsvInspector.valid_lock_owner(h2_current.owner) is no then
            give back yes
        end
        set h2_owner_pid to CsvInspector.valid_pid_number(h2_current.owner.pid)
        set h2_expected_start to nothing
        if h2_current.owner.pid_start is not nothing then
            set h2_expected_start to to_text(h2_current.owner.pid_start)
        end
        give back not CsvInspector.pid_alive_with_start(h2_owner_pid, h2_expected_start, h2_root)
    end

    to same_lock_owner(h2_left, h2_right)
        if not is_record(h2_left) or not is_record(h2_right) then
            give back no
        end
        if CsvInspector.valid_lock_owner(h2_left) is no or CsvInspector.valid_lock_owner(h2_right) is no then
            give back no
        end
        if CsvInspector.valid_pid_number(h2_left.pid) is not CsvInspector.valid_pid_number(h2_right.pid) then
            give back no
        end
        if trim(to_text(h2_left.session)) is not trim(to_text(h2_right.session)) then
            give back no
        end
        set h2_left_start to ""
        if h2_left.pid_start is not nothing then
            set h2_left_start to trim(to_text(h2_left.pid_start))
        end
        set h2_right_start to ""
        if h2_right.pid_start is not nothing then
            set h2_right_start to trim(to_text(h2_right.pid_start))
        end
        give back h2_left_start is h2_right_start
    end

    to restore_detached_lock(h2_tombstone, h2_path)
        if CsvInspector.lstat_optional(h2_path) is nothing then
            try
                files.rename(h2_tombstone, h2_path)
            catch h2_restore_error
                give back no
            end
            give back yes
        end
        give back no
    end

    to lock_guard_path(lock_path)
        if not is_text(lock_path) or trim(lock_path) is "" then
            give back ""
        end
        give back lock_path + ".guard"
    end

    to lock_guard_release(lock_path, lock_pid, lock_session)
        set lg_guard to CsvInspector.lock_guard_path(lock_path)
        if lg_guard is "" then
            give back {ok: no, message: "no lock guard path given"}
        end
        set lg_stat to CsvInspector.lstat_optional(lg_guard)
        if lg_stat is nothing then
            give back {ok: yes, message: ""}
        end
        if lg_stat.is_symlink is yes or lg_stat.kind is not "file" then
            give back {ok: no, message: "refusing to remove non-regular lock guard"}
        end
        set lg_current to CsvInspector.read_lock(lg_guard)
        if lg_current.ok is no then
            give back {ok: no, message: "cannot verify lock guard before release: " + CsvInspector.escape_for_terminal(lg_current.message)}
        end
        if CsvInspector.valid_lock_owner(lg_current.owner) is no then
            give back {ok: no, message: "cannot verify lock guard owner before release"}
        end
        set lg_owner_pid to CsvInspector.valid_pid_number(lg_current.owner.pid)
        if lg_owner_pid is not CsvInspector.valid_pid_number(lock_pid) then
            give back {ok: no, message: "lock guard is owned by pid " + to_text(lg_owner_pid)}
        end
        set lg_wanted_session to trim(to_text(lock_session))
        if trim(to_text(lg_current.owner.session)) is not lg_wanted_session then
            give back {ok: no, message: "lock guard is owned by another session"}
        end
        if CsvInspector.lock_start_time_matches(lg_current.owner, lg_owner_pid) is no then
            give back {ok: no, message: "lock guard owner start time mismatch"}
        end
        set lg_detached to CsvInspector.detach_lock_path(lg_guard, "guard-release")
        if lg_detached.ok is no then
            give back {ok: no, message: "cannot remove lock guard: " + CsvInspector.escape_for_terminal(lg_detached.message)}
        end
        set lg_detached_owner to CsvInspector.read_lock(lg_detached.path)
        if lg_detached_owner.ok is no or CsvInspector.same_lock_owner(lg_detached_owner.owner, lg_current.owner) is no then
            CsvInspector.restore_detached_lock(lg_detached.path, lg_guard)
            give back {ok: no, message: "lock guard changed during release"}
        end
        CsvInspector.remove_file_quiet(lg_detached.path)
        give back {ok: yes, message: ""}
    end

    to lock_guard_acquire(lock_path, lock_pid, lock_session, lock_root)
        set lg_guard to CsvInspector.lock_guard_path(lock_path)
        if lg_guard is "" then
            give back {ok: no, acquired: no, message: "no lock guard path given"}
        end
        if CsvInspector.valid_pid_number(lock_pid) <= 0 then
            give back {ok: no, acquired: no, message: "invalid lock guard pid"}
        end
        if not is_text(lock_session) or trim(lock_session) is "" then
            give back {ok: no, acquired: no, message: "invalid lock guard session"}
        end
        if CsvInspector.normalized_proc_root(lock_root) is "" then
            give back {ok: no, acquired: no, message: "invalid lock guard proc root"}
        end
        set lg_stat to CsvInspector.lstat_optional(lg_guard)
        if lg_stat is not nothing then
            if lg_stat.is_symlink is yes or lg_stat.kind is "symlink" then
                give back {ok: no, acquired: no, message: "cannot use symbolic link as lock guard: " + CsvInspector.escape_for_terminal(lg_guard)}
            end
            if lg_stat.kind is not "file" then
                give back {ok: no, acquired: no, message: "cannot use non-regular lock guard: " + CsvInspector.escape_for_terminal(lg_guard)}
            end
            set lg_current to CsvInspector.read_lock(lg_guard)
            if lg_current.ok is no or CsvInspector.valid_lock_owner(lg_current.owner) is no then
                give back {ok: no, acquired: no, message: "cannot reclaim malformed lock guard " + CsvInspector.escape_for_terminal(lg_guard)}
            end
            set lg_owner_pid to CsvInspector.valid_pid_number(lg_current.owner.pid)
            set lg_owner_session to trim(to_text(lg_current.owner.session))
            if lg_owner_pid is CsvInspector.valid_pid_number(lock_pid) and lg_owner_session is trim(to_text(lock_session)) then
                if CsvInspector.lock_start_time_matches(lg_current.owner, lg_owner_pid) is no then
                    give back {ok: no, acquired: no, message: "lock guard owner start time mismatch"}
                end
                give back {ok: yes, acquired: yes, guard: lg_guard, owner: lg_current.owner, message: ""}
            end
            set lg_expected_start to nothing
            if lg_current.owner.pid_start is not nothing then
                set lg_expected_start to to_text(lg_current.owner.pid_start)
            end
            set lg_owner_live to no
            if lg_expected_start is nothing then
                set lg_owner_live to CsvInspector.pid_alive(lg_owner_pid, lock_root)
            else
                set lg_owner_live to CsvInspector.pid_alive_with_start(lg_owner_pid, lg_expected_start, lock_root)
            end
            if lg_owner_live is yes then
                give back {ok: no, acquired: no, message: "lock guard busy (pid " + to_text(lg_owner_pid) + ")"}
            end
            set lg_detached to CsvInspector.detach_lock_path(lg_guard, "guard-stale")
            if lg_detached.ok is no then
                give back {ok: no, acquired: no, message: "cannot reclaim stale lock guard: " + CsvInspector.escape_for_terminal(lg_detached.message)}
            end
            set lg_detached_owner to CsvInspector.read_lock(lg_detached.path)
            if lg_detached_owner.ok is no or CsvInspector.same_lock_owner(lg_detached_owner.owner, lg_current.owner) is no then
                CsvInspector.restore_detached_lock(lg_detached.path, lg_guard)
                give back {ok: no, acquired: no, message: "lock guard changed during stale reclamation"}
            end
            CsvInspector.remove_file_quiet(lg_detached.path)
        end
        set lg_payload to CsvInspector.lock_payload_for(lock_pid, lock_session, lock_root)
        if not is_record(lg_payload) then
            give back {ok: no, acquired: no, message: "cannot build lock guard payload"}
        end
        if not is_text(lg_payload.pid_start) or trim(lg_payload.pid_start) is "" then
            if CsvInspector.valid_pid_number(lock_pid) > 0 and CsvInspector.normalized_proc_root(lock_root) is not "" and CsvInspector.pid_alive(lock_pid, lock_root) is no then
                set lg_payload.pid_start to "unavailable"
            else
                give back {ok: no, acquired: no, message: "cannot read process start time for lock guard"}
            end
        end
        set lg_created to no
        set lg_problem to ""
        try
            set lg_created to files.create_exclusive(lg_guard, json.stringify(lg_payload) + "\n")
        catch error of Error lg_error
            set lg_problem to lg_error.message
        end
        if lg_created is no then
            set lg_message to "lock guard busy"
            if lg_problem is not "" then
                set lg_message to lg_message + ": " + CsvInspector.escape_for_terminal(lg_problem)
            end
            give back {ok: no, acquired: no, message: lg_message}
        end
        set lg_created_stat to CsvInspector.lstat_optional(lg_guard)
        if lg_created_stat is nothing or lg_created_stat.is_symlink is yes or lg_created_stat.kind is not "file" then
            CsvInspector.remove_file_quiet(lg_guard)
            give back {ok: no, acquired: no, message: "cannot verify lock guard"}
        end
        give back {ok: yes, acquired: yes, guard: lg_guard, owner: lg_payload, message: ""}
    end

    to acquire_lock(h2_path, h2_pid, h2_session, h2_root)
        set lg_acq to CsvInspector.lock_guard_acquire(h2_path, h2_pid, h2_session, h2_root)
        if lg_acq.acquired is no then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: lg_acq.message}
        end
        set lg_result to CsvInspector.acquire_lock_under_guard(h2_path, h2_pid, h2_session, h2_root)
        set lg_rel to CsvInspector.lock_guard_release(h2_path, h2_pid, h2_session)
        if lg_rel.ok is no then
            set lg_result.message to to_text(lg_result.message) + "; " + lg_rel.message
            if lg_result.acquired is yes then
                set lg_result.ok to no
                set lg_result.acquired to no
            end
        end
        give back lg_result
    end

    to detach_lock_path(h2_path, h2_tag)
        if not is_text(h2_path) or trim(h2_path) is "" then
            give back {ok: no, path: "", message: "no lock path given"}
        end
        set h2_detach_stat to CsvInspector.lstat_optional(h2_path)
        if h2_detach_stat is nothing then
            give back {ok: no, path: "", message: "lock disappeared before detach"}
        end
        if h2_detach_stat.is_symlink is yes or h2_detach_stat.kind is "symlink" then
            give back {ok: no, path: "", message: "cannot detach symbolic link lock"}
        end
        if h2_detach_stat.kind is not "file" then
            give back {ok: no, path: "", message: "cannot detach non-regular lock"}
        end
        set h2_tombstone to CsvInspector.reserve_exclusive_temp(h2_path, h2_tag, "")
        if h2_tombstone is "" then
            give back {ok: no, path: "", message: "cannot allocate lock tombstone"}
        end
        set h2_reserved_stat to CsvInspector.lstat_optional(h2_tombstone)
        if h2_reserved_stat is nothing or h2_reserved_stat.is_symlink is yes or h2_reserved_stat.kind is not "file" then
            CsvInspector.remove_file_quiet(h2_tombstone)
            give back {ok: no, path: "", message: "cannot reserve lock tombstone"}
        end
        try
            files.rename(h2_path, h2_tombstone)
        catch h2_detach_error
            CsvInspector.remove_file_quiet(h2_tombstone)
            give back {ok: no, path: "", message: "cannot detach lock: " + CsvInspector.escape_for_terminal(to_text(h2_detach_error))}
        end
        give back {ok: yes, path: h2_tombstone, message: ""}
    end

    to acquire_lock_under_guard(h2_path, h2_pid, h2_session, h2_root)
        if not is_text(h2_path) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        if trim(h2_path) is "" then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "no lock path given"}
        end
        if CsvInspector.valid_pid_number(h2_pid) <= 0 then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "invalid lock owner pid"}
        end
        if not is_text(h2_session) then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "invalid lock session"}
        end
        if trim(h2_session) is "" then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "invalid lock session"}
        end
        if CsvInspector.normalized_proc_root(h2_root) is "" then
            give back {ok: no, acquired: no, stale: no, owner: nothing, message: "invalid lock proc root"}
        end
        set h2_stale to no
        set h2_stat to CsvInspector.lstat_optional(h2_path)
        if h2_stat is not nothing then
            if h2_stat.is_symlink is yes or h2_stat.kind is "symlink" then
                give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot use symbolic link as lock path: " + CsvInspector.escape_for_terminal(h2_path)}
            end
            if h2_stat.kind is not "file" then
                give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot use non-regular lock path: " + CsvInspector.escape_for_terminal(h2_path)}
            end
            set h2_current to CsvInspector.read_lock(h2_path)
            if h2_current.ok is no then
                give back {ok: no, acquired: no, stale: no, owner: nothing, message: "cannot reclaim malformed lock " + CsvInspector.escape_for_terminal(h2_path) + ": " + CsvInspector.escape_for_terminal(h2_current.message)}
            end
            if CsvInspector.valid_lock_owner(h2_current.owner) is no then
                give back {ok: no, acquired: no, stale: no, owner: h2_current.owner, message: "cannot reclaim malformed lock " + CsvInspector.escape_for_terminal(h2_path) + ": invalid owner fields"}
            end
            set h2_owner_pid to CsvInspector.valid_pid_number(h2_current.owner.pid)
            set h2_owner_session to trim(to_text(h2_current.owner.session))
            set h2_wanted_session to trim(to_text(h2_session))
            if h2_owner_pid is CsvInspector.valid_pid_number(h2_pid) and h2_owner_session is h2_wanted_session then
                if CsvInspector.lock_start_time_matches(h2_current.owner, h2_owner_pid) is no then
                    give back {ok: no, acquired: no, stale: no, owner: h2_current.owner, message: "lock owner start time mismatch"}
                end
                give back {ok: yes, acquired: yes, stale: no, owner: h2_current.owner, message: ""}
            end
            set h2_expected_start to nothing
            if h2_current.owner.pid_start is not nothing then
                set h2_expected_start to to_text(h2_current.owner.pid_start)
            end
            set h2_owner_live to no
            if h2_expected_start is nothing then
                // Legacy lock payloads without a start time are still honored
                // while the recorded process is alive.
                set h2_owner_live to CsvInspector.pid_alive(h2_owner_pid, h2_root)
            else
                set h2_owner_live to CsvInspector.pid_alive_with_start(h2_owner_pid, h2_expected_start, h2_root)
            end
            if h2_owner_live is yes then
                give back {ok: no, acquired: no, stale: no, owner: h2_current.owner, message: "csv_inspector is already running (pid " + to_text(h2_owner_pid) + ")"}
            end
            set h2_stale to yes
            set h2_detached to CsvInspector.detach_lock_path(h2_path, "stale")
            if h2_detached.ok is no then
                if CsvInspector.lstat_optional(h2_path) is not nothing then
                    give back {ok: no, acquired: no, stale: yes, owner: h2_current.owner, message: "cannot remove stale lock " + CsvInspector.escape_for_terminal(h2_path) + ": " + CsvInspector.escape_for_terminal(h2_detached.message)}
                end
            end
            if h2_detached.ok is yes then
                set h2_detached_owner to CsvInspector.read_lock(h2_detached.path)
                if h2_detached_owner.ok is yes and CsvInspector.same_lock_owner(h2_detached_owner.owner, h2_current.owner) is yes then
                    CsvInspector.remove_file_quiet(h2_detached.path)
                else
                    CsvInspector.restore_detached_lock(h2_detached.path, h2_path)
                    give back {ok: no, acquired: no, stale: yes, owner: h2_current.owner, message: "lock changed during stale reclamation: " + CsvInspector.escape_for_terminal(h2_path)}
                end
            end
        end
        set h2_payload to CsvInspector.lock_payload_for(h2_pid, h2_session, h2_root)
        if is_record(h2_payload) and is_text(h2_payload.pid_start) and trim(h2_payload.pid_start) is "" then
            // A valid numeric PID may already have exited before start-time
            // lookup; record an explicit nonmatching marker so the payload
            // still passes structural validation and is treated as stale.
            // If the PID is still alive but its start time cannot be read,
            // fail closed rather than create a lock that others could steal.
            if CsvInspector.valid_pid_number(h2_pid) > 0 and CsvInspector.normalized_proc_root(h2_root) is not "" and CsvInspector.pid_alive(h2_pid, h2_root) is no then
                set h2_payload.pid_start to "unavailable"
            else
                give back {ok: no, acquired: no, stale: h2_stale, owner: h2_payload, message: "cannot read process start time for lock owner"}
            end
        end
        set h2_created to no
        set h2_create_problem to ""
        try
            set h2_created to files.create_exclusive(h2_path, json.stringify(h2_payload) + "\n")
        catch error of Error h2_problem
            set h2_create_problem to h2_problem.message
        end
        if h2_created is no then
            set h2_failure_message to "cannot write lock " + CsvInspector.escape_for_terminal(h2_path)
            if h2_create_problem is not "" then
                set h2_failure_message to h2_failure_message + ": " + CsvInspector.escape_for_terminal(h2_create_problem)
            else
                set h2_failure_message to h2_failure_message + ": lock changed during acquisition"
            end
            give back {ok: no, acquired: no, stale: h2_stale, owner: h2_payload, message: h2_failure_message}
        end
        set h2_created_stat to CsvInspector.lstat_optional(h2_path)
        if h2_created_stat is nothing then
            give back {ok: no, acquired: no, stale: h2_stale, owner: h2_payload, message: "cannot verify lock " + CsvInspector.escape_for_terminal(h2_path) + ": file disappeared"}
        end
        if h2_created_stat.is_symlink is yes or h2_created_stat.kind is not "file" then
            CsvInspector.remove_file_quiet(h2_path)
            give back {ok: no, acquired: no, stale: h2_stale, owner: h2_payload, message: "cannot verify lock " + CsvInspector.escape_for_terminal(h2_path) + ": not a regular file"}
        end
        give back {ok: yes, acquired: yes, stale: h2_stale, owner: h2_payload, message: ""}
    end

    to acquire_lock_wait(h2_path, h2_pid, h2_session, h2_root, h2_timeout, h2_poll)
        set h2_wait to CsvInspector.to_number_or(h2_timeout, 0)
        if h2_wait <= 0 then
            give back CsvInspector.acquire_lock(h2_path, h2_pid, h2_session, h2_root)
        end
        if h2_wait > MAX_LOCK_WAIT then
            set h2_wait to MAX_LOCK_WAIT
        end
        set h2_interval to CsvInspector.to_number_or(h2_poll, 0.05)
        if h2_interval <= 0 then
            set h2_interval to 0.05
        end
        if h2_interval < MIN_LOCK_POLL then
            set h2_interval to MIN_LOCK_POLL
        end
        set h2_attempts to math.floor(h2_wait / h2_interval)
        if h2_attempts < 1 then
            set h2_attempts to 1
        end
        if h2_attempts > MAX_LOCK_ATTEMPTS then
            set h2_attempts to MAX_LOCK_ATTEMPTS
            set h2_interval to h2_wait / h2_attempts
        end
        set h2_result to CsvInspector.acquire_lock(h2_path, h2_pid, h2_session, h2_root)
        set h2_tries to 1
        while h2_result.acquired is no and h2_tries < h2_attempts
            if starts_with(to_text(h2_result.message), "cannot ") then
                give back h2_result
            end
            time.sleep(h2_interval)
            set h2_result to CsvInspector.acquire_lock(h2_path, h2_pid, h2_session, h2_root)
            set h2_tries to h2_tries + 1
        end
        if h2_result.acquired is no and h2_result.ok is no then
            set h2_result.message to h2_result.message + " (waited " + to_text(h2_wait) + "s)"
        end
        give back h2_result
    end

    to lock_start_time_matches(h2_owner, h2_pid)
        if not is_record(h2_owner) then
            give back no
        end
        if h2_owner.pid_start is nothing then
            give back yes
        end
        if not is_text(h2_owner.pid_start) then
            give back no
        end
        set h2_recorded_start to trim(h2_owner.pid_start)
        if h2_recorded_start is "" then
            give back no
        end
        if h2_recorded_start is "unavailable" then
            give back yes
        end
        set h2_owner_number to CsvInspector.valid_pid_number(h2_pid)
        if h2_owner_number <= 0 then
            give back no
        end
        set h2_actual_start to CsvInspector.process_start_time(h2_owner_number, "/proc")
        if h2_actual_start is "" then
            // Process may have exited; only an observable mismatch rejects.
            give back yes
        end
        give back h2_actual_start is h2_recorded_start
    end

    to release_lock(h2_path, h2_pid)
        if not is_text(h2_path) or trim(h2_path) is "" then
            give back {ok: no, message: "no lock path given"}
        end
        if CsvInspector.lstat_optional(h2_path) is nothing then
            if CsvInspector.lstat_optional(CsvInspector.lock_guard_path(h2_path)) is nothing then
                give back {ok: yes, message: ""}
            end
        end
        set lg_acq to CsvInspector.lock_guard_acquire(h2_path, h2_pid, "release", "/proc")
        if lg_acq.acquired is no then
            give back {ok: no, message: "cannot acquire lock release guard: " + to_text(lg_acq.message)}
        end
        set lg_result to CsvInspector.release_lock_under_guard(h2_path, h2_pid)
        set lg_rel to CsvInspector.lock_guard_release(h2_path, h2_pid, "release")
        if lg_rel.ok is no then
            set lg_result.message to to_text(lg_result.message) + "; " + lg_rel.message
            if lg_result.ok is yes then
                set lg_result.ok to no
            end
        end
        give back lg_result
    end

    to release_lock_under_guard(h2_path, h2_pid)
        if not is_text(h2_path) then
            give back {ok: no, message: "no lock path given"}
        end
        if trim(h2_path) is "" then
            give back {ok: no, message: "no lock path given"}
        end
        set h2_stat to CsvInspector.lstat_optional(h2_path)
        if h2_stat is nothing then
            give back {ok: yes, message: ""}
        end
        if h2_stat.is_symlink is yes or h2_stat.kind is "symlink" then
            give back {ok: no, message: "refusing to remove symbolic link lock " + CsvInspector.escape_for_terminal(h2_path)}
        end
        if h2_stat.kind is not "file" then
            give back {ok: no, message: "refusing to remove non-regular lock " + CsvInspector.escape_for_terminal(h2_path)}
        end
        set h2_current to CsvInspector.read_lock(h2_path)
        if h2_current.ok is no then
            give back {ok: no, message: "cannot verify lock before release: " + CsvInspector.escape_for_terminal(h2_current.message)}
        end
        if CsvInspector.valid_lock_owner(h2_current.owner) is no then
            give back {ok: no, message: "cannot verify lock owner before release"}
        end
        set h2_owner_pid to CsvInspector.valid_pid_number(h2_current.owner.pid)
        if h2_owner_pid is not CsvInspector.valid_pid_number(h2_pid) then
            give back {ok: no, message: "lock is owned by pid " + to_text(h2_owner_pid)}
        end
        if CsvInspector.lock_start_time_matches(h2_current.owner, h2_owner_pid) is no then
            give back {ok: no, message: "lock owner start time mismatch"}
        end
        set h2_detached to CsvInspector.detach_lock_path(h2_path, "release")
        if h2_detached.ok is no then
            give back {ok: no, message: "cannot remove lock " + CsvInspector.escape_for_terminal(h2_path) + ": " + CsvInspector.escape_for_terminal(h2_detached.message)}
        end
        set h2_detached_owner to CsvInspector.read_lock(h2_detached.path)
        if h2_detached_owner.ok is no or CsvInspector.same_lock_owner(h2_detached_owner.owner, h2_current.owner) is no then
            CsvInspector.restore_detached_lock(h2_detached.path, h2_path)
            give back {ok: no, message: "lock changed during release"}
        end
        CsvInspector.remove_file_quiet(h2_detached.path)
        give back {ok: yes, message: ""}
    end

    to release_lock_session(h2_path, h2_pid, h2_session)
        if not is_text(h2_path) then
            give back {ok: no, message: "no lock path given"}
        end
        if trim(h2_path) is "" then
            give back {ok: no, message: "no lock path given"}
        end
        if not is_text(h2_session) then
            give back {ok: no, message: "invalid lock session"}
        end
        if trim(h2_session) is "" then
            give back {ok: no, message: "invalid lock session"}
        end
        if CsvInspector.lstat_optional(h2_path) is nothing then
            if CsvInspector.lstat_optional(CsvInspector.lock_guard_path(h2_path)) is nothing then
                give back {ok: yes, message: ""}
            end
        end
        set lg_acq to CsvInspector.lock_guard_acquire(h2_path, h2_pid, h2_session, "/proc")
        if lg_acq.acquired is no then
            give back {ok: no, message: "cannot acquire lock release guard: " + to_text(lg_acq.message)}
        end
        set lg_result to CsvInspector.release_lock_session_under_guard(h2_path, h2_pid, h2_session)
        set lg_rel to CsvInspector.lock_guard_release(h2_path, h2_pid, h2_session)
        if lg_rel.ok is no then
            set lg_result.message to to_text(lg_result.message) + "; " + lg_rel.message
            if lg_result.ok is yes then
                set lg_result.ok to no
            end
        end
        give back lg_result
    end

    to release_lock_session_under_guard(h2_path, h2_pid, h2_session)
        set h2_stat to CsvInspector.lstat_optional(h2_path)
        if h2_stat is nothing then
            give back {ok: yes, message: ""}
        end
        if h2_stat.is_symlink is yes or h2_stat.kind is "symlink" then
            give back {ok: no, message: "refusing to remove symbolic link lock " + CsvInspector.escape_for_terminal(h2_path)}
        end
        if h2_stat.kind is not "file" then
            give back {ok: no, message: "refusing to remove non-regular lock " + CsvInspector.escape_for_terminal(h2_path)}
        end
        set h2_current to CsvInspector.read_lock(h2_path)
        if h2_current.ok is no then
            give back {ok: no, message: "cannot verify lock before release: " + CsvInspector.escape_for_terminal(h2_current.message)}
        end
        if CsvInspector.valid_lock_owner(h2_current.owner) is no then
            give back {ok: no, message: "cannot verify lock owner before release"}
        end
        set h2_owner_pid to CsvInspector.valid_pid_number(h2_current.owner.pid)
        if h2_owner_pid is not CsvInspector.valid_pid_number(h2_pid) then
            give back {ok: no, message: "lock is owned by pid " + to_text(h2_owner_pid)}
        end
        set h2_wanted_session to trim(to_text(h2_session))
        if h2_wanted_session is "" then
            give back {ok: no, message: "invalid lock session"}
        end
        set h2_owner_session to trim(to_text(h2_current.owner.session))
        if h2_owner_session is not h2_wanted_session then
            give back {ok: no, message: "lock is owned by another session"}
        end
        if CsvInspector.lock_start_time_matches(h2_current.owner, h2_owner_pid) is no then
            give back {ok: no, message: "lock owner start time mismatch"}
        end
        set h2_detached to CsvInspector.detach_lock_path(h2_path, "release")
        if h2_detached.ok is no then
            give back {ok: no, message: "cannot remove lock " + CsvInspector.escape_for_terminal(h2_path) + ": " + CsvInspector.escape_for_terminal(h2_detached.message)}
        end
        set h2_detached_owner to CsvInspector.read_lock(h2_detached.path)
        if h2_detached_owner.ok is no or CsvInspector.same_lock_owner(h2_detached_owner.owner, h2_current.owner) is no then
            CsvInspector.restore_detached_lock(h2_detached.path, h2_path)
            give back {ok: no, message: "lock changed during release"}
        end
        CsvInspector.remove_file_quiet(h2_detached.path)
        give back {ok: yes, message: ""}
    end

    to count_rows_from_raw(ck_raw, ck_has_header, ck_skip_blank)
        if not is_list(ck_raw) then
            give back 0
        end
        set ck_effective to []
        for each ck_row in ck_raw
            if ck_skip_blank is yes and CsvInspector.is_blank_row(ck_row) is yes then
                set ck_effective to ck_effective
            else
                append("ck_effective", ck_row)
            end
        end
        set ck_count to length(ck_effective)
        if ck_has_header is yes and ck_count > 0 then
            set ck_count to ck_count - 1
        end
        give back ck_count
    end

    to plain_count_options(po_options)
        if po_options.count_only is no then
            give back no
        end
        if po_options.errors_only is yes then
            give back no
        end
        if po_options.strict is yes then
            give back no
        end
        if po_options.snapshot_save is not nothing then
            give back no
        end
        if po_options.filters is not nothing then
            if length(po_options.filters) > 0 then
                give back no
            end
        end
        if po_options.sort_column is not nothing or po_options.unique_column is not nothing then
            give back no
        end
        if po_options.limit is not nothing or po_options.columns is not nothing then
            give back no
        end
        if po_options.offset is not nothing then
            if CsvInspector.to_number_or(po_options.offset, 0) > 0 then
                give back no
            end
        end
        give back yes
    end

    // ---- command runner ----------------------------------------------------
    to run_cli(h2_arguments)
        set h2_result to nothing
        try
            set h2_result to CsvInspector.run_cli_inner(h2_arguments)
        catch error of Error h2_problem
            set h2_failure to "unexpected failure: " + CsvInspector.escape_for_terminal(to_text(h2_problem.message))
            console.error("Error: " + h2_failure)
            set h2_result to {ok: no, message: h2_failure, output: ""}
        end
        if is_record(h2_result) is no then
            set h2_result to {ok: no, message: "unexpected failure", output: ""}
        end
        if h2_result.exit_code is nothing then
            if h2_result.ok is yes then
                set h2_result.exit_code to 0
            else
                set h2_result.exit_code to 1
            end
        end
        give back h2_result
    end

    to run_cli_inner(h2_arguments)
        set h2_parsed to CsvInspector.parse_arguments(h2_arguments)
        if h2_parsed.error is "help" then
            set h2_help_text to CsvInspector.usage()
            say h2_help_text
            give back {ok: yes, message: "", output: h2_help_text}
        end
        if h2_parsed.error is "version" then
            set h2_version_text to CsvInspector.version_text()
            say h2_version_text
            give back {ok: yes, message: "", output: h2_version_text}
        end
        if h2_parsed.error is not nothing then
            console.error("Error: " + CsvInspector.escape_for_terminal(h2_parsed.error))
            console.error(CsvInspector.usage())
            set h2_error_text to to_text(h2_parsed.error)
            if starts_with(h2_error_text, "Unknown option:") then
                set h2_error_text to "unknown option:" + text.slice(h2_error_text, 15, length(h2_error_text) - 15)
            end
            give back {ok: no, message: h2_error_text, output: ""}
        end
        set h2_options to h2_parsed.options
        set h2_table to nothing
        set h2_errors to []
        set h2_message to ""
        set h2_input_path to nothing
        if h2_options.snapshot_load is not nothing then
            set h2_input_path to h2_options.snapshot_load
            set h2_cli_key to CsvInspector.snapshot_cli_key_status(h2_options.allow_unkeyed_snapshot)
            if h2_cli_key.ok is no then
                console.error("Error: " + CsvInspector.escape_for_terminal(h2_cli_key.message))
                give back {ok: no, message: h2_cli_key.message, output: ""}
            end
            if h2_options.recover is no then
                set h2_loaded to CsvInspector.read_snapshot_file_value(h2_options.snapshot_load, h2_cli_key.key)
            else
                set h2_loaded to CsvInspector.load_or_recover_snapshot_value(h2_options.snapshot_load, h2_cli_key.key)
            end
            if h2_loaded.ok is no then
                console.error("Error: " + CsvInspector.escape_for_terminal(h2_loaded.message))
                give back {ok: no, message: h2_loaded.message, output: ""}
            end
            if h2_loaded.recovered is yes then
                console.error("Warning: recovered snapshot after error: " + CsvInspector.escape_for_terminal(h2_loaded.message))
            end
            set h2_table to h2_loaded.table
            set h2_loaded_delimiter to h2_loaded.payload.delimiter
            if h2_loaded_delimiter is nothing then
                set h2_loaded_delimiter to ","
            end
            set h2_loaded_header to h2_loaded.payload.has_header
            if h2_loaded_header is nothing then
                set h2_loaded_header to yes
            end
            set h2_meta to {source: to_text(h2_options.snapshot_load), delimiter: h2_loaded_delimiter, has_header: h2_loaded_header, saved_options: {}}
        else
            if h2_parsed.path is nothing then
                console.error("Error: No CSV file given.")
                give back {ok: no, message: "No CSV file given.", output: ""}
            end
            set h2_input_path to h2_parsed.path
            set h2_text_read to CsvInspector.read_text_bounded(h2_parsed.path, MAX_INPUT_BYTES)
            if h2_text_read.ok is no then
                set h2_read_message to "cannot read " + to_text(h2_parsed.path) + ": " + to_text(h2_text_read.message)
                console.error("Error: " + CsvInspector.escape_for_terminal(h2_read_message))
                give back {ok: no, message: CsvInspector.escape_for_terminal(h2_read_message), output: ""}
            end
            set h2_text to h2_text_read.text
            // --count uses the same parser, limits, delimiter validation, and
            // error handling as the full path so counts agree exactly and
            // malformed input never silently reports zero rows.
            set h2_parsed_table to CsvInspector.parse_with_options(h2_text, h2_options)
            if h2_parsed_table.ok is no then
                for each h2_error in h2_parsed_table.errors
                    console.error("Error: row " + CsvInspector.escape_for_terminal(h2_error.row) + ": " + CsvInspector.escape_for_terminal(h2_error.message))
                end
                give back {ok: no, message: h2_parsed_table.message, output: ""}
            end
            set h2_table to h2_parsed_table
            set h2_errors to h2_parsed_table.errors
            set h2_meta to {source: h2_parsed.path, delimiter: h2_parsed_table.delimiter, has_header: h2_options.has_header, saved_options: {}}
        end
        set h2_meta.saved_options to CsvInspector.snapshot_options(h2_options)
        set h2_meta.backup to CsvInspector.backup_wanted(h2_options)
        if h2_options.allow_unkeyed_snapshot is yes then
            set h2_meta.allow_unkeyed to yes
        end
        if h2_options.snapshot_save is not nothing then
            set h2_save_backup to h2_options.snapshot_save + ".bak"
            if h2_input_path is not nothing then
                if CsvInspector.paths_alias(h2_save_backup, h2_input_path) then
                    set h2_backup_alias_message to "--save backup must not overwrite the input file."
                    console.error("Error: " + h2_backup_alias_message)
                    give back {ok: no, message: h2_backup_alias_message, output: ""}
                end
            end
            set h2_lock_path to h2_options.lock_path
            if h2_lock_path is nothing then
                set h2_lock_path to CsvInspector.default_lock_path(h2_options.snapshot_save)
            end
            if h2_options.use_lock is yes then
                set h2_alias to CsvInspector.paths_alias(h2_lock_path, h2_options.snapshot_save)
                if CsvInspector.paths_alias(h2_lock_path, h2_options.snapshot_save + ".bak") then
                    set h2_alias to yes
                end
                if h2_input_path is not nothing then
                    if CsvInspector.paths_alias(h2_lock_path, h2_input_path) then
                        set h2_alias to yes
                    end
                end
                if h2_alias is yes then
                    set h2_alias_message to "--lock must not match the snapshot, backup, or input path."
                    console.error("Error: " + h2_alias_message)
                    give back {ok: no, message: h2_alias_message, output: ""}
                end
            end
            set h2_pid to CsvInspector.current_pid()
            set h2_session to CsvInspector.new_session(h2_pid)
            if h2_options.use_lock is yes then
                set h2_acquired to CsvInspector.acquire_lock_wait(h2_lock_path, h2_pid, h2_session, "/proc", h2_options.lock_timeout, h2_options.lock_poll)
                if h2_acquired.acquired is no then
                    console.error("Error: " + CsvInspector.escape_for_terminal(h2_acquired.message))
                    give back {ok: no, message: h2_acquired.message, output: ""}
                end
            end
            set h2_saved to {ok: no, message: "cannot write snapshot"}
            try
                set h2_saved to CsvInspector.save_snapshot(h2_options.snapshot_save, h2_table, h2_meta)
            catch error of Error h2_save_problem
                set h2_saved to {ok: no, message: "cannot write snapshot " + CsvInspector.escape_for_terminal(h2_options.snapshot_save) + ": " + CsvInspector.escape_for_terminal(h2_save_problem.message)}
            end
            if h2_options.use_lock is yes then
                set h2_released to CsvInspector.release_lock_session(h2_lock_path, h2_pid, h2_session)
                if h2_released.ok is no then
                    console.error("Warning: " + CsvInspector.escape_for_terminal(h2_released.message))
                end
            end
            if h2_saved.ok is no then
                console.error("Error: " + CsvInspector.escape_for_terminal(h2_saved.message))
                give back {ok: no, message: h2_saved.message, output: ""}
            end
        end
        if h2_options.errors_only is yes then
            set h2_error_text to CsvInspector.render_errors(h2_errors)
            say h2_error_text
            give back {ok: yes, message: h2_message, output: h2_error_text}
        end
        set h2_final to CsvInspector.transform_table(h2_table, h2_options)
        if h2_final is nothing or not is_record(h2_final) then
            give back {ok: no, message: "transform failed", output: ""}
        end
        if h2_final.ok is no then
            set h2_transform_message to CsvInspector.escape_for_terminal(to_text(h2_final.message))
            console.error("Error: " + h2_transform_message)
            give back {ok: no, message: h2_transform_message, output: ""}
        end
        set h2_render_checked to CsvInspector.render_output_checked(h2_final, h2_options)
        if h2_render_checked.ok is no then
            console.error(CsvInspector.escape_for_terminal(h2_render_checked.message))
            give back {ok: no, message: h2_render_checked.message, output: ""}
        end
        say h2_render_checked.output
        give back {ok: yes, message: h2_message, output: h2_render_checked.output}
    end

    to main(f43_arguments)
        set f43_result to CsvInspector.run_cli(f43_arguments)
        give back f43_result
    end

    export all
end
