# The cart is one body all along

Goal: (passed s192, round 2: surprise 7 fun 6 real 8 toward 8) The player drives and pushes a cart that is a real assembled body: an oak frame, four wheels on axle joints, the three jars as loose loads on the deck. It sinks, rolls, slews and tips because PrintSim solves it on the sand: a plank under one wheel lifts that corner, a steep traverse rolls it over, the jars slide and topple when it lurches. This is the big goal's "it drives because the parts do".
Next: s198: (0) THE SOLVER BRAKE (todo #813): r1 s197 showed softer friction (tangential 0.005) makes the drops rarer, not smaller: something builds up on the rolling rim's contacts and releases. Log per step, for the rim vertices: slot count, |T.spring| x kt, lagged lambda, sliding flag; and e1/e2/e3 per Newton iteration at a drop step. Fix in dev/PrintSim with a test (a wheel on a hinge rolling over a static plank keeps its speed); then remove STEP_BOUND_ON/CCD_BOUND_ON. (1) the drive 6 s to the stop; (2) the jar's last freeze. Live play goes through physics/shove.jl (projects/shove.md).

## s196: it drives on its jars (physics/cartdrive.jl)
- Drive(; gear, drain, n) = the drum (motor.jl iron_drum_bench via Downhill), cartcord's leather belt, 3 Plante jars
  (Downhill.jars). run_cart(...; drive = D): each 1 ms step the rear axle's speed from the solve -> 5 drum/belt
  substeps -> mean belt pull F -> torque F r_a / 2 on each rear wheel (open differential: a hinge per wheel), -F r_a on
  the frame. PrintSim's only motor is a stepper (add_stepper!), so explicit set_load! torques (one step lagged).
- Lumped first (Downhill.roll, crr 0.06, 23.1 kg): in DRY SAND the drum stalls (gear 6: 0.3 m) or crawls (gear 10:
  12 cm/s): the belt slips at 44.6 N = 18 N at the rim. It needs the plank track (the big goal says so too).
- Track: two 3 m planks flat on the sand under both wheel lines (x -0.5..2.5, y +-0.16), rims ON them (sink = -0.0202).
- Run r4 (cartdrive-s196-a.jls, 1.5 s, gear 10, full jars 247 mAh, no push): IT DRIVES: 9.1 cm in 1.4 s, 1.5-1.8 A at
  4.7 V (6.1 V open), belt 36-45 N (slips at times), all four rims roll exactly with the frame (no skid), jars stay.
  BUT it holds ~9 cm/s instead of accelerating: ~16 N at the rim is eaten by something on smooth planks. Suspect the
  64-gon rim (hub drops 0.12 mm a facet) + IPC barrier ahead of the hub = numerical rolling resistance. Coast test
  (60 N for 0.3 s, then free; rim_n kwarg) measures it: r6.
- r6 coast: 60 N for 0.3 s reached only 0.16 m/s (0.78 expected), then it CREEPS at 0.03-0.05 m/s with no force and
  never stops: not a resistance. r7 probe (60 N, solver.step_bound read after every step): a SAWTOOTH: full 2.7 m/s2
  (60/23.1 = 2.6), then every 60-100 ms ONE step ends with the island's step bound = 0.0 and v drops 75-85% at once.
  A numerical brake: a cap of ZERO on the whole island (frame, wheels, jars) throws the velocity away
  (affine_velocity from the truncated step). Joint damping is 0 (checked). NEXT: which bound gives 0
  (body_ccd_bound! back-off loop, body_step_bound! contact_step_bound, or the static-point branch) and on which point:
  read the per-point cap; likely a rim vertex arriving on the plank each facet (64-gon, 9.8 mm, ~every 65 ms at
  0.15 m/s). Fix it in dev/PrintSim with a test (a wheel rolling on a static plank keeps its speed). Until then every
  solved cart speed on planks is wrong (too slow), and so is any 'stops where the charge ends'.
- r8/r9: CCD cap off -> still drops (5 in 0.4 s), step bound off -> still drops (7), both off -> FROZEN at 7 ms (a vertex
  into the plank). step_bound = 0.0 after a step is the last Newton iteration's line search (island_finalize_step!).
- r19 rims 32/64/128-gon: drops 4/7/6 in 0.4 s at 60 N: NOT facet arrival (128 should halve it). Next suspects: the jars'
  base on the deck plate (jars and frame share one island), wheel-plank friction (tangential 0.5 lagged), hinge rows.
  Try: no jars (remove from build), mu_plank 0 (friction off), then log island_energy slots per Newton iteration.
- r20 FOUND IT: mu_plank = 0 -> NO drops, v 1.15 m/s at 0.4 s (1.04 expected, wheels slide); no jars -> drops stay (9).
  THE BRAKE IS THE RIM-PLANK FRICTION in BodySolver (tangential = 0.5, lagged/smoothed IPC friction on a rolling contact):
  read body_contact_forces!/body_energy friction term (affine.jl, body_energy.jl): a rolling rim's contact vertex changes
  every facet, and its friction anchor (the lagged tangent basis/ref point) may be stale -> a big friction energy jump the
  Armijo test refuses. Test: one wheel on a hinge rolling on a static plank.
- s197 HYPOTHESIS (free time, reading affine.jl/contacts.jl): the stick zone is cap = mu lambda / kt with kt = tangential *
  kappa (barrier stiffness at a ~20 nm gap, ~1e9-1e10 N/m), so cap ~ nm and friction_force's Hessian (mu lambda / l)(Pt - dd')
  dwarfs m/dt^2 ~ 1e7: Float32 CG (24 it) gives an uphill direction, e3 < 0, Armijo refuses every alpha -> base kept.
  Test without code: run_cart(; tangential) (new kwarg, passed to BodySolver): 0.5 vs 0.005 (run r1, 60 N, 0.4 s, planks).
  If it is that: fix in PrintSim = floor the stick length (kt_eff = min(tangential kappa, mu lambda / eps), eps ~ 1 um).
