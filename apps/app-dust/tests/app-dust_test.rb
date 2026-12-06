test "dust: format_size uses binary units"
    import dust_core
    expect dust_core.format_size(0) to be "0 B"
    expect dust_core.format_size(512) to be "512 B"
    expect dust_core.format_size(1023) to be "1023 B"
    expect dust_core.format_size(1024) to be "1 kB"
    expect dust_core.format_size(1536) to be "1.5 kB"
    expect dust_core.format_size(10240) to be "10 kB"
    expect dust_core.format_size(1048576) to be "1 MB"
    expect dust_core.format_size(1572864) to be "1.5 MB"
    expect dust_core.format_size(1073741824) to be "1 GB"
end
test "dust: format_size clamps negative values"
    import dust_core
    expect dust_core.format_size(0 - 10) to be "0 B"
end
test "dust: size_bar fills proportionally"
    import dust_core
    expect dust_core.size_bar(50, 100, 10) to be "[#####     ]"
    expect dust_core.size_bar(100, 100, 10) to be "[##########]"
    expect dust_core.size_bar(0, 100, 10) to be "[          ]"
    expect dust_core.size_bar(0, 0, 10) to be "[          ]"
    expect dust_core.size_bar(10, 0, 10) to be "[          ]"
end
test "dust: size_bar gives tiny entries one cell and clamps overflow"
    import dust_core
    expect dust_core.size_bar(1, 1000, 10) to be "[#         ]"
    expect dust_core.size_bar(1000, 100, 10) to be "[##########]"
    expect dust_core.size_bar(10, 100, 0) to be ""
end
test "dust: parse_nonnegative_int accepts digits only"
    import dust_core
    expect dust_core.parse_nonnegative_int("12") to be 12
    expect dust_core.parse_nonnegative_int(" 7 ") to be 7
    expect dust_core.parse_nonnegative_int("0") to be 0
    expect dust_core.parse_nonnegative_int("-1") to be nothing
    expect dust_core.parse_nonnegative_int("abc") to be nothing
    expect dust_core.parse_nonnegative_int("") to be nothing
end
test "dust: split_list trims and deduplicates"
    import dust_core
    expect dust_core.split_list(" a, b ,,a ") to be ["a", "b"]
    expect dust_core.split_list("skip.tmp, dir1") to be ["skip.tmp", "dir1"]
    expect dust_core.split_list("") to be []
end
test "dust: append_list adds only new values"
    import dust_core
    expect dust_core.append_list(["a"], ["b", "a", "c"]) to be ["a", "b", "c"]
end
test "dust: without_last removes only the final item"
    import dust_core
    expect dust_core.without_last([1, 2, 3]) to be [1, 2]
    expect dust_core.without_last([1]) to be []
    expect dust_core.without_last([]) to be []
end
test "dust: default options are safe"
    import dust_core
    set options to dust_core.default_options()
    expect options.depth to be 3
    expect options.hidden to be no
    expect options.excludes to be []
    expect options.bars to be yes
    expect options.bar_width to be 10
    expect options.sort_field to be "size"
    expect options.sort_desc to be yes
    expect options.dirs_only to be no
    expect options.min_size to be 0
    expect options.json to be no
    expect options.help to be no
    expect options.version to be no
    expect options.targets to be []
    expect options.errors to be []
end
test "dust: parse_args returns current directory by default"
    import dust_core
    set options to dust_core.parse_args([])
    expect options.targets to be ["."]
    expect options.depth to be 3
    expect options.bars to be yes
end
test "dust: parse_args reads output and display flags"
    import dust_core
    set options to dust_core.parse_args(["--depth=2", "--hidden", "--json", "--dirs-only", "--no-bars", "--exclude=skip.tmp", "tests/fixtures/tree"])
    expect options.depth to be 2
    expect options.hidden to be yes
    expect options.json to be yes
    expect options.dirs_only to be yes
    expect options.bars to be no
    expect options.excludes to be ["skip.tmp"]
    expect options.targets to be ["tests/fixtures/tree"]
