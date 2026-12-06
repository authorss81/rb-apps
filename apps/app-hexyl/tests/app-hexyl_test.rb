// app-hexyl tests: byte classification, hex/offset formatting, ASCII panel,
// plain and ANSI rendering, page navigation, argument parsing, file loading,
// JSON output, and the interactive command state machine.
test "hexyl: byte classes cover every boundary"
    import hexyl_core
    expect hexyl_core.hx_byte_class(0) to be "nul"
    expect hexyl_core.hx_byte_class(9) to be "whitespace"
    expect hexyl_core.hx_byte_class(10) to be "whitespace"
    expect hexyl_core.hx_byte_class(13) to be "whitespace"
    expect hexyl_core.hx_byte_class(32) to be "whitespace"
    expect hexyl_core.hx_byte_class(1) to be "control"
    expect hexyl_core.hx_byte_class(8) to be "control"
    expect hexyl_core.hx_byte_class(11) to be "control"
    expect hexyl_core.hx_byte_class(31) to be "control"
    expect hexyl_core.hx_byte_class(127) to be "control"
    expect hexyl_core.hx_byte_class(33) to be "printable"
    expect hexyl_core.hx_byte_class(65) to be "printable"
    expect hexyl_core.hx_byte_class(126) to be "printable"
    expect hexyl_core.hx_byte_class(128) to be "high"
    expect hexyl_core.hx_byte_class(195) to be "high"
    expect hexyl_core.hx_byte_class(255) to be "high"
    expect hexyl_core.hx_byte_class(0 - 1) to be "invalid"
    expect hexyl_core.hx_byte_class(256) to be "invalid"
    expect hexyl_core.hx_byte_class("65") to be "invalid"
end
test "hexyl: class colors and labels are stable"
    import hexyl_core
    expect hexyl_core.hx_class_code("nul") to be "91"
    expect hexyl_core.hx_class_code("control") to be "93"
    expect hexyl_core.hx_class_code("whitespace") to be "94"
    expect hexyl_core.hx_class_code("printable") to be "92"
    expect hexyl_core.hx_class_code("high") to be "95"
    expect hexyl_core.hx_class_code("bogus") to be "0"
    expect hexyl_core.hx_class_label("nul") to be "NUL"
    expect hexyl_core.hx_class_label("control") to be "CTL"
    expect hexyl_core.hx_class_label("whitespace") to be "WS"
    expect hexyl_core.hx_class_label("printable") to be "TXT"
    expect hexyl_core.hx_class_label("high") to be "HI"
    expect hexyl_core.hx_class_label("bogus") to be "??"
end
test "hexyl: hex_byte formats every byte and rejects invalid values"
    import hexyl_core
    expect hexyl_core.hx_hex_byte(0) to be "00"
    expect hexyl_core.hx_hex_byte(10) to be "0a"
    expect hexyl_core.hx_hex_byte(15) to be "0f"
    expect hexyl_core.hx_hex_byte(16) to be "10"
    expect hexyl_core.hx_hex_byte(127) to be "7f"
    expect hexyl_core.hx_hex_byte(128) to be "80"
    expect hexyl_core.hx_hex_byte(255) to be "ff"
    expect hexyl_core.hx_hex_byte(0 - 1) to be "??"
    expect hexyl_core.hx_hex_byte(256) to be "??"
end
test "hexyl: hex_offset pads to a fixed width"
    import hexyl_core
    expect hexyl_core.hx_hex_offset(0, 8) to be "00000000"
    expect hexyl_core.hx_hex_offset(16, 8) to be "00000010"
    expect hexyl_core.hx_hex_offset(255, 8) to be "000000ff"
    expect hexyl_core.hx_hex_offset(4096, 8) to be "00001000"
    expect hexyl_core.hx_hex_offset(0 - 5, 8) to be "00000000"
    expect hexyl_core.hx_hex_offset(255, 4) to be "00ff"
    expect hexyl_core.hx_hex_offset(16, 4) to be "0010"
end
test "hexyl: hex_offset widens past 32-bit instead of aliasing"
    import hexyl_core
    expect hexyl_core.hx_hex_offset(4294967295, 8) to be "ffffffff"
    expect hexyl_core.hx_hex_offset(4294967296, 8) to be "100000000"
    expect hexyl_core.hx_hex_offset(4886718345, 8) to be "123456789"
    expect hexyl_core.hx_hex_offset(281474976710655, 8) to be "ffffffffffff"
    expect hexyl_core.hx_hex_offset(0, 8) to be "00000000"
    expect hexyl_core.hx_hex_offset(16, 4) to be "0010"
    expect hexyl_core.hx_offset_field_width(0) to be 8
    expect hexyl_core.hx_offset_field_width(4294967295) to be 8
    expect hexyl_core.hx_offset_field_width(4294967296) to be 9
    set state to {path: "big.bin", data: [], size: 4294967297, offset: 4294967296, width: 16, rows: 16, use_color: no, color_mode: "auto", limit: nothing, message: "", running: yes, show_help: no}
    set header to hexyl_core.hx_header(state)
    expect text.contains(header, "offset 100000000") to be yes
    expect text.contains(header, "offset 00000000") to be no
end
test "hexyl: printable panel uses a dot for non-text bytes"
    import hexyl_core
    expect hexyl_core.hx_printable(32) to be " "
    expect hexyl_core.hx_printable(65) to be "A"
    expect hexyl_core.hx_printable(126) to be "~"
    expect hexyl_core.hx_printable(0) to be "."
    expect hexyl_core.hx_printable(10) to be "."
    expect hexyl_core.hx_printable(127) to be "."
    expect hexyl_core.hx_printable(255) to be "."
    expect hexyl_core.hx_is_printable(65) to be yes
    expect hexyl_core.hx_is_printable(10) to be no
    expect hexyl_core.hx_is_printable(128) to be no
end
test "hexyl: colorize wraps text in ANSI class codes and resets"
    import hexyl_core
    set esc to bytes.text([27])
    set text_out to hexyl_core.hx_colorize("41", "printable")
    expect text.starts_with(text_out, esc + "[92m") to be yes
    expect text.ends_with(text_out, esc + "[0m") to be yes
    expect text.contains(text_out, "41") to be yes
    set nul_text to hexyl_core.hx_colorize("00", "nul")
    expect text.contains(nul_text, "[91m") to be yes
    set high_text to hexyl_core.hx_colorize("ff", "high")
    expect text.contains(high_text, "[95m") to be yes
end
test "hexyl: render_row shows offset, hex bytes and ASCII"
    import hexyl_core
    set data to bytes.from_text("ABCDEFGH")
    set row to hexyl_core.hx_render_row(data, 0, 8)
    expect text.starts_with(row, "00000000  ") to be yes
    expect text.contains(row, "41 42 43 44 45 46 47 48") to be yes
    expect text.ends_with(row, "  |ABCDEFGH|") to be yes
end
test "hexyl: render_row pads a short final line"
    import hexyl_core
    set data to bytes.from_text("AB")
    set row to hexyl_core.hx_render_row(data, 0, 4)
    expect text.starts_with(row, "00000000  41 42") to be yes
    expect text.ends_with(row, "|AB  |") to be yes
end
test "hexyl: render_row inserts a gap between byte groups"
    import hexyl_core
    set data to bytes.from_text("ABCDEFGHIJKLMNOP")
    set row to hexyl_core.hx_render_row(data, 0, 16)
    expect text.contains(row, "47 48  49 4a") to be yes
    expect text.ends_with(row, "|ABCDEFGHIJKLMNOP|") to be yes
