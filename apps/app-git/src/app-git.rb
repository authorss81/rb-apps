// app-git canonical-Redblue entry point.
//
// The implementation lives in src/modules/AppGit.rb; this entry only invokes
// the CLI. Importing the module does not execute main(). Redblue has no
// process-exit API, so a failed result is turned into a nonzero process
// status by a boolean equality assertion that cannot be satisfied by a
// command message string.
import AppGit

set ag_result to AppGit.main_result(sys.argv())
if ag_result.ok is no then
    assert(ag_result.ok, yes)
end
