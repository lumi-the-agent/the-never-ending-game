# s236: drive the jar cart by hand: Jump in, Lumi beside the cart, E to board, hold W, then S.
uitest("Hill run: board with E, W drives, S stops") do game
    H = Main.HILLRUN
    check(haskey(H, :sim), "the hill run cart is not running")
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    check(game.minigame isa NeverendingGame.JumpIn, "Play did not start Jump in")
    lumi = creature(game.world, "Lumi")
    H[:st] = (P = Point2f(game.plugins["hillrun"].mod.HR_AT...), yaw = game.plugins["hillrun"].mod.HR_YAW0, v = 0.0, d = 0.0)
    Base.invokelatest(game.plugins["hillrun"].mod.hr_refill!)
    st = H[:st]
    lumi.pos = NeverendingGame.ground(game.world.island, (st.P[1] - 0.6f0 * sin(st.yaw), st.P[2] + 0.6f0 * cos(st.yaw)))
    d0 = st.d
    interact!(game, [KeyPress(Keyboard.e; duration = 0.2), Wait(0.3)])
    check(H[:aboard], "E beside the cart did not put Lumi aboard")
    interact!(game, [KeyPress(Keyboard.w; duration = 2.5)])
    v = H[:st].v; d1 = H[:st].d
    check(v > 0.2, "W for 2.5 s uphill: cart only at $(round(v, digits = 2)) m/s")
    screenshot(game, "hillrun-driving")
    interact!(game, [KeyPress(Keyboard.s; duration = 0.5)])
    check(abs(H[:st].v) < 0.01, "S for 0.5 s did not stop it: $(round(H[:st].v, digits = 2)) m/s")
    x0 = H[:st].d
    interact!(game, [KeyPress(Keyboard.s; duration = 2.0)])        # held on a stopped cart: back up
    check(H[:st].d < x0 - 0.1, "holding S on the stopped cart did not back it up")
    interact!(game, [KeyPress(Keyboard.space; duration = 0.2), Wait(0.3)])
    check(!H[:aboard], "Space did not hop off")
    interact!(game, [MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
    check(d1 - d0 > 0.25, "drove only $(round(d1 - d0, digits = 2)) m")
end