- r1 RESULT (s197): tangential 0.5: 4 drops in 0.4 s, vmax 0.22, v_end 0.087; tangential 0.005: 2 drops, vmax 0.35,
  v_end 0.21 (60/23.1 = 2.6 m/s2 is right between drops in both). Softer friction makes the drops RARER (~140 ms apart instead
  of 60-90) but NOT smaller (0.348 -> 0.031 m/s in one 10 ms sample). So not just CG conditioning: something BUILDS UP and
  releases (a friction spring that keeps its memory across a rolling contact? per vertex the mesh + normal < 25 deg rule).
  Next: log per step max |T.spring| x kt and the slot count on the rims; read e1/e2/e3 per Newton iteration at a drop step.
- s196 run r10 cartdrive-s196-b.jls: 3.5 s drive, 22 cm, 1.7 A, jars 246.6 -> 245.0 mAh. Film job 20261129-081807-166-clip
  (pending post it-drives-itself; poster media/cartdrive-s196-check.png = camera s0 6.0, eye_off (1.0,0.35,0.40), look (0.15,0,0.10)).

## s195: one deck plate with sampled edges, a sand floor for the jars (no PrintSim change)
- build_cart(...; deck = :plate, ground = true): the 8 boards (8.6 mm gaps a 32-gon rim corner drops into) become ONE
  plate, `sampled_box` (a vertex every 5 mm along its 4 long edges, so the back edge's own vertices meet a tipping
  jar's base faces: vertex-face is all BodySolver has). Static floor at z 0, wheels excluded (their sand = rim_load).
  The drawn cart keeps its boards. EE contact in BodySolver stays the general fix (not started).
- Run r5 (4 s, 150 N from 0.3, R.planks of s194) -> cartbody-s195-a.jls: NaN at t ~1.55 (all bodies). A rerun of the
  same stretch (r7) had NO NaN: the GPU solve is not bit-repeatable; the NaN is unexplained (watch for it).
- Run r8 (continued r7 to 4 s, cartbody-s195-b.jls): no gap freezes any more, the rear jar slides back to rel x -0.394
  and tips 38 deg over the plate's back edge, then FROZEN from t ~1.95 (base energy Inf, island 1): the plate's 23
  sampled top-back-edge vertices (11 cm = the jar's width) all INSIDE the rear jar's base (slot mesh 14, normal
  (0.61, 0, -0.79)). Cause in dev/PrintSim body_islands.jl body_ccd_bound!: `travel > 0.25 band || return` on the
  POINT's own travel, before the loop; the deck's edge hardly moves, so the tipping jar's base swept through it with
  no CCD (body_pair_ccd exists and uses the other body's motion, but was never reached). FIX s195: the early return
  only skips static targets (`still && continue` after the body-pair branch). Backup /tmp/body_islands.jl-orig-s195.
- Run r14 (from t 0 with the fix, cartbody-s195-c.jls): the jar now slides to rel -0.429 and drops 6.5 cm (z 0.157) before
  it freezes at t ~2.45 (3 edge vertices inside the base, tilt 46 deg). Also capped the SWEEPING body's island (pair
  branch): r16 (cartbody-s195-d.jls) froze the same way at t ~2.35: no measured effect, kept (it is right).
- Post s195 'Over the edge': still site/img/the-edge-goes-into-the-jar.png (cartbody-s195-b.jls t 1.93, 80 s in the worker).

## s194: the 1.4 s freeze FIXED in dev/PrintSim (published)
- Cause (measured at the frozen state, r4): jar 8's rim corner (point 774) sat ON deck board 4's top edge: +0.86 um above
  the top face (slot 1, tri 131) and -0.86 um behind the plane of the side face facing the gap (slot 2, tri 123). body_gap's
  pseudonormal sign is the mesh's only at the CLOSEST face, so slot 2 called it inside: Inf at every trial (island_energy
  slot 2 = TRIAL; base finite), no step accepted, every body frozen.
- Fix: affine.jl slot_gap (used by body_energy, body_contact, coupled.jl, fem_contacts.jl): a negative gap to a face whose
  sibling face of the SAME mesh in the vertex's contact set finds it outside, across a CONVEX edge, is no contact (Inf gap).
  The frozen state moved again at once (x 0.1997 -> 0.2033 in 50 ms).
- Clean run s194 (physics/data/cartbody-s194-a.jls, poses every 1/30 s): rolls to x 0.366 at t 2.03 s; the FR rim goes up
  the plank (its sand load 22.6 -> 1.8 N) and the diagonal RL takes 76 -> 97 N: the corner lifts. Front jar slid +2 cm.
- SECOND freeze at t 2.03 (base energy Inf this time = a real penetration): the REAR jar's rim corner (point 643) 62 um inside
  deck board mesh 8's side face (normal -x) with only that one contact. find_body_contacts line 430 drops a contact whose
  normal does not oppose the vertex normal (dot >= 0): a tilted jar's rim corner (normal 45 deg) meeting a side face has dot
  +0.7, so no contact was kept, while the CCD skips a vertex already 'in the band, the barrier holds it'. Tried s194 (r11):
  drop only when dot >= 0.9063 (25 deg): the run went on to t 2.5 s (x 0.434) and the REAR JAR SLID OFF THE BACK of the
  deck (rel x -0.235 -> -0.418, its centre 6 cm down as it tips over the edge), then froze on that jar's corner 24 um in
  the last board's top face. REVERTED (no PrintSim test covers the spur-gear end-face case that filter guards; the
  human's work): bring it back only with a gear test (two spur gears, coplanar end faces) that passes.
- Film: movies/cartbody_still.jl film = 1:61 (frames re-posed per solved body; the frame carries rails/deck/drum/leads),
  ffmpeg at 12 fps (0.4x). Camera = ruts_still's (s0 3.4, eye_off (0.75, 0.55, 0.22), look (-0.15, 0, 0.02)).

## s193: built (physics/cartbody.jl)
- build_cart: compound oak frame (rails, 8 deck boards, axle blocks; mass 10.6 - 4 x 0.66 kg), 4 oak wheels (64-gon
  cylinders, r 0.10 b 0.03) on :hinge joints at the axle blocks (wheel-frame contacts excluded), 3 jars (4.16 kg cylinders
  r 6 cm, h 17 cm) loose on the deck (IPC, mu 0.3). Planks: static tilted boxes (x0, x1, yc, z_near, z_far).
- rim_load: each step the rim's sinkage under hsand(x, y) -> WheelSand.arc (Bekker + Janosi, Wong-Reece) -> set_load!
  force at the hub + soil torque. Over a plank the rim stands above the sand: the sand carries nothing, IPC carries it.
- CHATTER (fixed): explicit soil torque on a 0.0033 kg m2 rim flips its slip every step (rear rims spun -0.7 rad/s and
  dug to 7.4 cm). Cap torque and side force at half what stops the slip in one step (Coulomb-like: stop, never reverse).
- Settled on flat dry sand (0.6 s): front rims 3.6 cm / 43 N, rear 4.9 cm / 71 N (jars stand rearward), sum 228 N =
  23.1 kg x g. 115 ms a step at dt 1e-3 (1 s = 2 min).
- First push (r6, physics/data/cartbody-s193-a.jls, poses every 20 ms): 150 N from t 0.3 rolls it at 0.63 m/s; the FR rim
  meets the plank (near end dug in 4 cm, x 0.40) at cart x 0.104 and starts up its edge (sand load 47 -> 13 N, the
  diagonal RL rises 71 -> 78 N: the corner IS lifting). Then at t 1.5 s EVERY body freezes (v exactly 0, poses fixed):
  the s183 island freeze (one island through the joints; line search fails each step). NEXT: return solver/state from
  run_cart, look for Inf in s.energy at the freeze (rim 64-gon edge vs plank box edge?), bevel the plank's near end.
- FREEZE CAUSE (s193 r7): the first frozen step is t 1.401; island_energy = [0.0017, Inf, 0.0011, ...], one Inf in s.energy,
  FR hub at (0.405, -0.158, 0.081): the rim is on the plank's dug-in end (x 0.40). Same signature as s183 (a vertex
  inside a triangle not yet in the contact set -> normal_potential Inf -> Armijo never passes again).
  WHICH CONTACT (s193, s.energy index 3194 = point 797 slot 2): NOT the wheel on the plank: a bottom-rim vertex of the
  FRONT JAR (mesh 22, 32-gon) inside DECK BOARD mesh 12 (board 5, x 0.004-0.079). The jar stands across the 8.6 mm gap
  between boards 4 and 5; when the wheel lurches up the plank the jar slides and its rim vertex dips into the gap and
  meets the board's SIDE face edge-on. Next: why BodySolver's CCD (body_ccd_bound!) lets that vertex through.
