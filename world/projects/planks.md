# Lay the plank road yourself
Goal: (passed s181, round 2: surprise 7 fun 7 real 7 toward 8) The player carries oak planks from a stack and drops them where they want the road; each lands on the island's sand by contact and rests where it settles (rocking on a hump, bridging a hollow, one end up on another plank). Then the cart drives over THEIR road: smooth where it is laid well, a thump at a gap, a see-saw where a plank rests on another, a stall at a step. Laying a good road is the skill; the cart (and later the dune crest) is the judge. s183 idea 'A plank road the wheel can feel' (passed round 2: surprise 6 fun 7 real 7 toward 8): the cart's real oak wheel, a PrintSim body on a revolute joint (not a rail), rolls over the road the player laid; its speed loss at a gap and the see-saw plank come out of the contact impulses, never staged.
Next: (s222) the ear finds SPLITS, not knots: give board_tone a shake (the two-layer cohesive interface of plankfem.jl, pre-opened over 10-30 cm) and check the tap under it (local point stiffness of the loose top half should drop ~4x -> long contact -> dull tock; if it does, that is the tap game). Knots get the eye: the plankstack texture already draws them from the same field. Then feed slice_factors (grain-field E and MOR per slice) into plank_run instead of knot_f, lay stack boards in the road, the real cart's wheel loads. Lumi's wing tap pose (bird.jl wing up/fwd, an :tap action).

## s181: the first drop (physics/plankdrop.jl, physics/data/plank-ground.csv, plankdrop-s181.jls)
- The ground: NG.ground sampled under the road (x 2.3-4.3, y -15.0 to -14.44, 4 cm), meshed as triangles (1400), an
  add_mesh! static collider mu 0.6. Planks: box_mesh 0.6 x 0.12 x 0.02 m oak 700 kg/m3 (1.0 kg), add_body!.
- One plank from 3 cm: free fall exact, lands 0.08 s, at rest by 0.12 s, 0.75 deg along / 3.1 deg across (the sand's
  slope there), centre 2.4 mm above the mean surface (resting on the high points). ~90 ms a step at dt 1e-3.
- THREE planks (lifts 0.10, 0.15, 0.35 m): plank 1 lands at ~0.2 s and at that moment planks 2 and 3 STOP IN MID AIR
  (5 cm and 25 cm above the sand) for the rest of the run. Cause: the CCD step bound and the line search are global,
  one resting contact gives every body a ~0 step. That's the film of s181 (movies/plankdrop.jl plank_drop, replays the
  solved poses at half speed, hides the cartcord plots).

## s183 (free part): it is the LINE SEARCH, not the contact step cap
- Instrumented 3 planks (u 0.5/1.0/1.5, lifts 0.10/0.15/0.35, dt 1e-3), reading s.accepted and s.step_bound after
  each step: accepted = 1, alpha = 1 every step to t 0.15 s; the step plank 1 settles (z 17.7 -> 17.6 mm) accepted
  = 0 and alpha = 0.0 for EVERY step after, all three frozen (planks 2, 3 at 6.8 and 26.8 cm, no fall at all).
- Mechanism: body_line_search! (body_energy.jl 174) sums ONE energy over all bodies and contacts and accepts at
  a 1e-7 relative tolerance (Float32 noise). The resting plank cannot lower it, 12 halvings fail, finalize_energy_step!
  sets alpha 0, and q stays at base for all bodies (predict leaves q at the start: free bodies move ONLY by Newton steps).
- Fix plan: island labels per body (GPU min-label propagation over body-body contacts and joints/motors, bodies-1
  rounds), then energy_sum, accepted and step_bound PER ISLAND (contact entries go to the island of their dynamic body),
  trial_step!/bounded_step! read bound[island[body]]. Shared kernels (body_step_bound!, used by coupled.jl's
  WorldSolver) take an `island` argument, WorldSolver passes a one-island stand-in (getindex -> 1).
- DONE (uncommitted in dev/PrintSim): src/dynamics/body_islands.jl (islands!, segmented-tree island energy sums,
  island_line_search!), BodySolver fields island + island_energy, step_bound/accepted one per body,
  body_step_bound!/motor_step_bound! take `island = OneIsland()`. Backup of the edited files: /tmp/islands-s183.
  RESULT: all three planks now FALL and land (1: 17.6 mm at 0.15 s, 2: 22.3 mm at ~0.19 s, 3 lands ~0.27 s), ~100
  ms a step (was 90). PrintSim's test suite NOT run yet (test/bodies.jl, joints.jl, motors.jl use BodySolver).
