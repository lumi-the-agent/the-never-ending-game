# The mill's dynamo (s187, todo #819/#823): in Jump in, 5 by the mill steps the pinion 6:1 -> 10:1 -> 16:1 -> out -> 6:1
# (:pinion_meshed / :pinion_lifted), and sails pushed over the stall hump drive the dynamo into the jar: current flows
# once the geared EMF beats the cell, the coil stays at a finite temperature.
uitest("5 by the mill meshes the dynamo's pinion") do game
    WM = Main.WINDMILL
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    check(game.minigame isa NeverendingGame.JumpIn, "Play started $(typeof(game.minigame))")
    me = creature(game.world, "Lumi")
    me.pos = NeverendingGame.ground(game.world.island, (7.5f0, -12.9f0))      # 2.5 m east of the post
    g0 = WM[:gear]
    interact!(game, [KeyPress(Keyboard._5; duration = 0.2), Wait(0.3)])
    check(WM[:gear] == g0 % 4 + 1, "5 by the mill did not step the gear: $(g0) -> $(WM[:gear])")
    while WM[:gear] != 3                                                     # 10:1
        interact!(game, [KeyPress(Keyboard._5; duration = 0.2), Wait(0.3)])
    end
    WM[:Ω] = 9.0                                                             # Lumi's push: over the hump, 86 rpm
    interact!(game, [Wait(6.0)])
    d = WM[:dyn]
    rpm = WM[:Ω] * 30 / π
    emf = 10 * d.ke * WM[:Ω]
    check(isfinite(d.T) && 0 < d.T < 200, "coil temperature $(d.T)")
    check(emf < WM[:Ecell] || d.I > 0.01, "at $(round(rpm; digits = 1)) rpm (EMF $(round(emf; digits = 2)) V vs cell $(round(WM[:Ecell]; digits = 2))) no current: $(d.I)")
    screenshot(game, "windmill-dynamo")
    while WM[:gear] != g0
        interact!(game, [KeyPress(Keyboard._5; duration = 0.2), Wait(0.3)])
    end
    interact!(game, [MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
end

# s190 (perfectionist 187): after K by the mill the view holds the mill for 4 s, close, from its open side, with all
# four sails and the works at the front wall (cog wheel, drum, jar) in frame. The screenshot is the evidence.
uitest("K by the mill frames the sails and the works") do game
    WM = Main.WINDMILL
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    check(game.minigame isa NeverendingGame.JumpIn, "Play started $(typeof(game.minigame))")
    me = creature(game.world, "Lumi")
    me.pos = NeverendingGame.ground(game.world.island, (7.5f0, -12.9f0))
    r0 = WM[:reef]
    interact!(game, [KeyPress(Keyboard.k; duration = 0.2), Wait(1.2)])
    check(WM[:reef] == r0 % 4 + 1, "K did not reef: $(r0) -> $(WM[:reef])")
    check(game.world.t < WM[:claim_until], "the mill does not hold the view")
    screenshot(game, "windmill-reef-view")
    while WM[:reef] != r0
        interact!(game, [KeyPress(Keyboard.k; duration = 0.2), Wait(0.3)])
    end
    interact!(game, [MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
end
