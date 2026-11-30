# s220: at the drum rail in Jump in, ' puts the iron wire on drum 1 and holding ; cranks it until the wire glows.
uitest("drums: crank drum 1 and its wire glows") do game
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    check(game.minigame isa NeverendingGame.JumpIn, "Play started $(typeof(game.minigame))")
    me = creature(game.world, "Lumi")
    me.pos = NeverendingGame.ground(game.world.island, (7.72f0, -15.9f0))      # just south of drum 1
    B = Main.BRUSHDRUMS
    B[:film_crank] = false; B[:gen] = false; B[:wire_ok] = true; B[:wireT] = 293.0
    interact!(game, [Wait(0.3), KeyPress(Keyboard.apostrophe; duration = 0.15), Wait(0.3)])
    check(get(B, :gen, false), "' did not put the wire on")
    interact!(game, [KeyDown(Keyboard.semicolon), Wait(1.0)])
    Core.eval(Main, :(global CRANK_MID = $((keys = string(collect(game.keys_down)), cranking = get(B, :cranking, nothing), near = get(B, :near, nothing), st = B[:state][1]))))
    interact!(game, [Wait(7.0), KeyUp(Keyboard.semicolon)])
    θ, ω, I = B[:state][1]
    Core.eval(Main, :(global CRANK_SEEN = $((T = B[:wireT], rpm = ω * 30 / pi, I = I, ok = B[:wire_ok]))))
    check(B[:wireT] > 800, "wire only reached $(B[:wireT]) K after 8 s of cranking")
    screenshot(game, "s220-crank")
    interact!(game, [KeyPress(Keyboard.apostrophe; duration = 0.15), Wait(0.3)])
    check(!get(B, :gen, true), "' did not put the cell back")
    interact!(game, [MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
end
