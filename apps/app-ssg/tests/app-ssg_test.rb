test "parse frontmatter with typed values and body"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set source to "---\ntitle: Hello World\ntags: [a, b]\ndraft: no\ncount: 3\nscore: 1.5\nempty:\nquoted: \"a: b\"\n---\n# Body\n"
    set parsed to AppSsg.parse_frontmatter(source)
    expect parsed.ok to be yes
    expect parsed.has_frontmatter to be yes
    expect parsed.message to be ""
    expect parsed.body to be "# Body"
    expect AppSsg.map_get(parsed.data, "title").value to be "Hello World"
    expect AppSsg.map_get(parsed.data, "tags").value to be ["a", "b"]
    expect AppSsg.map_get(parsed.data, "draft").value to be no
    expect AppSsg.map_get(parsed.data, "count").value to be 3
    expect AppSsg.map_get(parsed.data, "score").value to be 1.5
    expect AppSsg.map_get(parsed.data, "empty").value to be ""
    expect AppSsg.map_get(parsed.data, "quoted").value to be "a: b"
end
test "parse frontmatter block lists comments and literal values"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set source to "---\ntags:\n  - one\n  - two\n# a comment\nenabled: true\nmissing: null\nnumber: -12\n---\nBody\nline two\n"
    set parsed to AppSsg.parse_frontmatter(source)
    expect parsed.ok to be yes
    expect AppSsg.map_get(parsed.data, "tags").value to be ["one", "two"]
    expect AppSsg.map_get(parsed.data, "enabled").value to be yes
    expect AppSsg.map_get(parsed.data, "missing").value to be nothing
    expect AppSsg.map_get(parsed.data, "number").value to be -12
    expect parsed.body to be "Body\nline two"
end
test "parse frontmatter without a block keeps the body"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set parsed to AppSsg.parse_frontmatter("# Just markdown\n\ntext\n")
    expect parsed.ok to be yes
    expect parsed.has_frontmatter to be no
    expect parsed.body to be "# Just markdown\n\ntext\n"
    expect length(parsed.data.entries) to be 0
end
test "parse frontmatter reports missing delimiters and invalid lines"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set missing to AppSsg.parse_frontmatter("---\ntitle: Broken\nbody\n")
    expect missing.ok to be no
    expect missing.has_frontmatter to be yes
    expect contains(missing.message, "closing") to be yes
    set invalid to AppSsg.parse_frontmatter("---\nnot a key value\n---\ntext\n")
    expect invalid.ok to be no
    expect contains(invalid.message, "Invalid frontmatter line") to be yes
end
test "parse frontmatter normalizes CRLF and escaped strings"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set parsed to AppSsg.parse_frontmatter("---\r\ntitle: \"line\\nnext\"\r\n---\r\nBody\r\n")
    expect parsed.ok to be yes
    expect AppSsg.map_get(parsed.data, "title").value to be "line\nnext"
    expect parsed.body to be "Body"
end
test "render markdown headings paragraphs and setext headings"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    expect AppSsg.render_markdown("# One\n\nText\n\n## Two ##\n") to be "<h1>One</h1>\n<p>Text</p>\n<h2>Two</h2>"
    expect AppSsg.render_markdown("Title\n=====\n\nSub\n---\n") to be "<h1>Title</h1>\n<h2>Sub</h2>"
end
test "render markdown emphasis strong and inline code"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set source to "**bold** *em* ***both*** and `a < b`\n"
    set expected to "<p><strong>bold</strong> <em>em</em> <em><strong>both</strong></em> and <code>a &lt; b</code></p>"
    expect AppSsg.render_markdown(source) to be expected
    expect AppSsg.render_markdown("\\*not em\\* & < >\n") to be "<p>*not em* &amp; &lt; &gt;</p>"
end
test "render markdown links images autolinks and hard breaks"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set source to "[link](https://example.com \"Title\") and ![alt](img.png)\n"
    set expected to "<p><a href=\"https://example.com\" title=\"Title\">link</a> and <img src=\"img.png\" alt=\"alt\" /></p>"
    expect AppSsg.render_markdown(source) to be expected
    expect AppSsg.render_markdown("<https://example.com> <me@example.com>\n") to be "<p><a href=\"https://example.com\">https://example.com</a> <a href=\"mailto:me@example.com\">me@example.com</a></p>"
    expect AppSsg.render_markdown("one  \ntwo\n") to be "<p>one<br />\ntwo</p>"
