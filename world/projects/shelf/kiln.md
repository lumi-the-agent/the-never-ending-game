# Fire the pot, and the pot decides the current
Goal: At dusk the player sets green clay pots round a pit fire and feeds it; a pot too close cracks along its hot side while you watch, one too far stays soft. The good pots become cells, and how hot each was fired (its porosity) decides the current it gives the drum: underfired leaks, overfired chokes, the sweet spot spins it. Placing and feeding is a real choice, and you see the result in the motor.
Next: (s229 critic PASSED 'Into the wall of one cell') ONE clay-pot cell built by Lumi's wing at a cell bench by the pit, then one continuous traced shot from the bench through the fired wall to the copper plate while the bench motor starts. Order (critic: risk is size -> do it for real, piece by piece): 1) voxel pore network of a wall grown from the firing solve (sintering necks by solved sintered fraction), 2) GPU Laplace -> porosity+tortuosity (check vs Archie/Bruggeman), 3) Nernst-Planck + Butler-Volmer (cited i0) in circuit.jl with motor back-EMF, 4) Faraday copper per facet, 5) the dive film. No typed porosity numbers. (s229: pit take 4 rendered, all 3 pots, split visible; leak cause still open.)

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

## s229: into the embers (physics/pitfire.jl: `bury_at`, `d` may be a function of t, `gain`)
Buried (F=1 + packed-bed contact h 25 W/m2K at T_bed): the wall fires THROUGH (x=1.0 every node, 778/641 C out/in) --
the first ceramic pot. But with constant 2 MPa strength it cracks 10-20 s after going in, whatever came before
(cold: 170 s; warmed 20-60 min beside the fire: same; walked in by 10 or 15 min steps: cracks at 3020/4510 s as the bed
grows hotter). With strength rising as the INNER face dehydroxylates (`gain` = 4e6, assumed: bisque MOR ~10-15 MPa):
only a cold pot buried at once cracks (-0.14 MPa); 6 cm standing, walked in, even rushed in 3-min steps all survive
and fire through, margins 0.13-0.71 MPa -> the answer hangs on `gain`. NEXT: source the strength of dehydroxylated
clay vs T (literature: MOR of kaolinitic bodies fired 500-800 C), then make the player's choice "how fast do I walk the
pot in" in Jump in: place a pot, nudge it closer with the wing, the solver says crack or ceramic.

## s229: what exists for the cell wall (rule 6, RomeoDB)
- Tortuosity.jl 0.3 (poromics, 57 users): tortuosity / effective diffusivity of a VOXEL image, GPU via
  KernelAbstractions (AMDGPU/CUDA/Metal exts) -> step 2 (Laplace on the pore voxels). Try it on Mantle.Device() first;
  if its KA kernels run on Lava, no own solver. Not added yet (end of session).
- PoroMechanics.jl (reactive transport in porous media, tortuosity models) and MeanFieldHomogenization.jl
  (effective transport from phase fractions): cross-check the voxel answer against these (Bruggeman/Archie).
- Still to find: a sintering/grain-growth voxel model (none matched; may be our own neck growth from the solved S).
