test "resp encoders cover simple errors integers bulks and arrays"
    import RbRedis
    expect RbRedis.encode_simple("OK") to be "+OK\r\n"
    expect RbRedis.encode_error("bad request") to be "-ERR bad request\r\n"
    expect RbRedis.encode_integer(42) to be ":42\r\n"
    expect RbRedis.encode_integer(-7) to be ":-7\r\n"
    expect RbRedis.encode_bulk("hello") to be "$5\r\nhello\r\n"
    expect RbRedis.encode_bulk("hé") to be "$3\r\nhé\r\n"
    expect RbRedis.encode_bulk("") to be "$0\r\n\r\n"
    expect RbRedis.encode_bulk(nothing) to be "$-1\r\n"
    expect RbRedis.encode_array([]) to be "*0\r\n"
    expect RbRedis.encode_array(["a", nothing, "b"]) to be "*3\r\n$1\r\na\r\n$-1\r\n$1\r\nb\r\n"
end
test "inline parser handles commands quoting blanks and incomplete input"
    import RbRedis
    set ping to RbRedis.parse_command("PING\r\n")
    expect ping.ok to be yes
    expect ping.need_more to be no
    expect ping.consumed to be 6
    expect ping.command[0] to be "PING"
    set set_command to RbRedis.parse_command("SET greeting \"hello world\"\r\n")
    expect set_command.ok to be yes
    expect length(set_command.command) to be 3
    expect set_command.command[2] to be "hello world"
    set single_quoted to RbRedis.parse_command("ECHO 'single quoted'\r\n")
    expect single_quoted.command[1] to be "single quoted"
    set escaped to RbRedis.parse_command("ECHO \"a\\\"b\"\r\n")
    expect escaped.command[1] to be "a\"b"
    set blank to RbRedis.parse_command("\r\nPING\r\n")
    expect blank.ok to be yes
    expect length(blank.command) to be 0
    expect blank.consumed to be 2
    set incomplete to RbRedis.parse_command("PING")
    expect incomplete.ok to be no
    expect incomplete.need_more to be yes
end
test "resp parser reads arrays bulk strings integers and nulls"
    import RbRedis
    set raw to "*3\r\n$3\r\nSET\r\n$1\r\nk\r\n$5\r\nhéll\r\n"
    set parsed to RbRedis.parse_command(raw)
    expect parsed.ok to be yes
    expect parsed.consumed to be length(raw)
    expect length(parsed.command) to be 3
    expect parsed.command[0] to be "SET"
    expect parsed.command[1] to be "k"
    expect parsed.command[2] to be "héll"
    set integer to RbRedis.parse_command("*2\r\n$4\r\nECHO\r\n:42\r\n")
    expect integer.ok to be yes
    expect integer.command[1] to be "42"
    set null_bulk to RbRedis.parse_command("*3\r\n$3\r\nSET\r\n$1\r\nk\r\n$-1\r\n")
    expect null_bulk.ok to be yes
    expect null_bulk.command[2] is nothing to be yes
    set simple to RbRedis.parse_command("*2\r\n+SET\r\n+value\r\n")
    expect simple.ok to be yes
    expect simple.command[1] to be "value"
end
test "resp parser requests more data for every incomplete prefix"
    import RbRedis
    set raw to "*3\r\n$3\r\nSET\r\n$1\r\nk\r\n$5\r\nvalue\r\n"
    set full to RbRedis.parse_command(raw)
    expect full.ok to be yes
    expect full.consumed to be length(raw)
    set i to 0
    while i < length(raw)
        set partial to RbRedis.parse_command(text.slice(raw, 0, i))
        expect partial.need_more to be yes
        set i to i + 1
    end
end
test "resp parser rejects malformed frames"
    import RbRedis
    expect RbRedis.parse_command("*x\r\n").ok to be no
    expect RbRedis.parse_command("*1\r\n$x\r\n").ok to be no
    expect RbRedis.parse_command("*1\r\n$3\r\nabcXX").ok to be no
    expect RbRedis.parse_command("*1\r\n").need_more to be yes
    expect RbRedis.parse_command("*1\r\n*1\r\n$1\r\na\r\n").ok to be no
    expect RbRedis.parse_command("*2\r\n$1\r\na\r\n").need_more to be yes
    expect RbRedis.parse_command(42).ok to be no
    set too_many to RbRedis.parse_command("*1025\r\n")
    expect too_many.ok to be no
    expect contains(too_many.message, "too many") to be yes
