module ScopeMod
    to inner()
        set lines to ["inner"]
        give back 0
    end
    to outer()
        set lines to ["outer"]
        set z to inner()
        give back lines
    end
    export all
end
