test "clean_line hides strings and comments while keeping columns"
    import AppLsp
    set cleaned to AppLsp.clean_line("say \"a ) b\" // } comment")
    expect cleaned.string_error to be no
    expect contains(cleaned.clean, "comment") to be no
    expect contains(cleaned.clean, ")") to be no
    expect contains(cleaned.clean, "}") to be no
    expect length(cleaned.clean) to be length("say \"a ) b\" // } comment")
    set broken to AppLsp.clean_line("say \"oops")
    expect broken.string_error to be yes
    expect broken.string_col to be 4
end
test "a valid document has no diagnostics and a complete outline"
    import AppLsp
    set source to "// demo\nmodule Demo\n    constant LIMIT to 3\n\n    object Counter\n        to bump(amount)\n            give back amount + 1\n        end\n    end\n\n    to greet(name)\n        if name is \"\" then\n            give back \"hello\"\n        end\n        give back \"hello \" + name\n    end\n\n    test \"greets\"\n        expect Demo.greet(\"Ada\") to be \"hello Ada\"\n    end\nend\n"
    set result to AppLsp.analyze_source(source)
    expect length(result.diagnostics) to be 0
    expect length(result.symbols) to be 6
    set names to []
    set kinds to []
    for each symbol in result.symbols
        set names to push(names, symbol.name)
        set kinds to push(kinds, symbol.kind)
    end
    expect names to be ["Demo", "LIMIT", "Counter", "bump", "greet", "greets"]
    expect kinds to be [2, 14, 5, 6, 12, 12]
    expect result.symbols[0].detail to be "module"
    expect result.symbols[1].detail to be "constant"
    expect result.symbols[2].detail to be "object"
    expect result.symbols[3].detail to be "function"
    expect result.symbols[5].detail to be "test"
    expect result.symbols[0].range.start.line to be 1
    expect AppLsp.outline_for(source)[4].name to be "greet"
    expect AppLsp.diagnostics_for(source) to be []
end
test "diagnostics report unterminated strings"
    import AppLsp
    set diagnostics to AppLsp.diagnostics_for("say \"oops\n")
    expect length(diagnostics) to be 1
    expect contains(diagnostics[0].message, "Unterminated string") to be yes
    expect diagnostics[0].severity to be 1
    expect diagnostics[0].source to be "app-lsp"
    expect diagnostics[0].range.start.line to be 0
    expect diagnostics[0].range.start.character to be 4
end
test "diagnostics report unmatched and mismatched delimiters"
    import AppLsp
    set unmatched to AppLsp.diagnostics_for("set x to ]\n")
    expect length(unmatched) to be 1
    expect contains(unmatched[0].message, "Unmatched closing delimiter") to be yes
    set mismatched to AppLsp.diagnostics_for("set x to (1]\n")
    expect length(mismatched) to be 1
    expect contains(mismatched[0].message, "Mismatched closing delimiter") to be yes
    set unclosed to AppLsp.diagnostics_for("set x to (1\n")
    expect length(unclosed) to be 1
    expect contains(unclosed[0].message, "Unclosed delimiter '('") to be yes
    set balanced to AppLsp.diagnostics_for("set x to [1, {a: 2}]\n")
    expect balanced to be []
end
test "diagnostics report unexpected and missing block ends"
    import AppLsp
    set stray to AppLsp.diagnostics_for("say \"x\"\nend\n")
    expect length(stray) to be 1
    expect contains(stray[0].message, "Unexpected 'end'") to be yes
    set missing to AppLsp.diagnostics_for("module Demo\n    to greet()\n        give back \"hi\"\n    end\n")
    expect length(missing) to be 1
    expect contains(missing[0].message, "Unclosed 'module'") to be yes
    set nested to AppLsp.diagnostics_for("to greet()\n")
    expect length(nested) to be 1
    expect contains(nested[0].message, "Unclosed 'to'") to be yes
end
test "frame_message writes a byte-accurate Content-Length header"
    import AppLsp
    set message to {jsonrpc: "2.0", id: "abc", method: "example", params: {text: "hé\n"}}
    set frame to AppLsp.frame_message(message)
    expect starts_with(frame, "Content-Length: ") to be yes
    expect contains(frame, "\r\n\r\n") to be yes
    set header_and_body to text.split(frame, "\r\n\r\n")
    set body to header_and_body[1]
    set expected to AppLsp.byte_length(body)
    expect header_and_body[0] to be "Content-Length: " + to_text(expected)
    expect expected to be length(body) + 1
    set parsed to AppLsp.parse_frames(frame)
    expect length(parsed) to be 1
    set decoded to json.parse(parsed[0])
    expect decoded.id to be "abc"
    expect decoded.params.text to be "hé\n"
