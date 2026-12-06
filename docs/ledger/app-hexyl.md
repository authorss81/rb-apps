# app-hexyl Findings & Core Blockers

The `[BLOCKED_BY_CORE]` findings for app-hexyl are recorded in the repository-wide
ledger as required by `AGENTS.md`:

- HX-001 — `files.read` is UTF-8 text only; no raw binary reader.
- HX-002 — line-oriented `input()` only; no raw key or explicit EOF API.
- HX-003 — no terminal-size, ioctl, or TTY-detection API.
- HX-004 — no process-exit or status-code API.

See `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` for the full entries, reproduction
snippets, and upstream links.
