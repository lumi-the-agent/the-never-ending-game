# Fly the night's charge into the plates
Goal: the evening before the dune run the player flies a kite whose line is wound on the cart's own drive drum (cart jacked up): figure-eights through the gusts pay the line out and turn the motor backwards as a dynamo, a depowered reel-in at the window's edge costs less than was gained, and the net watt-hours land in the cart's lead jars. Next morning the cart climbs the dune as far as the flying charged it. Reading gusts and timing the reel-in is the skill. (Strongest idea s247, critic: surprise 8, fun 7, real 6, toward 7.)
Next: (s252) LOOK at the hemp film (job 083929-051, pending post) and the new kite take kite_film2 (movies/kite.jl: from downwind past the kite looking back at it, Lumi parked at the reel, 540x960): preview 092615-382 -> media/kite_prev3.mp4, traced 092615-676 -> site/films/kite-on-the-line.mp4 (old film backed up as media/kite-on-the-line_s251.mp4; put it back if the new take is worse). Offline: the fast swings are real eights (1.6 s period on 10-15 m), at 5 m/s the kite falls out of the sky in 3.4 s, after reel-out to 22 m it parks at el 65 (the 'zenith climb'). Then the kite on drumwind.jl's free end, net Wh per cycle.

## s247 what works (physics/kite.jl, plugins/kite.jl, tools/kite/vsm_table.jl -> physics/data/kite_vsm.jls)
- VortexStepMethod 6.1 added to the env (only additions to the Manifest). V3 with CFD polars: CL .53@5, .89@10, 1.0@15 deg, then stall; full V3 solve ~0.2 s, the table (31 alpha x 9 beta) 2 s.
- Point-mass kite, frame from the line (up = along the line), heading psi in the tangent plane, LEI turn law psi' = g_k va u.
  LESSON: lift must be perpendicular to flow AND span (cross(yk, u)), else the kite slides and never follows its nose (crashed).
  Pilot turns through 'up' (plain difference of angles wrapped to (-pi,pi]) or the eights dive into the sand.
- Drum: motor wired straight to the jars, I = (km G w - 6.15)/R: 5 m/s wind -> T 50-130 N, 5-12 A in. At the line's
  end stops the circuit opens (otherwise the stalled motor drained 13 A).
- Plugin: 0.09 ms/frame after moving the substep loop behind a function barrier (Dict Any: was 264 ms).
- FAILS: pump() reel-in phase still generates (depowered alpha clamps at the table's 24 deg end).
- Drum at (12,-15) on shore sand; first spot (8.5,-16) put the line through the mill's sails when the wind blows north.

## Plan (the critic's scope warning: ship the plain version first, but keep the chain visible)
1. Aero: VortexStepMethod (found via RomeoDB s247; also KiteUtils/KiteModels/SymbolicAWEModels from the same group if a full tether model is needed).
2. Kite as a rigid body (PrintSim affine body later), bridle point, tether = stiff spring-damper of reeled length.
3. Wind: WIND[:ms](t, z) (the gust field grass + windmill feel) x log law ln(z/z0)/ln(zref/z0), z0 ~ 1e-3 m beach.
4. Drum: tether force x drum radius = torque on the cart's motor run as generator (windmill.jl does this already for its sails).
5. Mini game: mouse steers (differential bridle = roll), space reels in. Film: jar + drum in frame while flying.
6. Later: LEI membrane deforming (FEM shell), VSM on the deformed shape.
- s247 tried the table to 90 deg: VSM's section polars hold CL ~0.9 to 90 deg (they clamp past their data), so that is
  NOT a deep-stall model. Next: blend to a flat-plate normal force past ~25 deg (CN ~ 1.2 sin a: CL = CN cos a, CD = CN sin a,
  Hoerner), as weathervane.jl does, or polars that run to 90. Then pump() should reel in for less than it gave.
  Two functions were named kite_table: the tool's is now vsm_kite_table (physics/kite.jl's kite_table loads the file).
- s247 REEL-IN FIXED: (1) Viterna-Corrigan past the table's 24 deg (kite_clcd: CL 0 / CD 1.17 at 90 deg);
  (2) the motor wired one way runs at no-load speed in the PAY-OUT direction: reel-in needs the reversing switch (kite_step! pol = -1).
  Test: pump2() in the s247 session (Lout 35, Lin 15, pilot az 0 el 60 while reeling in).
- s247 controls: Jump in within 5 m of the drum: arrows steer, J reel out/in; 3 s idle -> autopilot. Tested live: J flips phase, right 1 s turns psi 3 -> 62 deg.
- s247 the daily scale: 150 s of pumping at 6 m/s nets 0.84 Wh = 3.0 kJ; at half to the wheel the empty 27 kg cart climbs
  ~27 m along a 15% sand slope (crr 0.06): about 11 m of dune per minute of good flying. Friends aboard cut it (mass).
  So one evening of 3-5 minutes = the dune: the numbers fit the big goal's loop without a fudge.

