test "fd: default options are deterministic and empty"
    import fd_core
    set options to fd_core.fd_default_options()
    expect options.pattern to be ""
    expect options.paths to be []
    expect options.glob to be no
    expect options.fixed to be no
    expect options.case_mode to be "smart"
    expect options.hidden to be no
    expect options.no_ignore to be no
    expect options.types to be []
    expect options.extensions to be []
    expect options.sizes to be []
    expect options.excludes to be []
    expect options.min_depth to be 0
    expect options.max_depth to be nothing
    expect options.threads to be 1
    expect options.sort to be "none"
    expect options.errors to be []
end
test "fd: parse_args reads matching and traversal flags"
    import fd_core
    set options to fd_core.fd_parse_args(["--glob", "*.rb", "--hidden", "--no-ignore", "--sort", "path", "-e", "txt", "-t", "f", "-d", "2", "--exclude", "build", "path1", "path2"])
    expect options.glob to be yes
    expect options.hidden to be yes
    expect options.no_ignore to be yes
    expect options.sort to be "path"
    expect options.extensions to be ["txt"]
    expect options.types to be ["file"]
    expect options.max_depth to be 2
    expect options.excludes to be ["build"]
    expect options.pattern to be "*.rb"
    expect options.paths to be ["path1", "path2"]
end
test "fd: parse_args defaults the pattern and path"
    import fd_core
    set options to fd_core.fd_parse_args([])
    expect options.pattern to be ""
    expect options.paths to be ["."]
    set path_only to fd_core.fd_parse_args(["--glob", "*.txt", "tests/fixtures/tree"])
    expect path_only.pattern to be "*.txt"
    expect path_only.paths to be ["tests/fixtures/tree"]
end
test "fd: parse_args supports equals forms and the option terminator"
    import fd_core
    set options to fd_core.fd_parse_args(["--max-depth=3", "--min-depth=1", "--exact-depth=2", "--sort=size", "--type=file,empty", "--extension=txt,rb", "--exclude=*.log,dist", "--max-results=5", "--threads=4", "--", "--weird", "path"])
    expect options.max_depth to be 3
    expect options.min_depth to be 1
    expect options.exact_depth to be 2
    expect options.sort to be "size"
    expect options.types to be ["file", "empty"]
    expect options.extensions to be ["txt", "rb"]
    expect options.excludes to be ["*.log", "dist"]
    expect options.max_results to be 5
    expect options.threads to be 4
    expect options.pattern to be "--weird"
    expect options.paths to be ["path"]
end
test "fd: parse_args reads signed size filters"
    import fd_core
    set options to fd_core.fd_parse_args(["--size", "+1k", "-S", "-10M", "--min-size", "2", "--max-size=1G", "--glob", "*.txt", "tree"])
    expect length(options.sizes) to be 2
    expect options.sizes[0].op to be "ge"
    expect options.sizes[0].value to be 1024
    expect options.sizes[1].op to be "le"
    expect options.sizes[1].value to be 10485760
    expect options.min_size to be 2
    expect options.max_size to be 1073741824
    expect options.pattern to be "*.txt"
    expect options.paths to be ["tree"]
end
test "fd: parse_args reads time filters and an injected clock"
    import fd_core
    set options to fd_core.fd_parse_args(["--changed-within", "7d", "--changed-before", "2020-01-02", "--now", "1000", "", "tree"])
    expect options.changed_within.relative to be yes
    expect options.changed_within.seconds to be 604800
    expect options.changed_before.relative to be no
    expect options.changed_before.seconds to be 1577923200
    expect options.now to be 1000
end
test "fd: parse_args reads exec forms and stops at a semicolon"
    import fd_core
    set single to fd_core.fd_parse_args(["-x", "echo", "{}", ";", "--glob", "*.txt", "tree"])
    expect single.exec_mode to be "exec"
    expect single.exec_command to be ["echo", "{}"]
    expect single.glob to be yes
    expect single.pattern to be "*.txt"
    expect single.paths to be ["tree"]
    set batch to fd_core.fd_parse_args(["-X", "wc", "-l"])
    expect batch.exec_mode to be "batch"
    expect batch.exec_command to be ["wc", "-l"]
end
test "fd: parse_args reports unknown options and invalid values"
    import fd_core
    set unknown to fd_core.fd_parse_args(["--bogus", "-Q"])
    expect length(unknown.errors) to be 2
    expect text.contains(unknown.errors[0], "unknown option") to be yes
    set invalid to fd_core.fd_parse_args(["--sort=nope", "--max-depth=abc", "--threads=0", "--size=bad", "--changed-within=nope", "--type=bogus"])
    expect length(invalid.errors) to be 6
    set missing to fd_core.fd_parse_args(["--sort", "--glob", "*.txt", "tree"])
    expect length(missing.errors) to be 1
    expect text.contains(missing.errors[0], "needs a value") to be yes
    expect missing.glob to be yes
    expect missing.pattern to be "*.txt"
end
test "fd: glob translation supports stars questions classes and braces"
    import fd_core
    expect fd_core.fd_glob_regex("*.txt") to be "^[^/]*\\.txt$"
    expect fd_core.fd_glob_match("*.txt", "a.txt", yes) to be yes
    expect fd_core.fd_glob_match("*.txt", "a.rb", yes) to be no
    expect fd_core.fd_glob_match("?.txt", "a.txt", yes) to be yes
    expect fd_core.fd_glob_match("?.txt", "ab.txt", yes) to be no
    expect fd_core.fd_glob_match("[ab].*", "b.rb", yes) to be yes
    expect fd_core.fd_glob_match("[!ab].*", "b.rb", yes) to be no
    expect fd_core.fd_glob_match("*.{rb,txt}", "x.txt", yes) to be yes
    expect fd_core.fd_glob_match("*.{rb,txt}", "x.log", yes) to be no
    expect fd_core.fd_glob_match("**/*.txt", "tests/fixtures/tree/dir1/c.txt", yes) to be yes
    expect fd_core.fd_glob_match("**/*.txt", "a.txt", yes) to be yes
end
test "fd: matchers use smart case ignore case and fixed strings"
    import fd_core
    set options to fd_core.fd_default_options()
    set smart to fd_core.fd_compile_matcher("b\\.rb", options)
    expect smart.ok to be yes
    expect smart.sensitive to be no
    expect fd_core.fd_matcher_matches(smart, "b.rb") to be yes
    expect fd_core.fd_matcher_matches(smart, "B.RB") to be yes
    set sensitive to fd_core.fd_compile_matcher("B\\.RB", options)
    expect sensitive.sensitive to be yes
    expect fd_core.fd_matcher_matches(sensitive, "B.RB") to be yes
    expect fd_core.fd_matcher_matches(sensitive, "b.rb") to be no
    set options.ignore to yes
    set options.case_mode to "ignore"
    set insensitive to fd_core.fd_compile_matcher("B\\.RB", options)
    expect fd_core.fd_matcher_matches(insensitive, "b.rb") to be yes
    set options.glob to yes
    set glob_upper to fd_core.fd_compile_matcher("*.RB", options)
    expect glob_upper.ok to be yes
    expect fd_core.fd_matcher_matches(glob_upper, "b.rb") to be yes
    set options.glob to no
    set options.fixed to yes
    set fixed to fd_core.fd_compile_matcher("a.b", options)
    expect fixed.kind to be "fixed"
    expect fd_core.fd_matcher_matches(fixed, "xa.by") to be yes
    expect fd_core.fd_matcher_matches(fixed, "axby") to be no