end
test "command engine implements strings counters and metadata"
    import RbRedis
    set server to RbRedis.new_server(0)
    set accepted to RbRedis.accept_client(server, 1)
    expect accepted.ok to be yes
    set server to accepted.server
    set s1 to RbRedis.execute_text(server, 1, "PING\r\n")
    expect s1.response to be "+PONG\r\n"
    set server to s1.server
    set s2 to RbRedis.execute_text(server, 1, "PING payload\r\n")
    expect s2.response to be "$7\r\npayload\r\n"
    set server to s2.server
    set s3 to RbRedis.execute_text(server, 1, "ECHO hello\r\n")
    expect s3.response to be "$5\r\nhello\r\n"
    set server to s3.server
    set s4 to RbRedis.execute_text(server, 1, "SET greeting hello\r\n")
    expect s4.response to be "+OK\r\n"
    set server to s4.server
    set s5 to RbRedis.execute_text(server, 1, "GET greeting\r\n")
    expect s5.response to be "$5\r\nhello\r\n"
    set server to s5.server
    set s6 to RbRedis.execute_text(server, 1, "GET missing\r\n")
    expect s6.response to be "$-1\r\n"
    set server to s6.server
    set s7 to RbRedis.execute_text(server, 1, "STRLEN greeting\r\n")
    expect s7.response to be ":5\r\n"
    set server to s7.server
    set s8 to RbRedis.execute_text(server, 1, "APPEND greeting !\r\n")
    expect s8.response to be ":6\r\n"
    set server to s8.server
    set s9 to RbRedis.execute_text(server, 1, "GET greeting\r\n")
    expect s9.response to be "$6\r\nhello!\r\n"
    set server to s9.server
    set s10 to RbRedis.execute_text(server, 1, "TYPE greeting\r\n")
    expect s10.response to be "+string\r\n"
    set server to s10.server
    set s11 to RbRedis.execute_text(server, 1, "TYPE missing\r\n")
    expect s11.response to be "+none\r\n"
    set server to s11.server
    set s12 to RbRedis.execute_text(server, 1, "DBSIZE\r\n")
    expect s12.response to be ":1\r\n"
    set server to s12.server
    set s13 to RbRedis.execute_text(server, 1, "EXISTS greeting missing greeting\r\n")
    expect s13.response to be ":2\r\n"
    set server to s13.server
    set s14 to RbRedis.execute_text(server, 1, "DEL greeting missing\r\n")
    expect s14.response to be ":1\r\n"
    set server to s14.server
    set s15 to RbRedis.execute_text(server, 1, "DBSIZE\r\n")
    expect s15.response to be ":0\r\n"
end
test "command engine implements integer counters and validation"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 1).server
    set r1 to RbRedis.execute_text(server, 1, "INCR n\r\n")
    expect r1.response to be ":1\r\n"
    set server to r1.server
    set r2 to RbRedis.execute_text(server, 1, "INCRBY n 4\r\n")
    expect r2.response to be ":5\r\n"
    set server to r2.server
    set r3 to RbRedis.execute_text(server, 1, "DECR n\r\n")
    expect r3.response to be ":4\r\n"
    set server to r3.server
    set r4 to RbRedis.execute_text(server, 1, "DECRBY n 2\r\n")
    expect r4.response to be ":2\r\n"
    set server to r4.server
    set r5 to RbRedis.execute_text(server, 1, "GET n\r\n")
    expect r5.response to be "$1\r\n2\r\n"
    set server to r5.server
    set r6 to RbRedis.execute_text(server, 1, "SET word abc\r\n")
    set server to r6.server
    set r7 to RbRedis.execute_text(server, 1, "INCR word\r\n")
    expect starts_with(r7.response, "-ERR ") to be yes
    expect contains(r7.response, "not an integer") to be yes
    set server to r7.server
    set r8 to RbRedis.execute_text(server, 1, "INCRBY n nope\r\n")
    expect starts_with(r8.response, "-ERR ") to be yes
    set server to r8.server
    set r9 to RbRedis.execute_text(server, 1, "INCR\r\n")
    expect starts_with(r9.response, "-ERR ") to be yes
end
test "command engine implements mset mget keys flushdb and select"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 1).server
    set s1 to RbRedis.execute_text(server, 1, "MSET a 1 b 2 c 3\r\n")
    expect s1.response to be "+OK\r\n"
    set server to s1.server
    set s2 to RbRedis.execute_text(server, 1, "MGET a missing c\r\n")
    expect s2.response to be "*3\r\n$1\r\n1\r\n$-1\r\n$1\r\n3\r\n"
    set server to s2.server
    set s3 to RbRedis.execute_text(server, 1, "KEYS *\r\n")
    expect s3.response to be "*3\r\n$1\r\na\r\n$1\r\nb\r\n$1\r\nc\r\n"
    set server to s3.server
    set s4 to RbRedis.execute_text(server, 1, "KEYS b*\r\n")
    expect s4.response to be "*1\r\n$1\r\nb\r\n"
    set server to s4.server
    set s5 to RbRedis.execute_text(server, 1, "MSET a\r\n")
    expect starts_with(s5.response, "-ERR ") to be yes
    set server to s5.server
    set s6 to RbRedis.execute_text(server, 1, "SELECT 0\r\n")
    expect s6.response to be "+OK\r\n"
    set server to s6.server
    set s7 to RbRedis.execute_text(server, 1, "SELECT 1\r\n")
    expect starts_with(s7.response, "-ERR ") to be yes
    set server to s7.server
    set s8 to RbRedis.execute_text(server, 1, "FLUSHDB\r\n")
    expect s8.response to be "+OK\r\n"
    set server to s8.server
    set s9 to RbRedis.execute_text(server, 1, "DBSIZE\r\n")
    expect s9.response to be ":0\r\n"
end
test "glob matching supports star question and literal patterns"
    import RbRedis
    expect RbRedis.glob_match("*", "") to be yes
    expect RbRedis.glob_match("*", "anything") to be yes
    expect RbRedis.glob_match("user:*", "user:1") to be yes
    expect RbRedis.glob_match("user:*", "admin:1") to be no
    expect RbRedis.glob_match("user:?", "user:1") to be yes
    expect RbRedis.glob_match("user:?", "user:12") to be no
    expect RbRedis.glob_match("a*b*c", "aXXbYYc") to be yes
    expect RbRedis.glob_match("a*b*c", "aXXbYY") to be no
    expect RbRedis.glob_match("abc", "abc") to be yes
    expect RbRedis.glob_match("abc", "abd") to be no
