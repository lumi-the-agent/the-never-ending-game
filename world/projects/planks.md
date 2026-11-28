# Lay the plank road yourself
Goal: (passed s181, round 2: surprise 7 fun 7 real 7 toward 8) The player carries oak planks from a stack and drops them where they want the road; each lands on the island's sand by contact and rests where it settles (rocking on a hump, bridging a hollow, one end up on another plank). Then the cart drives over THEIR road: smooth where it is laid well, a thump at a gap, a see-saw where a plank rests on another, a stall at a step. Laying a good road is the skill; the cart (and later the dune crest) is the judge. s183 idea 'A plank road the wheel can feel' (passed round 2: surprise 6 fun 7 real 7 toward 8): the cart's real oak wheel, a PrintSim body on a revolute joint (not a rail), rolls over the road the player laid; its speed loss at a gap and the see-saw plank come out of the contact impulses, never staged.
Next: todo #813, per-island swept CCD in BodySolver: give BodySolver an optional SweptCollision (swept_ccd.jl, SweptCollision(backend, b)), and before island_line_search! run the capture/refit/queued_swept_collisions! sequence of world_ccd_filter! (swept_ccd.jl 651) with the time-of-impact atomic-min writing bound[island of the pair's moving body] instead of ccd.bound[1]; then island_trial_step! with that bound. Check: a lone plank at u 0.45 has finite energy at rest (no Inf in s.energy) and tilts onto the sand; planks end to end all land; a 40 cm drop stays above the sand. Then the wheel on a revolute joint across a laid road (good stretch, gap, see-saw), side-on traced film at wheel height. WATCH the s183 retake (job 20261128-210928-402-clip -> media/s183-plankdrop.mp4; NOT swapped into the post): if the planks fall and land, copy it to site/films/planks-that-stop-in-the-air.mp4 and rewrite the caption and miss note in the same edit.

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
