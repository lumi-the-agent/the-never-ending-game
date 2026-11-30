# The jar gets its breath back
Goal: on the dune the cart slows and stops when its jars' plates starve of acid; the player can push, or wait, and after a rest the acid diffuses back and the cart creeps on. Driving gently goes further than flooring it, and how the player paces the climb (rests on the flat stretches) decides the plank it stops on. Fun because the stop is a rhythm the player learns, not a fuel gauge.
Next: (s214 post critic redo: probes balance on their points unheld, leads arch stiff (fix: catenary or PrintSim rod for the leads, probes lying on the lugs or held), stray cord on sand, brown acid, plain box/faceted dial in the old png.) (s214: the red probe now really lifts: Lumi's hand cycle bm_hand_lift raises it 3 cm every 14 s, bm_touching measures it, needle drops to the stop (sandbox: touch=false, tip +2.7 cm, theta -0.05); dial numbered 1.7-2.1 V + 'V' as seven-segment meshes; film job 20261130-012237-217-clip -> site/films/probe-the-jar.mp4 (movies/probe.jl)) (1) if the film is good, swap it into the probe-the-jar post and drop the miss note; (2) the hand from Lumi's actual wingtip pose (PrintSim joint), not a timer; (3) JarBreath per jar in cartdrive.jl, probe across any two circuit nodes; (4) Jump in: player holds the probes on a stalled cart.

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