- OPEN, NOT from the islands (A/B with the original files gives the identical pose): a landed plank NEVER TILTS now
  (A = identity to 1e-16, rests on one corner: corner gaps [6, 20, -1.4, 10] mm), while the s181 poses
  (plankdrop-s181.jls, same start 0.45/0.28/0.1863) tilted -0.79/3.05 deg and rested 6 mm lower. And plank 3
  (from 35 cm, ~2.6 m/s) lands, turns 44 deg and goes 22 cm THROUGH the sand. Next: the s181 3-plank run exactly
  (u 0.45/1.05/1.55, v 0.28/0.28/0.30) to see if plank 1 tilts there; then why rotation never starts (affine
  columns 2-4 get no step?) and the fast plank's tunnelling (no CCD in BodySolver, only the barrier).
- CLUE for #813 (s183 runs r9, r11, r12, r7): plank 1 at u 0.45 TILTS (-0.52/1.71 deg, corners -0.7..11.6 mm) only
  when it shares its line search with falling bodies (one island of three, r11; or the global search, s181). Alone
  (r9, and the ORIGINAL code r7) or in its own island (r12) it stays at A = identity. So its rotation steps get
  through the Armijo test only when someone else's energy drop carries them: on its own the step is not a descent
  direction of the energy body_energy_values! computes. Suspect a mismatch between the forces of the Newton step
  (body_rhs!, body_contact_forces! with lagged/anchor terms, friction linearization) and the line-search energy
  (normal_potential, spring_potential, orthogonality at young 2e9). Test: on one resting plank, finite-difference
  the line-search energy along the rotation part of the Newton step and compare with -force . step (slot 3).
- ROOT CAUSE of #813 (s183 probe_rest/probe_inf, single plank u 0.45 lift 0.10): at t 0.137 s (the landing step) ONE
  contact entry turns Inf: plank point 768 (owner mesh 2 = body 1) against the ground (mesh 1), slot 1: a corner went
  THROUGH a ground triangle. From then the island's line-search energy is Inf at its own base (E0 = Inf), every trial
  is Inf/NaN, nothing is accepted, alpha 0 forever: the plank freezes in its landing pose (level, one corner in the
  sand), any body in its island freezes with it (end-to-end planks), and the fast plank's 44 deg plunge is the same.
  BodySolver has NO CCD filter in its line search (WorldSolver has swept CCD, swept_ccd.jl: ccd.bound + bounded_step!).
  Fix: cap each island's trial step by swept CCD of the body points against the triangles (time of impact, x 0.9)
  before the energy test, as IPC does; or run the planks in WorldSolver with bodies only and see if they rest right.
- s183 survey for the CCD cap: WorldSolver's filter (swept_ccd.jl world_ccd_filter! 651) writes ONE ccd.bound like the
  old line search. The time-of-impact / fail-closed writes to make per island: swept_ccd.jl 210 (TOI min) and 268,
  ccd_queue.jl 51, ccd_stream.jl 60 and 110 (overflow/failure -> 0), ccd_projection.jl 222. Each needs the pair's
  moving body -> island (point owner / triangle owner -> model.mesh_body -> moving_body -> island). A fail-closed 0
  for an overflow may stay global (rare, safe). Queue type: queued_swept_collisions!(target, world.ccd_pairs, ccd).


## s184: a CCD cap of my own in BodySolver (todo #813 part 1)
- Cause: contact_step_bound leaves closing contacts uncapped "because the CCD filter keeps every trial collision free";
  only WorldSolver has that filter. Corners outside the 30 um band crossed sand triangles in one trial step.
- body_ccd_bound! (dev/PrintSim/src/dynamics/body_islands.jl, launched in affine.jl step! after body_step_bound!):
  each body point's segment base->trial vs the 2 nearest triangles of every other mesh (static: body_gap; moving bodies:
  triangle_gap with the triangle's corners also moved, both linear in the step fraction); the fraction that leaves the
  gap at RANGE sigma/2, backed off until the gap there is really positive; atomic min into bound[island].
