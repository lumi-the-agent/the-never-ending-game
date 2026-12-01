# Fly the night's charge into the plates
Goal: the evening before the dune run the player flies a kite whose line is wound on the cart's own drive drum (cart jacked up): figure-eights through the gusts pay the line out and turn the motor backwards as a dynamo, a depowered reel-in at the window's edge costs less than was gained, and the net watt-hours land in the cart's lead jars. Next morning the cart climbs the dune as far as the flying charged it. Reading gusts and timing the reel-in is the skill. (Strongest idea s247, critic: surprise 8, fun 7, real 6, toward 7.)
Next: (s248: line COUPLED + PUBLISHED: physics/kiteline.jl, its pull flies the kite and turns the drum) let it lie on the real terrain (per-bead ground, now a flat plane at the drum's foot) and show it slack on the sand in a shot; then the s248 passed idea: jack the cart, tie the line round its own wheel hub, gears by contact in PrintSim; then the morning dune run spends what the kite stored.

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
