# app-dog findings ledger

This file records app-dog-specific `[BLOCKED_BY_CORE]` items. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` remains the cross-app index and is not
edited by this slice.

| ID | Status | Target | Summary | Workaround |
| --- | --- | --- | --- | --- |
| DOG-001 | [BLOCKED_BY_CORE] | app-dog / stdlib network | Redblue exposes no UDP, TCP, or TLS socket API, so the CLI cannot send a DNS query directly to a resolver over `udp`, `tcp`, or `tls`/DoT. | Keep all wire-format encoding and decoding in `app_dog_wire`, accept an injectable transport function, and have the built-in transport return `[BLOCKED_BY_CORE]` for raw protocols. The local fixture resolver exercises the complete wire path deterministically, and `--protocol https` uses DNS-over-HTTPS JSON. |
| DOG-002 | [BLOCKED_BY_CORE] | app-dog / stdlib network | `network.get` returns only the response body. It exposes no request headers, status code, response headers, TLS options, binary response, cancellation, or real timeout control, so DoH wire-format (`application/dns-message`) requests and precise network timeout/error classification are unavailable. | Use Google-style DoH JSON (`ct=application/dns-json`) through `network.get`, treat the timeout option as a hint, and classify transport failures conservatively. Wire-format DoH remains available only through an injected transport. |
| DOG-003 | [BLOCKED_BY_CORE] | app-dog / CLI exit status | Redblue exposes no process-exit or status-code API, so the CLI cannot set a real process exit status for NXDOMAIN, SERVFAIL, timeout, truncation, or usage failures. | Every command returns a result record with `status` and `exit_code`; `main` prints diagnostics and `src/app-dog.rbl` raises an assertion message for a non-zero intended status; the Redblue runtime does not always propagate that as a shell exit code. Tests assert the intended status directly. |
| DOG-004 | [BLOCKED_BY_CORE] | app-dog / core strings | Redblue strings are UTF-8 text, so a DNS message cannot be represented as a binary string and non-UTF-8 label bytes cannot be round-tripped as text. | Represent DNS messages as lists of integer bytes, use `bytes.from_text`/`bytes.text` only for ASCII label text, and render non-printable label bytes with hex `\HH` escapes and unknown rdata with DNS `\# len HEX`. |
| DOG-005 | [BLOCKED_BY_CORE] | app-dog / stdlib network | There is no DNS resolver, IDN/punycode, or search-domain API in the core, and no way to honor `/etc/resolv.conf` automatically. | Require an explicit name, support an explicit resolver/host:port or DoH URL, and document that IDN names must be supplied in ASCII/punycode form. |
| DOG-006 | [BLOCKED_BY_CORE] | app-dog / module loader | Imports placed at module top level are not visible to the module's functions in this Redblue version; only function-local imports resolve reliably. | Place every cross-module `import` inside the function that uses it, following the working fixture pattern used elsewhere in this repository. |

No additional core features were needed for the DNS wire codec, compression
pointer handling, IPv4/IPv6 parsing and formatting, TTL and rdata decoding,
retry/backoff math, truncation detection, DoH JSON conversion, color detection,
table alignment, JSON rendering, or the deterministic tests. They use existing
Redblue record, list, text, bytes, JSON, regex, math, time, file, and network
APIs.
