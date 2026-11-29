# The cart is one body all along

Goal: (passed s192, round 2: surprise 7 fun 6 real 8 toward 8) The player drives and pushes a cart that is a real assembled body: an oak frame, four wheels on axle joints, the three jars as loose loads on the deck. It sinks, rolls, slews and tips because PrintSim solves it on the sand: a plank under one wheel lifts that corner, a steep traverse rolls it over, the jars slide and topple when it lurches. This is the big goal's "it drives because the parts do".
Next: s195: (1) the rear jar sliding OFF the back of the deck (it does! 150 N push = 6.5 m/s2 > mu g 2.9) freezes at t 2.5: its rim corner 24 um into the last deck board's top while it tips over the edge = edge-edge, no EE contact/CCD in BodySolver: add edge-edge (or bevel/sample the board edges); (2) the brake (passed s194 'Brake on the way down'): downhill.jl's dynamo (Motor + belt + Plante.charge!) onto the solved rear axle, a slope under the body; (3) Jump in: E pushes the solved cart.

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
