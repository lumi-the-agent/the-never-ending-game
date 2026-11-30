# The jar gets its breath back
Goal: on the dune the cart slows and stops when its jars' plates starve of acid; the player can push, or wait, and after a rest the acid diffuses back and the cart creeps on. Driving gently goes further than flooring it, and how the player paces the climb (rests on the flat stretches) decides the plank it stops on. Fun because the stop is a rhythm the player learns, not a fuel gauge.
Next: (s213, idea 'Probe the stalled cart' taken: the meter is the player's diagnostic) DONE s213: jar + lugs + probe leads + knife switch by the meter (plugins/breathmeter.jl), reads only when both points touch (bm_touching, 4 mm). (1) probe tips as rigid bodies in Lumi's/player's wingtip (PrintSim joint), pressed onto contact by Raycore query, not placed; (2) JarBreath per jar in cartdrive.jl, probe = voltmeter across any two solved-circuit nodes; (3) Jump in: stall on the dune, probe each jar at rest and under load, swap the starved one; (4) traced film of the hands probing. Then contact resistance of a wet joint, galvanic table for loose world objects.

## s210 (idea passed round 2: real 7, toward 9)
physics/jarbreath.jl: 1-D Fick diffusion of H2SO4 through the porous active layer (Bruggeman D eps^1.5) and the free acid
of the half-gap; the reaction shares the current by c*solid per depth cell; EMF 2.041 + (RT/F) ln(c_eff/c0); IR drop.
Measured:
- the island's PLANTE plates (layer 5.7 um, from Downhill.jars) at 3 A: flat at 152 s, NO recovery after rest. Diffusion
  across 5.7 um takes 20 us: the pores never starve; the plate simply runs out (0.125 Ah). Breath cannot come from Plante plates.
- PASTED plates (1.5 mm paste, 33 Ah of solid at 50% use), R 0.02 ohm, 20 A, 600 s on / 600 s off:
  stop (unclip) at 600, 1800 s by the schedule, then starved at 2990 s (V 1.6 -> 0), rest 600 s, runs 200 s more,
  starved again at 3800 s with 22 of 33 Ah still in the solid. At 3 A with R 0.15 the narrow 3 mm gap's acid
  runs out at 7.7 h with 14 Ah left: the jar is acid-limited, not lead-limited -> a wider gap is a player choice.
- The rest-and-creep is not typed in anywhere: it is what Fick gives.
Film: movies/jarbreath.jl breath_film (jar by the pots, sulphate patches = solved face share, cord unclipped in rests).

## s212: the needle (physics/meter.jl)
- Moving-coil voltmeter: N=100, B=0.2 T, A=1 cm2, 1 mA full scale (2500 ohm), spring from that, J=1e-8, aluminium former 2 mohm:
  zeta 0.89, settles in 0.46 s, overshoot 0.1%. Damping is the former's eddy torque (B A)^2/R + coil back-EMF.
- With JarBreath pasted (d=1.5 mm): R_acid 0.15 ohm means >1.9 A is under the 1.75 V cut at once (20 A in s210 was another R).
  At 1.5 A: needle 1.816 -> 1.754 V over 40000 s, then cut; 10 min rest: reads 1.98-1.986 (open circuit), pull again: 1270 s more.
  On a 0-2.5 V dial the sag is ~2 deg: invisible. Needs suppressed zero.
- Suppressed zero (bucking cell 1.7 V, span 0.4 V, zeta 0.93): pull 26 -> 12 deg, rest 63 -> 64 deg, pull again 14 -> 11 deg, stop after 1270 s. Readable.
  Open question: the rest reading is open-circuit (no I*R drop), so the big jump is the load coming off; the slow creep (63->64) is the breath. On film, show the creep.