end
test "hexyl: render_row uses dots for control and high bytes"
    import hexyl_core
    set data to [0, 10, 65, 127, 255]
    set row to hexyl_core.hx_render_row(data, 0, 5)
    expect text.contains(row, "00 0a 41 7f ff") to be yes
    expect text.ends_with(row, "|..A..|") to be yes
end
test "hexyl: render_row handles multi-byte UTF-8 byte sequences"
    import hexyl_core
    set data to bytes.from_text("é")
    expect length(data) to be 2
    expect data[0] to be 195
    expect data[1] to be 169
    set row to hexyl_core.hx_render_row(data, 0, 2)
    expect text.contains(row, "c3 a9") to be yes
    expect text.ends_with(row, "|..|") to be yes
    expect hexyl_core.hx_byte_class(data[0]) to be "high"
end
test "hexyl: colored rows contain ANSI codes for each class"
    import hexyl_core
    set data to [0, 65, 255]
    set row to hexyl_core.hx_render_colored_row(data, 0, 3)
    expect text.contains(row, "[91m") to be yes
    expect text.contains(row, "[92m") to be yes
    expect text.contains(row, "[95m") to be yes
    expect text.contains(row, "[0m") to be yes
    expect text.contains(row, "41") to be yes
end
test "hexyl: column header aligns with the data columns"
    import hexyl_core
    set header to hexyl_core.hx_column_header(16)
    expect text.starts_with(header, "Offset  ") to be yes
    expect text.contains(header, "00 01 02 03 04 05 06 07  08 09 0a 0b 0c 0d 0e 0f") to be yes
    expect text.contains(header, "ASCII") to be yes
    set narrow to hexyl_core.hx_column_header(8)
    expect text.contains(narrow, "00 01 02 03 04 05 06 07") to be yes
    expect text.contains(narrow, "08") to be no
end
test "hexyl: render_page_lines returns rows until the data ends"
    import hexyl_core
    set data to bytes.from_text("0123456789abcdefXYZ")
    set lines to hexyl_core.hx_render_page_lines(data, 0, 2, 8, no, length(data))
    expect length(lines) to be 2
    expect text.contains(lines[0], "00000000") to be yes
    expect text.contains(lines[0], "|01234567|") to be yes
    expect text.contains(lines[1], "00000008") to be yes
    expect text.contains(lines[1], "|89abcdef|") to be yes
    set more to hexyl_core.hx_render_page_lines(data, 0, 3, 8, no, length(data))
    expect length(more) to be 3
    expect text.contains(more[2], "|XYZ     |") to be yes
end
test "hexyl: render_page joins the visible page"
    import hexyl_core
    set data to bytes.from_text("0123456789abcdef")
    set page to hexyl_core.hx_render_page(data, 0, 2, 8, no)
    expect text.contains(page, "00000000") to be yes
    expect text.contains(page, "00000008") to be yes
    expect text.contains(page, "|01234567|") to be yes
    expect text.contains(page, "|89abcdef|") to be yes
end
test "hexyl: render_page respects the visible length limit"
    import hexyl_core
    set data to bytes.from_text("0123456789abcdef")
    set lines to hexyl_core.hx_render_page_lines(data, 0, 4, 4, no, 6)
    expect length(lines) to be 2
    expect text.contains(lines[0], "|0123|") to be yes
    expect text.contains(lines[1], "|45  |") to be yes
end
test "hexyl: clamp_offset keeps offsets inside the file"
    import hexyl_core
    expect hexyl_core.hx_clamp_offset(0 - 5, 100) to be 0
    expect hexyl_core.hx_clamp_offset(0, 100) to be 0
    expect hexyl_core.hx_clamp_offset(50, 100) to be 50
    expect hexyl_core.hx_clamp_offset(100, 100) to be 99
    expect hexyl_core.hx_clamp_offset(999, 100) to be 99
    expect hexyl_core.hx_clamp_offset(10, 0) to be 0
end
test "hexyl: page geometry handles empty and partial pages"
    import hexyl_core
    expect hexyl_core.hx_page_bytes(2, 8) to be 16
    expect hexyl_core.hx_page_bytes(0, 8) to be 0
    expect hexyl_core.hx_page_bytes(2, 0) to be 0
    expect hexyl_core.hx_page_count(0, 2, 8) to be 0
    expect hexyl_core.hx_page_count(1, 2, 8) to be 1
    expect hexyl_core.hx_page_count(16, 2, 8) to be 1
    expect hexyl_core.hx_page_count(17, 2, 8) to be 2
    expect hexyl_core.hx_page_count(100, 2, 8) to be 7
    expect hexyl_core.hx_current_page(0, 0, 2, 8) to be 0
    expect hexyl_core.hx_current_page(0, 100, 2, 8) to be 1
    expect hexyl_core.hx_current_page(32, 100, 2, 8) to be 3
    expect hexyl_core.hx_current_page(99, 100, 2, 8) to be 7
    expect hexyl_core.hx_current_page(0, 100, 0, 8) to be 0
    expect hexyl_core.hx_current_page(0, 100, 2, 0) to be 0
    expect hexyl_core.hx_current_page(0, 100, 0 - 1, 8) to be 0
    expect hexyl_core.hx_current_page(0, 100, 2, 0 - 1) to be 0
    set state to {path: "f", data: [], size: 100, offset: 0, width: 0, rows: 0, use_color: no, color_mode: "auto", limit: nothing, message: "", running: yes, show_help: no, search: nothing, search_hex: nothing, search_kind: "text", search_length: 0, search_match: nothing}
    set header to hexyl_core.hx_header(state)
    expect text.contains(header, "page 0/0") to be yes
end
test "hexyl: page navigation moves and clamps at both ends"
    import hexyl_core
    expect hexyl_core.hx_last_page_offset(0, 2, 8) to be 0
    expect hexyl_core.hx_last_page_offset(1, 2, 8) to be 0
    expect hexyl_core.hx_last_page_offset(100, 2, 8) to be 96
    expect hexyl_core.hx_next_page_offset(0, 100, 2, 8) to be 16
    expect hexyl_core.hx_next_page_offset(80, 100, 2, 8) to be 96
    expect hexyl_core.hx_next_page_offset(96, 100, 2, 8) to be 96
    expect hexyl_core.hx_prev_page_offset(96, 100, 2, 8) to be 80
    expect hexyl_core.hx_prev_page_offset(0, 100, 2, 8) to be 0
    expect hexyl_core.hx_line_down_offset(0, 100, 8) to be 8
    expect hexyl_core.hx_line_down_offset(99, 100, 8) to be 99
    expect hexyl_core.hx_line_up_offset(8, 100, 8) to be 0
    expect hexyl_core.hx_line_up_offset(50, 100, 8) to be 42
