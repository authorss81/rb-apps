# app-markdown

Render Markdown files to HTML fragments with a pure-Redblue CommonMark-style parser.

## Usage

```sh
rb run src/main.rb <file.md>
rb run src/main.rb --help
```

The rendered HTML fragment is written to standard output.

## Supported syntax

- Paragraphs, soft breaks, and hard breaks.
- ATX and setext headings.
- Emphasis, strong emphasis, inline code spans, and escaped punctuation.
- Fenced and indented code blocks.
- Block quotes, including nested and lazily continued quotes.
- Tight and loose ordered and unordered lists, including nested lists.
- Inline links, reference links, images, URI autolinks, and email autolinks.
- HTML blocks, inline HTML, comments, and character entities.
- Thematic breaks.

## Example

Input:

```markdown
# Hello

> **Markdown** in Redblue

- one
- two
```

Output:

```html
<h1>Hello</h1>
<blockquote>
<p><strong>Markdown</strong> in Redblue</p>
</blockquote>
<ul>
<li>one</li>
<li>two</li>
</ul>
```

## Tests

Run from this directory:

```sh
rb test tests/app-markdown_test.rb
```