end
test "dust: parse_args reads separate option values"
    import dust_core
    set options to dust_core.parse_args(["-d", "4", "-e", "a,b", "--bar-width", "12", "--min-size", "5", "--sort", "name", "--desc", "--", "--weird"])
    expect options.depth to be 4
    expect options.excludes to be ["a", "b"]
    expect options.bar_width to be 12
    expect options.min_size to be 5
    expect options.sort_field to be "name"
    expect options.sort_desc to be yes
    expect options.targets to be ["--weird"]
end
test "dust: parse_args resets direction only until the user chooses one"
    import dust_core
    set by_name to dust_core.parse_args(["--sort=name"])
    expect by_name.sort_field to be "name"
    expect by_name.sort_desc to be no
    set by_files to dust_core.parse_args(["--sort=files"])
    expect by_files.sort_field to be "files"
    expect by_files.sort_desc to be yes
    set ascending to dust_core.parse_args(["--asc", "--sort=size"])
    expect ascending.sort_field to be "size"
    expect ascending.sort_desc to be no
    set last_wins to dust_core.parse_args(["--sort=size", "--asc", "--desc"])
    expect last_wins.sort_desc to be yes
end
test "dust: parse_args reports unknown options instead of ignoring them"
    import dust_core
    set options to dust_core.parse_args(["--bogus", "-x", "--other=1"])
    expect length(options.errors) to be 3
    expect text.contains(options.errors[0], "unknown option") to be yes
    expect text.contains(options.errors[0], "--bogus") to be yes
    expect options.targets to be []
end
test "dust: parse_args reports missing option values without consuming flags"
    import dust_core
    set missing_depth to dust_core.parse_args(["-d"])
    expect length(missing_depth.errors) to be 1
    expect text.contains(missing_depth.errors[0], "needs a value") to be yes
    set followed_by_flag to dust_core.parse_args(["--depth", "--json", "tests/fixtures/tree"])
    expect length(followed_by_flag.errors) to be 1
    expect text.contains(followed_by_flag.errors[0], "needs a value") to be yes
    expect followed_by_flag.json to be yes
    expect followed_by_flag.targets to be ["tests/fixtures/tree"]
    set missing_exclude to dust_core.parse_args(["--exclude=", "-e"])
    expect length(missing_exclude.errors) to be 2
    expect text.contains(missing_exclude.errors[0], "needs a value") to be yes
    expect text.contains(missing_exclude.errors[1], "needs a value") to be yes
end
test "dust: parse_args reports invalid option values and keeps defaults"
    import dust_core
    set options to dust_core.parse_args(["--depth=abc", "--depth=-3", "--sort=bogus", "--bar-width=nope", "--min-size=x"])
    expect length(options.errors) to be 5
    expect options.depth to be 3
    expect options.sort_field to be "size"
    expect options.bar_width to be 10
    expect options.min_size to be 0
    set separate to dust_core.parse_args(["--depth", "abc", "--sort", "bogus", "--bar-width", "nope", "--min-size", "x"])
    expect length(separate.errors) to be 4
    expect separate.depth to be 3
    expect separate.sort_field to be "size"
    expect separate.bar_width to be 10
    expect separate.min_size to be 0
end
test "dust: run_command rejects bad options without scanning the current directory"
    import dust_core
    set unknown to dust_core.run_command(["--bogus"])
    expect unknown.ok to be no
    expect unknown.output to be ""
    expect unknown.total to be 0
    expect length(unknown.errors) to be 1
    expect text.contains(unknown.errors[0].message, "unknown option") to be yes
    set consumed_target to dust_core.run_command(["-d", "tests/fixtures/tree"])
    expect consumed_target.ok to be no
    expect consumed_target.output to be ""
    expect consumed_target.total to be 0
    expect length(consumed_target.errors) to be 1
    expect text.contains(consumed_target.errors[0].message, "invalid value") to be yes
    set consumed_flag to dust_core.run_command(["--depth", "--json", "tests/fixtures/tree"])
    expect consumed_flag.ok to be no
    expect consumed_flag.output to be ""
    expect length(consumed_flag.errors) to be 1
    expect text.contains(consumed_flag.errors[0].message, "needs a value") to be yes
end
test "dust: hidden detection ignores dot and dot-dot"
    import dust_core
    expect dust_core.is_hidden_name(".git") to be yes
    expect dust_core.is_hidden_name("git") to be no
    expect dust_core.is_hidden_name(".") to be no
    expect dust_core.is_hidden_name("..") to be no