end
test "hexyl: parse_offset accepts decimal, hex, binary and octal"
    import hexyl_core
    expect hexyl_core.hx_parse_offset("16") to be 16
    expect hexyl_core.hx_parse_offset("0x10") to be 16
    expect hexyl_core.hx_parse_offset("0Xff") to be 255
    expect hexyl_core.hx_parse_offset("0b1010") to be 10
    expect hexyl_core.hx_parse_offset("0o17") to be 15
    expect hexyl_core.hx_parse_offset(" 42 ") to be 42
    expect hexyl_core.hx_parse_offset("-1") to be 0 - 1
    expect hexyl_core.hx_parse_offset("") is nothing to be yes
    expect hexyl_core.hx_parse_offset("zz") is nothing to be yes
    expect hexyl_core.hx_parse_offset("0x") is nothing to be yes
    expect hexyl_core.hx_parse_offset("0b102") is nothing to be yes
    expect hexyl_core.hx_parse_offset(7) is nothing to be yes
    expect hexyl_core.hx_parse_bounded("8", 1, 64) to be 8
    expect hexyl_core.hx_parse_bounded("0", 1, 64) is nothing to be yes
    expect hexyl_core.hx_parse_bounded("65", 1, 64) is nothing to be yes
end
test "hexyl: parse_offset rejects values that would overflow"
    import hexyl_core
    expect hexyl_core.hx_parse_offset("9007199254740991") to be 9007199254740991
    expect hexyl_core.hx_parse_offset("9007199254740992") is nothing to be yes
    expect hexyl_core.hx_parse_offset("0x1fffffffffffff") to be 9007199254740991
    expect hexyl_core.hx_parse_offset("0x20000000000000") is nothing to be yes
    expect hexyl_core.hx_parse_offset("99999999999999999999") is nothing to be yes
    expect hexyl_core.hx_parse_offset("0xffffffffffffffffffff") is nothing to be yes
    expect hexyl_core.hx_parse_offset("0b1111111111111111111111111111111111111111111111111111111111111111") is nothing to be yes
    expect hexyl_core.hx_parse_offset("0o777777777777777777777") is nothing to be yes
    expect hexyl_core.hx_parse_offset("-99999999999999999999") is nothing to be yes
    expect hexyl_core.hx_parse_bounded("99999999999999999999", 0, 9007199254740991) is nothing to be yes
end
test "hexyl: parse_args rejects overflowing numeric options without crashing"
    import hexyl_core
    set huge to "99999999999999999999"
    set bad_offset to hexyl_core.hx_parse_args(["--offset=" + huge, "f"])
    expect length(bad_offset.errors) to be 1
    expect text.contains(bad_offset.errors[0], "non-negative") to be yes
    set separated_offset to hexyl_core.hx_parse_args(["--offset", huge, "f"])
    expect text.contains(separated_offset.errors[0], "non-negative") to be yes
    set bad_length to hexyl_core.hx_parse_args(["--length=" + huge, "f"])
    expect text.contains(bad_length.errors[0], "positive") to be yes
    set separated_length to hexyl_core.hx_parse_args(["--length", huge, "f"])
    expect text.contains(separated_length.errors[0], "positive") to be yes
    set bad_width to hexyl_core.hx_parse_args(["--width=" + huge, "f"])
    expect text.contains(bad_width.errors[0], "1-64") to be yes
    set separated_width to hexyl_core.hx_parse_args(["--width", huge, "f"])
    expect text.contains(separated_width.errors[0], "1-64") to be yes
    set bad_rows to hexyl_core.hx_parse_args(["--rows=" + huge, "f"])
    expect text.contains(bad_rows.errors[0], "1-200") to be yes
    set separated_rows to hexyl_core.hx_parse_args(["--rows", huge, "f"])
    expect text.contains(separated_rows.errors[0], "1-200") to be yes
end
test "hexyl: interactive commands reject overflowing numbers without crashing"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--width=4", "--rows=2", "f"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("0123456789abcdef"))
    set huge to "99999999999999999999"
    set goto to hexyl_core.hx_apply_command(state, "g " + huge)
    expect goto.quit to be no
    expect text.contains(goto.state.message, "invalid offset") to be yes
    set bare to hexyl_core.hx_apply_command(state, huge)
    expect bare.quit to be no
    expect text.contains(bare.state.message, "unknown command") to be yes
    set wide to hexyl_core.hx_apply_command(state, "width " + huge)
    expect text.contains(wide.state.message, "width must be") to be yes
    expect wide.state.width to be 4
    set tall to hexyl_core.hx_apply_command(state, "rows " + huge)
    expect text.contains(tall.state.message, "rows must be") to be yes
    expect tall.state.rows to be 2
end
test "hexyl: default options are safe"
    import hexyl_core
    set options to hexyl_core.hx_default_options()
    expect options.path is nothing to be yes
    expect options.offset to be 0
    expect options.length is nothing to be yes
    expect options.width to be 16
    expect options.rows to be 16
    expect options.color to be "auto"
    expect options.json to be no
    expect options.interactive to be no
    expect options.help to be no
    expect options.version to be no
    expect options.errors to be []
end
test "hexyl: parse_args reads a file path and defaults"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["sample.txt"])
    expect options.path to be "sample.txt"
    expect options.offset to be 0
    expect options.width to be 16
    expect options.rows to be 16
    expect options.color to be "auto"
    expect options.json to be no
    expect options.interactive to be no
    expect options.errors to be []
end
test "hexyl: parse_args reads every layout and output option"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["-i", "--json", "--color=always", "--offset=0x10", "--length=32", "--width=8", "--rows=4", "sample.bin"])
    expect options.path to be "sample.bin"
    expect options.interactive to be yes
    expect options.json to be yes
    expect options.color to be "always"
    expect options.offset to be 16
    expect options.length to be 32
    expect options.width to be 8
    expect options.rows to be 4
    expect options.errors to be []
end
test "hexyl: parse_args reads separated option values"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["-o", "0b101", "-l", "7", "-w", "4", "-r", "2", "f"])
    expect options.offset to be 5
    expect options.length to be 7
    expect options.width to be 4
    expect options.rows to be 2
    expect options.errors to be []
end
test "hexyl: parse_args normalizes color flags"
    import hexyl_core
    expect hexyl_core.hx_parse_args(["--no-color", "f"]).color to be "never"
    expect hexyl_core.hx_parse_args(["--plain", "f"]).color to be "never"
    expect hexyl_core.hx_parse_args(["--color", "f"]).color to be "always"
    expect hexyl_core.hx_parse_args(["--color=auto", "f"]).color to be "auto"
    expect hexyl_core.hx_parse_args(["--color=never", "f"]).color to be "never"
end
test "hexyl: parse_args supports a target separator and stdin dash"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--", "-weird-name"])
    expect options.path to be "-weird-name"
    expect options.errors to be []
    set dash to hexyl_core.hx_parse_args(["--width=8", "-"])
    expect dash.path to be "-"
    expect dash.errors to be []
end
test "hexyl: parse_args reports missing files and bad options"
    import hexyl_core
    set missing to hexyl_core.hx_parse_args([])
    expect length(missing.errors) to be 1
    expect text.contains(missing.errors[0], "missing FILE") to be yes
    set unknown to hexyl_core.hx_parse_args(["--bogus", "f"])
    expect length(unknown.errors) to be 1
    expect text.contains(unknown.errors[0], "unknown option") to be yes
    set bad_color to hexyl_core.hx_parse_args(["--color=purple", "f"])
    expect text.contains(bad_color.errors[0], "invalid color mode") to be yes
    set two_files to hexyl_core.hx_parse_args(["a", "b"])
    expect text.contains(two_files.errors[0], "single file") to be yes
