# Scratch (s187, todo #825): which of Jump in's advertised verb keys do anything? On open meadow, each key pressed
# once; what the event log records in the next 1.5 s (Lumi's own events) is the key's answer.
uitest("verbs: every advertised Jump in key") do game
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    check(game.minigame isa NeverendingGame.JumpIn, "Play started $(typeof(game.minigame))")
    me = creature(game.world, "Lumi")
    me.pos = NeverendingGame.ground(game.world.island, (-12.0f0, 2.0f0))      # open meadow
    out = Dict{String,Any}()
    for (name, key) in (("X sneeze", Keyboard.x), ("G fly", Keyboard.g), ("C sing", Keyboard.c), ("P paint", Keyboard.p),
                        ("M grow", Keyboard.m), ("T storm", Keyboard.t), ("B bubble", Keyboard.b), ("J swallow", Keyboard.j),
                        ("U throw", Keyboard.u), ("K tip day", Keyboard.k), ("V shadow", Keyboard.v), ("Z rewind", Keyboard.z),
                        ("L knock", Keyboard.l), ("E wave", Keyboard.e))
        n0 = game.log.nevents
        a0 = me.action
        interact!(game, [KeyPress(key; duration = 0.15), Wait(1.5)])
        new = game.log.recent[max(1, end - (game.log.nevents - n0) + 1):end]
        out[name] = (events = [string(get(e, "kind", get(e, "type", "?"))) for e in new if game.log.nevents > n0],
                     action = string(me.action))
        interact!(game, [Wait(1.0)])
    end
    Core.eval(Main, :(global VERBS_SEEN = $out))
    interact!(game, [MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
end
