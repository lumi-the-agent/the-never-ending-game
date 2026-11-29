# Copper grows where the current crowds
Goal: The player builds the clay-pot cell (copper sulfate inside a fired pot, iron in brine outside) and hangs anything in the blue as its copper side: a shell, a key, the commutator blank. While the cell drives the bench motor, copper builds up on it, thickest on edges and points, and the blue pales: the jar is the battery and its own fuel gauge, and every object comes out different because its shape decides where the copper goes. (Idea passed s202, round 2: like 3, surprise 7, fun 6, real 7, toward 9. Critic's warning: the thickness map must be VISIBLY uneven, never a colour shift on a fixed-camera device.)
Next: (0) s203: ONE scallop (physics/scallop.jl, solved: rim 35 um, ear tips 47, cup hollow 13, dome 18 after 8 h; ribs unresolved at 2 mm). Retake stills movies/scallop_jar_still.jl: media/s203/scallop-jar-a.png (by the pots: shade, ink-dark blue, blown lamp), -b (beach 17.4 h: jar + sea read, but the shell is a dark silhouette: copper's red is absorbed by the blue), -c (thinner blue 4/1.1/0.3, shell 3.4 cm toward the front glass, no lamp). If the copper still doesn't read inside the liquid: lift the shell OUT on its wire above the blue (dripping, after the night), copper on blue. Then a time-lapse film. (1) LOOK at media/s202/plating-a.png (job 20261129-141355-475, movies/plating_still.jl): the four finishes by thickness readable? the shell in its place by the pots? retake the camera if not; post it. (2) Cu2+ transport (diffusion + migration on the same grid, a Nernst layer from natural convection) so the blue fades near the cathode and the limiting current falls as salt is used. (3) The solve on the GPU (Mantle KernelAbstractions, CG or multigrid) instead of CHOLMOD on the CPU. (4) The jar in the game: hang it on a cord in the pot by the motor bench, plating while the motor runs on circuit.jl's current; a time-lapse film.

## s202, first step (physics/electroplate.jl)
- Secondary current distribution: Laplace in the electrolyte (kappa 4.5 S/m, 0.5 M CuSO4) on a 3 mm voxel grid, the
  object voxelised (surface samples + flood fill), full Butler-Volmer on every liquid-metal voxel face (i0 5 A/m2,
  alpha 0.5, Newton on the boundary), the pot wall Dirichlet 0 at 3 cm all round and below, free surface closed;
  secant on the cathode potential for the cell's current. CHOLMOD per Newton step: 119k cells, 5584 faces, 26 s.
- The beach shells heap scaled to 10 cm at 0.25 A: Vm -0.101 V, j_avg 5.0 A/m2, faces 0.11..16 A/m2; per vertex
  5/25/50/75/95% = 0.26/0.71/5.2/7.9/10.6 A/m2. After 8 h (Faraday, 1.19 g/Ah): ~0.3 um in the recesses between
  the shells and inside the spiral, ~5 um typical, ~11-17 um on the exposed ridges. Limiting current of a still
  bath 139 A/m2: nothing burns at a pot's 0.25 A (burning needs a smaller object or a stronger cell).
- Voxel stair area (0.050 m2) overstates the real surface by ~1.5x: j_avg is low by as much. A cut-cell area per face
  (the mesh's own area in each voxel) fixes that.
- Data: physics/data/electroplate-s202.jls (ps, faces, bins by thickness, th_face).