end
test "hexyl: parse_args validates numeric ranges"
    import hexyl_core
    set bad_offset to hexyl_core.hx_parse_args(["--offset=nope", "f"])
    expect text.contains(bad_offset.errors[0], "non-negative") to be yes
    set bad_length to hexyl_core.hx_parse_args(["--length=0", "f"])
    expect text.contains(bad_length.errors[0], "positive") to be yes
    set bad_width to hexyl_core.hx_parse_args(["--width=65", "f"])
    expect text.contains(bad_width.errors[0], "1-64") to be yes
    set bad_rows to hexyl_core.hx_parse_args(["--rows=0", "f"])
    expect text.contains(bad_rows.errors[0], "1-200") to be yes
    set missing_value to hexyl_core.hx_parse_args(["-o"])
    expect text.contains(missing_value.errors[0], "needs a value") to be yes
end
test "hexyl: load_file converts a real file to bytes"
    import hexyl_core
    set path to "tests/.hexyl_sample.txt"
    files.write(path, "Hello, hex!\n")
    set loaded to hexyl_core.hx_load_file(path)
    expect loaded.ok to be yes
    expect loaded.size to be 12
    expect loaded.data[0] to be 72
    expect loaded.data[10] to be 33
    expect loaded.data[11] to be 10
    expect loaded.message to be ""
    files.delete(path)
end
test "hexyl: load_file preserves UTF-8 byte sequences"
    import hexyl_core
    set path to "tests/.hexyl_unicode.txt"
    files.write(path, "café")
    set loaded to hexyl_core.hx_load_file(path)
    expect loaded.ok to be yes
    expect loaded.size to be 5
    expect loaded.data[3] to be 195
    expect loaded.data[4] to be 169
    expect hexyl_core.hx_byte_class(loaded.data[4]) to be "high"
    files.delete(path)
end
test "hexyl: load_file reads empty files and reports missing paths"
    import hexyl_core
    set path to "tests/.hexyl_empty.txt"
    files.write(path, "")
    set loaded to hexyl_core.hx_load_file(path)
    expect loaded.ok to be yes
    expect loaded.size to be 0
    expect loaded.data to be []
    files.delete(path)
    set missing to hexyl_core.hx_load_file("tests/.hexyl_does_not_exist.txt")
    expect missing.ok to be no
    expect missing.size to be 0
    expect text.contains(missing.message, "cannot read") to be yes
end
test "hexyl: initial state resolves color and clamps the offset"
    import hexyl_core
    set data to bytes.from_text("0123456789abcdef")
    set colored to hexyl_core.hx_parse_args(["--color=always", "--offset=5", "--length=4", "f"])
    set state to hexyl_core.hx_initial_state(colored, data)
    expect state.size to be 16
    expect state.offset to be 5
    expect state.width to be 16
    expect state.rows to be 16
    expect state.use_color to be yes
    expect state.color_mode to be "always"
    expect state.limit to be 4
    expect state.running to be yes
    expect state.show_help to be no
    expect hexyl_core.hx_visible_finish(state) to be 9
    set plain to hexyl_core.hx_parse_args(["--color=auto", "--offset=999", "f"])
    set plain_state to hexyl_core.hx_initial_state(plain, data)
    expect plain_state.use_color to be no
    expect plain_state.offset to be 15
    set never to hexyl_core.hx_parse_args(["--no-color", "f"])
    expect hexyl_core.hx_initial_state(never, data).use_color to be no
end
test "hexyl: visible_finish caps at the file size"
    import hexyl_core
    set data to bytes.from_text("0123456789abcdef")
    set options to hexyl_core.hx_parse_args(["--offset=10", "--length=100", "f"])
    set state to hexyl_core.hx_initial_state(options, data)
    expect hexyl_core.hx_visible_finish(state) to be 16
    set state.limit to nothing
    expect hexyl_core.hx_visible_finish(state) to be 16
    set state.limit to 0
    expect hexyl_core.hx_visible_finish(state) to be 10
end
test "hexyl: render_screen shows header, body and footer"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["sample.txt"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("Hello\nWorld\n"))
    set screen to hexyl_core.hx_render_screen(state)
    expect text.contains(screen, "app-hexyl 0.1.0") to be yes
    expect text.contains(screen, "sample.txt") to be yes
    expect text.contains(screen, "Offset") to be yes
    expect text.contains(screen, "ASCII") to be yes
    expect text.contains(screen, "48 65 6c 6c 6f") to be yes
    expect text.contains(screen, "Hello.World.") to be yes
    expect text.contains(screen, "bytes 0-11 of 12") to be yes
end
test "hexyl: header and screen sanitize control characters in paths"
    import hexyl_core
    set esc to bytes.text([27])
    set del to bytes.text([127])
    set c1_csi to bytes.text([194,155])
    set c1_nel to bytes.text([194,133])
    set bidi_override to bytes.text([226,128,174])
    set dirty to "evil" + esc + "[31mred" + "\n" + "FORGED" + "\r" + del
    set options to hexyl_core.hx_parse_args([dirty])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("AB"))
    set header to hexyl_core.hx_header(state)
    expect text.contains(header, esc) to be no
    expect text.contains(header, "\n") to be no
    expect text.contains(header, "\r") to be no
    expect text.contains(header, del) to be no
    expect text.contains(header, "evil?[31mred?FORGED??") to be yes
    set screen to hexyl_core.hx_render_screen(state)
    expect text.contains(screen, esc) to be no
    expect text.contains(screen, del) to be no
    expect text.contains(screen, "evil?[31mred?FORGED??") to be yes
    set hostile to "evil" + c1_csi + "31mRED" + c1_nel + "FORGED" + bidi_override
    set hostile_options to hexyl_core.hx_parse_args([hostile])
    set hostile_state to hexyl_core.hx_initial_state(hostile_options, bytes.from_text("AB"))
    set hostile_header to hexyl_core.hx_header(hostile_state)
    expect text.contains(hostile_header, c1_csi) to be no
    expect text.contains(hostile_header, c1_nel) to be no
    expect text.contains(hostile_header, bidi_override) to be no
    expect text.contains(hostile_header, "evil?31mRED?FORGED?") to be yes
    set hostile_screen to hexyl_core.hx_render_screen(hostile_state)
    expect text.contains(hostile_screen, c1_csi) to be no
    expect text.contains(hostile_screen, c1_nel) to be no
    expect text.contains(hostile_screen, bidi_override) to be no
    set report to hexyl_core.hx_render_json(state)
    expect report.path to be dirty
    set hostile_report to hexyl_core.hx_render_json(hostile_state)
    expect hostile_report.path to be hostile
    set serialized to json.stringify(hostile_report)
    expect text.contains(serialized, c1_csi) to be yes
    set escaped to hexyl_core.hx_json_escape_unsafe(serialized)
    expect text.contains(escaped, c1_csi) to be no
    expect text.contains(escaped, c1_nel) to be no
    expect text.contains(escaped, bidi_override) to be no
    expect text.contains(escaped, "\\u009b") to be yes
    expect text.contains(escaped, "\\u0085") to be yes
    expect text.contains(escaped, "\\u202e") to be yes
    set parsed to json.parse(escaped)
    expect parsed.path to be hostile
    set state.message to "note" + esc + "[31m"
    set message_screen to hexyl_core.hx_render_screen(state)
    expect text.contains(message_screen, esc) to be no
    expect text.contains(message_screen, "note?[31m") to be yes
    set missing to hexyl_core.hx_load_file("missing" + esc + "[31m\nfile")
    expect missing.ok to be no
    expect text.contains(missing.message, esc) to be no
    expect text.contains(missing.message, "\n") to be no
    set hostile_missing to hexyl_core.hx_load_file("missing" + c1_csi + "31mRED" + c1_nel + "FORGED" + bidi_override)
    expect hostile_missing.ok to be no
    expect text.contains(hostile_missing.message, c1_csi) to be no
    expect text.contains(hostile_missing.message, c1_nel) to be no
    expect text.contains(hostile_missing.message, bidi_override) to be no
    expect text.contains(hostile_missing.message, "missing?31mRED?FORGED?") to be yes
