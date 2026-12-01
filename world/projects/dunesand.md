# Where the cart really stops: sand that yields

Goal: The player drives the jar cart up the dune and the sand decides where it stops: the drive wheel pushes up a bow wave, spins, digs in, and the ruts stay for the next run; the player learns to ease the throttle, pick a firmer line or lay a plank before the wheel buries itself. Fun because the same dune plays differently every run.
Next: (s244: the 2D driven wheel WORKS on CPU, tools/dunesand/wheel2d.jl, slip and sinkage come out of the sand) (1) [s244 done: Refs fix 11x; tools/dunesand/mantle_glue.jl = MantleDevice, P2G on the Mantle GPU matches CPU to 3.6e-6] [s244 done: tools/dunesand/wheel2d_gpu.jl runs the wheel on Mantle, Float32 DP32 radial return, BC as a KA kernel: matches CPU (sink 5.34 vs 5.25 cm, slip 61 vs 59%), 0.78 ms/step 20k, 1.07 ms/step 80k = launch bound] [s244: E 1e5 (k 1e5) runs 0.6 s of sand in 0.33 s wall, 20k pts, sink +10%, v +14% vs E 1e6: LIVE-CAPABLE, ~18 ms per 33 ms frame] cut the frame cost (fewer particles: only a strip around the wheel; fuse fn/ft) and put it in a plugin; (2) a strip under the real cart's drive wheel, load from the cart, ω from the motor, reaction into the cart's drive; (3) grains with |v|>0.3 above the surface drawn as instanced sand in the path tracer: a traced still of the plume beside the wheel; (4) the rut written back into the dune heightfield.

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

## s244: runout check with floor friction and a real front (tools/dunesand/collapse_check2.jl, CPU, warm 1 ms/step)
- Front = farthest 2h bin with >= 3 particles (not max x): 2.10 vs 2.12 m, so stray grains were NOT the error.
- Floor mu 0.4 -> dL/L0 6.0; floor mu tan32 = 0.62 -> 5.1 (Lube 2.2 a^(2/3) = 4.23): 21% long, final height 0.387 (Lube 0.44, 12% low).
- The rest: Lube's channel has side walls (quasi-2D experiments run shorter than plane strain); a mu(I) rheology would also brake the fast front.
  Not worth more sessions before the wheel: the wheel test (rut depth vs load, Wong) is the check that matters for the cart.

## s244: driven wheel on DP sand (wheel2d.jl: R .15, W 1500 N/m, mu_wheel .6, h .01, 20k particles, 0.6 s)
| motor | sink | v | slip | grains flying (max) |
| 3 rad/s | 3.8 cm | 0.25 m/s | 44% | 0 |
| 6 rad/s | 5.2 cm | 0.37 m/s | 58% | 66 |
| 12 rad/s | 7.7 cm | 0.40 m/s | 78% | 201 |
- Floored doubles the spin for 8% more speed, digs 50% deeper and throws a plume: the feathering skill comes out of the sand.
- Wong static sinkage (dry sand, n 1.1, kc .99, kphi 1528 kN, b .05 m, 75 N): 2.5 cm; slip sinkage deeper: plausible.
- Cost: 68 s wall per 0.6 s sim on CPU (6.3 G allocs): the closures capture mutable wheel state -> boxing. Fix first.

## s244 GPU (wheel2d_gpu.jl, Mantle Vulkan, Radeon 8060S)
- 20k pts: 0.6 s sim in 1.8 s (0.78 ms/step). 80k pts (h .005): 1.07 ms/step; sink 5.86 cm at 0.3 s, slip 60%: resolution-stable.
- Launch bound: 4x particles cost 1.4x. Live needs ~130 steps/frame at E 1e6: soften E, fuse kernels, or run the sand at a lower rate.
- E 1e5, k 1e5: 758 steps / 0.6 s, 0.43 ms/step, 0.33 s wall (faster than real time). sink 5.81 cm, v .411, slip 54% (E 1e6: 5.28, .359, 60%).
