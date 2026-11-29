# Reviewer's play session (perfectionist 0202): every mini game for about a minute, like a person.
module Play202
using NeverendingGame
const NG = NeverendingGame
const FI = NG.fake_interaction()
const M = NG.Makie
const K = M.Keyboard
const DIR = "/sim/Programmieren/SimGame/world/reviews/play202"
const LOG = String[]

note(s) = (push!(LOG, s); open(joinpath(DIR, "log.txt"), "a") do io; println(io, s); end)

function shot(g, name)
    mkpath(DIR)
    g.screen === nothing && return
    M.save(joinpath(DIR, name * ".png"), M.colorbuffer(g.screen))
end

click(g, name) = NG.interact!(g, [FI.MouseTo(NG.ui_pos(g, name)), FI.LeftClick(), FI.Wait(0.3)])

function choose(g, option)
    menu = g.dash.play_menu
    name = menu.selection[] === nothing ? string(menu.prompt[]) : string(menu.selection[])
    NG.interact!(g, [FI.MouseTo(NG.ui_pos(g, name)), FI.LeftClick(), FI.Wait(0.4),
                     FI.Lazy(_ -> FI.MouseTo(NG.ui_option_pos(g, name, option))), FI.LeftClick(), FI.Wait(0.3)])
end

hold(g, k, s) = NG.interact!(g, [FI.KeyPress(k; duration = s)])
press(g, k) = NG.interact!(g, [FI.KeyPress(k), FI.Wait(0.3)])

mstate(g) = g.minigame === nothing ? "none" :
    string(NG.game_title(typeof(g.minigame)), " state=", hasproperty(g.minigame, :state) ? g.minigame.state : "-",
           " score=", hasproperty(g.minigame, :score) ? g.minigame.score : "-")

function wander(g, tag, secs)
    # a person: forward, look around, turn, forward again
    t = 0.0; i = 0
    while t < secs
        i += 1
        hold(g, K.w, 3.0); t += 3
        hold(g, isodd(i) ? K.a : K.d, 0.6); t += 0.6
        i % 4 == 0 && shot(g, "$tag-$(i)")
    end
end

function play_game(g, option, tag)
    choose(g, option); click(g, "Play")
    NG.wait_seconds(g, 1.0); shot(g, "$tag-0-start")
    note("$tag start: $(mstate(g))")
    wander(g, tag, 50)
    shot(g, "$tag-9-end")
    note("$tag after ~55 s: $(mstate(g))")
    press(g, K.r); NG.wait_seconds(g, 1); note("$tag after R: $(mstate(g))"); shot(g, "$tag-replay")
    click(g, "Stop")
end

function jumpin(g)
    g.dash.play_menu.i_selected[] = 0
    click(g, "Play"); NG.wait_seconds(g, 1)
    note("jumpin start: $(mstate(g))"); shot(g, "jump-0")
    c = NG.creature(g.world, "Lumi")
    p0 = c.pos
    hold(g, K.w, 3); note("W 3 s moved $(round(sqrt(sum(abs2, c.pos .- p0)); digits=2)) m"); shot(g, "jump-1-walk")
    press(g, K.space); NG.wait_seconds(g, 0.3); shot(g, "jump-2-space"); note("space: action=$(c.action) z=$(c.pos[3])")
    press(g, K.e); NG.wait_seconds(g, 1.0); shot(g, "jump-3-e"); note("E: action=$(c.action)")
    press(g, K.g); NG.wait_seconds(g, 1.5); shot(g, "jump-4-g"); note("G: action=$(c.action) z=$(c.pos[3])")
    hold(g, K.w, 2); shot(g, "jump-5-gw")
    press(g, K.g); NG.wait_seconds(g, 2)
    press(g, K.x); NG.wait_seconds(g, 1.0); shot(g, "jump-6-x"); note("X sneeze")
    # to the mill
    try
        mill = only(p for p in g.world.props if occursin("windmill", string(p.kind)) || occursin("mill", string(p.kind)))
        note("mill prop at $(mill.pos)")
    catch e
        note("no single mill prop: $(e)")
    end
    wm = get(g.plugins, "windmill", nothing)
    if wm !== nothing
        nm = string.(names(wm.mod; all = true))
        note("windmill mod names: " * first(join(filter(n -> !startswith(n, "#"), nm), ", "), 600))
    end
    press(g, K.m); NG.wait_seconds(g, 2); shot(g, "jump-7-giant"); note("M giant")
    hold(g, K.w, 2); press(g, K.m); NG.wait_seconds(g, 2)
    press(g, K.t); NG.wait_seconds(g, 6); shot(g, "jump-8-storm"); note("T storm")
    wander(g, "jump-w", 20)
    note("jumpin end: $(mstate(g))")
    click(g, "Stop")
