module Tokei
    constant APP_NAME to "app-tokei"
    constant APP_VERSION to "0.1.0"
    constant TABLE_WIDTH to 76
    constant FILE_WIDTH to 94
    constant DEFAULT_IGNORED to ["node_modules", "target", "vendor", "dist", "build", "coverage", "__pycache__", ".git", ".hg", ".svn", ".venv", "venv", ".idea", ".vscode", ".gradle", ".next", ".nuxt", "bower_components", "Pods", "DerivedData", ".tox", ".mypy_cache", ".pytest_cache", ".cache"]
    constant MAX_WALK_DEPTH to 128
    constant MAX_WALK_DIRECTORIES to 50000
    constant MAX_SHADOW_FRAMES to 4096
    constant MAX_FILE_BYTES to 8388608
    constant NUL_BYTE to bytes.text([0])
    to is_whitespace(twc_value)
        if twc_value is "" then
            give back no
        end
        if text.trim(twc_value) is "" then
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
        give back [language("Redblue", ["rb"], [], ["//", "#"], [block("/*", "*/", no)]), language("Rust", ["rs"], [], ["//"], [block("/*", "*/", yes)]), language("Python", ["py", "pyw", "pyi"], [], ["#"], []), language("JavaScript", ["js", "jsx", "mjs", "cjs"], [], ["//"], [block("/*", "*/", no)]), language("TypeScript", ["ts", "tsx", "mts", "cts"], [], ["//"], [block("/*", "*/", no)]), language("Go", ["go"], [], ["//"], [block("/*", "*/", no)]), language("C", ["c", "h"], [], ["//"], [block("/*", "*/", no)]), language("C++", ["cc", "cpp", "cxx", "c++", "hh", "hpp", "hxx", "h++"], [], ["//"], [block("/*", "*/", no)]), language("Java", ["java"], [], ["//"], [block("/*", "*/", no)]), language("C#", ["cs"], [], ["//"], [block("/*", "*/", no)]), language("Swift", ["swift"], [], ["//"], [block("/*", "*/", yes)]), language("Kotlin", ["kt", "kts"], [], ["//"], [block("/*", "*/", yes)]), language("Scala", ["scala", "sc"], [], ["//"], [block("/*", "*/", yes)]), language("Shell", ["sh", "bash", "zsh", "ksh", "fish"], [".bashrc", ".zshrc", ".profile"], ["#"], []), language("HTML", ["html", "htm", "xhtml"], [], [], [block("<!--", "-->", no)]), language("XML", ["xml", "svg", "xsl", "xslt", "plist"], [], [], [block("<!--", "-->", no)]), language("CSS", ["css"], [], [], [block("/*", "*/", no)]), language("SCSS", ["scss", "sass", "less"], [], ["//"], [block("/*", "*/", no)]), language("JSON", ["json", "jsonl", "geojson"], [], [], []), language("YAML", ["yml", "yaml"], [], ["#"], []), language("TOML", ["toml"], [], ["#"], []), language("Markdown", ["md", "markdown", "mdx"], [], [], [block("<!--", "-->", no)]), language("SQL", ["sql"], [], ["--"], [block("/*", "*/", no)]), language("PHP", ["php", "phtml"], [], ["//", "#"], [block("/*", "*/", no)]), language("Ruby", ["rake", "gemspec"], ["Gemfile", "Rakefile", "Guardfile", "Capfile"], ["#"], [block("=begin", "=end", no)]), language("Lua", ["lua"], [], ["--"], [block("--[[", "]]", no)]), language("Perl", ["pl", "pm"], [], ["#"], []), language("Haskell", ["hs", "lhs"], [], ["--"], [block("{-", "-}", yes)]), language("Elixir", ["ex", "exs"], [], ["#"], []), language("Erlang", ["erl", "hrl"], [], ["%"], []), language("Dart", ["dart"], [], ["//"], [block("/*", "*/", no)]), language("R", ["r"], [], ["#"], []), language("Dockerfile", [], ["Dockerfile", "Containerfile"], ["#"], []), language("Makefile", ["mk", "mak"], ["Makefile", "makefile", "GNUmakefile"], ["#"], []), language("Nix", ["nix"], [], ["#"], [block("/*", "*/", no)]), language("Zig", ["zig"], [], ["//"], []), language("Nim", ["nim"], [], ["#"], [block("#[", "]#", yes)]), language("Protocol Buffers", ["proto"], [], ["//"], [block("/*", "*/", no)]), language("GraphQL", ["graphql", "gql"], [], ["#"], []), language("Vue", ["vue"], [], ["//"], [block("<!--", "-->", no), block("/*", "*/", no)]), language("Svelte", ["svelte"], [], ["//"], [block("<!--", "-->", no), block("/*", "*/", no)]), language("Objective-C", ["m", "mm"], [], ["//"], [block("/*", "*/", no)]), language("Assembly", ["asm", "s"], [], [";", "#"], [block("/*", "*/", no)]), language("PowerShell", ["ps1", "psm1", "psd1"], [], ["#"], [block("<#", "#>", yes)]), language("F#", ["fs", "fsi", "fsx"], [], ["//"], [block("(*", "*)", yes)]), language("OCaml", ["ml", "mli"], [], [], [block("(*", "*)", yes)]), language("Clojure", ["clj", "cljs", "cljc", "edn"], [], [";"], []), language("Lisp", ["lisp", "el", "scm"], [], [";"], []), language("CoffeeScript", ["coffee"], [], ["#"], [block("###", "###", no)]), language("Groovy", ["groovy", "gradle"], [], ["//"], [block("/*", "*/", no)]), language("Julia", ["jl"], [], ["#"], [block("#=", "=#", yes)]), language("Crystal", ["cr"], [], ["#"], []), language("Vim Script", ["vim"], [], ["\""], []), language("HCL", ["tf", "tfvars", "hcl"], [], ["#", "//"], [block("/*", "*/", no)]), language("CMake", ["cmake"], ["CMakeLists.txt"], ["#"], []), language("INI", ["ini", "cfg", "conf"], [], [";", "#"], []), language("CSV", ["csv", "tsv"], [], [], []), language("Text", ["txt"], [], [], []), language("Solidity", ["sol"], [], ["//"], [block("/*", "*/", no)]), language("Fortran", ["f", "for", "f90", "f95", "f03", "f08"], [], ["!"], []), language("Ada", ["adb", "ads"], [], ["--"], []), language("VHDL", ["vhd", "vhdl"], [], ["--"], []), language("Verilog", ["v", "sv", "svh"], [], ["//"], [block("/*", "*/", no)]), language("TeX", ["tex", "sty", "cls"], [], ["%"], []), language("Elm", ["elm"], [], ["--"], [block("{-", "-}", yes)]), language("PureScript", ["purs"], [], ["--"], [block("{-", "-}", yes)]), language("D", ["d"], [], ["//"], [block("/*", "*/", no)]), language("WebAssembly", ["wat", "wast"], [], [";;"], [block("(;", ";)", yes)]), language("Racket", ["rkt"], [], [";"], [block("#|", "|#", yes)]), language("GDScript", ["gd"], [], ["#"], []), language("CUDA", ["cu", "cuh"], [], ["//"], [block("/*", "*/", no)]), language("GLSL", ["glsl", "vert", "frag", "geom", "comp"], [], ["//"], [block("/*", "*/", no)]), language("HLSL", ["hlsl"], [], ["//"], [block("/*", "*/", no)]), language("Vala", ["vala"], [], ["//"], [block("/*", "*/", no)]), language("Pascal", ["pas", "pp"], [], ["//"], [block("{", "}", no), block("(*", "*)", no)]), language("Prolog", ["pro"], [], ["%"], [block("/*", "*/", no)]), language("Tcl", ["tcl"], [], ["#"], []), language("Awk", ["awk"], [], ["#"], []), language("Batch", ["bat", "cmd"], [], ["REM", "rem", "::"], []), language("Cython", ["pyx", "pxd"], [], ["#"], [])]
    end
    to starts_at(sts_value, sts_index, sts_prefix)
        give back starts_at_known(sts_value, sts_index, sts_prefix, length(sts_value))
    end
    to starts_at_known(sts_value, sts_index, sts_prefix, sts_size)
        if sts_index < 0 then
            give back no
        end
        set sts_need to length(sts_prefix)
        if sts_need is 0 then
            give back no
        end
        if sts_index >= sts_size then
            give back no
        end
        if sts_size - sts_index < sts_need then
            give back no
        end
        give back text.starts_with(text.slice(sts_value, sts_index, sts_need), sts_prefix)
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
    to raw_string_open(rso_line, rso_index)
        if starts_at(rso_line, rso_index, "R\"") is yes then
            set rso_search to rso_index + 2
            while rso_search < length(rso_line)
                if text.slice(rso_line, rso_search, 1) is "(" then
                    set rso_delimiter to text.slice(rso_line, rso_index + 2, rso_search - rso_index - 2)
                    give back {close: ")" + rso_delimiter + "\"", open: rso_search - rso_index + 1, raw: yes}
                end
                set rso_search to rso_search + 1
            end
            give back nothing
        end
        set rso_cursor to rso_index
        if starts_at(rso_line, rso_index, "br\"") is yes then
            set rso_cursor to rso_index + 2
        else if starts_at(rso_line, rso_index, "bR\"") is yes then
            set rso_cursor to rso_index + 2
        else if starts_at(rso_line, rso_index, "r") is yes and length(rso_line) > rso_index + 1 then
            if text.slice(rso_line, rso_index + 1, 1) is "#" or text.slice(rso_line, rso_index + 1, 1) is "\"" then
                set rso_cursor to rso_index + 1
            else
                give back nothing
            end
        else
            give back nothing
        end
        set rso_hashes to 0
        while rso_cursor < length(rso_line) and text.slice(rso_line, rso_cursor, 1) is "#"
            set rso_hashes to rso_hashes + 1
            set rso_cursor to rso_cursor + 1
        end
        if rso_cursor >= length(rso_line) then
            give back nothing
        end
        if text.slice(rso_line, rso_cursor, 1) is not "\"" then
            give back nothing
        end
        set rso_close to "\""
        set rso_hash_index to 0
        while rso_hash_index < rso_hashes
            set rso_close to rso_close + "#"
            set rso_hash_index to rso_hash_index + 1
        end
        give back {close: rso_close, open: rso_cursor - rso_index + 1, raw: yes}
    end
    to prefixed_triple_open(pto_line, pto_index)
        if pto_index > 0 then
            if text.contains("abcdefghijklmnopqrstuvwxyz0123456789_", text.lowercase(text.slice(pto_line, pto_index - 1, 1))) is yes then
                give back nothing
            end
        end
        set pto_cursor to pto_index
        set pto_count to 0
        while pto_cursor < length(pto_line) and pto_count < 2
            set pto_ch to text.lowercase(text.slice(pto_line, pto_cursor, 1))
            if pto_ch is "r" or pto_ch is "b" or pto_ch is "u" or pto_ch is "f" then
                set pto_cursor to pto_cursor + 1
                set pto_count to pto_count + 1
            else
                set pto_count to 2
            end
        end
        if pto_cursor is pto_index then
            give back nothing
        end
        if starts_at(pto_line, pto_cursor, "\"\"\"") is yes then
            give back {close: "\"\"\"", open: pto_cursor - pto_index + 3, raw: no, multiline: yes}
        end
        if starts_at(pto_line, pto_cursor, "'''") is yes then
            give back {close: "'''", open: pto_cursor - pto_index + 3, raw: no, multiline: yes}
        end
        give back nothing
    end
    to char_literal_open(clo_line, clo_index)
        if text.slice(clo_line, clo_index, 1) is not "'" then
            give back nothing
        end
        set clo_cursor to clo_index + 1
        if clo_cursor >= length(clo_line) then
            give back nothing
        end
        if text.slice(clo_line, clo_cursor, 1) is "\\" then
            set clo_cursor to clo_cursor + 1
            if clo_cursor >= length(clo_line) then
                give back nothing
            end
            set clo_escape to text.slice(clo_line, clo_cursor, 1)
            if clo_escape is "u" and clo_cursor + 1 < length(clo_line) and text.slice(clo_line, clo_cursor + 1, 1) is "{" then
                set clo_cursor to clo_cursor + 2
                while clo_cursor < length(clo_line) and text.slice(clo_line, clo_cursor, 1) is not "}"
                    set clo_cursor to clo_cursor + 1
                end
                if clo_cursor >= length(clo_line) then
                    give back nothing
                end
                set clo_cursor to clo_cursor + 1
            else if clo_escape is "u" then
                set clo_cursor to clo_cursor + 5
            else if clo_escape is "x" then
                set clo_cursor to clo_cursor + 3
            else
                set clo_cursor to clo_cursor + 1
            end
        else
            set clo_cursor to clo_cursor + 1
        end
        if clo_cursor < length(clo_line) then
            if text.slice(clo_line, clo_cursor, 1) is "'" then
                give back {close: "'", open: 1, raw: no, multiline: no}
            end
        end
        give back nothing
    end
    to string_style(sts_language)
        set sts_name to ""
        if sts_language is not nothing then
            set sts_name to text.lowercase(sts_language.name)
        end
        set sts_single to "string"
        set sts_double to yes
        set sts_backtick to no
        set sts_triple to no
        set sts_raw to no
        if sts_name is "python" or sts_name is "cython" or sts_name is "gdscript" or sts_name is "javascript" or sts_name is "typescript" or sts_name is "coffeescript" or sts_name is "groovy" or sts_name is "rust" or sts_name is "c#" or sts_name is "kotlin" or sts_name is "scala" or sts_name is "swift" or sts_name is "dart" or sts_name is "julia" or sts_name is "elixir" then
            set sts_triple to yes
        end
        if sts_name is "rust" or sts_name is "c++" then
            set sts_raw to yes
        end
        if sts_name is "javascript" or sts_name is "typescript" or sts_name is "coffeescript" or sts_name is "groovy" or sts_name is "go" or sts_name is "perl" or sts_name is "ruby" or sts_name is "shell" then
            set sts_backtick to yes
        end
        if sts_name is "text" or sts_name is "csv" then
            set sts_single to "none"
            set sts_double to no
        else if sts_name is "html" or sts_name is "xml" or sts_name is "markdown" or sts_name is "json" then
            set sts_single to "none"
        else if sts_name is "haskell" or sts_name is "clojure" or sts_name is "lisp" or sts_name is "racket" or sts_name is "tex" or sts_name is "swift" or sts_name is "vim script" or sts_name is "webassembly" or sts_name is "batch" then
            set sts_single to "none"
        else if sts_name is "rust" or sts_name is "c" or sts_name is "c++" or sts_name is "objective-c" or sts_name is "java" or sts_name is "c#" or sts_name is "go" or sts_name is "kotlin" or sts_name is "scala" or sts_name is "d" or sts_name is "zig" or sts_name is "nim" or sts_name is "vala" or sts_name is "ocaml" or sts_name is "ada" or sts_name is "assembly" or sts_name is "cuda" or sts_name is "glsl" or sts_name is "hlsl" or sts_name is "f#" or sts_name is "vhdl" or sts_name is "julia" or sts_name is "crystal" then
            set sts_single to "char"
        end
        give back {single: sts_single, double: sts_double, backtick: sts_backtick, triple: sts_triple, raw: sts_raw}
    end
    to string_open_at(soa_line, soa_index, soa_language)
        give back string_open_at_style(soa_line, soa_index, string_style(soa_language))
    end
    to string_open_at_style(soa_line, soa_index, soa_style)
        if soa_style.triple is yes then
            set soa_prefixed to prefixed_triple_open(soa_line, soa_index)
            if soa_prefixed is not nothing then
                give back soa_prefixed
            end
            if starts_at(soa_line, soa_index, "\"\"\"") is yes then
                give back {close: "\"\"\"", open: 3, raw: no, multiline: yes}
            end
            if starts_at(soa_line, soa_index, "'''") is yes then
                give back {close: "'''", open: 3, raw: no, multiline: yes}
            end
        end
        if soa_style.raw is yes then
            set soa_raw to raw_string_open(soa_line, soa_index)
            if soa_raw is not nothing then
                set soa_raw.multiline to yes
                give back soa_raw
            end
        end
        set soa_ch to text.slice(soa_line, soa_index, 1)
        if soa_ch is "\"" and soa_style.double is yes then
            give back {close: "\"", open: 1, raw: no, multiline: no}
        end
        if soa_ch is "`" and soa_style.backtick is yes then
            give back {close: "`", open: 1, raw: no, multiline: yes}
        end
        if soa_ch is "'" then
            if soa_style.single is "string" then
                give back {close: "'", open: 1, raw: no, multiline: no}
            end
            if soa_style.single is "char" then
                give back char_literal_open(soa_line, soa_index)
            end
        end
        give back nothing
    end
    to is_word_char(iwc_char)
        if iwc_char is "" then
            give back no
        end
        give back text.contains("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_$", iwc_char)
    end
    to is_regex_keyword(rkw_word)
        for each rkw_candidate in ["return", "case", "throw", "typeof", "delete", "void", "in", "of", "new", "yield", "await", "else", "do", "instanceof"]
            if rkw_word is rkw_candidate then
                give back yes
            end
        end
        give back no
    end
    to regex_allowed_after(raa_line, raa_index)
        if raa_index <= 0 then
            give back yes
        end
        set raa_cursor to raa_index - 1
        set raa_scanning to yes
        while raa_scanning is yes and raa_cursor >= 0
            if is_whitespace(text.slice(raa_line, raa_cursor, 1)) is yes then
                set raa_cursor to raa_cursor - 1
            else
                set raa_scanning to no
            end
        end
        if raa_cursor < 0 then
            give back yes
        end
        set raa_ch to text.slice(raa_line, raa_cursor, 1)
        if text.contains("=([{,:;!&|?+-*%^~<>", raa_ch) is yes then
            give back yes
        end
        if is_word_char(raa_ch) is yes then
            set raa_start to raa_cursor
            while raa_start > 0 and is_word_char(text.slice(raa_line, raa_start - 1, 1)) is yes
                set raa_start to raa_start - 1
            end
            set raa_word to text.slice(raa_line, raa_start, raa_cursor - raa_start + 1)
            give back is_regex_keyword(raa_word)
        end
        give back no
    end
    to regex_language(rgl_language)
        if rgl_language is nothing then
            give back no
        end
        set rgl_name to text.lowercase(rgl_language.name)
        if rgl_name is "javascript" or rgl_name is "typescript" or rgl_name is "coffeescript" or rgl_name is "groovy" then
            give back yes
        end
        give back no
    end
    to add_special(as_specials, as_char)
        if as_char is not "" and contains(as_specials, as_char) is no then
            give back push(as_specials, as_char)
        end
        give back as_specials
    end
    to line_specials(lsp_language, lsp_style)
        set lsp_specials to []
        if lsp_language is not nothing then
            for each lsp_prefix in lsp_language.line_comments
                if length(lsp_prefix) > 0 then
                    set lsp_specials to add_special(lsp_specials, text.slice(lsp_prefix, 0, 1))
                end
            end
            for each lsp_block in lsp_language.block_comments
                if length(lsp_block.start) > 0 then
                    set lsp_specials to add_special(lsp_specials, text.slice(lsp_block.start, 0, 1))
                end
            end
        end
        if lsp_style.double is yes then
            set lsp_specials to add_special(lsp_specials, "\"")
        end
        if lsp_style.backtick is yes then
            set lsp_specials to add_special(lsp_specials, "`")
        end
        if lsp_style.single is not "none" then
            set lsp_specials to add_special(lsp_specials, "'")
        end
        if lsp_style.triple is yes then
            for each lsp_prefix in ["r", "R", "b", "B", "u", "U", "f", "F"]
                set lsp_specials to add_special(lsp_specials, lsp_prefix)
            end
        end
        if lsp_style.raw is yes then
            for each lsp_prefix in ["r", "R", "b", "B"]
                set lsp_specials to add_special(lsp_specials, lsp_prefix)
            end
        end
        if regex_language(lsp_language) is yes then
            set lsp_specials to add_special(lsp_specials, "/")
        end
        give back lsp_specials
    end
    to next_special_index(nsi_line, nsi_start, nsi_specials)
        set nsi_next to nothing
        set nsi_rest to text.slice(nsi_line, nsi_start, length(nsi_line) - nsi_start)
        for each nsi_special in nsi_specials
            set nsi_offset to text.index_of(nsi_rest, nsi_special)
            if nsi_offset is not nothing then
                set nsi_position to nsi_start + nsi_offset
                if nsi_next is nothing or nsi_position < nsi_next then
                    set nsi_next to nsi_position
                end
            end
        end
        give back nsi_next
    end
    to next_token_index(nti_line, nti_start, nti_tokens)
        set nti_next to nothing
        set nti_rest to text.slice(nti_line, nti_start, length(nti_line) - nti_start)
        for each nti_token in nti_tokens
            if length(nti_token) > 0 then
                set nti_offset to text.index_of(nti_rest, nti_token)
                if nti_offset is not nothing then
                    set nti_position to nti_start + nti_offset
                    if nti_next is nothing or nti_position < nti_next then
                        set nti_next to nti_position
                    end
                end
            end
        end
        give back nti_next
    end
    to regex_literal_open(rlo_line, rlo_index, rlo_language)
        give back regex_literal_open_enabled(rlo_line, rlo_index, regex_language(rlo_language))
    end
    to regex_literal_open_enabled(rlo_line, rlo_index, rlo_enabled)
        if rlo_enabled is no then
            give back nothing
        end
        if text.slice(rlo_line, rlo_index, 1) is not "/" then
            give back nothing
        end
        if starts_at(rlo_line, rlo_index, "//") is yes or starts_at(rlo_line, rlo_index, "/*") is yes then
            give back nothing
        end
        if regex_allowed_after(rlo_line, rlo_index) is no then
            give back nothing
        end
        set rlo_cursor to rlo_index + 1
        set rlo_in_class to no
        while rlo_cursor < length(rlo_line)
            set rlo_ch to text.slice(rlo_line, rlo_cursor, 1)
            if rlo_ch is "\\" then
                set rlo_cursor to rlo_cursor + 2
            else if rlo_ch is "[" then
                set rlo_in_class to yes
                set rlo_cursor to rlo_cursor + 1
            else if rlo_ch is "]" then
                set rlo_in_class to no
                set rlo_cursor to rlo_cursor + 1
            else if rlo_ch is "/" and rlo_in_class is no then
                give back {close: "/", open: rlo_cursor - rlo_index + 1}
            else
                set rlo_cursor to rlo_cursor + 1
            end
        end
        give back nothing
    end
    to scan_line(scl_line, scl_language, scl_state)
        set scl_has_code to no
        set scl_has_comment to no
        set scl_style to string_style(scl_language)
        set scl_specials to line_specials(scl_language, scl_style)
        set scl_regex_enabled to regex_language(scl_language)
        if scl_state.string is nothing then
            set scl_state.string to ""
        end
        if scl_state.escaped is nothing then
            set scl_state.escaped to no
        end
        if scl_state.raw is nothing then
            set scl_state.raw to no
        end
        if scl_state.multiline is nothing then
            set scl_state.multiline to no
        end
        set scl_size to length(scl_line)
        set scl_index to 0
        set scl_plain_run to 0
        while scl_index < scl_size
            if scl_state.block is not nothing then
                set scl_has_comment to yes
                if scl_state.block.nested is yes and starts_at_known(scl_line, scl_index, scl_state.block.start, scl_size) is yes then
                    set scl_plain_run to 0
                    set scl_state.depth to scl_state.depth + 1
                    set scl_index to scl_index + length(scl_state.block.start)
                else if starts_at_known(scl_line, scl_index, scl_state.block.finish, scl_size) is yes then
                    set scl_plain_run to 0
                    set scl_state.depth to scl_state.depth - 1
                    set scl_index to scl_index + length(scl_state.block.finish)
                    if scl_state.depth <= 0 then
                        set scl_state.block to nothing
                        set scl_state.depth to 0
                    end
                else
                    set scl_index to scl_index + 1
                    set scl_plain_run to scl_plain_run + 1
                    if scl_plain_run >= 4096 then
                        set scl_tokens to [scl_state.block.finish]
                        if scl_state.block.nested is yes then
                            set scl_tokens to [scl_state.block.start, scl_state.block.finish]
                        end
                        set scl_next to next_token_index(scl_line, scl_index, scl_tokens)
                        if scl_next is nothing then
                            set scl_index to length(scl_line)
                        else
                            set scl_index to scl_next
                        end
                        set scl_plain_run to 0
                    end
                end
            else if scl_state.string is not "" then
                set scl_has_code to yes
                set scl_close to scl_state.string
                if scl_state.raw is yes then
                    if starts_at_known(scl_line, scl_index, scl_close, scl_size) is yes then
                        set scl_plain_run to 0
                        set scl_state.string to ""
                        set scl_state.raw to no
                        set scl_state.multiline to no
                        set scl_index to scl_index + length(scl_close)
                    else
                        set scl_index to scl_index + 1
                        set scl_plain_run to scl_plain_run + 1
                        if scl_plain_run >= 4096 then
                            set scl_next to next_token_index(scl_line, scl_index, [scl_close])
                            if scl_next is nothing then
                                set scl_index to length(scl_line)
                            else
                                set scl_index to scl_next
                            end
                            set scl_plain_run to 0
                        end
                    end
                else
                    set scl_ch to text.slice(scl_line, scl_index, 1)
                    if scl_state.escaped is yes then
                        set scl_plain_run to 0
                        set scl_state.escaped to no
                        set scl_index to scl_index + 1
                    else if starts_at_known(scl_line, scl_index, scl_close, scl_size) is yes then
                        set scl_plain_run to 0
                        set scl_state.string to ""
                        set scl_state.escaped to no
                        set scl_state.multiline to no
                        set scl_index to scl_index + length(scl_close)
                    else if scl_ch is "\\" then
                        set scl_plain_run to 0
                        set scl_state.escaped to yes
                        set scl_index to scl_index + 1
                    else
                        set scl_index to scl_index + 1
                        set scl_plain_run to scl_plain_run + 1
                        if scl_plain_run >= 4096 then
                            set scl_next to next_token_index(scl_line, scl_index, [scl_close, "\\"])
                            if scl_next is nothing then
                                set scl_index to length(scl_line)
                            else
                                set scl_index to scl_next
                            end
                            set scl_plain_run to 0
                        end
                    end
                end
            else
                set scl_ch to text.slice(scl_line, scl_index, 1)
                if contains(scl_specials, scl_ch) is no then
                    if is_whitespace(scl_ch) is no then
                        set scl_has_code to yes
                    end
                    set scl_index to scl_index + 1
                    set scl_plain_run to scl_plain_run + 1
                    if scl_plain_run >= 4096 then
                        set scl_next to next_special_index(scl_line, scl_index, scl_specials)
                        if scl_next is nothing then
                            set scl_tail to text.slice(scl_line, scl_index, length(scl_line) - scl_index)
                            if text.trim(scl_tail) is not "" then
                                set scl_has_code to yes
                            end
                            set scl_index to length(scl_line)
                        else
                            set scl_tail to text.slice(scl_line, scl_index, scl_next - scl_index)
                            if text.trim(scl_tail) is not "" then
                                set scl_has_code to yes
                            end
                            set scl_index to scl_next
                        end
                        set scl_plain_run to 0
                    end
                else
                    set scl_plain_run to 0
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
                        set scl_regex to regex_literal_open_enabled(scl_line, scl_index, scl_regex_enabled)
                        if scl_regex is not nothing then
                            set scl_has_code to yes
                            set scl_index to scl_index + scl_regex.open
                        else
                            set scl_open to string_open_at_style(scl_line, scl_index, scl_style)
                            if scl_open is not nothing then
                                set scl_state.string to scl_open.close
                                set scl_state.raw to scl_open.raw
                                set scl_state.multiline to scl_open.multiline
                                set scl_state.escaped to no
                                set scl_has_code to yes
                                set scl_index to scl_index + scl_open.open
                            else
                                if is_whitespace(scl_ch) is yes then
                                    set scl_index to scl_index + 1
                                else
                                    set scl_has_code to yes
                                    set scl_index to scl_index + 1
                                end
                            end
                        end
                    end
                end
            end
        end
        if scl_state.string is not "" and scl_state.multiline is not yes and scl_state.escaped is not yes then
            set scl_state.string to ""
            set scl_state.raw to no
            set scl_state.multiline to no
            set scl_state.escaped to no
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
    to normalize_newlines(nnl_value)
        set nnl_value to text.replace(nnl_value, "\r\n", "\n")
        set nnl_value to text.replace(nnl_value, "\r", "\n")
        give back nnl_value
    end
    to source_lines(src_source)
        set src_source to normalize_newlines(strip_bom(src_source))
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
        set cnt_state to {block: nothing, depth: 0, string: "", escaped: no, raw: no, multiline: no}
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
    to language_aliases()
        give back [{alias: "csharp", name: "C#"}, {alias: "cplusplus", name: "C++"}, {alias: "cpp", name: "C++"}, {alias: "objc", name: "Objective-C"}, {alias: "objectivec", name: "Objective-C"}, {alias: "golang", name: "Go"}, {alias: "fsharp", name: "F#"}, {alias: "protobuf", name: "Protocol Buffers"}, {alias: "proto3", name: "Protocol Buffers"}, {alias: "shellscript", name: "Shell"}, {alias: "docker", name: "Dockerfile"}, {alias: "make", name: "Makefile"}, {alias: "vimscript", name: "Vim Script"}, {alias: "scheme", name: "Lisp"}, {alias: "wasm", name: "WebAssembly"}]
    end
    to language_matches(lgm_language, lgm_filter)
        if lgm_language is nothing then
            give back no
        end
        set lgm_wanted to text.lowercase(text.trim(to_text(lgm_filter)))
        if lgm_wanted is "" then
            give back no
        end
        if text.lowercase(lgm_language.name) is lgm_wanted then
            give back yes
        end
        for each lgm_extension in lgm_language.extensions
            if text.lowercase(lgm_extension) is lgm_wanted then
                give back yes
            end
        end
        for each lgm_alias in language_aliases()
            if lgm_alias.alias is lgm_wanted and text.lowercase(lgm_alias.name) is text.lowercase(lgm_language.name) then
                give back yes
            end
        end
        give back no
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
        if lff_filename is nothing then
            give back nothing
        end
        set lff_wanted to text.lowercase(to_text(lff_filename))
        for each lff_language in language_definitions()
            for each lff_candidate in lff_language.filenames
                if text.lowercase(lff_candidate) is lff_wanted then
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
    to exceeds_read_limit(exl_source, exl_limit)
        if exl_limit <= 0 then
            give back no
        end
        give back length(bytes.from_text(exl_source)) > exl_limit
    end
    to max_file_bytes(mfb_marker)
        give back MAX_FILE_BYTES
    end
    to count_file(cnf_path, cnf_language)
        set cnf_source to ""
        try
            set cnf_source to files.read(cnf_path)
        catch error of Error cnf_problem
            give back {ok: no, skipped: no, path: cnf_path, language: cnf_language.name, lines: 0, code: 0, comments: 0, blanks: 0, message: "cannot read " + cnf_path + ": " + cnf_problem.message}
        end
        if exceeds_read_limit(cnf_source, MAX_FILE_BYTES) is yes then
            give back {ok: no, skipped: no, path: cnf_path, language: cnf_language.name, lines: 0, code: 0, comments: 0, blanks: 0, message: "file exceeds " + to_text(MAX_FILE_BYTES) + " byte read limit; streaming unavailable"}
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
    to text_compare(tcp_left, tcp_right)
        if tcp_left is tcp_right then
            give back 0
        end
        set tcp_pair to sort([tcp_left, tcp_right])
        if tcp_pair[0] is tcp_left then
            give back -1
        end
        give back 1
    end
    to sorted_insert_index(sii_values, sii_target)
        set sii_low to 0
        set sii_high to length(sii_values)
        while sii_low < sii_high
            set sii_mid to math.floor((sii_low + sii_high) / 2)
            if text_compare(sii_values[sii_mid], sii_target) < 0 then
                set sii_low to sii_mid + 1
            else
                set sii_high to sii_mid
            end
        end
        give back sii_low
    end
    to sorted_contains(scr_values, scr_target)
        set scr_index to sorted_insert_index(scr_values, scr_target)
        if scr_index < length(scr_values) then
            if scr_values[scr_index] is scr_target then
                give back yes
            end
        end
        give back no
    end
    to sorted_add(sad_values, sad_target)
        set sad_index to sorted_insert_index(sad_values, sad_target)
        if sad_index < length(sad_values) then
            if sad_values[sad_index] is sad_target then
                give back sad_values
            end
        end
        set sad_result to []
        set sad_cursor to 0
        set sad_inserted to no
        while sad_cursor < length(sad_values)
            if sad_inserted is no and sad_cursor is sad_index then
                set sad_result to push(sad_result, sad_target)
                set sad_inserted to yes
            end
            set sad_result to push(sad_result, sad_values[sad_cursor])
            set sad_cursor to sad_cursor + 1
        end
        if sad_inserted is no then
            set sad_result to push(sad_result, sad_target)
        end
        give back sad_result
    end
    to split_buffer(sb_value)
        if sb_value is "" then
            give back []
        end
        if text.ends_with(sb_value, NUL_BYTE) is yes then
            set sb_value to text.slice(sb_value, 0, length(sb_value) - 1)
        end
        if sb_value is "" then
            give back []
        end
        give back text.split(sb_value, NUL_BYTE)
    end
    to dedup_pair(ddp_entry)
        give back {key: to_text(path.resolve(ddp_entry[1])), path: ddp_entry[1], order: ddp_entry[0]}
    end
    to sorted_unique(sun_values)
        set sun_sorted to sort(sun_values)
        set sun_text to ""
        set sun_last to nothing
        for each sun_value in sun_sorted
            if sun_last is nothing or sun_value is not sun_last then
                set sun_text to sun_text + sun_value + NUL_BYTE
                set sun_last to sun_value
            end
        end
        give back split_buffer(sun_text)
    end
    to deduplicate_files(ddf_paths)
        set ddf_ordered to sort(ddf_paths)
        set ddf_pairs to map(enumerate(ddf_ordered), dedup_pair)
        set ddf_pairs to sort(ddf_pairs, "order")
        set ddf_pairs to sort(ddf_pairs, "key")
        set ddf_text to ""
        set ddf_last to nothing
        for each ddf_pair in ddf_pairs
            if ddf_last is nothing or ddf_pair.key is not ddf_last then
                set ddf_text to ddf_text + ddf_pair.path + NUL_BYTE
                set ddf_last to ddf_pair.key
            end
        end
        give back sort(split_buffer(ddf_text))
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
    to same_entry_with_limit(sme_left, sme_right, sme_depth, sme_budget, sme_limit)
        if sme_depth > 16 then
            give back no
        end
        if sme_budget.remaining <= 0 then
            give back no
        end
        set sme_budget.remaining to sme_budget.remaining - 1
        set sme_left_names to nothing
        set sme_right_names to nothing
        try
            set sme_left_names to sort(path.list(sme_left))
        catch error of Error sme_problem
            set sme_left_names to nothing
        end
        try
            set sme_right_names to sort(path.list(sme_right))
        catch error of Error sme_problem
            set sme_right_names to nothing
        end
        if sme_left_names is nothing and sme_right_names is nothing then
            set sme_left_text to nothing
            set sme_right_text to nothing
            try
                set sme_left_text to files.read(sme_left)
            catch error of Error sme_problem
                set sme_left_text to nothing
            end
            if sme_left_text is not nothing and exceeds_read_limit(sme_left_text, sme_limit) is yes then
                give back no
            end
            try
                set sme_right_text to files.read(sme_right)
            catch error of Error sme_problem
                set sme_right_text to nothing
            end
            if sme_right_text is not nothing and exceeds_read_limit(sme_right_text, sme_limit) is yes then
                give back no
            end
            if sme_left_text is nothing or sme_right_text is nothing then
                give back no
            end
            give back sme_left_text is sme_right_text
        end
        if sme_left_names is nothing or sme_right_names is nothing then
            give back no
        end
        if same_names(sme_left_names, sme_right_names) is no then
            give back no
        end
        for each sme_name in sme_left_names
            set sme_left_child to to_text(path.join(sme_left, sme_name))
            set sme_right_child to to_text(path.join(sme_right, sme_name))
            if same_entry_with_limit(sme_left_child, sme_right_child, sme_depth + 1, sme_budget, sme_limit) is no then
                give back no
            end
        end
        give back yes
    end
    to same_entry(sme_left, sme_right, sme_depth)
        give back same_entry_with_limit(sme_left, sme_right, sme_depth, {remaining: MAX_SHADOW_FRAMES}, MAX_FILE_BYTES)
    end
    to same_entry_budget(sme_left, sme_right, sme_depth, sme_budget)
        give back same_entry_with_limit(sme_left, sme_right, sme_depth, sme_budget, MAX_FILE_BYTES)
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
        give back same_entry(shd_full, shd_candidate, 0)
    end
    to cycle_identity(cid_left, cid_right, cid_depth, cid_budget)
        if cid_budget.remaining <= 0 then
            give back {same: no, decided: yes}
        end
        if cid_depth > MAX_WALK_DEPTH then
            give back {same: yes, decided: no}
        end
        set cid_budget.remaining to cid_budget.remaining - 1
        set cid_left_names to nothing
        set cid_right_names to nothing
        set cid_left_problem to ""
        set cid_right_problem to ""
        try
            set cid_left_names to sort(path.list(cid_left))
        catch error of Error cid_problem
            set cid_left_problem to cid_problem.message
            set cid_left_names to nothing
        end
        try
            set cid_right_names to sort(path.list(cid_right))
        catch error of Error cid_problem
            set cid_right_problem to cid_problem.message
            set cid_right_names to nothing
        end
        set cid_left_loop to text.contains(cid_left_problem, "Too many levels of symbolic links")
        set cid_right_loop to text.contains(cid_right_problem, "Too many levels of symbolic links")
        if cid_left_loop is yes and cid_right_loop is yes then
            give back {same: yes, decided: no}
        end
        if cid_left_loop is yes and cid_right_names is not nothing then
            give back {same: yes, decided: no}
        end
        if cid_right_loop is yes and cid_left_names is not nothing then
            give back {same: yes, decided: no}
        end
        if cid_left_names is nothing and cid_right_names is nothing then
            set cid_left_text to nothing
            set cid_right_text to nothing
            try
                set cid_left_text to files.read(cid_left)
            catch error of Error cid_problem
                set cid_left_text to nothing
            end
            try
                set cid_right_text to files.read(cid_right)
            catch error of Error cid_problem
                set cid_right_text to nothing
            end
            if cid_left_text is nothing and cid_right_text is nothing then
                give back {same: yes, decided: no}
            end
            if cid_left_text is nothing or cid_right_text is nothing then
                give back {same: no, decided: yes}
            end
            if exceeds_read_limit(cid_left_text, MAX_FILE_BYTES) is yes or exceeds_read_limit(cid_right_text, MAX_FILE_BYTES) is yes then
                give back {same: no, decided: yes}
            end
            if cid_left_text is cid_right_text then
                give back {same: yes, decided: yes}
            end
            give back {same: no, decided: yes}
        end
        if cid_left_names is nothing or cid_right_names is nothing then
            give back {same: no, decided: yes}
        end
        if same_names(cid_left_names, cid_right_names) is no then
            give back {same: no, decided: yes}
        end
        set cid_undecided to no
        for each cid_name in cid_left_names
            set cid_left_child to to_text(path.join(cid_left, cid_name))
            set cid_right_child to to_text(path.join(cid_right, cid_name))
            set cid_child to cycle_identity(cid_left_child, cid_right_child, cid_depth + 1, cid_budget)
            if cid_child.same is no then
                give back {same: no, decided: yes}
            end
            if cid_child.decided is no then
                set cid_undecided to yes
            end
        end
        if cid_undecided is yes then
            give back {same: yes, decided: no}
        end
        give back {same: yes, decided: yes}
    end
    to even_index(ein_pair)
        give back ein_pair[0] % 2 is 0
    end
    to odd_index(oin_pair)
        give back oin_pair[0] % 2 is 1
    end
    to pair_second(psc_pair)
        give back psc_pair[1]
    end
    to error_record(erc_pair)
        give back {path: erc_pair[0], message: erc_pair[1]}
    end
    to build_error_records(ber_text)
        set ber_fields to split_buffer(ber_text)
        if length(ber_fields) is 0 then
            give back []
        end
        set ber_indexed to enumerate(ber_fields)
        set ber_paths to map(filter(ber_indexed, even_index), pair_second)
        set ber_messages to map(filter(ber_indexed, odd_index), pair_second)
        give back map(zip(ber_paths, ber_messages), error_record)
    end
    to walk_directory_budget(wdr_root, wdr_options, wdr_files, wdr_errors, wdr_limit)
        set wdr_stack to collections.deque([{path: wdr_root, depth: 0, ancestors: [], signatures: []}])
        set wdr_visited to 0
        set wdr_file_text to ""
        if length(wdr_files) > 0 then
            set wdr_file_text to text.join(wdr_files, NUL_BYTE) + NUL_BYTE
        end
        set wdr_error_text to ""
        for each wdr_initial_error in wdr_errors
            set wdr_error_text to wdr_error_text + wdr_initial_error.path + NUL_BYTE + wdr_initial_error.message + NUL_BYTE
        end
        while length(wdr_stack) > 0
            if wdr_visited >= wdr_limit then
                set wdr_error_text to wdr_error_text + wdr_root + NUL_BYTE + "maximum directory budget reached" + NUL_BYTE
                give back {files: split_buffer(wdr_file_text), errors: build_error_records(wdr_error_text)}
            end
            set wdr_visited to wdr_visited + 1
            set wdr_popped to collections.pop_right(wdr_stack)
            set wdr_frame to wdr_popped.value
            set wdr_stack to wdr_popped.deque
            set wdr_current to wdr_frame.path
            set wdr_names to []
            try
                set wdr_names to sort(path.list(wdr_current))
            catch error of Error wdr_problem
                set wdr_error_text to wdr_error_text + wdr_current + NUL_BYTE + wdr_problem.message + NUL_BYTE
            end
            set wdr_signature to text.join(wdr_names, NUL_BYTE)
            set wdr_next_ancestors to push(wdr_frame.ancestors, to_text(path.resolve(wdr_current)))
            set wdr_child_signatures to push(wdr_frame.signatures, wdr_signature)
            set wdr_cycle to no
            if length(wdr_names) > 0 then
                set wdr_match to 0
                while wdr_match < length(wdr_frame.signatures)
                    if wdr_frame.signatures[wdr_match] is wdr_signature then
                        set wdr_identity to cycle_identity(wdr_current, wdr_frame.ancestors[wdr_match], 0, {remaining: MAX_SHADOW_FRAMES})
                        if wdr_identity.same is yes then
                            set wdr_cycle to yes
                        end
                    end
                    set wdr_match to wdr_match + 1
                end
            end
            if wdr_cycle is yes then
                set wdr_error_text to wdr_error_text + wdr_current + NUL_BYTE + "directory cycle detected" + NUL_BYTE
            else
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
                            set wdr_file_text to wdr_file_text + wdr_full + NUL_BYTE
                        else
                            set wdr_resolved to to_text(path.resolve(wdr_full))
                            if contains(wdr_frame.ancestors, wdr_resolved) is yes then
                                set wdr_error_text to wdr_error_text + wdr_full + NUL_BYTE + "directory cycle detected" + NUL_BYTE
                            else if is_shadowed_source_dir(wdr_full, wdr_name) is no then
                                if wdr_frame.depth >= MAX_WALK_DEPTH then
                                    set wdr_error_text to wdr_error_text + wdr_full + NUL_BYTE + "maximum walk depth reached" + NUL_BYTE
                                else
                                    set wdr_stack to collections.push_right(wdr_stack, {path: wdr_full, depth: wdr_frame.depth + 1, ancestors: wdr_next_ancestors, signatures: wdr_child_signatures})
                                end
                            end
                        end
                    end
                end
            end
        end
        give back {files: split_buffer(wdr_file_text), errors: build_error_records(wdr_error_text)}
    end
    to walk_directory(wdr_root, wdr_options, wdr_files, wdr_errors)
        give back walk_directory_budget(wdr_root, wdr_options, wdr_files, wdr_errors, MAX_WALK_DIRECTORIES)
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
        give back {files: deduplicate_files(clt_files), errors: clt_errors}
    end
    to language_allowed(lga_language, lga_options)
        if length(lga_options.languages) is 0 then
            give back yes
        end
        for each lga_name in lga_options.languages
            if language_matches(lga_language, lga_name) is yes then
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
        give back text.align(to_text(pdl_value), pdl_width, "right")
    end
    to widest_number(wdn_records, wdn_field, wdn_min)
        set wdn_widest to 0
        for each wdn_record in wdn_records
            set wdn_size to length(to_text(field_value(wdn_record, wdn_field)))
            if wdn_size > wdn_widest then
                set wdn_widest to wdn_size
            end
        end
        if wdn_widest >= wdn_min then
            give back wdn_widest + 1
        end
        give back wdn_min
    end
    to codepoint_of(cpo_bytes)
        if is_list(cpo_bytes) is no then
            give back 0
        end
        set cpo_count to length(cpo_bytes)
        if cpo_count <= 0 then
            give back 0
        end
        if cpo_count is 1 then
            give back cpo_bytes[0]
        end
        if cpo_count is 2 then
            give back cpo_bytes[0] % 32 * 64 + cpo_bytes[1] % 64
        end
        if cpo_count is 3 then
            give back cpo_bytes[0] % 16 * 4096 + cpo_bytes[1] % 64 * 64 + cpo_bytes[2] % 64
        end
        if cpo_count is 4 then
            give back cpo_bytes[0] % 8 * 262144 + cpo_bytes[1] % 64 * 4096 + cpo_bytes[2] % 64 * 64 + cpo_bytes[3] % 64
        end
        give back 0
    end
    to is_unsafe_codepoint(iuc_code)
        if is_number(iuc_code) is no then
            give back yes
        end
        set iuc_code to math.floor(iuc_code)
        if iuc_code < 32 then
            give back yes
        end
        if iuc_code is 127 then
            give back yes
        end
        if iuc_code >= 128 and iuc_code <= 159 then
            give back yes
        end
        if iuc_code is 173 then
            give back yes
        end
        if iuc_code >= 1536 and iuc_code <= 1541 then
            give back yes
        end
        if iuc_code is 1564 then
            give back yes
        end
        if iuc_code is 1757 then
            give back yes
        end
        if iuc_code is 1807 then
            give back yes
        end
        if iuc_code >= 2192 and iuc_code <= 2193 then
            give back yes
        end
        if iuc_code is 2274 then
            give back yes
        end
        if iuc_code >= 6155 and iuc_code <= 6158 then
            give back yes
        end
        if iuc_code >= 8203 and iuc_code <= 8207 then
            give back yes
        end
        if iuc_code >= 8232 and iuc_code <= 8238 then
            give back yes
        end
        if iuc_code >= 8288 and iuc_code <= 8292 then
            give back yes
        end
        if iuc_code >= 8294 and iuc_code <= 8303 then
            give back yes
        end
        if iuc_code is 65279 then
            give back yes
        end
        if iuc_code >= 65529 and iuc_code <= 65531 then
            give back yes
        end
        if iuc_code is 69821 or iuc_code is 69837 then
            give back yes
        end
        if iuc_code >= 78896 and iuc_code <= 78911 then
            give back yes
        end
        if iuc_code >= 113824 and iuc_code <= 113827 then
            give back yes
        end
        if iuc_code >= 119155 and iuc_code <= 119162 then
            give back yes
        end
        if iuc_code is 917505 then
            give back yes
        end
        if iuc_code >= 917536 and iuc_code <= 917631 then
            give back yes
        end
        give back no
    end
    to sanitize_display(snd_value, snd_max)
        set snd_value to to_text(snd_value)
        set snd_out to ""
        set snd_index to 0
        while snd_index < length(snd_value)
            set snd_char to text.slice(snd_value, snd_index, 1)
            if is_unsafe_codepoint(codepoint_of(bytes.from_text(snd_char))) is yes then
                set snd_out to snd_out + "?"
            else
                set snd_out to snd_out + snd_char
            end
            set snd_index to snd_index + 1
        end
        if snd_max > 0 then
            if length(snd_out) > snd_max then
                set snd_out to text.slice(snd_out, 0, snd_max)
            end
        end
        give back snd_out
    end
    to render_summary(rnd_report)
        set rnd_records to []
        for each rnd_language in rnd_report.languages
            set rnd_records to push(rnd_records, rnd_language)
        end
        set rnd_records to push(rnd_records, rnd_report.totals)
        set rnd_files_width to widest_number(rnd_records, "files", 8)
        set rnd_lines_width to widest_number(rnd_records, "lines", 10)
        set rnd_code_width to widest_number(rnd_records, "code", 10)
        set rnd_comments_width to widest_number(rnd_records, "comments", 10)
        set rnd_blanks_width to widest_number(rnd_records, "blanks", 10)
        set rnd_width to TABLE_WIDTH
        set rnd_needed to 20 + rnd_files_width + rnd_lines_width + rnd_code_width + rnd_comments_width + rnd_blanks_width
        if rnd_needed > rnd_width then
            set rnd_width to rnd_needed
        end
        set rnd_bar to repeat_text("=", rnd_width)
        set rnd_thin to repeat_text("-", rnd_width)
        set rnd_lines to []
        set rnd_lines to push(rnd_lines, rnd_bar)
        set rnd_lines to push(rnd_lines, pad_right("Language", 20) + pad_left("Files", rnd_files_width) + pad_left("Lines", rnd_lines_width) + pad_left("Code", rnd_code_width) + pad_left("Comments", rnd_comments_width) + pad_left("Blanks", rnd_blanks_width))
        set rnd_lines to push(rnd_lines, rnd_bar)
        for each rnd_language in rnd_report.languages
            set rnd_lines to push(rnd_lines, pad_right(rnd_language.name, 20) + pad_left(to_text(rnd_language.files), rnd_files_width) + pad_left(to_text(rnd_language.lines), rnd_lines_width) + pad_left(to_text(rnd_language.code), rnd_code_width) + pad_left(to_text(rnd_language.comments), rnd_comments_width) + pad_left(to_text(rnd_language.blanks), rnd_blanks_width))
        end
        set rnd_lines to push(rnd_lines, rnd_thin)
        set rnd_totals to rnd_report.totals
        set rnd_lines to push(rnd_lines, pad_right("Total", 20) + pad_left(to_text(rnd_totals.files), rnd_files_width) + pad_left(to_text(rnd_totals.lines), rnd_lines_width) + pad_left(to_text(rnd_totals.code), rnd_code_width) + pad_left(to_text(rnd_totals.comments), rnd_comments_width) + pad_left(to_text(rnd_totals.blanks), rnd_blanks_width))
        set rnd_lines to push(rnd_lines, rnd_bar)
        give back text.join(rnd_lines, "\n")
    end
    to render_files(rnd_report)
        set rnd_lines_width to widest_number(rnd_report.files, "lines", 6)
        set rnd_code_width to widest_number(rnd_report.files, "code", 6)
        set rnd_comments_width to widest_number(rnd_report.files, "comments", 9)
        set rnd_blanks_width to widest_number(rnd_report.files, "blanks", 7)
        set rnd_width to FILE_WIDTH
        set rnd_needed to 50 + 16 + rnd_lines_width + rnd_code_width + rnd_comments_width + rnd_blanks_width
        if rnd_needed > rnd_width then
            set rnd_width to rnd_needed
        end
        set rnd_bar to repeat_text("=", rnd_width)
        set rnd_thin to repeat_text("-", rnd_width)
        set rnd_lines to []
        set rnd_lines to push(rnd_lines, rnd_bar)
        set rnd_lines to push(rnd_lines, pad_right("File", 50) + pad_right("Language", 16) + pad_left("Lines", rnd_lines_width) + pad_left("Code", rnd_code_width) + pad_left("Comments", rnd_comments_width) + pad_left("Blanks", rnd_blanks_width))
        set rnd_lines to push(rnd_lines, rnd_bar)
        for each rnd_file in sort(rnd_report.files, "path")
            set rnd_lines to push(rnd_lines, pad_right(sanitize_display(rnd_file.path, 0), 50) + pad_right(rnd_file.language, 16) + pad_left(to_text(rnd_file.lines), rnd_lines_width) + pad_left(to_text(rnd_file.code), rnd_code_width) + pad_left(to_text(rnd_file.comments), rnd_comments_width) + pad_left(to_text(rnd_file.blanks), rnd_blanks_width))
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
    to sanitize_errors(ser_errors)
        set ser_result to []
        for each ser_error in ser_errors
            set ser_result to push(ser_result, {path: sanitize_display(ser_error.path, 0), message: sanitize_display(ser_error.message, 0)})
        end
        give back ser_result
    end
    to report_to_json(rpt_report, rpt_options)
        set rpt_languages to []
        for each rpt_language in rpt_report.languages
            set rpt_languages to push(rpt_languages, {name: rpt_language.name, files: rpt_language.files, lines: rpt_language.lines, code: rpt_language.code, comments: rpt_language.comments, blanks: rpt_language.blanks})
        end
        set rpt_totals to {files: rpt_report.totals.files, lines: rpt_report.totals.lines, code: rpt_report.totals.code, comments: rpt_report.totals.comments, blanks: rpt_report.totals.blanks}
        set rpt_errors to sanitize_errors(rpt_report.errors)
        if rpt_options.files is yes then
            set rpt_files to []
            for each rpt_file in sort(rpt_report.files, "path")
                set rpt_files to push(rpt_files, {path: sanitize_display(rpt_file.path, 0), language: rpt_file.language, lines: rpt_file.lines, code: rpt_file.code, comments: rpt_file.comments, blanks: rpt_file.blanks})
            end
            give back {languages: rpt_languages, totals: rpt_totals, files: rpt_files, errors: rpt_errors}
        end
        give back {languages: rpt_languages, totals: rpt_totals, errors: rpt_errors}
    end
    to default_options()
        give back {json: no, files: no, hidden: no, use_ignore: yes, help: no, version: no, sort_field: "code", sort_desc: yes, languages: [], excludes: [], targets: [], errors: []}
    end
    to is_sort_field(isf_field)
        if isf_field is "files" or isf_field is "lines" or isf_field is "code" or isf_field is "comments" or isf_field is "blanks" or isf_field is "name" then
            give back yes
        end
        give back no
    end
    to apply_sort_field(asf_options, asf_field)
        set asf_clean to text.lowercase(text.trim(asf_field))
        if is_sort_field(asf_clean) is yes then
            set asf_options.sort_field to asf_clean
            if asf_clean is "name" then
                set asf_options.sort_desc to no
            else
                set asf_options.sort_desc to yes
            end
        else
            set asf_options.errors to push(asf_options.errors, "unknown sort field: " + asf_clean + " (expected files, lines, code, comments, blanks, or name)")
        end
        give back asf_options
    end
    to apply_output_format(aof_options, aof_value)
        set aof_clean to text.lowercase(text.trim(aof_value))
        if aof_clean is "json" then
            set aof_options.json to yes
        else if aof_clean is "text" or aof_clean is "table" or aof_clean is "plain" then
            set aof_options.json to no
        else
            set aof_options.errors to push(aof_options.errors, "unknown output format: " + aof_clean + " (expected text or json)")
        end
        give back aof_options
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
            else if par_argument is "--version" or par_argument is "-V" or par_argument is "-v" then
                set par_options.version to yes
            else if par_argument is "--json" or par_argument is "-j" then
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
            else if par_argument is "--sort" or par_argument is "--sort-by" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options to apply_sort_field(par_options, par_arguments[par_index])
                else
                    set par_options.errors to push(par_options.errors, par_argument + " requires a sort field")
                end
            else if text.starts_with(par_argument, "--sort=") then
                set par_options to apply_sort_field(par_options, text.slice(par_argument, 7, length(par_argument) - 7))
            else if text.starts_with(par_argument, "--sort-by=") then
                set par_options to apply_sort_field(par_options, text.slice(par_argument, 10, length(par_argument) - 10))
            else if text.starts_with(par_argument, "--output=") then
                set par_options to apply_output_format(par_options, text.slice(par_argument, 9, length(par_argument) - 9))
            else if par_argument is "--output" or par_argument is "-o" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options to apply_output_format(par_options, par_arguments[par_index])
                else
                    set par_options.errors to push(par_options.errors, par_argument + " requires a format")
                end
            else if text.starts_with(par_argument, "--languages=") then
                set par_options.languages to append_list(par_options.languages, split_language_list(text.slice(par_argument, 12, length(par_argument) - 12)))
            else if par_argument is "--languages" or par_argument is "-l" or par_argument is "--type" or par_argument is "-t" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.languages to append_list(par_options.languages, split_language_list(par_arguments[par_index]))
                else
                    set par_options.errors to push(par_options.errors, par_argument + " requires a language list")
                end
            else if text.starts_with(par_argument, "--exclude=") then
                set par_options.excludes to append_list(par_options.excludes, split_list(text.slice(par_argument, 10, length(par_argument) - 10)))
            else if par_argument is "--exclude" or par_argument is "-e" then
                if par_index + 1 < length(par_arguments) then
                    set par_index to par_index + 1
                    set par_options.excludes to append_list(par_options.excludes, split_list(par_arguments[par_index]))
                else
                    set par_options.errors to push(par_options.errors, par_argument + " requires an exclude list")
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
            else
                set par_options.errors to push(par_options.errors, "unknown option: " + par_argument)
            end
            set par_index to par_index + 1
        end
        if length(par_options.targets) is 0 then
            set par_options.targets to ["."]
        end
        give back par_options
    end
    to version_text(vtx_marker)
        give back APP_NAME + " " + APP_VERSION
    end
    to help_text(hlt_marker)
        give back APP_NAME + " " + APP_VERSION + " - fast code statistics by language\n\nUsage:\n  rb run src/app-tokei.rb [options] [paths]\n\nOptions:\n  --files              show a per-file table\n  -j, --json           print the report as JSON\n  -o, --output FORMAT  select text or json output (--output=json also works)\n  -l, --languages LIST only count comma-separated languages (for example rust,python)\n  -t, --type LIST      alias for --languages\n  -e, --exclude LIST   skip comma-separated file or directory names\n  --hidden             include hidden files and directories\n  --no-ignore          include default ignored directories such as node_modules and target\n  --sort FIELD         sort by files, lines, code, comments, blanks, or name\n  --sort-by FIELD      alias for --sort\n  --asc, --desc        sort ascending or descending\n  -h, --help           show this help\n  -V, -v, --version    show the version\n\nPaths default to the current directory. Directories are scanned recursively."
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
            give back {ok: yes, output: help_text(0), report: nothing, errors: [], options: rc_options, help: yes, version: no, message: ""}
        end
        if rc_options.version is yes then
            give back {ok: yes, output: version_text(0), report: nothing, errors: [], options: rc_options, help: no, version: yes, message: ""}
        end
        if length(rc_options.errors) > 0 then
            give back {ok: no, output: "", report: nothing, errors: option_error_records(rc_options.errors), options: rc_options, help: no, version: no, message: text.join(rc_options.errors, "; ")}
        end
        set rc_report to build_report(rc_options.targets, rc_options)
        set rc_output to ""
        if rc_options.json is yes then
            set rc_output to json.stringify(report_to_json(rc_report, rc_options))
        else
            set rc_output to render_report(rc_report, rc_options)
        end
        set rc_ok to yes
        if length(rc_report.errors) > 0 then
            set rc_ok to no
        end
        give back {ok: rc_ok, output: rc_output, report: rc_report, errors: rc_report.errors, options: rc_options, help: no, version: no, message: ""}
    end
    to main(mna_arguments)
        set mna_result to run_command(mna_arguments)
        for each mna_problem in mna_result.errors
            if is_record(mna_problem) then
                console.error(APP_NAME + ": " + sanitize_display(mna_problem.path, 0) + ": " + sanitize_display(mna_problem.message, 0))
            else
                console.error(APP_NAME + ": " + sanitize_display(mna_problem, 0))
            end
        end
        if mna_result.output is not "" then
            say mna_result.output
        end
        give back mna_result
    end
    export all
end
