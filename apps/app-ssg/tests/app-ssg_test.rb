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
test "slice two value helpers escape truncate and format dates"
    import AppSsg
    expect AppSsg.xml_escape("<a & \"b\">'") to be "&lt;a &amp; &quot;b&quot;&gt;&#39;"
    expect AppSsg.html_to_text("<p>Hi <b>there</b> &amp; bye</p>") to be "Hi there & bye"
    expect AppSsg.truncate_text("abcdef", 3) to be "abc..."
    expect AppSsg.truncate_text("abc", 0) to be "abc"
    expect AppSsg.date_iso("2024-01-02T03:04:05Z") to be "2024-01-02"
    expect AppSsg.date_iso("bad") to be ""
    expect AppSsg.date_rfc822("2024-01-02") to be "Tue, 02 Jan 2024 00:00:00 +0000"
    expect AppSsg.url_absolute("https://example.com/", "/blog/post.html") to be "https://example.com/blog/post.html"
    expect AppSsg.url_absolute("", "post.html") to be "/post.html"
end
test "slice two taxonomy grouping slugging and output paths"
    import AppSsg
    set page_one to AppSsg.map_new(nothing)
    set page_one to AppSsg.map_put(page_one, "title", "One")
    set page_one to AppSsg.map_put(page_one, "slug", "one")
    set page_one to AppSsg.map_put(page_one, "url", "/one.html")
    set page_one to AppSsg.map_put(page_one, "date", "2024-01-02")
    set page_one to AppSsg.map_put(page_one, "tags", ["Red", "blue"])
    set page_one to AppSsg.map_put(page_one, "categories", "News, Updates")
    set page_two to AppSsg.map_new(nothing)
    set page_two to AppSsg.map_put(page_two, "title", "Two")
    set page_two to AppSsg.map_put(page_two, "slug", "two")
    set page_two to AppSsg.map_put(page_two, "url", "/two.html")
    set page_two to AppSsg.map_put(page_two, "tags", "blue")
    set terms to AppSsg.collect_taxonomies([page_one, page_two], {taxonomies: "tags,categories"})
    expect length(terms) to be 4
    expect terms[0].taxonomy to be "categories"
    expect terms[0].label to be "News"
    expect terms[0].slug to be "news"
    expect length(terms[0].pages) to be 1
    expect terms[2].taxonomy to be "tags"
    expect terms[2].label to be "blue"
    expect terms[2].slug to be "blue"
    expect length(terms[2].pages) to be 2
    set built to AppSsg.build_taxonomy_pages([page_one, page_two], {taxonomy: "tags", taxonomy_flat: yes})
    expect length(built.pages) to be 3
    expect contains(AppSsg.map_get(built.pages[0], "content").value, "<a href=\"/tags-blue.html\">blue</a>") to be yes
    expect AppSsg.taxonomy_output_path("tags", "red", {taxonomy_flat: yes}, no) to be "tags-red.html"
    expect AppSsg.taxonomy_output_path("tags", "", {taxonomy_flat: yes}, yes) to be "tags-index.html"
end
test "slice two rss feed escapes filters drafts and sorts by date"
    import AppSsg
    set alpha to AppSsg.map_new(nothing)
    set alpha to AppSsg.map_put(alpha, "title", "<Alpha & Co>")
    set alpha to AppSsg.map_put(alpha, "url", "/alpha.html")
    set alpha to AppSsg.map_put(alpha, "date", "2024-01-02")
    set alpha to AppSsg.map_put(alpha, "content", "<p>Hello &amp; bye</p>")
    set alpha to AppSsg.map_put(alpha, "tags", ["news"])
    set newer_draft to AppSsg.map_new(nothing)
    set newer_draft to AppSsg.map_put(newer_draft, "title", "Draft")
    set newer_draft to AppSsg.map_put(newer_draft, "url", "/draft.html")
    set newer_draft to AppSsg.map_put(newer_draft, "date", "2025-01-02")
    set newer_draft to AppSsg.map_put(newer_draft, "draft", yes)
    set feed to AppSsg.render_feed([alpha, newer_draft], {feed_title: "T & T", base_url: "https://example.com", feed_limit: 0})
    expect feed.ok to be yes
    expect feed.count to be 1
    expect contains(feed.output, "<title>T &amp; T</title>") to be yes
    expect contains(feed.output, "<title>&lt;Alpha &amp; Co&gt;</title>") to be yes
    expect contains(feed.output, "<link>https://example.com/alpha.html</link>") to be yes
    expect contains(feed.output, "<pubDate>Tue, 02 Jan 2024 00:00:00 +0000</pubDate>") to be yes
    expect contains(feed.output, "<category>news</category>") to be yes
    expect contains(feed.output, "Draft") to be no
end
test "slice two sitemap dedupes urls skips drafts and emits lastmod"
    import AppSsg
    set one to AppSsg.map_new(nothing)
    set one to AppSsg.map_put(one, "url", "/one.html")
    set one to AppSsg.map_put(one, "date", "2024-01-02")
    set duplicate to AppSsg.map_new(nothing)
    set duplicate to AppSsg.map_put(duplicate, "url", "/one.html")
    set draft_page to AppSsg.map_new(nothing)
    set draft_page to AppSsg.map_put(draft_page, "url", "/draft.html")
    set draft_page to AppSsg.map_put(draft_page, "draft", yes)
    set map to AppSsg.render_sitemap([one, duplicate, draft_page], {base_url: "https://example.com"})
    expect map.ok to be yes
    expect map.count to be 1
    expect contains(map.output, "<loc>https://example.com/one.html</loc>") to be yes
    expect contains(map.output, "<lastmod>2024-01-02</lastmod>") to be yes
    expect contains(map.output, "draft.html") to be no