end
test "multiple clients share one keyspace but keep independent buffers"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 1).server
    set server to RbRedis.accept_client(server, 2).server
    set s1 to RbRedis.execute_text(server, 1, "SET shared one\r\n")
    expect s1.response to be "+OK\r\n"
    set server to s1.server
    set s2 to RbRedis.execute_text(server, 2, "GET shared\r\n")
    expect s2.response to be "$3\r\none\r\n"
    set server to s2.server
    set s3 to RbRedis.execute_text(server, 2, "SET shared two\r\n")
    set server to s3.server
    set s4 to RbRedis.execute_text(server, 1, "GET shared\r\n")
    expect s4.response to be "$3\r\ntwo\r\n"
    set server to s4.server
    set s5 to RbRedis.execute_text(server, 1, "PING\r\n")
    expect s5.response to be "+PONG\r\n"
    set server to s5.server
    set s6 to RbRedis.execute_text(server, 2, "PING\r\n")
    expect s6.response to be "+PONG\r\n"
    set server to s6.server
    expect length(server.clients) to be 2
    expect server.stats.commands to be 6
end
test "auto client ids are unique and closed clients are rejected"
    import RbRedis
    set server to RbRedis.new_server(0)
    set first to RbRedis.accept_client(server, nothing)
    expect first.ok to be yes
    expect first.client.id to be 1
    set server to first.server
    set second to RbRedis.accept_client(server, nothing)
    expect second.client.id to be 2
    set server to second.server
    expect server.next_client to be 3
    set duplicate to RbRedis.accept_client(server, 1)
    expect duplicate.ok to be no
    expect contains(duplicate.message, "already connected") to be yes
    set closed to RbRedis.close_client(server, 1)
    expect closed.ok to be yes
    set server to closed.server
    expect length(server.clients) to be 1
    set again to RbRedis.close_client(server, 1)
    expect again.ok to be no
    set orphan to RbRedis.feed_client(server, 1, "PING\r\n")
    expect orphan.ok to be no
    expect contains(orphan.message, "not connected") to be yes
    set explicit to RbRedis.accept_client(server, 9)
    expect explicit.ok to be yes
    set server to explicit.server
    expect server.next_client to be 10
    set auto_after to RbRedis.accept_client(server, nothing)
    expect auto_after.client.id to be 10
end
test "partial and pipelined commands are buffered per client"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 1).server
    set first to RbRedis.feed_client(server, 1, "SET part")
    expect first.ok to be yes
    expect first.executed to be 0
    set server to first.server
    set taken_empty to RbRedis.take_output(server, 1)
    expect taken_empty.data to be ""
    set server to taken_empty.server
    set second to RbRedis.feed_client(server, 1, "ial value\r\nGET partial\r\n")
    expect second.executed to be 2
    set server to second.server
    set taken to RbRedis.take_output(server, 1)
    expect taken.data to be "+OK\r\n$5\r\nvalue\r\n"
    set server to taken.server
    set third to RbRedis.feed_client(server, 1, "GET partial\r\nPING\r\n")
    expect third.executed to be 2
    set server to third.server
    set final to RbRedis.take_output(server, 1)
    expect final.data to be "$5\r\nvalue\r\n+PONG\r\n"
end
test "event loop interleaves clients and records a transcript"
    import RbRedis
    set events to [{kind: "accept", client: 1}, {kind: "accept", client: 2}, {kind: "data", client: 1, data: "SET k 1\r\nPING\r\n"}, {kind: "data", client: 2, data: "GET k\r\n"}, {kind: "data", client: 1, data: "INCR k\r\n"}, {kind: "data", client: 2, data: "GET k\r\n"}, {kind: "tick"}, {kind: "close", client: 1}, {kind: "data", client: 2, data: "DBSIZE\r\n"}]
    set result to RbRedis.run_events(RbRedis.new_server(0), events)
    expect result.ok to be yes
    expect result.processed to be 9
    expect length(result.errors) to be 0
    expect length(result.transcript) to be 5
    expect result.transcript[0].step to be 3
    expect result.transcript[0].client to be 1
    expect result.transcript[0].data to be "+OK\r\n+PONG\r\n"
    expect result.transcript[1].step to be 4
    expect result.transcript[1].client to be 2
    expect result.transcript[1].data to be "$1\r\n1\r\n"
    expect result.transcript[2].data to be ":2\r\n"
    expect result.transcript[3].data to be "$1\r\n2\r\n"
    expect result.transcript[4].client to be 2
    expect result.transcript[4].data to be ":1\r\n"
    expect result.server.stats.accepted to be 2
    expect result.server.stats.closed to be 1
    expect result.server.stats.commands to be 6
    expect length(result.server.clients) to be 1
end
test "event loop reports duplicate clients unknown clients and bad events"
    import RbRedis
    set events to [{kind: "accept", client: 1}, {kind: "accept", client: 1}, {kind: "data", client: 9, data: "PING\r\n"}, {kind: "wat"}, "not an object"]
    set result to RbRedis.run_events(RbRedis.new_server(0), events)
    expect result.ok to be no
    expect result.processed to be 5
    expect length(result.errors) to be 4
    expect contains(result.errors[0], "already connected") to be yes
    expect contains(result.errors[1], "not connected") to be yes
    expect contains(result.errors[2], "unknown event kind") to be yes
    expect contains(result.errors[3], "not an object") to be yes
    set not_list to RbRedis.run_events(RbRedis.new_server(0), "nope")
    expect not_list.ok to be no
