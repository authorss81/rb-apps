test "hexyl: byte classes cover null whitespace control ascii and high bytes"
    import hexyl_core
    expect hexyl_core.byte_class(0) to be "null"
    expect hexyl_core.byte_class(9) to be "whitespace"
    expect hexyl_core.byte_class(10) to be "whitespace"
    expect hexyl_core.byte_class(11) to be "whitespace"
    expect hexyl_core.byte_class(12) to be "whitespace"
    expect hexyl_core.byte_class(13) to be "whitespace"
    expect hexyl_core.byte_class(32) to be "whitespace"
    expect hexyl_core.byte_class(1) to be "control"
    expect hexyl_core.byte_class(7) to be "control"
    expect hexyl_core.byte_class(27) to be "control"
    expect hexyl_core.byte_class(31) to be "control"
    expect hexyl_core.byte_class(127) to be "control"
    expect hexyl_core.byte_class(33) to be "ascii"
    expect hexyl_core.byte_class(65) to be "ascii"
    expect hexyl_core.byte_class(126) to be "ascii"
    expect hexyl_core.byte_class(128) to be "non_ascii"
    expect hexyl_core.byte_class(255) to be "non_ascii"
    expect hexyl_core.byte_class(-1) to be "invalid"
    expect hexyl_core.byte_class(256) to be "invalid"
    expect hexyl_core.byte_class("x") to be "invalid"
    expect hexyl_core.byte_class(nothing) to be "invalid"
    expect hexyl_core.classify_byte(65) to be "ascii"
end
test "hexyl: class colors and colorize are deterministic"
    import hexyl_core
    expect hexyl_core.class_color("null") to be "[2;37m"
    expect hexyl_core.class_color("control") to be "[1;35m"
    expect hexyl_core.class_color("whitespace") to be "[1;34m"
    expect hexyl_core.class_color("ascii") to be "[32m"
    expect hexyl_core.class_color("non_ascii") to be "[1;33m"
    expect hexyl_core.class_color("invalid") to be "[1;31m"
    expect hexyl_core.class_color("unknown") to be ""
    expect hexyl_core.color_for_byte(0) to be "[2;37m"
    expect hexyl_core.color_for_byte(65) to be "[32m"
    expect hexyl_core.colorize("x", "color", no) to be "x"
    expect hexyl_core.colorize("x", "", yes) to be "x"
    expect hexyl_core.colorize("x", "color", yes) to be "colorx[0m"
end
test "hexyl: hexadecimal formatting and offset parsing"
    import hexyl_core
    expect hexyl_core.byte_hex(0, no) to be "00"
    expect hexyl_core.byte_hex(16, no) to be "10"
    expect hexyl_core.byte_hex(255, no) to be "ff"
    expect hexyl_core.byte_hex(255, yes) to be "FF"
    expect hexyl_core.byte_hex(-1, no) to be "??"
    expect hexyl_core.byte_hex(256, no) to be "??"
    expect hexyl_core.format_offset(31, 16, 8, no) to be "0000001f"
    expect hexyl_core.format_offset(31, 16, 8, yes) to be "0000001F"
    expect hexyl_core.format_offset(31, 10, 10, no) to be "0000000031"
    expect hexyl_core.to_radix(8, 2, 4, no) to be "1000"
    expect hexyl_core.to_radix(255, 10, 3, no) to be "255"
    expect hexyl_core.to_radix(0, 16, 2, no) to be "00"
    expect hexyl_core.parse_offset("31") to be 31
    expect hexyl_core.parse_offset("0x1f") to be 31
    expect hexyl_core.parse_offset("0x1F") to be 31
    expect hexyl_core.parse_offset("0o17") to be 15
    expect hexyl_core.parse_offset("0b101") to be 5
    expect hexyl_core.parse_offset("ffh") to be 255
    expect hexyl_core.parse_offset("1_000") to be 1000
    expect hexyl_core.parse_offset("0x_ff") to be 255
    expect hexyl_core.parse_offset("4k") to be 4096
    expect hexyl_core.parse_offset("1M") to be 1048576
    expect hexyl_core.parse_offset("2G") to be 2147483648
    expect hexyl_core.parse_offset("k") is nothing to be yes
    expect hexyl_core.parse_offset("m") is nothing to be yes
    expect hexyl_core.parse_offset("g") is nothing to be yes
    expect hexyl_core.parse_offset("_k_") is nothing to be yes
    expect hexyl_core.parse_offset("0k") to be 0
    expect hexyl_core.parse_offset(12) to be 12
    expect hexyl_core.parse_offset(-2) is nothing to be yes
    expect hexyl_core.parse_offset("-1") is nothing to be yes
    expect hexyl_core.parse_offset("") is nothing to be yes
    expect hexyl_core.parse_offset("zz") is nothing to be yes
    expect hexyl_core.parse_offset("0x") is nothing to be yes
    expect hexyl_core.parse_offset("0xgg") is nothing to be yes
