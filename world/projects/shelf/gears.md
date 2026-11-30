# Carve the pinion: tooth count is the dune
Goal: the player carves the cart's wooden pinion and wheel gear (tooth count, grain direction); few pinion teeth crawl up the dune, many race on the flat and stall on the slope, a tooth cut across the grain snaps under the climb's torque. One number carved by hand decides whether the friends reach the top.
Next: (s238 the choice is LIVE in hillrun.jl by ratio: P swaps 8/12/16 t on a 120 t spur, 16 stalls, 8 climbs) make the ratio come from contact: (1) the NaN at first contact with w2 = 1.3w (print per-step energy, steps 1-20); (2) gate ratio within 1 %, < 33 ms; (3) swap the cart's kinematic 120/N for the solved mesh; (4) Lumi's wing lifts the pinion off a peg on screen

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
