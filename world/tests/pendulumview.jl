# s248 (perfectionist-0247): Y by the sand pendulum, and the view holds the figure in the sand.
uitest("Y by the sand pendulum brings the view onto its figure") do game
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    check(game.minigame isa NeverendingGame.JumpIn, "Play started $(typeof(game.minigame))")
    me = creature(game.world, "Lumi")
    me.pos = NeverendingGame.ground(game.world.island, (8.75f0, -16.55f0))    # 1 m from the frame
    interact!(game, [Wait(1.5), KeyPress(Keyboard.y; duration = 0.2), Wait(15.0)])
    check(get(Main.SANDPEND, :near, false), "Lumi is not near the pendulum")
    screenshot(game, "pendulum-after-Y")
    interact!(game, [MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
end
