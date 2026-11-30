# Carve the pinion: tooth count is the dune
Goal: the player carves the cart's wooden pinion and wheel gear (tooth count, grain direction); few pinion teeth crawl up the dune, many race on the flat and stall on the slope, a tooth cut across the grain snaps under the climb's torque. One number carved by hand decides whether the friends reach the top.
Next: (1) the NaN: with the wheel 1.3x wider (w2) the freeze is gone but the first contact gives NaN in the energy (mu 0 and 0.4, dt 1e-3 and 5e-4): print per-step island_energy/q of steps 1-20, find which point's barrier gets a NaN (a vertex exactly ON an edge? Float32 gap at 1e-6 m scale?); also try w2 = w but pinion shifted 0.5 mm in z; (2) gate: ratio = N2/N1 within 1 %, backlash on reversal, < 33 ms/step (now 90-140 ms at 2 bodies); (3) tooth root stress by PrintSim FEM; (4) gears on cartbody.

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