end
test "slice two build emits taxonomy feed and sitemap artifacts with cache"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set output_dir to "tests/fixtures/public"
    set cache_file to "tests/fixtures/public/.slice2-cache.json"
    if files.exists(cache_file) then
        files.delete(cache_file)
    end
    set layout_source to "<html>" + tlb + tlb + tlb + " content " + trb + trb + trb + "</html>"
    set options to {content_dir: "tests/fixtures/content", output_dir: output_dir, layout_source: layout_source, write: yes, drafts: no, cache: yes, cache_path: cache_file, taxonomy: yes, taxonomy_flat: yes, feed: yes, sitemap: yes, base_url: "https://example.com"}
    set first to AppSsg.build_site(options)
    expect first.ok to be yes
    expect length(first.rebuilt) to be 2
    expect length(first.skipped) to be 0
    expect length(first.taxonomy_pages) to be 4
    set first_outputs_text to join(first.outputs, ",")
    expect contains(first_outputs_text, output_dir + "/feed.xml") to be yes
    expect contains(first_outputs_text, output_dir + "/sitemap.xml") to be yes
    expect contains(first_outputs_text, output_dir + "/tags-index.html") to be yes
    expect files.exists(output_dir + "/feed.xml") to be yes
    expect files.exists(output_dir + "/sitemap.xml") to be yes
    expect files.exists(cache_file) to be yes
    set second to AppSsg.build_site(options)
    expect second.ok to be yes
    expect length(second.rebuilt) to be 0
    expect length(second.skipped) to be 2
    expect contains(files.read(output_dir + "/feed.xml"), "https://example.com/about.html") to be yes
    expect contains(files.read(output_dir + "/sitemap.xml"), "<loc>https://example.com/about.html</loc>") to be yes
    for each path in second.outputs
        if files.exists(path) then
            files.delete(path)
        end
    end
    if files.exists(cache_file) then
        files.delete(cache_file)
    end
end
test "slice two incremental build rebuilds changed sources and prunes removed ones"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set output_dir to "tests/fixtures/public"
    set cache_file to "tests/fixtures/public/.slice2-incremental.json"
    set temp_path to "tests/fixtures/content/cache-temp.md"
    set temp_output to output_dir + "/cache-temp.html"
    if files.exists(cache_file) then
        files.delete(cache_file)
    end
    files.write(temp_path, "---\ntitle: Cache Temp\n---\n# First\n")
    set layout_source to "<html>" + tlb + tlb + tlb + " content " + trb + trb + trb + "</html>"
    set options to {content_dir: "tests/fixtures/content", output_dir: output_dir, layout_source: layout_source, write: yes, drafts: no, cache: yes, cache_path: cache_file, prune: yes}
    set first to AppSsg.build_site(options)
    expect first.ok to be yes
    expect contains(first.rebuilt, temp_path) to be yes
    expect files.exists(temp_output) to be yes
    files.write(temp_path, "---\ntitle: Cache Temp\n---\n# Second\n")
    set second to AppSsg.build_site(options)
    expect second.ok to be yes
    expect contains(second.rebuilt, temp_path) to be yes
    expect length(second.skipped) to be 2
    expect contains(files.read(temp_output), "<h1>Second</h1>") to be yes
    files.delete(temp_path)
    set third to AppSsg.build_site(options)
    expect third.ok to be yes
    expect contains(third.removed, temp_path) to be yes
    expect files.exists(temp_output) to be no
    for each path in third.outputs
        if files.exists(path) then
            files.delete(path)
        end
    end
    if files.exists(cache_file) then
        files.delete(cache_file)
    end
end
test "slice two watch detects unchanged snapshots and dependency impacts"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set layout_source to "<html>" + tlb + tlb + tlb + " content " + trb + trb + trb + "</html>"
    set options to {content_dir: "tests/fixtures/content", output_dir: "tests/fixtures/public", layout_source: layout_source, write: no, drafts: no, cache: yes}
    set first to AppSsg.watch_tick(options, nothing)
    expect first.ok to be yes
    expect first.iteration to be 1
    expect length(first.changes) > 0 to be yes
    expect contains(first.changed, "tests/fixtures/content/about.md") to be yes
    set second to AppSsg.watch_tick(options, first)
    expect second.ok to be yes
    expect second.iteration to be 2
    expect length(second.changes) to be 0
    set deps to [{source: "tests/fixtures/content/about.md", deps: ["tests/fixtures/content/about.md", "tests/fixtures/layout.html", "@site"]}]
    set changes to [{path: "tests/fixtures/layout.html", kind: "layout", status: "modified"}]
    expect AppSsg.affected_sources(changes, deps) to be ["tests/fixtures/content/about.md"]
    set removed_changes to [{path: "tests/fixtures/content/gone.md", kind: "content", status: "removed"}]
    expect AppSsg.affected_sources(removed_changes, deps) to be ["tests/fixtures/content/gone.md"]
end
test "slice two cli supports artifact flags and watch once"
    import AppSsg
    set build_result to AppSsg.run_command(["build", "--content", "tests/fixtures/content", "--output", "tests/fixtures/public", "--layout", "tests/fixtures/layout.html", "--taxonomy", "tags", "--taxonomy-flat", "--feed", "--sitemap", "--base-url", "https://example.com", "--dry-run"])
    expect build_result.ok to be yes
    expect contains(build_result.output, "Built") to be yes
    set watch_result to AppSsg.run_command(["watch", "--content", "tests/fixtures/content", "--output", "tests/fixtures/public", "--layout", "tests/fixtures/layout.html", "--once", "--dry-run"])
    expect watch_result.ok to be yes
    expect contains(watch_result.output, "Watched") to be yes
    set bad_option to AppSsg.run_command(["build", "--cache-file"])
    expect bad_option.ok to be no