end
test "fd: invalid regular expressions are reported"
    import fd_core
    set options to fd_core.fd_default_options()
    set matcher to fd_core.fd_compile_matcher("[", options)
    expect matcher.ok to be no
    expect text.contains(matcher.error, "error") to be yes
end
test "fd: parse_size understands units and comparators"
    import fd_core
    set exact to fd_core.fd_parse_size("0")
    expect exact.op to be "eq"
    expect exact.value to be 0
    set at_least to fd_core.fd_parse_size("+2k")
    expect at_least.op to be "ge"
    expect at_least.value to be 2048
    set at_most to fd_core.fd_parse_size("-1M")
    expect at_most.op to be "le"
    expect at_most.value to be 1048576
    expect fd_core.fd_parse_size("1G").value to be 1073741824
    expect fd_core.fd_parse_size("2tb").value to be 2199023255552
    expect fd_core.fd_parse_size("") to be nothing
    expect fd_core.fd_parse_size("nope") to be nothing
    expect fd_core.fd_parse_size("12X") to be nothing
end
test "fd: size filters compose and understand zero-byte files"
    import fd_core
    expect fd_core.fd_size_matches(0, []) to be yes
    expect fd_core.fd_size_matches(0, [{op: "eq", value: 0}]) to be yes
    expect fd_core.fd_size_matches(nothing, [{op: "eq", value: 0}]) to be no
    expect fd_core.fd_size_matches(5, [{op: "ge", value: 4}, {op: "le", value: 6}]) to be yes
    expect fd_core.fd_size_matches(7, [{op: "ge", value: 4}, {op: "le", value: 6}]) to be no
end
test "fd: type filters handle files directories empty entries and links"
    import fd_core
    set file_meta to {is_file: yes, is_dir: no, is_symlink: no, is_dangling: no, is_executable: no, size: 0, entry_count: nothing}
    set dir_meta to {is_file: no, is_dir: yes, is_symlink: no, is_dangling: no, is_executable: no, size: nothing, entry_count: 0}
    set link_meta to {is_file: no, is_dir: no, is_symlink: no, is_dangling: yes, is_executable: no, size: nothing, entry_count: nothing}
    expect fd_core.fd_type_matches(file_meta, []) to be yes
    expect fd_core.fd_type_matches(file_meta, ["file"]) to be yes
    expect fd_core.fd_type_matches(file_meta, ["directory"]) to be no
    expect fd_core.fd_type_matches(file_meta, ["empty"]) to be yes
    expect fd_core.fd_type_matches(dir_meta, ["empty"]) to be yes
    expect fd_core.fd_type_matches(link_meta, ["symlink"]) to be yes
    expect fd_core.fd_type_matches(link_meta, ["file", "directory"]) to be no
    expect fd_core.fd_type_matches(file_meta, ["executable"]) to be no
end
test "fd: time values parse relative durations and absolute dates"
    import fd_core
    set week to fd_core.fd_parse_time_value("7d", 0)
    expect week.relative to be yes
    expect week.seconds to be 604800
    set hour to fd_core.fd_parse_time_value("1h", 0)
    expect hour.seconds to be 3600
    set minute to fd_core.fd_parse_time_value("30m", 0)
    expect minute.seconds to be 1800
    set absolute to fd_core.fd_parse_time_value("2020-01-02", 0)
    expect absolute.relative to be no
    expect absolute.seconds to be 1577923200
    expect fd_core.fd_parse_time_value("soon", 0) to be nothing
end
test "fd: time filters compare relative and absolute bounds"
    import fd_core
    set options to fd_core.fd_default_options()
    expect fd_core.fd_time_matches(1000, options) to be yes
    set options.changed_within to {relative: yes, seconds: 500}
    set options.now to 2000
    expect fd_core.fd_time_matches(1600, options) to be yes
    expect fd_core.fd_time_matches(1400, options) to be no
    expect fd_core.fd_time_matches(nothing, options) to be no
    set options.changed_within to {relative: no, seconds: 1500}
    expect fd_core.fd_time_matches(1600, options) to be yes
    expect fd_core.fd_time_matches(1400, options) to be no
    set options.changed_within to nothing
    set options.changed_before to {relative: yes, seconds: 500}
    expect fd_core.fd_time_matches(1400, options) to be yes
    expect fd_core.fd_time_matches(1600, options) to be no
end
test "fd: result filters compose pattern type extension size and time"
    import fd_core
    set options to fd_core.fd_default_options()
    set options.pattern to "zero.*"
    set options.glob to yes
    set options.types to ["file"]
    set options.extensions to ["txt"]
    set options.sizes to [{op: "eq", value: 0}]
    set options.changed_within to {relative: yes, seconds: 1000}
    set options.now to 2000
    set matcher to fd_core.fd_compile_matcher(options.pattern, options)
    set meta to {is_file: yes, is_dir: no, is_symlink: no, is_dangling: no, is_executable: no, size: 0, entry_count: nothing, mtime: 1800, path: "zero.txt"}
    expect fd_core.fd_result_passes(meta, "zero.txt", matcher, options) to be yes
    expect fd_core.fd_result_passes(meta, "other.txt", matcher, options) to be no
    set meta.size to 5
    expect fd_core.fd_result_passes(meta, "zero.txt", matcher, options) to be no
    set meta.size to 0
    set meta.mtime to 100
    expect fd_core.fd_result_passes(meta, "zero.txt", matcher, options) to be no
    set meta.mtime to 1800
    set options.extensions to ["rb"]
    expect fd_core.fd_result_passes(meta, "zero.txt", matcher, options) to be no
end
test "fd: gitignore rules parse comments negation and directory patterns"
    import fd_core
    set rules to fd_core.fd_parse_ignore("# comment\n\nbuild/\n*.tmp\n!important.tmp\n/anchored.txt\nsub/file.txt\n", "base")
    expect length(rules) to be 5
    expect rules[0].pattern to be "build"
    expect rules[0].dir_only to be yes
    expect rules[1].pattern to be "*.tmp"
    expect rules[2].negate to be yes
    expect rules[3].anchored to be yes
    expect fd_core.fd_is_ignored("base/drop.tmp", no, rules) to be yes
    expect fd_core.fd_is_ignored("base/important.tmp", no, rules) to be no
    expect fd_core.fd_is_ignored("base/build", yes, rules) to be yes
    expect fd_core.fd_is_ignored("base/build/out.txt", no, rules) to be yes
    expect fd_core.fd_is_ignored("base/sub/drop.tmp", no, rules) to be yes
    expect fd_core.fd_is_ignored("base/anchored.txt", no, rules) to be yes
    expect fd_core.fd_is_ignored("base/sub/anchored.txt", no, rules) to be no
    expect fd_core.fd_is_ignored("base/sub/file.txt", no, rules) to be yes
    expect fd_core.fd_is_ignored("base/sub/other.txt", no, rules) to be no
end
test "fd: glob search finds nested matches but skips hidden entries"
    import fd_core
    set result to fd_core.fd_run_command(["--glob", "*.txt", "tests/fixtures/tree"])
    expect result.ok to be yes
    expect length(result.results) to be 3
    set paths to []
    for each entry in result.results
        set paths to push(paths, entry.path)
    end
    expect contains(paths, "tests/fixtures/tree/a.txt") to be yes
    expect contains(paths, "tests/fixtures/tree/dir1/c.txt") to be yes
    expect contains(paths, "tests/fixtures/tree/dir2/zero.txt") to be yes
    expect contains(paths, "tests/fixtures/tree/.hidden/h.txt") to be no
    set hidden to fd_core.fd_run_command(["--hidden", "--glob", "*.txt", "tests/fixtures/tree"])
    expect length(hidden.results) to be 4