end

function mill_visit(g, millpos)
    g.dash.play_menu.i_selected[] = 0
    click(g, "Play"); NG.wait_seconds(g, 1)
    c = NG.creature(g.world, "Lumi")
    c.pos = NG.ground(g.world.island, (millpos[1] + 4.0f0, millpos[2] + 1.0f0))
    NG.wait_seconds(g, 2); shot(g, "mill-0")
    press(g, K.k); NG.wait_seconds(g, 1.5); shot(g, "mill-1-k"); note("mill K")
    press(g, K.k); NG.wait_seconds(g, 1.5)
    press(g, K._5); NG.wait_seconds(g, 1.5); shot(g, "mill-2-5"); note("mill 5")
    NG.wait_seconds(g, 4); shot(g, "mill-3-later")
    for k in (K._6, K._7, K._8)
        press(g, k); NG.wait_seconds(g, 1.5)
    end
    shot(g, "mill-4-top")
    click(g, "Stop")
end


function cart_visit(g)
    carts = [p for p in g.world.props if occursin("cart", lowercase(string(p.kind)))]
    note("cart props: " * join(["$(p.kind)@$(round.(p.pos; digits=2))" for p in carts], "; "))
    isempty(carts) && return
    cp = carts[1].pos; p0 = [p.pos for p in carts]
    g.dash.play_menu.i_selected[] = 0
    click(g, "Play"); NG.wait_seconds(g, 1)
    c = NG.creature(g.world, "Lumi")
    c.pos = NG.ground(g.world.island, (cp[1] - 1.2f0, cp[2]))
    NG.wait_seconds(g, 1.5); shot(g, "cart-0")
    for k in (K.w, K.d, K.s, K.a)
        hold(g, k, 2.0)
    end
    shot(g, "cart-1-walked-into")
    for k in (K.e, K.space, K.f, K.q, K.p, K.u)
        press(g, k); NG.wait_seconds(g, 0.8)
    end
    shot(g, "cart-2-keys")
    moved = maximum(sqrt(sum(abs2, carts[i].pos .- p0[i])) for i in eachindex(carts))
    note("cart moved at most $(round(moved; digits=3)) m after walking into it and pressing E/Space/F/Q/P/U; Lumi action=$(c.action)")
    click(g, "Stop")
end

function cameras(g, tag)
    for (i, m) in enumerate(("Camera: follow", "Camera: orbit", "Camera: free"))
        NG.set_camera!(g, m); NG.wait_seconds(g, 2); shot(g, "cam-$tag-$(i)a")
        NG.wait_seconds(g, 4); shot(g, "cam-$tag-$(i)b")
    end
    NG.set_camera!(g, "Camera: follow")
end

function run_all(g)
    mkpath(DIR); rm(joinpath(DIR, "log.txt"); force = true)
    try; cameras(g, "pre"); catch e; note("cams FAILED: " * first(sprint(showerror, e), 400)); end
    for (opt, tag) in (("Firefly catch (WASD)", "firefly"), ("Hide and seek (WASD)", "hide"), ("Berry race (WASD)", "berry"))
        try
            play_game(g, opt, tag)
        catch e
            note("$tag FAILED: " * first(sprint(showerror, e), 600))
            g.minigame === nothing || NG.stop_minigame!(g)
        end
    end
    try; jumpin(g); catch e; note("jumpin FAILED: " * first(sprint(showerror, e), 600)); g.minigame === nothing || NG.stop_minigame!(g); end
    try
        mp = (5.0f0, -12.9f0)
        note("mill pos $(mp)")
        mill_visit(g, mp)
    catch e
        note("mill FAILED: " * first(sprint(showerror, e), 600)); g.minigame === nothing || NG.stop_minigame!(g)
    end
    try; cart_visit(g); catch e; note("cart FAILED: " * first(sprint(showerror, e), 600)); g.minigame === nothing || NG.stop_minigame!(g); end
    try; cameras(g, "post"); catch e; note("cams2 FAILED: " * first(sprint(showerror, e), 400)); end
    note("DONE")
end
end