end
test "hexyl: byte and ascii helpers handle short and invalid values"
    import hexyl_core
    expect hexyl_core.bytes_from("Hi") to be [72, 105]
    expect hexyl_core.bytes_from([]) to be []
    expect hexyl_core.bytes_from(nothing) to be []
    expect hexyl_core.byte_at([1, 2, 3], 1) to be 2
    expect hexyl_core.byte_at([1, 2, 3], -1) is nothing to be yes
    expect hexyl_core.byte_at([1, 2, 3], 3) is nothing to be yes
    expect hexyl_core.slice_bytes([1, 2, 3, 4], 1, 2) to be [2, 3]
    expect hexyl_core.slice_bytes([1, 2, 3, 4], 1, -1) to be [2, 3, 4]
    expect hexyl_core.slice_bytes([1, 2, 3, 4], -3, 2) to be [1, 2]
    expect hexyl_core.slice_bytes([1, 2, 3, 4], 9, 2) to be []
    expect hexyl_core.ascii_char(65) to be "A"
    expect hexyl_core.ascii_char(32) to be " "
    expect hexyl_core.ascii_char(0) to be "."
    expect hexyl_core.ascii_char(127) to be "."
    expect hexyl_core.ascii_char(128) to be "."
    expect hexyl_core.ascii_char(-1) to be "."
    expect hexyl_core.ascii_text([65, 0, 32, 66]) to be "A. B"
    expect hexyl_core.ascii_text("AB") to be "AB"
end
test "hexyl: render_line lays out offsets hex groups and the ascii panel"
    import hexyl_core
    expect hexyl_core.render_line(bytes_from_text("Hello, world!"), 0, {color: no}) to be "00000000  48 65 6c 6c 6f 2c 20 77 6f 72 6c 64 21           |Hello, world!   |"
    expect hexyl_core.render_line([0, 9, 10, 32, 65, 127, 128, 255], 0, {color: no, bytes: 8, group: 4}) to be "00000000  00 09 0a 20  41 7f 80 ff  |... A...|"
    expect hexyl_core.render_line(bytes_from_text("abc"), 0, {color: no}) to be "00000000  61 62 63                                         |abc             |"
    expect hexyl_core.render_line([0, 9, 10, 32, 65, 127, 128, 255], 0, {color: no, bytes: 8, group: 4, show_ascii: no}) to be "00000000  00 09 0a 20  41 7f 80 ff"
    expect hexyl_core.render_line([0, 9, 10, 32], 0, {color: no, bytes: 4, uppercase: yes}) to be "00000000  00 09 0A 20  |... |"
    set colored to hexyl_core.render_line([0, 9, 65, 128], 0, {color: yes})
    expect text.starts_with(colored, "[2;37m00000000[0m") to be yes
    expect contains(colored, "[2;37m00[0m") to be yes
    expect contains(colored, "[1;34m09[0m") to be yes
    expect contains(colored, "[32m41[0m") to be yes
    expect contains(colored, "[1;33m80[0m") to be yes
