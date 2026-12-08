import yq_cli

module AppYq
    to helper(ay_x)
        give back ay_x + 1
    end
    to caller(ay_x)
        give back helper(ay_x) + 1
    end
    to recur(ay_n)
        if ay_n <= 0 then
            give back 0
        end
        give back ay_n + recur(ay_n - 1)
    end
    to recur_forward(ay_n)
        if ay_n <= 0 then
            give back 0
        end
        give back ay_n + later(ay_n - 1)
    end
    to later(ay_n)
        if ay_n <= 0 then
            give back 0
        end
        give back ay_n + recur_forward(ay_n - 1)
    end
    export all
end

yq_cli.main(sys.argv())
