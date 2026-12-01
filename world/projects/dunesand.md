# Where the cart really stops: sand that yields

Goal: The player drives the jar cart up the dune and the sand decides where it stops: the drive wheel pushes up a bow wave, spins, digs in, and the ruts stay for the next run; the player learns to ease the throttle, pick a firmer line or lay a plank before the wheel buries itself. Fun because the same dune plays differently every run.
Next: (s243 passed round 3 as 'The whole dune yields': sparse particles wake from the heightfield around any body on sand, settle back) (1) Tesserae 0.7.5 fork dev/Tesserae (KA 0.10 compat) LOADS beside Mantle in env world/tools/dunesand; tutorials are CPU only: write a MantleDevice <: Tesserae.GPUDevice glue (copy ext/TesseraeMetalExt.jl, adapt via Mantle arrays) and run the collapse on GPU; (2) CPU collapse check tools/dunesand/collapse_check.jl vs Lajeunesse/Lube runout (a=H/(W/2)=2.67: dL/L0 ~ 1.2a..1.6a); (3) then Wong rigid-wheel sinkage, (4) PrintSim coupling, (5) wake/settle bookkeeping.

## Plan
- Sand domain: a FIXED strip along the climb line (no moving window, no seams).
- Coupling: grid-node velocities vs rigid wheel surface (MPM rigid body contact), reaction force into PrintSim as an external load on the wheel body.
- Render: particles -> surface (or heightfield from particle top) with a sand material; grains spray as instanced points.
- Film: ONE continuous traced take from low beside the drive wheel, the cart big in frame. No side-by-side.
- Risks (critic): scale (long fine strip may not run live: a coarse grid looks like jittering mush), and a dark cart that barely moves.

## Found (RomeoDB s242)
- MaterialPointSolver.jl 0.5 (77 users): backend-agnostic MPM, KA, AMDGPU/Metal. Has DP? check.
- Tesserae.jl 0.7.5 (138 users): MPM toolkit, KA/Metal; Keita Nakamura (geotech, sand examples likely).
- GeoParams.jl: DruckerPrager constitutive (GPU).

## s243 check: 2D column collapse (Tesserae tutorial, CPU, h=0.015, 8505 pts, 5646 steps, 67 s)
- Column H=0.8, half-width L0=0.3 (a=2.67), phi 32, rho 1500, floor mu 0.4.
- Result: runout L=2.118 m -> dL/L0 = 6.06; final height 0.381 m.
- Lube et al. 2005 (quasi-2D, a>2.3): dL/L0 ~ 2.2 a^(2/3) = 4.2, H/L0 ~ a^0.4 -> 0.44 m.
- So runout ~45% TOO LONG, height 14% low. Suspects: rate-independent DP (no mu(I)), floor mu 0.4 (lab floors rough, mu~tan 32 = .62),
  L = max particle x (a stray grain counts; use the front where the layer is >1 grain thick). Fix those BEFORE the wheel test.