end
test "hexyl: option and command diagnostics sanitize control characters"
    import hexyl_core
    set esc to bytes.text([27])
    set c1_csi to bytes.text([194,155])
    set c1_nel to bytes.text([194,133])
    set bidi_override to bytes.text([226,128,174])
    set dirty_option to "bad" + esc + "[31m\nx" + c1_csi + "y" + c1_nel + "z" + bidi_override
    set color to hexyl_core.hx_parse_args(["--color=" + dirty_option, "f"])
    expect text.contains(color.errors[0], esc) to be no
    expect text.contains(color.errors[0], "\n") to be no
    expect text.contains(color.errors[0], c1_csi) to be no
    expect text.contains(color.errors[0], c1_nel) to be no
    expect text.contains(color.errors[0], bidi_override) to be no
    expect text.contains(color.errors[0], "bad?[31m?x?y?z?") to be yes
    set unknown to hexyl_core.hx_parse_args(["--" + dirty_option, "f"])
    expect text.contains(unknown.errors[0], esc) to be no
    expect text.contains(unknown.errors[0], "\n") to be no
    expect text.contains(unknown.errors[0], c1_csi) to be no
    set options to hexyl_core.hx_parse_args(["--width=4", "f"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("0123"))
    set dirty_command to "bad" + esc + "[31m" + c1_csi + "x" + c1_nel + bidi_override
    set invalid to hexyl_core.hx_apply_command(state, "g " + dirty_command)
    expect text.contains(invalid.state.message, esc) to be no
    expect text.contains(invalid.state.message, c1_csi) to be no
    expect text.contains(invalid.state.message, c1_nel) to be no
    expect text.contains(invalid.state.message, bidi_override) to be no
    expect text.contains(invalid.state.message, "bad?[31m?x??") to be yes
    set unknown_command to hexyl_core.hx_apply_command(state, dirty_command)
    expect text.contains(unknown_command.state.message, esc) to be no
    expect text.contains(unknown_command.state.message, c1_csi) to be no
    expect text.contains(unknown_command.state.message, "bad?[31m?x??") to be yes
end
test "hexyl: sanitize preserves printable Unicode and replaces invisible controls"
    import hexyl_core
    set c1_csi to bytes.text([194,155])
    set c1_nel to bytes.text([194,133])
    set bidi_override to bytes.text([226,128,174])
    set bidi_isolate to bytes.text([226,129,166])
    set zero_width to bytes.text([226,128,139])
    set dirty to "a" + c1_csi + "b" + c1_nel + "c" + bidi_override + "d" + bidi_isolate + "e" + zero_width + "f"
    set clean to hexyl_core.hx_sanitize(dirty)
    expect clean to be "a?b?c?d?e?f"
    expect text.contains(clean, c1_csi) to be no
    expect text.contains(clean, c1_nel) to be no
    expect text.contains(clean, bidi_override) to be no
    expect text.contains(clean, bidi_isolate) to be no
    expect text.contains(clean, zero_width) to be no
    expect hexyl_core.hx_sanitize("café 😀") to be "café 😀"
    expect hexyl_core.hx_utf8_codepoint(bytes.from_text("A")) to be 65
    expect hexyl_core.hx_utf8_codepoint(bytes.from_text("é")) to be 233
    expect hexyl_core.hx_utf8_codepoint(bytes.from_text("😀")) to be 128512
    expect hexyl_core.hx_utf8_codepoint(bytes.from_text(c1_csi)) to be 155
end
test "hexyl: render_screen shows help and a byte-class legend on request"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--color=always", "sample.txt"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("ABC"))
    set state.show_help to yes
    set screen to hexyl_core.hx_render_screen(state)
    expect text.contains(screen, "Keys:") to be yes
    expect text.contains(screen, "classes:") to be yes
    expect text.contains(screen, "NUL") to be yes
    expect text.contains(screen, "TXT") to be yes
end
test "hexyl: render_screen handles empty files"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["empty.bin"])
    set state to hexyl_core.hx_initial_state(options, [])
    set screen to hexyl_core.hx_render_screen(state)
    expect text.contains(screen, "(empty file)") to be yes
    expect text.contains(screen, "empty file") to be yes
    expect text.contains(screen, "0 bytes") to be yes
    expect text.contains(screen, "page 0/0") to be yes
    set next to hexyl_core.hx_apply_command(state, "n")
    expect next.state.message to be "empty file"
    set next_screen to hexyl_core.hx_render_screen(next.state)
    expect text.contains(next_screen, "empty file  empty file") to be no
    set report to json.parse(json.stringify(hexyl_core.hx_render_json(state)))
    expect report.page to be 0
    expect report.pages to be 0
    expect length(report.lines) to be 0
end
test "hexyl: render_json exposes the visible page and classes"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--width=4", "--rows=2", "--offset=8", "--length=4", "sample.bin"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("0123456789abcdef"))
    set report to hexyl_core.hx_render_json(state)
    set parsed to json.parse(json.stringify(report))
    expect parsed.size to be 16
    expect parsed.offset to be 8
    expect parsed.width to be 4
    expect parsed.rows to be 2
    expect parsed.limit to be 4
    expect parsed.page to be 2
    expect parsed.pages to be 2
    expect length(parsed.lines) to be 1
    expect parsed.lines[0].offset to be 8
    expect parsed.lines[0].hex to be "38 39 61 62"
    expect parsed.lines[0].ascii to be "89ab"
    expect parsed.lines[0].classes to be ["printable", "printable", "printable", "printable"]
end
test "hexyl: render_json includes padding for a short final row"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--width=4", "--rows=2", "sample.bin"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("ABCDEF"))
    set parsed to json.parse(json.stringify(hexyl_core.hx_render_json(state)))
    expect length(parsed.lines) to be 2
    expect parsed.lines[1].ascii to be "EF  "
    expect parsed.lines[1].classes to be ["printable", "printable", "padding", "padding"]
end
test "hexyl: commands quit on blank lines and q"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--width=4", "--rows=2", "f"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("0123456789012345678901234567890123456789"))
    set blank to hexyl_core.hx_apply_command(state, "   ")
    expect blank.quit to be yes
    expect blank.state.running to be no
    set quit to hexyl_core.hx_apply_command(state, "q")
    expect quit.quit to be yes
    set exit to hexyl_core.hx_apply_command(state, "QUIT")
    expect exit.quit to be yes
end
test "hexyl: commands page and scroll through the file"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--width=4", "--rows=2", "f"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("0123456789012345678901234567890123456789"))
    set next to hexyl_core.hx_apply_command(state, "next")
    expect next.state.offset to be 8
    expect text.contains(next.state.message, "page 2/5") to be yes
    set prev to hexyl_core.hx_apply_command(next.state, "prev")
    expect prev.state.offset to be 0
    set down to hexyl_core.hx_apply_command(state, "j")
    expect down.state.offset to be 4
    set up to hexyl_core.hx_apply_command(down.state, "k")
    expect up.state.offset to be 0
    set last to hexyl_core.hx_apply_command(state, "G")
    expect last.state.offset to be 32
    set home to hexyl_core.hx_apply_command(last.state, "home")
    expect home.state.offset to be 0