end
test "hexyl: render_dump handles offsets lengths aliases and empty input"
    import hexyl_core
    expect hexyl_core.render_dump([], {}) to be ""
    expect hexyl_core.render_dump(bytes_from_text("abcdefghijklmnopq"), {bytes: 4, group: 2, view_length: 10}) to be "00000000  61 62  63 64  |abcd|\n00000004  65 66  67 68  |efgh|\n00000008  69 6a         |ij  |"
    expect hexyl_core.render_dump(bytes_from_text("abcdefghijklmnopq"), {bytes: 4, offset: 4, view_length: 4}) to be "00000004  65 66 67 68  |efgh|"
    set all to hexyl_core.render_dump(bytes_from_text("0123456789ABCDEFG"), {bytes: 8})
    expect length(text.split(all, "\n")) to be 3
    expect contains(all, "00000000") to be yes
    expect contains(all, "00000008") to be yes
    expect hexyl_core.render(bytes_from_text("AB"), {bytes: 2}) to be "00000000  41 42  |AB|"
    expect hexyl_core.hex_dump(bytes_from_text("AB"), {bytes: 2}) to be "00000000  41 42  |AB|"
    expect hexyl_core.render_dump(bytes_from_text("ABCD"), {bytes: 2, offset: 99}) to be ""
end
test "hexyl: legend names every class and respects color"
    import hexyl_core
    set plain to hexyl_core.legend({color: no})
    expect text.starts_with(plain, "legend:") to be yes
    expect contains(plain, "null") to be yes
    expect contains(plain, "whitespace") to be yes
    expect contains(plain, "control") to be yes
    expect contains(plain, "ascii") to be yes
    expect contains(plain, "non_ascii") to be yes
    expect contains(plain, "invalid") to be yes
    for each documented_class in ["null", "whitespace", "control", "ascii", "non_ascii", "invalid"]
        expect contains(plain, documented_class) to be yes
    end
    expect contains(plain, "") to be no
    expect contains(hexyl_core.legend({color: yes}), "[32m") to be yes
end
test "hexyl: options normalize defaults and clamp invalid values"
    import hexyl_core
    set defaults to hexyl_core.normalize_options(nothing)
    expect defaults.bytes_per_line to be 16
    expect defaults.group_size to be 1
    expect defaults.base to be 16
    expect defaults.offset_width to be 8
    expect defaults.color to be no
    expect defaults.show_ascii to be yes
    expect defaults.view_length to be -1
    set odd to hexyl_core.normalize_options({bytes: 999, group: 100, offset: -5, base: "dec", length: "4", lines: 0, offset_width: 0, ascii: no, color: yes})
    expect odd.bytes_per_line to be 64
    expect odd.group_size to be 64
    expect odd.offset to be 0
    expect odd.base to be 10
    expect odd.view_length to be 4
    expect odd.page_lines to be 1
    expect odd.offset_width to be 1
    expect odd.show_ascii to be no
    expect odd.color to be yes
    set all to hexyl_core.normalize_options({length: "all"})
    expect all.view_length to be -1
    set hexed to hexyl_core.normalize_options({offset: "0x10", base: "hex"})
    expect hexed.offset to be 16
    expect hexed.base to be 16
    expect hexed.offset_width to be 8
    set small to hexyl_core.normalize_options({bytes: 0})
    expect small.bytes_per_line to be 1
    expect hexyl_core.normalize_options({base: "bogus"}).base to be 16