end
test "fd: full-path glob search reaches deep directories"
    import fd_core
    set result to fd_core.fd_run_command(["--full-path", "--glob", "**/*.rb", "tests/fixtures/tree"])
    expect result.ok to be yes
    set paths to []
    for each entry in result.results
        set paths to push(paths, entry.path)
    end
    expect contains(paths, "tests/fixtures/tree/b.rb") to be yes
    expect contains(paths, "tests/fixtures/tree/dir1/deep/d.rb") to be yes
end
test "fd: regex search supports smart case"
    import fd_core
    set lower to fd_core.fd_run_command(["b\\.rb$", "tests/fixtures/tree"])
    expect length(lower.results) to be 1
    expect lower.results[0].path to be "tests/fixtures/tree/b.rb"
    set upper to fd_core.fd_run_command(["B\\.RB$", "tests/fixtures/tree"])
    expect length(upper.results) to be 0
    set insensitive to fd_core.fd_run_command(["--ignore-case", "B\\.RB$", "tests/fixtures/tree"])
    expect length(insensitive.results) to be 1
end
test "fd: gitignore files are honoured unless disabled"
    import fd_core
    set ignored to fd_core.fd_run_command(["", "tests/fixtures/ignored"])
    set paths to []
    for each entry in ignored.results
        set paths to push(paths, entry.path)
    end
    expect contains(paths, "tests/fixtures/ignored/build") to be no
    expect contains(paths, "tests/fixtures/ignored/build/out.txt") to be no
    expect contains(paths, "tests/fixtures/ignored/drop.tmp") to be no
    expect contains(paths, "tests/fixtures/ignored/important.tmp") to be yes
    expect contains(paths, "tests/fixtures/ignored/keep/nested.md") to be no
    expect contains(paths, "tests/fixtures/ignored/keep/in.txt") to be yes
    set included to fd_core.fd_run_command(["--no-ignore", "", "tests/fixtures/ignored"])
    set all_paths to []
    for each entry in included.results
        set all_paths to push(all_paths, entry.path)
    end
    expect contains(all_paths, "tests/fixtures/ignored/build/out.txt") to be yes
    expect contains(all_paths, "tests/fixtures/ignored/drop.tmp") to be yes
    expect contains(all_paths, "tests/fixtures/ignored/keep/nested.md") to be yes
end
test "fd: depth filters apply while still descending"
    import fd_core
    set shallow to fd_core.fd_run_command(["--max-depth", "1", "", "tests/fixtures/tree"])
    set paths to []
    for each entry in shallow.results
        set paths to push(paths, entry.path)
    end
    expect contains(paths, "tests/fixtures/tree/a.txt") to be yes
    expect contains(paths, "tests/fixtures/tree/dir1") to be yes
    expect contains(paths, "tests/fixtures/tree/dir1/c.txt") to be no
    set middle to fd_core.fd_run_command(["--min-depth", "2", "--max-depth", "2", "", "tests/fixtures/tree"])
    set middle_paths to []
    for each entry in middle.results
        set middle_paths to push(middle_paths, entry.path)
    end
    expect contains(middle_paths, "tests/fixtures/tree/dir1") to be no
    expect contains(middle_paths, "tests/fixtures/tree/dir1/c.txt") to be yes
    expect contains(middle_paths, "tests/fixtures/tree/dir1/deep") to be yes
    expect contains(middle_paths, "tests/fixtures/tree/dir2/zero.txt") to be yes
    set exact to fd_core.fd_run_command(["--exact-depth=2", "", "tests/fixtures/tree"])
    expect length(exact.results) to be 3
end
test "fd: type extension size and exclusion filters compose"
    import fd_core
    set dirs to fd_core.fd_run_command(["--type", "directory", "", "tests/fixtures/tree"])
    expect length(dirs.results) to be 3
    set empty to fd_core.fd_run_command(["--type", "empty", "", "tests/fixtures/tree"])
    expect length(empty.results) to be 1
    expect empty.results[0].path to be "tests/fixtures/tree/dir2/zero.txt"
    set rb_files to fd_core.fd_run_command(["--type", "file", "-e", "rb", "", "tests/fixtures/tree"])
    expect length(rb_files.results) to be 2
    set zero to fd_core.fd_run_command(["--size", "0", "", "tests/fixtures/tree"])
    expect length(zero.results) to be 1
    expect zero.results[0].path to be "tests/fixtures/tree/dir2/zero.txt"
    set small to fd_core.fd_run_command(["--max-size", "5", "", "tests/fixtures/tree"])
    set small_paths to []
    for each entry in small.results
        set small_paths to push(small_paths, entry.path)
    end
    expect contains(small_paths, "tests/fixtures/tree/b.rb") to be yes
    expect contains(small_paths, "tests/fixtures/tree/dir2/zero.txt") to be yes
    expect contains(small_paths, "tests/fixtures/tree/a.txt") to be no
    set excluded to fd_core.fd_run_command(["--exclude", "dir1", "--exclude", "*.log", "", "tests/fixtures/tree"])
    set excluded_paths to []
    for each entry in excluded.results
        set excluded_paths to push(excluded_paths, entry.path)
    end
    expect contains(excluded_paths, "tests/fixtures/tree/dir1") to be no
    expect contains(excluded_paths, "tests/fixtures/tree/dir1/c.txt") to be no
    expect contains(excluded_paths, "tests/fixtures/tree/skip.log") to be no
    expect contains(excluded_paths, "tests/fixtures/tree/a.txt") to be yes
end
test "fd: binary files cannot masquerade as empty files"
    import fd_core
    set zero to fd_core.fd_run_command(["--size", "0", "", "tests/fixtures/binary"])
    expect length(zero.results) to be 0
    set empty to fd_core.fd_run_command(["--type", "empty", "", "tests/fixtures/binary"])
    expect length(empty.results) to be 0
end
test "fd: dangling symlinks are discovered as link entries"
    import fd_core
    set links to fd_core.fd_run_command(["--type", "symlink", "", "tests/fixtures/tree"])
    expect length(links.results) to be 1
    expect links.results[0].path to be "tests/fixtures/tree/dangling"
    expect links.results[0].is_dangling to be yes
    set files to fd_core.fd_run_command(["--type", "file", "", "tests/fixtures/tree"])
    set file_paths to []
    for each entry in files.results
        set file_paths to push(file_paths, entry.path)
    end
    expect contains(file_paths, "tests/fixtures/tree/dangling") to be no
end
test "fd: symlink cycles are detected without runaway traversal"
    import fd_core
    set default_run to fd_core.fd_run_command(["--sort", "path", "", "tests/fixtures/loop"])
    expect default_run.ok to be yes
    expect default_run.exit_code to be 0
    expect length(default_run.errors) to be 0
    expect length(default_run.results) to be 3
    set followed to fd_core.fd_run_command(["--follow", "--sort", "path", "", "tests/fixtures/loop"])
    expect followed.ok to be no
    expect followed.exit_code to be 1
    expect length(followed.errors) > 0 to be yes
    expect length(followed.results) < 30 to be yes
    set cycle_errors to 0
    for each error in followed.errors
        if text.contains(error.message, "cycle") then
            set cycle_errors to cycle_errors + 1
        end
    end
    expect cycle_errors > 0 to be yes
end
test "fd: ordinary grandchild listings are not misreported as cycles"
    import fd_core
    set result to fd_core.fd_run_command(["--sort", "path", "", "tests/fixtures/falsecycle"])
    expect result.ok to be yes
    expect result.exit_code to be 0
    expect length(result.errors) to be 0
    expect length(result.results) to be 6
    set paths to []
    for each entry in result.results
        set paths to push(paths, entry.path)
    end
    expect contains(paths, "tests/fixtures/falsecycle/f") to be yes
    expect contains(paths, "tests/fixtures/falsecycle/P/C/f") to be yes
    expect contains(paths, "tests/fixtures/falsecycle/P/C/P/inner.txt") to be yes