end

test "template validation rejects malformed expressions and blocks"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set context to AppSsg.map_new(nothing)
    set context to AppSsg.map_put(context, "count", 2)
    set context to AppSsg.map_put(context, "name", "demo")
    set context to AppSsg.map_put(context, "items", [])
    for each expression in ["count >", "count and", "(count > 1", "not", "in"]
        set rendered to AppSsg.render_template(tlb + "% if " + expression + " %" + trb + "x" + tlb + "% endif %" + trb, context, nothing)
        expect rendered.ok to be no
        expect contains(rendered.message, "Invalid expression") to be yes
    end
    set mixed to AppSsg.render_template(tlb + "% if name < count %" + trb + "x" + tlb + "% endif %" + trb, context, nothing)
    expect mixed.ok to be yes
    expect mixed.output to be ""
    set malformed_var to AppSsg.render_template(tlb + tlb + " count > " + trb + trb, context, nothing)
    expect malformed_var.ok to be no
    expect contains(malformed_var.message, "Invalid expression") to be yes
    for each body in ["else", "endif", "endfor"]
        set rendered to AppSsg.render_template(tlb + "% " + body + " %" + trb + "x", context, nothing)
        expect rendered.ok to be no
        expect contains(rendered.message, "Unexpected " + body + " tag.") to be yes
    end
    set mismatched to AppSsg.render_template(tlb + "% if yes %" + trb + tlb + "% for item in items %" + trb + tlb + "% endif %" + trb + tlb + "% endfor %" + trb, context, nothing)
    expect mismatched.ok to be no
    expect contains(mismatched.message, "Unexpected endif") to be yes
    set partials to AppSsg.map_new(nothing)
    set partials to AppSsg.map_put(partials, "broken", tlb + "% if count > %" + trb + "x" + tlb + "% endif %" + trb)
    set included to AppSsg.render_template(tlb + "% include \"broken\" %" + trb, context, partials)
    expect included.ok to be no
    expect contains(included.message, "Invalid expression") to be yes
end
test "render markdown handles parentheses and titles in links"
    import AppSsg
    expect AppSsg.render_markdown("[wiki](https://en.wikipedia.org/wiki/Foo_(bar))\n") to be "<p><a href=\"https://en.wikipedia.org/wiki/Foo_(bar)\">wiki</a></p>"
    expect AppSsg.render_markdown("[deep](https://example.com/a_(b_(c)))\n") to be "<p><a href=\"https://example.com/a_(b_(c))\">deep</a></p>"
    expect AppSsg.render_markdown("[t](https://example.com \"a ) title\")\n") to be "<p><a href=\"https://example.com\" title=\"a ) title\">t</a></p>"
    expect AppSsg.render_markdown("![alt](img_(1).png \"fig )\")\n") to be "<p><img src=\"img_(1).png\" alt=\"alt\" title=\"fig )\" /></p>"
end
test "render markdown keeps blank separated list items in one loose list"
    import AppSsg
    set unordered to AppSsg.render_markdown("- a\n\n- b\n")
    expect unordered to be "<ul>\n<li>\n<p>a</p>\n</li>\n<li>\n<p>b</p>\n</li>\n</ul>"
    set ordered to AppSsg.render_markdown("1. a\n\n2. b\n")
    expect ordered to be "<ol>\n<li>\n<p>a</p>\n</li>\n<li>\n<p>b</p>\n</li>\n</ol>"
    set separate to AppSsg.render_markdown("- a\n\n* b\n")
    expect contains(separate, "<ul>\n<li>a</li>\n</ul>") to be yes
    expect contains(separate, "<ul>\n<li>b</li>\n</ul>") to be yes
end
test "date validation rejects impossible calendar dates"
    import AppSsg
    expect AppSsg.date_iso("2024-02-29") to be "2024-02-29"
    expect AppSsg.date_iso("2023-02-29") to be ""
    expect AppSsg.date_iso("2024-04-31") to be ""
    expect AppSsg.date_iso("2024-99-99") to be ""
    expect AppSsg.date_rfc822("2024-02-30") to be ""
    set page to AppSsg.map_new(nothing)
    set page to AppSsg.map_put(page, "title", "Bad Date")
    set page to AppSsg.map_put(page, "url", "/bad.html")
    set page to AppSsg.map_put(page, "date", "2024-02-30")
    set feed to AppSsg.render_feed([page], {base_url: "https://example.com"})
    expect contains(feed.output, "2024-02-30") to be no
    expect contains(feed.output, "<pubDate>") to be no
    set sitemap to AppSsg.render_sitemap([page], {base_url: "https://example.com"})
    expect contains(sitemap.output, "2024-02-30") to be no
    expect contains(sitemap.output, "<lastmod>") to be no