end
test "hexyl: sessions paginate and clamp navigation"
    import hexyl_core
    set data to []
    set i to 0
    while i < 26
        set data to push(data, i)
        set i to i + 1
    end
    set session to hexyl_core.new_session(data, {bytes: 4, lines: 2})
    set position to hexyl_core.session_position(session)
    expect position.total to be 26
    expect position.page_bytes to be 8
    expect position.page to be 0
    expect position.pages to be 4
    expect hexyl_core.session_view(session) to be [0, 1, 2, 3, 4, 5, 6, 7]
    set session to hexyl_core.session_next(session)
    expect hexyl_core.session_position(session).page to be 1
    expect session.offset to be 8
    set session to hexyl_core.session_next(session)
    expect hexyl_core.session_position(session).page to be 2
    set session to hexyl_core.session_last(session)
    expect session.offset to be 24
    expect hexyl_core.session_position(session).page to be 3
    set session to hexyl_core.session_next(session)
    expect session.offset to be 24
    set session to hexyl_core.session_prev(session)
    expect session.offset to be 16
    expect hexyl_core.session_goto(session, 100).offset to be 26
    expect hexyl_core.session_goto(session, -5).offset to be 0
    expect hexyl_core.session_page(session, 99).offset to be 24
    expect hexyl_core.session_page(session, -2).offset to be 0
    expect hexyl_core.session_page(session, "2").offset to be 16
    set eof to hexyl_core.session_goto(session, 26)
    expect eof.offset to be 26
    expect hexyl_core.session_next(eof).offset to be 26
    expect hexyl_core.session_prev(eof).offset to be 24
    set unaligned to hexyl_core.session_goto(session, 5)
    expect hexyl_core.session_next(unaligned).offset to be 13
    expect hexyl_core.session_next(hexyl_core.session_next(unaligned)).offset to be 21
    expect hexyl_core.session_prev(hexyl_core.session_goto(session, 0)).offset to be 0
    set empty to hexyl_core.new_session([], {bytes: 4, lines: 2})
    expect hexyl_core.session_position(empty).pages to be 0
    expect hexyl_core.session_next(empty).offset to be 0
    expect hexyl_core.session_last(empty).offset to be 0
    expect hexyl_core.session_render(hexyl_core.new_session(bytes_from_text("AB"), {bytes: 2})) to be "00000000  41 42  |AB|"
    expect hexyl_core.session_summary(session) to be "offset 00000010  bytes 16-24 of 26  page 3/4"
end
test "hexyl: page flag honours length stride and clamps past the last page"
    import hexyl_core
    set text_data to "0123456789ABCDEFGHIJKLMNOPQRSTUV"
    set data to []
    set i to 0
    while i < 32
        set data to push(data, i)
        set i to i + 1
    end
    set short_page to hexyl_core.parse_args(["--page", "2", "--length", "4", "--bytes", "4", "--lines", "2", "file"])
    expect short_page.error is nothing to be yes
    expect short_page.offset to be 8
    expect short_page.page_set to be yes
    expect short_page.offset_explicit to be no
    set parsed_overflow to hexyl_core.parse_args(["--page", "999", "--bytes", "4", "--lines", "2", "file"])
    expect parsed_overflow.page_set to be yes
    expect parsed_overflow.offset_explicit to be no
    set short_session to hexyl_core.new_session(data, {bytes: 4, lines: 2, length: 4, page: 2})
    expect short_session.offset to be 8
    expect hexyl_core.session_view(short_session) to be [8, 9, 10, 11]
    set overflow_session to hexyl_core.new_session(data, {bytes: 4, lines: 2, page: 999})
    expect overflow_session.offset to be 24
    expect hexyl_core.session_view(overflow_session) to be [24, 25, 26, 27, 28, 29, 30, 31]
    set path to "tests/.app_hexyl_pages.txt"
    if files.exists(path) then
        files.delete(path)
    end
    files.write(path, text_data)
    set rendered to hexyl_core.run([path, "--page", "2", "--length", "4", "--bytes", "4", "--lines", "2"])
    expect rendered.ok to be yes
    expect text.starts_with(rendered.output, "00000008") to be yes
    expect contains(rendered.output, "89AB") to be yes
    set overflow to hexyl_core.run([path, "--page", "999", "--bytes", "4", "--lines", "2"])
    expect overflow.ok to be yes
    expect text.starts_with(overflow.output, "00000018") to be yes
    expect contains(overflow.output, "OPQR") to be yes
    files.delete(path)
