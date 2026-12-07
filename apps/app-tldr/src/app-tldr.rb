// app-tldr entry point. The implementation lives in src/modules/tldr_core.rb.
import tldr_core
set tldr_result to tldr_core.main(sys.argv())
if tldr_result.ok is no then
    // Redblue has no process-exit API, so a deliberate assertion turns the
    // recorded error status into a nonzero process status for CLI callers.
    assert("app-tldr exited with status " + to_text(tldr_result.exit_code), "app-tldr exited successfully")
end
