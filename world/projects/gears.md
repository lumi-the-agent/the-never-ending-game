# Carve the pinion: tooth count is the dune
Goal: the player carves the cart's wooden pinion and wheel gear (tooth count, grain direction); few pinion teeth crawl up the dune, many race on the flat and stall on the slope, a tooth cut across the grain snaps under the climb's torque. One number carved by hand decides whether the friends reach the top.
Next: (s242: film retaken with fixed meshes moved by rotate!/translate! (per-frame meshes OOMed the worker); check clip also OOMed: the whole island was traced, now keep = 6 m around the bench; job 20261201-012239-777 -> site/films/gears-mesh.mp4, pending post tooth-on-tooth) (1) LOOK at the film; (2) why dt 0.4 ms goes NaN at the 2nd tooth handover; (3) gears at cart torque, onto the cart axle.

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