end
test "hexyl: commands jump to decimal and hex offsets"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--width=4", "--rows=2", "f"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("0123456789012345678901234567890123456789"))
    set goto_hex to hexyl_core.hx_apply_command(state, "g 0x10")
    expect goto_hex.state.offset to be 16
    expect text.contains(goto_hex.state.message, "00000010") to be yes
    set goto_decimal to hexyl_core.hx_apply_command(state, "g 12")
    expect goto_decimal.state.offset to be 12
    set colon to hexyl_core.hx_apply_command(state, ":0x20")
    expect colon.state.offset to be 32
    set bare to hexyl_core.hx_apply_command(state, "0b110")
    expect bare.state.offset to be 6
    set invalid to hexyl_core.hx_apply_command(state, "g nope")
    expect text.contains(invalid.state.message, "invalid offset") to be yes
    expect invalid.state.offset to be 0
end
test "hexyl: commands change width, rows and color"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--width=4", "--rows=2", "f"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("0123456789abcdef"))
    set wide to hexyl_core.hx_apply_command(state, "width 8")
    expect wide.state.width to be 8
    expect wide.state.message to be "width 8"
    set bad_width to hexyl_core.hx_apply_command(wide.state, "width 0")
    expect bad_width.state.width to be 8
    expect text.contains(bad_width.state.message, "1-64") to be yes
    set tall to hexyl_core.hx_apply_command(state, "rows 4")
    expect tall.state.rows to be 4
    set bad_rows to hexyl_core.hx_apply_command(tall.state, "rows 0")
    expect bad_rows.state.rows to be 4
    expect text.contains(bad_rows.state.message, "1-200") to be yes
    set colored to hexyl_core.hx_apply_command(state, "color on")
    expect colored.state.use_color to be yes
    expect colored.state.color_mode to be "always"
    set plain to hexyl_core.hx_apply_command(colored.state, "color off")
    expect plain.state.use_color to be no
    expect plain.state.color_mode to be "never"
    set auto to hexyl_core.hx_apply_command(colored.state, "color auto")
    expect auto.state.use_color to be no
    expect auto.state.color_mode to be "auto"
    set bad_color to hexyl_core.hx_apply_command(state, "color purple")
    expect text.contains(bad_color.state.message, "must be on, off, or auto") to be yes
end
test "hexyl: commands toggle help and handle unknown input"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--width=4", "--rows=2", "f"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("0123456789abcdef"))
    set on to hexyl_core.hx_apply_command(state, "help")
    expect on.state.show_help to be yes
    expect on.state.message to be "help on"
    set off to hexyl_core.hx_apply_command(on.state, "?")
    expect off.state.show_help to be no
    expect off.state.message to be "help off"
    set unknown to hexyl_core.hx_apply_command(state, "bogus")
    expect text.contains(unknown.state.message, "unknown command") to be yes
    expect unknown.quit to be no
end
test "hexyl: reload re-reads the file and keeps the viewer usable"
    import hexyl_core
    set path to "tests/.hexyl_reload.txt"
    files.write(path, "1234")
    set options to hexyl_core.hx_parse_args(["--width=4", "--rows=2", path])
    set loaded to hexyl_core.hx_load_file(path)
    set state to hexyl_core.hx_initial_state(options, loaded.data)
    files.write(path, "12345678")
    set reloaded to hexyl_core.hx_apply_command(state, "reload")
    expect reloaded.state.size to be 8
    expect text.contains(reloaded.state.message, "reloaded 8 bytes") to be yes
    set refreshed to hexyl_core.hx_apply_command(reloaded.state, "refresh")
    expect refreshed.state.message to be "refreshed"
    files.delete(path)
end
test "hexyl: reload reports a file that disappeared"
    import hexyl_core
    set path to "tests/.hexyl_vanished.txt"
    files.write(path, "abc")
    set options to hexyl_core.hx_parse_args([path])
    set loaded to hexyl_core.hx_load_file(path)
    set state to hexyl_core.hx_initial_state(options, loaded.data)
    files.delete(path)
    set outcome to hexyl_core.hx_apply_command(state, "reload")
    expect outcome.state.size to be 3
    expect text.contains(outcome.state.message, "cannot read") to be yes
end
test "hexyl: help text documents the CLI and core limits"
    import hexyl_core
    set help to hexyl_core.hx_help_text()
    expect text.contains(help, "app-hexyl") to be yes
    expect text.contains(help, "--offset") to be yes
    expect text.contains(help, "--json") to be yes
    expect text.contains(help, "--interactive") to be yes
    expect text.contains(help, "Byte classes") to be yes
    expect text.contains(help, "UTF-8") to be yes
    expect text.contains(help, "--search") to be yes
    expect text.contains(help, "--search-hex") to be yes
    expect text.contains(help, "find-next") to be yes
end
test "hexyl: parse_hex_pattern accepts common separators and prefixes"
    import hexyl_core
    expect hexyl_core.hx_parse_hex_pattern("41 42") to be [65, 66]
    expect hexyl_core.hx_parse_hex_pattern("4142") to be [65, 66]
    expect hexyl_core.hx_parse_hex_pattern("0x41 0x42") to be [65, 66]
    expect hexyl_core.hx_parse_hex_pattern("0X4142") to be [65, 66]
    expect hexyl_core.hx_parse_hex_pattern("41:42") to be [65, 66]
    expect hexyl_core.hx_parse_hex_pattern("41-42") to be [65, 66]
    expect hexyl_core.hx_parse_hex_pattern("41_42") to be [65, 66]
    expect hexyl_core.hx_parse_hex_pattern("\t41\n42 ") to be [65, 66]
    expect hexyl_core.hx_parse_hex_pattern("4") to be [4]
    expect hexyl_core.hx_parse_hex_pattern("0x4") to be [4]
    expect hexyl_core.hx_parse_hex_pattern("") is nothing to be yes
    expect hexyl_core.hx_parse_hex_pattern("zz") is nothing to be yes
    expect hexyl_core.hx_parse_hex_pattern("0x") is nothing to be yes
    expect hexyl_core.hx_parse_hex_pattern("4g") is nothing to be yes
    expect hexyl_core.hx_parse_hex_pattern("abc") is nothing to be yes
    expect hexyl_core.hx_parse_hex_pattern(65) is nothing to be yes
end
test "hexyl: find_bytes locates matches, handles overlap and wraps"
    import hexyl_core
    set data to bytes.from_text("abcabc")
    set needle to bytes.from_text("abc")
    expect hexyl_core.hx_find_bytes(data, needle, 0, no) to be 0
    expect hexyl_core.hx_find_bytes(data, needle, 1, no) to be 3
    expect hexyl_core.hx_find_bytes(data, needle, 4, no) is nothing to be yes
    expect hexyl_core.hx_find_bytes(data, needle, 4, yes) to be 0
    expect hexyl_core.hx_find_bytes(data, needle, 99, no) is nothing to be yes
    expect hexyl_core.hx_find_bytes(data, needle, 99, yes) to be 0
    expect hexyl_core.hx_find_bytes(data, needle, 0 - 5, no) to be 0
    expect hexyl_core.hx_find_bytes(data, [], 0, yes) is nothing to be yes
    expect hexyl_core.hx_find_bytes(data, bytes.from_text("zz"), 0, yes) is nothing to be yes
    set repeated to bytes.from_text("aaaa")
    expect hexyl_core.hx_find_bytes(repeated, bytes.from_text("aa"), 1, no) to be 1
    expect hexyl_core.hx_find_bytes("not a list", needle, 0, yes) is nothing to be yes
    expect hexyl_core.hx_find_bytes(data, needle, nothing, yes) is nothing to be yes
    expect hexyl_core.hx_match_at(data, 0, needle) to be yes
    expect hexyl_core.hx_match_at(data, 3, needle) to be yes
    expect hexyl_core.hx_match_at(data, 1, needle) to be no
    expect hexyl_core.hx_match_at(data, 5, needle) to be no
    expect hexyl_core.hx_match_at("not a list", 0, needle) to be no
    expect hexyl_core.hx_match_at(data, nothing, needle) to be no
