import TtydHttp
set d_raw to "GET /ws?token=abc HTTP/1.1\r\nHost: localhost:7681\r\nConnection: keep-alive\r\n\r\n"
set d_parsed to TtydHttp.parse_request(d_raw, 4096, 1024)
say json.stringify(d_parsed)
say to_text(length(d_raw))