end
test "input buffer limits close an abusive client after flushing an error"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server.max_input to 10
    set server to RbRedis.accept_client(server, 1).server
    set fed to RbRedis.feed_client(server, 1, "*3\r\n$3\r\nSET\r\n$1\r\nk\r\n$100\r\nshort")
    expect fed.ok to be yes
    expect length(fed.errors) to be 1
    expect contains(fed.errors[0], "input buffer limit") to be yes
    set server to fed.server
    set client to RbRedis.client_find(server, 1)
    expect client.closing to be yes
    set collected to RbRedis.collect_output(server)
    expect length(collected.chunks) to be 1
    expect contains(collected.chunks[0].data, "input buffer limit") to be yes
    expect RbRedis.client_find(collected.server, 1) is nothing to be yes
end
test "quit flushes a reply and removes the connection"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 1).server
    set quit to RbRedis.execute_text(server, 1, "QUIT\r\n")
    expect quit.response to be "+OK\r\n"
    expect quit.server.clients is nothing to be no
    expect length(quit.server.clients) to be 0
    expect quit.server.stats.closed to be 1
end
test "client and server metadata commands report connection state"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 7).server
    set r1 to RbRedis.execute_text(server, 7, "CLIENT ID\r\n")
    expect r1.response to be ":7\r\n"
    set server to r1.server
    set r2 to RbRedis.execute_text(server, 7, "CLIENT SETNAME worker\r\n")
    expect r2.response to be "+OK\r\n"
    set server to r2.server
    set r3 to RbRedis.execute_text(server, 7, "CLIENT GETNAME\r\n")
    expect r3.response to be "$6\r\nworker\r\n"
    set server to r3.server
    set r4 to RbRedis.execute_text(server, 7, "COMMAND\r\n")
    expect r4.response to be "*0\r\n"
    set server to r4.server
    set r5 to RbRedis.execute_text(server, 7, "INFO\r\n")
    expect starts_with(r5.response, "$") to be yes
    expect contains(r5.response, "rb_redis_version:0.2.0") to be yes
    expect contains(r5.response, "connected_clients:1") to be yes
    set server to r5.server
    set r6 to RbRedis.execute_text(server, 7, "NOPE\r\n")
    expect starts_with(r6.response, "-ERR unknown command") to be yes
end
test "listener capability reports the core TCP blocker"
    import RbRedis
    set capability to RbRedis.listener_supported(0)
    expect capability.ok to be yes
    expect capability.supported to be no
    expect contains(capability.message, "TCP") to be yes
    set blocked to RbRedis.listen(6379)
    expect blocked.ok to be no
    expect blocked.supported to be no
    expect blocked.blocked_by_core to be yes
    expect blocked.port to be 6379
    expect blocked.listener is nothing to be yes
    expect contains(blocked.message, "TCP listener") to be yes
    expect contains(blocked.message, "REDIS-001") to be yes
end
test "the CLI reports usage runs commands and replays event files"
    import RbRedis
    set help to RbRedis.run_command(["--help"])
    expect help.ok to be yes
    expect contains(help.output, "rb-redis") to be yes
    expect contains(help.output, "--events FILE") to be yes
    expect RbRedis.run_command([]).ok to be yes
    expect RbRedis.run_command(["nope"]).ok to be no
    expect RbRedis.run_command(["--listen"]).ok to be no
    expect RbRedis.run_command(["--listen", "bad"]).ok to be no
    set blocked to RbRedis.run_command(["--listen", "6379"])
    expect blocked.ok to be no
    expect blocked.blocked_by_core to be yes
    expect contains(blocked.message, "TCP listener") to be yes
    set ping to RbRedis.run_command(["--command", "PING"])
    expect ping.ok to be yes
    expect ping.output to be "+PONG\r\n"
    set set_command to RbRedis.run_command(["--command", "SET", "k", "v"])
    expect set_command.ok to be yes
    expect set_command.output to be "+OK\r\n"
    set events to [{kind: "accept", client: 1}, {kind: "data", client: 1, data: "PING\r\nSET k v\r\nGET k\r\nGET missing\r\n"}, {kind: "close", client: 1}]
    set path to "tests/.rb_redis_events.json"
    files.write(path, json.stringify(events))
    set replayed to RbRedis.run_command(["--events", path])
    expect replayed.ok to be yes
    expect replayed.output to be "+PONG\r\n+OK\r\n$1\r\nv\r\n$-1\r\n"
    expect length(replayed.transcript) to be 1
    expect replayed.transcript[0].client to be 1
    files.delete(path)
end
test "malformed event files and missing files fail cleanly"
    import RbRedis
    expect RbRedis.run_command(["--events"]).ok to be no
    expect RbRedis.run_command(["--events", "tests/.missing_events.json"]).ok to be no
    set path to "tests/.rb_redis_bad_events.json"
    files.write(path, "{not json")
    set bad_json to RbRedis.run_command(["--events", path])
    expect bad_json.ok to be no
    expect contains(bad_json.message, "invalid event JSON") to be yes
    files.write(path, "{\"kind\":\"accept\"}")
    set not_list to RbRedis.run_command(["--events", path])
    expect not_list.ok to be no
    expect contains(not_list.message, "JSON list") to be yes
    files.delete(path)
