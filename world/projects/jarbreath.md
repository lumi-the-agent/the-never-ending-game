# The jar gets its breath back
Goal: on the dune the cart slows and stops when its jars' plates starve of acid; the player can push, or wait, and after a rest the acid diffuses back and the cart creeps on. Driving gently goes further than flooring it, and how the player paces the climb (rests on the flat stretches) decides the plank it stops on. Fun because the stop is a rhythm the player learns, not a fuel gauge.
Next: (1) paste the plates (litharge from lead burnt in the fire + acid = Faure's paste on a cast grid): only pasted plates have pores deep enough to starve; (2) couple JarBreath.step! into cartdrive.jl's jar step instead of Plante.discharge!'s fixed voltage; (3) Pitzer activity for H2SO4 instead of c/c0.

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
