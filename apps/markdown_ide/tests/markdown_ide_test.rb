test "parse builds heading outline and slugs"
    import MarkdownParser
    set doc to MarkdownParser.parse("# Title\n\n## Intro\n\n## Intro\n")
    expect length(doc.outline) to be 3
    expect doc.outline[0].level to be 1
    expect doc.outline[0].text to be "Title"
    expect doc.outline[0].slug to be "title"
    expect doc.outline[1].slug to be "intro"
    expect doc.outline[2].slug to be "intro-2"
    expect doc.outline[2].line to be 5
end

test "parse recognizes core block types and setext"
    import MarkdownParser
    set source to "# H\n\nParagraph with text.\n\n- one\n- two\n\n1. first\n2. second\n\n> quote\n> line\n\n```rb\nsay \"hi\"\n```\n\n---\n\nSetext\n======\n"
    set doc to MarkdownParser.parse(source)
    expect length(doc.blocks) to be 8
    expect doc.blocks[0].type to be "heading"
    expect doc.blocks[1].type to be "paragraph"
    expect doc.blocks[2].type to be "list"
    expect doc.blocks[2].ordered to be no
    expect doc.blocks[3].type to be "list"
    expect doc.blocks[3].ordered to be yes
    expect doc.blocks[4].type to be "blockquote"
    expect doc.blocks[4].text to be "quote\nline"
    expect doc.blocks[5].type to be "code"
    expect doc.blocks[5].language to be "rb"
    expect doc.blocks[5].text to be "say \"hi\""
    expect doc.blocks[6].type to be "hr"
    expect doc.blocks[7].type to be "heading"
    expect doc.blocks[7].level to be 1
    expect doc.blocks[7].text to be "Setext"
end

test "inline renders emphasis code links images escapes and plain"
    import MarkdownInline
    set nodes to MarkdownInline.parse("Hello **bold** and *em* and `x < y` and [A](https://e.test \"t\") and ![alt](img.png).")
    set html to MarkdownInline.render(nodes)
    expect contains(html, "<strong>bold</strong>") to be yes
    expect contains(html, "<em>em</em>") to be yes
    expect contains(html, "<code>x &lt; y</code>") to be yes
    expect contains(html, "<a href=\"https://e.test\" title=\"t\">A</a>") to be yes
    expect contains(html, "<img src=\"img.png\" alt=\"alt\">") to be yes
    expect MarkdownInline.escape_html("<\"'&>") to be "&lt;&quot;&#39;&amp;&gt;"
    set plain to MarkdownInline.plain(MarkdownInline.parse("See [**link**](x) and ![pic](p)"))
    expect plain to be "See link and pic"
end

test "html fragment and document rendering"
    import MarkdownHtml
    set html to MarkdownHtml.to_html("# Hi\n\nHello <world>.\n", nothing)
    expect contains(html, "<!DOCTYPE html>") to be yes
    expect contains(html, "<title>Hi</title>") to be yes
    expect contains(html, "<h1 id=\"hi\">Hi</h1>") to be yes
    expect contains(html, "<p>Hello &lt;world&gt;.</p>") to be yes
    set fragment to MarkdownHtml.render_fragment("## Sub\n\n- a\n")
    expect contains(fragment, "<h2 id=\"sub\">Sub</h2>") to be yes
    expect contains(fragment, "<ul><li>a</li></ul>") to be yes
end

test "editor insert move delete and line operations"
    import MarkdownEditor
    set state to MarkdownEditor.new_editor("", nothing)
    set state to MarkdownEditor.insert_text(state, "hello")
    expect MarkdownEditor.text_of(state) to be "hello"
    set state to MarkdownEditor.insert_newline(state)
    set state to MarkdownEditor.insert_text(state, "world")
    expect MarkdownEditor.line_count(state) to be 2
    set state to MarkdownEditor.goto_position(state, 1, 1)
    set state to MarkdownEditor.move_line_end(state)
    set state to MarkdownEditor.backspace(state)
    expect MarkdownEditor.current_line(state) to be "hell"
    set state to MarkdownEditor.move_down(state)
    set state to MarkdownEditor.delete_line(state)
    expect MarkdownEditor.text_of(state) to be "hell"
    set state to MarkdownEditor.new_editor("one\ntwo", nothing)
    set state to MarkdownEditor.goto_line(state, 1)
    set state to MarkdownEditor.open_line_below(state, "mid")
    expect MarkdownEditor.text_of(state) to be "one\nmid\ntwo"
    set state to MarkdownEditor.goto_line(state, 3)
    set state to MarkdownEditor.set_current_line(state, "TWO")
    expect MarkdownEditor.text_of(state) to be "one\nmid\nTWO"