end
test "build site rejects duplicate slugs outputs and punctuated titles"
    import AppSsg
    set duplicate to AppSsg.build_site({content_dir: "tests/fixtures/duplicates", output_dir: "tests/fixtures/public", layout_source: "", write: no})
    expect duplicate.ok to be no
    expect duplicate.message to be "Duplicate page output(s)."
    expect length(duplicate.errors) to be 2
    expect contains(duplicate.errors[0], "Duplicate page slug 'same'") to be yes
    expect contains(duplicate.errors[1], "Duplicate page output 'same.html'") to be yes
    set shared to AppSsg.build_site({content_dir: "tests/fixtures/duplicate-output", output_dir: "tests/fixtures/public", layout_source: "", write: no})
    expect shared.ok to be no
    expect length(shared.errors) to be 1
    expect contains(shared.errors[0], "Duplicate page output 'shared.html'") to be yes
    set punctuation to AppSsg.build_site({content_dir: "tests/fixtures/punctuation", output_dir: "tests/fixtures/public", layout_source: "", write: no})
    expect punctuation.ok to be no
    expect contains(punctuation.errors[0], "Duplicate page slug 'page'") to be yes
end
test "cli validates numeric options content files and messages"
    import AppSsg
    for each args in [["build", "--feed-limit", "abc", "--dry-run"], ["watch", "--iterations", "abc", "--once", "--dry-run"], ["watch", "--interval", "nope", "--once", "--dry-run"]]
        set result to AppSsg.run_command(args)
        expect result.ok to be no
        expect contains(result.message, "Invalid numeric value") to be yes
    end
    set file_content to AppSsg.run_command(["build", "--content", "tests/fixtures/content/index.md", "--dry-run"])
    expect file_content.ok to be no
    expect contains(file_content.message, "Content path is not a directory") to be yes
    set deduped to AppSsg.run_command(["build", "--content", "tests/fixtures/does-not-exist", "--dry-run"])
    expect deduped.ok to be no
    expect deduped.message to be "Content directory not found: tests/fixtures/does-not-exist"
end
test "partials dir loads nested stems and records dependencies"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set loaded to AppSsg.load_partials_dir("tests/fixtures/partials", nothing)
    expect loaded.ok to be yes
    expect AppSsg.map_get(loaded.partials, "card").found to be yes
    expect AppSsg.map_get(loaded.partials, "header").found to be yes
    expect contains(AppSsg.map_get(loaded.partials, "header").value, "Nested") to be yes
    expect AppSsg.map_get(loaded.files, "header").value to be "tests/fixtures/partials/nested/header.html"
    set layout_source to "<main>" + tlb + "% include \"header\" %" + trb + tlb + tlb + tlb + " content " + trb + trb + trb + "</main>"
    expect AppSsg.template_include_names(layout_source, loaded.partials, []) to be ["header"]
    set deps to AppSsg.page_dependencies("tests/fixtures/content/about.md", "layout.html", layout_source, loaded.partials, loaded.files)
    expect contains(deps, "tests/fixtures/partials/nested/header.html") to be yes
    set built to AppSsg.build_site({content_dir: "tests/fixtures/content", output_dir: "tests/fixtures/public", layout_source: layout_source, write: yes, drafts: no, partials_dir: "tests/fixtures/partials"})
    expect built.ok to be yes
    expect contains(files.read("tests/fixtures/public/about.html"), "<header>Nested About</header>") to be yes
    expect contains(built.dependencies[0].deps, "tests/fixtures/partials/nested/header.html") to be yes
    for each path in built.outputs
        if files.exists(path) then
            files.delete(path)
        end
    end
    set missing to AppSsg.build_site({content_dir: "tests/fixtures/content", output_dir: "tests/fixtures/public", layout_source: "", write: no, drafts: no, partials_dir: "tests/fixtures/missing-partials"})
    expect missing.ok to be no
    expect contains(missing.errors[0], "Partials directory not found") to be yes
end
test "incremental build rebuilds when an included partial changes"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set partial_path to "tests/fixtures/partials-runtime/header.html"
    set cache_file to "tests/fixtures/public/.partials-cache.json"
    set output_dir to "tests/fixtures/public"
    files.write(partial_path, "<header>One</header>")
    set layout_source to "<main>" + tlb + "% include \"header\" %" + trb + tlb + tlb + tlb + " content " + trb + trb + trb + "</main>"
    set options to {content_dir: "tests/fixtures/content", output_dir: output_dir, layout_source: layout_source, write: yes, drafts: no, cache: yes, cache_path: cache_file, partials_dir: "tests/fixtures/partials-runtime"}
    set first to AppSsg.build_site(options)
    expect first.ok to be yes
    expect length(first.rebuilt) to be 2
    set second to AppSsg.build_site(options)
    expect second.ok to be yes
    expect length(second.rebuilt) to be 0
    expect length(second.skipped) to be 2
    files.write(partial_path, "<header>Two</header>")
    set third to AppSsg.build_site(options)
    expect third.ok to be yes
    expect length(third.rebuilt) to be 2
    expect contains(files.read(output_dir + "/about.html"), "<header>Two</header>") to be yes
    for each path in third.outputs
        if files.exists(path) then
            files.delete(path)
        end
    end
    if files.exists(cache_file) then
        files.delete(cache_file)
    end
    if files.exists(partial_path) then
        files.delete(partial_path)
    end
end
test "cache loading tolerates corruption version mismatch empty files and write failures"
    import AppSsg
    set corrupt_path to "tests/fixtures/public/.corrupt-cache.json"
    set version_path to "tests/fixtures/public/.version-cache.json"
    set empty_path to "tests/fixtures/public/.empty-cache.json"
    files.write(corrupt_path, "{not json")
    set corrupt to AppSsg.cache_load(corrupt_path)
    expect corrupt.ok to be yes
    expect length(corrupt.cache.entries) to be 0
    expect contains(corrupt.message, "Ignoring invalid cache") to be yes
    files.write(version_path, "{\"version\": 999, \"entries\": [], \"artifacts\": [], \"sources\": []}")
    set version to AppSsg.cache_load(version_path)
    expect version.ok to be yes
    expect length(version.cache.entries) to be 0
    expect contains(version.message, "another version") to be yes
    files.write(empty_path, "")
    set empty to AppSsg.cache_load(empty_path)
    expect empty.ok to be yes
    expect empty.message to be ""
    expect length(empty.cache.entries) to be 0
    set saved to AppSsg.cache_save("tests/fixtures/missing-cache-dir/cache.json", empty.cache)
    expect saved.ok to be no
    expect contains(saved.message, "Cannot write cache") to be yes
    files.delete(corrupt_path)
    files.delete(version_path)
    files.delete(empty_path)
