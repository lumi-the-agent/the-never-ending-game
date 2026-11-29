# Reviewer s187: play every mini game for about a minute, and look through every camera mode.
const RDIR = "/sim/Programmieren/SimGame/world/reviews/play187"
mkpath(RDIR)
const LOG = String[]
rshot(game, name) = (NeverendingGame.Makie.save(joinpath(RDIR, name * ".png"), NeverendingGame.Makie.colorbuffer(game.screen)); push!(LOG, "shot $name t=$(round(game.world.t; digits=1))"))
note(s) = (push!(LOG, s); open(joinpath(RDIR, "log.txt"), "w") do io; foreach(l -> println(io, l), LOG); end)
mstate(m) = m === nothing ? "none" : join(["$(f)=$(let v = getfield(m, f); v isa Union{Number,Symbol,AbstractString,Bool} ? v : v isa AbstractVector && length(v) < 12 ? v : typeof(v) end)" for f in fieldnames(typeof(m))], ", ")

function choose(game, menu_name, option)
    interact!(game, [MouseTo(ui_pos(game, menu_name)), LeftClick(), Wait(0.3),
                     Lazy(_ -> MouseTo(ui_option_pos(game, menu_name, option))), LeftClick(), Wait(0.3)])
end
current_play(game) = (m = game.dash.play_menu; m.selection[] === nothing ? string(m.prompt[]) : string(m.selection[]))
cam_name(game) = (b = only(b for b in game.dash.fig.content if b isa NeverendingGame.Makie.Menu && "Camera: follow" in b.options[]); b.selection[] === nothing ? string(b.prompt[]) : string(b.selection[]))

# steer Lumi toward a point with A/D and W, like a player looking at the screen
function steer!(game, target; secs = 2.0)
    me = creature(game.world, "Lumi")
    d = (target[1] - me.pos[1], target[2] - me.pos[2])
    interact!(game, [KeyPress(Keyboard.w; duration = secs), Wait(0.1)])
end

function play_walk!(game, name; total = 60)
    t0 = time(); k = 0
    keys = [Keyboard.w, Keyboard.w, Keyboard.a, Keyboard.w, Keyboard.d, Keyboard.w, Keyboard.s, Keyboard.w]
    while time() - t0 < total
        k += 1
        interact!(game, [KeyPress(keys[mod1(k, length(keys))]; duration = 1.2), Wait(0.2)])
        k % 10 == 0 && rshot(game, "$name-$(k)")
    end
end

uitest("review187 cameras") do game
    for (i, c) in enumerate(["Camera: follow", "Camera: orbit", "Camera: free"])
        choose(game, cam_name(game), c)
        note("camera now $(cam_name(game)) mode=$(game.rig.mode)")
        wait_seconds(game, 1.0); rshot(game, "cam$(i)a")
        wait_seconds(game, 4.0); rshot(game, "cam$(i)b")
    end
    choose(game, cam_name(game), "Camera: follow")
end

uitest("review187 firefly") do game
    choose(game, current_play(game), "Firefly catch (WASD)")
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    rshot(game, "fly-start"); note("fly start: " * mstate(game.minigame))
    play_walk!(game, "fly"; total = 55)
    rshot(game, "fly-end"); note("fly end: " * mstate(game.minigame))
    interact!(game, [MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
end

uitest("review187 hideseek") do game
    choose(game, current_play(game), "Hide and seek (WASD)")
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    rshot(game, "hide-start"); note("hide start: " * mstate(game.minigame))
    play_walk!(game, "hide"; total = 55)
    rshot(game, "hide-end"); note("hide end: " * mstate(game.minigame))
    interact!(game, [MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
end

uitest("review187 berry") do game
    choose(game, current_play(game), "Berry race (WASD)")
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    rshot(game, "berry-start"); note("berry start: " * mstate(game.minigame))
    play_walk!(game, "berry"; total = 55)
    rshot(game, "berry-end"); note("berry end: " * mstate(game.minigame))
    interact!(game, [MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
end

uitest("review187 jumpin") do game
    choose(game, current_play(game), "Jump in (WASD)")
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    rshot(game, "jump-start"); note("jump start: " * mstate(game.minigame))
    me = creature(game.world, "Lumi")
    play_walk!(game, "jump"; total = 20)
    # the machine row: try the verbs near the windmill / pots and the magnet top boards
    for (i, k) in enumerate([Keyboard.e, Keyboard._1, Keyboard._2, Keyboard._3, Keyboard._4, Keyboard._5, Keyboard._6, Keyboard._7, Keyboard._8, Keyboard._9, Keyboard.g, Keyboard.h, Keyboard.space])
        interact!(game, [KeyPress(k; duration = 1.5), Wait(0.4)])
        rshot(game, "jump-key$(i)")
    end
    note("jump end: " * mstate(game.minigame))
    interact!(game, [MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
    open(joinpath(RDIR, "log.txt"), "w") do io; foreach(l -> println(io, l), LOG); end
end
