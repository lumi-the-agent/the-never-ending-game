# Reviewer s205: play every mini game for a minute through interact! (runs inside the sandbox via live_eval).
let NG = NeverendingGame, FI = NG.fake_interaction(), M = NG.Makie, K = M.Keyboard
    DIR = "/sim/Programmieren/SimGame/world/reviews/p205/play"
    LOG = String[]
    log!(s) = (push!(LOG, s); open(io -> println(io, s), joinpath(DIR, "log.txt"), "a"))
    shot(g, n) = M.save(joinpath(DIR, n * ".png"), M.colorbuffer(g.screen))
    click(g, n) = NG.interact!(g, [FI.MouseTo(NG.ui_pos(g, n)), FI.LeftClick(), FI.Wait(0.3)])
    function choose(g, opt)
        menu = g.dash.play_menu
        nm = menu.selection[] === nothing ? string(menu.prompt[]) : string(menu.selection[])
        NG.interact!(g, [FI.MouseTo(NG.ui_pos(g, nm)), FI.LeftClick(), FI.Wait(0.4),
                         FI.Lazy(_ -> FI.MouseTo(NG.ui_option_pos(g, nm, opt))), FI.LeftClick(), FI.Wait(0.3)])
    end
    wrap(a) = mod(a + pi, 2pi) - pi
    turnsign = Ref(0.0)
    function calib(g, c)
        y0 = c.yaw; NG.interact!(g, [FI.KeyPress(K.a; duration = 0.3), FI.Wait(0.1)])
        turnsign[] = sign(wrap(c.yaw - y0)); log!("A turns yaw by $(round(wrap(c.yaw - y0), digits=2))")
    end
    # one steering step toward p
    function steer(g, c, p)
        err = wrap(atan(p[2] - c.pos[2], p[1] - c.pos[1]) - c.yaw)
        if abs(err) > 0.35
            key = (err * turnsign[] > 0) ? K.a : K.d
            NG.interact!(g, [FI.KeyPress(key; duration = clamp(abs(err) * 0.25, 0.08, 0.4))])
        else
            NG.interact!(g, [FI.KeyPress(K.w; duration = 0.5)])
        end
    end
    function play(g, opt, tag, target)
        choose(g, opt); click(g, "Play")
        m = g.minigame; log!("[$tag] started $(typeof(m)) state $(hasproperty(m, :state) ? m.state : :none)")
        shot(g, "$tag-0-card")
        c = NG.creature(g.world, "Lumi")
        NG.interact!(g, [FI.KeyPress(K.w; duration = 0.4), FI.Wait(0.2)])
        turnsign[] == 0 && calib(g, c)
        t0 = time(); k = 1; dist = 0.0; p = c.pos
        while time() - t0 < 62
            (hasproperty(m, :state) && m.state === :over) && break
            q = target(g, m, c)
            q === nothing ? NG.interact!(g, [FI.KeyPress(K.w; duration = 0.5)]) : steer(g, c, q)
            dist += hypot(c.pos[1] - p[1], c.pos[2] - p[2]); p = c.pos
            if time() - t0 > 15k
                shot(g, "$tag-$k"); k += 1
            end
        end
        NG.wait_seconds(g, 1.5)
        shot(g, "$tag-end")
        sc = hasproperty(m, :score) ? m.score : hasproperty(m, :found) ? count(m.found) : -1
        extra = hasproperty(m, :rival_score) ? " rivals $(m.rival_score)" : ""
        log!("[$tag] after $(round(time()-t0, digits=1)) s: state $(hasproperty(m, :state) ? m.state : :none) score $sc$extra walked $(round(dist, digits=1)) m")
        click(g, "Stop")
    end
    near(c, ps) = isempty(ps) ? nothing : ps[argmin([hypot(q[1]-c.pos[1], q[2]-c.pos[2]) for q in ps])]
    fly(g, m, c) = (mod_ = parentmodule(typeof(m)); near(c, [mod_.fly_pos(m.flies[i], g.world.t, i) for i in eachindex(m.flies) if !m.caught[i]]))
    berry(g, m, c) = near(c, [b.pos for b in m.berries if b.taken == 0])
    hider(g, m, c) = near(c, [m.spots[i] for i in eachindex(m.spots) if !m.found[i] && m.heard[i]])
    tests = [
        NG.UITest("rev: firefly", "", g -> play(g, "Firefly catch (WASD)", "firefly", fly)),
        NG.UITest("rev: berry", "", g -> play(g, "Berry race (WASD)", "berry", berry)),
        NG.UITest("rev: hide", "", g -> play(g, "Hide and seek (WASD)", "hide", hider)),
        NG.UITest("rev: jumpin", "", function (g)
            choose(g, "Jump in (WASD)"); click(g, "Play")
            c = NG.creature(g.world, "Lumi")
            for (key, nm) in ((K.p, "P-paint"), (K.x, "X-sneeze"), (K.u, "U-throw"), (K.t, "T-storm"), (K.b, "B-bubble"), (K.l, "L-stomp"), (K.e, "E-wave"))
                seen = Symbol[]
                for j in 1:8
                    NG.interact!(g, [j == 1 ? FI.KeyPress(key; duration = 0.15) : FI.Wait(0.15)])
                    append!(seen, first.(g.world.events))
                end
                NG.interact!(g, [FI.Wait(0.6)])
                shot(g, "jumpin-$nm")
                log!("[jumpin] $nm: action $(c.action) goal $(c.goal.kind) events $(unique(seen)) mem $(last(c.memory, 1))")
            end
            # walk a minute with W/A/D
            t0 = time(); p = c.pos; dist = 0.0
            while time() - t0 < 40
                NG.interact!(g, [FI.KeyPress(K.w; duration = 1.5), FI.KeyPress(rand((K.a, K.d)); duration = 0.3)])
                dist += hypot(c.pos[1]-p[1], c.pos[2]-p[2]); p = c.pos
            end
            shot(g, "jumpin-walk"); log!("[jumpin] walked $(round(dist, digits=1)) m in 40 s")
            click(g, "Stop")
        end)]
    run = NG.TestRun(tests, Dict{String,Any}[], 0, Base.Threads.Condition(), "", time(), 200.0, nothing)
    game.tests = run
    run.task = @async for t in run.tests
        run.current = t.name; run.test_started = time()
        game.minigame === nothing || NG.stop_minigame!(game)
        err = try Base.invokelatest(t.f, game); "" catch e; sprint(showerror, e, catch_backtrace()) end
        push!(run.results, Dict{String,Any}("name" => t.name, "passed" => isempty(err), "error" => first(err, 1500)))
        game.minigame === nothing || NG.stop_minigame!(game)
    end
    "started"
end