end
test "build handles empty content and custom feed and sitemap paths"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set empty_output to "tests/fixtures/public"
    set feed_path to "empty-feed.xml"
    set sitemap_path to "empty-sitemap.xml"
    set empty to AppSsg.build_site({content_dir: "tests/fixtures/empty-content", output_dir: empty_output, layout_source: "", write: yes, drafts: no, feed: yes, feed_path: feed_path, sitemap: yes, sitemap_path: sitemap_path, base_url: "https://example.com"})
    expect empty.ok to be yes
    expect length(empty.pages) to be 0
    expect length(empty.outputs) to be 2
    expect files.exists(empty_output + "/" + feed_path) to be yes
    expect files.exists(empty_output + "/" + sitemap_path) to be yes
    expect contains(files.read(empty_output + "/" + feed_path), "<channel>") to be yes
    expect contains(files.read(empty_output + "/" + feed_path), "<item>") to be no
    expect contains(files.read(empty_output + "/" + sitemap_path), "<url>") to be no
    for each path in empty.outputs
        if files.exists(path) then
            files.delete(path)
        end
    end
    set custom_feed to "custom-feed.xml"
    set custom_sitemap to "custom-sitemap.xml"
    set built to AppSsg.build_site({content_dir: "tests/fixtures/content", output_dir: empty_output, layout_source: "", write: yes, drafts: no, feed: yes, feed_path: custom_feed, sitemap: yes, sitemap_path: custom_sitemap, base_url: "https://example.com"})
    expect built.ok to be yes
    expect contains(built.outputs, empty_output + "/" + custom_feed) to be yes
    expect contains(built.outputs, empty_output + "/" + custom_sitemap) to be yes
    expect files.exists(empty_output + "/" + custom_feed) to be yes
    expect files.exists(empty_output + "/" + custom_sitemap) to be yes
    for each path in built.outputs
        if files.exists(path) then
            files.delete(path)
        end
    end
end
test "taxonomy pages respect nested directories custom layouts and sitemap"
    import AppSsg
    set sitemap_url to "https://example.com"
    set nested to AppSsg.build_site({content_dir: "tests/fixtures/content", output_dir: "tests/fixtures/nested-tax", layout_source: "", write: yes, drafts: no, taxonomy: "tags", sitemap: yes, base_url: sitemap_url})
    expect nested.ok to be yes
    expect contains(nested.outputs, "tests/fixtures/nested-tax/tags/index.html") to be yes
    expect contains(nested.outputs, "tests/fixtures/nested-tax/tags/intro.html") to be yes
    set nested_sitemap to files.read("tests/fixtures/nested-tax/sitemap.xml")
    expect contains(nested_sitemap, sitemap_url + "/tags/index.html") to be yes
    expect contains(nested_sitemap, sitemap_url + "/tags/intro.html") to be yes
    for each path in nested.outputs
        if files.exists(path) then
            files.delete(path)
        end
    end
    set fallback to AppSsg.build_site({content_dir: "tests/fixtures/content", output_dir: "tests/fixtures/public", layout_source: "", write: no, drafts: no, taxonomy: "tags"})
    expect contains(fallback.outputs, "tests/fixtures/public/tags-index.html") to be yes
    set custom to AppSsg.build_site({content_dir: "tests/fixtures/content", output_dir: "tests/fixtures/taxdir-output", layout_source: "", layout: "none", write: yes, drafts: no, taxonomy: "tags", taxonomy_dir: "tax", taxonomy_layout: "tests/fixtures/taxonomy_layout.html"})
    expect custom.ok to be yes
    expect contains(custom.outputs, "tests/fixtures/taxdir-output/tax/tags/index.html") to be yes
    set custom_index to files.read("tests/fixtures/taxdir-output/tax/tags/index.html")
    expect contains(custom_index, "<section class=\"taxonomy\">") to be yes
    expect contains(custom_index, "/tax/tags/intro.html") to be yes
    for each path in custom.outputs
        if files.exists(path) then
            files.delete(path)
        end
    end
end

test "taxonomy merges case variants and repeated values without duplicate pages"
    import AppSsg
    set page_one to AppSsg.map_new(nothing)
    set page_one to AppSsg.map_put(page_one, "title", "One")
    set page_one to AppSsg.map_put(page_one, "slug", "one")
    set page_one to AppSsg.map_put(page_one, "url", "/one.html")
    set page_one to AppSsg.map_put(page_one, "tags", ["Red", "Red", "red"])
    set page_two to AppSsg.map_new(nothing)
    set page_two to AppSsg.map_put(page_two, "title", "Two")
    set page_two to AppSsg.map_put(page_two, "slug", "two")
    set page_two to AppSsg.map_put(page_two, "url", "/two.html")
    set page_two to AppSsg.map_put(page_two, "tags", ["red"])
    set terms to AppSsg.collect_taxonomies([page_one, page_two], {taxonomies: "tags"})
    expect length(terms) to be 1
    expect terms[0].label to be "Red"
    expect terms[0].slug to be "red"
    expect length(terms[0].pages) to be 2
    set built to AppSsg.build_taxonomy_pages([page_one, page_two], {taxonomy: "tags", taxonomy_flat: yes})
    expect built.ok to be yes
    expect length(built.pages) to be 2
    expect length(built.outputs) to be 2
    expect contains(built.outputs, "tags-index.html") to be yes
    expect contains(built.outputs, "tags-red.html") to be yes