- TRIED s193, NOT IT (reverted): body_pair_ccd testing EVERY triangle in reach (BVH walk) instead of near_triangles'
  two, plus 'crossing inside the triangle' filter: still Inf, frozen even earlier (t ~1.3, x 0.17; cartbody-s193-b.jls).
  So the vertex-face CCD is not the hole. Next suspects: the jar vertex already inside at the START of a step (g0 < band
  skips it: penetration from the Newton iterate, not the line search), or an edge-edge crossing (no EE CCD at all),
  or the explicit sand loads jolting the frame; test by butting the deck boards (no gap) and by zero push.
- s194 HYPOTHESIS (free time, reading dev/PrintSim, not yet tested): island_energy SLOT 2 is the TRIAL energy, not
  the base. The Inf contact is the vertex's slot 2 (a second triangle = board 5's SIDE face, picked by near_triangles
  while the rim vertex hung in the gap; 32-gon rim spacing 11.8 mm > 8.6 mm gap, so a vertex can drop in). body_gap's
  pseudonormal sign is valid only for the CLOSEST triangle: once a trial moves the vertex up over board 5's top edge
  (dx into the board > dz above it), body_gap vs the side face turns negative though nothing penetrates -> Inf -> 12
  halvings never pass -> base pose kept every step = freeze. find_body_contacts' line 426 guards this at the base only.
  Test: r4 runs to t 1.38 (push 150 N from 0.3, R.planks); then step and print point 797's slots + gaps at base/trial.