end
test "fd: detected directory symlinks are not followed by default"
    import fd_core
    set links to fd_core.fd_run_command(["--sort", "path", "--type", "symlink", "", "tests/fixtures/links"])
    set link_paths to []
    for each entry in links.results
        set link_paths to push(link_paths, entry.path)
    end
    expect contains(link_paths, "tests/fixtures/links/filelink") to be no
    expect contains(link_paths, "tests/fixtures/links/dirlink") to be yes
    set files to fd_core.fd_run_command(["--type", "file", "", "tests/fixtures/links"])
    set file_paths to []
    for each entry in files.results
        set file_paths to push(file_paths, entry.path)
    end
    expect contains(file_paths, "tests/fixtures/links/filelink") to be yes
    set special to fd_core.fd_run_command(["--type", "empty", "", "/dev/null"])
    expect length(special.results) to be 0
    set special_size to fd_core.fd_run_command(["--size", "0", "/dev/null"])
    expect length(special_size.results) to be 0
    set default_run to fd_core.fd_run_command(["--sort", "path", "", "tests/fixtures/links"])
    set default_paths to []
    for each entry in default_run.results
        set default_paths to push(default_paths, entry.path)
    end
    expect contains(default_paths, "tests/fixtures/links/dirlink/inner.txt") to be no
    expect contains(default_paths, "tests/fixtures/links/targets/realdir/inner.txt") to be yes
    expect length(default_run.errors) to be 0
    set followed to fd_core.fd_run_command(["--follow", "--sort", "path", "", "tests/fixtures/links"])
    set followed_paths to []
    for each entry in followed.results
        set followed_paths to push(followed_paths, entry.path)
    end
    expect contains(followed_paths, "tests/fixtures/links/dirlink/inner.txt") to be yes
end
test "fd: sort path is stable and deterministic"
    import fd_core
    set result to fd_core.fd_run_command(["--sort", "path", "", "tests/fixtures/tree"])
    set paths to []
    for each entry in result.results
        set paths to push(paths, entry.path)
    end
    expect length(paths) to be 10
    expect paths[0] to be "tests/fixtures/tree/a.txt"
    expect paths[9] to be "tests/fixtures/tree/skip.log"
    set sorted to sort(paths)
    expect paths to be sorted
    set again to fd_core.fd_run_command(["--sort", "path", "", "tests/fixtures/tree"])
    set again_paths to []
    for each entry in again.results
        set again_paths to push(again_paths, entry.path)
    end
    expect again_paths to be paths
end
test "fd: sort name orders by basename with path tie breaks"
    import fd_core
    set result to fd_core.fd_run_command(["--sort", "name", "", "tests/fixtures/tree"])
    set paths to []
    for each entry in result.results
        set paths to push(paths, entry.path)
    end
    expect paths[0] to be "tests/fixtures/tree/a.txt"
    expect paths[1] to be "tests/fixtures/tree/b.rb"
    expect paths[2] to be "tests/fixtures/tree/dir1/c.txt"
    expect paths[3] to be "tests/fixtures/tree/dir1/deep/d.rb"
    expect paths[4] to be "tests/fixtures/tree/dangling"
    expect paths[5] to be "tests/fixtures/tree/dir1/deep"
    expect paths[9] to be "tests/fixtures/tree/dir2/zero.txt"
end
test "fd: print0 and absolute path output are supported"
    import fd_core
    set zero to fd_core.fd_run_command(["--print0", "--glob", "*.txt", "tests/fixtures/tree"])
    expect text.contains(zero.output, bytes.text([0])) to be yes
    set absolute to fd_core.fd_run_command(["--absolute-path", "--glob", "a.txt", "tests/fixtures/tree"])
    expect length(absolute.results) to be 1
    expect text.starts_with(absolute.results[0].path, "/") to be yes
end
test "fd: exec placeholders expand to path parts"
    import fd_core
    set command to ["echo", "{}", "{/}", "{//}", "{.}", "{/.}", "{" + "path" + "}", "{" + "basename" + "}", "{" + "dir" + "}", "{" + "stem" + "}"]
    set expanded to fd_core.fd_expand_command(command, "tests/fixtures/tree/dir1/c.txt")
    expect expanded[0] to be "echo"
    expect expanded[1] to be "tests/fixtures/tree/dir1/c.txt"
    expect expanded[2] to be "c.txt"
    expect expanded[3] to be "tests/fixtures/tree/dir1"
    expect expanded[4] to be "tests/fixtures/tree/dir1/c"
    expect expanded[5] to be "c"
    expect expanded[6] to be "tests/fixtures/tree/dir1/c.txt"
    expect expanded[7] to be "c.txt"
    expect expanded[8] to be "tests/fixtures/tree/dir1"
    expect expanded[9] to be "tests/fixtures/tree/dir1/c"
end
test "fd: exec and exec-batch build correct batches"
    import fd_core
    set results to [{path: "one.txt"}, {path: "dir/two.rb"}]
    set single to fd_core.fd_build_exec_batches(results, "exec", ["echo", "{}"])
    expect length(single) to be 2
    expect single[0].commands[0] to be ["echo", "one.txt"]
    expect single[1].commands[0] to be ["echo", "dir/two.rb"]
    set batch to fd_core.fd_build_exec_batches(results, "batch", ["wc", "-l"])
    expect length(batch) to be 1
    expect batch[0].commands[0] to be ["wc", "-l", "one.txt", "dir/two.rb"]
    set batch_place to fd_core.fd_build_exec_batches(results, "batch", ["echo", "{}"])
    expect length(batch_place) to be 1
    expect length(batch_place[0].commands) to be 2
    expect batch_place[0].commands[1] to be ["echo", "dir/two.rb"]
end
test "fd: batched execution streams output and propagates failures"
    import fd_core
    set results to [{path: "one.txt"}, {path: "dir/two.rb"}]
    set batches to fd_core.fd_build_exec_batches(results, "exec", ["echo", "{}"])
    set runner to {exit_codes: [0, 7], stdout_by_index: ["first\n", "second\n"], stderr: ""}
    set run to fd_core.fd_run_batches(batches, runner, fd_core.fd_default_options())
    expect run.ok to be no
    expect run.exit_code to be 7
    expect run.output to be "first\nsecond\n"
    expect run.stderr to be ""
    expect length(run.results) to be 2
    expect run.results[0].exit_code to be 0
    expect run.results[1].exit_code to be 7
    expect length(run.errors) to be 0
    set success_runner to {exit_codes: [0, 0], stdout: "ok\n", stderr: ""}
    set success to fd_core.fd_run_batches(batches, success_runner, fd_core.fd_default_options())
    expect success.ok to be yes
    expect success.exit_code to be 0
    expect success.output to be "ok\nok\n"
    expect success.stderr to be ""
    set failing_runner to {exit_code: 3, stderr: "bad\n"}
    set failing to fd_core.fd_run_batches(batches, failing_runner, fd_core.fd_default_options())
    expect failing.ok to be no
    expect failing.exit_code to be 3
    expect failing.output to be ""
    expect failing.stderr to be "bad\nbad\n"
    expect length(failing.errors) to be 2
    set mixed_runner to {exit_code: 0, stdout: "out\n", stderr: "err\n"}
    set mixed to fd_core.fd_run_batches(batches, mixed_runner, fd_core.fd_default_options())
    expect mixed.output to be "out\nout\n"
    expect mixed.stderr to be "err\nerr\n"
    expect length(mixed.errors) to be 2