end
test "dust: keep_name honours hidden and exclude rules"
    import dust_core
    set options to dust_core.default_options()
    expect dust_core.keep_name(".hidden", "x/.hidden", options) to be no
    set options.hidden to yes
    expect dust_core.keep_name(".hidden", "x/.hidden", options) to be yes
    set options.excludes to ["skip.tmp"]
    expect dust_core.keep_name("skip.tmp", "x/skip.tmp", options) to be no
    expect dust_core.keep_name("keep.txt", "x/keep.txt", options) to be yes
end
test "dust: read_file_size counts UTF-8 bytes"
    import dust_core
    set result to dust_core.read_file_size("tests/fixtures/tree/a.txt")
    expect result.ok to be yes
    expect result.size to be 6
    expect result.message to be ""
    set empty to dust_core.read_file_size("tests/fixtures/tree/dir2/e.txt")
    expect empty.ok to be yes
    expect empty.size to be 0
end
test "dust: read_file_size reports missing files"
    import dust_core
    set result to dust_core.read_file_size("tests/fixtures/tree/not-here.txt")
    expect result.ok to be no
    expect result.size to be 0
    expect text.contains(result.message, "not-here.txt") to be yes
end
test "dust: read_file_size reports invalid UTF-8 files as zero bytes"
    import dust_core
    set result to dust_core.read_file_size("tests/fixtures/invalid/bad.bin")
    expect result.ok to be no
    expect result.size to be 0
    expect text.contains(result.message, "UTF-8") to be yes
end
test "dust: build_tree totals the visible fixture tree"
    import dust_core
    set tree to dust_core.build_tree("tests/fixtures/tree", dust_core.default_options())
    expect tree.name to be "tree"
    expect tree.is_dir to be yes
    expect tree.size to be 31
    expect tree.files to be 6
    expect tree.dirs to be 4
    expect length(tree.children) to be 4
    expect tree.errors to be []
end
test "dust: build_tree includes hidden entries on request"
    import dust_core
    set options to dust_core.default_options()
    set options.hidden to yes
    set tree to dust_core.build_tree("tests/fixtures/tree", options)
    expect tree.size to be 38
    expect tree.files to be 7
    expect tree.dirs to be 5
    expect length(tree.children) to be 5
    set names to []
    for each child in tree.children
        set names to push(names, child.name)
    end
    expect contains(names, ".hidden") to be yes
end
test "dust: build_tree excludes a matching file"
    import dust_core
    set options to dust_core.default_options()
    set options.excludes to ["skip.tmp"]
    set tree to dust_core.build_tree("tests/fixtures/tree", options)
    expect tree.size to be 23
    expect tree.files to be 5
    set dir1 to nothing
    for each child in tree.children
        if child.name is "dir1" then
            set dir1 to child
        end
    end
    expect dir1 is not nothing to be yes
    expect dir1.size to be 14
    expect dir1.files to be 2
end
test "dust: build_tree excludes a whole directory"
    import dust_core
    set options to dust_core.default_options()
    set options.excludes to ["dir1"]
    set tree to dust_core.build_tree("tests/fixtures/tree", options)
    expect tree.size to be 9
    expect tree.files to be 3
    expect tree.dirs to be 2
    expect length(tree.children) to be 3
end
test "dust: build_tree handles a file target"
    import dust_core
    set tree to dust_core.build_tree("tests/fixtures/tree/a.txt", dust_core.default_options())
    expect tree.name to be "a.txt"
    expect tree.is_dir to be no
    expect tree.size to be 6
    expect tree.files to be 1
    expect tree.dirs to be 0
    expect tree.children to be []
end
test "dust: build_tree handles an empty file"
    import dust_core
    set tree to dust_core.build_tree("tests/fixtures/tree/dir2/e.txt", dust_core.default_options())
    expect tree.is_dir to be no
    expect tree.size to be 0
    expect tree.files to be 1
end
test "dust: build_tree keeps totals for a child that repeats its parent's names"
    import dust_core
    set tree to dust_core.build_tree("tests/fixtures/repeat/root", dust_core.default_options())
    expect tree.size to be 9
    expect tree.files to be 3
    expect tree.dirs to be 2
    expect tree.errors to be []
    expect tree.truncated to be no
