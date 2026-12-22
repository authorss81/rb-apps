// app-git canonical-Redblue entry point.
//
// The implementation lives in src/modules/AppGit.rb; this entry only invokes
// the CLI. Importing the module does not execute main(). A deliberate assertion
// on a failed result gives automation a nonzero process status because Redblue
// has no process-exit API.
import AppGit

set ag_result to AppGit.main_result(sys.argv())
if ag_result.ok is no then
    assert("app-git failed: " + ag_result.message, "app-git succeeded")
end