end
test "feed dedupes repeated links skips blank urls and respects the limit"
    import AppSsg
    set first to AppSsg.map_new(nothing)
    set first to AppSsg.map_put(first, "title", "One")
    set first to AppSsg.map_put(first, "url", "/one.html")
    set first to AppSsg.map_put(first, "date", "2024-01-02")
    set duplicate to AppSsg.map_new(nothing)
    set duplicate to AppSsg.map_put(duplicate, "title", "Duplicate")
    set duplicate to AppSsg.map_put(duplicate, "url", "/one.html")
    set blank to AppSsg.map_new(nothing)
    set blank to AppSsg.map_put(blank, "title", "Blank")
    set blank to AppSsg.map_put(blank, "url", "")
    set second to AppSsg.map_new(nothing)
    set second to AppSsg.map_put(second, "title", "Two")
    set second to AppSsg.map_put(second, "url", "/two.html")
    set second to AppSsg.map_put(second, "date", "2024-03-04")
    set feed to AppSsg.render_feed([blank, first, duplicate, second], {base_url: "https://example.com", feed_limit: 0})
    expect feed.ok to be yes
    expect feed.count to be 2
    expect length(text.split(feed.output, "<item>")) - 1 to be 2
    expect contains(feed.output, "https://example.com/one.html") to be yes
    expect contains(feed.output, "https://example.com/two.html") to be yes
    expect contains(feed.output, ">Blank<") to be no
    set limited to AppSsg.render_feed([first, second], {base_url: "https://example.com", feed_limit: 1})
    expect limited.count to be 1
    expect contains(limited.output, "https://example.com/two.html") to be yes
    expect contains(limited.output, "https://example.com/one.html") to be no
end
test "sitemap filters draft extra pages and dedupes repeated locations"
    import AppSsg
    set main to AppSsg.map_new(nothing)
    set main to AppSsg.map_put(main, "url", "/main.html")
    set main to AppSsg.map_put(main, "date", "2024-01-01")
    set extra to AppSsg.map_new(nothing)
    set extra to AppSsg.map_put(extra, "url", "/extra.html")
    set draft_extra to AppSsg.map_new(nothing)
    set draft_extra to AppSsg.map_put(draft_extra, "url", "/draft-extra.html")
    set draft_extra to AppSsg.map_put(draft_extra, "draft", yes)
    set map to AppSsg.render_sitemap([main], {base_url: "https://example.com", extra_pages: [extra, draft_extra, main]})
    expect map.ok to be yes
    expect map.count to be 2
    expect contains(map.output, "https://example.com/extra.html") to be yes
    expect contains(map.output, "draft-extra.html") to be no
end
test "cache loading drops malformed records instead of crashing"
    import AppSsg
    set path to "tests/fixtures/public/.hardened-cache.json"
    set body to "{\"version\": 1, \"entries\": [{\"source\": \"a\", \"fingerprint\": \"f\", \"output_hash\": \"h\"}, 5, \"bad\", {\"source\": \"\", \"fingerprint\": \"f\", \"output_hash\": \"h\"}, {\"source\": \"b\"}], \"artifacts\": [{\"path\": \"p\", \"hash\": \"h\"}, 3, {}], \"sources\": [{\"path\": \"s\", \"hash\": \"h\", \"kind\": \"content\"}, 7]}"
    files.write(path, body)
    set loaded to AppSsg.cache_load(path)
    expect loaded.ok to be yes
    expect length(loaded.cache.entries) to be 1
    expect length(loaded.cache.artifacts) to be 1
    expect length(loaded.cache.sources) to be 1
    expect contains(loaded.message, "invalid cache record") to be yes
    expect AppSsg.cache_find(loaded.cache, "a").source to be "a"
    expect AppSsg.cache_find(loaded.cache, "missing") to be nothing
    set built to AppSsg.build_site({content_dir: "tests/fixtures/content", output_dir: "tests/fixtures/public", layout_source: "", write: no, drafts: no, cache: yes, cache_path: path, feed: yes, sitemap: yes, base_url: "https://example.com"})
    expect built.ok to be yes
    expect length(built.pages) to be 2
    files.delete(path)
end
test "watch ties site and config changes to every dependent source"
    import AppSsg
    set deps to AppSsg.page_dependencies("content/a.md", "layout.html", "<html></html>", AppSsg.map_new(nothing), AppSsg.map_new(nothing))
    expect contains(deps, "@site") to be yes
    expect contains(deps, "@config") to be yes
    set config_changes to [{path: "@config", kind: "config", status: "modified"}]
    set site_changes to [{path: "@site", kind: "config", status: "modified"}]
    set dependencies to [{source: "content/a.md", deps: deps}, {source: "content/b.md", deps: deps}]
    expect AppSsg.affected_sources(config_changes, dependencies) to be ["content/a.md", "content/b.md"]
    expect AppSsg.affected_sources(site_changes, dependencies) to be ["content/a.md", "content/b.md"]
    set partial_changes to [{path: "partial:header", kind: "partial", status: "modified"}]
    set partial_deps to [{source: "content/a.md", deps: ["content/a.md", "partial:header"]}]
    expect AppSsg.affected_sources(partial_changes, partial_deps) to be ["content/a.md"]
