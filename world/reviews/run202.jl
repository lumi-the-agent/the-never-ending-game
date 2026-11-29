let NGm = NeverendingGame, g = game
    Base.include(Main, "/sim/Programmieren/SimGame/world/reviews/play202.jl")
    run = NGm.TestRun(NGm.UITest[], Dict{String,Any}[], 0, Base.Threads.Condition(), "review0202", time(), 1200.0, nothing)
    g.tests = run
    run.task = @async try
        Base.invokelatest(Main.Play202.run_all, g)
    catch e
        Main.Play202.note("RUN FAILED: " * first(sprint(showerror, e), 800))
    finally
        run.current = ""
    end
    "started"
end