end
test "dust: build_tree records invalid UTF-8 errors"
    import dust_core
    set tree to dust_core.build_tree("tests/fixtures/invalid/bad.bin", dust_core.default_options())
    expect tree.is_dir to be no
    expect tree.size to be 0
    expect tree.files to be 1
    expect length(tree.errors) to be 1
    expect text.contains(tree.errors[0].message, "UTF-8") to be yes
end
test "dust: build_tree truncates a symlink loop and propagates the error"
    import dust_core
    set tree to dust_core.build_tree("tests/fixtures/loop", dust_core.default_options())
    expect tree.size to be 6
    expect tree.files to be 2
    expect tree.dirs to be 3
    expect length(tree.errors) to be 1
    expect text.contains(tree.errors[0].message, "cycle") to be yes
    set self_node to nothing
    for each child in tree.children
        if child.name is "self" then
            set self_node to child
        end
    end
    expect self_node is not nothing to be yes
    expect length(self_node.errors) to be 1
    set inner_loop to nothing
    for each child in self_node.children
        if child.name is "self" then
            set inner_loop to child
        end
    end
    expect inner_loop is not nothing to be yes
    expect inner_loop.truncated to be yes
    expect length(inner_loop.errors) to be 1
end
test "dust: build_tree stops at the maximum walk depth"
    import dust_core
    set tree to dust_core.build_tree("fixtures-deep", dust_core.default_options())
    expect tree.size to be 0
    expect tree.files to be 0
    expect tree.dirs to be 65
    expect length(tree.errors) to be 1
    expect text.contains(tree.errors[0].message, "maximum walk depth") to be yes
end
test "dust: sort_nodes orders by size descending and breaks ties by name"
    import dust_core
    set tree to dust_core.build_tree("tests/fixtures/tree", dust_core.default_options())
    set ordered to dust_core.sort_nodes(tree.children, dust_core.default_options())
    expect ordered[0].name to be "dir1"
    expect ordered[1].name to be "a.txt"
    expect ordered[2].name to be "b.txt"
    expect ordered[3].name to be "dir2"
    set options to dust_core.default_options()
    set options.sort_desc to no
    set ascending to dust_core.sort_nodes(tree.children, options)
    expect ascending[0].name to be "dir2"
    expect ascending[3].name to be "dir1"
end
test "dust: sort_nodes orders by name in both directions"
    import dust_core
    set tree to dust_core.build_tree("tests/fixtures/tree", dust_core.default_options())
    set options to dust_core.default_options()
    set options.sort_field to "name"
    set options.sort_desc to no
    set ascending to dust_core.sort_nodes(tree.children, options)
    expect ascending[0].name to be "a.txt"
    expect ascending[1].name to be "b.txt"
    expect ascending[2].name to be "dir1"
    expect ascending[3].name to be "dir2"
    set options.sort_desc to yes
    set descending to dust_core.sort_nodes(tree.children, options)
    expect descending[0].name to be "dir2"
    expect descending[3].name to be "a.txt"
end
test "dust: sort_nodes orders by file count"
    import dust_core
    set tree to dust_core.build_tree("tests/fixtures/tree", dust_core.default_options())
    set options to dust_core.default_options()
    set options.sort_field to "files"
    set options.sort_desc to yes
    set ordered to dust_core.sort_nodes(tree.children, options)
    expect ordered[0].name to be "dir1"
end
test "dust: visible_children applies minimum size and dirs-only"
    import dust_core
    set tree to dust_core.build_tree("tests/fixtures/tree", dust_core.default_options())
    set options to dust_core.default_options()
    set options.min_size to 4
    set visible to dust_core.visible_children(tree, options)
    set names to []
    for each child in visible
        set names to push(names, child.name)
    end
    expect contains(names, "dir1") to be yes
    expect contains(names, "a.txt") to be yes
    expect contains(names, "b.txt") to be no
    expect contains(names, "dir2") to be no
    set options.min_size to 0
    set options.dirs_only to yes
    set dirs to dust_core.visible_children(tree, options)
    set dir_names to []
    for each child in dirs
        set dir_names to push(dir_names, child.name)
    end
    expect dir_names to be ["dir1", "dir2"]