end
test "feed sitemap and taxonomy accept plain record pages"
    import AppSsg
    set one to {title: "One & Only", slug: "one", url: "/one.html", date: "2024-05-06", tags: ["News"], content: "<p>Body</p>"}
    set two to {title: "Two", slug: "two", url: "/two.html", date: "2024-06-07", tags: ["news"], content: "<p>More</p>"}
    set feed to AppSsg.render_feed([one, two], {base_url: "https://example.com", feed_limit: 0})
    expect feed.ok to be yes
    expect feed.count to be 2
    expect contains(feed.output, "https://example.com/one.html") to be yes
    expect contains(feed.output, "<category>News</category>") to be yes
    set map to AppSsg.render_sitemap([one, two], {base_url: "https://example.com"})
    expect map.ok to be yes
    expect map.count to be 2
    expect contains(map.output, "<lastmod>2024-06-07</lastmod>") to be yes
    set terms to AppSsg.collect_taxonomies([one, two], {taxonomies: "tags"})
    expect length(terms) to be 1
    expect terms[0].label to be "News"
    expect length(terms[0].pages) to be 2
end
test "incremental cache rebuilds when a recorded output is tampered with"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set output_dir to "tests/fixtures/public"
    set cache_file to output_dir + "/.tamper-cache.json"
    set temp_path to "tests/fixtures/content/tamper-temp.md"
    set temp_output to output_dir + "/tamper-temp.html"
    if files.exists(cache_file) then
        files.delete(cache_file)
    end
    files.write(temp_path, "---\ntitle: Tamper Temp\n---\n# Original\n")
    set layout_source to "<html>" + tlb + tlb + tlb + " content " + trb + trb + trb + "</html>"
    set options to {content_dir: "tests/fixtures/content", output_dir: output_dir, layout_source: layout_source, write: yes, drafts: no, cache: yes, cache_path: cache_file}
    set first to AppSsg.build_site(options)
    expect first.ok to be yes
    expect contains(first.rebuilt, temp_path) to be yes
    files.write(temp_output, "tampered")
    set second to AppSsg.build_site(options)
    expect second.ok to be yes
    expect contains(second.rebuilt, temp_path) to be yes
    expect length(second.skipped) to be 2
    expect contains(files.read(temp_output), "<h1>Original</h1>") to be yes
    files.delete(temp_output)
    set third to AppSsg.build_site(options)
    expect third.ok to be yes
    expect contains(third.rebuilt, temp_path) to be yes
    expect files.exists(temp_output) to be yes
    files.delete(temp_path)
    set fourth to AppSsg.build_site(options)
    expect fourth.ok to be yes
    for each path in fourth.outputs
        if files.exists(path) then
            files.delete(path)
        end
    end
    if files.exists(temp_output) then
        files.delete(temp_output)
    end
    if files.exists(cache_file) then
        files.delete(cache_file)
    end
end
test "template renderer rejects unknown tags filters missing includes and duplicate else"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set context to AppSsg.map_new(nothing)
    set context to AppSsg.map_put(context, "name", "demo")
    set unknown_tag to AppSsg.render_template(tlb + "% foo %" + trb + "x", context, nothing)
    expect unknown_tag.ok to be no
    expect contains(unknown_tag.message, "Unknown tag") to be yes
    set unknown_filter to AppSsg.render_template(tlb + tlb + " name | uppper " + trb + trb, context, nothing)
    expect unknown_filter.ok to be no
    expect contains(unknown_filter.message, "Unknown filter") to be yes
    set hidden_filter to AppSsg.render_template(tlb + "% if no %" + trb + tlb + tlb + " name | misspeled " + trb + trb + tlb + "% endif %" + trb, context, nothing)
    expect hidden_filter.ok to be no
    expect contains(hidden_filter.message, "Unknown filter") to be yes
    set missing_include to AppSsg.render_template(tlb + "% include \"nope\" %" + trb, context, nothing)
    expect missing_include.ok to be no
    expect contains(missing_include.message, "Missing include") to be yes
    set duplicate_else to AppSsg.render_template(tlb + "% if yes %" + trb + "A" + tlb + "% else %" + trb + "B" + tlb + "% else %" + trb + "C" + tlb + "% endif %" + trb, context, nothing)
    expect duplicate_else.ok to be no
    expect contains(duplicate_else.message, "Unexpected else tag") to be yes
    set partials to AppSsg.map_new(nothing)
    set partials to AppSsg.map_put(partials, "loop", tlb + "% include \"loop\" %" + trb)
    set depth to AppSsg.render_template(tlb + "% include \"loop\" %" + trb, context, partials)
    expect depth.ok to be no
    expect contains(depth.message, "Include depth") to be yes
