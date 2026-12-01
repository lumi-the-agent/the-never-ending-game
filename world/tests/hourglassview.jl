# s248 (perfectionist-0247): T by the hourglass, and 2 s later the glass fills the view with sand falling.
uitest("T by the hourglass brings the view down to the glass") do game
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    check(game.minigame isa NeverendingGame.JumpIn, "Play started $(typeof(game.minigame))")
    me = creature(game.world, "Lumi")
    me.pos = NeverendingGame.ground(game.world.island, (9.4f0, -15.62f0))     # 0.8 m from the glass
    interact!(game, [Wait(1.5), KeyPress(Keyboard.t; duration = 0.2), Wait(2.0)])
    check(get(Main.HOURGLASS, :near, false), "Lumi is not near the glass")
    screenshot(game, "hourglass-after-T")
    interact!(game, [Wait(2.0)])
    screenshot(game, "hourglass-after-T-4s")
    interact!(game, [MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
end