- Still: movies/cartbody_still.jl (pose_jar_cart!(...; solved) takes the frame pose; wheels and jars by their own).
- The jar nearest the back slid 2 cm back on the deck during the push (x rel -0.235 -> -0.256).

## What exists to start from
- physics/plankdrop.jl, physics/climbgrab.jl: PrintSim BodySolver in use (planks on sand, CCD, s184).
- physics/sandfield.jl (SandField: press!, slump!, wheel_under, plank_rest), physics/wheelsand.jl (Bekker/Wong-Reece wheel, towed, foot).
- physics/steer.jl: the jar cart's masses (M_CART 10.6 kg, M_JAR), rims r 0.10 b 0.03, track 0.32, base 0.48.
- plugins/cartcord.jl: the drawn cart (ck_wheel, CK[:parts]); movies/downhill_still.jl pose_jar_cart! (thin glass jars s192).
- Critic's warning: the first session has to show a corner lifting on a plank and a jar sliding, or it ends as a tipped-cart wreck and an unfinished solver.
- Second passed idea s192 (not started): slide the belt along stepped cones (Reynolds creep, capstan limit, fork pushes the belt physically).

## s196 plan: Drive it on the jars (passed s195)
- PrintSim motors.jl has only add_stepper! (rpm commands), no DC motor. Route like rim_load: each step read the rear
  wheels' spin relative to the frame (body_motions w . axle), solve the circuit (jars' Plante EMF, internal R, winding R,
  back-EMF k*omega) for I, then set_load!(wheel; torque = +k I a) and the reaction -k I a on the frame (set_load! on
  the frame adds to the push: sum them). Explicit torque: cap it like rim_load's soil torque (stop/never reverse slip).
  Drain the jars by I*dt (Plante). A dune: tilt the gravity or give hsand a slope (rim_load reads hsand under each rim).
