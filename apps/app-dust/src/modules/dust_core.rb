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
        give back {depth: DEFAULT_DEPTH, hidden: no, excludes: [], bars: yes, bar_width: DEFAULT_BAR_WIDTH, sort_field: "size", sort_desc: yes, dirs_only: no, min_size: 0, json: no, help: no, version: no, targets: [], errors: []}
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
    to build_tree(bt_target, bt_options)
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
        if rln_node.truncated is yes then
            set rln_detail to rln_detail + "  ..."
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
            set ple_result to push(ple_result, {path: ple_error.path, message: ple_error.message})
        end
        give back ple_result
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
                set jt_record to {name: jt_node.name, path: jt_node.path, is_dir: jt_node.is_dir, size: jt_node.size, human_size: format_size(jt_node.size), files: jt_node.files, dirs: jt_node.dirs, children: jt_frame.children_json, errors: plain_errors(jt_node.errors), truncated: jt_frame.truncated}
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
            set jt_result to {name: jt_tree.name, path: jt_tree.path, is_dir: jt_tree.is_dir, size: jt_tree.size, human_size: format_size(jt_tree.size), files: jt_tree.files, dirs: jt_tree.dirs, children: [], errors: plain_errors(jt_tree.errors), truncated: jt_tree.truncated}
        end
        give back jt_result
    end
    to report_to_json(rj_result, rj_options)
        set rj_targets to []
        for each rj_tree in rj_result.trees
            set rj_targets to push(rj_targets, json_tree(rj_tree, rj_options))
        end
        give back {total: rj_result.total, files: rj_result.files, dirs: rj_result.dirs, targets: rj_targets, errors: plain_errors(rj_result.errors)}
    end
    to analyze(an_targets, an_options)
        set an_trees to []
        set an_errors to []
        set an_total to 0
        set an_files to 0
        set an_dirs to 0
        for each an_target in an_targets
            if files.exists(an_target) is no then
                set an_errors to push(an_errors, {path: an_target, message: "no such file or directory"})
            else
                set an_tree to build_tree(an_target, an_options)
                set an_trees to push(an_trees, an_tree)
                set an_total to an_total + an_tree.size
                set an_files to an_files + an_tree.files
                set an_dirs to an_dirs + an_tree.dirs
                for each an_tree_error in an_tree.errors
                    set an_errors to push(an_errors, an_tree_error)
                end
            end
        end
        give back {trees: an_trees, errors: an_errors, total: an_total, files: an_files, dirs: an_dirs}
    end
    to help_text(hlt_marker)
        give back APP_NAME + " " + APP_VERSION + " - disk usage analyzer with a tree view, depth limits and size bars\n\nUsage:\n  rb run src/app-dust.rb [options] [paths]\n\nOptions:\n  -d, --depth N        show at most N levels below each root (0 = unlimited)\n  -a, --hidden         include hidden files and directories\n  -e, --exclude LIST   skip comma-separated names or path fragments\n  --dirs-only          show directories only\n  --min-size N         hide entries smaller than N bytes\n  --sort FIELD         sort by size, files, or name\n  --asc, --desc        sort ascending or descending\n  --bar-width N        size bar width in characters (0 hides bars)\n  --no-bars            hide size bars\n  --json               print the report as JSON\n  -h, --help           show this help\n  -V, --version        show the version\n\nPaths default to the current directory. Sizes are apparent byte sizes read from file contents."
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
        if rc_options.json is yes then
            set rc_output to json.stringify(report_to_json(rc_result, rc_options))
        else
            set rc_output to render_result(rc_result, rc_options)
        end
        set rc_ok to yes
        if length(rc_result.errors) > 0 then
            set rc_ok to no
        end
        give back {ok: rc_ok, output: rc_output, errors: rc_result.errors, total: rc_result.total, files: rc_result.files, dirs: rc_result.dirs, trees: rc_result.trees, options: rc_options, help: no, version: no}
    end
    to main(mna_arguments)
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