end
test "incremental prune removes old output when page output changes"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set output_dir to "tests/fixtures/public"
    set cache_file to output_dir + "/.output-change-cache.json"
    set temp_path to "tests/fixtures/content/output-change-temp.md"
    set old_output to output_dir + "/output-change-old.html"
    set new_output to output_dir + "/output-change-new.html"
    if files.exists(cache_file) then
        files.delete(cache_file)
    end
    if files.exists(old_output) then
        files.delete(old_output)
    end
    if files.exists(new_output) then
        files.delete(new_output)
    end
    files.write(temp_path, "---\ntitle: Output Change\noutput: output-change-old.html\n---\n# Old\n")
    set layout_source to "<html>" + tlb + tlb + tlb + " content " + trb + trb + trb + "</html>"
    set options to {content_dir: "tests/fixtures/content", output_dir: output_dir, layout_source: layout_source, write: yes, drafts: no, cache: yes, cache_path: cache_file, prune: yes}
    set first to AppSsg.build_site(options)
    expect first.ok to be yes
    expect files.exists(old_output) to be yes
    files.write(temp_path, "---\ntitle: Output Change\noutput: output-change-new.html\n---\n# New\n")
    set second to AppSsg.build_site(options)
    expect second.ok to be yes
    expect files.exists(old_output) to be no
    expect files.exists(new_output) to be yes
    expect contains(files.read(new_output), "<h1>New</h1>") to be yes
    files.delete(temp_path)
    set third to AppSsg.build_site(options)
    expect third.ok to be yes
    expect files.exists(new_output) to be no
    for each path in third.outputs
        if files.exists(path) then
            files.delete(path)
        end
    end
    if files.exists(new_output) then
        files.delete(new_output)
    end
    if files.exists(cache_file) then
        files.delete(cache_file)
    end
end
test "feed and sitemap require an absolute base url"
    import AppSsg
    set page to AppSsg.map_new(nothing)
    set page to AppSsg.map_put(page, "title", "One")
    set page to AppSsg.map_put(page, "url", "/one.html")
    set page to AppSsg.map_put(page, "date", "2024-01-02")
    set feed_missing to AppSsg.render_feed([page], {})
    expect feed_missing.ok to be no
    expect contains(feed_missing.message, "base URL") to be yes
    set sitemap_missing to AppSsg.render_sitemap([page], {})
    expect sitemap_missing.ok to be no
    expect contains(sitemap_missing.message, "base URL") to be yes
    set feed_ok to AppSsg.render_feed([page], {base_url: "https://example.com"})
    expect feed_ok.ok to be yes
    expect contains(feed_ok.output, "<link>https://example.com/one.html</link>") to be yes
    set sitemap_ok to AppSsg.render_sitemap([page], {site: {url: "https://example.com"}})
    expect sitemap_ok.ok to be yes
    expect contains(sitemap_ok.output, "<loc>https://example.com/one.html</loc>") to be yes
    set built to AppSsg.build_site({content_dir: "tests/fixtures/content", output_dir: "tests/fixtures/public", layout_source: "", write: no, drafts: no, feed: yes})
    expect built.ok to be no
    expect contains(join(built.errors, ","), "base URL") to be yes
end
test "fenced code requires a matching closing fence"
    import AppSsg
    set four_open to "````text\none\n```\ntwo\n````\n"
    expect AppSsg.render_markdown(four_open) to be "<pre><code class=\"language-text\">one\n```\ntwo\n</code></pre>"
    set three_open_four_close to "```\none\n````\n"
    expect AppSsg.render_markdown(three_open_four_close) to be "<pre><code>one\n</code></pre>"
    set tilde_short_close to "~~~~\none\n~~~\ntwo\n~~~~\n"
    expect AppSsg.render_markdown(tilde_short_close) to be "<pre><code>one\n~~~\ntwo\n</code></pre>"
    set tilde_long_close to "~~~\none\n~~~~\n"
    expect AppSsg.render_markdown(tilde_long_close) to be "<pre><code>one\n</code></pre>"
end
test "parse frontmatter ignores a leading utf-8 bom"
    import AppSsg
    set parsed to AppSsg.parse_frontmatter("\uFEFF---\ntitle: Bom\n---\n# Body\n")
    expect parsed.ok to be yes
    expect parsed.has_frontmatter to be yes
    expect AppSsg.map_get(parsed.data, "title").value to be "Bom"
    expect parsed.body to be "# Body"
    expect contains(parsed.body, "title:") to be no
end
test "slugify folds accents and keeps non-latin names distinct"
    import AppSsg
    expect AppSsg.slugify("\u00dcber Caf\u00e9") to be "uber-cafe"
    set first to AppSsg.slugify("\u65e5\u672c\u8a9e\u306e\u30da\u30fc\u30b8")
    set second to AppSsg.slugify("\u5225\u306e\u30da\u30fc\u30b8")
    expect starts_with(first, "page-") to be yes
    expect first to be AppSsg.slugify("\u65e5\u672c\u8a9e\u306e\u30da\u30fc\u30b8")
    expect first is not second to be yes
end
test "build site applies per-page layout overrides"
    import AppSsg
    set tlb to "{"
    set trb to "}"
    set content_dir to "tests/fixtures/content"
    set path to content_dir + "/page-layout-temp.md"
    set layout_path to "tests/fixtures/page-layout-temp.html"
    set output_dir to "tests/fixtures/public"
    set output_path to output_dir + "/page-layout-temp.html"
    files.write(path, "---\ntitle: Page Layout\noutput: page-layout-temp.html\nlayout: tests/fixtures/page-layout-temp.html\n---\n# Custom Body\n")
    files.write(layout_path, "<custom>" + tlb + tlb + " page.title " + trb + trb + ":" + tlb + tlb + tlb + " content " + trb + trb + trb + "</custom>")
    set built to AppSsg.build_site({content_dir: content_dir, output_dir: output_dir, layout: "tests/fixtures/layout.html", layout_source: "", write: yes, drafts: no})
    expect built.ok to be yes
    expect files.exists(output_path) to be yes
    set html to files.read(output_path)
    expect starts_with(html, "<custom>Page Layout:") to be yes
    expect contains(html, "<h1>Custom Body</h1>") to be yes
    files.delete(path)
    files.delete(layout_path)
    for each built_path in built.outputs
        if files.exists(built_path) then
            files.delete(built_path)
        end
    end
end