end
test "parse_frames splits concatenated frames and tolerates separators"
    import AppLsp
    set first to AppLsp.frame_message({jsonrpc: "2.0", id: 1, method: "one"})
    set second to AppLsp.frame_message({jsonrpc: "2.0", id: 2, method: "two"})
    set bodies to AppLsp.parse_frames("\r\n" + first + "\n" + second + "\r\n")
    expect length(bodies) to be 2
    expect json.parse(bodies[0]).method to be "one"
    expect json.parse(bodies[1]).method to be "two"
    set lf_body to "{\"jsonrpc\": \"2.0\", \"id\": 3, \"method\": \"three\"}"
    set lf_frame to "Content-Length: " + to_text(AppLsp.byte_length(lf_body)) + "\n\n" + lf_body
    set lf_bodies to AppLsp.parse_frames(lf_frame)
    expect length(lf_bodies) to be 1
    expect json.parse(lf_bodies[0]).method to be "three"
end
test "parse_frames rejects missing and malformed lengths"
    import AppLsp
    expect AppLsp.parse_frames("No headers here") to be []
    expect AppLsp.parse_frames("Content-Length: nope\r\n\r\n{}") to be []
    expect AppLsp.parse_frames("Content-Length: 2\r\n\r\n{}") to be ["{}"]
    expect AppLsp.parse_content_length(["Content-Length: 12", "Other: x"]) to be 12
    expect AppLsp.parse_content_length(["content-length: 7"]) to be 7
    expect AppLsp.parse_content_length(["Other: x"]) to be nothing
end
test "initialize advertises diagnostics and outline capabilities"
    import AppLsp
    set state to AppLsp.new_state(0)
    set request to {jsonrpc: "2.0", id: 1, method: "initialize", params: {capabilities: {}}}
    set result to AppLsp.serve_stream(state, AppLsp.frame_message(request))
    expect result.exit to be no
    expect length(result.messages) to be 1
    set response to result.messages[0]
    expect response.id to be 1
    expect response.result.capabilities.documentSymbolProvider to be yes
    expect response.result.capabilities.textDocumentSync.openClose to be yes
    expect response.result.capabilities.textDocumentSync.change to be 1
    expect response.result.serverInfo.name to be "app-lsp"
    expect response.result.serverInfo.version to be "0.1.0"
    expect result.state.initialized to be yes
end
test "didOpen stores a document and publishes diagnostics"
    import AppLsp
    set state to AppLsp.new_state(0)
    set source to "module Demo\n    to greet()\n        give back \"hi\"\n    end\nend\n"
    set params to {textDocument: {uri: "file:///demo.rb", languageId: "redblue", version: 1, text: source}}
    set open to {jsonrpc: "2.0", method: "textDocument/didOpen", params: params}
    set result to AppLsp.serve_stream(state, AppLsp.frame_message(open))
    expect length(result.messages) to be 1
    set notification to result.messages[0]
    expect notification.method to be "textDocument/publishDiagnostics"
    expect notification.params.uri to be "file:///demo.rb"
    expect notification.params.version to be 1
    expect length(notification.params.diagnostics) to be 0
    set stored to AppLsp.find_document(result.state.documents, "file:///demo.rb")
    expect stored.text to be source
    expect stored.language_id to be "redblue"
    set symbols_request to {jsonrpc: "2.0", id: 2, method: "textDocument/documentSymbol", params: {textDocument: {uri: "file:///demo.rb"}}}
    set symbols_result to AppLsp.serve_stream(result.state, AppLsp.frame_message(symbols_request))
    expect length(symbols_result.messages) to be 1
    expect length(symbols_result.messages[0].result) to be 2
    expect symbols_result.messages[0].result[0].name to be "Demo"
    expect symbols_result.messages[0].result[1].name to be "greet"