end
test "hexyl: interactive length keeps pages contiguous and summary aligned"
    import hexyl_core
    set data to []
    set i to 0
    while i < 32
        set data to push(data, i)
        set i to i + 1
    end
    set short to hexyl_core.new_session(data, {bytes: 4, lines: 2})
    set short to hexyl_core.execute_command(short, "length 4")
    expect short.view_length to be 4
    expect hexyl_core.session_page_bytes(short) to be 4
    expect hexyl_core.session_view(short) to be [0, 1, 2, 3]
    expect contains(hexyl_core.session_render(short), "00000000") to be yes
    expect contains(hexyl_core.session_summary(short), "bytes 0-4") to be yes
    set short to hexyl_core.execute_command(short, "next")
    expect short.offset to be 4
    expect hexyl_core.session_view(short) to be [4, 5, 6, 7]
    expect contains(hexyl_core.session_render(short), "00000004") to be yes
    expect contains(hexyl_core.session_summary(short), "bytes 4-8") to be yes
    set short to hexyl_core.execute_command(short, "next")
    expect short.offset to be 8
    expect hexyl_core.session_view(short) to be [8, 9, 10, 11]
    expect contains(hexyl_core.session_summary(short), "bytes 8-12") to be yes
    set long to hexyl_core.new_session(data, {bytes: 4, lines: 2})
    set long to hexyl_core.execute_command(long, "length 12")
    expect long.view_length to be 12
    expect hexyl_core.session_page_bytes(long) to be 8
    expect hexyl_core.session_view(long) to be [0, 1, 2, 3, 4, 5, 6, 7]
    expect contains(hexyl_core.session_summary(long), "bytes 0-8") to be yes
    set long to hexyl_core.execute_command(long, "next")
    expect long.offset to be 8
    expect hexyl_core.session_view(long) to be [8, 9, 10, 11, 12, 13, 14, 15]
    expect contains(hexyl_core.session_summary(long), "bytes 8-16") to be yes
    set zero to hexyl_core.new_session(data, {bytes: 4, lines: 2})
    set zero to hexyl_core.execute_command(zero, "length 0")
    expect zero.view_length to be -1
    expect contains(zero.message, "positive") to be yes
end
test "hexyl: explicit offset width survives base changes"
    import hexyl_core
    set session to hexyl_core.new_session([1, 2, 3, 4], {bytes: 4, lines: 2, offset_width: 5})
    expect session.offset_width to be 5
    set session to hexyl_core.execute_command(session, "base dec")
    expect session.base to be 10
    expect session.offset_width to be 5
    set session to hexyl_core.execute_command(session, "base hex")
    expect session.offset_width to be 5
end
test "hexyl: execute_command drives navigation and viewer settings"
    import hexyl_core
    set data to []
    set i to 0
    while i < 32
        set data to push(data, i)
        set i to i + 1
    end
    set session to hexyl_core.new_session(data, {bytes: 4, lines: 2})
    set session to hexyl_core.execute_command(session, "next")
    expect session.offset to be 8
    expect contains(session.message, "page 2/4") to be yes
    set session to hexyl_core.execute_command(session, "n")
    expect session.offset to be 16
    set session to hexyl_core.execute_command(session, "prev")
    expect session.offset to be 8
    set session to hexyl_core.execute_command(session, "g")
    expect session.offset to be 0
    set session to hexyl_core.execute_command(session, "G")
    expect session.offset to be 24
    set session to hexyl_core.execute_command(session, "goto 0x10")
    expect session.offset to be 16
    set session to hexyl_core.execute_command(session, "@24")
    expect session.offset to be 24
    set session to hexyl_core.execute_command(session, "line 1")
    expect session.offset to be 4
    set session to hexyl_core.execute_command(session, "page 2")
    expect session.offset to be 16
    set session to hexyl_core.execute_command(session, "bytes 8")
    expect session.bytes_per_line to be 8
    expect session.page_bytes to be 16
    set session to hexyl_core.execute_command(session, "group 4")
    expect session.group_size to be 4
    set session to hexyl_core.execute_command(session, "ascii off")
    expect session.show_ascii to be no
    set session to hexyl_core.execute_command(session, "ascii")
    expect session.show_ascii to be yes
    set session to hexyl_core.execute_command(session, "color on")
    expect session.color to be yes
    set session to hexyl_core.execute_command(session, "color")
    expect session.color to be no
    set session to hexyl_core.execute_command(session, "base dec")
    expect session.base to be 10
    expect session.offset_width to be 10
    set session to hexyl_core.execute_command(session, "base hex")
    expect session.base to be 16
    expect session.offset_width to be 8
    set session to hexyl_core.execute_command(session, "length 4")
    expect session.view_length to be 4
    set session to hexyl_core.execute_command(session, "length all")
    expect session.view_length to be -1
    set session to hexyl_core.execute_command(session, "help")
    expect contains(session.message, "commands:") to be yes
    set session to hexyl_core.execute_command(session, "?")
    expect contains(session.message, "commands:") to be yes
    set session to hexyl_core.execute_command(session, "wat")
    expect contains(session.message, "unknown command") to be yes
    set session to hexyl_core.execute_command(session, "k")
    expect contains(session.message, "unknown command") to be yes
    set session to hexyl_core.execute_command(session, "length 0")
    expect contains(session.message, "positive") to be yes
    set session to hexyl_core.execute_command(session, "")
    expect session.message to be ""
    set session to hexyl_core.execute_command(session, "goto nope")
    expect contains(session.message, "byte offset") to be yes
    set session to hexyl_core.execute_command(session, "bytes 0")
    expect contains(session.message, "1 to 64") to be yes
    set session to hexyl_core.execute_command(session, "group 99")
    expect contains(session.message, "group needs") to be yes
    set session to hexyl_core.execute_command(session, "q")
    expect session.running to be no
