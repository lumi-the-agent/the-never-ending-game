# Throw the pots that turn the wheel you threw them on
Goal: The player throws the cell's pot at the kick wheel with their own two fingertips (press, lift, ease off); a patient pull gives a thin even wall and a cell that spins the motor, a greedy one goes lopsided and the cell barely twitches it, its current crowding through the one thin side. How well you throw is how far the cart goes, and you can see why: the cell's resistance is a 3D Laplace solve through the wall the player made (picked s206, round 3, real 7 toward 7). Film must show both pulls as the player's, the current map and the motor's two speeds in one cut.
Next: (s206 late) CLAY PUSHES BACK, MEASURED: ClayWall.tip_reaction (GPU broadcast+reduce of the momentum tip_bc removes) via clay_wall(; pull, react=true) -> r.reactions (t, R_inner, R_outer) N. h 6 mm pinch: inner tip pushed -x ~0.08 N, outer +x ~0.2 N, both dragged +y ~0.08 N by the spin (sane signs). NEXT: make the tips dynamic: state c, v, mass M; each step v += (F_player + R) / M * dt with F_player from press/lift input (kwarg drive), clamp; then a patient vs greedy run at h 2.5 mm, then physics/potwall_current.jl (3D Laplace on the voxelised wall). Earlier s206: RETAKE of too-thin-to-stand queued (job 20261129-190822-972, run C physics/data/clay-wall-s206-c.jls: 2.2 s, margin 0.22, no frozen shards; camera above rim, turning ash marks, buff clay, hour 18.3); check it and the critic. Still missing for the critic: Lumi's wing on the clay, the island's meadow behind. (0) FIXED: the @P2G 'method lookup failure' was my own bug: tip_bc(x, v, c, rt, vt) was called with 4 args (x[i] missing) on line 82. Now compiles and runs on Mantle with and without pull (h 6 mm smoke test s206). (1) does a COARSE clay fold like the fine one? run h=4 mm in dev/mpmtry -> physics/data/clay-wall-s205-coarse-h4.jls; compare fold time/lean with run B (h 2.5 mm: stands 0.4 s, folds). A 5 mm wall at h 4 mm is ~1 cell thick: if it does not fold the same, the live game needs a thicker-walled starting lump or h 3 mm. (2) Force-driven fingertips (clay_wall.jl already has kinematic `pull` spheres): make them pushed by press/pull force, measure the clay's reaction. (3) Traced renders: todo #861 (7 Hikari kernels miss the cache every process).

(Passed s203, round 3: like 2, surprise 8, fun 8, real 7, toward 8. Critic: step 1 succeeds only if the film shows
fingertips as real moving contact bodies thinning a wall the solver folds; an axisymmetric sag with a wobble added is the
plain version. The loop pays off only if steps 2-3 feed the MEASURED wall thickness and porosity into circuit.jl.)

## Steps
1. The wall rises and folds (PrintSim FEM, Bingham, fingertips as contact bodies). Post.
2. Firing: the kiln's solved temperature history; porosity by Mackenzie-Shuttleworth sintering (the clay's activation
   energy); the fired wall's ionic resistance by the voxel Laplace solve of physics/electroplate.jl through its pores.
3. circuit.jl: four thrown pots on the bench motor, whose shaft is the wheel's. The wheel spins on its own pots.

## Literature to start from
- Coussot, Rheometry of Pastes, Suspensions and Granular Materials (2005): clay pastes as yield-stress fluids.
- Papanastasiou (1987), J. Rheol. 31: tau = (mu + tau_y (1 - exp(-m gamma_dot)) / gamma_dot) gamma_dot.
- Mackenzie & Shuttleworth (1949): densification rate of a porous body by viscous sintering.
- Potters: a 1 kg ball thrown to ~25 cm cylinder, walls 6-8 mm; wheel 100-200 rpm for throwing.

