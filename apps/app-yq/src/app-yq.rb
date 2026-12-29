import sys
import yq_cli

set ay_result to yq_cli.main(sys.argv())
set ay_status to 0
if is_record(ay_result) then
    if is_number(ay_result.exit_status) then
        set ay_status to ay_result.exit_status
    else if is_number(ay_result.status) then
        set ay_status to ay_result.status
    end
end
if ay_status is not 0 then
    sys.exit(ay_status)
end