## s248
- Drum: cylinder built at the origin + translate!(drum); rotate! about local Y now turns it in place (was a 12 m circle).
- Line: KRod in plugins/kite.jl, 40 nodes, 7 g/m, EA 6 kN, XPBD stretch-only (rope), drag across the wind (Cd 1.1, 3 mm),
  ground contact with friction, 8 substeps x 6 iters: 0.036 ms/frame. Ends pinned to drum and bridle; DRAW ONLY so far:
  the kite's tension still comes from kite_step!'s own springy tether. Shots media/kite/rod_a.png, rod_b.png (bows in the wind).
- Seen once: the kite crashed onto the sand (z 0.3, T 0) and the autopilot kept cycling L 10->22 with it lying there.
  A fresh launch flew fine at 6-7 m/s. Add a relaunch (or a real crash state the player must fix).
- Round-3 idea (strongest, not passed: real 6, toward 8): "The kite pulls the cart: a real line on the jacked-up wheel".
- Relaunch tried (#1008) and reverted: a kite lying on the sand with the line horizontal, pulled in powered at the zenith
  aim, just DRAGS (107 N, 10.7 A out of the jars, z stays 0.3). kite_frame takes the orientation from the line alone,
  so on the ground the canopy faces the wind at 90 deg: pure drag, no lift. A real relaunch needs the kite's own
  attitude on the ground (wingtip / leading edge up, tipping about the ground contact), i.e. a rigid body, not a point.
- COUPLED (later s248): physics/kiteline.jl KLine, direct tridiagonal (Thomas) solve of the stretch constraints, 3 Newton
  passes with slack segments off, force = multiplier/h^2, stepped in every 2e-4 s kite substep; kite_step!(...; line = (F, T)).
  Offline tools/kite/rodcouple.jl: drum/kite tension 1.002 (Gauss-Seidel 20 iters gave 1.32: not converged), 120 s at 6 m/s
  0.56 Wh net (spring 0.61), sag 0.64 m on reel-in. Live: 0.94 ms median / 1.39 p95 per frame, T 256 N / 25 A on a pass,
  11-23 N and 0.3-0.4 m sag reeling in. media/kite/line_coupled.png. Allocates arrays per substep: preallocate if it matters.

## s249: relaunch (#1008), half done
- physics/kite.jl ground: the old clamp halved the sliding speed EVERY step (glue). Now Coulomb friction from the real
  normal force (KiteParams.mu_sand 0.6). Not yet copied to live/ (the worker was rendering kite-on-the-drum).
- tools/kite/ground_relaunch.jl: kite on the sand, line taut, 6 m/s. At the window centre it stays put (alpha ~90,
  CL ~0, steering only turns psi). At 70 deg azimuth it now SLIDES 3-4 m along the sand, but never lifts (zmax 0.3).
- Missing physics: ATTITUDE on the ground. An LEI relaunches by rolling onto a wingtip (steer pulls one back line):
  the canopy's normal tilts off the line toward the span -> large sideslip -> CS carries it to the window edge, where
  the flow lies along the chord, alpha drops, CL rises and it climbs the edge. Next: a roll angle in KiteState
  (on the ground only; steer drives it, it relaxes to 0 in the air), alpha/beta from the rolled frame.

## s249: the kite flown from the jacked cart (physics/cartjack.jl, idea passed: "Pull too hard and the cart walks off its jack")
- cartbody.jl's PrintSim cart (frame, hinged wheels, loose jars, Bekker sand) on ONE oak jack pad under the deck's rear
  centre, line on a 35 mm hub on the rear-left wheel; kite_step! with brake (the wheel is the drum); motor into the jars.
- 0.5 s at U 9: wheel 5.7 rad/s, +1.2..1.9 A into the jars, T 43 -> 67 N, the front settles onto the sand, the cart
  CREEPS downwind 9 mm in 0.45 s and accelerating. Nothing tuned. 12 s run queued: job 20261201-071014-449-run
  -> data/cartjack_s249.jls (does it walk off the jack?).
- Missing: the motor's reaction torque on the frame (PrintSim freezes the hinge, NOTES s249); too slow for live (0.12 s/step).
- Film take s248 (job 583) MISSED: camera behind the swing frame, kite a speck. Retake with kt_view's framing: job
  20261201-071102-464-clip -> site/films/kite-on-the-line.mp4, pending/kite-on-the-line.json. Old 921 job still writes
  kite-on-the-drum.mp4 (orphan; delete when it lands). pending/held/kite-on-the-drum.json is superseded.
- Second run with EVERY body's poses (for the film): job 20261201-071550-433-run -> data/cartjack_s249full.jls (10 s).
- Film path: movies/cartbody_still.jl now takes `sink` (cartjack starts at -0.02) and draws R.planks (the jack head).
  First raster (media/kite/cartjack_raster.png, 0.5 s run, data/cartjack_s249_half.jls) is at the OLD downhill origin:
  a barrel and Lumi's foot fill the frame. Next: origin = the kite stakes (KITE[:drum]), a jack post under the head,
  the kite canopy + line from the run's kite path, camera low beside the jack with the kite up the frame. Load the
  script inside a module (`module CS; include(...); end`): it redefines NG.
- Engine already has a POSE_BLEND / NG.POSE_MEMORY for herd action changes (seen in cartbody_still.jl); s249's
  species.jl smooth_pose is separate and covers Lumi's wings. Check whether one should fold into the other.
