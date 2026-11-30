# Put the cart's motor together and it turns
Goal: at the workshop bench the player builds the cart's motor from loose parts (iron yoke, two wound field coils, armature, split copper commutator, carbon brushes), seats each by hand and wires it to the jars; built right it turns, a brush seated off sparks and runs weak, a reversed coil hums and stalls, too few turns spin with no torque. Fun because the motor is a puzzle the physics checks, and the best build is the one that climbs the dune.
Next: (s215 DONE step 1: Motor2D.Part + Geo(parts=...) + bench_parts(g; flip_top, leave_out); filings over any build: Filings.record.) (2) the rotor as parts too (drum, armature sides) and the commutator by brush-segment contact geometry, currents from physics/circuit.jl; then a torque-vs-angle run of a build -> does it start from rest, which way. (3) PrintSim armature on a jointed shaft driven by that torque. (4) bench in Jump in: the player places parts. (5) traced film: bad build failing AND good build spinning.

## s214: passed the idea critic round 3 (surprise 8, fun 8, real 8, toward 9)
Critic's risk: commutator as angle table, 'any layout' only one yoke on a fixed grid, wings only standing in. First session must show a bad build really failing as well as a good one turning.
Existing: physics/em.jl (charge-model magnets, 3D, any mesh), physics/motor2d.jl (s172 winch; Ferrite in world/tools/magnet2d env), physics/filings.jl, shelf/fieldcoil.md.

## s215: the layout is parts now
physics/motor2d.jl: Part(name, poly, mat :iron/:copper/:magnet, NI, Br, dir), material() reads g.parts (last part wins), copper part k's NI spread over its own cells (cellJ). bench_parts(g) rebuilds the s179 arch-yoke layout: SAME torque as the built-in branch (24.366 mNm, Bfe 1.757 T, theta 90, NI 80, NIf 300, n 200, Newton).
Drive torque mNm at theta 30/90/150 deg: good 2.20/24.37/2.20; top coil backwards -1.61/0.00/1.61 (the field turns sideways: stalls at 90, pulls opposite ways either side); top pole piece left out -0.16/8.12/1.94; arch top bar left out -0.29/4.22/-0.29.
Filings: physics/data/filings-s215-good.jls, -backwards.jls (Filings.record, 8 taps, 8 s total); movies/filings.jl filings_pair_still/clip draws both builds side by side from their parts.