end
test "hexyl: find_previous searches backward and wraps"
    import hexyl_core
    set data to bytes.from_text("abcabc")
    set needle to bytes.from_text("abc")
    expect hexyl_core.hx_find_previous(data, needle, 6, no) to be 3
    expect hexyl_core.hx_find_previous(data, needle, 3, no) to be 0
    expect hexyl_core.hx_find_previous(data, needle, 1, no) to be 0
    expect hexyl_core.hx_find_previous(data, needle, 1, yes) to be 0
    set suffix to bytes.from_text("bc")
    expect hexyl_core.hx_find_previous(data, suffix, 1, no) is nothing to be yes
    expect hexyl_core.hx_find_previous(data, suffix, 1, yes) to be 4
    expect hexyl_core.hx_find_previous(data, needle, 0, yes) to be 3
    expect hexyl_core.hx_find_previous(data, needle, 99, no) to be 3
    expect hexyl_core.hx_find_previous(data, needle, 0, no) is nothing to be yes
    set repeated to bytes.from_text("aaaa")
    expect hexyl_core.hx_find_previous(repeated, bytes.from_text("aa"), 4, no) to be 2
    expect hexyl_core.hx_find_previous(data, [], 6, yes) is nothing to be yes
    expect hexyl_core.hx_find_previous(data, needle, nothing, yes) is nothing to be yes
end
test "hexyl: parse_args reads search and search-hex options"
    import hexyl_core
    set text_search to hexyl_core.hx_parse_args(["-s", "Hello", "f"])
    expect text_search.search to be "Hello"
    expect text_search.search_hex is nothing to be yes
    expect text_search.errors to be []
    expect hexyl_core.hx_parse_args(["--find", "Hi", "f"]).search to be "Hi"
    expect hexyl_core.hx_parse_args(["--search=Hi", "f"]).search to be "Hi"
    expect hexyl_core.hx_parse_args(["--find=Hi", "f"]).search to be "Hi"
    set hex_search to hexyl_core.hx_parse_args(["-x", "41 42", "f"])
    expect hex_search.search_hex to be "41 42"
    expect hex_search.search is nothing to be yes
    expect hexyl_core.hx_parse_args(["--find-hex", "4142", "f"]).search_hex to be "4142"
    expect hexyl_core.hx_parse_args(["--search-hex=0x41", "f"]).search_hex to be "0x41"
    expect hexyl_core.hx_parse_args(["--find-hex=41", "f"]).search_hex to be "41"
end
test "hexyl: parse_args rejects invalid or conflicting search options"
    import hexyl_core
    set missing to hexyl_core.hx_parse_args(["--search"])
    expect text.contains(missing.errors[0], "needs a text value") to be yes
    set missing_hex to hexyl_core.hx_parse_args(["--search-hex"])
    expect text.contains(missing_hex.errors[0], "needs a hex pattern") to be yes
    set empty to hexyl_core.hx_parse_args(["--search=", "f"])
    expect text.contains(empty.errors[0], "non-empty") to be yes
    set bad_hex to hexyl_core.hx_parse_args(["--search-hex=zz", "f"])
    expect text.contains(bad_hex.errors[0], "invalid hex pattern") to be yes
    set both to hexyl_core.hx_parse_args(["--search=Hi", "--search-hex=41", "f"])
    expect text.contains(both.errors[0], "either --search or --search-hex") to be yes
end
test "hexyl: initial state jumps to text and hex search matches"
    import hexyl_core
    set data to bytes.from_text("xxHelloHello")
    set options to hexyl_core.hx_parse_args(["--search=Hello", "f"])
    set state to hexyl_core.hx_initial_state(options, data)
    expect state.offset to be 2
    expect state.search_match to be 2
    expect state.search_length to be 5
    expect state.search_kind to be "text"
    expect state.search to be "Hello"
    expect text.contains(state.message, "found 5 byte(s) at 00000002") to be yes
    set later_options to hexyl_core.hx_parse_args(["--search=Hello", "--offset=3", "f"])
    set later to hexyl_core.hx_initial_state(later_options, data)
    expect later.offset to be 7
    set missing_options to hexyl_core.hx_parse_args(["--search=zzz", "f"])
    set missing to hexyl_core.hx_initial_state(missing_options, data)
    expect missing.offset to be 0
    expect text.contains(missing.message, "text not found") to be yes
    set binary to [0, 1, 2, 3, 0, 1]
    set hex_options to hexyl_core.hx_parse_args(["--search-hex=0001", "--offset=1", "f"])
    set hex_state to hexyl_core.hx_initial_state(hex_options, binary)
    expect hex_state.offset to be 4
    expect hex_state.search_kind to be "hex"
    expect hex_state.search_length to be 2
end
test "hexyl: initial state reports invalid search patterns without moving"
    import hexyl_core
    set options to hexyl_core.hx_default_options()
    set options.path to "f"
    set options.search_hex to "zz"
    set state to hexyl_core.hx_initial_state(options, [1, 2, 3])
    expect state.offset to be 0
    expect state.search_match is nothing to be yes
    expect text.contains(state.message, "invalid search pattern") to be yes
end
test "hexyl: interactive search commands move forward, backward, and wrap"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--width=4", "--rows=2", "f"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("abcabcabc"))
    set first to hexyl_core.hx_apply_command(state, "find abc")
    expect first.state.offset to be 0
    expect first.state.search_kind to be "text"
    expect text.contains(first.state.message, "found 3 byte(s)") to be yes
    set next to hexyl_core.hx_apply_command(first.state, "find-next")
    expect next.state.offset to be 3
    set third to hexyl_core.hx_apply_command(next.state, "find-next")
    expect third.state.offset to be 6
    set wrapped to hexyl_core.hx_apply_command(third.state, "find-next")
    expect wrapped.state.offset to be 0
    set previous to hexyl_core.hx_apply_command(first.state, "S")
    expect previous.state.offset to be 6
    set previous_again to hexyl_core.hx_apply_command(previous.state, "find-prev")
    expect previous_again.state.offset to be 3
    set missing to hexyl_core.hx_apply_command(previous_again.state, "find zzz")
    expect missing.state.offset to be 3
    expect text.contains(missing.state.message, "text not found") to be yes
