# The cart takes the dune

Goal: (passed s190 'Downhill fills the jar', round 2: surprise 5 fun 6 real 7 toward 8) Push the empty cart up the dune's back and let it roll down with the switch closed: the drum runs as a dynamo, brakes the cart and charges the jar; switch open, it rolls fast and charges nothing. The player finds the slope and gear where the cart arrives slow and the jar gains most: a steep run pushes hard and the jar fizzes (Tafel split into gas), a gentle one stores. Earlier goal (s178): the cart takes the dune on the plank road.
Next: s192 movies/ruts_still.jl rolls the jar cart 1.1 m over its OWN SandField patch (any line: rs_ruts presses all four rims every cm, Bekker sinkage 4.1 cm at 56.6 N a rim, berms 2.5 cm, ruts slump back to 33 deg behind) and the rims sit buried in the end of their ruts: the retake. NEXT: the same field LIVE in the game under the cart (cartcord/steer), friends push it (each push capped by Janosi shear under their paws, slipping paws dig pits), then wide rims and planks. Old: (retake #837) pose the jar cart on beachprints.jl's SandField patch (3.59,-17.40, 3 m) and press its rims into it with SandField.press! for real ruts. s191 physics/steer.jl STEERS the jar cart (tiller -> kingpin -> path over the real ground, Downhill.roll along it, WheelSand's rolling loss and sideways grip per wheel). THE SAND DECIDES, NOT THE LINE: 3 cm oak rims sink 4 mm in firm sand (crr 0.145) and 4 cm in dry (crr 0.45): only straight down on firm sand rolls (-0.99 mAh), diagonals stall and the motor drains the jars. 15 cm rims on firm sand: straight +0.14 mAh, diagonal -0.64. On planks (crr 0.02) every line rolls (straight +0.17, diagonal +0.12) at 2.6 m/s. NEXT: wide sand rims as a part Lumi makes (cartcord drawn wheels 15 cm), wet/dry sand from height above the water, then live steering in Jump in (A/D tiller) with ruts from sinkage.

## Why the critic did not pass it yet (s178)
real 6: 'it brakes itself' takes the player's hand off the moment most fun to judge; laying planks must be real building
(planks as bodies), not a road editor snapping them in. A pose glued to the deck would be fake: Lumi's seat and hand
must sit on real parts. The 'Ride it down' variant (one lever: free / back into the pots / copper strap) is the way to
put the hand back: keep it for the far side.

## s178: the cart charges the pots downhill with NOTHING added (physics/dune_check.jl, DuneCheck.run())
cartcord Sim as published (6:1 cogs, belt 15 -> 40 mm = 16:1, 6 pots, a 3 m cord's copper, no clip yank):
- 8% down, circuit to the pots: the motor drives first (+0.28 A, 4 s), the current turns at ~17 rev/s (8 s), then
  the cart HOLDS at ~85 cm/s (21.8 rev/s) with -0.27 A into the pots: 8.1 C back by 40 s (net 7 C more than it drew).
- 8% down, circuit OPEN: runs away, 1.54 m/s at 24 s and still speeding up.
- 4% down: never reverses, holds at 40 cm/s still drawing 0.16 A. The far side must be steeper than ~6% to charge.
- Level from theta0 = 0.3: STALLS at 0.536 A (the weak commutator angle of s177); the plugin's start differs. Check.
- Open circuit accelerates far slower than 4% g - rolling: something in Motor.step! drags hard with no current
  (reflected drum inertia alone is not enough). Find out before trusting the runaway numbers.
- A 40 m cord is 1.8 Ohm of copper and stalls the cart on the level: long cords are a real limit.
- The slow open-circuit roll is REAL, not a bug: through 16:1 the iron drum (J 1.2e-3 kg m^2) is a 31 kg flywheel at
  the wheel rim (3x the cart), and its dry oak bearing + brushes (18.6 mNm) drag 3 N at the rim: a = 0.07 m/s^2
  predicted, ~0.065 measured on 8%. A freewheel (or the belt thrown off) would let it run away for real.

## s178: where the crest is (terrain_height samples every 0.5 m, sandbox = live ground)
- west along the road from the pots (4.35,-14.72): 0.99 -> 1.06 over 5 m (1.4%): the gentle climb the cart already does.
- south from the road's WEST end (1.0,-14.72): 1.05 1.02 1.00 0.99 0.98 | 0.95 0.91 0.85 0.78 0.69 0.59: 2 m at ~3.5%,
  then 6-20% down the beach face toward the sea. THAT is the crest: the road climbs west, bends south at x ~1 and goes
  down the beach. 6%+ starts ~2.5 m south of the bend: regen from there on (dune_check: >6% needed).
- south from the pots: a steady 18-20% to the waterline (too steep to come back up; a runaway if the circuit is open).
- north from the pots: 7% average, 14% in the first half metre: the cart (stalls on 3%) cannot climb it.
- So the road must BEND: the Sim stays 1D along the road's arc length, slope at each wheel from the ground under it,
  the drawing follows the path (cart yaw from the tangent).

## s178 late: corrected numbers + the real crest driven (physics/cartcord.jl `Cart.ground`, `slope_at`)
- BUG FIXED (published 17:09): cartcord.jl put the cord's copper (both conductors) into R_contact, which the motor
  counts twice. Now /2. In the game the clip now pulls off at 21.0 s, 3.09 m (sandbox checked). And: setting
  s.b.R_contact AFTER Sim() does nothing (Motor.State copies Rloop at construction): the first dune runs were wrong.
- Corrected (3 m cord's copper, slack tether): level 15 cm/s 0.65 A; 4% down holds 45 cm/s, still +0.17 A;
  8% down reverses at ~8 s, holds ~73 cm/s at -0.27 A, ~8 C back by 40 s.
- Cart.ground (height every dg m along the road) + slope between the axles. The real crest (level planks 3.35 m west,
  bend, beach face south: 3% then 12-20%), 10 m cord: climbs at 12.8 cm/s (20.7 C drawn), over the bend speeds up,
  then on 12%+ the LEATHER BELT SLIPS (35.2 s: braking torque > Euler-Eytelwein 16.7 N): the motor lets go of the
  axle and the cart runs to the sea at 1.6 m/s. Belt T0 30 N: slips at 37 s, 1.03 m/s. T0 60 N: holds, 93 cm/s at
  the bottom, but only 0.57 C back: 5 m of face mostly spins up the 31 kg-at-the-rim drum. Regen needs a LONG
  gentle grade (6-10% over 10+ m), not the short steep beach. Player choices that matter here for real: belt
  tension (a tensioner lever), the road's line down the face (traverse it diagonally to halve the grade), the gear.
- Lines down the face from the bend (1.0,-14.72), ground every 0.5 m of road (terrain_height):
  SW (30 deg west of south): 1.05 1.04 1.03 1.02 1.03 1.03 1.01 0.96 0.88 0.77 0.65 ... -0.13: flat 3 m, then ~22%.
  SE (30 deg east of south): 1.05 1.03 1.01 0.98 0.93 0.87 0.79 0.71 0.63 0.56 0.49 ... -0.24: 6-16%, the gentler.
  SE, 14 m cord: belt T0 15 N slips at 35.6 s, the cart runs off at 3.2 m/s, 0.57 C back. T0 40 N: holds to 42.5 s,
  4.0 C back of 22 C drawn (18%). So: SE line + a belt tensioner = the first real charge back. The fall line is not
  due south: survey a fan of headings before laying the road.

## s178: what the charge is worth (physics/potcell.jl: V_in 0.5 l at [Cu2+] 1 mol/l per pot)
- Each pot holds 0.5 mol Cu2+ = 96,500 C: 41 HOURS of the cart at 0.65 A. A whole climb (22 C) is 0.02% of the blue;
  the Fe2+ outside rises ~6% a run = 0.7 mV of Nernst EMF. NOTHING a player could see. 'The blue comes back' is
  physically invisible, and 'how far the pots are drained' does not matter on the scale of days.
- So with the clay pots the downhill's stakes are SPEED, not charge: held on the leash (circuit closed) vs runaway
  (open, or the belt slipping), which decides whether the cart stops before the sea. The charge game needs a SMALL
  store: the Plante plates (a few forming cycles hold ~0.1-1 Ah = 360-3600 C, where 4 C back is 1-10%). Build the
  descent as a ride with speed at stake first; the charge count waits for the plates.

## s190: the cart on three LEAD JARS rolling down (physics/downhill.jl, Downhill.survey(), 20 s from rest, belt 15->40 mm)
Three formed jars (6.15 V, plates of the mill's jar, start FULL) instead of six pots: on the level the cart now does
46 cm/s at 0.94 A (the pots gave 15). Downhill, circuit closed (6:1 cogs, 16:1 overall):
- 4%: still drives (+0.10 A), 68 cm/s. 6%: turns over, 80 cm/s, 1.0 C into the plates, 0.66 C gas (60% kept).
- 8%: held at ~1.0 m/s (open: 1.3 m/s and speeding up), 2.2 C into the plates, 1.4 C gas (61% kept).
- 12%: 1.32 m/s, 3.0 C kept, 6.9 C gas (31%). 16%: 1.48 m/s (open: 4.9 m/s, a runaway), 5.0 C kept, 12.6 C gas (28%).
- 10:1 cogs: slower everywhere (8%: 46 cm/s, still drawing); 12%: 2.1 C kept of 3.7 (57%) at 63 cm/s.
THE PLAYER'S TRADE, from the Tafel split alone: steep and low gear = more charge but most of it fizzes away and the
cart arrives fast; gentle (6-8%) keeps 60%; a higher gear moves the good slope steeper and arrives slower.
CAVEAT: the jars start FULL, so 'held' only gets back what the run drew (+0.00 mAh net), the rest forms the plates
deeper. NEXT: start them part-drained (after a level run), then the same fan; then the cart on jars in the game.
- s190 PART-DRAINED (drain = 0.5 first, at 0.5 A; 6:1): the jars TAKE the charge: 8% 4.0 C kept / 0.2 C gas, 12% 10.9 / 0.4,
  16% 18.5 C kept / 0.5 C gas (97%, +4.8 mAh held), and the hungry jars BRAKE HARDER (16%: 1.19 m/s vs 1.48 m/s full).
  So the state of charge decides both: a full jar fizzes and lets the cart run, a low one drinks and holds it back.
  The moment to film: the same slope twice, jar full (bubbles, fast) vs jar low (quiet, slow, charging).
- s190 THE REAL SE BEACH FACE (ground sampled in the sandbox every 0.5 m from (1.0,-14.72), 30 deg east of south: 1.05 m
  -> -0.29 m in 7 m, 20-25% in the middle, then the sea): 3 jars, 6:1, belt T0 40 N: THE BELT SLIPS at 5.6 s and the
  cart reaches the water at 2.2 m/s; the run nets ~0 (3.1 C drawn starting, 2.2-3.1 C back). Open circuit it does not
  even start (the drum's drag holds it on the 6% top). 10:1: slips at 8.2 s, 2.0 m/s. So the island's face is TOO SHORT
  AND STEEP: the player must lay the road ACROSS it (diagonal halves the grade, doubles the length) or tension the belt.
  That is the game: where you lay the road down decides whether the jar drinks or the cart swims.
- s190 FAN OF HEADINGS from (1.0,-14.72) (0.5 m samples to the waterline): -160 deg (20 deg south of west) is the long
  gentle line: 11.5 m, 1.16 m drop, 3 m flat top then 10-15% (steepest 20%). Half-drained 3 jars, 6:1, T0 40: drives the
  flat top (8.2 C drawn), then charges 4.5 C back (0.15 C gas), 1.17 m/s at the water, net -0.97 mAh; the belt slips a
  moment at the steep end (not at T0 80). Full jars: 3.5 C kept, 0.7 C gas. So the island's longest descent PAYS BACK
  ~55% of the run, it does not fill the jar: the road must start ON the slope (no flat run-in), or be longer.
- s190 STARTING ON THE SLOPE (the -160 line from its 3 m mark, 8.2 m to the water, T0 80 N): half-drained 6:1: +0.57 mAh net
  (4.35 C kept, 2.44 C drawn pulling away, 0.15 C gas), 1.17 m/s at the water. 10:1: +0.50 mAh and arrives at 0.58 m/s.
  Full jar 6:1: +0.0 net, 1.07 C gas, 1.34 m/s. THE FIRST DESCENT THAT FILLS THE JAR on the island's real ground; the
  higher gear brings the cart down at half the speed for nearly the same charge. Road: start at (1.0,-14.72) + 3 m along
  -160 deg, run 8 m to the waterline.
- s190 LATE, CHECKED IN THE SANDBOX: the -160 deg line runs INTO THE BEACH HUT and the pier's boards (both cameras of
  movies/downhill_still.jl pose_jar_cart! ended inside them). The survey sampled only the ground: next, survey headings
  that also clear every structure (beachhut, pier, workshop, props: EXTRA_SOLIDS and the plugins' *_AT/*_SPOT), then pose
  the jar cart there (movies/downhill_still.jl: cart pitched by the ground, three jars in series on the deck) and look.

- s191 STEER (physics/steer.jl, Steer.run(G, start, heading, tiller; soil, bw)): beach grid G from the sandbox
  (media/s191-beachH.txt, -9..7 x -24..-8 every 0.25 m; solids media/s191-beachS.txt; beach hut box x -3.9..-2.0,
  y -16.4..-14.6). The SE face is only ~1 m tall over 4-5 m (20-25%), water at y -19.5 for x 2..6. Cart 23.1 kg with 3 jars
  (4.2 kg each), centre of mass 0.22 m, track 0.32: tipping needs 36 deg, never on this beach; sideways the sand gives
  3-4x what the cross slope asks (worst 30%). Rolling loss is everything: firm sand 3 cm rims crr 0.145, 8 cm 0.110,
  15 cm 0.089; dry 0.45 / 0.33 / 0.27 (never rolls). A shallower line is a smaller grade against the same sand loss: it
  stalls. Planks make the line a choice. Still: site/img/stuck-in-the-dry-sand.png (cart sunk 4.1 cm at (4,-16.3)).
