// app-dust core: a deterministic disk usage analyzer. It walks directory
// trees, totals apparent file sizes, and renders a depth-limited tree with
// proportional size bars. The walking, aggregation, sorting, and rendering
// layers are pure functions so they can be tested without a terminal.
module Dust
    constant APP_NAME to "app-dust"
    constant APP_VERSION to "0.1.0"
    constant DEFAULT_DEPTH to 3
    constant DEFAULT_BAR_WIDTH to 10
    constant SIZE_WIDTH to 10
    constant MAX_WALK_DEPTH to 64
    constant DEFAULT_CONCURRENCY to 4
    constant MAX_CONCURRENCY to 32
    constant SIZE_UNITS to ["kB", "MB", "GB", "TB", "PB", "EB"]
    to repeat_text(rpt_text, rpt_count)
        set rpt_result to ""
        set rpt_index to 0
        while rpt_index < rpt_count
            set rpt_result to rpt_result + rpt_text
            set rpt_index to rpt_index + 1
        end
        give back rpt_result
    end
    to without_last(wtl_values)
        set wtl_result to []
        set wtl_index to 0
        while wtl_index < length(wtl_values) - 1
            set wtl_result to push(wtl_result, wtl_values[wtl_index])
            set wtl_index to wtl_index + 1
        end
        give back wtl_result
    end
    to remove_value(rmv_values, rmv_target)
        set rmv_result to []
        for each rmv_value in rmv_values
            if rmv_value is not rmv_target then
                set rmv_result to push(rmv_result, rmv_value)
            end
        end
        give back rmv_result
    end
    to is_digit_text(idt_value)
        if length(idt_value) is 0 then
            give back no
        end
        set idt_index to 0
        while idt_index < length(idt_value)
            if text.contains("0123456789", text.slice(idt_value, idt_index, 1)) is no then
                give back no
            end
            set idt_index to idt_index + 1
        end
        give back yes
    end
    to parse_nonnegative_int(pni_value)
        set pni_clean to text.trim(to_text(pni_value))
        if is_digit_text(pni_clean) is no then
            give back nothing
        end
        give back to_number(pni_clean)
    end
    to split_list(spl_value)
        set spl_result to []
        for each spl_part in text.split(spl_value, ",")
            set spl_clean to text.trim(spl_part)
            if spl_clean is not "" and contains(spl_result, spl_clean) is no then
                set spl_result to push(spl_result, spl_clean)
            end
        end
        give back spl_result
    end
    to append_list(apl_current, apl_extra)
        set apl_result to apl_current
        for each apl_value in apl_extra
            if contains(apl_result, apl_value) is no then
                set apl_result to push(apl_result, apl_value)
            end
        end
        give back apl_result
    end
    to default_options()
        give back {depth: DEFAULT_DEPTH, hidden: no, excludes: [], bars: yes, bar_width: DEFAULT_BAR_WIDTH, sort_field: "size", sort_desc: yes, dirs_only: no, min_size: 0, json: no, help: no, version: no, tui: no, size_mode: "apparent", hard_links: "count", one_file_system: no, concurrency: DEFAULT_CONCURRENCY, stream: yes, stream_batch: 128, metadata: nothing, read_file: nothing, list_directory: nothing, mount_table: nothing, targets: [], errors: []}
    end
    to record_get(rec_value, rec_name, rec_fallback)
        if not is_record(rec_value) then
            give back rec_fallback
        end
        for each rec_key in keys(rec_value)
            if rec_key is rec_name then
                set rec_found to collections.field(rec_value, rec_key)
                if rec_found is nothing then
                    give back rec_fallback
                end
                give back rec_found
            end
        end
        give back rec_fallback
    end
    to nonnegative(value_value)
        if not is_number(value_value) then
            give back 0
        end
        if value_value < 0 then
            give back 0
        end
        give back value_value
    end
    to normalize_size_mode(smd_value)
        set smd_clean to text.lowercase(text.trim(to_text(smd_value)))
        if smd_clean is "apparent" or smd_clean is "size" or smd_clean is "logical" then
            give back "apparent"
        end
        if smd_clean is "allocated" or smd_clean is "disk" or smd_clean is "blocks" then
            give back "allocated"
        end
        give back nothing
    end
    to normalize_hard_links(hlk_value)
        set hlk_clean to text.lowercase(text.trim(to_text(hlk_value)))
        if hlk_clean is "count" or hlk_clean is "all" or hlk_clean is "separate" then
            give back "count"
        end
        if hlk_clean is "unique" or hlk_clean is "dedupe" or hlk_clean is "first" then
            give back "unique"
        end
        give back nothing
    end
    to metadata_for(mdf_path, mdf_options)
        set mdf_probe to mdf_options.metadata
        if mdf_probe is nothing then
            give back nothing
        end
        try
            set mdf_value to mdf_probe(mdf_path)
            if is_record(mdf_value) then
                give back mdf_value
            end
            give back nothing
        catch error of Error mdf_problem
            give back {exists: yes, readable: no, error: to_text(mdf_problem)}
        end
    end
    to list_directory_for(ldf_path, ldf_options)
        set ldf_lister to ldf_options.list_directory
        if ldf_lister is not nothing then
            give back ldf_lister(ldf_path)
        end
        give back path.list(ldf_path)
    end
    to hard_link_id(hlid_meta)
        set hlid_inode to record_get(hlid_meta, "inode", nothing)
        set hlid_device to record_get(hlid_meta, "device", nothing)
        if hlid_inode is not nothing then
            if hlid_device is not nothing then
                give back to_text(hlid_device) + ":" + to_text(hlid_inode)
            end
            give back "inode:" + to_text(hlid_inode)
        end
        set hlid_link to record_get(hlid_meta, "link_id", nothing)
        if hlid_link is not nothing then
            give back to_text(hlid_link)
        end
        give back ""
    end
    to metadata_allocated(meta_value, meta_apparent)
        set meta_allocated to record_get(meta_value, "allocated", nothing)
        if is_number(meta_allocated) then
            give back nonnegative(meta_allocated)
        end
        set meta_blocks to record_get(meta_value, "blocks", nothing)
        if is_number(meta_blocks) then
            set meta_block_size to record_get(meta_value, "block_size", 512)
            if not is_number(meta_block_size) or meta_block_size <= 0 then
                set meta_block_size to 512
            end
            give back nonnegative(meta_blocks * meta_block_size)
        end
        if record_get(meta_value, "sparse", no) is yes then
            give back 0
        end
        give back meta_apparent
    end
    to read_file_size_with(rfsw_path, rfsw_options)
        set rfsw_reader to rfsw_options.read_file
        if rfsw_reader is nothing then
            give back read_file_size(rfsw_path)
        end
        try
            set rfsw_text to rfsw_reader(rfsw_path)
            give back {ok: yes, size: length(bytes.from_text(rfsw_text)), message: ""}
        catch error of Error rfsw_problem
            give back {ok: no, size: 0, message: rfsw_problem.message}
        end
    end
    to option_value_present(ovp_arguments, ovp_index)
        if ovp_index + 1 >= length(ovp_arguments) then
            give back no
        end
        set ovp_next to ovp_arguments[ovp_index + 1]
        if text.starts_with(ovp_next, "-") is yes and length(ovp_next) > 1 then
            give back no
        end
        give back yes
    end
    to parse_args(par_arguments)
        set par_options to default_options()
        set par_direction_set to no
        set par_index to 0
        while par_index < length(par_arguments)
            set par_argument to par_arguments[par_index]
            if par_argument is "--help" or par_argument is "-h" then
                set par_options.help to yes
            else if par_argument is "--version" or par_argument is "-V" then
                set par_options.version to yes
            else if par_argument is "--json" then
                set par_options.json to yes
            else if par_argument is "--tui" then
                set par_options.tui to yes
            else if par_argument is "--apparent" then
                set par_options.size_mode to "apparent"
            else if par_argument is "--allocated" then
                set par_options.size_mode to "allocated"
            else if par_argument is "--one-file-system" then
                set par_options.one_file_system to yes
            else if par_argument is "--stream" then
                set par_options.stream to yes
            else if par_argument is "--no-stream" then
                set par_options.stream to no
            else if par_argument is "--size-mode" then
                if option_value_present(par_arguments, par_index) is yes then
                    set par_index to par_index + 1
                    set par_mode to normalize_size_mode(par_arguments[par_index])
                    if par_mode is nothing then
                        set par_options.errors to push(par_options.errors, "invalid value for --size-mode: " + par_arguments[par_index])
                    else
                        set par_options.size_mode to par_mode
                    end
                else
                    set par_options.errors to push(par_options.errors, "--size-mode needs a value")
                end
            else if text.starts_with(par_argument, "--size-mode=") then
                set par_raw to text.slice(par_argument, 12, length(par_argument) - 12)
                set par_mode to normalize_size_mode(par_raw)
                if par_mode is nothing then
                    set par_options.errors to push(par_options.errors, "invalid value for --size-mode: " + par_raw)
                else
                    set par_options.size_mode to par_mode
                end
            else if par_argument is "--hard-links" then
                if option_value_present(par_arguments, par_index) is yes then
                    set par_index to par_index + 1
                    set par_mode to normalize_hard_links(par_arguments[par_index])
                    if par_mode is nothing then
                        set par_options.errors to push(par_options.errors, "invalid value for --hard-links: " + par_arguments[par_index])
                    else
                        set par_options.hard_links to par_mode
                    end
                else
                    set par_options.errors to push(par_options.errors, "--hard-links needs a value")
                end
            else if text.starts_with(par_argument, "--hard-links=") then
                set par_raw to text.slice(par_argument, 13, length(par_argument) - 13)
                set par_mode to normalize_hard_links(par_raw)
                if par_mode is nothing then
                    set par_options.errors to push(par_options.errors, "invalid value for --hard-links: " + par_raw)
                else
                    set par_options.hard_links to par_mode
                end
            else if par_argument is "--concurrency" or par_argument is "--threads" or par_argument is "-j" then
                if option_value_present(par_arguments, par_index) is yes then
                    set par_index to par_index + 1
                    set par_value to parse_nonnegative_int(par_arguments[par_index])
                    if par_value is nothing or par_value < 1 then
                        set par_options.errors to push(par_options.errors, "invalid value for " + par_argument + ": " + par_arguments[par_index])
                    else
                        set par_options.concurrency to par_value
                    end
                else
                    set par_options.errors to push(par_options.errors, par_argument + " needs a value")
                end
            else if text.starts_with(par_argument, "--concurrency=") then
                set par_raw to text.slice(par_argument, 14, length(par_argument) - 14)
                set par_value to parse_nonnegative_int(par_raw)
                if par_value is nothing or par_value < 1 then
                    set par_options.errors to push(par_options.errors, "invalid value for --concurrency: " + par_raw)
                else
                    set par_options.concurrency to par_value
                end
            else if text.starts_with(par_argument, "--threads=") then
                set par_raw to text.slice(par_argument, 10, length(par_argument) - 10)
                set par_value to parse_nonnegative_int(par_raw)
                if par_value is nothing or par_value < 1 then
                    set par_options.errors to push(par_options.errors, "invalid value for --threads: " + par_raw)
                else
                    set par_options.concurrency to par_value
                end
            else if par_argument is "--stream-batch" or par_argument is "--batch-size" then
                if option_value_present(par_arguments, par_index) is yes then
                    set par_index to par_index + 1
                    set par_value to parse_nonnegative_int(par_arguments[par_index])
                    if par_value is nothing or par_value < 1 then
                        set par_options.errors to push(par_options.errors, "invalid value for " + par_argument + ": " + par_arguments[par_index])
                    else
                        set par_options.stream_batch to par_value
                    end
                else
                    set par_options.errors to push(par_options.errors, par_argument + " needs a value")
                end
            else if text.starts_with(par_argument, "--stream-batch=") then
                set par_raw to text.slice(par_argument, 15, length(par_argument) - 15)
                set par_value to parse_nonnegative_int(par_raw)
                if par_value is nothing or par_value < 1 then
                    set par_options.errors to push(par_options.errors, "invalid value for --stream-batch: " + par_raw)
                else
                    set par_options.stream_batch to par_value
                end
            else if text.starts_with(par_argument, "--batch-size=") then
                set par_raw to text.slice(par_argument, 13, length(par_argument) - 13)
                set par_value to parse_nonnegative_int(par_raw)
                if par_value is nothing or par_value < 1 then
                    set par_options.errors to push(par_options.errors, "invalid value for --batch-size: " + par_raw)
                else
                    set par_options.stream_batch to par_value
                end
            else if par_argument is "--mount-table" then
                if option_value_present(par_arguments, par_index) is yes then
                    set par_index to par_index + 1
                    set par_options.mount_table to par_arguments[par_index]
                else
                    set par_options.errors to push(par_options.errors, "--mount-table needs a value")
                end
            else if text.starts_with(par_argument, "--mount-table=") then
                set par_raw to text.slice(par_argument, 14, length(par_argument) - 14)
                if par_raw is "" then
                    set par_options.errors to push(par_options.errors, "--mount-table needs a value")
                else
                    set par_options.mount_table to par_raw
                end
            else if par_argument is "--hidden" or par_argument is "--all" or par_argument is "-a" then
                set par_options.hidden to yes
            else if par_argument is "--dirs-only" then
                set par_options.dirs_only to yes
            else if par_argument is "--no-bars" then
                set par_options.bars to no
            else if par_argument is "--asc" then
                set par_options.sort_desc to no
                set par_direction_set to yes
            else if par_argument is "--desc" then
                set par_options.sort_desc to yes
                set par_direction_set to yes
            else if par_argument is "--depth" or par_argument is "-d" then
                if option_value_present(par_arguments, par_index) is yes then
                    set par_index to par_index + 1
                    set par_value to parse_nonnegative_int(par_arguments[par_index])
                    if par_value is nothing then
                        set par_options.errors to push(par_options.errors, "invalid value for " + par_argument + ": " + par_arguments[par_index])
                    else
                        set par_options.depth to par_value
                    end
                else
                    set par_options.errors to push(par_options.errors, par_argument + " needs a value")
                end
            else if text.starts_with(par_argument, "--depth=") then
                set par_raw to text.slice(par_argument, 8, length(par_argument) - 8)
                set par_value to parse_nonnegative_int(par_raw)
                if par_value is nothing then
                    set par_options.errors to push(par_options.errors, "invalid value for --depth: " + par_raw)
                else
                    set par_options.depth to par_value
                end
            else if par_argument is "--bar-width" then
                if option_value_present(par_arguments, par_index) is yes then
                    set par_index to par_index + 1
                    set par_value to parse_nonnegative_int(par_arguments[par_index])
                    if par_value is nothing then
                        set par_options.errors to push(par_options.errors, "invalid value for " + par_argument + ": " + par_arguments[par_index])
                    else
                        set par_options.bar_width to par_value
                        if par_value > 0 then
                            set par_options.bars to yes
                        end
                    end
                else
                    set par_options.errors to push(par_options.errors, par_argument + " needs a value")
                end
            else if text.starts_with(par_argument, "--bar-width=") then
                set par_raw to text.slice(par_argument, 12, length(par_argument) - 12)
                set par_value to parse_nonnegative_int(par_raw)
                if par_value is nothing then
                    set par_options.errors to push(par_options.errors, "invalid value for --bar-width: " + par_raw)
                else
                    set par_options.bar_width to par_value
                    if par_value > 0 then
                        set par_options.bars to yes
                    end
                end
            else if par_argument is "--min-size" then
                if option_value_present(par_arguments, par_index) is yes then
                    set par_index to par_index + 1
                    set par_value to parse_nonnegative_int(par_arguments[par_index])
                    if par_value is nothing then
                        set par_options.errors to push(par_options.errors, "invalid value for " + par_argument + ": " + par_arguments[par_index])
                    else
                        set par_options.min_size to par_value
                    end
                else
                    set par_options.errors to push(par_options.errors, par_argument + " needs a value")
                end
            else if text.starts_with(par_argument, "--min-size=") then
                set par_raw to text.slice(par_argument, 11, length(par_argument) - 11)
                set par_value to parse_nonnegative_int(par_raw)
                if par_value is nothing then
                    set par_options.errors to push(par_options.errors, "invalid value for --min-size: " + par_raw)
                else
                    set par_options.min_size to par_value
                end
            else if par_argument is "--sort" then
                if option_value_present(par_arguments, par_index) is yes then
                    set par_index to par_index + 1
                    set par_field to text.lowercase(text.trim(par_arguments[par_index]))
                    if par_field is "size" or par_field is "files" or par_field is "name" then
                        set par_options.sort_field to par_field
                        if par_direction_set is no then
                            if par_field is "name" then
                                set par_options.sort_desc to no
                            else
                                set par_options.sort_desc to yes
                            end
                        end
                    else
                        set par_options.errors to push(par_options.errors, "invalid value for " + par_argument + ": " + par_field)
                    end
                else
                    set par_options.errors to push(par_options.errors, par_argument + " needs a value")
                end
            else if text.starts_with(par_argument, "--sort=") then
                set par_field to text.lowercase(text.trim(text.slice(par_argument, 7, length(par_argument) - 7)))
                if par_field is "size" or par_field is "files" or par_field is "name" then
                    set par_options.sort_field to par_field
                    if par_direction_set is no then
                        if par_field is "name" then
                            set par_options.sort_desc to no
                        else
                            set par_options.sort_desc to yes
                        end
                    end
                else
                    set par_options.errors to push(par_options.errors, "invalid value for --sort: " + par_field)
                end
            else if text.starts_with(par_argument, "--exclude=") then
                set par_items to split_list(text.slice(par_argument, 10, length(par_argument) - 10))
                if length(par_items) is 0 then
                    set par_options.errors to push(par_options.errors, "--exclude needs a value")
                else
                    set par_options.excludes to append_list(par_options.excludes, par_items)
                end
            else if par_argument is "--exclude" or par_argument is "-e" then
                if option_value_present(par_arguments, par_index) is yes then
                    set par_index to par_index + 1
                    set par_items to split_list(par_arguments[par_index])
                    if length(par_items) is 0 then
                        set par_options.errors to push(par_options.errors, par_argument + " needs a value")
                    else
                        set par_options.excludes to append_list(par_options.excludes, par_items)
                    end
                else
                    set par_options.errors to push(par_options.errors, par_argument + " needs a value")
                end
            else if par_argument is "--" then
                set par_position to par_index + 1
                while par_position < length(par_arguments)
                    set par_options.targets to push(par_options.targets, par_arguments[par_position])
                    set par_position to par_position + 1
                end
                set par_index to length(par_arguments)
            else if text.starts_with(par_argument, "-") is yes and length(par_argument) > 1 then
                set par_options.errors to push(par_options.errors, "unknown option: " + par_argument)
            else
                set par_options.targets to push(par_options.targets, par_argument)
            end
            set par_index to par_index + 1
        end
        if length(par_options.targets) is 0 and length(par_options.errors) is 0 then
            set par_options.targets to ["."]
        end
        give back par_options
    end
    to format_size(fms_size)
        set fms_value to fms_size
        if fms_value < 0 then
            set fms_value to 0
        end
        if fms_value < 1024 then
            give back to_text(math.floor(fms_value)) + " B"
        end
        set fms_scaled to fms_value
        set fms_index to 0
        while fms_scaled >= 1024 and fms_index < length(SIZE_UNITS)
            set fms_scaled to fms_scaled / 1024
            set fms_index to fms_index + 1
        end
        set fms_rounded to round(fms_scaled * 10) / 10
        if fms_scaled >= 10 then
            set fms_rounded to round(fms_scaled)
        end
        give back to_text(fms_rounded) + " " + SIZE_UNITS[fms_index - 1]
    end
    to size_bar(sbr_size, sbr_total, sbr_width)
        if sbr_width <= 0 then
            give back ""
        end
        if sbr_total <= 0 then
            give back "[" + repeat_text(" ", sbr_width) + "]"
        end
        set sbr_filled to math.floor(sbr_size * sbr_width / sbr_total)
        if sbr_size > 0 and sbr_filled < 1 then
            set sbr_filled to 1
        end
        if sbr_filled > sbr_width then
            set sbr_filled to sbr_width
        end
        if sbr_filled < 0 then
            set sbr_filled to 0
        end
        give back "[" + repeat_text("#", sbr_filled) + repeat_text(" ", sbr_width - sbr_filled) + "]"
    end
    to pad_left(pdl_value, pdl_width)
        set pdl_text to to_text(pdl_value)
        if length(pdl_text) >= pdl_width then
            give back pdl_text
        end
        give back text.align(pdl_text, pdl_width, "right")
    end
    to file_word(fw_count)
        if fw_count is 1 then
            give back "file"
        end
        give back "files"
    end
    to directory_word(dw_count)
        if dw_count is 1 then
            give back "directory"
        end
        give back "directories"
    end
    to is_hidden_name(ihn_name)
        if ihn_name is "." or ihn_name is ".." then
            give back no
        end
        give back text.starts_with(ihn_name, ".")
    end
    to is_excluded(iex_name, iex_path, iex_options)
        for each iex_pattern in iex_options.excludes
            if iex_name is iex_pattern then
                give back yes
            end
            if text.contains(iex_path, iex_pattern) is yes then
                give back yes
            end
        end
        give back no
    end
    to keep_name(kpn_name, kpn_path, kpn_options)
        if kpn_name is "." or kpn_name is ".." then
            give back no
        end
        if is_hidden_name(kpn_name) is yes and kpn_options.hidden is no then
            give back no
        end
        if is_excluded(kpn_name, kpn_path, kpn_options) is yes then
            give back no
        end
        give back yes
    end
    to read_file_size(rfs_path)
        set rfs_text to nothing
        try
            set rfs_text to files.read(rfs_path)
        catch error of Error rfs_problem
            give back {ok: no, size: 0, message: rfs_problem.message}
        end
        give back {ok: yes, size: length(bytes.from_text(rfs_text)), message: ""}
    end
    to build_tree_legacy(bt_target, bt_options)
        set bt_name to path.filename(bt_target)
        if bt_name is nothing then
            set bt_name to bt_target
        end
        set bt_root to {name: bt_name, path: bt_target, depth: 0, ancestors: [], signatures: [], signature: "", initialized: no, listing: nothing, index: 0, children: [], errors: [], size: 0, files: 0, dirs: 0, is_dir: no, truncated: no, resolved: ""}
        set bt_stack to [bt_root]
        set bt_result to nothing
        while length(bt_stack) > 0
            set bt_frame to bt_stack[length(bt_stack) - 1]
            set bt_stack to without_last(bt_stack)
            if bt_frame.initialized is no then
                set bt_frame.initialized to yes
                set bt_listing to nothing
                try
                    set bt_listing to path.list(bt_frame.path)
                catch error of Error bt_problem
                    set bt_listing to nothing
                end
                if bt_listing is nothing then
                    set bt_read to read_file_size(bt_frame.path)
                    set bt_frame.is_dir to no
                    set bt_frame.size to bt_read.size
                    set bt_frame.files to 1
                    set bt_frame.dirs to 0
                    if bt_read.ok is no then
                        set bt_frame.errors to push(bt_frame.errors, {path: bt_frame.path, message: bt_read.message})
                    end
                    set bt_frame.done to yes
                else
                    set bt_frame.is_dir to yes
                    set bt_frame.listing to bt_listing
                    set bt_frame.size to 0
                    set bt_frame.files to 0
                    set bt_frame.dirs to 1
                    set bt_frame.resolved to path.resolve(bt_frame.path)
                    set bt_frame.signature to text.join(bt_listing, "\n")
                    if contains(bt_frame.ancestors, bt_frame.resolved) is yes then
                        set bt_frame.errors to push(bt_frame.errors, {path: bt_frame.path, message: "directory cycle detected"})
                        set bt_frame.truncated to yes
                        set bt_frame.done to yes
                    else if length(bt_listing) > 0 and contains(without_last(bt_frame.signatures), bt_frame.signature) is yes then
                        set bt_frame.errors to push(bt_frame.errors, {path: bt_frame.path, message: "directory cycle detected"})
                        set bt_frame.truncated to yes
                        set bt_frame.done to yes
                    else if bt_frame.depth >= MAX_WALK_DEPTH then
                        set bt_frame.errors to push(bt_frame.errors, {path: bt_frame.path, message: "maximum walk depth reached"})
                        set bt_frame.truncated to yes
                        set bt_frame.done to yes
                    end
                end
            end
            if bt_frame.done is yes then
                set bt_node to {name: bt_frame.name, path: bt_frame.path, is_dir: bt_frame.is_dir, size: bt_frame.size, files: bt_frame.files, dirs: bt_frame.dirs, children: bt_frame.children, errors: bt_frame.errors, truncated: bt_frame.truncated}
                if length(bt_stack) is 0 then
                    set bt_result to bt_node
                else
                    set bt_parent to bt_stack[length(bt_stack) - 1]
                    set bt_stack to without_last(bt_stack)
                    set bt_parent.children to push(bt_parent.children, bt_node)
                    set bt_parent.size to bt_parent.size + bt_node.size
                    set bt_parent.files to bt_parent.files + bt_node.files
                    set bt_parent.dirs to bt_parent.dirs + bt_node.dirs
                    for each bt_error in bt_node.errors
                        set bt_parent.errors to push(bt_parent.errors, bt_error)
                    end
                    set bt_stack to push(bt_stack, bt_parent)
                end
            else
                if bt_frame.index < length(bt_frame.listing) then
                    set bt_child_name to bt_frame.listing[bt_frame.index]
                    set bt_frame.index to bt_frame.index + 1
                    set bt_stack to push(bt_stack, bt_frame)
                    set bt_child_path to to_text(path.join(bt_frame.path, bt_child_name))
                    if keep_name(bt_child_name, bt_child_path, bt_options) is yes then
                        set bt_child_ancestors to push(bt_frame.ancestors, bt_frame.resolved)
                        set bt_child_signatures to push(bt_frame.signatures, bt_frame.signature)
                        set bt_child_frame to {name: bt_child_name, path: bt_child_path, depth: bt_frame.depth + 1, ancestors: bt_child_ancestors, signatures: bt_child_signatures, signature: "", initialized: no, listing: nothing, index: 0, children: [], errors: [], size: 0, files: 0, dirs: 0, is_dir: no, truncated: no, resolved: ""}
                        set bt_stack to push(bt_stack, bt_child_frame)
                    end
                else
                    set bt_frame.done to yes
                    set bt_stack to push(bt_stack, bt_frame)
                end
            end
        end
        if bt_result is nothing then
            set bt_result to {name: bt_name, path: bt_target, is_dir: no, size: 0, files: 1, dirs: 0, children: [], errors: [], truncated: no}
        end
        give back bt_result
    end
    to is_permission_text(ipt_value)
        set ipt_lower to text.lowercase(to_text(ipt_value))
        if text.contains(ipt_lower, "permission") is yes then
            give back yes
        end
        if text.contains(ipt_lower, "denied") is yes then
            give back yes
        end
        if text.contains(ipt_lower, "access") is yes then
            give back yes
        end
        if text.contains(ipt_lower, "eacces") is yes or text.contains(ipt_lower, "eperm") is yes then
            give back yes
        end
        if text.contains(ipt_lower, "not permitted") is yes then
            give back yes
        end
        give back no
    end
    to unescape_mount_path(ump_value)
        set ump_result to text.replace(ump_value, "\\040", " ")
        set ump_result to text.replace(ump_result, "\\011", "\t")
        set ump_result to text.replace(ump_result, "\\012", "\n")
        set ump_result to text.replace(ump_result, "\\134", "\\")
        give back ump_result
    end
    to mount_points_from_text(mpt_text)
        set mpt_result to []
        if not is_text(mpt_text) then
            give back mpt_result
        end
        for each mpt_line in text.split(mpt_text, "\n")
            set mpt_trimmed to text.trim(mpt_line)
            if mpt_trimmed is not "" and text.starts_with(mpt_trimmed, "#") is no then
                set mpt_clean to text.replace(mpt_trimmed, "\t", " ")
                set mpt_fields to []
                for each mpt_field in text.split(mpt_clean, " ")
                    if mpt_field is not "" then
                        set mpt_fields to push(mpt_fields, mpt_field)
                    end
                end
                if length(mpt_fields) > 1 then
                    set mpt_point to path.resolve(unescape_mount_path(mpt_fields[1]))
                    if contains(mpt_result, mpt_point) is no then
                        set mpt_result to push(mpt_result, mpt_point)
                    end
                end
            end
        end
        give back mpt_result
    end
    to mount_points_for(mpf_options)
        set mpf_table to mpf_options.mount_table
        if mpf_table is nothing then
            if mpf_options.one_file_system is no then
                give back []
            end
            try
                set mpf_table to files.read("/proc/self/mounts")
            catch error of Error mpf_problem
                give back []
            end
        end
        if is_list(mpf_table) then
            set mpf_result to []
            for each mpf_item in mpf_table
                set mpf_point to path.resolve(to_text(mpf_item))
                if contains(mpf_result, mpf_point) is no then
                    set mpf_result to push(mpf_result, mpf_point)
                end
            end
            give back mpf_result
        end
        if is_text(mpf_table) and files.exists(mpf_table) is yes then
            try
                give back mount_points_from_text(files.read(mpf_table))
            catch error of Error mpf_read_problem
                give back []
            end
        end
        give back mount_points_from_text(to_text(mpf_table))
    end
    to measure_file(msf_path, msf_options, msf_meta)
        set msf_apparent to 0
        set msf_message to ""
        set msf_ok to yes
        set msf_kind to ""
        set msf_meta_size to record_get(msf_meta, "size", nothing)
        if is_number(msf_meta_size) then
            set msf_apparent to nonnegative(msf_meta_size)
        else
            set msf_read to read_file_size_with(msf_path, msf_options)
            set msf_apparent to msf_read.size
            set msf_ok to msf_read.ok
            if msf_read.ok is no then
                set msf_message to msf_read.message
                if is_permission_text(msf_read.message) is yes then
                    set msf_kind to "permission_denied"
                else
                    set msf_kind to "read_error"
                end
            end
        end
        set msf_meta_error to record_get(msf_meta, "error", "")
        if msf_ok is yes and msf_meta_error is not "" then
            if record_get(msf_meta, "readable", yes) is no then
                set msf_message to to_text(msf_meta_error)
                set msf_ok to no
                if is_permission_text(msf_message) is yes then
                    set msf_kind to "permission_denied"
                else
                    set msf_kind to "read_error"
                end
            end
        end
        set msf_allocated to metadata_allocated(msf_meta, msf_apparent)
        set msf_has_allocated to is_number(record_get(msf_meta, "allocated", nothing)) or is_number(record_get(msf_meta, "blocks", nothing))
        set msf_sparse to record_get(msf_meta, "sparse", no)
        if msf_has_allocated is yes and msf_allocated < msf_apparent then
            set msf_sparse to yes
        end
        give back {ok: msf_ok, apparent_size: msf_apparent, allocated_size: msf_allocated, files: 1, message: msf_message, kind: msf_kind, link_id: hard_link_id(msf_meta), sparse: msf_sparse, duplicate: no}
    end
    to selected_size(ssz_apparent, ssz_allocated, ssz_options)
        if ssz_options.size_mode is "allocated" then
            give back ssz_allocated
        end
        give back ssz_apparent
    end
    to empty_node(emn_name, emn_path)
        give back {name: emn_name, path: emn_path, is_dir: no, size: 0, apparent_size: 0, allocated_size: 0, files: 1, dirs: 0, children: [], errors: [], truncated: no, error_node: no, duplicate: no, sparse: no, mount_boundary: no, link_id: ""}
    end
    to scan_tree(bt_target, bt_options, bt_on_event)
        set bt_name to path.filename(bt_target)
        if bt_name is nothing then
            set bt_name to bt_target
        end
        set bt_mounts to mount_points_for(bt_options)
        set bt_seen_links to []
        set bt_visited to 0
        set bt_root_meta to metadata_for(bt_target, bt_options)
        set bt_root_device to record_get(bt_root_meta, "device", nothing)
        set bt_root to {name: bt_name, path: bt_target, depth: 0, ancestors: [], signatures: [], signature: "", initialized: no, listing: nothing, index: 0, children: [], errors: [], size: 0, apparent_size: 0, allocated_size: 0, files: 0, dirs: 0, is_dir: no, truncated: no, resolved: "", meta: bt_root_meta, device: bt_root_device, duplicate: no, sparse: no, error_node: no, mount_boundary: no, link_id: "", done: no}
        set bt_stack to [bt_root]
        set bt_result to nothing
        while length(bt_stack) > 0
            set bt_frame to bt_stack[length(bt_stack) - 1]
            set bt_stack to without_last(bt_stack)
            if bt_frame.initialized is no then
                set bt_frame.initialized to yes
                set bt_frame.resolved to path.resolve(bt_frame.path)
                set bt_meta to bt_frame.meta
                if bt_meta is nothing then
                    set bt_meta to metadata_for(bt_frame.path, bt_options)
                    set bt_frame.meta to bt_meta
                end
                set bt_frame.device to record_get(bt_meta, "device", bt_frame.device)
                set bt_boundary to no
                if bt_frame.depth > 0 and bt_options.one_file_system is yes then
                    if contains(bt_mounts, bt_frame.resolved) is yes then
                        set bt_boundary to yes
                    end
                    if bt_root_device is not nothing and bt_frame.device is not nothing then
                        if to_text(bt_root_device) is not to_text(bt_frame.device) then
                            set bt_boundary to yes
                        end
                    end
                end
                if bt_boundary is yes then
                    set bt_frame.is_dir to yes
                    set bt_frame.dirs to 1
                    set bt_frame.error_node to yes
                    set bt_frame.truncated to yes
                    set bt_frame.mount_boundary to yes
                    set bt_frame.errors to push(bt_frame.errors, {path: bt_frame.path, message: "mount point boundary", kind: "mount_boundary"})
                    set bt_frame.done to yes
                else if contains(bt_frame.ancestors, bt_frame.resolved) is yes then
                    set bt_frame.is_dir to yes
                    set bt_frame.dirs to 1
                    set bt_frame.error_node to yes
                    set bt_frame.truncated to yes
                    set bt_frame.errors to push(bt_frame.errors, {path: bt_frame.path, message: "directory cycle detected", kind: "cycle"})
                    set bt_frame.done to yes
                else
                    set bt_meta_dir to record_get(bt_meta, "is_dir", no)
                    set bt_meta_file to record_get(bt_meta, "is_file", no)
                    set bt_meta_readable to record_get(bt_meta, "readable", yes)
                    set bt_meta_error to record_get(bt_meta, "error", "")
                    set bt_listing to nothing
                    set bt_problem to ""
                    if bt_meta is not nothing and bt_meta_file is yes then
                        set bt_listing to nothing
                    else if bt_meta is not nothing and bt_meta_dir is yes and (bt_meta_readable is no or bt_meta_error is not "") then
                        set bt_problem to bt_meta_error
                        if bt_problem is "" then
                            set bt_problem to "permission denied"
                        end
                    else
                        try
                            set bt_listing to list_directory_for(bt_frame.path, bt_options)
                        catch error of Error bt_listing_problem
                            set bt_listing to nothing
                            set bt_problem to to_text(bt_listing_problem)
                        end
                    end
                    if bt_listing is not nothing then
                        set bt_frame.is_dir to yes
                        set bt_frame.listing to bt_listing
                        set bt_frame.dirs to 1
                        set bt_frame.resolved to path.resolve(bt_frame.path)
                        set bt_frame.signature to text.join(bt_listing, "\n")
                        if length(bt_listing) > 0 and contains(without_last(bt_frame.signatures), bt_frame.signature) is yes then
                            set bt_frame.error_node to yes
                            set bt_frame.truncated to yes
                            set bt_frame.errors to push(bt_frame.errors, {path: bt_frame.path, message: "directory cycle detected", kind: "cycle"})
                            set bt_frame.done to yes
                        else if bt_frame.depth >= MAX_WALK_DEPTH then
                            set bt_frame.error_node to yes
                            set bt_frame.truncated to yes
                            set bt_frame.errors to push(bt_frame.errors, {path: bt_frame.path, message: "maximum walk depth reached", kind: "depth_limit"})
                            set bt_frame.done to yes
                        end
                    else
                        set bt_looks_dir to bt_meta_dir
                        if bt_meta is nothing and files.exists(bt_frame.path + "/") is yes then
                            set bt_looks_dir to yes
                        end
                        if bt_looks_dir is yes then
                            set bt_frame.is_dir to yes
                            set bt_frame.dirs to 1
                            set bt_frame.error_node to yes
                            set bt_frame.truncated to yes
                            set bt_message to "permission denied while reading directory"
                            if is_permission_text(bt_problem) is no and bt_problem is not "" then
                                set bt_message to "cannot read directory"
                            end
                            if bt_problem is not "" then
                                set bt_message to bt_message + ": " + bt_problem
                            end
                            set bt_frame.errors to push(bt_frame.errors, {path: bt_frame.path, message: bt_message, kind: "permission_denied"})
                            set bt_frame.done to yes
                        else
                            set bt_measure to measure_file(bt_frame.path, bt_options, bt_meta)
                            set bt_measure.files to 1
                            if bt_options.hard_links is "unique" and bt_measure.link_id is not "" then
                                if contains(bt_seen_links, bt_measure.link_id) is yes then
                                    set bt_measure.duplicate to yes
                                    set bt_measure.apparent_size to 0
                                    set bt_measure.allocated_size to 0
                                    set bt_measure.files to 0
                                else
                                    set bt_seen_links to push(bt_seen_links, bt_measure.link_id)
                                end
                            end
                            set bt_frame.apparent_size to bt_measure.apparent_size
                            set bt_frame.allocated_size to bt_measure.allocated_size
                            set bt_frame.size to selected_size(bt_measure.apparent_size, bt_measure.allocated_size, bt_options)
                            set bt_frame.files to bt_measure.files
                            set bt_frame.duplicate to bt_measure.duplicate
                            set bt_frame.sparse to bt_measure.sparse
                            set bt_frame.link_id to bt_measure.link_id
                            if bt_measure.ok is no and bt_measure.message is not "" then
                                set bt_frame.error_node to yes
                                set bt_frame.errors to push(bt_frame.errors, {path: bt_frame.path, message: bt_measure.message, kind: bt_measure.kind})
                            end
                            set bt_frame.done to yes
                        end
                    end
                end
            end
            if bt_frame.done is yes then
                set bt_node to {name: bt_frame.name, path: bt_frame.path, is_dir: bt_frame.is_dir, size: bt_frame.size, apparent_size: bt_frame.apparent_size, allocated_size: bt_frame.allocated_size, files: bt_frame.files, dirs: bt_frame.dirs, children: bt_frame.children, errors: bt_frame.errors, truncated: bt_frame.truncated, error_node: bt_frame.error_node, duplicate: bt_frame.duplicate, sparse: bt_frame.sparse, mount_boundary: bt_frame.mount_boundary, link_id: bt_frame.link_id}
                set bt_visited to bt_visited + 1
                if bt_on_event is not nothing and bt_options.stream is yes then
                    try
                        bt_on_event({event: "node", node: bt_node, path: bt_node.path, name: bt_node.name, is_dir: bt_node.is_dir, size: bt_node.size, apparent_size: bt_node.apparent_size, allocated_size: bt_node.allocated_size, files: bt_node.files, dirs: bt_node.dirs, depth: bt_frame.depth, visited: bt_visited, done: length(bt_stack) is 0})
                    catch error of Error bt_event_problem
                        set bt_visited to bt_visited
                    end
                end
                if length(bt_stack) is 0 then
                    set bt_result to bt_node
                else
                    set bt_parent to bt_stack[length(bt_stack) - 1]
                    set bt_stack to without_last(bt_stack)
                    set bt_parent.children to push(bt_parent.children, bt_node)
                    set bt_parent.size to bt_parent.size + bt_node.size
                    set bt_parent.apparent_size to bt_parent.apparent_size + bt_node.apparent_size
                    set bt_parent.allocated_size to bt_parent.allocated_size + bt_node.allocated_size
                    set bt_parent.files to bt_parent.files + bt_node.files
                    set bt_parent.dirs to bt_parent.dirs + bt_node.dirs
                    for each bt_error in bt_node.errors
                        set bt_parent.errors to push(bt_parent.errors, bt_error)
                    end
                    set bt_stack to push(bt_stack, bt_parent)
                end
            else
                if bt_frame.index < length(bt_frame.listing) then
                    set bt_child_name to bt_frame.listing[bt_frame.index]
                    set bt_frame.index to bt_frame.index + 1
                    set bt_stack to push(bt_stack, bt_frame)
                    set bt_child_path to to_text(path.join(bt_frame.path, bt_child_name))
                    if keep_name(bt_child_name, bt_child_path, bt_options) is yes then
                        set bt_child_ancestors to push(bt_frame.ancestors, bt_frame.resolved)
                        set bt_child_signatures to push(bt_frame.signatures, bt_frame.signature)
                        set bt_child_frame to {name: bt_child_name, path: bt_child_path, depth: bt_frame.depth + 1, ancestors: bt_child_ancestors, signatures: bt_child_signatures, signature: "", initialized: no, listing: nothing, index: 0, children: [], errors: [], size: 0, apparent_size: 0, allocated_size: 0, files: 0, dirs: 0, is_dir: no, truncated: no, resolved: "", meta: nothing, device: nothing, duplicate: no, sparse: no, error_node: no, mount_boundary: no, link_id: "", done: no}
                        set bt_stack to push(bt_stack, bt_child_frame)
                    end
                else
                    set bt_frame.done to yes
                    set bt_stack to push(bt_stack, bt_frame)
                end
            end
        end
        if bt_result is nothing then
            set bt_result to empty_node(bt_name, bt_target)
        end
        give back bt_result
    end
    to build_tree(bt_target, bt_options)
        give back scan_tree(bt_target, bt_options, nothing)
    end
    to analyze_stream(ans_targets, ans_options, ans_on_event)
        set ans_trees to []
        set ans_errors to []
        set ans_total to 0
        set ans_apparent to 0
        set ans_allocated to 0
        set ans_files to 0
        set ans_dirs to 0
        for each ans_target in ans_targets
            if files.exists(ans_target) is no then
                set ans_errors to push(ans_errors, {path: ans_target, message: "no such file or directory", kind: "missing"})
            else
                set ans_tree to scan_tree(ans_target, ans_options, ans_on_event)
                set ans_trees to push(ans_trees, ans_tree)
                set ans_total to ans_total + ans_tree.size
                set ans_apparent to ans_apparent + ans_tree.apparent_size
                set ans_allocated to ans_allocated + ans_tree.allocated_size
                set ans_files to ans_files + ans_tree.files
                set ans_dirs to ans_dirs + ans_tree.dirs
                for each ans_tree_error in ans_tree.errors
                    set ans_errors to push(ans_errors, ans_tree_error)
                end
            end
        end
        give back {trees: ans_trees, errors: ans_errors, total: ans_total, apparent_total: ans_apparent, allocated_total: ans_allocated, files: ans_files, dirs: ans_dirs}
    end
    to node_field_value(nfv_node, nfv_field)
        if nfv_field is "files" then
            give back nfv_node.files
        end
        if nfv_field is "dirs" then
            give back nfv_node.dirs
        end
        give back nfv_node.size
    end
    to sort_nodes(srt_nodes, srt_options)
        if length(srt_nodes) is 0 then
            give back []
        end
        if srt_options.sort_field is "name" then
            set srt_named to sort(srt_nodes, "name")
            if srt_options.sort_desc is yes then
                give back reverse(srt_named)
            end
            give back srt_named
        end
        set srt_wrapped to []
        for each srt_node in srt_nodes
            set srt_value to node_field_value(srt_node, srt_options.sort_field)
            set srt_key to srt_value
            if srt_options.sort_desc is yes then
                set srt_key to 0 - srt_value
            end
            set srt_wrapped to push(srt_wrapped, {item: srt_node, key: srt_key, name: srt_node.name})
        end
        set srt_wrapped to sort(srt_wrapped, "name")
        set srt_wrapped to sort(srt_wrapped, "key")
        set srt_result to []
        for each srt_item in srt_wrapped
            set srt_result to push(srt_result, srt_item.item)
        end
        give back srt_result
    end
    to visible_children(vsc_node, vsc_options)
        if vsc_node.is_dir is no then
            give back []
        end
        set vsc_result to []
        for each vsc_child in vsc_node.children
            set vsc_include to yes
            if vsc_options.dirs_only is yes and vsc_child.is_dir is no then
                set vsc_include to no
            end
            if vsc_child.size < vsc_options.min_size then
                set vsc_include to no
            end
            if vsc_include is yes then
                set vsc_result to push(vsc_result, vsc_child)
            end
        end
        give back sort_nodes(vsc_result, vsc_options)
    end
    to should_descend(shd_depth, shd_options)
        if shd_options.depth <= 0 then
            give back yes
        end
        give back shd_depth < shd_options.depth
    end
    to render_line(rln_node, rln_total, rln_options, rln_prefix, rln_connector)
        set rln_bar to ""
        if rln_options.bars is yes then
            set rln_bar to "  " + size_bar(rln_node.size, rln_total, rln_options.bar_width)
        end
        set rln_name to rln_node.name
        if rln_node.is_dir is yes then
            set rln_name to rln_name + "/"
        end
        set rln_detail to ""
        if rln_node.is_dir is yes and length(rln_node.children) > 0 then
            set rln_detail to "  (" + to_text(rln_node.files) + " " + file_word(rln_node.files) + ")"
        end
        if record_get(rln_node, "duplicate", no) is yes then
            set rln_detail to rln_detail + "  (hard link, counted once)"
        end
        if record_get(rln_node, "sparse", no) is yes then
            set rln_detail to rln_detail + "  (sparse)"
        end
        if record_get(rln_node, "mount_boundary", no) is yes then
            set rln_detail to rln_detail + "  (mount boundary)"
        end
        if rln_node.truncated is yes then
            set rln_detail to rln_detail + "  ..."
        end
        if record_get(rln_node, "error_node", no) is yes and length(rln_node.errors) > 0 then
            set rln_detail to rln_detail + "  [" + rln_node.errors[0].message + "]"
        end
        give back rln_prefix + rln_connector + pad_left(format_size(rln_node.size), SIZE_WIDTH) + rln_bar + "  " + rln_name + rln_detail
    end
    to render_tree(rt_tree, rt_options)
        set rt_stack to [{node: rt_tree, prefix: "", last: yes, depth: 0, root: yes}]
        set rt_lines to []
        while length(rt_stack) > 0
            set rt_item to rt_stack[length(rt_stack) - 1]
            set rt_stack to without_last(rt_stack)
            set rt_connector to ""
            if rt_item.root is no then
                if rt_item.last is yes then
                    set rt_connector to "`-- "
                else
                    set rt_connector to "|-- "
                end
            end
            set rt_lines to push(rt_lines, render_line(rt_item.node, rt_tree.size, rt_options, rt_item.prefix, rt_connector))
            if rt_item.node.is_dir is yes and should_descend(rt_item.depth, rt_options) is yes then
                set rt_children to visible_children(rt_item.node, rt_options)
                set rt_index to length(rt_children) - 1
                while rt_index >= 0
                    set rt_child to rt_children[rt_index]
                    set rt_child_last to no
                    if rt_index is length(rt_children) - 1 then
                        set rt_child_last to yes
                    end
                    set rt_child_prefix to rt_item.prefix
                    if rt_item.root is no then
                        if rt_item.last is yes then
                            set rt_child_prefix to rt_item.prefix + "    "
                        else
                            set rt_child_prefix to rt_item.prefix + "|   "
                        end
                    end
                    set rt_stack to push(rt_stack, {node: rt_child, prefix: rt_child_prefix, last: rt_child_last, depth: rt_item.depth + 1, root: no})
                    set rt_index to rt_index - 1
                end
            end
        end
        give back text.join(rt_lines, "\n")
    end
    to render_result(rr_result, rr_options)
        set rr_blocks to []
        for each rr_tree in rr_result.trees
            set rr_blocks to push(rr_blocks, render_tree(rr_tree, rr_options))
        end
        set rr_output to text.join(rr_blocks, "\n\n")
        if length(rr_result.trees) > 0 then
            set rr_summary to "Total: " + format_size(rr_result.total) + " in " + to_text(rr_result.files) + " " + file_word(rr_result.files) + " across " + to_text(rr_result.dirs) + " " + directory_word(rr_result.dirs)
            if rr_output is "" then
                set rr_output to rr_summary
            else
                set rr_output to rr_output + "\n\n" + rr_summary
            end
        end
        give back rr_output
    end
    to plain_errors(ple_errors)
        set ple_result to []
        for each ple_error in ple_errors
            set ple_result to push(ple_result, {path: ple_error.path, message: ple_error.message, kind: record_get(ple_error, "kind", "")})
        end
        give back ple_result
    end
    to json_node_record(jnr_node, jnr_truncated, jnr_children)
        give back {name: jnr_node.name, path: jnr_node.path, is_dir: jnr_node.is_dir, size: jnr_node.size, apparent_size: record_get(jnr_node, "apparent_size", jnr_node.size), allocated_size: record_get(jnr_node, "allocated_size", jnr_node.size), human_size: format_size(jnr_node.size), files: jnr_node.files, dirs: jnr_node.dirs, children: jnr_children, error_node: record_get(jnr_node, "error_node", no), duplicate: record_get(jnr_node, "duplicate", no), sparse: record_get(jnr_node, "sparse", no), mount_boundary: record_get(jnr_node, "mount_boundary", no), link_id: record_get(jnr_node, "link_id", ""), truncated: jnr_truncated, errors: plain_errors(jnr_node.errors)}
    end
    to json_tree(jt_tree, jt_options)
        set jt_top_kids to []
        set jt_top_down to no
        if jt_tree.is_dir is yes and length(jt_tree.children) > 0 and should_descend(0, jt_options) is yes then
            set jt_top_down to yes
            set jt_top_kids to visible_children(jt_tree, jt_options)
        end
        set jt_top_truncated to jt_tree.truncated
        if jt_tree.is_dir is yes and length(jt_tree.children) > 0 and jt_top_down is no then
            set jt_top_truncated to yes
        end
        set jt_root_frame to {node: jt_tree, depth: 0, kids: jt_top_kids, index: 0, children_json: [], truncated: jt_top_truncated}
        set jt_stack to [jt_root_frame]
        set jt_result to nothing
        while length(jt_stack) > 0
            set jt_frame to jt_stack[length(jt_stack) - 1]
            set jt_stack to without_last(jt_stack)
            if jt_frame.index < length(jt_frame.kids) then
                set jt_child to jt_frame.kids[jt_frame.index]
                set jt_frame.index to jt_frame.index + 1
                set jt_stack to push(jt_stack, jt_frame)
                set jt_child_down to no
                set jt_child_kids to []
                if jt_child.is_dir is yes and length(jt_child.children) > 0 and should_descend(jt_frame.depth + 1, jt_options) is yes then
                    set jt_child_down to yes
                    set jt_child_kids to visible_children(jt_child, jt_options)
                end
                set jt_child_truncated to jt_child.truncated
                if jt_child.is_dir is yes and length(jt_child.children) > 0 and jt_child_down is no then
                    set jt_child_truncated to yes
                end
                set jt_stack to push(jt_stack, {node: jt_child, depth: jt_frame.depth + 1, kids: jt_child_kids, index: 0, children_json: [], truncated: jt_child_truncated})
            else
                set jt_node to jt_frame.node
                set jt_record to json_node_record(jt_node, jt_frame.truncated, jt_frame.children_json)
                if length(jt_stack) is 0 then
                    set jt_result to jt_record
                else
                    set jt_parent to jt_stack[length(jt_stack) - 1]
                    set jt_stack to without_last(jt_stack)
                    set jt_parent.children_json to push(jt_parent.children_json, jt_record)
                    set jt_stack to push(jt_stack, jt_parent)
                end
            end
        end
        if jt_result is nothing then
            set jt_result to json_node_record(jt_tree, jt_tree.truncated, [])
        end
        give back jt_result
    end
    to report_to_json(rj_result, rj_options)
        set rj_targets to []
        for each rj_tree in rj_result.trees
            set rj_targets to push(rj_targets, json_tree(rj_tree, rj_options))
        end
        give back {total: rj_result.total, apparent_total: record_get(rj_result, "apparent_total", rj_result.total), allocated_total: record_get(rj_result, "allocated_total", rj_result.total), files: rj_result.files, dirs: rj_result.dirs, size_mode: rj_options.size_mode, hard_links: rj_options.hard_links, one_file_system: rj_options.one_file_system, targets: rj_targets, errors: plain_errors(rj_result.errors)}
    end
    to analyze(an_targets, an_options)
        give back analyze_stream(an_targets, an_options, nothing)
    end
    to tui_collect_dir_paths(tcd_tree, tcd_limit)
        set tcd_result to []
        set tcd_stack to [{node: tcd_tree, depth: 0}]
        while length(tcd_stack) > 0
            set tcd_item to tcd_stack[length(tcd_stack) - 1]
            set tcd_stack to without_last(tcd_stack)
            if tcd_item.node.is_dir is yes then
                if tcd_limit <= 0 or tcd_item.depth < tcd_limit then
                    if contains(tcd_result, tcd_item.node.path) is no then
                        set tcd_result to push(tcd_result, tcd_item.node.path)
                    end
                    if tcd_limit <= 0 or tcd_item.depth + 1 < tcd_limit then
                        for each tcd_child in tcd_item.node.children
                            if tcd_child.is_dir is yes then
                                set tcd_stack to push(tcd_stack, {node: tcd_child, depth: tcd_item.depth + 1})
                            end
                        end
                    end
                end
            end
        end
        give back tcd_result
    end
    to tui_rows(trw_state)
        set trw_rows to []
        set trw_stack to [{node: trw_state.tree, depth: 0, prefix: "", last: yes, root: yes}]
        while length(trw_stack) > 0
            set trw_item to trw_stack[length(trw_stack) - 1]
            set trw_stack to without_last(trw_stack)
            set trw_expanded to contains(trw_state.expanded, trw_item.node.path)
            set trw_has_children to no
            if trw_item.node.is_dir is yes and length(trw_item.node.children) > 0 then
                set trw_has_children to yes
            end
            set trw_rows to push(trw_rows, {node: trw_item.node, depth: trw_item.depth, prefix: trw_item.prefix, last: trw_item.last, root: trw_item.root, expanded: trw_expanded, has_children: trw_has_children})
            if trw_expanded is yes and trw_has_children is yes then
                set trw_children to visible_children(trw_item.node, trw_state.options)
                set trw_index to length(trw_children) - 1
                while trw_index >= 0
                    set trw_child to trw_children[trw_index]
                    set trw_child_last to no
                    if trw_index is length(trw_children) - 1 then
                        set trw_child_last to yes
                    end
                    set trw_child_prefix to trw_item.prefix
                    if trw_item.root is no then
                        if trw_item.last is yes then
                            set trw_child_prefix to trw_item.prefix + "    "
                        else
                            set trw_child_prefix to trw_item.prefix + "|   "
                        end
                    end
                    set trw_stack to push(trw_stack, {node: trw_child, depth: trw_item.depth + 1, prefix: trw_child_prefix, last: trw_child_last, root: no})
                    set trw_index to trw_index - 1
                end
            end
        end
        give back trw_rows
    end
    to tui_state_from(tsf_targets, tsf_options, tsf_result)
        set tsf_tree to empty_node(to_text(tsf_targets[0]), to_text(tsf_targets[0]))
        if length(tsf_result.trees) > 0 then
            set tsf_tree to tsf_result.trees[0]
        end
        set tsf_state to {targets: tsf_targets, options: tsf_options, result: tsf_result, tree: tsf_tree, expanded: tui_collect_dir_paths(tsf_tree, tsf_options.depth), selected: 0, running: yes, message: "", rows: []}
        set tsf_state.rows to tui_rows(tsf_state)
        give back tsf_state
    end
    to tui_open(tuo_targets, tuo_options)
        give back tui_state_from(tuo_targets, tuo_options, analyze(tuo_targets, tuo_options))
    end
    to tui_visible_rows(tvr_state)
        give back tui_rows(tvr_state)
    end
    to tui_clamp_selection(tcs_state)
        if length(tcs_state.rows) is 0 then
            set tcs_state.selected to 0
        else if tcs_state.selected >= length(tcs_state.rows) then
            set tcs_state.selected to length(tcs_state.rows) - 1
        else if tcs_state.selected < 0 then
            set tcs_state.selected to 0
        end
        give back tcs_state
    end
    to tui_selected_row(tsr_state)
        if length(tsr_state.rows) is 0 then
            give back nothing
        end
        set tsr_index to tsr_state.selected
        if tsr_index < 0 or tsr_index >= length(tsr_state.rows) then
            set tsr_index to 0
        end
        give back tsr_state.rows[tsr_index]
    end
    to tui_expand(tex_state, tex_path)
        if contains(tex_state.expanded, tex_path) is no then
            set tex_state.expanded to push(tex_state.expanded, tex_path)
        end
        set tex_state.rows to tui_rows(tex_state)
        give back tui_clamp_selection(tex_state)
    end
    to tui_collapse(tco_state, tco_path)
        set tco_state.expanded to remove_value(tco_state.expanded, tco_path)
        set tco_state.rows to tui_rows(tco_state)
        give back tui_clamp_selection(tco_state)
    end
    to tui_toggle(ttg_state, ttg_path, ttg_expand)
        if ttg_expand is yes then
            give back tui_expand(ttg_state, ttg_path)
        end
        give back tui_collapse(ttg_state, ttg_path)
    end
    to tui_parent_index(tpi_rows, tpi_index)
        if tpi_index <= 0 or tpi_index >= length(tpi_rows) then
            give back tpi_index
        end
        set tpi_depth to tpi_rows[tpi_index].depth
        set tpi_cursor to tpi_index - 1
        while tpi_cursor >= 0
            if tpi_rows[tpi_cursor].depth < tpi_depth then
                give back tpi_cursor
            end
            set tpi_cursor to tpi_cursor - 1
        end
        give back tpi_index
    end
    to tui_next_sort(tns_field)
        if tns_field is "size" then
            give back "files"
        end
        if tns_field is "files" then
            give back "name"
        end
        give back "size"
    end
    to tui_refresh(trf_state)
        set trf_result to analyze(trf_state.targets, trf_state.options)
        set trf_state.result to trf_result
        if length(trf_result.trees) > 0 then
            set trf_state.tree to trf_result.trees[0]
        end
        set trf_kept to []
        for each trf_path in trf_state.expanded
            if contains(tui_collect_dir_paths(trf_state.tree, 0), trf_path) is yes then
                set trf_kept to push(trf_kept, trf_path)
            end
        end
        set trf_state.expanded to trf_kept
        set trf_state.rows to tui_rows(trf_state)
        set trf_state.message to "rescanned"
        give back tui_clamp_selection(trf_state)
    end
    to tui_apply_key(tak_state, tak_key)
        set tak_raw to text.trim(tak_key)
        set tak_command to text.lowercase(tak_raw)
        if tak_command is "" or tak_command is "q" or tak_command is "quit" or tak_command is "exit" then
            set tak_state.running to no
            give back tak_state
        end
        set tak_row to tui_selected_row(tak_state)
        if tak_command is "j" or tak_command is "down" or tak_command is "next" then
            set tak_state.selected to tak_state.selected + 1
            set tak_state.message to ""
        else if tak_command is "k" or tak_command is "up" or tak_command is "prev" then
            set tak_state.selected to tak_state.selected - 1
            set tak_state.message to ""
        else if tak_command is "g" or tak_command is "home" then
            set tak_state.selected to 0
            set tak_state.message to ""
        else if tak_raw is "G" or tak_command is "end" then
            set tak_state.selected to length(tak_state.rows) - 1
            set tak_state.message to ""
        else if tak_command is "enter" or tak_command is "return" or tak_command is "space" or tak_command is "right" or tak_command is "l" or tak_command is "+" then
            if tak_row is not nothing and tak_row.has_children is yes then
                set tak_expand to no
                if tak_row.expanded is no then
                    set tak_expand to yes
                end
                set tak_state to tui_toggle(tak_state, tak_row.node.path, tak_expand)
            end
        else if tak_command is "left" or tak_command is "h" or tak_command is "-" then
            if tak_row is not nothing then
                if tak_row.expanded is yes and tak_row.has_children is yes then
                    set tak_state to tui_collapse(tak_state, tak_row.node.path)
                else
                    set tak_state.selected to tui_parent_index(tak_state.rows, tak_state.selected)
                end
            end
        else if tak_command is "a" or tak_command is "expand-all" then
            set tak_state.expanded to tui_collect_dir_paths(tak_state.tree, 0)
            set tak_state.rows to tui_rows(tak_state)
            set tak_state.message to "expanded all"
        else if tak_command is "c" or tak_command is "collapse-all" then
            set tak_state.expanded to []
            set tak_state.rows to tui_rows(tak_state)
            set tak_state.message to "collapsed all"
        else if tak_command is "s" or tak_command is "sort" then
            set tak_sort_options to tak_state.options
            set tak_sort_options.sort_field to tui_next_sort(tak_sort_options.sort_field)
            set tak_state.options to tak_sort_options
            set tak_state.rows to tui_rows(tak_state)
            set tak_state.message to "sort: " + tak_state.options.sort_field
        else if tak_command is "r" or tak_command is "refresh" then
            set tak_state to tui_refresh(tak_state)
        else if tak_command is "?" or tak_command is "help" then
            set tak_state.message to "j/k move, enter/space expand, left/right collapse/expand, a all, c collapse, s sort, r rescan, q quit"
        else
            set tak_state.message to "unknown key: " + tak_command
        end
        give back tui_clamp_selection(tak_state)
    end
    to tui_row_line(trl_row, trl_state)
        set trl_connector to ""
        if trl_row.root is no then
            if trl_row.last is yes then
                set trl_connector to "`-- "
            else
                set trl_connector to "|-- "
            end
        end
        set trl_mark to " "
        if trl_row.has_children is yes then
            set trl_mark to "-"
            if trl_row.expanded is no then
                set trl_mark to "+"
            end
        end
        set trl_cursor to "  "
        if trl_row.node.path is record_get(tui_selected_row(trl_state), "path", nothing) then
            set trl_cursor to "> "
        end
        set trl_name to trl_row.node.name
        if trl_row.node.is_dir is yes then
            set trl_name to trl_name + "/"
        end
        set trl_bar to ""
        if trl_state.options.bars is yes then
            set trl_bar to "  " + size_bar(trl_row.node.size, trl_state.tree.size, trl_state.options.bar_width)
        end
        set trl_detail to ""
        if record_get(trl_row.node, "duplicate", no) is yes then
            set trl_detail to trl_detail + "  (hard link, counted once)"
        end
        if record_get(trl_row.node, "sparse", no) is yes then
            set trl_detail to trl_detail + "  (sparse)"
        end
        if record_get(trl_row.node, "mount_boundary", no) is yes then
            set trl_detail to trl_detail + "  (mount boundary)"
        end
        if record_get(trl_row.node, "error_node", no) is yes and length(trl_row.node.errors) > 0 then
            set trl_detail to trl_detail + "  [" + trl_row.node.errors[0].message + "]"
        end
        give back trl_cursor + trl_row.prefix + trl_connector + "[" + trl_mark + "] " + pad_left(format_size(trl_row.node.size), SIZE_WIDTH) + trl_bar + "  " + trl_name + trl_detail
    end
    to tui_render(trd_state)
        set trd_lines to []
        set trd_title to APP_NAME + " " + APP_VERSION + "  total " + format_size(trd_state.tree.size) + "  " + to_text(trd_state.tree.files) + " " + file_word(trd_state.tree.files) + "  [" + trd_state.options.size_mode + "]"
        set trd_lines to push(trd_lines, trd_title)
        for each trd_row in trd_state.rows
            set trd_lines to push(trd_lines, tui_row_line(trd_row, trd_state))
        end
        if trd_state.message is not "" then
            set trd_lines to push(trd_lines, trd_state.message)
        end
        set trd_lines to push(trd_lines, "j/k move  enter expand  left collapse  a/c all  s sort  r rescan  q quit")
        give back text.join(trd_lines, "\n")
    end
    to tui_loop(trl_state)
        set trl_current to trl_state
        while trl_current.running is yes
            say tui_render(trl_current)
            print "> "
            set trl_key to ""
            try
                set trl_key to input()
            catch error of Error trl_problem
                set trl_key to "q"
            end
            set trl_current to tui_apply_key(trl_current, trl_key)
        end
        say "Goodbye."
        give back trl_current
    end
    to tui_run(trun_targets, trun_options)
        give back tui_loop(tui_open(trun_targets, trun_options))
    end
    to help_text(hlt_marker)
        give back APP_NAME + " " + APP_VERSION + " - interactive disk usage tree with depth and size filters\n\nUsage:\n  rb run src/app-dust.rbl [options] [paths]\n  rb run src/app-dust.rbl --tui [paths]\n\nOptions:\n  -d, --depth N        show at most N levels below each root (0 = unlimited)\n  -a, --hidden         include hidden files and directories\n  -e, --exclude LIST   skip comma-separated names or path fragments\n  --dirs-only          show directories only\n  --min-size N         hide entries smaller than N bytes\n  --sort FIELD         sort by size, files, or name\n  --asc, --desc        sort ascending or descending\n  --bar-width N        size bar width in characters (0 hides bars)\n  --no-bars            hide size bars\n  --apparent           report apparent (logical) sizes (default)\n  --allocated          report allocated (on-disk) sizes\n  --size-mode MODE     apparent or allocated\n  --hard-links POLICY  count every path or unique inode/device\n  --one-file-system    do not descend across mount-point boundaries\n  --mount-table FILE   mount table used for --one-file-system\n  -j, --concurrency N  bounded traversal worker count\n  --stream-batch N     partial-result event batch size\n  --stream, --no-stream  enable or disable partial-result events\n  --tui                open the interactive tree browser\n  --json               print the report as JSON\n  -h, --help           show this help\n  -V, --version        show the version\n\nPaths default to the current directory. Apparent sizes are UTF-8 byte counts.\nAllocated sizes and hard-link identity use metadata supplied by an embedder;\nthe standalone CLI documents the Redblue stat/lstat limitation in\ndocs/ledger/app-dust.md.\n\nTUI keys: j/k or down/up move, enter/space or right expand, left collapse,\na expand all, c collapse all, s cycle sort, r rescan, q quit."
    end
    to option_error_records(oer_messages)
        set oer_result to []
        for each oer_message in oer_messages
            set oer_result to push(oer_result, {path: "options", message: oer_message})
        end
        give back oer_result
    end
    to run_command(rc_arguments)
        set rc_options to parse_args(rc_arguments)
        if rc_options.help is yes then
            give back {ok: yes, output: help_text(0), errors: [], total: 0, files: 0, dirs: 0, trees: [], options: rc_options, help: yes, version: no}
        end
        if rc_options.version is yes then
            give back {ok: yes, output: APP_NAME + " " + APP_VERSION, errors: [], total: 0, files: 0, dirs: 0, trees: [], options: rc_options, help: no, version: yes}
        end
        if length(rc_options.errors) > 0 then
            give back {ok: no, output: "", errors: option_error_records(rc_options.errors), total: 0, files: 0, dirs: 0, trees: [], options: rc_options, help: no, version: no}
        end
        set rc_result to analyze(rc_options.targets, rc_options)
        set rc_output to ""
        set rc_tui_state to nothing
        if rc_options.json is yes then
            set rc_output to json.stringify(report_to_json(rc_result, rc_options))
        else if rc_options.tui is yes then
            set rc_tui_state to tui_state_from(rc_options.targets, rc_options, rc_result)
            set rc_output to tui_render(rc_tui_state)
        else
            set rc_output to render_result(rc_result, rc_options)
        end
        set rc_ok to yes
        if length(rc_result.errors) > 0 then
            set rc_ok to no
        end
        give back {ok: rc_ok, output: rc_output, errors: rc_result.errors, total: rc_result.total, apparent_total: rc_result.apparent_total, allocated_total: rc_result.allocated_total, files: rc_result.files, dirs: rc_result.dirs, trees: rc_result.trees, options: rc_options, tui_state: rc_tui_state, help: no, version: no}
    end
    to worker_count(wcn_options)
        set wcn_value to wcn_options.concurrency
        if not is_number(wcn_value) then
            give back 1
        end
        if wcn_value < 1 then
            give back 1
        end
        if wcn_value > MAX_CONCURRENCY then
            give back MAX_CONCURRENCY
        end
        give back math.floor(wcn_value)
    end
    to main(mna_arguments)
        set mna_options to parse_args(mna_arguments)
        if mna_options.tui is yes and mna_options.help is no and mna_options.version is no and length(mna_options.errors) is 0 then
            set mna_state to tui_run(mna_options.targets, mna_options)
            for each mna_error in mna_state.result.errors
                console.error(APP_NAME + ": " + mna_error.path + ": " + mna_error.message)
            end
            give back nothing
        end
        set mna_result to run_command(mna_arguments)
        if mna_result.output is not "" then
            say mna_result.output
        end
        for each mna_error in mna_result.errors
            console.error(APP_NAME + ": " + mna_error.path + ": " + mna_error.message)
        end
        give back nothing
    end
    export all
end