end
test "fd: execution without a runner is blocked explicitly"
    import fd_core
    set results to [{path: "one.txt"}]
    set batches to fd_core.fd_build_exec_batches(results, "exec", ["echo", "{}"])
    set run to fd_core.fd_run_batches(batches, nothing, fd_core.fd_default_options())
    expect run.ok to be no
    expect run.blocked to be yes
    expect run.exit_code to be 127
    expect length(run.errors) to be 1
    expect text.contains(run.errors[0].message, "unavailable") to be yes
end
test "fd: run_command reports help version and invalid options"
    import fd_core
    set help to fd_core.fd_run_command(["--help"])
    expect help.ok to be yes
    expect help.help to be yes
    expect text.contains(help.output, "Usage:") to be yes
    set version to fd_core.fd_run_command(["--version"])
    expect version.version to be yes
    expect version.output to be "app-fd 0.1.0"
    set unknown to fd_core.fd_run_command(["--bogus"])
    expect unknown.ok to be no
    expect unknown.exit_code to be 2
    expect unknown.output to be ""
    expect text.contains(unknown.errors[0].message, "unknown option") to be yes
    set invalid to fd_core.fd_run_command(["[", "tests/fixtures/tree"])
    expect invalid.ok to be no
    expect invalid.exit_code to be 2
    expect text.contains(invalid.errors[0].message, "invalid regular expression") to be yes
end
test "fd: missing targets are reported while other targets still work"
    import fd_core
    set result to fd_core.fd_run_command(["--glob", "a.txt", "tests/fixtures/nope", "tests/fixtures/tree"])
    expect result.ok to be no
    expect result.exit_code to be 1
    expect length(result.results) to be 1
    expect result.results[0].path to be "tests/fixtures/tree/a.txt"
    expect length(result.errors) to be 1
    expect result.errors[0].path to be "tests/fixtures/nope"
end
test "fd: max results limits output after sorting"
    import fd_core
    set result to fd_core.fd_run_command(["--sort", "path", "--max-results", "2", "", "tests/fixtures/tree"])
    expect length(result.results) to be 2
    expect result.results[0].path to be "tests/fixtures/tree/a.txt"
    expect result.results[1].path to be "tests/fixtures/tree/b.rb"
end
test "fd: min and max size reject signed comparators"
    import fd_core
    set min_signed to fd_core.fd_parse_args(["--min-size", "-10k"])
    expect length(min_signed.errors) to be 1
    expect min_signed.min_size to be nothing
    expect text.contains(min_signed.errors[0], "--min-size") to be yes
    set max_signed to fd_core.fd_parse_args(["--max-size=+1k"])
    expect length(max_signed.errors) to be 1
    expect max_signed.max_size to be nothing
    set result to fd_core.fd_run_command(["--min-size", "-10k", "", "tests/fixtures/tree"])
    expect result.ok to be no
    expect result.exit_code to be 2
    expect text.contains(result.errors[0].message, "invalid value for --min-size") to be yes
end
test "fd: size specs reject values beyond safe integer precision"
    import fd_core
    expect fd_core.fd_parse_size("9007199254740991") is not nothing to be yes
    expect fd_core.fd_parse_size("9007199254740992") to be nothing
    expect fd_core.fd_parse_size("18446744073709551616") to be nothing
    expect fd_core.fd_parse_size("9007199254740991k") to be nothing
    set huge to fd_core.fd_run_command(["--size", "18446744073709551616", "", "tests/fixtures/tree"])
    expect huge.ok to be no
    expect huge.exit_code to be 2
end
test "fd: invalid glob patterns are rejected before matching"
    import fd_core
    set options to fd_core.fd_default_options()
    set options.glob to yes
    set open_class to fd_core.fd_compile_matcher("[", options)
    expect open_class.ok to be no
    expect text.contains(open_class.error, "character class") to be yes
    set open_brace to fd_core.fd_compile_matcher("{a", options)
    expect open_brace.ok to be no
    expect text.contains(open_brace.error, "brace") to be yes
    set bad_range to fd_core.fd_compile_matcher("[z-a]", options)
    expect bad_range.ok to be no
    set result to fd_core.fd_run_command(["--glob", "[", "tests/fixtures/tree"])
    expect result.ok to be no
    expect result.exit_code to be 2
    expect text.contains(result.errors[0].message, "invalid") to be yes
end
test "fd: line output escapes control characters and print0 stays raw"
    import fd_core
    set options to fd_core.fd_default_options()
    set results to [{path: "plain.txt"}, {path: "line\nbreak.txt"}, {path: "tab\tname.txt"}, {path: "back\\slash.txt"}]
    set rendered to fd_core.fd_render_results(results, options)
    expect rendered to be "plain.txt\nline\\nbreak.txt\ntab\\tname.txt\nback\\\\slash.txt"
    set options.print0 to yes
    set zero to fd_core.fd_render_results(results, options)
    expect text.contains(zero, "line\nbreak.txt") to be yes
    expect text.contains(zero, bytes.text([0])) to be yes
    expect text.ends_with(zero, "\n") to be no
    set plain_result to fd_core.fd_run_command(["--glob", "a.txt", "tests/fixtures/tree"])
    expect fd_core.fd_output_uses_raw_stream(plain_result) to be no
    set zero_result to fd_core.fd_run_command(["--print0", "--glob", "a.txt", "tests/fixtures/tree"])
    expect fd_core.fd_output_uses_raw_stream(zero_result) to be yes
    set help to fd_core.fd_run_command(["--help"])
    expect fd_core.fd_output_uses_raw_stream(help) to be no
end
test "fd: color flags are accepted and documented as no-ops"
    import fd_core
    set on to fd_core.fd_parse_args(["--color"])
    expect on.color to be yes
    set off to fd_core.fd_parse_args(["--no-color"])
    expect off.color to be no
    set help to fd_core.fd_run_command(["--help"])
    expect text.contains(help.output, "--color") to be yes
end
test "fd: exec placeholders do not reprocess placeholder text in paths"
    import fd_core
    set dirty to "tests/fixtures/tree/a{}.txt"
    set expanded to fd_core.fd_expand_command(["echo", "{}", "{" + "path" + "}", "{/}"], dirty)
    expect expanded[1] to be dirty
    expect expanded[2] to be dirty
    expect expanded[3] to be "a{}.txt"
    set dirty2 to "tests/fixtures/tree/{/}.txt"
    set expanded2 to fd_core.fd_expand_command(["echo", "{}", "{" + "path" + "}"], dirty2)
    expect expanded2[1] to be dirty2
    expect expanded2[2] to be dirty2
end
test "fd: unreadable listings and special files do not masquerade as empty"
    import fd_core
    set unreadable to to(fd_meta_path)
        give back {exists: yes, is_dir: yes, is_file: no, is_symlink: no, is_dangling: no, is_executable: no, size: nothing, mtime: nothing, entry_count: nothing, readable: no, error: "permission denied"}
    end
    set options to fd_core.fd_default_options()
    set options.paths to ["tests/fixtures/tree/a.txt"]
    set options.metadata to unreadable
    set search to fd_core.fd_search(options)
    expect length(search.errors) to be 1
    expect length(search.results) to be 0
    set special to to(fd_meta_path)
        give back {exists: yes, is_dir: no, is_file: yes, is_symlink: no, is_dangling: no, is_executable: no, size: nothing, mtime: nothing, entry_count: nothing, readable: no, error: "not a regular file"}
    end
    set empty_options to fd_core.fd_default_options()
    set empty_options.paths to ["tests/fixtures/binary/blob.bin"]
    set empty_options.types to ["empty"]
    set empty_options.metadata to special
    set empty_search to fd_core.fd_search(empty_options)
    expect length(empty_search.results) to be 0
    set size_options to fd_core.fd_default_options()
    set size_options.paths to ["tests/fixtures/binary/blob.bin"]
    set size_options.sizes to [{op: "eq", value: 0}]
    set size_options.metadata to special
    set size_search to fd_core.fd_search(size_options)
    expect length(size_search.results) to be 0
