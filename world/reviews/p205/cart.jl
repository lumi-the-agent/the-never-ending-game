let NG = NeverendingGame, FI = NG.fake_interaction(), M = NG.Makie, K = M.Keyboard
    DIR = "/sim/Programmieren/SimGame/world/reviews/p205/play"
    shot(g, n) = M.save(joinpath(DIR, n * ".png"), M.colorbuffer(g.screen))
    log!(s) = open(io -> println(io, s), joinpath(DIR, "log.txt"), "a")
    f = function (g)
        g.dash.play_menu.i_selected[] = 0; NG.wait_frames(g, 2)
        NG.interact!(g, [FI.MouseTo(NG.ui_pos(g, "Play")), FI.LeftClick(), FI.Wait(0.5)])
        S = Main.CARTCORD
        mod_ = g.plugins["cartcord"].mod
        c = NG.creature(g.world, "Lumi")
        x0 = hasproperty(get(S, :sim, nothing), :cart) ? S[:sim].cart.x : NaN
        c.pos = NG.ground(g.world.island, (mod_.CK_CLIP[1] - Float32(isnan(x0) ? 0.5 : x0) + 0.3f0, mod_.CK_Y + 0.5f0))
        NG.wait_frames(g, 5); shot(g, "cart-0")
        NG.interact!(g, [FI.KeyPress(K.m; duration = 0.2), FI.Wait(4.0)]); shot(g, "cart-4s")
        NG.interact!(g, [FI.Wait(6.0)]); shot(g, "cart-10s")
        log!("[cart] keys of CARTCORD: $(collect(keys(S))) x0=$x0")
        NG.interact!(g, [FI.MouseTo(NG.ui_pos(g, "Stop")), FI.LeftClick(), FI.Wait(0.3)])
    end
    run = NG.TestRun([NG.UITest("rev: cart", "", f)], Dict{String,Any}[], 0, Base.Threads.Condition(), "", time(), 60.0, nothing)
    game.tests = run
    run.task = @async begin
        run.current = "rev: cart"; run.test_started = time()
        err = try Base.invokelatest(f, game); "" catch e; sprint(showerror, e, catch_backtrace()) end
        push!(run.results, Dict{String,Any}("name" => "rev: cart", "passed" => isempty(err), "error" => first(err, 1500)))
        game.minigame === nothing || NG.stop_minigame!(game)
    end
    "started"
end
