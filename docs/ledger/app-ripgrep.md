# app-ripgrep ledger

## [BLOCKED_BY_CORE] RG-001: No public byte-oriented file read primitive
- **Impact:** The search engine cannot decode arbitrary file bytes itself. Files
  containing invalid UTF-8 cannot be searched line-for-line as a byte-oriented
  reference implementation would; the runtime's `files.read` reports a generic
  decode failure.
- **Workaround:** Existing regular files that fail to read are classified as
  binary. They are skipped by default, reported with `--binary`, and `--text`
  returns a structured invalid-UTF-8 decode error with exit code 2. NUL and
  control-byte binary detection still works for files that are valid UTF-8.
- **Needed from core:** A byte-oriented read API such as `files.read_bytes`
  plus an explicit UTF-8 validity check or lossless byte-to-text view.

## [BLOCKED_BY_CORE] RG-002: No native thread or worker primitive
- **Impact:** The worker count cannot start real OS threads. Search execution is
  cooperative and batched in-process.
- **Workaround:** `--threads` still bounds deterministic worker batches, and
  `--sort path` produces byte-identical output for every worker count. Results
  are kept per file so ordering does not depend on scheduling.
- **Needed from core:** A bounded worker/thread pool primitive with ordered
  result collection, or an async task API with deterministic join semantics.

## [BLOCKED_BY_CORE] RG-003: No process exit/status API
- **Impact:** `main` can return a structured `exit_code` to callers and tests but
  cannot propagate it to the host process.
- **Workaround:** The CLI prints diagnostics and returns the result record; the
  test suite asserts `ok` and `exit_code` directly.
- **Needed from core:** `sys.exit(code)` or process status propagation.
