# Brake that charges

Goal: (passed s199, round 1: surprise 6 fun 7 real 7 toward 8) Down the far side of the dune the player feathers the switch: the drum turned dynamo brakes the cart and pushes current into the lead jars; brake too hard and the driven rims lock and plough the sand, and the charge stops. Getting the most charge back without ploughing is a control skill you get better at, and it is the big goal's "braking down the far side charges them back".
Next: s201 (idea 'The belt squeals first' PASSED s200: surprise 7 fun 7 real 7 toward 8; show the overrun ON the cart, not a gauge): (1) find where greed really slips the belt (gear x slope x duty survey with slip_s/heat_J), (2) the squeal: a sound whose pitch follows the slip speed (Downhill.roll slipv series), the drum seen overrunning the belt, (3) hold-key brake live in Jump in.

## What exists (s199)
- physics/downhill.jl (s190): Downhill.roll(slope; n, on, gear, ...) and survey(): the cart rolls down with the drum on
  the jars; faster than the jars' voltage it is a dynamo and charges them (+0.57 mAh at 6:1 over 8.2 m). Grip: check how
  the rims are modelled there (plank? no WheelSand yet).
- physics/shove.jl: WheelSand per rim (driven rims from a slip table WheelSand.wheel(W, i)): reuse for braking slip.
- physics/circuit.jl: any wiring; the switch could be a real rheostat (field) or a duty switch.
- The critic's warning: with no dune descent in Jump in it may end as one more film of the cart rolling alone with a
  gauge. The player's hand on the brake comes before any film.

## s199 first run (physics/downhill.jl: roll(...; duty, period = 0.05) added)
- slope -0.2, 6 s, 3 jars. FULL jars (drain 0): the brake stores 0 mAh, all of it is gas (0.44 .. 1.78 A s at duty
  0.25 .. 1): a full jar only fizzes, so the descent's charge needs the jars run down by the climb first.
- HALF-drained (drain 0.5): duty 0 / .25 / .5 / .75 / 1 -> v 2.0 / 1.81 / 1.6 / 1.44 / 1.31 m/s, stored 0 / 0.24 / 0.50 /
  0.72 / 0.89 mAh, gas 0 / .03 / .06 / .09 / .12 A s; at duty 1 the BELT SLIPS (T0 40 N): today the greedy limit is the
  belt letting go, not the sand. Next: WheelSand braking slip on the rear rims (do they lock before the belt slips?),
  the slip shown (belt squeal, rims skidding), and a steeper face where full brake is too much.
- WHO GIVES FIRST (s199, WheelSand.wheel dry sand, rim r 0.1 b 0.03, 30 N): braking slip i 0 / -0.1 / -0.3 / -1 / -3 /
  -10 -> DP -7.3 / -9.3 / -14.1 / -23.2 / -29.5 / -31.3 N, sinkage 2.9 -> 2.5 cm. Two locked rear rims hold ~60 N; the
  belt lets go at ~17.8 N at the rim (shove.md). So on today's cart the BELT slips long before the sand: greed costs a
  squealing belt (no brake, no charge), not a plough. Choices: keep it (the belt is the fuse: honest and playable), or a
  chain/cog drive so the rims can lock; ploughing also needs slip-sinkage (Lyasko / Ding: z grows with |i|), which this
  Wong-Reece arc lacks (sinkage even falls a little with skid).

## s200: the belt's slip measured (Downhill.roll now returns slip_s, heat_J, slipv)
- -12%, gear 6, drain 0.5, 6 s: NO regen at any duty (stored -0.15..-0.21 mAh: the drum still drives at ~1 m/s).
- -16%, gear 6: duty 0.25 = 1.44 m/s, +0.05 mAh; duty 1 = 1.16 m/s, +0.36 mAh, no slip: full brake is NOT greedy here.
- -20%, gear 10: duty 1 slips 3.1 of 6 s (max 4 cm/s, 1.1 J into the leather), stores only +0.11 mAh; duty 0.25 slips
  0.96 s too: every switch-on SNAPS the belt (the duty switching itself jerks it), i.e. the squeal comes from feathering
  fast at a high gear, not only from holding the brake. Check: is that the capstan limit at each step change of the
  motor torque (dt 2e-4, period 0.05 s)? It may be the real stick-slip, or an artefact of the instant switch.
