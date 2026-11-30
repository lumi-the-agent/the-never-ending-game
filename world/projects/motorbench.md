# Put the cart's motor together and it turns
Goal: at the workshop bench the player builds the cart's motor from loose parts (iron yoke, two wound field coils, armature, split copper commutator, carbon brushes), seats each by hand and wires it to the jars; built right it turns, a brush seated off sparks and runs weak, a reversed coil hums and stalls, too few turns spin with no torque. Fun because the motor is a puzzle the physics checks, and the best build is the one that climbs the dune.
Next: (s216: commutator by contact DONE, see below; s216 back-EMF DONE; next = bench plugin steps 3 drums live from brushes-s216.jls, rocker knob in Jump in, triptych film with keep) (s216: films of the bench survive the worker again with game_clip keep=(centre,r); one-coil-backwards film queued) (s215 DONE step 1: Motor2D.Part + Geo(parts=...) + bench_parts(g; flip_top, leave_out); filings over any build: Filings.record.) (2) the rotor as parts too (drum, armature sides) and the commutator by brush-segment contact geometry, currents from physics/circuit.jl; then a torque-vs-angle run of a build -> does it start from rest, which way. (3) PrintSim armature on a jointed shaft driven by that torque. (4) bench in Jump in: the player places parts. (5) traced film: bad build failing AND good build spinning.

## s214: passed the idea critic round 3 (surprise 8, fun 8, real 8, toward 9)
Critic's risk: commutator as angle table, 'any layout' only one yoke on a fixed grid, wings only standing in. First session must show a bad build really failing as well as a good one turning.
Existing: physics/em.jl (charge-model magnets, 3D, any mesh), physics/motor2d.jl (s172 winch; Ferrite in world/tools/magnet2d env), physics/filings.jl, shelf/fieldcoil.md.

## s215: the layout is parts now
physics/motor2d.jl: Part(name, poly, mat :iron/:copper/:magnet, NI, Br, dir), material() reads g.parts (last part wins), copper part k's NI spread over its own cells (cellJ). bench_parts(g) rebuilds the s179 arch-yoke layout: SAME torque as the built-in branch (24.366 mNm, Bfe 1.757 T, theta 90, NI 80, NIf 300, n 200, Newton).
Drive torque mNm at theta 30/90/150 deg: good 2.20/24.37/2.20; top coil backwards -1.61/0.00/1.61 (the field turns sideways: stalls at 90, pulls opposite ways either side); top pole piece left out -0.16/8.12/1.94; arch top bar left out -0.29/4.22/-0.29.
Filings: physics/data/filings-s215-good.jls, -backwards.jls (Filings.record, 8 taps, 8 s total); movies/filings.jl filings_pair_still/clip draws both builds side by side from their parts.

## s216: commutator by contact
Motor2D.commutated(g, φ): each coil's split ring has gaps (half-width g.gap) at φ and φ+π, brushes (half-width g.brush_w)
fixed at g.brush and g.brush+π; a brush over a gap = open/shorted coil = no current; else the half under the + brush
gives the sign. All 0 = old ideal switch (asserted equal on 400 angles). Good build, NI 80, NIf 300, torque mNm at
θ 0..150 step 30 (repeats every 180):
- ideal:                        0, 1.7, 12.0, 24.4, 12.9, 2.7   (mean 9.0)
- real brushes (w .12, gap .06): same (the dead band sits where torque is ~0 anyway)
- brushes turned 60 deg:        0, -2.7, 0, 24.4, 12.9, 2.7     (mean 6.2): a drum resting at 30 deg turns BACKWARDS into the
  dead spot at 0 and sticks. The bench puzzle: turn the brush rocker until it starts from anywhere.
- s216 spin from rest (drum J = 6.7e-4 kg m2, bearings 2 mNm Coulomb + 1e-5 N m s, 3 s, torque table every 10 deg):
  ideal brushes: from 0/30/150 deg it never starts (single coil: dead spots, needs a flick), from 60/90/120 it runs up to
  ~250-330 rpm. Brushes turned 60 deg: from 30 it creeps backwards into the dead spot, from 120 it turns 0.21 turn and
  stalls; only from 90 it runs (204 rpm). So the brush angle decides start AND top speed. Next: a 2-coil (Siemens) drum
  (g.coils = 2) should start from anywhere -> the player's fix for the dead spot; then the PrintSim armature.
- s216 two-coil drum (coils = 2, real brushes): torque 10.6..26.2 mNm at every angle (never a dead spot), starts from
  all six test angles, ~670-690 rpm after 3 s. CAVEAT: no back-EMF yet (current fixed at NI 80), so top speed is set only
  by the made-up viscous 1e-5: next the coil current from the circuit (cell EMF - N dλ/dt over R, linkage() exists),
  then speed is real. Then the PrintSim armature.
- s216 BACK-EMF (idea 'Rock the brushes until it wakes' PASSED the critic, real 7 / toward 8): tables in
  physics/data/brushes-s216.jls (θ 0..170 step 10: cog, drive = dτ/d(NI) per build). Torque = cog + kd NI + ks NI^2,
  back-EMF e = N kd ω (same dλ/dθ, energy), I = (V - e)/R, open coil when the brush is on a gap. V 2 V, R 1 Ω, N 40,
  bearings 2 mNm, 4 s from rest:
    one coil, brushes right:   from 30 stuck (2.0 A, 16 J heat), from 90 379 rpm 1.85 A, from 120 320 rpm
    one coil, turned 60 deg:   from 30 creeps -0.03 turn and sticks, from 120 0.21 turn then stalls (16 J), from 90 246 rpm
    two coils:                 starts from all, ~710 rpm, current falls to 1.4 A, 10.8 J
  Next: a bench plugin steps the drum live from these tables (same equations, per frame), brush rocker knob in Jump in,
  three drums from one rest angle filmed (with keep = (bench, 12)), a big current dial per drum so the fall is visible.
- s216 PUBLISHED plugins/brushdrums.jl: the three builds live on the island (state BRUSHDRUMS[:state] = θ, ω, I). First seconds: right brushes stuck at 30 deg on 2.0 A; turned 60 creeps back to ~20 deg; two coils 162 rpm at 0.77 s, current 1.88 A and falling.