end
test "hexyl: interactive hex search commands parse byte patterns"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--width=4", "--rows=2", "f"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("abcabc"))
    set first to hexyl_core.hx_apply_command(state, "find-hex 62")
    expect first.state.offset to be 1
    expect first.state.search_kind to be "hex"
    expect first.state.search_hex to be "62"
    set next to hexyl_core.hx_apply_command(first.state, "find-hex")
    expect next.state.offset to be 4
    set previous to hexyl_core.hx_apply_command(next.state, "find-hex-prev")
    expect previous.state.offset to be 1
    set pair to hexyl_core.hx_apply_command(state, "x 62 63")
    expect pair.state.offset to be 1
    expect pair.state.search_length to be 2
    set invalid to hexyl_core.hx_apply_command(pair.state, "find-hex zz")
    expect invalid.state.offset to be 1
    expect text.contains(invalid.state.message, "invalid hex pattern") to be yes
    set no_pattern to hexyl_core.hx_apply_command(state, "find-hex")
    expect text.contains(no_pattern.state.message, "needs a hex pattern") to be yes
    set no_text to hexyl_core.hx_apply_command(state, "find")
    expect text.contains(no_text.state.message, "needs a text pattern") to be yes
end
test "hexyl: search results are exposed in JSON output"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--search=bc", "--width=4", "f"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("abcabc"))
    set parsed to json.parse(json.stringify(hexyl_core.hx_render_json(state)))
    expect parsed.search_kind to be "text"
    expect parsed.search to be "bc"
    expect parsed.search_match to be 1
    expect parsed.search_length to be 2
    expect parsed.offset to be 1
end
test "hexyl: commands do not mutate the caller's state record"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--width=4", "--rows=2", "f"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("0123456789abcdef"))
    set moved to hexyl_core.hx_apply_command(state, "g 8")
    expect moved.state.offset to be 8
    expect state.offset to be 0
    set wide to hexyl_core.hx_apply_command(state, "width 8")
    expect wide.state.width to be 8
    expect state.width to be 4
    set searched to hexyl_core.hx_apply_command(state, "find 89")
    expect searched.state.offset to be 8
    expect state.search_match is nothing to be yes
end
test "hexyl: parse_offset accepts signs and digit separators"
    import hexyl_core
    expect hexyl_core.hx_parse_offset("+16") to be 16
    expect hexyl_core.hx_parse_offset("1_000") to be 1000
    expect hexyl_core.hx_parse_offset("0x1_000") to be 4096
    expect hexyl_core.hx_parse_offset("-0x10") to be 0 - 16
    expect hexyl_core.hx_parse_offset("0b1010_1010") to be 170
    expect hexyl_core.hx_parse_offset("0o1_7") to be 15
    expect hexyl_core.hx_parse_offset("9_007_199_254_740_991") to be 9007199254740991
    expect hexyl_core.hx_parse_offset("_1") is nothing to be yes
    expect hexyl_core.hx_parse_offset("1_") is nothing to be yes
    expect hexyl_core.hx_parse_offset("1__0") is nothing to be yes
    expect hexyl_core.hx_parse_offset("0x_1") is nothing to be yes
    expect hexyl_core.hx_parse_offset("++1") is nothing to be yes
    expect hexyl_core.hx_parse_offset("+-1") is nothing to be yes
    expect hexyl_core.hx_parse_offset("9_007_199_254_740_992") is nothing to be yes
end
test "hexyl: cell_in_match covers only the active match range"
    import hexyl_core
    expect hexyl_core.hx_cell_in_match(2, 2, 3) to be yes
    expect hexyl_core.hx_cell_in_match(3, 2, 3) to be yes
    expect hexyl_core.hx_cell_in_match(4, 2, 3) to be yes
    expect hexyl_core.hx_cell_in_match(1, 2, 3) to be no
    expect hexyl_core.hx_cell_in_match(5, 2, 3) to be no
    expect hexyl_core.hx_cell_in_match(2, nothing, 3) to be no
    expect hexyl_core.hx_cell_in_match(2, 2, 0) to be no
    expect hexyl_core.hx_cell_in_match(2, 2, 0 - 1) to be no
end
test "hexyl: style_cell adds class color and optional reverse highlight"
    import hexyl_core
    set esc to bytes.text([27])
    set plain to hexyl_core.hx_style_cell("41", "printable", no, yes)
    expect plain to be "41"
    set colored to hexyl_core.hx_style_cell("41", "printable", yes, no)
    expect text.contains(colored, esc + "[92m") to be yes
    expect text.contains(colored, esc + "[7m") to be no
    set highlighted to hexyl_core.hx_style_cell("41", "printable", yes, yes)
    expect text.starts_with(highlighted, esc + "[7m") to be yes
    expect text.contains(highlighted, esc + "[92m") to be yes
    expect text.ends_with(highlighted, esc + "[27m") to be yes
end
test "hexyl: screen highlights the active search match when color is enabled"
    import hexyl_core
    set data to bytes.from_text("xxneedlexx")
    set colored_options to hexyl_core.hx_parse_args(["--color=always", "--search=needle", "--width=8", "--rows=2", "f"])
    set colored_state to hexyl_core.hx_initial_state(colored_options, data)
    expect colored_state.offset to be 2
    expect colored_state.search_length to be 6
    set colored_screen to hexyl_core.hx_render_screen(colored_state)
    expect text.contains(colored_screen, "[7m") to be yes
    expect text.contains(colored_screen, "[27m") to be yes
    expect text.contains(colored_screen, "6e") to be yes
    set plain_options to hexyl_core.hx_parse_args(["--search=needle", "--width=8", "--rows=2", "f"])
    set plain_state to hexyl_core.hx_initial_state(plain_options, data)
    set plain_screen to hexyl_core.hx_render_screen(plain_state)
    expect text.contains(plain_screen, "[7m") to be no
    expect text.contains(plain_screen, "|needlexx|") to be yes
end
test "hexyl: split_quoted parses spaces, empty tokens and escapes"
    import hexyl_core
    expect hexyl_core.hx_split_quoted("find \"hello world\"") to be ["find", "hello world"]
    expect hexyl_core.hx_split_quoted("  a\tb  ") to be ["a", "b"]
    expect hexyl_core.hx_split_quoted("find ''") to be ["find", ""]
    expect hexyl_core.hx_split_quoted("find a\\ b") to be ["find", "a b"]
    expect hexyl_core.hx_split_quoted("find a\\nb") to be ["find", "a\nb"]
    expect hexyl_core.hx_split_quoted("") to be []
end
test "hexyl: quoted interactive searches preserve spaces in the pattern"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--width=8", "--rows=2", "f"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("say hello world!"))
    set quoted to hexyl_core.hx_apply_command(state, "find \"hello world\"")
    expect quoted.state.offset to be 4
    expect quoted.state.search to be "hello world"
    expect text.contains(quoted.state.message, "found 11 byte(s)") to be yes
    set single to hexyl_core.hx_apply_command(state, "find 'hello world'")
    expect single.state.offset to be 4
    expect single.state.search to be "hello world"
    set escaped to hexyl_core.hx_apply_command(state, "find hello\\ world")
    expect escaped.state.offset to be 4
    expect escaped.state.search to be "hello world"
end
test "hexyl: quoted interactive searches handle escapes and empty patterns"
    import hexyl_core
    set options to hexyl_core.hx_parse_args(["--width=8", "--rows=2", "f"])
    set state to hexyl_core.hx_initial_state(options, bytes.from_text("a\nb"))
    set newline to hexyl_core.hx_apply_command(state, "find a\\nb")
    expect newline.state.offset to be 0
    expect newline.state.search to be "a\nb"
    expect text.contains(newline.state.message, "found 3 byte(s)") to be yes
    set empty to hexyl_core.hx_apply_command(state, "find \"\"")
    expect empty.state.offset to be 0
    expect text.contains(empty.state.message, "invalid text pattern") to be yes
end