end
test "render markdown fences block quotes and thematic breaks"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set fenced to "```redblue\nsay \"hi\" & <x>\n```\n"
    expect AppSsg.render_markdown(fenced) to be "<pre><code class=\"language-redblue\">say \"hi\" &amp; &lt;x&gt;\n</code></pre>"
    expect AppSsg.render_markdown("> quote\n> more\n") to be "<blockquote>\n<p>quote\nmore</p>\n</blockquote>"
    expect AppSsg.render_markdown("***\n\n___\n") to be "<hr />\n<hr />"
    expect AppSsg.render_markdown("    code <x>\n") to be "<pre><code>code &lt;x&gt;\n</code></pre>"
end
test "render markdown unordered ordered and nested lists"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    expect AppSsg.render_markdown("- one\n- two\n") to be "<ul>\n<li>one</li>\n<li>two</li>\n</ul>"
    expect AppSsg.render_markdown("3. three\n4. four\n") to be "<ol start=\"3\">\n<li>three</li>\n<li>four</li>\n</ol>"
    set nested to "- a\n  - b\n- c\n"
    set expected to "<ul>\n<li>a\n<ul>\n<li>b</li>\n</ul>\n</li>\n<li>c</li>\n</ul>"
    expect AppSsg.render_markdown(nested) to be expected
    set deep to "- a\n  - b\n    - c\n- d\n"
    set deep_expected to "<ul>\n<li>a\n<ul>\n<li>b\n<ul>\n<li>c</li>\n</ul>\n</li>\n</ul>\n</li>\n<li>d</li>\n</ul>"
    expect AppSsg.render_markdown(deep) to be deep_expected
end
test "render template variables escaping and raw values"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set context to AppSsg.map_new(nothing)
    set context to AppSsg.map_put(context, "title", "<Hello>")
    set context to AppSsg.map_put(context, "body", "<b>raw</b>")
    set template to "<h1>" + tlb + tlb + " title " + trb + trb + "</h1>" + tlb + tlb + tlb + " body " + trb + trb + trb
    set rendered to AppSsg.render_template(template, context, nothing)
    expect rendered.ok to be yes
    expect rendered.output to be "<h1>&lt;Hello&gt;</h1><b>raw</b>"
end
test "render template nested lookups and dynamic values"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set site to AppSsg.map_new(nothing)
    set site to AppSsg.map_put(site, "name", "Demo")
    set context to AppSsg.map_new(nothing)
    set context to AppSsg.map_put(context, "site", site)
    set context to AppSsg.map_put(context, "items", ["a", "b"])
    set template to tlb + tlb + " site.name " + trb + trb + " " + tlb + tlb + " items.1 " + trb + trb + " " + tlb + tlb + " items.0 " + trb + trb
    set rendered to AppSsg.render_template(template, context, nothing)
    expect rendered.ok to be yes
    expect rendered.output to be "Demo b a"
end
test "render template if else and loops with loop metadata"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set context to AppSsg.map_new(nothing)
    set context to AppSsg.map_put(context, "show", no)
    set context to AppSsg.map_put(context, "items", ["a", "b", "c"])
    set template to tlb + "% if show %" + trb + "yes" + tlb + "% else %" + trb + "no" + tlb + "% endif %" + trb + tlb + "% for item in items %" + trb + tlb + tlb + " loop.index " + trb + trb + ":" + tlb + tlb + " item " + trb + trb + ":" + tlb + tlb + " loop.first " + trb + trb + ":" + tlb + tlb + " loop.last " + trb + trb + ";" + tlb + "% endfor %" + trb
    set rendered to AppSsg.render_template(template, context, nothing)
    expect rendered.ok to be yes
    expect rendered.output to be "no1:a:yes:no;2:b:no:no;3:c:no:yes;"
