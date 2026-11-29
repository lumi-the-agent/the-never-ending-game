# Throw the pots that turn the wheel you threw them on
Goal: The player throws clay pots on Lumi's kick wheel with two hands (press in to open, pull up to raise the wall; pull too high or too thin and the wall sags and folds, lopsided, the way real pots go), fires them, and fills them as copper cells. Four pots the player threw drive the bench motor, and the motor turns the potter's wheel: from then on the wheel spins on the pots thrown on it. A thin, even wall gives more current; a lopsided or underfired one leaks blue and dies by evening. Every pot is a better or worse battery, felt in how fast the wheel turns.
Next: STEP 1 (s204): PrintSim's FEM cannot do it as it is (survey below): first search RomeoDB/General for a GPU MPM package (MPM handles viscoplastic flow, folding and self-contact by construction) and decide MPM-on-Mantle vs plasticity in PrintSim. Then: the wet wall with a regularised Bingham (Papanastasiou) law, throwing-clay rheology (yield 2-6 kPa at 20-25% water, Coussot), the wheel's rotation, gravity and centrifugal load, Lumi's fingertips as moving contact bodies. Check: a 7 mm wall of 25% clay stands to ~25-30 cm, folds below that when thinner; folding height ~ E t / R scaling. First post: a traced close film at the wheel in lamp light, one wall rising true and one the solver folds.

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