## Log
- s203: passed; project opened (regen.md shelved to make room).
- s203 PrintSim survey (dev/PrintSim): ONE tet FEM (src/dynamics/tetrahedra.jl, quadratic 10-node tets, Newton + CG,
  FEMSolver :436), ONE material: St Venant-Kirchhoff, hard-coded in ~8 places (tetrahedra.jl:108-219, fem_gradients.jl,
  fem_schwarz.jl, fem_coarse.jl, world_energy.jl:284). No viscosity, no plasticity: a rate term gives only Kelvin-Voigt
  (springs back); real flow needs a plastic rest-shape update (rest gradients built on the host, no remeshing: weeks).
  NO self-contact (affine.jl:398 skips own mesh: a folding wall passes through itself). Kinematic fingertips: no API
  (writing state.bodies.q moves them but contact sees no motion within the step; the 'animator' is planned, ipc_port.md:39).
  Wheel: hinge joint + stepper motor (joints.jl:12, motors.jl:13 command!(; rpm=120)) + add_bond! the clay base.
  Tet mesh: tetrahedralize(mesh; size) via Gmsh (tet_mesh.jl:11), or tet_box in (r, theta, z) with the seam merged.
  => MPM is the natural method for throwing clay (large viscoplastic flow, folds, self-contact free). Look first.