end
test "render template expressions and filters"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set context to AppSsg.map_new(nothing)
    set context to AppSsg.map_put(context, "count", 2)
    set context to AppSsg.map_put(context, "name", " redblue ")
    set context to AppSsg.map_put(context, "items", ["b", "c", "a"])
    set context to AppSsg.map_put(context, "allowed", [1, 2, 3])
    set template to tlb + "% if count >= 2 and count in allowed %" + trb + "big" + tlb + "% endif %" + trb + " " + tlb + tlb + " name | trim | upper " + trb + trb + " " + tlb + tlb + " items | join(\"-\") " + trb + trb + " " + tlb + tlb + " missing | default(\"fallback\") " + trb + trb + " " + tlb + tlb + " \"abc\" | length " + trb + trb
    set rendered to AppSsg.render_template(template, context, nothing)
    expect rendered.ok to be yes
    expect rendered.output to be "big REDBLUE b-c-a fallback 3"
    expect AppSsg.eval_expr("count in [1, 2, 3]", context) to be yes
    expect AppSsg.eval_expr("4 in [1, 2, 3]", context) to be no
end
test "render template includes partials and ignores comments"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set partials to AppSsg.map_new(nothing)
    set partials to AppSsg.map_put(partials, "header", "<header>" + tlb + tlb + " page.title " + trb + trb + "</header>")
    set context to AppSsg.map_new(nothing)
    set context to AppSsg.map_put(context, "page", AppSsg.map_from_record({title: "Hi"}))
    set template to tlb + "# hidden #" + trb + tlb + "% include \"header\" %" + trb + "<main>ok</main>"
    set rendered to AppSsg.render_template(template, context, partials)
    expect rendered.ok to be yes
    expect rendered.output to be "<header>Hi</header><main>ok</main>"
end
test "render template reports unclosed blocks"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set rendered to AppSsg.render_template(tlb + "% if yes %" + trb + "body", AppSsg.map_new(nothing), nothing)
    expect rendered.ok to be no
    expect contains(rendered.message, "Unclosed if") to be yes
    set missing_for to AppSsg.render_template(tlb + "% for item in items %" + trb + "x", AppSsg.map_new(nothing), nothing)
    expect missing_for.ok to be no
    expect contains(missing_for.message, "Unclosed for") to be yes
end
test "slugify and derive title produce stable names"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    expect AppSsg.slugify("Hello, World!") to be "hello-world"
    expect AppSsg.slugify("  --  ") to be "page"
    expect AppSsg.derive_title("hello_world") to be "Hello World"
    expect AppSsg.derive_title("") to be "Page"
end
test "build site renders sorted pages with defaults and inline layout"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set layout_source to "<html><h1>" + tlb + tlb + " page.title " + trb + trb + "</h1>" + tlb + tlb + tlb + " content " + trb + trb + trb + "</html>"
    set options to {content_dir: "tests/fixtures/content", output_dir: "tests/fixtures/public", layout_source: layout_source, write: no, drafts: no, site: AppSsg.map_new(nothing)}
    set built to AppSsg.build_site(options)
    expect built.ok to be yes
    expect length(built.pages) to be 2
    expect AppSsg.map_get(built.pages[0], "slug").value to be "about"
    expect AppSsg.map_get(built.pages[0], "title").value to be "About"
    expect AppSsg.map_get(built.pages[1], "slug").value to be "index"
    expect AppSsg.map_get(built.pages[1], "output").value to be "index.html"
    expect AppSsg.map_get(built.pages[1], "url").value to be "/index.html"
    expect built.outputs to be ["tests/fixtures/public/about.html", "tests/fixtures/public/index.html"]
    expect contains(AppSsg.map_get(built.pages[0], "content").value, "<p>About <em>us</em>.</p>") to be yes
    expect contains(AppSsg.map_get(built.pages[1], "content").value, "<h1>Welcome</h1>") to be yes
end
test "build site includes drafts on request and reads date prefixes"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set options to {content_dir: "tests/fixtures/content", output_dir: "tests/fixtures/public", layout_source: "", write: no, drafts: yes}
    set built to AppSsg.build_site(options)
    expect built.ok to be yes
    expect length(built.pages) to be 3
    expect AppSsg.map_get(built.pages[1], "slug").value to be "first-post"
    expect AppSsg.map_get(built.pages[1], "date").value to be "2024-01-02"
    expect AppSsg.map_get(built.pages[1], "url").value to be "/first-post.html"