end
test "dust: render_tree draws connectors, sizes and bars"
    import dust_core
    set tree to dust_core.build_tree("tests/fixtures/tree", dust_core.default_options())
    set screen to dust_core.render_tree(tree, dust_core.default_options())
    expect text.contains(screen, "tree/") to be yes
    expect text.contains(screen, "dir1/") to be yes
    expect text.contains(screen, "c.txt") to be yes
    expect text.contains(screen, "d.txt") to be yes
    expect text.contains(screen, "31 B") to be yes
    expect text.contains(screen, "|-- ") to be yes
    expect text.contains(screen, "`-- ") to be yes
    expect text.contains(screen, "[##########]") to be yes
end
test "dust: render_tree respects depth limits without changing totals"
    import dust_core
    set tree to dust_core.build_tree("tests/fixtures/tree", dust_core.default_options())
    set options to dust_core.default_options()
    set options.depth to 1
    set shallow to dust_core.render_tree(tree, options)
    expect text.contains(shallow, "dir1/") to be yes
    expect text.contains(shallow, "c.txt") to be no
    expect text.contains(shallow, "d.txt") to be no
    set options.depth to 2
    set middle to dust_core.render_tree(tree, options)
    expect text.contains(middle, "c.txt") to be yes
    expect text.contains(middle, "d.txt") to be no
    set options.depth to 0
    set full to dust_core.render_tree(tree, options)
    expect text.contains(full, "d.txt") to be yes
end
test "dust: render_tree can hide bars and files"
    import dust_core
    set tree to dust_core.build_tree("tests/fixtures/tree", dust_core.default_options())
    set options to dust_core.default_options()
    set options.bars to no
    set plain to dust_core.render_tree(tree, options)
    expect text.contains(plain, "[") to be no
    expect text.contains(plain, "a.txt") to be yes
    set options.bars to yes
    set options.dirs_only to yes
    set dirs to dust_core.render_tree(tree, options)
    expect text.contains(dirs, "a.txt") to be no
    expect text.contains(dirs, "dir1/") to be yes
end
test "dust: render_result adds an overall summary"
    import dust_core
    set result to dust_core.analyze(["tests/fixtures/tree"], dust_core.default_options())
    set screen to dust_core.render_result(result, dust_core.default_options())
    expect text.contains(screen, "Total: 31 B") to be yes
    expect text.contains(screen, "6 files") to be yes
    expect text.contains(screen, "4 directories") to be yes
end
test "dust: report_to_json serialises totals and children"
    import dust_core
    set result to dust_core.analyze(["tests/fixtures/tree"], dust_core.default_options())
    set parsed to json.parse(json.stringify(dust_core.report_to_json(result, dust_core.default_options())))
    expect parsed.total to be 31
    expect parsed.files to be 6
    expect parsed.dirs to be 4
    expect length(parsed.targets) to be 1
    expect parsed.targets[0].name to be "tree"
    expect parsed.targets[0].human_size to be "31 B"
    expect length(parsed.targets[0].children) to be 4
    expect parsed.targets[0].children[0].name to be "dir1"
    expect parsed.targets[0].children[0].human_size to be "22 B"
    expect parsed.errors to be []
end
test "dust: report_to_json marks depth-truncated nodes"
    import dust_core
    set options to dust_core.default_options()
    set options.depth to 1
    set result to dust_core.analyze(["tests/fixtures/tree"], options)
    set parsed to json.parse(json.stringify(dust_core.report_to_json(result, options)))
    expect length(parsed.targets[0].children) to be 4
    expect parsed.targets[0].children[0].name to be "dir1"
    expect parsed.targets[0].children[0].children to be []
    expect parsed.targets[0].children[0].truncated to be yes
end
test "dust: analyze combines targets and reports missing paths"
    import dust_core
    set result to dust_core.analyze(["tests/fixtures/tree", "tests/fixtures/tree/a.txt", "tests/fixtures/nope"], dust_core.default_options())
    expect length(result.trees) to be 2
    expect result.total to be 37
    expect result.files to be 7
    expect result.dirs to be 4
    expect length(result.errors) to be 1
    expect result.errors[0].path to be "tests/fixtures/nope"
    expect text.contains(result.errors[0].message, "no such file") to be yes