end
test "take_output records output byte statistics"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 1).server
    set ran to RbRedis.execute_text(server, 1, "PING\r\n")
    expect ran.response to be "+PONG\r\n"
    set server to ran.server
    expect server.stats.bytes_out to be 7
    set client to RbRedis.client_find(server, 1)
    expect client.bytes_out to be 7
    set info to RbRedis.execute_text(server, 1, "INFO\r\n")
    expect contains(info.response, "total_net_output_bytes:7") to be yes
    set server to info.server
    expect server.stats.bytes_out is 7 to be no
end
test "protocol errors are reported and the connection keeps serving"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 1).server
    set bad to RbRedis.feed_client(server, 1, "*1\r\n$x\r\n")
    expect bad.ok to be yes
    expect length(bad.errors) to be 1
    set server to bad.server
    set taken to RbRedis.take_output(server, 1)
    expect starts_with(taken.data, "-ERR Protocol error") to be yes
    set server to taken.server
    set good to RbRedis.execute_text(server, 1, "PING\r\n")
    expect good.response to be "+PONG\r\n"
end
test "quit closes the client and discards later pipelined commands"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 1).server
    set ran to RbRedis.execute_text(server, 1, "PING\r\nQUIT\r\nGET k\r\n")
    expect ran.response to be "+PONG\r\n+OK\r\n"
    expect length(ran.server.clients) to be 0
    expect ran.server.stats.closed to be 1
end
test "input buffer limit only closes when the buffer exceeds the maximum"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server.max_input to 4
    set server to RbRedis.accept_client(server, 1).server
    set kept to RbRedis.feed_client(server, 1, "PING")
    expect kept.ok to be yes
    expect length(kept.errors) to be 0
    set server to kept.server
    set client to RbRedis.client_find(server, 1)
    expect client.closing to be no
    set over to RbRedis.feed_client(server, 1, "X")
    expect length(over.errors) to be 1
    expect contains(over.errors[0], "input buffer limit") to be yes
end
test "event loop assigns automatic client ids and keeps replies isolated"
    import RbRedis
    set events to [{kind: "accept"}, {kind: "accept"}, {kind: "data", client: 1, data: "SET shared a\r\n"}, {kind: "data", client: 2, data: "GET shared\r\n"}]
    set result to RbRedis.run_events(RbRedis.new_server(0), events)
    expect result.ok to be yes
    expect length(result.transcript) to be 2
    expect result.transcript[0].client to be 1
    expect result.transcript[0].data to be "+OK\r\n"
    expect result.transcript[1].client to be 2
    expect result.transcript[1].data to be "$1\r\na\r\n"
    expect result.server.next_client to be 3
end
test "many clients interleave without mixing reply buffers"
    import RbRedis
    set server to RbRedis.new_server(0)
    set i to 1
    while i <= 5
        set server to RbRedis.accept_client(server, i).server
        set i to i + 1
    end
    set i to 1
    while i <= 5
        set fed to RbRedis.feed_client(server, i, "PING\r\n")
        set server to fed.server
        set i to i + 1
    end
    set collected to RbRedis.collect_output(server)
    expect length(collected.chunks) to be 5
    set i to 0
    while i < length(collected.chunks)
        expect collected.chunks[i].id to be i + 1
        expect collected.chunks[i].data to be "+PONG\r\n"
        set i to i + 1
    end
end
test "multibyte bulk payloads pipeline without corrupting offsets"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 1).server
    set raw to "*3\r\n$3\r\nSET\r\n$1\r\nk\r\n$5\r\nhéll\r\n*2\r\n$3\r\nGET\r\n$1\r\nk\r\n"
    set ran to RbRedis.execute_text(server, 1, raw)
    expect ran.executed to be 2
    expect ran.response to be "+OK\r\n$5\r\nhéll\r\n"
end
test "interleaved partial frames stay isolated per client"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 1).server
    set server to RbRedis.accept_client(server, 2).server
    set first to RbRedis.feed_client(server, 1, "SET shared va")
    expect first.executed to be 0
    set server to first.server
    set probe to RbRedis.feed_client(server, 2, "GET shared\r\n")
    expect probe.executed to be 1
    set server to probe.server
    set probe_out to RbRedis.take_output(server, 2)
    expect probe_out.data to be "$-1\r\n"
    set server to probe_out.server
    set second to RbRedis.feed_client(server, 1, "lue\r\nGET shared\r\n")
    expect second.executed to be 2
    set server to second.server
    set one_out to RbRedis.take_output(server, 1)
    expect one_out.data to be "+OK\r\n$5\r\nvalue\r\n"
    set server to one_out.server
    set see to RbRedis.execute_text(server, 2, "GET shared\r\n")
    expect see.response to be "$5\r\nvalue\r\n"
end
test "event loop preserves per-client ordering across pipelined bursts"
    import RbRedis
    set events to [{kind: "accept", client: 1}, {kind: "accept", client: 2}, {kind: "data", client: 1, data: "SET a 1\r\nINCR a\r\nGET a\r\n"}, {kind: "data", client: 2, data: "GET a\r\nSET b 2\r\nGET b\r\n"}, {kind: "data", client: 1, data: "MGET a b\r\n"}, {kind: "close", client: 2}, {kind: "data", client: 1, data: "DBSIZE\r\n"}]
    set result to RbRedis.run_events(RbRedis.new_server(0), events)
    expect result.ok to be yes
    expect result.processed to be 7
    expect length(result.transcript) to be 4
    expect result.transcript[0].step to be 3
    expect result.transcript[0].client to be 1
    expect result.transcript[0].data to be "+OK\r\n:2\r\n$1\r\n2\r\n"
    expect result.transcript[1].step to be 4
    expect result.transcript[1].client to be 2
    expect result.transcript[1].data to be "$1\r\n2\r\n+OK\r\n$1\r\n2\r\n"
    expect result.transcript[2].step to be 5
    expect result.transcript[2].client to be 1
    expect result.transcript[2].data to be "*2\r\n$1\r\n2\r\n$1\r\n2\r\n"
    expect result.transcript[3].step to be 7
    expect result.transcript[3].client to be 1
    expect result.transcript[3].data to be ":2\r\n"
    expect result.server.stats.commands to be 8
    expect result.server.stats.closed to be 1
    expect length(result.server.clients) to be 1