end
test "didChange replaces the full text and republishes diagnostics"
    import AppLsp
    set state to AppLsp.new_state(0)
    set source to "module Demo\n    to greet()\n        give back \"hi\"\n    end\nend\n"
    set open to {jsonrpc: "2.0", method: "textDocument/didOpen", params: {textDocument: {uri: "file:///demo.rb", languageId: "redblue", version: 1, text: source}}}
    set opened to AppLsp.serve_stream(state, AppLsp.frame_message(open))
    set broken to "module Demo\n    to greet()\n        say \"oops\n    end\nend\n"
    set change to {jsonrpc: "2.0", method: "textDocument/didChange", params: {textDocument: {uri: "file:///demo.rb", version: 2}, contentChanges: [{text: broken}]}}
    set changed to AppLsp.serve_stream(opened.state, AppLsp.frame_message(change))
    expect length(changed.messages) to be 1
    expect changed.messages[0].params.version to be 2
    expect length(changed.messages[0].params.diagnostics) to be 1
    expect contains(changed.messages[0].params.diagnostics[0].message, "Unterminated string") to be yes
    expect AppLsp.find_document(changed.state.documents, "file:///demo.rb").text to be broken
end
test "apply_edit and ranged didChange update only the requested span"
    import AppLsp
    set range to json.parse("{\"start\":{\"line\":0,\"character\":1},\"end\":{\"line\":0,\"character\":3}}")
    expect AppLsp.apply_edit("abcdef", range, "XY") to be "aXYdef"
    set state to AppLsp.new_state(0)
    set open to {jsonrpc: "2.0", method: "textDocument/didOpen", params: {textDocument: {uri: "file:///edit.rb", version: 1, text: "module A\nend\n"}}}
    set opened to AppLsp.serve_stream(state, AppLsp.frame_message(open))
    set change to {jsonrpc: "2.0", method: "textDocument/didChange", params: {textDocument: {uri: "file:///edit.rb", version: 2}, contentChanges: [{range: range, text: "XYZ"}]}}
    set changed to AppLsp.serve_stream(opened.state, AppLsp.frame_message(change))
    expect AppLsp.find_document(changed.state.documents, "file:///edit.rb").text to be "mXYZule A\nend\n"
end
test "didSave updates text when included and keeps it otherwise"
    import AppLsp
    set state to AppLsp.new_state(0)
    set open to {jsonrpc: "2.0", method: "textDocument/didOpen", params: {textDocument: {uri: "file:///save.rb", version: 1, text: "module A\nend\n"}}}
    set opened to AppLsp.serve_stream(state, AppLsp.frame_message(open))
    set save_with_text to {jsonrpc: "2.0", method: "textDocument/didSave", params: {textDocument: {uri: "file:///save.rb", version: 2}, text: "module A\n    to broken()\nend\n"}}
    set saved to AppLsp.serve_stream(opened.state, AppLsp.frame_message(save_with_text))
    expect length(saved.messages) to be 1
    expect length(saved.messages[0].params.diagnostics) to be 1
    set text_after_save to AppLsp.find_document(saved.state.documents, "file:///save.rb").text
    expect contains(text_after_save, "to broken") to be yes
    set save_plain to {jsonrpc: "2.0", method: "textDocument/didSave", params: {textDocument: {uri: "file:///save.rb"}}}
    set saved_again to AppLsp.serve_stream(saved.state, AppLsp.frame_message(save_plain))
    expect AppLsp.find_document(saved_again.state.documents, "file:///save.rb").text to be text_after_save
end
test "didClose removes the document and clears diagnostics"
    import AppLsp
    set state to AppLsp.new_state(0)
    set open to {jsonrpc: "2.0", method: "textDocument/didOpen", params: {textDocument: {uri: "file:///close.rb", version: 1, text: "module A\nend\n"}}}
    set opened to AppLsp.serve_stream(state, AppLsp.frame_message(open))
    set close to {jsonrpc: "2.0", method: "textDocument/didClose", params: {textDocument: {uri: "file:///close.rb"}}}
    set closed to AppLsp.serve_stream(opened.state, AppLsp.frame_message(close))
    expect length(closed.messages) to be 1
    expect closed.messages[0].method to be "textDocument/publishDiagnostics"
    expect closed.messages[0].params.diagnostics to be []
    expect length(closed.state.documents) to be 0
    set symbols_request to {jsonrpc: "2.0", id: 7, method: "textDocument/documentSymbol", params: {textDocument: {uri: "file:///close.rb"}}}
    set symbols_result to AppLsp.serve_stream(closed.state, AppLsp.frame_message(symbols_request))
    expect symbols_result.messages[0].result to be []
