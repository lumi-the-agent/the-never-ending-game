module Play190b
using NeverendingGame
const NG = NeverendingGame
const P = Main.Play190
const K = P.K
note = P.note; shot = P.shot; press = P.press; hold = P.hold; click = P.click

function zs(g, c, secs)
    out = Float32[]
    for _ in 1:round(Int, secs * g.fps)
        NG.wait_frames(g, 1); push!(out, c.pos[3])
    end
    return out
end

function run_all(g)
    g.dash.play_menu.i_selected[] = 0
    click(g, "Play"); NG.wait_seconds(g, 1)
    c = NG.creature(g.world, "Lumi")
    c.pos = NG.ground(g.world.island, (9.0f0, 0.0f0)); NG.wait_seconds(g, 1)
    for (k, name) in ((K.space, "space"), (K.g, "g"))
        NG.interact!(g, [P.FI.KeyPress(k)])
        z = zs(g, c, 2.0)
        note("$name: z min $(minimum(z)) max $(maximum(z)) action $(c.action) scale $(hasproperty(c, :scale) ? c.scale : "-")")
        shot(g, "b-$name")
        name == "g" && (hold(g, K.w, 2); shot(g, "b-g-fly"); press(g, K.g); NG.wait_seconds(g, 2))
    end
    s0 = hasproperty(c, :scale) ? c.scale : nothing
    press(g, K.m); NG.wait_seconds(g, 1.5); note("M: scale $(s0) -> $(hasproperty(c, :scale) ? c.scale : "-")"); shot(g, "b-m")
    press(g, K.m); NG.wait_seconds(g, 1.5)
    press(g, K.p); hold(g, K.w, 2); shot(g, "b-paint"); note("P paint")
    press(g, K.p)
    press(g, K.u); NG.wait_seconds(g, 1.5); shot(g, "b-throw"); note("U throw: action $(c.action)")
    press(g, K.o); NG.wait_seconds(g, 1.0); shot(g, "b-boomerang"); note("O boomerang")
    # the mill: 2.5 m from the post on the claim side
    c.pos = NG.ground(g.world.island, (5.0f0 - 2.0f0, -12.9f0 + 1.5f0)); NG.wait_seconds(g, 1.5)
    note("near mill: $(get(Main.WINDMILL, :near, :unknown))"); shot(g, "b-mill-0")
    press(g, K.k); NG.wait_seconds(g, 1.0); shot(g, "b-mill-k1")
    NG.wait_seconds(g, 2.0); shot(g, "b-mill-k3")
    press(g, K._5); NG.wait_seconds(g, 1.0); shot(g, "b-mill-5")
    note("mill gear $(get(Main.WINDMILL, :gear, :unknown))")
    for _ in 1:3; press(g, K.k); end
    NG.wait_seconds(g, 2); shot(g, "b-mill-k-again")
    click(g, "Stop")
    # camera modes from the menu
    for opt in ("Camera: orbit", "Camera: free", "Camera: follow")
        menu = only(b for b in g.dash.fig.content if b isa NG.Makie.Menu && "Camera: follow" in b.options[])
        name = string(menu.selection[])
        NG.interact!(g, [P.FI.MouseTo(NG.ui_pos(g, name)), P.FI.LeftClick(), P.FI.Wait(0.4),
                         P.FI.Lazy(_ -> P.FI.MouseTo(NG.ui_option_pos(g, name, opt))), P.FI.LeftClick(), P.FI.Wait(0.3)])
        NG.wait_seconds(g, 3); shot(g, "cam-" * last(split(opt)) * "-a")
        NG.wait_seconds(g, 4); shot(g, "cam-" * last(split(opt)) * "-b")
        note("camera $opt: rig $(g.rig.mode)")
    end
    note("DONE2")
end
end