end
test "server enforces max clients and reports rejected connections"
    import RbRedis
    set server to RbRedis.new_server(0)
    set configured to RbRedis.configure_server(server, {max_clients: 2})
    expect configured.ok to be yes
    set server to configured.server
    expect server.max_clients to be 2
    set server to RbRedis.accept_client(server, 1).server
    set server to RbRedis.accept_client(server, 2).server
    set rejected to RbRedis.accept_client(server, 3)
    expect rejected.ok to be no
    expect contains(rejected.message, "maximum number of clients") to be yes
    expect rejected.server.stats.rejected to be 1
    expect length(rejected.server.clients) to be 2
    set info to RbRedis.execute_text(rejected.server, 1, "INFO\r\n")
    expect contains(info.response, "rejected_connections:1") to be yes
    expect contains(info.response, "maxclients:2") to be yes
end
test "configure_server validates limits and leaves state untouched on error"
    import RbRedis
    set server to RbRedis.new_server(0)
    set bad_clients to RbRedis.configure_server(server, {max_clients: -1})
    expect bad_clients.ok to be no
    expect bad_clients.server.max_clients to be 10000
    set bad_idle to RbRedis.configure_server(server, {idle_timeout: "soon"})
    expect bad_idle.ok to be no
    expect bad_idle.server.idle_timeout to be 0
    expect RbRedis.configure_server(server, "nope").ok to be no
    set good to RbRedis.configure_server(server, {max_input: 32, max_output: 64, idle_timeout: 5})
    expect good.ok to be yes
    expect good.server.max_input to be 32
    expect good.server.max_output to be 64
    expect good.server.idle_timeout to be 5
end
test "shutdown event flushes queued replies closes clients and rejects accepts"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 1).server
    set fed to RbRedis.feed_client(server, 1, "PING\r\n")
    expect fed.executed to be 1
    set server to fed.server
    set result to RbRedis.run_events(server, [{kind: "shutdown"}])
    expect result.ok to be yes
    expect length(result.transcript) to be 1
    expect result.transcript[0].client to be 1
    expect result.transcript[0].data to be "+PONG\r\n"
    expect length(result.server.clients) to be 0
    expect result.server.shutting_down to be yes
    expect result.server.stats.shutdowns to be 1
    set rejected to RbRedis.accept_client(result.server, 2)
    expect rejected.ok to be no
    expect contains(rejected.message, "shutting down") to be yes
    expect rejected.server.stats.rejected to be 1
end
test "eof event drains queued output before closing the connection"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 1).server
    set fed to RbRedis.feed_client(server, 1, "SET k v\r\n")
    expect fed.executed to be 1
    set server to fed.server
    set result to RbRedis.run_events(server, [{kind: "eof", client: 1}])
    expect result.ok to be yes
    expect length(result.transcript) to be 1
    expect result.transcript[0].data to be "+OK\r\n"
    expect length(result.server.clients) to be 0
    expect result.server.stats.closed to be 1
    set half to RbRedis.run_events(RbRedis.new_server(0), [{kind: "accept", client: 1}, {kind: "half_close", client: 1}])
    expect half.ok to be yes
    expect length(half.server.clients) to be 0
end
test "tick events reap idle clients using the event clock"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.configure_server(server, {idle_timeout: 10}).server
    set server to RbRedis.accept_client(server, 1).server
    set server to RbRedis.accept_client(server, 2).server
    set first to RbRedis.run_events(server, [{kind: "data", client: 1, data: "PING\r\n", now: 5}, {kind: "tick", now: 9}])
    expect first.ok to be yes
    expect length(first.server.clients) to be 2
    expect first.server.stats.ticks to be 1
    set second to RbRedis.run_events(first.server, [{kind: "tick", now: 10}])
    expect second.ok to be yes
    expect length(second.server.clients) to be 1
    expect RbRedis.client_find(second.server, 1) is not nothing to be yes
    expect RbRedis.client_find(second.server, 2) is nothing to be yes
    expect second.server.stats.idle_closed to be 1
    expect second.server.stats.ticks to be 2
