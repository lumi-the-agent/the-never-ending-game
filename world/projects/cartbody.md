# The cart is one body all along

Goal: (passed s192, round 2: surprise 7 fun 6 real 8 toward 8) The player drives and pushes a cart that is a real assembled body: an oak frame, four wheels on axle joints, the three jars as loose loads on the deck. It sinks, rolls, slews and tips because PrintSim solves it on the sand: a plank under one wheel lifts that corner, a steep traverse rolls it over, the jars slide and topple when it lurches. This is the big goal's "it drives because the parts do".
Next: s194: (1) the freeze: the FRONT JAR's rim vertex ends inside deck board 5 (s.energy Inf, t 1.401); checking all triangles in body_pair_ccd did NOT fix it (reverted), so test with butted deck boards / zero push / was it inside at the step's start; fix it in dev/PrintSim. (2) the picture FIRST, early: a flat open spot, raster before trace (s193's three cameras on the DH line all failed, post withdrawn), then a film of the solved run.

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
- Still: movies/cartbody_still.jl (pose_jar_cart!(...; solved) takes the frame pose; wheels and jars by their own).
- The jar nearest the back slid 2 cm back on the deck during the push (x rel -0.235 -> -0.256).

## What exists to start from
- physics/plankdrop.jl, physics/climbgrab.jl: PrintSim BodySolver in use (planks on sand, CCD, s184).
- physics/sandfield.jl (SandField: press!, slump!, wheel_under, plank_rest), physics/wheelsand.jl (Bekker/Wong-Reece wheel, towed, foot).
- physics/steer.jl: the jar cart's masses (M_CART 10.6 kg, M_JAR), rims r 0.10 b 0.03, track 0.32, base 0.48.
- plugins/cartcord.jl: the drawn cart (ck_wheel, CK[:parts]); movies/downhill_still.jl pose_jar_cart! (thin glass jars s192).
- Critic's warning: the first session has to show a corner lifting on a plank and a jar sliding, or it ends as a tipped-cart wreck and an unfinished solver.
- Second passed idea s192 (not started): slide the belt along stepped cones (Reynolds creep, capstan limit, fork pushes the belt physically).
