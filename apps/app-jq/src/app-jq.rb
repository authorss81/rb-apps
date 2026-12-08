import jq_cli

module AppJq
    to helper(aj_x)
        give back aj_x + 1
    end
    to caller(aj_x)
        give back helper(aj_x) + 1
    end
    to recur(aj_n)
        if aj_n <= 0 then
            give back 0
        end
        give back aj_n + recur(aj_n - 1)
    end
    to recur_forward(aj_n)
        if aj_n <= 0 then
            give back 0
        end
        give back aj_n + later(aj_n - 1)
    end
    to later(aj_n)
        if aj_n <= 0 then
            give back 0
        end
        give back aj_n + recur_forward(aj_n - 1)
    end
    export all
end

jq_cli.main(sys.argv())