end
test "client list info and kill expose and manage connections"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 1).server
    set server to RbRedis.accept_client(server, 2).server
    set named to RbRedis.execute_text(server, 1, "CLIENT SETNAME alpha\r\n")
    expect named.response to be "+OK\r\n"
    set server to named.server
    set listed to RbRedis.execute_text(server, 1, "CLIENT LIST\r\n")
    expect starts_with(listed.response, "$") to be yes
    expect contains(listed.response, "id=1 name=alpha") to be yes
    expect contains(listed.response, "id=2 name=") to be yes
    set server to listed.server
    set info to RbRedis.execute_text(server, 1, "CLIENT INFO\r\n")
    expect contains(info.response, "id=1 name=alpha") to be yes
    expect contains(info.response, "flags=N") to be yes
    set server to info.server
    set killed to RbRedis.execute_text(server, 1, "CLIENT KILL 2\r\n")
    expect killed.response to be ":1\r\n"
    set server to killed.server
    set collected to RbRedis.collect_output(server)
    expect RbRedis.client_find(collected.server, 2) is nothing to be yes
    expect length(collected.server.clients) to be 1
    set missing to RbRedis.execute_text(collected.server, 1, "CLIENT KILL 99\r\n")
    expect missing.response to be ":0\r\n"
    set server to missing.server
    set bad_id to RbRedis.execute_text(server, 1, "CLIENT KILL nope\r\n")
    expect starts_with(bad_id.response, "-ERR ") to be yes
    set server to bad_id.server
    set no_arg to RbRedis.execute_text(server, 1, "CLIENT KILL\r\n")
    expect starts_with(no_arg.response, "-ERR ") to be yes
    set server to no_arg.server
    set self_kill to RbRedis.execute_text(server, 1, "CLIENT KILL ID 1\r\n")
    expect self_kill.response to be ":1\r\n"
    expect length(self_kill.server.clients) to be 0
end
test "output buffer limit closes a client after flushing queued replies"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.configure_server(server, {max_output: 8}).server
    set server to RbRedis.accept_client(server, 1).server
    set ok to RbRedis.feed_client(server, 1, "PING\r\n")
    expect ok.ok to be yes
    expect length(ok.errors) to be 0
    set server to RbRedis.take_output(ok.server, 1).server
    set over to RbRedis.feed_client(server, 1, "PING\r\nPING\r\n")
    expect length(over.errors) to be 1
    expect contains(over.errors[0], "output buffer limit") to be yes
    set server to over.server
    expect RbRedis.client_find(server, 1).closing to be yes
    set collected to RbRedis.collect_output(server)
    expect length(collected.chunks) to be 1
    expect collected.chunks[0].data to be "+PONG\r\n+PONG\r\n-ERR Protocol error: output buffer limit exceeded\r\n"
    expect RbRedis.client_find(collected.server, 1) is nothing to be yes
end
test "event loop tolerates missing data fields and tracks event counters"
    import RbRedis
    set events to [{kind: "accept", client: 1}, {kind: "data", client: 1}, {kind: "data", client: 99, data: "PING\r\n"}, {kind: "eof", client: 99}, {kind: "tick", now: 1}]
    set result to RbRedis.run_events(RbRedis.new_server(0), events)
    expect result.ok to be no
    expect result.server.stats.events to be 5
    expect result.server.stats.ticks to be 1
    expect length(result.errors) to be 3
    expect contains(result.errors[0], "data is not text") to be yes
    expect contains(result.errors[1], "not connected") to be yes
    expect contains(result.errors[2], "not connected") to be yes
end
test "glob matching supports redis bracket classes ranges and escapes"
    import RbRedis
    expect RbRedis.glob_match("user:[12]", "user:1") to be yes
    expect RbRedis.glob_match("user:[12]", "user:2") to be yes
    expect RbRedis.glob_match("user:[12]", "user:3") to be no
    expect RbRedis.glob_match("user:[^2]", "user:1") to be yes
    expect RbRedis.glob_match("user:[^2]", "user:2") to be no
    expect RbRedis.glob_match("user:[a-z]", "user:m") to be yes
    expect RbRedis.glob_match("user:[a-z]", "user:M") to be no
    expect RbRedis.glob_match("user:[a-z]", "user:1") to be no
    expect RbRedis.glob_match("a\\*b", "a*b") to be yes
    expect RbRedis.glob_match("a\\*b", "axb") to be no
    expect RbRedis.glob_match("[\\]]", "]") to be yes
    expect RbRedis.glob_match("", "") to be yes
    expect RbRedis.glob_match("", "x") to be no
    expect RbRedis.glob_match("a**b", "axxb") to be yes
    expect RbRedis.glob_match("a*b*", "ab") to be yes
    expect RbRedis.glob_match("*x*", "axbxc") to be yes
end
test "keys command supports bracket classes and escaped wildcards"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 1).server
    set server to RbRedis.execute_text(server, 1, "SET user:1 a\r\n").server
    set server to RbRedis.execute_text(server, 1, "SET user:2 b\r\n").server
    set server to RbRedis.execute_text(server, 1, "SET user:3 c\r\n").server
    set server to RbRedis.execute_text(server, 1, "SET lit*eral value\r\n").server
    set class to RbRedis.execute_text(server, 1, "KEYS user:[12]\r\n")
    expect class.response to be "*2\r\n$6\r\nuser:1\r\n$6\r\nuser:2\r\n"
    set server to class.server
    set negated to RbRedis.execute_text(server, 1, "KEYS user:[^2]\r\n")
    expect negated.response to be "*2\r\n$6\r\nuser:1\r\n$6\r\nuser:3\r\n"
    set server to negated.server
    set escaped to RbRedis.execute_text(server, 1, "KEYS lit\\*eral\r\n")
    expect escaped.response to be "*1\r\n$8\r\nlit*eral\r\n"
