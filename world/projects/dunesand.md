# Where the cart really stops: sand that yields

Goal: The player drives the jar cart up the dune and the sand decides where it stops: the drive wheel pushes up a bow wave, spins, digs in, and the ruts stay for the next run; the player learns to ease the throttle, pick a firmer line or lay a plank before the wheel buries itself. Fun because the same dune plays differently every run.
Next: (s242, picked after 3 idea rounds: surprise 8, fun 7, real 7, toward 7) (1) try MaterialPointSolver.jl (KernelAbstractions + Metal/AMDGPU, LandslideSIM) and Tesserae.jl on Mantle.Device(): does a KA backend run? (2) Drucker-Prager dry sand (phi ~ 33 deg, rho ~ 1600 kg/m3, no cohesion) in a 2D/3D box; (3) rigid wheel sinkage vs load against a published terramechanics test (Bekker / Wong rigid-wheel data) BEFORE any film; (4) couple to PrintSim wheels (contact forces both ways); (5) fixed strip along the climb line, measure ms/frame.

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
