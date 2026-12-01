# One carved gear, both halves of the day
Goal: the player carves the wooden gear pair between the cart's kite drum and its motor; the tooth ratio trades the evening (a high ratio beats the jars' voltage and charges, a low one spins the motor too slowly to charge anything) against the morning (the same ratio crawls up the dune or stalls), and the teeth mesh, bind and chatter only by contact, so a bad carve shows.
Next: (s253) chosen idea 'Carve the pinion in my own wing' (plan below), step 1 first: the PrintSim sawtooth (both gears lose 50-90 % in one 5 ms sample). Cleared: my guard (r3), too few Newton iterations (r9, 32 is worse). Neither STEP_BOUND_ON nor CCD_BOUND_ON off alone helps (r12): next both off, then replay the drop step with per-iteration logs (NOTES s253); bar: wd monotonic under constant pull, then E_jar > 0.

## s251 (idea passed round 2: real 7, toward 8, like 4)
physics/geargen.jl: the gear pair as the kite drum's generator. Drum gear driven by T = T0 (1 - v/U)^2 * r_drum (traction
phase, T0 10 N, U 3 m/s, r .035); pinion loaded by a generator into the jar: I = max(0,(k w - Vb)/R), k .02, Vb 2, R .5.
Test 0.01 s (N1 10, N2 30): ratio 2.67 already (expected 3), 350 ms/step incl. compile.

## s211 (idea passed after 3 rounds: real 6, toward 8)
physics/gears.jl: involute spur gears (20 deg, ISO 53 rack), extruded, PrintSim affine bodies on hinges, IPC contact, no ratio.
- Free (wheel out of reach): pinion 19.7 rad in 0.1 s at 0.5 N m: drive OK.
- Meshed (backlash 0.3 or 2 mm, mu 0 or 0.4): pinion turns 0.07-0.10 rad, wheel 0.02-0.04 (ratio ~2.7 in the first
  12 ms), then FROZEN: island_energy base = Inf (a real penetration, contact not in the set), accepted 0.
- Run saved physics/data/gears-s211.jls; movies/gears.jl gears_still (oak pair on a plank at the cove (8.3,-15.4),
  raster media/s211-gears-raster2.png). Fan-triangulated caps shade in star streaks: give the caps a ring triangulation.
- Post pending/gears-caught.json (job 20261129-230101-500-clip, site/img/gears-caught.png).
- FREEZE DECODED: s.energy idx 39 = pinion point 10 (bottom rim, z = -w/2) vs wheel side triangle 2091 (top layer):
  equal widths put the pinion's rim vertices exactly in the wheel's cap plane, gap sign ambiguous -> Inf. With
  w2 = 1.3w no Inf, but NaN from the first contact step on (th1 0.038 at 1 ms, then NaN). Not solved yet.

## s238 (idea passed after 3 rounds as 'Swap the pinion before the dune': real 6, toward 8)
- hillrun.jl: HR_SPUR 120, HR_PINIONS (8,12,16), module 1.3 mm, gears drawn (involute profile copied from physics/gears.jl into
  module HRGears) outboard of the camera-side rear wheel, iron motor behind the pinion; they turn by the ratio (kinematic).
- Copper heats: R(T) for armature + field, I^2R in, 0.6 W/K out. A 16 t stall warms the armature 3.6 K in 14 s.
- Measured at soc 0.75, 14 s W: 8 t 4.46 m / 12 t 1.69 m / 16 t 0 m (12.2 A). P swaps (brakes first; ~1 s to stop the roll-back).
- Film job 20261130-214131-169-clip (movies/hillfilm.jl pinion_film) -> pending/pinion-swap.json.

## s241 (idea passed round 2 as 'Teeth that carry the cart up the dune': real 7, toward 8)
- The s211 freeze was step size/load: gear_pair(dt=4e-4, torque .05, load .06, backlash 1 mm) meshes, ratio ~2, NaN at 0.078 s
  (pinion 0.52 rad: the next tooth pair coming in). dt=2e-4: 0.16 s clean, pinion 1.02 rad, wheel -0.503, ratio 1.9995. 150 ms/step.
- Run saved physics/data/gears-s241.jls; movies/gears.jl gears_shot/gears_film plays it (poses blended, 15 poses per film s = 15x slow).

## s253: idea chosen 'Carve the pinion in my own wing' (critic round 3: surprise 8, fun 7, real 6, toward 8; strongest)
Plan, each step playable/measurable on its own:
1. PrintSim spin loss at closing teeth (NOTES s253 MECHANISM): drum speed monotonic under constant pull (N15 dt 1e-4 0.8 s),
   E_jar > 0. Without it a carved pinion would jam or stall for the WRONG reason (the critic's main risk).
2. Oak blank = 3D SDF volume (grain axis stored); a knife stroke subtracts the blade's swept volume, easier along the grain
   (measure, don't type: oak's cutting force along vs across grain from the literature, not one made-up ratio); chips that
   split along the grain become small bodies.
   Mesh: Meshing.jl (isosurface, KA/GPU per its docs) or MarchingCubes.jl (RomeoDB s253); decimate before IPC (fragile!).
3. Lumi's wing holds the knife (IK on the stroke) at a bench by the cart.
4. The carved pinion on the kite drum: a fat tooth locks the pair under the kite's torque -> line tension spike -> slack ->
   kite falls. One film: carving, then the kite dropping because of one tooth.