end
test "dust: run_command prints help and version"
    import dust_core
    set help to dust_core.run_command(["--help"])
    expect help.ok to be yes
    expect text.contains(help.output, "app-dust") to be yes
    expect text.contains(help.output, "--depth") to be yes
    expect text.contains(help.output, "--bar-width") to be yes
    expect text.contains(help.output, "--json") to be yes
    set version to dust_core.run_command(["--version"])
    expect version.ok to be yes
    expect version.output to be "app-dust 0.1.0"
end
test "dust: run_command renders a depth-limited tree"
    import dust_core
    set result to dust_core.run_command(["--depth=1", "tests/fixtures/tree"])
    expect result.ok to be yes
    expect text.contains(result.output, "tree/") to be yes
    expect text.contains(result.output, "dir1/") to be yes
    expect text.contains(result.output, "c.txt") to be no
    expect text.contains(result.output, "31 B") to be yes
end
test "dust: run_command emits JSON"
    import dust_core
    set result to dust_core.run_command(["--json", "--depth=1", "tests/fixtures/tree"])
    expect result.ok to be yes
    set parsed to json.parse(result.output)
    expect parsed.total to be 31
    expect length(parsed.targets) to be 1
    expect parsed.targets[0].children[0].name to be "dir1"
    expect parsed.targets[0].children[0].truncated to be yes
end
test "dust: run_command reports missing targets with ok no"
    import dust_core
    set result to dust_core.run_command(["tests/fixtures/nope"])
    expect result.ok to be no
    expect result.output to be ""
    expect length(result.errors) to be 1
    expect result.errors[0].path to be "tests/fixtures/nope"
    expect text.contains(result.errors[0].message, "no such file") to be yes
end
test "dust: run_command renders invalid UTF-8 errors and marks the result failed"
    import dust_core
    set result to dust_core.run_command(["--depth=0", "tests/fixtures/invalid/bad.bin"])
    expect result.ok to be no
    expect text.contains(result.output, "bad.bin") to be yes
    expect length(result.errors) to be 1
    expect text.contains(result.errors[0].message, "UTF-8") to be yes
    set json_result to dust_core.run_command(["--json", "tests/fixtures/invalid/bad.bin"])
    expect json_result.ok to be no
    set parsed to json.parse(json_result.output)
    expect parsed.total to be 0
    expect length(parsed.errors) to be 1
    expect text.contains(parsed.errors[0].message, "UTF-8") to be yes
end
test "dust: run_command reports symlink cycle truncation"
    import dust_core
    set result to dust_core.run_command(["--depth=0", "tests/fixtures/loop"])
    expect result.ok to be no
    expect text.contains(result.output, "self/") to be yes
    expect text.contains(result.output, "...") to be yes
    expect length(result.errors) to be 1
    expect text.contains(result.errors[0].message, "cycle") to be yes
end
test "dust: run_command applies hidden, exclude and minimum size options"
    import dust_core
    set hidden to dust_core.run_command(["--hidden", "--depth=1", "tests/fixtures/tree"])
    expect text.contains(hidden.output, ".hidden/") to be yes
    expect text.contains(hidden.output, "38 B") to be yes
    set excluded to dust_core.run_command(["--exclude=skip.tmp", "--depth=2", "tests/fixtures/tree"])
    expect text.contains(excluded.output, "skip.tmp") to be no
    expect text.contains(excluded.output, "23 B") to be yes
    set filtered to dust_core.run_command(["--min-size=4", "--depth=1", "tests/fixtures/tree"])
    expect text.contains(filtered.output, "a.txt") to be yes
    expect text.contains(filtered.output, "b.txt") to be no
    expect text.contains(filtered.output, "dir2/") to be no
end
test "dust: summary labels singular files and empty directories"
    import dust_core
    set result to dust_core.analyze(["tests/fixtures/tree/a.txt"], dust_core.default_options())
    set screen to dust_core.render_result(result, dust_core.default_options())
    expect text.contains(screen, "1 file") to be yes
    expect text.contains(screen, "0 directories") to be yes
    expect text.contains(screen, "1 files") to be no
end
