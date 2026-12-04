test "render empty text and paragraphs"
    import AppMarkdown
    expect AppMarkdown.render("") to be ""
    expect AppMarkdown.render("\n\n") to be ""
    expect AppMarkdown.render("Hello, world!\n") to be "<p>Hello, world!</p>"
    expect AppMarkdown.render("line one\nline two\n") to be "<p>line one\nline two</p>"
end

test "render soft and hard line breaks"
    import AppMarkdown
    set source to "line one  \nline two\\\nline three\n"
    set expected to "<p>line one<br />\nline two<br />\nline three</p>"
    expect AppMarkdown.render(source) to be expected
end

test "render atx headings and closing hashes"
    import AppMarkdown
    set source to join(["# One", "## Two ##", "### Three ###   ", "#### C#"], "\n") + "\n"
    set expected to join(["<h1>One</h1>", "<h2>Two</h2>", "<h3>Three</h3>", "<h4>C#</h4>"], "\n")
    expect AppMarkdown.render(source) to be expected
end

test "render setext headings"
    import AppMarkdown
    set source to join(["Title", "=====", "", "Sub", "---"], "\n") + "\n"
    set expected to join(["<h1>Title</h1>", "<h2>Sub</h2>"], "\n")
    expect AppMarkdown.render(source) to be expected
end

test "render emphasis strong and nested emphasis"
    import AppMarkdown
    set source to "*em* **strong** ***both*** _under_ __bold__\n"
    set expected to "<p><em>em</em> <strong>strong</strong> <em><strong>both</strong></em> <em>under</em> <strong>bold</strong></p>"
    expect AppMarkdown.render(source) to be expected
    expect AppMarkdown.render("**strong *em*** and *em **strong***\n") to be "<p><strong>strong <em>em</em></strong> and <em>em <strong>strong</strong></em></p>"
end

test "render escaped punctuation and html escaping"
    import AppMarkdown
    set source to "\\*not em\\* & < >\n"
    expect AppMarkdown.render(source) to be "<p>*not em* &amp; &lt; &gt;</p>"
end

test "render inline code spans"
    import AppMarkdown
    set source to "Use `a < b` and ``x ` y``.\n"
    set expected to "<p>Use <code>a &lt; b</code> and <code>x ` y</code>.</p>"
    expect AppMarkdown.render(source) to be expected
    expect AppMarkdown.render("`&amp;` &amp;\n") to be "<p><code>&amp;amp;</code> &amp;</p>"
end

test "render fenced and indented code blocks"
    import AppMarkdown
    set fenced to "```redblue\nsay \"hi\" & <x>\n```\n"
    set expected to "<pre><code class=\"language-redblue\">say \"hi\" &amp; &lt;x&gt;\n</code></pre>"
    expect AppMarkdown.render(fenced) to be expected
    expect AppMarkdown.render("    indented\n    code\n") to be "<pre><code>indented\ncode\n</code></pre>"
    expect AppMarkdown.render("```\na\n") to be "<pre><code>a\n</code></pre>"
end

test "render block quotes including nesting and lazy continuation"
    import AppMarkdown
    expect AppMarkdown.render("> quote\n> more\n") to be "<blockquote>\n<p>quote\nmore</p>\n</blockquote>"
    expect AppMarkdown.render("> > deep\nlazy\n") to be "<blockquote>\n<blockquote>\n<p>deep\nlazy</p>\n</blockquote>\n</blockquote>"
    expect AppMarkdown.render("> # heading\noutside\n") to be "<blockquote>\n<h1>heading</h1>\n</blockquote>\n<p>outside</p>"
end

test "render tight unordered and ordered lists"
    import AppMarkdown
    expect AppMarkdown.render("- one\n- two\n") to be "<ul>\n<li>one</li>\n<li>two</li>\n</ul>"
    expect AppMarkdown.render("3. three\n4. four\n") to be "<ol start=\"3\">\n<li>three</li>\n<li>four</li>\n</ol>"
end

test "render nested lists"
    import AppMarkdown
    set source to "- a\n  - b\n- c\n"
    set expected to join(["<ul>", "<li>a", "<ul>", "<li>b</li>", "</ul>", "</li>", "<li>c</li>", "</ul>"], "\n")
    expect AppMarkdown.render(source) to be expected
end

