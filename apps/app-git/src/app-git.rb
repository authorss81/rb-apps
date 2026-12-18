// app-git entry point. The implementation lives in src/modules/AppGit.rb.
import AppGit

// Redblue has no process-exit API, so a failed command is returned by main and
// turned into a nonzero process status with a deliberate assertion here.
set ag_result to AppGit.main(sys.argv())
if ag_result.ok is no then
    assert("app-git failed: " + ag_result.message, "app-git succeeded")
end
