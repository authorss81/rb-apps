// app-restic CLI entrypoint.
//
// The canonical module implementation lives in src/modules/AppRestic.rb (also
// reachable through the modules/ import link). This entrypoint only imports
// the module and dispatches the CLI, so tests and embedders load exactly one
// canonical module definition.
import AppRestic

set ar_cli_result to AppRestic.main_result(sys.argv())
if ar_cli_result.ok is no then
    assert(ar_cli_result.ok, yes)
end
