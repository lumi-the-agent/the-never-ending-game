# s248 (perfectionist-0247): flying the kite by hand, the view holds Lumi, the drum and the kite's eights in one frame.
uitest("Flying the kite by hand, the kite and the drum are in view") do game
    K = Main.KITE
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    check(game.minigame isa NeverendingGame.JumpIn, "Play started $(typeof(game.minigame))")
    me = creature(game.world, "Lumi")
    me.pos = NeverendingGame.ground(game.world.island, (11.2f0, -16.0f0))    # a step upwind of the drum
    K[:hand_until] = -Inf; interact!(game, [Wait(2.5)])            # standing by: the autopilot flies, the view holds
    check(get(K, :near, false), "Lumi at the drum is not 'near' the kite")
    for k in 1:3
        screenshot(game, "kite-by-hand-$k")
        interact!(game, [Wait(1.0)])
    end
    interact!(game, [MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
end
