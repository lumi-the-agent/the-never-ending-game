# Reviewer s184: play every mini game for about a minute through FakeInteraction.
# Runs inside the sandbox game as an async task (like start_uitests!), writes shots and a log here.
let NGm = NeverendingGame, g = game
    FI = NGm.fake_interaction()
    FIm = parentmodule(FI)
    F = FIm.FakeInteraction
    K = NGm.Makie.Keyboard
    dir = "/sim/Programmieren/SimGame/world/reviews/p184/play"
    mkpath(dir)
    logf = joinpath(dir, "log.txt")
    say(s) = open(io -> println(io, s), logf, "a")
    shot(name) = NGm.Makie.save(joinpath(dir, name * ".png"), NGm.Makie.colorbuffer(g.screen))
    menu = only(b for b in g.dash.fig.content if b isa NGm.Makie.Menu && any(o -> occursin("Jump in", string(o)), b.options[]))
    games = [string(o) for o in menu.options[]]
    say("games: " * join(games, " | "))
    function state(g)
        m = g.minigame
        m === nothing && return "no minigame"
        fs = [string(f, "=", repr(getfield(m, f))[1:min(end, 60)]) for f in fieldnames(typeof(m))
              if getfield(m, f) isa Union{Number,AbstractString,Symbol,Bool}]
        return string(typeof(m), " ", join(fs, " "))
    end
    run = NGm.TestRun(NGm.UITest[], Dict{String,Any}[], 0, Base.Threads.Condition(), "review play", time(), 1.0e6, nothing)
    g.tests = run
    run.task = @async try
        for (i, name) in enumerate(games)
            run.test_started = time()
            g.minigame === nothing || NGm.stop_minigame!(g)
            say("\n== $name")
            try
                NGm.interact!(g, [F.MouseTo(NGm.ui_pos(g, NGm.ui_name(menu))), F.LeftClick(), F.Wait(0.4),
                                  F.Lazy(_ -> F.MouseTo(NGm.ui_option_pos(g, NGm.ui_name(menu), name))), F.LeftClick(), F.Wait(0.3),
                                  F.MouseTo(NGm.ui_pos(g, "Play")), F.LeftClick(), F.Wait(1.5)])
                say("started: " * state(g))
                shot("g$(i)_0_start")
                view = (430.0, 360.0)
                seq = [F.KeyPress(K.w; duration = 3.0), F.KeyPress(K.d; duration = 0.8), F.KeyPress(K.w; duration = 2.5),
                       F.KeyPress(K.space), F.Wait(0.5), F.MouseTo(view), F.LeftClick(), F.KeyPress(K.e), F.Wait(0.5),
                       F.KeyPress(K.a; duration = 1.0), F.KeyPress(K.w; duration = 3.0), F.KeyPress(K._6; duration = 2.0),
                       F.KeyPress(K.h; duration = 1.0)]
                for k in 1:4
                    NGm.interact!(g, seq)
                    say("t=$(round(time() - run.test_started; digits = 1)) " * state(g))
                    shot("g$(i)_$(k)")
                end
            catch e
                say("ERROR: " * sprint(showerror, e)[1:min(end, 800)])
            end
            g.minigame === nothing || NGm.stop_minigame!(g)
        end
        say("\nDONE")
    catch e
        say("FATAL: " * sprint(showerror, e))
    finally
        run.current = ""
    end
    nothing
end