test "render loose list items with multiple paragraphs"
    import AppMarkdown
    set source to "1. first\n\n   second\n\n2. next\n"
    set expected to join(["<ol>", "<li>", "<p>first</p>", "<p>second</p>", "</li>", "<li>", "<p>next</p>", "</li>", "</ol>"], "\n")
    expect AppMarkdown.render(source) to be expected
end

test "render list items beginning with code blocks"
    import AppMarkdown
    set source to "-     code\n"
    set expected to join(["<ul>", "<li>", "<pre><code>code", "</code></pre>", "</li>", "</ul>"], "\n")
    expect AppMarkdown.render(source) to be expected
end

test "render inline links images and reference links"
    import AppMarkdown
    set source to "[text](https://example.com \"Title\") ![alt text](img.png \"T\")\n"
    set expected to "<p><a href=\"https://example.com\" title=\"Title\">text</a> <img src=\"img.png\" alt=\"alt text\" title=\"T\" /></p>"
    expect AppMarkdown.render(source) to be expected
    expect AppMarkdown.render("[foo]\n\n[foo]: /url \"Title\"\n") to be "<p><a href=\"/url\" title=\"Title\">foo</a></p>"
    expect AppMarkdown.render("[foo][]\n\n[foo]: /u\n") to be "<p><a href=\"/u\">foo</a></p>"
    expect AppMarkdown.render("[id]\n\n[id]: /url\n") to be "<p><a href=\"/url\">id</a></p>"
end

test "render nested images links and autolinks"
    import AppMarkdown
    set source to "<https://example.com> <me@example.com>\n"
    set expected to "<p><a href=\"https://example.com\">https://example.com</a> <a href=\"mailto:me@example.com\">me@example.com</a></p>"
    expect AppMarkdown.render(source) to be expected
    expect AppMarkdown.render("[![alt](i.png)](https://x.test)\n") to be "<p><a href=\"https://x.test\"><img src=\"i.png\" alt=\"alt\" /></a></p>"
end

test "render link definitions with multiline titles"
    import AppMarkdown
    set source to join(["[foo]: /url", "  \"line one", "line two\"", "", "[foo]"], "\n") + "\n"
    set expected to "<p><a href=\"/url\" title=\"line one\nline two\">foo</a></p>"
    expect AppMarkdown.render(source) to be expected
end

test "render html blocks and inline html"
    import AppMarkdown
    expect AppMarkdown.render("<!-- hi\n there -->\n\nafter\n") to be "<!-- hi\n there -->\n<p>after</p>"
    expect AppMarkdown.render("<script>\na < b\n</script>\n\nafter\n") to be "<script>\na < b\n</script>\n<p>after</p>"
    set tag_source to join(["<custom-tag class=\"x\">", "raw", "</custom-tag>"], "\n") + "\n"
    set tag_expected to join(["<custom-tag class=\"x\">", "raw", "</custom-tag>"], "\n")
    expect AppMarkdown.render(tag_source) to be tag_expected
    expect AppMarkdown.render("a <span class=\"x\">b</span> c\n") to be "<p>a <span class=\"x\">b</span> c</p>"
    expect AppMarkdown.render("<span bad@attr>\ntext\n") to be "<p>&lt;span bad@attr&gt;\ntext</p>"
end

test "render thematic breaks and entity decoding"
    import AppMarkdown
    set source to join(["---", "", "***", "", "___", "", "&amp; &lt; &copy;"], "\n") + "\n"
    set expected to join(["<hr />", "<hr />", "<hr />", "<p>&amp; &lt; ©</p>"], "\n")
    expect AppMarkdown.render(source) to be expected
end

test "normalize crlf and tabs"
    import AppMarkdown
    set source to "# Hi\r\n\r\n\tcode\r\n"
    set expected to join(["<h1>Hi</h1>", "<pre><code>code", "</code></pre>"], "\n")
    expect AppMarkdown.render(source) to be expected
end

test "render_file reads markdown from disk"
    import AppMarkdown
    set path to "tests/app_markdown_tmp.md"
    files.write(path, "# File\n\n**bold**\n")
    expect AppMarkdown.render_file(path) to be "<h1>File</h1>\n<p><strong>bold</strong></p>"
    files.delete(path)
end

test "usage describes the command"
    import AppMarkdown
    set text to AppMarkdown.usage()
    expect contains(text, "app-markdown") to be yes
    expect contains(text, "src/main.rb") to be yes
end