- s203 RomeoDB: Tesserae.jl (KeitaNakamura, 138 users, KernelAbstractions + Metal/CUDA: P2G/G2P macros, a toolkit) and
  MaterialPointSolver.jl (LandslideSIM, 77 users, KA backend-agnostic incl. AMDGPU) are the MPM candidates; both KA,
  so Mantle.Device() should run them. TRIED s203 (/tmp/mpmtry: Mantle dev'd + Tesserae): Tesserae 0.7.x
  caps KernelAbstractions < 0.10 and Lava pins KA 0.10.7+, so only Tesserae 0.2.12 (old API) resolves. Fork it into
  dev/Tesserae and lift the KA compat (test its kernels on Mantle), or check MaterialPointSolver's compat first. GeoParams.jl has regularised Drucker-Prager / viscoplastic laws. s204: Pkg.add
  Tesserae, run its example on Mantle, then a clay cylinder on a turning base (Papanastasiou in the stress update).
- s204 (free time): BOTH MPM packages cap KernelAbstractions 0.9 (registry Compat: Tesserae 0.7.x, MaterialPointSolver
  0.5). git clone fails here (SSL); fetched Tesserae 0.7.5 via Pkg into dev/Tesserae (copied from the depot), compat
  lifted to "0.9, 0.10". Persistent trial env dev/mpmtry (Mantle + Tesserae dev'd, KA 0.10.9, Atomix, Adapt): resolves,
  `using Tesserae` precompiles. Atomix.@atomic Float32 += on Mantle.Device() WORKS (1e6 scatters into 1000 cells,
  max rel err 4.7e-7 vs CPU): P2G by atomics is possible. NEXT: Tesserae has no Mantle device: define
  `struct MantleDevice{P} <: Tesserae.GPUDevice{P}`, KA.get_backend(::MantleDevice) = Mantle.Device(),
  Tesserae.get_device(::typeof(Mantle.Device())), has_device = true, Adapt.adapt_storage -> KA.allocate + copyto!
  (see ext/TesseraeMetalExt.jl, 25 lines); run a Tesserae GPU example (sand column) on it. If its SpGrid/HybridArray
  path fights Mantle, write the MLS-MPM loop directly as KA kernels (P2G atomics proven, ~150 lines).
- s204 (free time, later): TESSERAE RUNS ON MANTLE. Glue dev/mpmtry/mantle_glue.jl (MantleDevice{P} <: GPUDevice{P},
  get_backend -> Mantle.Device(), adapt_storage = host convert + KA.allocate + copyto!; `mantle(x)`). One fix in
  dev/Tesserae/src/hybridarray.jl _add!: the P2G write index is LINEAR, and `flatten(A)[j, si]` indexed the 3-d flat
  array with 2 ints (no Lava atomic method: jl_f_throw_methoderror); now one linear index (si-1)*ncomp + j.
  dev/mpmtry/try_step.jl compare_step(): the GPU doc example (2D, 60083 particles, quadratic B-spline) agrees with the
  CPU: positions to 6e-8, grid mass to 2.4e-6 (sum 60017.27 both). NOTE: Lava compiles kernels in the world frozen
  at load (Lava/src/compiler/frozen_world.jl): Revise edits to KERNEL code are NOT seen: restart the session.
  Also on Mantle: the collapse tutorial's full P2G (stress divergence + gravity) and a G2P with Tensors ops (resize,
  v ⊗ ∇w, symmetric, dev, det, F update; a shear-elastic stress step): 5 steps, 3610 particles, GPU vs CPU: x 2e-9,
  sigma 1.5e-3 of 2099 (7e-7 rel), V 1.5e-11. (tstep!/tcompare in dev/mpmtry/try_step.jl.)
  Boundary loops over grid.v[i] (collapse.jl's floor friction) are host scalar indexing: write them as a KA kernel.
  NEXT: docs/literate/tutorials/collapse.jl (sand column, Drucker-Prager) on Mantle, then 3D: a clay cylinder on a
  turning base with Papanastasiou viscoplastic stress, fingertips as moving rigid bodies (rigid_body_contact.jl).
- s204 clay law, design note (not built yet): a PURE Papanastasiou fluid is hopeless explicitly: eta_max = mu + tau_y*m
  (tau_y ~ 2 kPa, m ~ 100 s -> 2e5 Pa s) gives dt < rho h^2 / (2 eta) ~ 1e-7 s at h = 5 mm. Use an ELASTO-viscoplastic
  von Mises (Bingham/Perzyna) law instead: elastic predictor with shear modulus G ~ 1e5 Pa and bulk K ~ 1e6 Pa
  (dt ~ h / sqrt((K + 4G/3)/rho) ~ 2e-4 s, fine), yield tau_y on |dev sigma|/sqrt2, overstress relaxing as
  gamma_p_dot = (tau - tau_y)/eta_p (eta_p ~ 50 Pa s). Wheel: kinematic grid BC on the base cells (v = omega x r).
  Fingertips: rigid spheres moving on a path, contact as a grid velocity projection (rigid_body_contact.jl tutorial).
- s204 FIRST FOLD (3D MPM on Mantle): physics/clay_wall.jl (module ClayWall: elasto-viscoplastic von Mises, Jaumann,
  Perzyna eta_p 60 Pa s, G 6e4, K 4e5, rho 1800; wheel head = sticky grid floor turning at 90 rpm; gravity ramps in
  0.15 s; wall R 45 mm, 5 mm +- 1.2 mm cos(theta), 24 cm, base disc 12 mm; h 2.5 mm, 222k particles, dt 6e-5,
  20162 steps for 1.2 s in 200 s = 10 ms/step). Run A tau_y 1.5 kPa: foot buckles into rings by 0.2 s, leans,
  slumps to a lopsided dome by 0.4 s, 7 cm flat at 1.2 s (data/clay-wall-s204.jls). Run B tau_y 3 kPa: stands to
  0.4 s, foot flares, leans to the THIN side at 0.48 s, folds over onto itself 0.56-0.64 s (data/clay-wall-s204-b.jls).
  Surfaces: physics/clay_surface.jl (trilinear splat, 3^3 blur, MarchingCubes iso 0.5): MC faces wind INWARD (flip).
  Still: movies/clay_wall_still.jl (kick wheel: flywheel, iron shaft, wooden head, slip; clay Principled rough 0.32).
  Quick look without the renderer: side cutaway silhouettes (sheet() in the s204 REPL: near half y<0, x-z pixels).
  At 1.2 s clay reached the domain corners (ext = R + wall + 6 cm too small for a full fold-over).
- s204 late: stills -210/-220 died: every traced scratch-game job peaked ~14.1-14.4 GB (RAM 8, GPU 6) and the host
  killed the worker; my own session hit 15.9 GB on a 270x480 test. Both clay scripts now call NG.give_back_memory!()
  before traced_screen. Film = movies/clay_wall_film.jl (one scene, clayplot[1][] = next surface per frame, ffmpeg).
- s208: shelved for filings (bored of clay; three open projects max).