end
test "workspace symbol searches open document outlines"
    import AppLsp
    set state to AppLsp.new_state(0)
    set first to {jsonrpc: "2.0", method: "textDocument/didOpen", params: {textDocument: {uri: "file:///one.rb", text: "module Alpha\n    to greet()\n    end\nend\n"}}}
    set opened to AppLsp.serve_stream(state, AppLsp.frame_message(first))
    set second to {jsonrpc: "2.0", method: "textDocument/didOpen", params: {textDocument: {uri: "file:///two.rb", text: "module Beta\n    to goodbye()\n    end\nend\n"}}}
    set opened_two to AppLsp.serve_stream(opened.state, AppLsp.frame_message(second))
    set request to {jsonrpc: "2.0", id: 5, method: "workspace/symbol", params: {query: "oo"}}
    set result to AppLsp.serve_stream(opened_two.state, AppLsp.frame_message(request))
    expect length(result.messages) to be 1
    expect length(result.messages[0].result) to be 1
    expect result.messages[0].result[0].name to be "goodbye"
    set all_request to {jsonrpc: "2.0", id: 6, method: "workspace/symbol", params: {query: ""}}
    set all_result to AppLsp.serve_stream(opened_two.state, AppLsp.frame_message(all_request))
    expect length(all_result.messages[0].result) to be 4
end
test "unknown methods and malformed messages produce JSON-RPC errors"
    import AppLsp
    set state to AppLsp.new_state(0)
    set request to {jsonrpc: "2.0", id: 9, method: "unknown/method", params: {}}
    set result to AppLsp.serve_stream(state, AppLsp.frame_message(request))
    expect result.messages[0].error.code to be -32601
    expect contains(result.messages[0].error.message, "unknown/method") to be yes
    set notification to {jsonrpc: "2.0", method: "unknown/notification", params: {}}
    set notified to AppLsp.serve_stream(state, AppLsp.frame_message(notification))
    expect notified.messages to be []
    set parsed to AppLsp.handle_body(state, "{not json")
    expect parsed.messages[0].error.code to be -32700
    expect parsed.messages[0].id to be nothing
    set array_body to AppLsp.handle_body(state, "[1, 2]")
    expect array_body.messages[0].error.code to be -32600
    set missing_method to AppLsp.handle_body(state, "{\"jsonrpc\": \"2.0\", \"id\": 3}")
    expect missing_method.messages[0].error.code to be -32600
end
test "shutdown and exit follow the language server lifecycle"
    import AppLsp
    set state to AppLsp.new_state(0)
    set init to {jsonrpc: "2.0", id: 1, method: "initialize", params: {}}
    set initialized to AppLsp.serve_stream(state, AppLsp.frame_message(init))
    set shutdown to {jsonrpc: "2.0", id: 2, method: "shutdown", params: nothing}
    set stopped to AppLsp.serve_stream(initialized.state, AppLsp.frame_message(shutdown))
    expect length(stopped.messages) to be 1
    expect stopped.messages[0].id to be 2
    expect stopped.messages[0].result to be nothing
    expect stopped.state.shutdown to be yes
    expect stopped.exit to be no
    set exit_message to {jsonrpc: "2.0", method: "exit", params: nothing}
    set exited to AppLsp.serve_stream(stopped.state, AppLsp.frame_message(exit_message))
    expect exited.messages to be []
    expect exited.exit to be yes
end
test "hover returns null and string ids are preserved"
    import AppLsp
    set state to AppLsp.new_state(0)
    set hover to {jsonrpc: "2.0", id: "hover-1", method: "textDocument/hover", params: {}}
    set result to AppLsp.serve_stream(state, AppLsp.frame_message(hover))
    expect length(result.messages) to be 1
    expect result.messages[0].id to be "hover-1"
    expect result.messages[0].result to be nothing
end
test "render_messages frames every response in order"
    import AppLsp
    set messages to [AppLsp.response_message(1, {ok: yes}), AppLsp.notification_message("textDocument/publishDiagnostics", {uri: "file:///x", diagnostics: []})]
    set rendered to AppLsp.render_messages(messages)
    set parsed to AppLsp.parse_frames(rendered)
    expect length(parsed) to be 2
    expect json.parse(parsed[0]).id to be 1
    expect json.parse(parsed[1]).method to be "textDocument/publishDiagnostics"
end
test "help and version text describe the daemon"
    import AppLsp
    expect contains(AppLsp.help_text(0), "--stdio") to be yes
    expect contains(AppLsp.help_text(0), "--check FILE") to be yes
    expect contains(AppLsp.help_text(0), "Content-Length") to be yes
    expect contains(AppLsp.help_text(0), "app-lsp") to be yes
end