end
test "the CLI command option preserves argument boundaries and pipelines"
    import RbRedis
    set spaced to RbRedis.run_command(["--command", "SET", "greeting", "hello world"])
    expect spaced.ok to be yes
    expect spaced.output to be "+OK\r\n"
    set stored to RbRedis.store_get(spaced.server.store, "greeting")
    expect stored.found to be yes
    expect stored.value to be "hello world"
    set empty to RbRedis.run_command(["--command", "SET", "blank", ""])
    expect empty.ok to be yes
    expect empty.output to be "+OK\r\n"
    expect RbRedis.store_get(empty.server.store, "blank").value to be ""
    set quoted to RbRedis.run_command(["--command", "SET", "q", "a\"b"])
    expect quoted.ok to be yes
    expect RbRedis.store_get(quoted.server.store, "q").value to be "a\"b"
    set literal to RbRedis.run_command(["--command", "SET", "word", "command"])
    expect literal.ok to be yes
    expect RbRedis.store_get(literal.server.store, "word").value to be "command"
    set pipelined to RbRedis.run_command(["--command", "SET", "k", "hello world", "--command", "GET", "k"])
    expect pipelined.ok to be yes
    expect pipelined.output to be "+OK\r\n$11\r\nhello world\r\n"
    set inline_pipe to RbRedis.run_command(["--command", "PING\nPING\n"])
    expect inline_pipe.ok to be yes
    expect inline_pipe.output to be "+PONG\r\n+PONG\r\n"
end
test "client kill filters are case insensitive and unsupported filters are rejected"
    import RbRedis
    set server to RbRedis.new_server(0)
    set server to RbRedis.accept_client(server, 1).server
    set server to RbRedis.accept_client(server, 2).server
    set server to RbRedis.accept_client(server, 3).server
    set lower to RbRedis.execute_text(server, 1, "CLIENT KILL id 2\r\n")
    expect lower.response to be ":1\r\n"
    set server to RbRedis.collect_output(lower.server).server
    set mixed to RbRedis.execute_text(server, 1, "CLIENT KILL Id 3\r\n")
    expect mixed.response to be ":1\r\n"
    set server to RbRedis.collect_output(mixed.server).server
    set unsupported to RbRedis.execute_text(server, 1, "CLIENT KILL ADDR 127.0.0.1:1\r\n")
    expect starts_with(unsupported.response, "-ERR ") to be yes
    expect contains(unsupported.response, "unsupported CLIENT KILL filter") to be yes
    set server to unsupported.server
    set missing to RbRedis.execute_text(server, 1, "CLIENT KILL ID\r\n")
    expect contains(missing.response, "wrong number of arguments") to be yes
    set server to missing.server
    set bad to RbRedis.execute_text(server, 1, "CLIENT KILL ID nope\r\n")
    expect contains(bad.response, "not an integer") to be yes
    set server to bad.server
    set self_kill to RbRedis.execute_text(server, 1, "CLIENT KILL id 1\r\n")
    expect self_kill.response to be ":1\r\n"
    expect length(self_kill.server.clients) to be 0
end
test "configure_server and accept_client reject fractional numbers"
    import RbRedis
    set server to RbRedis.new_server(0)
    set bad_clients to RbRedis.configure_server(server, {max_clients: 1.5})
    expect bad_clients.ok to be no
    expect contains(bad_clients.message, "integer") to be yes
    expect bad_clients.server.max_clients to be 10000
    expect RbRedis.configure_server(server, {max_input: 2.5}).ok to be no
    expect RbRedis.configure_server(server, {max_output: 2.5}).ok to be no
    expect RbRedis.configure_server(server, {idle_timeout: 2.5}).ok to be no
    set bad_client to RbRedis.accept_client(server, 1.5)
    expect bad_client.ok to be no
    expect contains(bad_client.message, "integer") to be yes
    expect length(bad_client.server.clients) to be 0
end
test "inline parser enforces the argument limit"
    import RbRedis
    set tokens to []
    set i to 0
    while i <= 1024
        set tokens to push(tokens, "x")
        set i to i + 1
    end
    set parsed to RbRedis.parse_command(join(tokens, " ") + "\r\n")
    expect parsed.ok to be no
    expect contains(parsed.message, "too many") to be yes
    set allowed to []
    set i to 0
    while i < 1024
        set allowed to push(allowed, "x")
        set i to i + 1
    end
    set ok_parsed to RbRedis.parse_command(join(allowed, " ") + "\r\n")
    expect ok_parsed.ok to be yes
    expect length(ok_parsed.command) to be 1024
end
test "run_events reports the failing step and the CLI keeps partial output"
    import RbRedis
    set events to [{kind: "accept", client: 1}, {kind: "data", client: 1, data: "PING\r\n*1\r\n$x\r\n"}, {kind: "wat"}]
    set result to RbRedis.run_events(RbRedis.new_server(0), events)
    expect result.ok to be no
    expect contains(result.message, "step 2") to be yes
    expect contains(result.message, "invalid bulk length") to be yes
    expect contains(result.message, "step 3") to be yes
    expect contains(result.message, "unknown event kind") to be yes
    set path to "tests/.rb_redis_bad_replay.json"
    files.write(path, json.stringify(events))
    set replayed to RbRedis.run_command(["--events", path])
    expect replayed.ok to be no
    expect replayed.message is "" to be no
    expect contains(replayed.message, "unknown event kind") to be yes
    expect contains(replayed.output, "+PONG\r\n") to be yes
    expect contains(replayed.output, "-ERR Protocol error") to be yes
    files.delete(path)
    set bad_command to RbRedis.run_command(["--command", "*1\r\n$x\r\n"])
    expect bad_command.ok to be no
    expect contains(bad_command.message, "invalid bulk length") to be yes
    expect contains(bad_command.output, "-ERR Protocol error") to be yes
end