end
test "hexyl: parse_args handles long short equals and path forms"
    import hexyl_core
    set parsed to hexyl_core.parse_args(["--offset=0x10", "-l", "4", "--bytes", "8", "--group=4", "--lines=3", "--base", "dec", "--offset-width", "5", "--no-ascii", "--color", "--uppercase", "--interactive", "--legend", "file.bin"])
    expect parsed.error is nothing to be yes
    expect parsed.offset to be 16
    expect parsed.view_length to be 4
    expect parsed.bytes_per_line to be 8
    expect parsed.group_size to be 4
    expect parsed.page_lines to be 3
    expect parsed.base to be 10
    expect parsed.offset_width to be 5
    expect parsed.show_ascii to be no
    expect parsed.color to be yes
    expect parsed.uppercase to be yes
    expect parsed.interactive to be yes
    expect parsed.legend to be yes
    expect parsed.path to be "file.bin"
    set paged to hexyl_core.parse_args(["--page", "2", "--bytes", "4", "--lines", "2", "file"])
    expect paged.offset to be 16
    expect paged.page to be 2
    set max_lines to hexyl_core.parse_args(["--page", "1", "--bytes", "4", "--lines", "10000", "file"])
    expect max_lines.page_lines to be 10000
    expect max_lines.offset to be 40000
    set over_lines to hexyl_core.parse_args(["--page", "1", "--bytes", "4", "--lines", "10001", "file"])
    expect over_lines.page_lines to be 10000
    expect over_lines.offset to be 40000
    set offset_wins to hexyl_core.parse_args(["--offset", "8", "--page", "2", "--bytes", "4", "--lines", "2", "file"])
    expect offset_wins.offset to be 8
    expect hexyl_core.parse_args(["--length", "all", "file"]).view_length to be -1
    expect hexyl_core.parse_args(["--", "-weird"]).path to be "-weird"
    expect hexyl_core.parse_args(["-"]).path to be "-"
    expect hexyl_core.parse_args(["--help"]).help to be yes
    expect hexyl_core.parse_args(["--version"]).version to be yes
    expect contains(hexyl_core.parse_args(["--nope"]).error, "Unknown option") to be yes
    expect contains(hexyl_core.parse_args(["--offset"]).error, "needs a value") to be yes
    expect contains(hexyl_core.parse_args(["--offset", "zz"]).error, "invalid offset") to be yes
    expect contains(hexyl_core.parse_args(["--length", "zz"]).error, "invalid length") to be yes
    expect contains(hexyl_core.parse_args(["--bytes", "0"]).error, "1 to 64") to be yes
    expect contains(hexyl_core.parse_args(["--bytes", "65"]).error, "1 to 64") to be yes
    expect contains(hexyl_core.parse_args(["--group", "0"]).error, "at least 1") to be yes
    expect contains(hexyl_core.parse_args(["--lines", "0"]).error, "at least 1") to be yes
    expect contains(hexyl_core.parse_args(["--page", "abc"]).error, "invalid page") to be yes
    expect contains(hexyl_core.parse_args(["--offset", "k", "f"]).error, "invalid offset") to be yes
    expect contains(hexyl_core.parse_args(["--length", "k", "f"]).error, "invalid length") to be yes
    expect contains(hexyl_core.parse_args(["--page", "k", "f"]).error, "invalid page") to be yes
    expect contains(hexyl_core.parse_args(["--length", "0", "f"]).error, "invalid length") to be yes
    expect contains(hexyl_core.parse_args(["--base", "oct"]).error, "hex or dec") to be yes
    expect contains(hexyl_core.parse_args(["--offset-width", "0"]).error, "1 to 32") to be yes
    expect contains(hexyl_core.parse_args(["one", "two"]).error, "one input file") to be yes
    expect contains(hexyl_core.parse_args(["--interactive", "-"]).error, "Interactive mode") to be yes