end

test "editor save open and document helpers"
    import MarkdownEditor
    set path to "tests/.markdown_ide_tmp.md"
    if files.exists(path) then
        files.delete(path)
    end
    set state to MarkdownEditor.new_editor("# Hello\n", path)
    set saved to MarkdownEditor.save_file(state, path)
    expect saved.ok to be yes
    set loaded to MarkdownEditor.open_file(path)
    expect loaded.ok to be yes
    expect contains(MarkdownEditor.text_of(loaded.state), "# Hello") to be yes
    set no_path to MarkdownEditor.save_file(MarkdownEditor.new_editor("x", nothing), nothing)
    expect no_path.ok to be no
    set doc to MarkdownEditor.editor_document(loaded.state)
    expect length(doc.outline) to be 1
    set html to MarkdownEditor.editor_html(loaded.state, nothing)
    expect contains(html, "<h1 id=\"hello\">Hello</h1>") to be yes
    files.delete(path)
end

test "markdown ide outline preview screen and cli commands"
    import MarkdownIde
    import MarkdownParser
    import MarkdownEditor
    set doc to MarkdownParser.parse("# A\n\nText\n\n## B\n")
    set outline to MarkdownIde.render_outline(doc)
    expect contains(outline, "OUTLINE (2 headings)") to be yes
    expect contains(outline, "#1 A") to be yes
    set preview to MarkdownIde.render_preview(doc)
    expect contains(preview, "PREVIEW") to be yes
    expect contains(preview, "# A") to be yes
    set state to MarkdownEditor.new_editor("# A\n", "x.md")
    set screen to MarkdownIde.render_screen(state)
    expect contains(screen, "markdown_ide  x.md") to be yes
    expect contains(screen, "HTML PREVIEW") to be yes
    set help_result to MarkdownIde.run(["--help"])
    expect help_result.ok to be yes
    expect contains(help_result.output, "markdown_ide - live terminal markdown editor") to be yes
    set version to MarkdownIde.run(["--version"])
    expect version.output to be "markdown_ide 0.1.0"
end

test "cli file operations and apply_command"
    import MarkdownIde
    import MarkdownEditor
    set path to "tests/.markdown_ide_flow.md"
    if files.exists(path) then
        files.delete(path)
    end
    set init to MarkdownIde.run(["--init", path, "Demo"])
    expect init.ok to be yes
    set outline to MarkdownIde.run(["--outline", path])
    expect contains(outline.output, "#1 Demo") to be yes
    set replaced to MarkdownIde.run(["--set-line", path, "1", "# Title"])
    expect replaced.ok to be yes
    set html to MarkdownIde.run(["--html", path])
    expect contains(html.output, "<h1 id=\"title\">Title</h1>") to be yes
    set appended to MarkdownIde.run(["--append", path, "tail"])
    expect appended.ok to be yes
    expect files.read(path) is "# Title\ntail\n" to be yes
    set state to MarkdownEditor.new_editor("# Start\n", nothing)
    set r1 to MarkdownIde.apply_command(state, "Hello")
    expect r1.ok to be yes
    set r2 to MarkdownIde.apply_command(r1.state, ":append  world")
    expect r2.ok to be yes
    set r3 to MarkdownIde.apply_command(r2.state, ":preview")
    expect contains(r3.output, "PREVIEW") to be yes
    set bad to MarkdownIde.run(["--nope"])
    expect bad.ok to be no
    files.delete(path)
end
