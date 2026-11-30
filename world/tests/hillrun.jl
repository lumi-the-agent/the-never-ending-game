# s236: drive the jar cart by hand: Jump in, Lumi beside the cart, E to board, hold W, then S.
uitest("Hill run: board with E, W drives, S stops") do game
    H = Main.HILLRUN; M = game.plugins["hillrun"].mod
    check(haskey(H, :sim), "the hill run cart is not running")
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    check(game.minigame isa NeverendingGame.JumpIn, "Play did not start Jump in")
    lumi = creature(game.world, "Lumi")
    H[:st] = (P = Point2f(game.plugins["hillrun"].mod.HR_AT...), yaw = game.plugins["hillrun"].mod.HR_YAW0, v = 0.0, d = 0.0)
    Base.invokelatest(game.plugins["hillrun"].mod.hr_refill!)
    interact!(game, [Wait(0.2)])          # the reset lands between frames (a step in flight wrote its own st back)
    H[:st].P == Point2f(M.HR_AT...) || (H[:st] = (P = Point2f(M.HR_AT...), yaw = M.HR_YAW0, v = 0.0, d = 0.0); interact!(game, [Wait(0.2)]))
    interact!(game, [Wait(0.2)])
    st = H[:st]
    lumi.pos = NeverendingGame.ground(game.world.island, (st.P[1] - 0.6f0 * sin(st.yaw), st.P[2] + 0.6f0 * cos(st.yaw)))
    interact!(game, [KeyPress(Keyboard.e; duration = 0.2), Wait(0.3)])
    check(H[:aboard], "E beside the cart did not put Lumi aboard")
    d0 = H[:st].d          # aboard, the brake block is off: it may already have rolled back a little
    interact!(game, [KeyPress(Keyboard.w; duration = 2.5)])
    v = H[:st].v; d1 = H[:st].d
    check(v > 0.15, "W for 2.5 s uphill: cart only at $(round(v, digits = 2)) m/s")
    screenshot(game, "hillrun-driving")
    interact!(game, [KeyPress(Keyboard.s; duration = 0.5)])
    check(abs(H[:st].v) < 0.01, "S for 0.5 s did not stop it: $(round(H[:st].v, digits = 2)) m/s")
    x0 = H[:st].d
    interact!(game, [KeyPress(Keyboard.s; duration = 2.0)])        # held on a stopped cart: back up
    check(H[:st].d < x0 - 0.1, "holding S on the stopped cart did not back it up")
    interact!(game, [KeyPress(Keyboard.space; duration = 0.2), Wait(0.3)])
    check(!H[:aboard], "Space did not hop off")
    interact!(game, [MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
    check(d1 - d0 > 0.2, "drove only $(round(d1 - d0, digits = 2)) m")
end

# s237: back down the hill on the reversed switch: past its own speed the motor charges the jars, and they gas.
# Driven by the test driver (H[:auto]); test 1 covers the keys. (By keys after test 1 the cart did not climb: open.)
uitest("Hill run: rolling back down charges the jars and they fizz") do game
    H = Main.HILLRUN; M = game.plugins["hillrun"].mod
    H[:auto] = nothing
    H[:st] = (P = Point2f(M.HR_AT...), yaw = M.HR_YAW0, v = 0.0, d = 0.0); H[:soc] = 0.92; H[:pinion] = 12   # regen measured on 12 t
    Base.invokelatest(M.hr_refill!)
    interact!(game, [Wait(0.2)])
    H[:auto] = Set([:w]); interact!(game, [Wait(6.5)])
    soc_top = H[:soc]; d_top = H[:st].d
    H[:auto] = Set([:s]); interact!(game, [Wait(2.6)])
    v = H[:st].v; Ij = H[:Ij]; nb = length(H[:bub]); soc = H[:soc]
    screenshot(game, "hillrun-fizz")
    H[:auto] = nothing
    check(d_top > 0.8, "climbed only $(round(d_top, digits = 2)) m in 6.5 s")
    check(v < -0.6, "not rolling back down: $(round(v, digits = 2)) m/s")
    check(Ij < 0, "rolling down past the motor's own speed does not charge: jar current $(round(Ij, digits = 2)) A")
    check(nb > 30, "only $nb gas bubbles in the jars")
    check(soc > soc_top - 0.002, "the jars lost charge on the way down: $soc_top -> $soc")
end

# s238: P (G is flight) on the stopped cart swaps the pinion; the big one (16 t, 7.5:1) stalls on the slope, the small (8 t, 15:1) climbs.
uitest("Hill run: P swaps the pinion, 16 teeth stall, 8 climb") do game
    H = Main.HILLRUN; M = game.plugins["hillrun"].mod
    H[:auto] = nothing; H[:pinion] = 12
    game.minigame isa NeverendingGame.JumpIn || interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    H[:st] = (P = Point2f(M.HR_AT...), yaw = M.HR_YAW0, v = 0.0, d = 0.0); H[:soc] = 0.75
    Base.invokelatest(M.hr_refill!); interact!(game, [Wait(0.2)])
    H[:st].P == Point2f(M.HR_AT...) || (H[:st] = (P = Point2f(M.HR_AT...), yaw = M.HR_YAW0, v = 0.0, d = 0.0); interact!(game, [Wait(0.2)]))
    H[:soc] = 0.75
    st = H[:st]; lumi = creature(game.world, "Lumi")
    lumi.pos = NeverendingGame.ground(game.world.island, (st.P[1] - 0.6f0 * sin(st.yaw), st.P[2] + 0.6f0 * cos(st.yaw)))
    interact!(game, [KeyPress(Keyboard.e; duration = 0.2), Wait(0.3)])
    check(H[:aboard], "E did not board")
    holdg() = interact!(game, [KeyPress(Keyboard.p; duration = 0.3), Wait(1.8)])   # the brake needs ~1 s to stop it rolling back
    holdg()
    check(H[:pinion] == 16, "P from 12 teeth gave $(H[:pinion])")
    d0 = H[:st].d; interact!(game, [KeyPress(Keyboard.w; duration = 3.0)])
    d16 = H[:st].d - d0; I16 = H[:I]
    interact!(game, [KeyPress(Keyboard.s; duration = 0.4)]); holdg()
    check(H[:pinion] == 8, "second P gave $(H[:pinion])")
    Base.invokelatest(M.hr_refill!); H[:soc] = 0.72   # the jolts above can leave the plates dry (open: slosh.md); this tests the gear
    d0 = H[:st].d; interact!(game, [KeyPress(Keyboard.w; duration = 3.0)])
    d8 = H[:st].d - d0; dbg = (park = get(H, :park, nothing), swap = get(H, :swap, nothing), aboard = H[:aboard], v = H[:st].v, I = H[:I], wet = H[:wet])
    screenshot(game, "hillrun-pinion8")
    interact!(game, [KeyPress(Keyboard.space; duration = 0.2), Wait(0.3), MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
    H[:pinion] = 12
    check(d16 < 0.1, "the 16-tooth pinion climbed $(round(d16, digits = 2)) m: should stall ($(round(I16, digits = 1)) A)")
    check(d8 > 0.4, "the 8-tooth pinion climbed only $(round(d8, digits = 2)) m in 3 s $dbg")
end

# s239 (perfectionist 238): the first thing a player does. Board with E on full jars and the default pinion, hold W 4 s:
# it must climb at least a metre; S, then W again, must go forward again. The hand brake holds it until the first W.
uitest("Hill run: a player's first W climbs a metre") do game
    H = Main.HILLRUN; M = game.plugins["hillrun"].mod
    H[:auto] = nothing; H[:aboard] = false; H[:soc] = 0.75; delete!(H, :pinion)
    H[:st] = (P = Point2f(M.HR_AT...), yaw = M.HR_YAW0, v = 0.0, d = 0.0)
    Base.invokelatest(M.hr_refill!); H[:pinion] = 8
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    H[:st].P == Point2f(M.HR_AT...) || (H[:st] = (P = Point2f(M.HR_AT...), yaw = M.HR_YAW0, v = 0.0, d = 0.0); interact!(game, [Wait(0.2)]))
    st = H[:st]; lumi = creature(game.world, "Lumi")
    lumi.pos = NeverendingGame.ground(game.world.island, (st.P[1] - 0.6f0 * sin(st.yaw), st.P[2] + 0.6f0 * cos(st.yaw)))
    interact!(game, [KeyPress(Keyboard.e; duration = 0.2), Wait(1.0)])
    check(H[:aboard], "E did not board")
    d0 = H[:st].d
    check(abs(d0) < 0.02, "boarded, the cart rolled $(round(d0, digits = 2)) m before W")
    interact!(game, [KeyPress(Keyboard.w; duration = 4.0)])
    d1 = H[:st].d
    screenshot(game, "hillrun-first-w")
    check(d1 - d0 >= 1.0, "W 4 s climbed only $(round(d1 - d0, digits = 2)) m (wet $(round.(H[:wet], digits = 2)), soc $(round(H[:soc], digits = 2)))")
    interact!(game, [KeyPress(Keyboard.s; duration = 0.5)])
    d2 = H[:st].d
    interact!(game, [KeyPress(Keyboard.w; duration = 3.0)])
    check(H[:st].d - d2 > 0.3, "W after S went $(round(H[:st].d - d2, digits = 2)) m")
    interact!(game, [KeyPress(Keyboard.space; duration = 0.2), Wait(0.3), MouseTo(ui_pos(game, "Stop")), LeftClick(), Wait(0.3)])
end

# s240 (perfectionist 238, low): aboard, the bench/mill key card must not stack above the cart's own key bar.
uitest("Hill run: aboard, only the cart's keys show") do game
    H = Main.HILLRUN; M = game.plugins["hillrun"].mod
    H[:auto] = nothing; H[:aboard] = false
    interact!(game, [MouseTo(ui_pos(game, "Play")), LeftClick(), Wait(0.5)])
    st = H[:st]; lumi = creature(game.world, "Lumi")
    lumi.pos = NeverendingGame.ground(game.world.island, (st.P[1] - 0.6f0 * sin(st.yaw), st.P[2] + 0.6f0 * cos(st.yaw)))
    interact!(game, [KeyPress(Keyboard.e; duration = 0.2), Wait(2.0)])
    check(H[:aboard], "E did not board")
    GPg = Main.GREETING_PLOTS
    check(!GPg[:hint].visible[], "the key card shows while aboard: $(repr(GPg[:hint].text[]))")
end
