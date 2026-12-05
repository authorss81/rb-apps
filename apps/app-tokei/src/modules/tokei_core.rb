module Tokei
    constant APP_NAME to "app-tokei"
    constant APP_VERSION to "0.1.0"
    constant TABLE_WIDTH to 76
    constant FILE_WIDTH to 94
    constant DEFAULT_IGNORED to ["node_modules", "target", "vendor", "dist", "build", "coverage", "__pycache__", ".git", ".hg", ".svn"]
    to is_whitespace(twc_value)
        if twc_value is " " then
            give back yes
        end
        if twc_value is "\t" then
            give back yes
        end
        if twc_value is "\r" then
            give back yes
        end
        if twc_value is bytes.text([12]) then
            give back yes
        end
        if twc_value is bytes.text([11]) then
            give back yes
        end
        give back no
    end
    to block(bck_start, bck_finish, bck_nested)
        give back {start: bck_start, finish: bck_finish, nested: bck_nested}
    end
    to language(lng_name, lng_extensions, lng_filenames, lng_line_comments, lng_blocks)
        give back {name: lng_name, extensions: lng_extensions, filenames: lng_filenames, line_comments: lng_line_comments, block_comments: lng_blocks}
    end
    to language_definitions()
        give back [language("Redblue", ["rb"], [], ["//", "#"], [block("/*", "*/", no)]), language("Rust", ["rs"], [], ["//"], [block("/*", "*/", yes)]), language("Python", ["py", "pyw", "pyi"], [], ["#"], []), language("JavaScript", ["js", "jsx", "mjs", "cjs"], [], ["//"], [block("/*", "*/", no)]), language("TypeScript", ["ts", "tsx", "mts", "cts"], [], ["//"], [block("/*", "*/", no)]), language("Go", ["go"], [], ["//"], [block("/*", "*/", no)]), language("C", ["c", "h"], [], ["//"], [block("/*", "*/", no)]), language("C++", ["cc", "cpp", "cxx", "c++", "hh", "hpp", "hxx", "h++"], [], ["//"], [block("/*", "*/", no)]), language("Java", ["java"], [], ["//"], [block("/*", "*/", no)]), language("C#", ["cs"], [], ["//"], [block("/*", "*/", no)]), language("Swift", ["swift"], [], ["//"], [block("/*", "*/", yes)]), language("Kotlin", ["kt", "kts"], [], ["//"], [block("/*", "*/", yes)]), language("Scala", ["scala", "sc"], [], ["//"], [block("/*", "*/", yes)]), language("Shell", ["sh", "bash", "zsh", "ksh", "fish"], [".bashrc", ".zshrc", ".profile"], ["#"], []), language("HTML", ["html", "htm", "xhtml"], [], [], [block("<!--", "-->", no)]), language("XML", ["xml", "svg", "xsl", "xslt", "plist"], [], [], [block("<!--", "-->", no)]), language("CSS", ["css"], [], [], [block("/*", "*/", no)]), language("SCSS", ["scss", "sass", "less"], [], ["//"], [block("/*", "*/", no)]), language("JSON", ["json", "jsonl", "geojson"], [], [], []), language("YAML", ["yml", "yaml"], [], ["#"], []), language("TOML", ["toml"], [], ["#"], []), language("Markdown", ["md", "markdown", "mdx"], [], [], [block("<!--", "-->", no)]), language("SQL", ["sql"], [], ["--"], [block("/*", "*/", no)]), language("PHP", ["php", "phtml"], [], ["//", "#"], [block("/*", "*/", no)]), language("Ruby", ["rake", "gemspec"], ["Gemfile", "Rakefile", "Guardfile", "Capfile"], ["#"], [block("=begin", "=end", no)]), language("Lua", ["lua"], [], ["--"], [block("--[[", "]]", no)]), language("Perl", ["pl", "pm"], [], ["#"], []), language("Haskell", ["hs", "lhs"], [], ["--"], [block("{-", "-}", yes)]), language("Elixir", ["ex", "exs"], [], ["#"], []), language("Erlang", ["erl", "hrl"], [], ["%"], []), language("Dart", ["dart"], [], ["//"], [block("/*", "*/", no)]), language("R", ["r"], [], ["#"], []), language("Dockerfile", [], ["Dockerfile", "Containerfile"], ["#"], []), language("Makefile", ["mk", "mak"], ["Makefile", "makefile", "GNUmakefile"], ["#"], []), language("Nix", ["nix"], [], ["#"], [block("/*", "*/", no)]), language("Zig", ["zig"], [], ["//"], []), language("Nim", ["nim"], [], ["#"], [block("#[", "]#", yes)]), language("Protocol Buffers", ["proto"], [], ["//"], [block("/*", "*/", no)]), language("GraphQL", ["graphql", "gql"], [], ["#"], []), language("Vue", ["vue"], [], ["//"], [block("<!--", "-->", no), block("/*", "*/", no)]), language("Svelte", ["svelte"], [], ["//"], [block("<!--", "-->", no), block("/*", "*/", no)]), language("Objective-C", ["m", "mm"], [], ["//"], [block("/*", "*/", no)]), language("Assembly", ["asm", "s"], [], [";", "#"], [block("/*", "*/", no)]), language("PowerShell", ["ps1", "psm1", "psd1"], [], ["#"], [block("<#", "#>", yes)]), language("F#", ["fs", "fsi", "fsx"], [], ["//"], [block("(*", "*)", yes)]), language("OCaml", ["ml", "mli"], [], [], [block("(*", "*)", yes)]), language("Clojure", ["clj", "cljs", "cljc", "edn"], [], [";"], []), language("Lisp", ["lisp", "el", "scm"], [], [";"], []), language("CoffeeScript", ["coffee"], [], ["#"], [block("###", "###", no)]), language("Groovy", ["groovy", "gradle"], [], ["//"], [block("/*", "*/", no)]), language("Julia", ["jl"], [], ["#"], [block("#=", "=#", yes)]), language("Crystal", ["cr"], [], ["#"], []), language("Vim Script", ["vim"], [], ["\""], []), language("HCL", ["tf", "tfvars", "hcl"], [], ["#", "//"], [block("/*", "*/", no)]), language("CMake", ["cmake"], ["CMakeLists.txt"], ["#"], []), language("INI", ["ini", "cfg", "conf"], [], [";", "#"], []), language("CSV", ["csv", "tsv"], [], [], []), language("Text", ["txt"], [], [], [])]
    end
    to starts_at(sts_value, sts_index, sts_prefix)
        if sts_index < 0 then
            give back no
        end
        if sts_index >= length(sts_value) then
            give back no
        end
        if length(sts_prefix) is 0 then
            give back no
        end
        if length(sts_value) - sts_index < length(sts_prefix) then
            give back no
        end
        give back text.starts_with(text.slice(sts_value, sts_index, length(sts_prefix)), sts_prefix)
    end
    to find_line_comment(flc_line, flc_index, flc_language)
        for each flc_prefix in flc_language.line_comments
            if starts_at(flc_line, flc_index, flc_prefix) is yes then
                give back yes
            end
        end
        give back no
    end
    to find_block_start(fbs_line, fbs_index, fbs_language)
        for each fbs_block in fbs_language.block_comments
            if starts_at(fbs_line, fbs_index, fbs_block.start) is yes then
                give back fbs_block
            end
        end
        give back nothing
    end
    to scan_line(scl_line, scl_language, scl_state)
        set scl_has_code to no
        set scl_has_comment to no
        set scl_in_string to ""
        set scl_escaped to no
        set scl_index to 0
        while scl_index < length(scl_line)
            if scl_state.block is not nothing then
                set scl_has_comment to yes
                if scl_state.block.nested is yes and starts_at(scl_line, scl_index, scl_state.block.start) is yes then
                    set scl_state.depth to scl_state.depth + 1
                    set scl_index to scl_index + length(scl_state.block.start)
                else if starts_at(scl_line, scl_index, scl_state.block.finish) is yes then
                    set scl_state.depth to scl_state.depth - 1
                    set scl_index to scl_index + length(scl_state.block.finish)
                    if scl_state.depth <= 0 then
                        set scl_state.block to nothing
                        set scl_state.depth to 0
                    end
                else
                    set scl_index to scl_index + 1
                end
            else if scl_in_string is not "" then
                set scl_has_code to yes
                set scl_ch to text.slice(scl_line, scl_index, 1)
                if scl_escaped is yes then
                    set scl_escaped to no
                else if scl_ch is "\\" then
                    set scl_escaped to yes
                else if scl_ch is scl_in_string then
                    set scl_in_string to ""
                end
                set scl_index to scl_index + 1
            else
                set scl_block to find_block_start(scl_line, scl_index, scl_language)
                if scl_block is not nothing then
                    set scl_state.block to scl_block
                    set scl_state.depth to 1
                    set scl_has_comment to yes
                    set scl_index to scl_index + length(scl_block.start)
                else if find_line_comment(scl_line, scl_index, scl_language) is yes then
                    set scl_has_comment to yes
                    set scl_index to length(scl_line)
                else
                    set scl_ch to text.slice(scl_line, scl_index, 1)
                    if scl_ch is "\"" or scl_ch is "'" or scl_ch is "`" then
                        set scl_in_string to scl_ch
                        set scl_has_code to yes
                        set scl_index to scl_index + 1
                    else if is_whitespace(scl_ch) is yes then
                        set scl_index to scl_index + 1
                    else
                        set scl_has_code to yes
                        set scl_index to scl_index + 1
                    end
                end
            end
        end
        give back {has_code: scl_has_code, has_comment: scl_has_comment, state: scl_state}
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
    to strip_bom(stb_value)
        set stb_marker to bytes.text([239, 187, 191])
        if text.starts_with(stb_value, stb_marker) is yes then
            give back text.slice(stb_value, length(stb_marker), length(stb_value) - length(stb_marker))
        end
        give back stb_value
    end
    to source_lines(src_source)
        set src_source to strip_bom(src_source)
        if src_source is "" then
            give back []
        end
        set src_lines to text.split(src_source, "\n")
        if length(src_lines) > 0 and src_lines[length(src_lines) - 1] is "" then
            give back without_last(src_lines)
        end
        give back src_lines
    end
    to count_source(cnt_source, cnt_language)
        set cnt_counts to {lines: 0, code: 0, comments: 0, blanks: 0}
        set cnt_state to {block: nothing, depth: 0}
        for each cnt_line in source_lines(cnt_source)
            set cnt_scan to scan_line(cnt_line, cnt_language, cnt_state)
            set cnt_state to cnt_scan.state
            set cnt_counts.lines to cnt_counts.lines + 1
            if cnt_scan.has_code is yes then
                set cnt_counts.code to cnt_counts.code + 1
            else if cnt_scan.has_comment is yes then
                set cnt_counts.comments to cnt_counts.comments + 1
            else
                set cnt_counts.blanks to cnt_counts.blanks + 1
            end
        end
        give back cnt_counts
    end
    to language_for_extension(lfe_extension)
        if lfe_extension is nothing then
            give back nothing
        end
        set lfe_wanted to text.lowercase(text.trim(to_text(lfe_extension)))
        if lfe_wanted is "" then
            give back nothing
        end
        for each lfe_language in language_definitions()
            for each lfe_candidate in lfe_language.extensions
                if text.lowercase(lfe_candidate) is lfe_wanted then
                    give back lfe_language
                end
            end
        end
        give back nothing
    end
    to language_for_filename(lff_filename)
        for each lff_language in language_definitions()
            for each lff_candidate in lff_language.filenames
                if lff_candidate is lff_filename then
                    give back lff_language
                end
            end
        end
        give back nothing
    end
    to language_for_path(lfp_path)
        set lfp_filename to path.filename(lfp_path)
        set lfp_named to language_for_filename(lfp_filename)
        if lfp_named is not nothing then
            give back lfp_named
        end
        give back language_for_extension(path.extension(lfp_filename))
    end
    to count_file(cnf_path, cnf_language)
        set cnf_source to ""
        try
            set cnf_source to files.read(cnf_path)
        catch error of Error cnf_problem
            give back {ok: no, skipped: no, path: cnf_path, language: cnf_language.name, lines: 0, code: 0, comments: 0, blanks: 0, message: "cannot read " + cnf_path + ": " + cnf_problem.message}
        end
        if text.contains(cnf_source, bytes.text([0])) is yes then
            give back {ok: no, skipped: yes, path: cnf_path, language: cnf_language.name, lines: 0, code: 0, comments: 0, blanks: 0, message: "binary file skipped"}
        end
        set cnf_counts to count_source(cnf_source, cnf_language)
        give back {ok: yes, skipped: no, path: cnf_path, language: cnf_language.name, lines: cnf_counts.lines, code: cnf_counts.code, comments: cnf_counts.comments, blanks: cnf_counts.blanks, message: ""}
    end
    to is_hidden_name(ihn_name)
        if ihn_name is "." or ihn_name is ".." then
            give back no
        end
        give back text.starts_with(ihn_name, ".")
    end
    to is_ignored_name(ign_name, ign_options)
        if ign_options.use_ignore is no then
            give back no
        end
        for each ign_candidate in DEFAULT_IGNORED
            if ign_name is ign_candidate then
                give back yes
            end
        end
        give back no
    end
    to is_excluded_path(iep_path, iep_name, iep_options)
        for each iep_pattern in iep_options.excludes
            if iep_name is iep_pattern then
                give back yes
            end
            if text.contains(iep_path, iep_pattern) is yes then
                give back yes
            end
        end
        give back no
    end
    to sorted_unique(sun_values)
        set sun_result to []
        for each sun_value in sort(sun_values)
            if contains(sun_result, sun_value) is no then
                set sun_result to push(sun_result, sun_value)
            end
        end
        give back sun_result
    end
    to same_names(smn_left, smn_right)
        if length(smn_left) is not length(smn_right) then
            give back no
        end
        for each smn_name in smn_left
            if contains(smn_right, smn_name) is no then
                give back no
            end
        end
        give back yes
    end
    to is_shadowed_source_dir(shd_full, shd_name)
        if shd_name is not "modules" then
            give back no
        end
        set shd_parent to path.parent(shd_full)
        if shd_parent is nothing then
            set shd_parent to "."
        end
        set shd_candidate to to_text(path.join(shd_parent, "src/modules"))
        if files.exists(shd_candidate) is no then
            give back no
        end
        set shd_outer to nothing
        set shd_inner to nothing
        try
            set shd_outer to sort(path.list(shd_full))
        catch error of Error shd_problem
            set shd_outer to nothing
        end
        try
            set shd_inner to sort(path.list(shd_candidate))
        catch error of Error shd_problem
            set shd_inner to nothing
        end
        if shd_outer is nothing or shd_inner is nothing then
            give back no
        end
        give back same_names(shd_outer, shd_inner)
    end
    to walk_directory(wdr_root, wdr_options, wdr_files, wdr_errors)
        set wdr_stack to [wdr_root]
        while length(wdr_stack) > 0
            set wdr_current to wdr_stack[length(wdr_stack) - 1]
            set wdr_stack to without_last(wdr_stack)
            set wdr_names to []
            try
                set wdr_names to sort(path.list(wdr_current))
            catch error of Error wdr_problem
                set wdr_errors to push(wdr_errors, {path: wdr_current, message: wdr_problem.message})
            end
            for each wdr_name in wdr_names
                set wdr_full to to_text(path.join(wdr_current, wdr_name))
                set wdr_skip to no
                if is_hidden_name(wdr_name) is yes and wdr_options.hidden is no then
                    set wdr_skip to yes
                end
                if is_ignored_name(wdr_name, wdr_options) is yes then
                    set wdr_skip to yes
                end
                if is_excluded_path(wdr_full, wdr_name, wdr_options) is yes then
                    set wdr_skip to yes
                end
                if wdr_skip is no then
                    set wdr_child to nothing
                    try
                        set wdr_child to path.list(wdr_full)
                    catch error of Error wdr_problem
                        set wdr_child to nothing
                    end
                    if wdr_child is nothing then
                        set wdr_files to push(wdr_files, wdr_full)
                    else if is_shadowed_source_dir(wdr_full, wdr_name) is no then
                        set wdr_stack to push(wdr_stack, wdr_full)
                    end
                end
            end
        end
        give back {files: wdr_files, errors: wdr_errors}
    end
    to collect_files(clt_targets, clt_options)
        set clt_files to []
        set clt_errors to []
        for each clt_target in clt_targets
            if files.exists(clt_target) is no then
                set clt_errors to push(clt_errors, {path: clt_target, message: "no such file or directory"})
            else
                set clt_listing to nothing
                try
                    set clt_listing to path.list(clt_target)
                catch error of Error clt_problem
                    set clt_listing to nothing
                end
                if clt_listing is nothing then
                    if is_excluded_path(clt_target, path.filename(clt_target), clt_options) is no then
                        set clt_files to push(clt_files, clt_target)
                    end
                else
                    set clt_walked to walk_directory(clt_target, clt_options, clt_files, clt_errors)
                    set clt_files to clt_walked.files
                    set clt_errors to clt_walked.errors
                end
            end
        end
        give back {files: sorted_unique(clt_files), errors: clt_errors}
    end
    to language_allowed(lga_language, lga_options)
        if length(lga_options.languages) is 0 then
            give back yes
        end
        for each lga_name in lga_options.languages
            if text.lowercase(lga_name) is text.lowercase(lga_language.name) then
                give back yes
            end
        end
        give back no
    end
    to field_value(fld_record, fld_field)
        if fld_field is "files" then
            give back fld_record.files
        else if fld_field is "lines" then
            give back fld_record.lines
        else if fld_field is "code" then
            give back fld_record.code
        else if fld_field is "comments" then
            give back fld_record.comments
        else if fld_field is "blanks" then
            give back fld_record.blanks
        else if fld_field is "name" then
            give back fld_record.name
        end
        give back fld_record.code
    end
    to summarize_languages(sml_files)
        set sml_names to []
        for each sml_file in sml_files
            if contains(sml_names, sml_file.language) is no then
                set sml_names to push(sml_names, sml_file.language)
            end
        end
        set sml_result to []
        for each sml_name in sml_names
            set sml_summary to {name: sml_name, files: 0, lines: 0, code: 0, comments: 0, blanks: 0}
            for each sml_file in sml_files
                if sml_file.language is sml_name then
                    set sml_summary.files to sml_summary.files + 1
                    set sml_summary.lines to sml_summary.lines + sml_file.lines
                    set sml_summary.code to sml_summary.code + sml_file.code
                    set sml_summary.comments to sml_summary.comments + sml_file.comments
                    set sml_summary.blanks to sml_summary.blanks + sml_file.blanks
                end
            end
            set sml_result to push(sml_result, sml_summary)
        end
        give back sml_result
    end
    to total_files_impl(tfi_files)
        set tfi_total to {files: 0, lines: 0, code: 0, comments: 0, blanks: 0}
        for each tfi_file in tfi_files
            set tfi_total.files to tfi_total.files + 1
            set tfi_total.lines to tfi_total.lines + tfi_file.lines
            set tfi_total.code to tfi_total.code + tfi_file.code
            set tfi_total.comments to tfi_total.comments + tfi_file.comments
            set tfi_total.blanks to tfi_total.blanks + tfi_file.blanks
        end
        give back tfi_total
    end
    to sort_languages(srt_records, srt_field, srt_descending)
        if srt_field is "name" then
            set srt_named to sort(srt_records, "name")
            if srt_descending is yes then
                give back reverse(srt_named)
            end
            give back srt_named
        end
        set srt_ranked to []
        for each srt_record in srt_records
            set srt_value to field_value(srt_record, srt_field)
            set srt_key to srt_value
            if srt_descending is yes then
                set srt_key to 0 - srt_value
            end
            set srt_ranked to push(srt_ranked, {item: srt_record, key: srt_key, name: srt_record.name})
        end
        set srt_ranked to sort(srt_ranked, "name")
        set srt_ranked to sort(srt_ranked, "key")
        set srt_result to []
        for each srt_wrapper in srt_ranked
            set srt_result to push(srt_result, srt_wrapper.item)
        end
        give back srt_result
    end
    to build_report(bld_targets, bld_options)
        set bld_collected to collect_files(bld_targets, bld_options)
        set bld_files to []
        set bld_errors to bld_collected.errors
        for each bld_path in bld_collected.files
            set bld_language to language_for_path(bld_path)
            if bld_language is not nothing and language_allowed(bld_language, bld_options) is yes then
                set bld_counted to count_file(bld_path, bld_language)
                if bld_counted.skipped is no then
                    if bld_counted.ok is yes then
                        set bld_files to push(bld_files, bld_counted)
                    else
                        set bld_errors to push(bld_errors, {path: bld_path, message: bld_counted.message})
                    end
                end
            end
        end
        set bld_languages to sort_languages(summarize_languages(bld_files), bld_options.sort_field, bld_options.sort_desc)
        give back {files: bld_files, languages: bld_languages, totals: total_files_impl(bld_files), errors: bld_errors}
    end
    to repeat_text(rpt_value, rpt_count)
        set rpt_result to ""
        set rpt_index to 0
        while rpt_index < rpt_count
            set rpt_result to rpt_result + rpt_value
            set rpt_index to rpt_index + 1
        end
        give back rpt_result
    end
    to pad_right(pdr_value, pdr_width)
        if pdr_width <= 0 then
            give back ""
        end
        if length(pdr_value) > pdr_width then
            give back text.slice(pdr_value, 0, pdr_width)
        end
        give back text.pad(pdr_value, pdr_width, " ")
    end
    to pad_left(pdl_value, pdl_width)
        if pdl_width <= 0 then
            give back ""
        end
        set pdl_shortened to pdl_value
        if length(pdl_value) > pdl_width then
            set pdl_shortened to text.slice(pdl_value, 0, pdl_width)
        end
        give back text.align(pdl_shortened, pdl_width, "right")
    end
    to render_summary(rnd_report)
        set rnd_bar to repeat_text("=", TABLE_WIDTH)
        set rnd_thin to repeat_text("-", TABLE_WIDTH)
        set rnd_lines to []
        set rnd_lines to push(rnd_lines, rnd_bar)
        set rnd_lines to push(rnd_lines, pad_right("Language", 20) + pad_left("Files", 8) + pad_left("Lines", 10) + pad_left("Code", 10) + pad_left("Comments", 10) + pad_left("Blanks", 10))
        set rnd_lines to push(rnd_lines, rnd_bar)
        for each rnd_language in rnd_report.languages
            set rnd_lines to push(rnd_lines, pad_right(rnd_language.name, 20) + pad_left(to_text(rnd_language.files), 8) + pad_left(to_text(rnd_language.lines), 10) + pad_left(to_text(rnd_language.code), 10) + pad_left(to_text(rnd_language.comments), 10) + pad_left(to_text(rnd_language.blanks), 10))
        end
        set rnd_lines to push(rnd_lines, rnd_thin)
        set rnd_totals to rnd_report.totals
        set rnd_lines to push(rnd_lines, pad_right("Total", 20) + pad_left(to_text(rnd_totals.files), 8) + pad_left(to_text(rnd_totals.lines), 10) + pad_left(to_text(rnd_totals.code), 10) + pad_left(to_text(rnd_totals.comments), 10) + pad_left(to_text(rnd_totals.blanks), 10))
        set rnd_lines to push(rnd_lines, rnd_bar)
        give back text.join(rnd_lines, "\n")
    end
    to render_files(rnd_report)
        set rnd_bar to repeat_text("=", FILE_WIDTH)
        set rnd_thin to repeat_text("-", FILE_WIDTH)
        set rnd_lines to []
        set rnd_lines to push(rnd_lines, rnd_bar)
        set rnd_lines to push(rnd_lines, pad_right("File", 50) + pad_right("Language", 16) + pad_left("Lines", 6) + pad_left("Code", 6) + pad_left("Comments", 9) + pad_left("Blanks", 7))
        set rnd_lines to push(rnd_lines, rnd_bar)
        for each rnd_file in sort(rnd_report.files, "path")
            set rnd_lines to push(rnd_lines, pad_right(rnd_file.path, 50) + pad_right(rnd_file.language, 16) + pad_left(to_text(rnd_file.lines), 6) + pad_left(to_text(rnd_file.code), 6) + pad_left(to_text(rnd_file.comments), 9) + pad_left(to_text(rnd_file.blanks), 7))
        end
        set rnd_lines to push(rnd_lines, rnd_bar)
        give back text.join(rnd_lines, "\n")
    end
    to render_report(rnd_report, rnd_options)
        if rnd_options.files is yes and length(rnd_report.files) > 0 then
            give back render_files(rnd_report) + "\n" + render_summary(rnd_report)
        end
        give back render_summary(rnd_report)
    end
    to report_to_json(rpt_report, rpt_options)
        set rpt_languages to []
        for each rpt_language in rpt_report.languages
            set rpt_languages to push(rpt_languages, {name: rpt_language.name, files: rpt_language.files, lines: rpt_language.lines, code: rpt_language.code, comments: rpt_language.comments, blanks: rpt_language.blanks})
        end
        set rpt_totals to {files: rpt_report.totals.files, lines: rpt_report.totals.lines, code: rpt_report.totals.code, comments: rpt_report.totals.comments, blanks: rpt_report.totals.blanks}
        if rpt_options.files is yes then
            set rpt_files to []
            for each rpt_file in sort(rpt_report.files, "path")
                set rpt_files to push(rpt_files, {path: rpt_file.path, language: rpt_file.language, lines: rpt_file.lines, code: rpt_file.code, comments: rpt_file.comments, blanks: rpt_file.blanks})
            end
            give back {languages: rpt_languages, totals: rpt_totals, files: rpt_files, errors: rpt_report.errors}
        end
        give back {languages: rpt_languages, totals: rpt_totals, errors: rpt_report.errors}
    end
    to default_options()
        give back {json: no, files: no, hidden: no, use_ignore: yes, help: no, version: no, sort_field: "code", sort_desc: yes, languages: [], excludes: [], targets: []}
    end
    to is_sort_field(isf_field)
        if isf_field is "files" or isf_field is "lines" or isf_field is "code" or isf_field is "comments" or isf_field is "blanks" or isf_field is "name" then
            give back yes
        end
        give back no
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
    to split_language_list(sll_value)
        set sll_result to []
        for each sll_part in split_list(sll_value)
            set sll_clean to text.lowercase(sll_part)
            if contains(sll_result, sll_clean) is no then
                set sll_result to push(sll_result, sll_clean)
            end
        end
        give back sll_result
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
    to parse_args(par_arguments)
        set par_options to default_options()
        set par_index to 0
        while par_index < length(par_arguments)
            set par_argument to par_arguments[par_index]
            if par_argument is "--help" or par_argument is "-h" then
                set par_options.help to yes
            else if par_argument is "--version" or par_argument is "-V" then
                set par_options.version to yes
            else if par_argument is "--json" then
                set par_options.json to yes
            else if par_argument is "--files" then
                set par_options.files to yes
            else if par_argument is "--hidden" then
                set par_options.hidden to yes
            else if par_argument is "--no-ignore" then
                set par_options.use_ignore to no
            else if par_argument is "--asc" then
                set par_options.sort_desc to no
            else if par_argument is "--desc" then
                set par_options.sort_desc to yes
            else if text.starts_with(par_argument, "--sort=") then
                set par_field to text.lowercase(text.trim(text.slice(par_argument, 7, length(par_argument) - 7)))
                if is_sort_field(par_field) is yes then
                    set par_options.sort_field to par_field
                    if par_field is "name" then
                        set par_options.sort_desc to no
                    else
                        set par_options.sort_desc to yes
                    end
                end
            else if text.starts_with(par_argument, "--languages=") then
                set par_options.languages to append_list(par_options.languages, split_language_list(text.slice(par_argument, 12, length(par_argument) - 12)))
            else if par_argument is "--languages" or par_argument is "-l" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.languages to append_list(par_options.languages, split_language_list(par_arguments[par_index]))
                end
            else if text.starts_with(par_argument, "--exclude=") then
                set par_options.excludes to append_list(par_options.excludes, split_list(text.slice(par_argument, 10, length(par_argument) - 10)))
            else if par_argument is "--exclude" or par_argument is "-e" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.excludes to append_list(par_options.excludes, split_list(par_arguments[par_index]))
                end
            else if par_argument is "--" then
                set par_position to par_index + 1
                while par_position < length(par_arguments)
                    set par_options.targets to push(par_options.targets, par_arguments[par_position])
                    set par_position to par_position + 1
                end
                set par_index to length(par_arguments)
            else if text.starts_with(par_argument, "-") is no then
                set par_options.targets to push(par_options.targets, par_argument)
            end
            set par_index to par_index + 1
        end
        if length(par_options.targets) is 0 then
            set par_options.targets to ["."]
        end
        give back par_options
    end
    to help_text(hlt_marker)
        give back APP_NAME + " " + APP_VERSION + " - fast code statistics by language\n\nUsage:\n  rb run src/app-tokei.rb [options] [paths]\n\nOptions:\n  --files              show a per-file table\n  --json               print the report as JSON\n  --languages LIST     only count comma-separated languages (for example rust,python)\n  --exclude LIST       skip comma-separated file or directory names\n  --hidden             include hidden files and directories\n  --no-ignore          include default ignored directories such as node_modules and target\n  --sort FIELD         sort by files, lines, code, comments, blanks, or name\n  --asc, --desc        sort ascending or descending\n  -h, --help           show this help\n  -V, --version        show the version\n\nPaths default to the current directory. Directories are scanned recursively."
    end
    to main(mna_arguments)
        set mna_options to parse_args(mna_arguments)
        if mna_options.help is yes then
            say help_text(0)
            give back nothing
        end
        if mna_options.version is yes then
            say APP_NAME + " " + APP_VERSION
            give back nothing
        end
        set mna_report to build_report(mna_options.targets, mna_options)
        for each mna_problem in mna_report.errors
            console.error(APP_NAME + ": " + mna_problem.path + ": " + mna_problem.message)
        end
        if mna_options.json is yes then
            say json.stringify(report_to_json(mna_report, mna_options))
            give back nothing
        end
        say render_report(mna_report, mna_options)
        give back nothing
    end
    export all
end