end
test "fd: relative dot targets are prefixed and option-like names stay paths"
    import fd_core
    set options to fd_core.fd_default_options()
    expect fd_core.fd_display_path("-rf", options, yes) to be "./-rf"
    expect fd_core.fd_display_path("--reference", options, yes) to be "./--reference"
    set options.strip_cwd to yes
    expect fd_core.fd_display_path("-rf", options, yes) to be "-rf"
    set result to fd_core.fd_run_command(["--sort", "path", "", "./tests/fixtures/cwd"])
    set paths to []
    for each entry in result.results
        set paths to push(paths, entry.path)
    end
    expect contains(paths, "./tests/fixtures/cwd/-rf") to be yes
    expect contains(paths, "./tests/fixtures/cwd/--reference") to be yes
    set stripped to fd_core.fd_run_command(["--sort", "path", "--strip-cwd-prefix", "", "./tests/fixtures/cwd"])
    set stripped_paths to []
    for each entry in stripped.results
        set stripped_paths to push(stripped_paths, entry.path)
    end
    expect contains(stripped_paths, "tests/fixtures/cwd/-rf") to be yes
    expect contains(stripped_paths, "./tests/fixtures/cwd/-rf") to be no
    set direct to fd_core.fd_run_command(["--sort", "path", "", "./tests/fixtures/cwd/-rf"])
    expect length(direct.results) to be 1
    expect direct.results[0].path to be "./tests/fixtures/cwd/-rf"
end
test "fd: cwd prefixes flow into exec batch arguments"
    import fd_core
    set options to fd_core.fd_default_options()
    set options.paths to ["./tests/fixtures/cwd"]
    set search to fd_core.fd_search(options)
    set batches to fd_core.fd_build_exec_batches(search.results, "exec", ["echo", "{}"])
    set arguments to []
    for each batch in batches
        for each command in batch.commands
            for each argument in command
                set arguments to push(arguments, argument)
            end
        end
    end
    expect contains(arguments, "./tests/fixtures/cwd/-rf") to be yes
    expect contains(arguments, "./tests/fixtures/cwd/--reference") to be yes
end
test "fd: line output escapes escape bell delete and C1 controls"
    import fd_core
    set options to fd_core.fd_default_options()
    set results to [{path: "esc" + bytes.text([27]) + "[2J.txt"}, {path: "bell" + bytes.text([7]) + ".txt"}, {path: "del" + bytes.text([127]) + ".txt"}, {path: "c1" + bytes.text([194, 133]) + ".txt"}]
    set rendered to fd_core.fd_render_results(results, options)
    expect text.contains(rendered, "\\x1b") to be yes
    expect text.contains(rendered, "\\x07") to be yes
    expect text.contains(rendered, "\\x7f") to be yes
    expect text.contains(rendered, "\\u0085") to be yes
    expect text.contains(rendered, bytes.text([27])) to be no
    expect text.contains(rendered, bytes.text([7])) to be no
    expect text.contains(rendered, bytes.text([127])) to be no
    expect text.contains(rendered, bytes.text([194, 133])) to be no
    set options.print0 to yes
    set zero to fd_core.fd_render_results(results, options)
    expect text.contains(zero, bytes.text([27])) to be yes
    expect text.contains(zero, bytes.text([194, 133])) to be yes
end
test "fd: depth filters apply to explicit root files"
    import fd_core
    set hidden_by_min to fd_core.fd_run_command(["--min-depth", "1", "", "tests/fixtures/tree/a.txt"])
    expect length(hidden_by_min.results) to be 0
    expect length(hidden_by_min.errors) to be 0
    expect hidden_by_min.ok to be yes
    set exact_zero to fd_core.fd_run_command(["--exact-depth", "0", "", "tests/fixtures/tree/a.txt"])
    expect length(exact_zero.results) to be 1
    expect exact_zero.results[0].path to be "tests/fixtures/tree/a.txt"
    set exact_one to fd_core.fd_run_command(["--exact-depth", "1", "", "tests/fixtures/tree/a.txt"])
    expect length(exact_one.results) to be 0
end
test "fd: ignored and excluded entries are filtered before size reads"
    import fd_core
    set seen to {paths: []}
    set reader to to(fd_size_probe_path)
        set seen.paths to push(seen.paths, fd_size_probe_path)
        give back ""
    end
    set ignored_options to fd_core.fd_default_options()
    set ignored_options.paths to ["tests/fixtures/ignored"]
    set ignored_options.sizes to [{op: "eq", value: 0}]
    set ignored_options.read_file to reader
    set ignored_search to fd_core.fd_search(ignored_options)
    expect length(ignored_search.errors) to be 0
    expect contains(seen.paths, "tests/fixtures/ignored/drop.tmp") to be no
    expect contains(seen.paths, "tests/fixtures/ignored/keep/nested.md") to be no
    expect contains(seen.paths, "tests/fixtures/ignored/top.txt") to be yes
    expect contains(seen.paths, "tests/fixtures/ignored/important.tmp") to be yes
    set excluded_seen to {paths: []}
    set excluded_reader to to(fd_excluded_probe_path)
        set excluded_seen.paths to push(excluded_seen.paths, fd_excluded_probe_path)
        give back ""
    end
    set excluded_options to fd_core.fd_default_options()
    set excluded_options.paths to ["tests/fixtures/tree"]
    set excluded_options.sizes to [{op: "eq", value: 0}]
    set excluded_options.excludes to ["*.log", "dir2"]
    set excluded_options.read_file to excluded_reader
    set excluded_search to fd_core.fd_search(excluded_options)
    expect length(excluded_search.errors) to be 0
    expect contains(excluded_seen.paths, "tests/fixtures/tree/skip.log") to be no
    expect contains(excluded_seen.paths, "tests/fixtures/tree/dir2/zero.txt") to be no
    expect contains(excluded_seen.paths, "tests/fixtures/tree/a.txt") to be yes
    set root_seen to {paths: []}
    set root_reader to to(fd_root_probe_path)
        set root_seen.paths to push(root_seen.paths, fd_root_probe_path)
        give back ""
    end
    set root_options to fd_core.fd_default_options()
    set root_options.paths to ["tests/fixtures/tree/skip.log"]
    set root_options.sizes to [{op: "eq", value: 0}]
    set root_options.excludes to ["*.log"]
    set root_options.read_file to root_reader
    set root_search to fd_core.fd_search(root_options)
    expect length(root_search.results) to be 0
    expect length(root_seen.paths) to be 0
