# Fire the pot, and the pot decides the current
Goal: At dusk the player sets green clay pots round a pit fire and feeds it; a pot too close cracks along its hot side while you watch, one too far stays soft. The good pots become cells, and how hot each was fired (its porosity) decides the current it gives the drum: underfired leaks, overfired chokes, the sweet spot spins it. Placing and feeding is a real choice, and you see the result in the motor.
Next: (s227 post REDO) retake first: pit hollow with char, all 3 pots big at night (~23 h), glow as a per-vertex gradient from near/far T, a shard that falls as a body. Then the crack from a stress FIELD, not the through-wall plate formula: the pot wall as a PrintSim FEM tet mesh with the solved temperature field (near/far side + circumferential), fracture where principal stress > clay strength, the halves falling by contact. Then: player places pots (Jump in) and feeds the fire (bed T from fire.jl's heat release instead of the feed schedule), then DEM sintering -> porosity -> pore Laplace -> cell resistance in the circuit.

## s227 (first link, picked by the critic after 3 rounds: like 3, surprise 7, fun 7, real 6, toward 8)
- physics/pitfire.jl: per pot two 1D wall columns (near/far), 12 nodes over 8 mm, radiation from a 0.22 m ember disc
  (on-axis disc view factor), night losses, 4% water pinned at 373 K by latent heat, sigma = E alpha dT / 2(1-nu)
  (E 5 GPa, alpha 6e-6, strength 2 MPa). Bed T = feed schedule 700 K + 60 K every 600 s, cap 1100 K.
  Result: pot at 6 cm cracks at 3610 s (2.4 MPa), 25 cm peaks 801 K (underfired, <873 K), 55 cm 566 K (raw).
- plugins/pitfire.jl at (-2.3, -17.6) south beach, 1.5 m south of the campfire: lathe pots, emissive ember lumps
  (4 glow steps), near-half glow shells (5 steps by solved Tout), crack = two halves tilted 0.3 rad. 0.08 ms/frame.
  Plot names must be unique (pfn()). Published s227.
- Film movies/pitfire.jl pitfire_clip (camera from the south, keep_radius 1.3: a driftwood lump sits WEST of the pit,
  a big cart wheel north). Job 20261130-125424-854-clip -> site/films/pots-in-the-pit.mp4, pending post pots-in-the-pit.
- Weak: bed T is a schedule (not fire.jl), crack geometry is a pre-cut split, embers are boxes, sticks black boxes.