end
test "build site honors page layout overrides and explicit output"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set content_dir to "tests/fixtures/content"
    set path to "tests/fixtures/content/custom.md"
    files.write(path, "---\ntitle: Custom\nslug: special\noutput: nested/custom.html\nurl: /special/\n---\n# Custom\n")
    set layout_path to "tests/fixtures/custom_layout.html"
    files.write(layout_path, "<main>" + tlb + tlb + " page.title " + trb + trb + ":" + tlb + tlb + tlb + " content " + trb + trb + trb + "</main>")
    set options to {content_dir: content_dir, output_dir: "tests/fixtures/public", layout_source: "", write: no, layout: "tests/fixtures/layout.html", drafts: no}
    set built to AppSsg.build_site(options)
    expect built.ok to be yes
    expect length(built.pages) to be 3
    set custom to nothing
    for each page in built.pages
        if AppSsg.map_get(page, "slug").value is "special" then
            set custom to page
        end
    end
    expect custom is not nothing to be yes
    expect AppSsg.map_get(custom, "output").value to be "nested/custom.html"
    expect AppSsg.map_get(custom, "url").value to be "/special/"
    files.delete(path)
    files.delete(layout_path)
end
test "build site reports missing content and missing layout"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set missing to AppSsg.build_site({content_dir: "tests/fixtures/does-not-exist", write: no})
    expect missing.ok to be no
    expect contains(missing.errors[0], "Content directory not found") to be yes
    set no_layout to AppSsg.build_site({content_dir: "tests/fixtures/content", output_dir: "tests/fixtures/public", layout: "tests/fixtures/missing-layout.html", write: no})
    expect no_layout.ok to be no
    expect contains(no_layout.errors[0], "Layout not found") to be yes
end
test "build site writes files when the output directory exists"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set output to "tests/fixtures/public/about.html"
    if files.exists(output) then
        files.delete(output)
    end
    set options to {content_dir: "tests/fixtures/content", output_dir: "tests/fixtures/public", layout_source: "<html>" + tlb + tlb + tlb + " content " + trb + trb + trb + "</html>", write: yes, drafts: yes}
    set built to AppSsg.build_site(options)
    expect built.ok to be yes
    expect files.exists(output) to be yes
    expect contains(files.read(output), "<p>About <em>us</em>.</p>") to be yes
    for each path in built.outputs
        if files.exists(path) then
            files.delete(path)
        end
    end
end
test "render command reads a markdown file and applies a layout"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set result to AppSsg.run_command(["render", "tests/fixtures/content/index.md"])
    expect result.ok to be yes
    expect contains(result.output, "<h1>Welcome</h1>") to be yes
    expect contains(result.output, "title: Home") to be no
    set layout to "tests/fixtures/render_layout.html"
    files.write(layout, "<article><h2>" + tlb + tlb + " page.title " + trb + trb + "</h2>" + tlb + tlb + tlb + " content " + trb + trb + trb + "</article>")
    set with_layout to AppSsg.run_command(["render", "tests/fixtures/content/index.md", "--layout", layout])
    expect with_layout.ok to be yes
    expect starts_with(with_layout.output, "<article><h2>Home</h2>") to be yes
    files.delete(layout)
end
test "build command supports options and dry run"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set result to AppSsg.run_command(["build", "--content", "tests/fixtures/content", "--output", "tests/fixtures/public", "--layout", "tests/fixtures/layout.html", "--drafts", "--dry-run", "--site", "name=Demo"])
    expect result.ok to be yes
    expect result.output to be "Built 3 page(s)."
    expect files.exists("tests/fixtures/public/about.html") to be no
end
test "usage and cli errors are descriptive"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set text to AppSsg.usage()
    expect contains(text, "app-ssg") to be yes
    expect contains(text, "frontmatter") to be yes
    expect AppSsg.run_command(["help"]).ok to be yes
    expect AppSsg.run_command([]).ok to be no
    expect AppSsg.run_command(["nope"]).ok to be no
    expect AppSsg.run_command(["build", "--bogus"]).ok to be no
    expect AppSsg.run_command(["render"]).ok to be no
end
test "html escaping handles attributes and values"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    expect AppSsg.escape_html("<a & b>") to be "&lt;a &amp; b&gt;"
    expect AppSsg.escape_attr("a\"b'c<d>&") to be "a&quot;b&#39;c&lt;d&gt;&amp;"
    expect AppSsg.escape_html(nothing) to be ""
    expect AppSsg.to_text_value(yes) to be "yes"
end