end
test "fd: child metadata failures are surfaced instead of becoming empty entries"
    import fd_core
    set probe to to(fd_child_meta_path)
        if text.ends_with(fd_child_meta_path, "/a.txt") then
            give back {exists: yes, is_dir: no, is_file: yes, is_symlink: no, is_dangling: no, is_executable: no, size: nothing, mtime: nothing, entry_count: nothing, readable: no, error: "permission denied"}
        end
        if text.ends_with(fd_child_meta_path, "/dir1") or text.ends_with(fd_child_meta_path, "/dir2") or text.ends_with(fd_child_meta_path, "/deep") or text.ends_with(fd_child_meta_path, "/tree") then
            give back {exists: yes, is_dir: yes, is_file: no, is_symlink: no, is_dangling: no, is_executable: no, size: nothing, mtime: nothing, entry_count: nothing, readable: yes, error: ""}
        end
        give back {exists: yes, is_dir: no, is_file: yes, is_symlink: no, is_dangling: no, is_executable: no, size: nothing, mtime: nothing, entry_count: nothing, readable: yes, error: ""}
    end
    set options to fd_core.fd_default_options()
    set options.paths to ["tests/fixtures/tree"]
    set options.metadata to probe
    set search to fd_core.fd_search(options)
    expect length(search.errors) to be 1
    expect text.ends_with(search.errors[0].path, "a.txt") to be yes
    for each entry in search.results
        expect text.ends_with(entry.path, "a.txt") to be no
    end
end
test "fd: symlinked ignore directories do not masquerade as ignore files"
    import fd_core
    set result to fd_core.fd_run_command(["--sort", "path", "", "tests/fixtures/symlink_ignore"])
    expect result.ok to be yes
    expect length(result.errors) to be 0
    set paths to []
    for each entry in result.results
        set paths to push(paths, entry.path)
    end
    expect contains(paths, "tests/fixtures/symlink_ignore/b.txt") to be yes
    expect contains(paths, "tests/fixtures/symlink_ignore/keep/a.txt") to be yes
end
test "fd: glob expansion handles POSIX classes nested braces and invalid matchers"
    import fd_core
    expect fd_core.fd_glob_regex("*.{a,{b,c}}") to be "^(?:[^/]*\\.a|[^/]*\\.b|[^/]*\\.c)$"
    expect fd_core.fd_glob_match("[[:alpha:]]*.txt", "a.txt", yes) to be yes
    expect fd_core.fd_glob_match("[[:alpha:]]*.txt", "1.txt", yes) to be no
    expect fd_core.fd_glob_match("[[:space:]]x", " x", yes) to be yes
    expect fd_core.fd_glob_match("*.{a,{b,c}}", "x.b", yes) to be yes
    expect fd_core.fd_glob_match("*.{a,{b,c}}", "x.c", yes) to be yes
    expect fd_core.fd_glob_match("*.{a,{b,c}}", "x.d", yes) to be no
    set options to fd_core.fd_default_options()
    set invalid to fd_core.fd_compile_matcher("[", options)
    expect invalid.ok to be no
    expect fd_core.fd_matcher_matches(invalid, "anything") to be no
end
test "fd: numeric time and integer values reject precision loss"
    import fd_core
    expect fd_core.fd_parse_uint("9007199254740991") to be 9007199254740991
    expect fd_core.fd_parse_uint("9007199254740992") to be nothing
    expect fd_core.fd_parse_time_value("9007199254740991", 0).seconds to be 9007199254740991
    expect fd_core.fd_parse_time_value("9007199254740992", 0) to be nothing
    expect fd_core.fd_parse_time_value("9007199254740991s", 0).seconds to be 9007199254740991
    expect fd_core.fd_parse_time_value("9007199254740992s", 0) to be nothing
    expect fd_core.fd_parse_time_value("9007199254740992m", 0) to be nothing
    set result to fd_core.fd_run_command(["--changed-within", "9007199254740992s", "", "tests/fixtures/tree"])
    expect result.ok to be no
    expect result.exit_code to be 2
    expect text.contains(result.errors[0].message, "changed-within") to be yes
end
test "fd: exclude patterns are case sensitive"
    import fd_core
    set upper to fd_core.fd_run_command(["--sort", "path", "--exclude", "*.LOG", "", "tests/fixtures/tree"])
    set upper_paths to []
    for each entry in upper.results
        set upper_paths to push(upper_paths, entry.path)
    end
    expect contains(upper_paths, "tests/fixtures/tree/skip.log") to be yes
    set lower to fd_core.fd_run_command(["--sort", "path", "--exclude", "*.log", "", "tests/fixtures/tree"])
    set lower_paths to []
    for each entry in lower.results
        set lower_paths to push(lower_paths, entry.path)
    end
    expect contains(lower_paths, "tests/fixtures/tree/skip.log") to be no
end
test "fd: special file roots are reported as errors"
    import fd_core
    set special to fd_core.fd_run_command(["--type", "empty", "", "/dev/null"])
    expect special.ok to be no
    expect special.exit_code to be 1
    expect length(special.errors) to be 1
    expect text.contains(special.errors[0].message, "special") to be yes
end
test "fd: special exclude files are reported instead of silently ignored"
    import fd_core
    set result to fd_core.fd_run_command(["--exclude-from", "/dev/null", "", "tests/fixtures/tree"])
    expect result.ok to be no
    expect result.exit_code to be 1
    expect length(result.errors) to be 1
    expect result.errors[0].path to be "/dev/null"
    expect text.contains(result.errors[0].message, "exclude file") to be yes
end
test "fd: regular exclude files still contribute ignore rules"
    import fd_core
    set result to fd_core.fd_run_command(["--sort", "path", "--exclude-from", "tests/fixtures/excludes.txt", "", "tests/fixtures/tree"])
    expect result.ok to be yes
    expect length(result.errors) to be 0
    set paths to []
    for each entry in result.results
        set paths to push(paths, entry.path)
    end
    expect contains(paths, "tests/fixtures/tree/skip.log") to be no
    expect contains(paths, "tests/fixtures/tree/a.txt") to be yes
end
test "fd: exec without placeholders appends each result path"
    import fd_core
    set results to [{path: "one.txt"}, {path: "dir/two.rb"}]
    set single to fd_core.fd_build_exec_batches(results, "exec", ["echo", "-n"])
    expect length(single) to be 2
    expect single[0].commands[0] to be ["echo", "-n", "one.txt"]
    expect single[1].commands[0] to be ["echo", "-n", "dir/two.rb"]
    set batch to fd_core.fd_build_exec_batches(results, "batch", ["wc", "-l"])
    expect length(batch) to be 1
    expect batch[0].commands[0] to be ["wc", "-l", "one.txt", "dir/two.rb"]
end
test "fd: sort modes reset direction and keep deterministic ties"
    import fd_core
    set options to fd_core.fd_parse_args(["--sort", "newest", "--sort", "size"])
    expect options.sort to be "size"
    expect options.sort_desc to be no
    set newest to fd_core.fd_parse_args(["--sort=size", "--sort=newest"])
    expect newest.sort to be "newest"
    expect newest.sort_desc to be yes
    set results to [{path: "c", size: 2, depth: 2, mtime: 1}, {path: "a", size: 2, depth: 1, mtime: 3}, {path: "b", size: 1, depth: 3, mtime: 2}]
    set sort_options to fd_core.fd_default_options()
    set sort_options.sort to "size"
    set by_size to fd_core.fd_sort_results(results, sort_options)
    expect by_size[0].path to be "b"
    expect by_size[1].path to be "a"
    expect by_size[2].path to be "c"
    set sort_options.sort to "newest"
    set by_newest to fd_core.fd_sort_results(results, sort_options)
    expect by_newest[0].path to be "a"
    expect by_newest[1].path to be "b"
    expect by_newest[2].path to be "c"
    set sort_options.sort to "oldest"
    set by_oldest to fd_core.fd_sort_results(results, sort_options)
    expect by_oldest[0].path to be "c"
    expect by_oldest[1].path to be "b"
    expect by_oldest[2].path to be "a"
    set sort_options.sort to "depth"
    set by_depth to fd_core.fd_sort_results(results, sort_options)
    expect by_depth[0].path to be "a"
    expect by_depth[1].path to be "c"
    expect by_depth[2].path to be "b"
