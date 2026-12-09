import MarkdownInline
import MarkdownParser
import MarkdownHtml
import MarkdownEditor
import MarkdownStore

module MarkdownIde

    to safe_slice(f0_value, f0_start, f0_count)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f0_total to length(f0_value)
        set f0_safe_start to f0_start
        if f0_safe_start < 0 then
            set f0_safe_start to 0
        end
        if f0_safe_start > f0_total then
            set f0_safe_start to f0_total
        end
        set f0_safe_count to f0_count
        if f0_safe_count < 0 then
            set f0_safe_count to 0
        end
        if f0_safe_start + f0_safe_count > f0_total then
            set f0_safe_count to f0_total - f0_safe_start
        end
        give back text.slice(f0_value, f0_safe_start, f0_safe_count)
    end

    to repeat_text(f1_value, f1_count)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f1_output to ""
        set f1_i to 0
        while f1_i < f1_count
            set f1_output to f1_output + f1_value
            set f1_i to f1_i + 1
        end
        give back f1_output
    end

    to render_outline(f2_document)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f2_lines to []
        set f2_heading_total to length(f2_document.outline)
        set f2_lines to push(f2_lines, "OUTLINE (" + to_text(f2_heading_total) + " headings)")
        if f2_heading_total is 0 then
            set f2_lines to push(f2_lines, "  (no headings)")
        else
            for each f2_heading in f2_document.outline
                set f2_indent to MarkdownIde.repeat_text("  ", f2_heading.level - 1)
                set f2_lines to push(f2_lines, f2_indent + "#" + to_text(f2_heading.level) + " " + f2_heading.text + "  (line " + to_text(f2_heading.line) + ")")
            end
        end
        give back join(f2_lines, "\n")
    end

    to render_preview(f3_document)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f3_lines to ["PREVIEW"]
        if length(f3_document.blocks) is 0 then
            set f3_lines to push(f3_lines, "(empty document)")
            give back join(f3_lines, "\n")
        end
        for each f3_block in f3_document.blocks
            if f3_block.type is "heading" then
                set f3_lines to push(f3_lines, MarkdownIde.repeat_text("#", f3_block.level) + " " + f3_block.text)
            else if f3_block.type is "paragraph" then
                set f3_lines to push(f3_lines, f3_block.text)
            else if f3_block.type is "code" then
                if f3_block.language is not "" then
                    set f3_lines to push(f3_lines, "```" + f3_block.language)
                else
                    set f3_lines to push(f3_lines, "```")
                end
                for each f3_code_line in text.split(f3_block.text, "\n")
                    set f3_lines to push(f3_lines, f3_code_line)
                end
                set f3_lines to push(f3_lines, "```")
            else if f3_block.type is "blockquote" then
                for each f3_quote_line in text.split(f3_block.text, "\n")
                    set f3_lines to push(f3_lines, "> " + f3_quote_line)
                end
            else if f3_block.type is "list" then
                set f3_number to f3_block.start
                for each f3_item in f3_block.items
                    if f3_block.ordered is yes then
                        set f3_lines to push(f3_lines, to_text(f3_number) + ". " + f3_item.text)
                        set f3_number to f3_number + 1
                    else
                        set f3_lines to push(f3_lines, "- " + f3_item.text)
                    end
                end
            else if f3_block.type is "hr" then
                set f3_lines to push(f3_lines, "---")
            end
            set f3_lines to push(f3_lines, "")
        end
        give back join(f3_lines, "\n")
    end

    to editor_heading(f4_state)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f4_path_text to "(untitled)"
        if f4_state.path is not nothing then
            set f4_path_text to to_text(f4_state.path)
        end
        set f4_dirty_text to ""
        if f4_state.dirty is yes then
            set f4_dirty_text to "  [modified]"
        end
        give back "markdown_ide  " + f4_path_text + "  line " + to_text(f4_state.cursor_line + 1) + ", col " + to_text(f4_state.cursor_col + 1) + f4_dirty_text
    end

    to render_editor(f5_state)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f5_document to MarkdownEditor.editor_document(f5_state)
        set f5_lines to [MarkdownIde.editor_heading(f5_state), "EDITOR"]
        set f5_index to 0
        while f5_index < length(f5_state.lines)
            set f5_marker to " "
            if f5_index is f5_state.cursor_line then
                set f5_marker to ">"
            end
            set f5_number to text.pad(to_text(f5_index + 1), 4, " ")
            set f5_lines to push(f5_lines, f5_marker + " " + f5_number + " | " + f5_state.lines[f5_index])
            set f5_index to f5_index + 1
        end
        if f5_state.message is not "" then
            set f5_lines to push(f5_lines, "STATUS: " + f5_state.message)
        end
        set f5_lines to push(f5_lines, "")
        set f5_outline_text to MarkdownIde.render_outline(f5_document)
        for each f5_outline_line in text.split(f5_outline_text, "\n")
            set f5_lines to push(f5_lines, f5_outline_line)
        end
        give back join(f5_lines, "\n")
    end

    to render_screen(f6_state)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f6_document to MarkdownEditor.editor_document(f6_state)
        set f6_lines to [MarkdownIde.render_editor(f6_state), "", "HTML PREVIEW", MarkdownHtml.render_fragment(f6_document)]
        give back join(f6_lines, "\n")
    end

    to usage()
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f7_lines to []
        set f7_lines to push(f7_lines, "markdown_ide - live terminal markdown editor with an AST outline and HTML preview")
        set f7_lines to push(f7_lines, "")
        set f7_lines to push(f7_lines, "Usage:")
        set f7_lines to push(f7_lines, "  rb run src/main.rb [FILE]              open the live line editor")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --outline FILE      print the heading outline")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --html FILE         print a full HTML document")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --preview FILE      print the terminal preview")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --check FILE        parse and summarise FILE")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --init FILE [TITLE] create a new markdown file")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --set-line FILE N TEXT")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --delete-line FILE N")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --append FILE TEXT")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --insert FILE N COL TEXT")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --get-line FILE N    print line N")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --verify FILE        validate FILE and print a parse summary")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --hash FILE          print the SHA-256 content hash")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --backup FILE        copy FILE to FILE.bak atomically")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --recover FILE       restore FILE from FILE.bak when needed")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --session-save FILE [SESSION]")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --session-load SESSION")
        set f7_lines to push(f7_lines, "  rb run src/main.rb -- FILE              open a file whose name starts with '-'")
        set f7_lines to push(f7_lines, "  rb run src/main.rb --help              show this help")
        set f7_lines to push(f7_lines, "")
        set f7_lines to push(f7_lines, "Live editor commands:")
        set f7_lines to push(f7_lines, "  text                  insert text and start a new line")
        set f7_lines to push(f7_lines, "  :insert TEXT          insert TEXT at the cursor")
        set f7_lines to push(f7_lines, "  :append TEXT          append TEXT to the current line")
        set f7_lines to push(f7_lines, "  :set TEXT             replace the current line")
        set f7_lines to push(f7_lines, "  :open TEXT            open a new line below")
        set f7_lines to push(f7_lines, "  :delete               delete the current line")
        set f7_lines to push(f7_lines, "  :goto N [COL]         move the cursor")
        set f7_lines to push(f7_lines, "  :outline              print the AST outline")
        set f7_lines to push(f7_lines, "  :preview              print the terminal preview")
        set f7_lines to push(f7_lines, "  :html                 print the HTML preview")
        set f7_lines to push(f7_lines, "  :w [FILE]             save the document atomically")
        set f7_lines to push(f7_lines, "  :verify               validate the document and show its hash")
        set f7_lines to push(f7_lines, "  :backup               copy the document to FILE.bak")
        set f7_lines to push(f7_lines, "  :session [FILE]       persist the editor session")
        set f7_lines to push(f7_lines, "  :restore FILE         load a persisted session")
        set f7_lines to push(f7_lines, "  :o FILE               open FILE")
        set f7_lines to push(f7_lines, "  :q / :q!              quit (refuses unsaved changes unless forced)")
        set f7_lines to push(f7_lines, "  :wq                   save and quit")
        set f7_lines to push(f7_lines, "")
        set f7_lines to push(f7_lines, "The core exposes line-oriented input only, so each live command is entered")
        set f7_lines to push(f7_lines, "followed by Enter instead of being handled as a raw keypress.")
        give back join(f7_lines, "\n")
    end

    to ok_result(f8_output, f8_changed)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        give back {ok: yes, output: f8_output, message: "", changed: f8_changed, interactive: no, state: nothing, quit: no}
    end

    to error_result(f9_message)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        give back {ok: no, output: "", message: f9_message, changed: no, interactive: no, state: nothing, quit: no}
    end

    to interactive_result(f10_state)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        give back {ok: yes, output: "", message: "", changed: no, interactive: yes, state: f10_state, quit: no}
    end

    to parse_int(f11_value)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        try
            set f11_number to to_number(trim(to_text(f11_value)))
            if floor(f11_number) is not f11_number then
                give back nothing
            end
            give back f11_number
        catch error
            give back nothing
        end
    end

    to split_words(f12_value)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f12_output to []
        for each f12_part in text.split(trim(f12_value), " ")
            if f12_part is not "" then
                set f12_output to push(f12_output, f12_part)
            end
        end
        give back f12_output
    end

    to command_name(f13_value)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f13_trimmed to trim(f13_value)
        set f13_space_at to text.index_of(f13_trimmed, " ")
        if f13_space_at is nothing then
            give back lowercase(f13_trimmed)
        end
        give back lowercase(MarkdownIde.safe_slice(f13_trimmed, 0, f13_space_at))
    end

    to command_argument(f14_value)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f14_trimmed to trim(f14_value)
        set f14_space_at to text.index_of(f14_trimmed, " ")
        if f14_space_at is nothing then
            give back ""
        end
        give back trim(MarkdownIde.safe_slice(f14_trimmed, f14_space_at + 1, length(f14_trimmed) - f14_space_at - 1))
    end

    to apply_command(f15_state, f15_value)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        import MarkdownStore
        set f15_command to trim(f15_value)
        if starts_with(f15_command, ":") then
            set f15_body to trim(MarkdownIde.safe_slice(f15_command, 1, length(f15_command) - 1))
            set f15_name to MarkdownIde.command_name(f15_body)
            set f15_argument to MarkdownIde.command_argument(f15_body)
            if f15_name is "help" then
                give back MarkdownIde.ok_result(MarkdownIde.usage(), no)
            end
            if f15_name is "outline" then
                give back MarkdownIde.ok_result(MarkdownIde.render_outline(MarkdownEditor.editor_document(f15_state)), no)
            end
            if f15_name is "preview" then
                give back MarkdownIde.ok_result(MarkdownIde.render_preview(MarkdownEditor.editor_document(f15_state)), no)
            end
            if f15_name is "html" then
                give back MarkdownIde.ok_result(MarkdownEditor.editor_html(f15_state, nothing), no)
            end
            if f15_name is "status" then
                give back MarkdownIde.ok_result(MarkdownIde.render_editor(f15_state), no)
            end
            if f15_name is "goto" then
                set f15_parts to MarkdownIde.split_words(f15_argument)
                if length(f15_parts) is 0 then
                    give back MarkdownIde.error_result(":goto needs a line number.")
                end
                set f15_line_number to MarkdownIde.parse_int(f15_parts[0])
                if f15_line_number is nothing then
                    give back MarkdownIde.error_result(":goto needs a whole line number.")
                end
                set f15_column_number to 1
                if length(f15_parts) > 1 then
                    set f15_parsed_col to MarkdownIde.parse_int(f15_parts[1])
                    if f15_parsed_col is nothing then
                        give back MarkdownIde.error_result(":goto needs a whole column number.")
                    end
                    set f15_column_number to f15_parsed_col
                end
                set f15_state to MarkdownEditor.goto_position(f15_state, f15_line_number, f15_column_number)
                set f15_state.message to "Moved cursor"
                set f15_result to MarkdownIde.ok_result("", no)
                set f15_result.state to f15_state
                give back f15_result
            end
            if f15_name is "delete" then
                set f15_state to MarkdownEditor.delete_line(f15_state)
                set f15_result to MarkdownIde.ok_result("Deleted line " + to_text(f15_state.cursor_line + 1) + ".", yes)
                set f15_result.state to f15_state
                give back f15_result
            end
            if f15_name is "set" then
                set f15_state to MarkdownEditor.set_current_line(f15_state, f15_argument)
                set f15_result to MarkdownIde.ok_result("", yes)
                set f15_result.state to f15_state
                give back f15_result
            end
            if f15_name is "insert" then
                set f15_state to MarkdownEditor.insert_text(f15_state, f15_argument)
                set f15_result to MarkdownIde.ok_result("", yes)
                set f15_result.state to f15_state
                give back f15_result
            end
            if f15_name is "append" then
                set f15_state to MarkdownEditor.move_line_end(f15_state)
                set f15_state to MarkdownEditor.insert_text(f15_state, f15_argument)
                set f15_result to MarkdownIde.ok_result("", yes)
                set f15_result.state to f15_state
                give back f15_result
            end
            if f15_name is "open" then
                set f15_state to MarkdownEditor.open_line_below(f15_state, f15_argument)
                set f15_result to MarkdownIde.ok_result("", yes)
                set f15_result.state to f15_state
                give back f15_result
            end
            if f15_name is "clear" then
                set f15_state to MarkdownEditor.replace_text(f15_state, "")
                set f15_result to MarkdownIde.ok_result("Cleared document.", yes)
                set f15_result.state to f15_state
                give back f15_result
            end
            if f15_name is "verify" then
                set f15_checked to MarkdownStore.verify_document(f15_state.path)
                if f15_checked.ok is no then
                    give back MarkdownIde.error_result(f15_checked.error)
                end
                give back MarkdownIde.ok_result(to_text(f15_checked.lines) + " lines, " + to_text(f15_checked.blocks) + " blocks, " + to_text(f15_checked.headings) + " headings, " + f15_checked.hash, no)
            end
            if f15_name is "backup" then
                set f15_backed to MarkdownStore.backup_document(f15_state.path)
                if f15_backed.ok is no then
                    give back MarkdownIde.error_result(f15_backed.error)
                end
                if f15_backed.path is "" then
                    give back MarkdownIde.error_result("No document to back up.")
                end
                give back MarkdownIde.ok_result("Backed up to " + f15_backed.path + ".", no)
            end
            if f15_name is "session" then
                set f15_target to f15_argument
                if f15_target is "" then
                    set f15_target to MarkdownStore.default_session_path(f15_state.path)
                end
                if f15_target is "" then
                    give back MarkdownIde.error_result(":session needs a path for an untitled document.")
                end
                set f15_saved_session to MarkdownStore.save_session_locked(f15_state, f15_target, {backup: yes})
                if f15_saved_session.ok is no then
                    give back MarkdownIde.error_result(f15_saved_session.error)
                end
                give back MarkdownIde.ok_result("Saved session " + f15_target + ".", no)
            end
            if f15_name is "restore" then
                if f15_argument is "" then
                    give back MarkdownIde.error_result(":restore needs a session path.")
                end
                set f15_loaded_session to MarkdownStore.load_session_with_recovery(f15_argument)
                if f15_loaded_session.ok is no then
                    give back MarkdownIde.error_result(f15_loaded_session.error)
                end
                set f15_result to MarkdownIde.ok_result("Loaded session " + f15_argument + ".", no)
                set f15_result.state to f15_loaded_session.state
                give back f15_result
            end
            if f15_name is "w" or f15_name is "write" or f15_name is "save" then
                set f15_target to nothing
                if f15_argument is not "" then
                    set f15_target to f15_argument
                end
                set f15_saved to MarkdownStore.save_editor_locked(f15_state, {path: f15_target})
                if f15_saved.ok is no then
                    give back MarkdownIde.error_result(f15_saved.error)
                end
                set f15_result to MarkdownIde.ok_result("Saved " + to_text(f15_saved.state.path) + ".", yes)
                set f15_result.state to f15_saved.state
                give back f15_result
            end
            if f15_name is "wq" then
                set f15_target to nothing
                if f15_argument is not "" then
                    set f15_target to f15_argument
                end
                set f15_saved to MarkdownStore.save_editor_locked(f15_state, {path: f15_target})
                if f15_saved.ok is no then
                    give back MarkdownIde.error_result(f15_saved.error)
                end
                set f15_result to MarkdownIde.ok_result("Saved " + to_text(f15_saved.state.path) + ".", yes)
                set f15_result.state to f15_saved.state
                set f15_result.quit to yes
                give back f15_result
            end
            if f15_name is "o" or f15_name is "open-file" or f15_name is "e" then
                if f15_argument is "" then
                    give back MarkdownIde.error_result(":o needs a file path.")
                end
                set f15_loaded to MarkdownEditor.open_file(f15_argument)
                if f15_loaded.ok is no then
                    give back MarkdownIde.error_result(f15_loaded.message)
                end
                set f15_result to MarkdownIde.ok_result("Opened " + f15_argument + ".", no)
                set f15_result.state to f15_loaded.state
                give back f15_result
            end
            if f15_name is "q" or f15_name is "quit" then
                if f15_state.dirty is yes then
                    give back MarkdownIde.error_result("Unsaved changes. Use :w or :q!.")
                end
                give back {ok: yes, output: "", message: "", changed: no, interactive: no, state: f15_state, quit: yes}
            end
            if f15_name is "q!" then
                give back {ok: yes, output: "", message: "", changed: no, interactive: no, state: f15_state, quit: yes}
            end
            give back MarkdownIde.error_result("Unknown command: :" + f15_name)
        end
        if f15_command is "" then
            set f15_state to MarkdownEditor.insert_newline(f15_state)
        else
            set f15_state to MarkdownEditor.insert_text(f15_state, f15_command)
            set f15_state to MarkdownEditor.insert_newline(f15_state)
        end
        set f15_result to MarkdownIde.ok_result("", yes)
        set f15_result.state to f15_state
        give back f15_result
    end

    to load_for_display(f16_path)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f16_loaded to MarkdownEditor.open_file(f16_path)
        if f16_loaded.ok is no then
            give back {ok: no, document: nothing, state: nothing, message: f16_loaded.message}
        end
        set f16_document to MarkdownEditor.editor_document(f16_loaded.state)
        give back {ok: yes, document: f16_document, state: f16_loaded.state, message: ""}
    end

    to check_text(f17_path, f17_document)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        give back f17_path + ": " + to_text(f17_document.line_count) + " lines, " + to_text(length(f17_document.blocks)) + " blocks, " + to_text(length(f17_document.outline)) + " headings"
    end

    to require_path(f18_arguments)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        if length(f18_arguments) < 2 then
            give back nothing
        end
        give back f18_arguments[1]
    end

    to append_to_file(f19_path, f19_value)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        import MarkdownStore
        set f19_loaded to MarkdownEditor.open_file(f19_path)
        if f19_loaded.ok is no then
            give back MarkdownIde.error_result(f19_loaded.message)
        end
        set f19_state to f19_loaded.state
        set f19_state.cursor_line to length(f19_state.lines) - 1
        set f19_state.cursor_col to length(f19_state.lines[f19_state.cursor_line])
        if MarkdownEditor.text_of(f19_state) is not "" then
            set f19_state to MarkdownEditor.insert_newline(f19_state)
        end
        set f19_state to MarkdownEditor.insert_text(f19_state, f19_value)
        set f19_saved to MarkdownStore.save_document_locked(f19_path, MarkdownEditor.text_of(f19_state), {})
        if f19_saved.ok is no then
            give back MarkdownIde.error_result(f19_saved.error)
        end
        give back MarkdownIde.ok_result("Appended to " + f19_path + ".", yes)
    end

    to verify_file(vf_path)
        import MarkdownStore
        import MarkdownParser
        import MarkdownEditor
        set vf_checked to MarkdownStore.verify_document(vf_path)
        if vf_checked.ok is no then
            give back MarkdownIde.error_result(vf_checked.error)
        end
        give back MarkdownIde.ok_result(vf_path + ": " + to_text(vf_checked.lines) + " lines, " + to_text(vf_checked.blocks) + " blocks, " + to_text(vf_checked.headings) + " headings, " + vf_checked.hash, no)
    end

    to hash_file(hf_path)
        import MarkdownStore
        import MarkdownParser
        import MarkdownEditor
        set hf_loaded to MarkdownStore.load_document(hf_path)
        if hf_loaded.ok is no then
            give back MarkdownIde.error_result(hf_loaded.error)
        end
        give back MarkdownIde.ok_result(hf_loaded.hash, no)
    end

    to backup_file(bf_path)
        import MarkdownStore
        import MarkdownParser
        import MarkdownEditor
        set bf_backed to MarkdownStore.backup_document(bf_path)
        if bf_backed.ok is no then
            give back MarkdownIde.error_result(bf_backed.error)
        end
        if bf_backed.path is "" then
            give back MarkdownIde.error_result("No document to back up: " + bf_path)
        end
        give back MarkdownIde.ok_result("Backed up " + bf_path + " to " + bf_backed.path + ".", no)
    end

    to recover_file(rf_path)
        import MarkdownStore
        import MarkdownParser
        import MarkdownEditor
        set rf_recovered to MarkdownStore.load_document_with_recovery(rf_path)
        if rf_recovered.ok is no then
            give back MarkdownIde.error_result(rf_recovered.error)
        end
        if rf_recovered.recovered is yes then
            give back MarkdownIde.ok_result("Recovered " + rf_path + " from backup.", yes)
        end
        give back MarkdownIde.ok_result("No recovery needed for " + rf_path + ".", no)
    end

    to get_line_file(gl_path, gl_line)
        import MarkdownStore
        import MarkdownParser
        import MarkdownEditor
        set gl_number to MarkdownIde.parse_int(gl_line)
        if gl_number is nothing then
            give back MarkdownIde.error_result("Line number must be a whole number.")
        end
        if gl_number < 1 then
            give back MarkdownIde.error_result("Line number must be at least 1.")
        end
        set gl_loaded to MarkdownStore.load_document(gl_path)
        if gl_loaded.ok is no then
            give back MarkdownIde.error_result(gl_loaded.error)
        end
        set gl_state to MarkdownEditor.new_editor(gl_loaded.text, gl_path)
        if gl_number > length(gl_state.lines) then
            give back MarkdownIde.error_result("Line " + to_text(gl_number) + " is out of range (file has " + to_text(length(gl_state.lines)) + " lines).")
        end
        give back MarkdownIde.ok_result(gl_state.lines[gl_number - 1], no)
    end

    to session_save_file(ssf_path, ssf_session)
        import MarkdownStore
        import MarkdownParser
        import MarkdownEditor
        set ssf_loaded to MarkdownEditor.open_file(ssf_path)
        if ssf_loaded.ok is no then
            give back MarkdownIde.error_result(ssf_loaded.message)
        end
        set ssf_target to ssf_session
        if ssf_target is nothing or trim(to_text(ssf_target)) is "" then
            set ssf_target to MarkdownStore.default_session_path(ssf_path)
        end
        set ssf_saved to MarkdownStore.save_session_locked(ssf_loaded.state, ssf_target, {backup: yes})
        if ssf_saved.ok is no then
            give back MarkdownIde.error_result(ssf_saved.error)
        end
        give back MarkdownIde.ok_result("Saved session " + ssf_target + ".", no)
    end

    to session_load_file(slf_path)
        import MarkdownStore
        import MarkdownParser
        import MarkdownEditor
        set slf_loaded to MarkdownStore.load_session_with_recovery(slf_path)
        if slf_loaded.ok is no then
            give back MarkdownIde.error_result(slf_loaded.error)
        end
        set slf_header to "SESSION " + slf_path
        if slf_loaded.recovered is yes then
            set slf_header to slf_header + " (recovered from backup)"
        end
        give back MarkdownIde.ok_result(slf_header + "\n" + MarkdownIde.render_screen(slf_loaded.state), no)
    end

    to run(f20_arguments)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        import MarkdownStore
        if length(f20_arguments) is 0 then
            give back MarkdownIde.ok_result(MarkdownIde.usage(), no)
        end
        set f20_command to f20_arguments[0]
        if f20_command is "--help" or f20_command is "-h" or f20_command is "help" then
            give back MarkdownIde.ok_result(MarkdownIde.usage(), no)
        end
        if f20_command is "--version" then
            give back MarkdownIde.ok_result("markdown_ide 0.1.0", no)
        end
        if f20_command is "--" then
            if length(f20_arguments) < 2 then
                give back MarkdownIde.error_result("-- needs a file path.")
            end
            set f20_loaded to MarkdownEditor.open_file(f20_arguments[1])
            if f20_loaded.ok is no then
                give back MarkdownIde.error_result(f20_loaded.message)
            end
            give back MarkdownIde.interactive_result(f20_loaded.state)
        end
        if f20_command is "--init" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result("--init needs a file path.")
            end
            if files.exists(f20_path) then
                give back MarkdownIde.error_result("File already exists: " + f20_path)
            end
            set f20_title to trim(join(skip(f20_arguments, 2), " "))
            if f20_title is "" then
                set f20_title to "Untitled"
            end
            set f20_created to MarkdownStore.save_document(f20_path, "# " + f20_title + "\n")
            if f20_created.ok is no then
                give back MarkdownIde.error_result(f20_created.error)
            end
            give back MarkdownIde.ok_result("Created " + f20_path + ".", yes)
        end
        if f20_command is "--outline" or f20_command is "--html" or f20_command is "--preview" or f20_command is "--check" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result(f20_command + " needs a file path.")
            end
            set f20_loaded to MarkdownIde.load_for_display(f20_path)
            if f20_loaded.ok is no then
                give back MarkdownIde.error_result(f20_loaded.message)
            end
            if f20_command is "--outline" then
                give back MarkdownIde.ok_result(MarkdownIde.render_outline(f20_loaded.document), no)
            end
            if f20_command is "--html" then
                give back MarkdownIde.ok_result(MarkdownHtml.render_document(f20_loaded.document, nothing), no)
            end
            if f20_command is "--preview" then
                give back MarkdownIde.ok_result(MarkdownIde.render_preview(f20_loaded.document), no)
            end
            give back MarkdownIde.ok_result(MarkdownIde.check_text(f20_path, f20_loaded.document), no)
        end
        if f20_command is "--set-line" or f20_command is "--delete-line" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing or length(f20_arguments) < 3 then
                give back MarkdownIde.error_result(f20_command + " needs a file path and a line number.")
            end
            set f20_line_number to MarkdownIde.parse_int(f20_arguments[2])
            if f20_line_number is nothing then
                give back MarkdownIde.error_result("Line number must be a whole number.")
            end
            if f20_line_number < 1 then
                give back MarkdownIde.error_result("Line number must be at least 1.")
            end
            set f20_document to MarkdownStore.load_document(f20_path)
            if f20_document.ok is no then
                give back MarkdownIde.error_result(f20_document.error)
            end
            set f20_state to MarkdownEditor.new_editor(f20_document.text, f20_path)
            if f20_line_number > length(f20_state.lines) then
                give back MarkdownIde.error_result("Line " + to_text(f20_line_number) + " is out of range (file has " + to_text(length(f20_state.lines)) + " lines).")
            end
            set f20_state to MarkdownEditor.goto_line(f20_state, f20_line_number)
            if f20_command is "--set-line" then
                set f20_text_value to join(skip(f20_arguments, 3), " ")
                set f20_state to MarkdownEditor.set_current_line(f20_state, f20_text_value)
            else
                set f20_state to MarkdownEditor.delete_line(f20_state)
            end
            set f20_saved to MarkdownStore.save_document_locked(f20_path, MarkdownEditor.text_of(f20_state), {})
            if f20_saved.ok is no then
                give back MarkdownIde.error_result(f20_saved.error)
            end
            give back MarkdownIde.ok_result("Updated " + f20_path + ".", yes)
        end
        if f20_command is "--append" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result("--append needs a file path.")
            end
            give back MarkdownIde.append_to_file(f20_path, join(skip(f20_arguments, 2), " "))
        end
        if f20_command is "--insert" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing or length(f20_arguments) < 5 then
                give back MarkdownIde.error_result("--insert needs a file path, line, column and text.")
            end
            set f20_line_number to MarkdownIde.parse_int(f20_arguments[2])
            set f20_column_number to MarkdownIde.parse_int(f20_arguments[3])
            if f20_line_number is nothing or f20_column_number is nothing then
                give back MarkdownIde.error_result("Line and column must be whole numbers.")
            end
            if f20_line_number < 1 or f20_column_number < 1 then
                give back MarkdownIde.error_result("Line and column must be at least 1.")
            end
            set f20_document to MarkdownStore.load_document(f20_path)
            if f20_document.ok is no then
                give back MarkdownIde.error_result(f20_document.error)
            end
            set f20_state to MarkdownEditor.new_editor(f20_document.text, f20_path)
            if f20_line_number > length(f20_state.lines) then
                give back MarkdownIde.error_result("Line " + to_text(f20_line_number) + " is out of range (file has " + to_text(length(f20_state.lines)) + " lines).")
            end
            if f20_column_number > length(f20_state.lines[f20_line_number - 1]) + 1 then
                give back MarkdownIde.error_result("Column " + to_text(f20_column_number) + " is out of range for line " + to_text(f20_line_number) + ".")
            end
            set f20_state to MarkdownEditor.goto_position(f20_state, f20_line_number, f20_column_number)
            set f20_state to MarkdownEditor.insert_text(f20_state, join(skip(f20_arguments, 4), " "))
            set f20_saved to MarkdownStore.save_document_locked(f20_path, MarkdownEditor.text_of(f20_state), {})
            if f20_saved.ok is no then
                give back MarkdownIde.error_result(f20_saved.error)
            end
            give back MarkdownIde.ok_result("Updated " + f20_path + ".", yes)
        end
        if f20_command is "--get-line" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing or length(f20_arguments) < 3 then
                give back MarkdownIde.error_result("--get-line needs a file path and a line number.")
            end
            give back MarkdownIde.get_line_file(f20_path, f20_arguments[2])
        end
        if f20_command is "--verify" or f20_command is "--hash" or f20_command is "--backup" or f20_command is "--recover" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result(f20_command + " needs a file path.")
            end
            if f20_command is "--verify" then
                give back MarkdownIde.verify_file(f20_path)
            end
            if f20_command is "--hash" then
                give back MarkdownIde.hash_file(f20_path)
            end
            if f20_command is "--backup" then
                give back MarkdownIde.backup_file(f20_path)
            end
            give back MarkdownIde.recover_file(f20_path)
        end
        if f20_command is "--session-save" then
            set f20_path to MarkdownIde.require_path(f20_arguments)
            if f20_path is nothing then
                give back MarkdownIde.error_result("--session-save needs a file path.")
            end
            set f20_session_path to nothing
            if length(f20_arguments) > 2 then
                set f20_session_path to f20_arguments[2]
            end
            give back MarkdownIde.session_save_file(f20_path, f20_session_path)
        end
        if f20_command is "--session-load" then
            set f20_session_path to MarkdownIde.require_path(f20_arguments)
            if f20_session_path is nothing then
                give back MarkdownIde.error_result("--session-load needs a session path.")
            end
            give back MarkdownIde.session_load_file(f20_session_path)
        end
        if starts_with(f20_command, "-") then
            give back MarkdownIde.error_result("Unknown option: " + f20_command)
        end
        set f20_loaded to MarkdownEditor.open_file(f20_command)
        if f20_loaded.ok is no then
            give back MarkdownIde.error_result(f20_loaded.message)
        end
        give back MarkdownIde.interactive_result(f20_loaded.state)
    end

    to run_live(f21_path)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f21_loaded to MarkdownEditor.open_file(f21_path)
        if f21_loaded.ok is no then
            console.error("Error: " + f21_loaded.message)
            give back nothing
        end
        set f21_state to f21_loaded.state
        say "markdown_ide live editor. Type text, or :help for commands."
        set f21_running to yes
        while f21_running is yes
            say MarkdownIde.render_screen(f21_state)
            print "> "
            set f21_line to ""
            try
                set f21_line to input()
            catch error
                set f21_line to ":q"
            end
            set f21_result to MarkdownIde.apply_command(f21_state, f21_line)
            if f21_result.ok is no then
                say "Error: " + f21_result.message
            else if f21_result.output is not "" then
                say f21_result.output
            end
            set f21_state to f21_result.state
            if f21_result.quit is yes then
                set f21_running to no
            end
        end
        say "Goodbye."
        give back nothing
    end

    to main(f22_arguments)
        import MarkdownInline
        import MarkdownParser
        import MarkdownHtml
        import MarkdownEditor
        set f22_result to MarkdownIde.run(f22_arguments)
        if f22_result.ok is no then
            console.error("Error: " + f22_result.message)
            give back nothing
        end
        if f22_result.interactive is yes then
            MarkdownIde.run_live(f22_result.state.path)
            give back nothing
        end
        if f22_result.output is not "" then
            say f22_result.output
        end
        give back nothing
    end

    export all
end