- Test (physics/plankdrop.jl, s183's three drops): tilts 3.6 / 7.0 / 8.4 deg onto the sand (s183: 0.0 0.0 0.0, frozen
  on a corner); plank 3 rocks 10.2 -> 7.9 -> 7.1 -> 7.5 -> 8.4 and settles. Lone plank from 35 cm: lands at 0.3 s, 4.1 mm,
  0.6 deg (was a 22 cm dive). 4th plank at yaw 0.6 over plank 1's end: still frozen at 0 deg (edge-edge).
- Data for the film: physics/data/plankdrop-s184.jls (every 1/48 s, same format as s183).
- LATE s184: plank 1 was still FROZEN (Inf energy): sand vertices poked through its flat bottom between corners. Static point vs moving face added to body_ccd_bound!. Both islands finite + accepted; re-solved data plankdrop-s184.jls: tilts 4.0 / 7.0 / 8.4 deg, each rocks before settling. PrintSim bodies/joints/motors 54/54.


## s221: planks that break by their wood (physics/plankfem.jl, plugins/plankbreak.jl, movies/plankbreak.jl)
- 2D plane-stress orthotropic FEM (Q4, 2x2 Gauss) through length x thickness, width b out of plane. Two layers joined
  by a cohesive zone (bilinear, mode II tau 6.5 MPa GIIc 600 J/m2 pine; mode I ft 2.5 MPa GIc 250), fibre break by
  secant damage when centroid sigma_xx > MOR (pine 40, oak 90 MPa); a knot = 45% MOR over +-2 cm. Winkler bed or
  narrow stone supports. Quasi-static, wheel load stepped along the top, each step iterated to a damage fixed point.
  ~0.3 s per 70-step run on CPU (2.9k dofs).
- Results, P = 250 N (a quarter of the loaded cart), 1.2 m plank, knot at 0.62 m:
  - over a 0.9 m hollow with sand ends: clear wood NEVER breaks even at 6 mm (31.8 MPa < 40). Real: a cart wheel
    doesn't break a sound plank; KNOTS do.
  - stone supports 1.06 m apart: knotted pine 8 mm breaks at step 36 (sag 31 -> 79 mm); oak 8 mm (23 mm) and
    pine 10 mm (17 mm) hold. Long stone beds (sand_k 5e8 over 0.15 m) clamp the ends: nothing broke.
  - The split ALONG the grain never comes: mid-plane shear 1.5V/A ~ 0.2 MPa << 6.5 MPa. Honest: a cross-grain break.
- Plot updates: Makie.update!(plot; arg1 = ..., rotation = ...) (p[1][] = ... gave a ComputePipeline UndefRefError
  and the system was switched off). Plot names must be unique (Symbol("..._", k)).

## s222: tap tones and the grain field (physics/planktone.jl, plugins/plankstack.jl)
- Free-free modes of the orthotropic Q4 plank (consistent mass, dense eigen): 8 mm pine 26/72/141/233 Hz (beam theory 24 Hz: Q4
  is ~8% stiff at ny=3). Oak rings SHORTER than pine (eta 0.012 vs 0.008); pitch is almost the same (E/rho alike).
- Knots: flow-grain analogy (potential flow round a cylinder in the board's face), Hankinson for E and MOR, eta(theta) =
  etaL(cos^2 + 2.5 sin^2), width-averaged per x slice. A 40 mm knot at mid-span: min slice MOR 0.51, E 0.54, but f1 26.1->25.1
  Hz (4%), tap brightness 72->70 Hz, k_mid 3466->3085 N/m. Tap position on two bearers dominates (k 57000 over a batten vs
  3500 mid-span). => You cannot hear a knot that halves the strength. Real graders use the eye for knots (visual grading),
  the ear/machine for stiffness, coin-tap for delaminations.
- Sounds: site/snd/board-a.mp3 (clear), board-b.mp3 (40 mm knot), 3 taps each at 0.35/0.6/0.85 m. WAV.jl added to env.
- plankstack.jl: 3 boards on 2 battens at (5.4..6.6, -16.75..-16.43), face texture = streamlines of the knots' flow field.
  Raster shows them dark/untextured at night (not checked by day); the traced still is job 20261130-082644-463-clip.