end
test "fd: no-ignore-vcs disables only git ignore files"
    import fd_core
    set default_run to fd_core.fd_run_command(["--sort", "path", "", "tests/fixtures/ignore_vcs"])
    set default_paths to []
    for each entry in default_run.results
        set default_paths to push(default_paths, entry.path)
    end
    expect contains(default_paths, "tests/fixtures/ignore_vcs/a.txt") to be yes
    expect contains(default_paths, "tests/fixtures/ignore_vcs/x.gitlog") to be no
    expect contains(default_paths, "tests/fixtures/ignore_vcs/y.ignored") to be no
    expect contains(default_paths, "tests/fixtures/ignore_vcs/z.fdignore") to be no
    set vcs_run to fd_core.fd_run_command(["--sort", "path", "--no-ignore-vcs", "", "tests/fixtures/ignore_vcs"])
    set vcs_paths to []
    for each entry in vcs_run.results
        set vcs_paths to push(vcs_paths, entry.path)
    end
    expect contains(vcs_paths, "tests/fixtures/ignore_vcs/x.gitlog") to be yes
    expect contains(vcs_paths, "tests/fixtures/ignore_vcs/y.ignored") to be no
    expect contains(vcs_paths, "tests/fixtures/ignore_vcs/z.fdignore") to be no
    set open_run to fd_core.fd_run_command(["--sort", "path", "--no-ignore", "", "tests/fixtures/ignore_vcs"])
    set open_paths to []
    for each entry in open_run.results
        set open_paths to push(open_paths, entry.path)
    end
    expect contains(open_paths, "tests/fixtures/ignore_vcs/x.gitlog") to be yes
    expect contains(open_paths, "tests/fixtures/ignore_vcs/y.ignored") to be yes
    expect contains(open_paths, "tests/fixtures/ignore_vcs/z.fdignore") to be yes
    set ignore_vcs_again to fd_core.fd_run_command(["--sort", "path", "--no-ignore-vcs", "--ignore-vcs", "", "tests/fixtures/ignore_vcs"])
    set again_paths to []
    for each entry in ignore_vcs_again.results
        set again_paths to push(again_paths, entry.path)
    end
    expect contains(again_paths, "tests/fixtures/ignore_vcs/x.gitlog") to be no
    expect contains(again_paths, "tests/fixtures/ignore_vcs/y.ignored") to be no
end
test "fd: extension and type aliases normalize before matching"
    import fd_core
    set options to fd_core.fd_parse_args(["-e", ".RB", "-e", ".txt", "-t", "dir", "-t", "link"])
    expect options.extensions to be ["rb", "txt"]
    expect options.types to be ["directory", "symlink"]
    set result to fd_core.fd_run_command(["--sort", "path", "--extension", ".TXT", "", "tests/fixtures/tree"])
    set paths to []
    for each entry in result.results
        set paths to push(paths, entry.path)
    end
    expect contains(paths, "tests/fixtures/tree/a.txt") to be yes
    expect contains(paths, "tests/fixtures/tree/dir1/c.txt") to be yes
    expect contains(paths, "tests/fixtures/tree/dir2/zero.txt") to be yes
    expect contains(paths, "tests/fixtures/tree/b.rb") to be no
end
test "fd: depth type and exclusion filters compose for links and files"
    import fd_core
    set shallow_links to fd_core.fd_run_command(["--sort", "path", "--type", "symlink", "--max-depth", "1", "", "tests/fixtures/tree"])
    expect length(shallow_links.results) to be 1
    expect shallow_links.results[0].path to be "tests/fixtures/tree/dangling"
    set deep_links to fd_core.fd_run_command(["--type", "symlink", "--min-depth", "2", "", "tests/fixtures/tree"])
    expect length(deep_links.results) to be 0
    set composed to fd_core.fd_run_command(["--sort", "path", "--type", "file", "--extension", "txt", "--max-depth", "2", "--exclude", "a.txt", "", "tests/fixtures/tree"])
    set paths to []
    for each entry in composed.results
        set paths to push(paths, entry.path)
    end
    expect contains(paths, "tests/fixtures/tree/dir1/c.txt") to be yes
    expect contains(paths, "tests/fixtures/tree/dir2/zero.txt") to be yes
    expect contains(paths, "tests/fixtures/tree/a.txt") to be no
    expect contains(paths, "tests/fixtures/tree/b.rb") to be no
end
test "fd: excessive glob expansion is rejected before matching"
    import fd_core
    set pattern to "*.{a,b}{a,b}{a,b}{a,b}{a,b}{a,b}{a,b}{a,b}{a,b}{a,b}{a,b}{a,b}{a,b}"
    set options to fd_core.fd_default_options()
    set options.glob to yes
    set matcher to fd_core.fd_compile_matcher(pattern, options)
    expect matcher.ok to be no
    expect text.contains(matcher.error, "expansion") to be yes
    set result to fd_core.fd_run_command(["--glob", pattern, "tests/fixtures/tree"])
    expect result.ok to be no
    expect result.exit_code to be 2
end
test "fd: ignore rules support escaped literals and negated nested files"
    import fd_core
    set rules to fd_core.fd_parse_ignore("\\#hash\n\\!bang\nlogs/**\n!logs/keep.txt\n", "base")
    expect rules[0].pattern to be "#hash"
    expect rules[1].pattern to be "!bang"
    expect fd_core.fd_is_ignored("base/#hash", no, rules) to be yes
    expect fd_core.fd_is_ignored("base/!bang", no, rules) to be yes
    expect fd_core.fd_is_ignored("base/logs/deep.txt", no, rules) to be yes
    expect fd_core.fd_is_ignored("base/logs/keep.txt", no, rules) to be no
end
test "fd: multiple roots sort deterministically across repeated runs"
    import fd_core
    set first to fd_core.fd_run_command(["--sort", "path", "", "tests/fixtures/tree", "tests/fixtures/ignored"])
    set first_paths to []
    for each entry in first.results
        set first_paths to push(first_paths, entry.path)
    end
    expect length(first_paths) > 10 to be yes
    set sorted to sort(first_paths)
    expect first_paths to be sorted
    set second to fd_core.fd_run_command(["--sort", "path", "", "tests/fixtures/tree", "tests/fixtures/ignored"])
    set second_paths to []
    for each entry in second.results
        set second_paths to push(second_paths, entry.path)
    end
    expect second_paths to be first_paths
end
test "fd: exclude lists keep brace alternatives intact"
    import fd_core
    set options to fd_core.fd_parse_args(["--exclude=*.{log,tmp},dist"])
    expect options.excludes to be ["*.{log,tmp}", "dist"]
    set result to fd_core.fd_run_command(["--sort", "path", "--exclude", "*.{log,tmp}", "", "tests/fixtures/tree"])
    set paths to []
    for each entry in result.results
        set paths to push(paths, entry.path)
    end
    expect contains(paths, "tests/fixtures/tree/skip.log") to be no
    expect contains(paths, "tests/fixtures/tree/a.txt") to be yes
end
test "fd: directory exclude patterns accept a trailing slash"
    import fd_core
    set result to fd_core.fd_run_command(["--sort", "path", "--exclude", "dir1/", "", "tests/fixtures/tree"])
    set paths to []
    for each entry in result.results
        set paths to push(paths, entry.path)
    end
    expect contains(paths, "tests/fixtures/tree/dir1") to be no
    expect contains(paths, "tests/fixtures/tree/dir1/c.txt") to be no
    expect contains(paths, "tests/fixtures/tree/dir2/zero.txt") to be yes
end