end
test "hexyl: read_input loads text and reports missing or binary files"
    import hexyl_core
    set path to "tests/.app_hexyl_input.txt"
    set binary to "tests/.app_hexyl_binary.bin"
    if files.exists(path) then
        files.delete(path)
    end
    if files.exists(binary) then
        files.delete(binary)
    end
    files.write(path, "AB\n")
    set loaded to hexyl_core.read_input(path)
    expect loaded.ok to be yes
    expect loaded.data to be [65, 66, 10]
    expect loaded.text to be "AB\n"
    expect loaded.message to be ""
    set missing to hexyl_core.read_input("tests/.app_hexyl_missing.txt")
    expect missing.ok to be no
    expect contains(missing.message, "No such file") to be yes
    expect hexyl_core.read_input("").ok to be no
    bytes.write(binary, [0, 65, 255])
    set blocked to hexyl_core.read_input(binary)
    expect blocked.ok to be no
    expect contains(blocked.message, "Cannot read") to be yes
    files.delete(path)
    files.delete(binary)
end
test "hexyl: run renders files and handles help version and errors"
    import hexyl_core
    set path to "tests/.app_hexyl_run.txt"
    if files.exists(path) then
        files.delete(path)
    end
    files.write(path, "0123456789ABCDEFG")
    set rendered to hexyl_core.run([path, "--bytes", "8"])
    expect rendered.ok to be yes
    expect length(text.split(rendered.output, "\n")) to be 3
    expect contains(rendered.output, "00000000") to be yes
    expect contains(rendered.output, "00000008") to be yes
    set sliced to hexyl_core.run([path, "--offset", "8", "--length", "4", "--bytes", "4"])
    expect sliced.output to be "00000008  38 39 41 42  |89AB|"
    set no_ascii to hexyl_core.run([path, "--bytes", "8", "--no-ascii"])
    expect contains(no_ascii.output, "|") to be no
    set colored to hexyl_core.run([path, "--bytes", "4", "--color"])
    expect contains(colored.output, "[2;37m00000000[0m") to be yes
    set decimal to hexyl_core.run([path, "--bytes", "4", "--base", "dec"])
    expect text.starts_with(decimal.output, "0000000000") to be yes
    set paged to hexyl_core.run([path, "--page", "1", "--bytes", "4", "--lines", "2"])
    expect text.starts_with(paged.output, "00000008") to be yes
    set legended to hexyl_core.run([path, "--legend", "--bytes", "4"])
    expect text.starts_with(legended.output, "legend:") to be yes
    expect contains(hexyl_core.run(["--help"]).output, "Usage:") to be yes
    expect contains(hexyl_core.run(["--version"]).output, "0.1.0") to be yes
    set no_file to hexyl_core.run([])
    expect no_file.ok to be no
    expect contains(no_file.message, "No input file") to be yes
    set missing to hexyl_core.run(["tests/.app_hexyl_missing.txt"])
    expect missing.ok to be no
    expect contains(missing.message, "No such file") to be yes
    set interactive_stdin to hexyl_core.run(["--interactive", "-"])
    expect interactive_stdin.ok to be no
    expect contains(interactive_stdin.message, "Interactive mode") to be yes
    files.delete(path)
end
test "hexyl: colored render exposes each byte class ansi mapping"
    import hexyl_core
    set rendered to hexyl_core.render_dump([0, 9, 32, 1, 65, 128], {bytes: 6, color: yes})
    expect contains(rendered, hexyl_core.class_color("null")) to be yes
    expect contains(rendered, hexyl_core.class_color("whitespace")) to be yes
    expect contains(rendered, hexyl_core.class_color("control")) to be yes
    expect contains(rendered, hexyl_core.class_color("ascii")) to be yes
    expect contains(rendered, hexyl_core.class_color("non_ascii")) to be yes
end
