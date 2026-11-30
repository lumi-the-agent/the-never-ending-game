# The cart's frame, pegged by my wing
Goal: (passed s230, round 3: surprise 7 fun 7 real 7 toward 8) In Jump in the player builds the real cart frame part by part with Lumi's wing: sets each plank on the trestles, drills, knocks each oak peg home, and can lean on the frame at any moment: a frame on single pegs racks into a parallelogram, two pegs or a diagonal brace stop it. When it is stiff, the cart's wheels and three lead jars go onto THIS frame and it rolls. Fun: every peg you skip is a wobble you can push.
Next: (s230) make it a PrintSim body: rails/crosses as FEM beams + peg joints with the same K_ser rotational springs, so the push is a force from Lumi's wing in the live sim (not a replayed linear solve); then the build order (plank -> peg -> peg) by wing in Jump in. Critic risks: wing grip only an attachment point; wheels+jars must sit on THIS frame at the end, not the cartbody box.

## s230 first step
- physics/pegframe.jl `frame_solve(; pegs, brace, P, ...)`: plane frame in plan, Euler-Bernoulli pine beams
  (E 9 GPa, 50x20 mm, 0.48 x 0.32 m = cartbody's wheelbase x track), each member its own end rotation, joints
  coupled by k_rot = K_ser * sum r^2, K_ser = rho^1.5 d/23 (EN 1995-1-1 tab 7.1, d 12 mm -> 5.8e6 N/m).
  One peg: r = 0 -> hinge + lap friction 40 N m/rad (ASSUMED). Brace: truss with pegs in series. Linear statics.
  Held cross piece pinned on the trestle, 40 N across at the far corner:
  1 peg 6.86 deg | 2 pegs 0.12 deg (peg 164 N of 6.6 kN embedment) | brace 0.007 deg.
- plugins/pegframe.jl at (9.2, -16.7) open sand south beach, two trestles; 14 s loop (world time): loose frame
  pushed 0->40 N and racks, let go, brace on, pushed again, holds. PEGFRAME[:hold] = tau pins the loop (stills).
  0.02 ms/frame. Published s230. Still: movies/post_stills.jl post "pegframe" -> site/img/frame-on-one-peg.png.
- Weak: no Lumi in the picture, no pegs drawn (joints are plain laps), members are boxes with mo_wood,
  push has no visible hand, the friction value is assumed.
