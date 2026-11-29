const RDIR = "/sim/Programmieren/SimGame/world/reviews/play187"
const LOG = String[]
note(s) = (push!(LOG, s); open(joinpath(RDIR, "log-b.txt"), "w") do io; foreach(l -> println(io, l), LOG); end)
rshot(game, name) = NeverendingGame.Makie.save(joinpath(RDIR, name * ".png"), NeverendingGame.Makie.colorbuffer(game.screen))
wm() = (W = Main.WINDMILL; join(["$k=$(let v = W[k]; v isa Union{Number,Symbol,Bool,AbstractString} ? v : typeof(v) end)" for k in sort!(collect(keys(W)))], ", "))

uitest("review187 mill and verbs") do game
    m = game.dash.play_menu
    nm = m.selection[] === nothing ? string(m.prompt[]) : string(m.selection[])
    interact!(game, [MouseTo(ui_pos(game, nm)), LeftClick(), Wait(0.3),
                     Lazy(_ -> MouseTo(ui_option_pos(game, nm, "Jump in (WASD)"))), LeftClick(), Wait(0.3)])
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    me = creature(game.world, "Lumi")
    # verbs in the open meadow
    me.pos = NeverendingGame.ground(game.world.island, (-2.0f0, 2.0f0)); wait_seconds(game, 0.5)
    z0 = me.pos[3]; zmax = z0
    interact!(game, [KeyDown(Keyboard.space), Wait(0.1)])
    for _ in 1:20; wait_frames(game, 1); zmax = max(zmax, me.pos[3]); end
    interact!(game, [KeyUp(Keyboard.space), Wait(0.1)])
    note("space: z0=$z0 zmax=$zmax")
    z0 = me.pos[3]; zmax = z0
    interact!(game, [KeyDown(Keyboard.g)])
    for _ in 1:60; wait_frames(game, 1); zmax = max(zmax, me.pos[3]); end
    rshot(game, "b-fly")
    interact!(game, [KeyUp(Keyboard.g), Wait(0.5)])
    note("G fly: z0=$z0 zmax=$zmax action=$(me.action)")
    # walk into the house: from 4 m south, W for 3 s, see where Lumi ends up
    # the mill
    me.pos = NeverendingGame.ground(game.world.island, (3.0f0, -12.9f0)); wait_seconds(game, 1.0)
    note("mill before: " * wm())
    rshot(game, "b-mill0")
    for i in 1:3
        interact!(game, [KeyPress(Keyboard.k; duration = 0.2), Wait(1.0)])
        note("after K $i: " * wm())
    end
    rshot(game, "b-mill-k")
    for i in 1:3
        interact!(game, [KeyPress(Keyboard._5; duration = 0.2), Wait(1.0)])
        note("after 5 $i: " * wm())
    end
    wait_seconds(game, 4); rshot(game, "b-mill-5")
    note("mill end: " * wm())
    interact!(game, [MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
end
