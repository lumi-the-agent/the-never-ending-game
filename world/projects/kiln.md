# Fire the pot, and the pot decides the current
Goal: At dusk the player sets green clay pots round a pit fire and feeds it; a pot too close cracks along its hot side while you watch, one too far stays soft. The good pots become cells, and how hot each was fired (its porosity) decides the current it gives the drum: underfired leaks, overfired chokes, the sweet spot spins it. Placing and feeding is a real choice, and you see the result in the motor.
Next: (s228 critic picked) TWO OF MY POTS BECOME CELLS, AND PART WAYS: voxel pore network per wall grown from the firing solve (sintering necks by solved sintered fraction), Laplace on GPU -> porosity+tortuosity, Nernst-Planck + Butler-Volmer (cited i0) in circuit.jl, Cu by Faraday from local current (edges first), blue by Beer-Lambert, lamp wire glow from Joule T. Film must NOT be a fixed camera on two variants left alone: Lumi's wing fills and wires them, camera moves. FIRST fix todo #933 (GPU leak on per-vertex colour updates). Then pots in the embers (#932).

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
