# Shove it out of its own rut

Goal: (s197, the strongest of 3 rounds: like 4, surprise 6, fun 7, real 6, toward 6) The cart has run off the end of the planks the player laid and sits in the rut it cut, its drum humming but too weak to climb out. The player gets behind it and holds the push: past what its hooves can grip they slide and dig a scuff; pushing in time with the drum rocks it forward; friends each add only what their own feet hold. Getting it unstuck is a small physical puzzle you get better at, and where you lay the planks decides where you end up pushing.
Next: s202: (0) LOOK at site/films/shoulder-to-it-f.mp4 (job 20261129-132832-423-clip: Snootle standing, static cam s0 7.8 eye_off (3.6,-0.9,1.1) look (-0.9,0,0.40), frames 100:214 at 20 fps, Lumi watching up the hill) and the critic's word on the retake in 'Shoulder to it'; (1) GROW THE CART to the friends' size (frame ~1.6-2 m, wheels, mass) and re-solve cartbody/shove at that size, the piglet stays 1 m; (2) the shove live in Jump in (todo #840/#847); (3) the leg seams (dark stitch lines at the makeover legs' tops). shoulder-to-it-e.mp4 is a dud (Lumi in front of the lens).

## s197: the model (physics/shove.jl)
- shove(; planks, seconds, gear, drain, push(t, st), m_push, hoof, mu_hoof, plank_under) -> (; log, rut, front, hoofmax_sand, plank_hold).
  A PLANAR vehicle (x, v; heave and pitch quasi-static from the 4 rims' heights), because the PrintSim body costs 0.12 s per
  1 ms step (r1, s197): far too slow to play live. Each rim reads plank (crr 0.004) or dry sand (WheelSand: towed front rims,
  driven rear rims from a slip table of WheelSand.wheel(W, i)); the drum/belt/jars of cartdrive.jl drive the rear axle
  (the Drive body copied inline: a `drive_step!(D, ωa, dt)` shared with cartdrive.jl would be cleaner).
- RESULT (R1, gear 10, full jars): 0.27 m/s on the plank; the front rims leave its end at cart x 0.76, sink 4.1 cm,
  pitch 7.3 deg nose down, STALL at x 0.784: two towed front rims in dry sand need 2 x 25.5 N; the belt slips at 44.6 N =
  17.8 N at the rim; drum at 1.7-1.9 A, belt slipping. A 60 N push (ramp 40 N/s from t 6) frees it at ~40 N (t 7), it
  rolls to x 1.29 where the rear rims leave the plank too and stalls again (60 N is not enough with 4 rims in sand).
- SURPRISE: a 30 kg pusher's two hooves (6x6 cm) hold 183 N in dry sand (Janosi shear + Rankine ridge) but only 147 N on an
  oak plank (mu 0.5): the plank under the hooves does NOT help, against the pitch. One pusher is plenty for one stall;
  the puzzle needs a heavier cart, deeper sand (wet/soft) or a lighter pusher (Lumi's own mass?): find the real numbers.
- Poses for movies/cartbody_still.jl: shove_poses(R) (defined in the session, move into shove.jl) -> physics/data/shove-s197-a.jls.
- Not done: multi-pass compaction, rocking (the Wong-Reece shear builds with slip, so a cart that moves needs less?),
  the pusher drawn, live play.

## s197 side piece: plugins/foucault.jl (published)
- A Foucault pendulum at (5.5, -19): brass bob 4.45 kg, 2.4 m cord, oak tripod; gravity + sphere drag + Coriolis at
  48 deg N (11.2 deg/h). Runs in the sandbox (system foucault.Foucault in the frame times), published. NOT looked at:
  the sandbox camera eval failed (Main.GAME undefined); s198: screenshot it, check the tripod stands on the ground.

## s198: the push
- shove() with push = pushf (physics/data/shove-s198-push.jls via shove_poses): stalls x 0.784 at t 4.03; push from +0.6 s,
  wants 260 N x (1 - v/1.2): a pusher cannot push harder than it can keep up (first run without it: 183 N forever, 11 m/s).
  Hooves hold 76-117 N (no slide), cart out of the rut and on at 0.7 m/s.
- movies/cartbody_still.jl pusher = true: Lumi behind the deck, action :push (registered in the script), extra = lean
  atan(Fp / (30 g)) (16.5 deg at t 5.0). Lumi is ~4x the cart's height: the cart reaches its knees.
- The cart's axis on the DH line runs along p (side), forward = -p, NOT along d: a camera offset along d sees it side on.

## s199: a body that really pushes
- Engine (bird.jl, species.jl): `:push` is an engine action now. Lumi's legs are three pieces each (thigh to the knobbly
  joint at z 0.42, the shaft, the foot below z 0.075); `push_leg` solves a two-link IK in the leant frame: hip dropped by
  the crouch, ankle planted `back` m behind the hips, staggered by the gait phase, foot flat. Upper body pitched 0.55 rad
  about the hips (bird_upper), heaving 3 rad/s; wings swung 1.4 rad forward onto the load. Tunables: NG.PUSH_POSE[].
- The heading bug of s198: NG.DRAWN_YAW eased the yaw (0.08 rad per sync without a step). Snap it in stills/films.
- movies/cartbody_still.jl: place_pusher!() each frame: the breast's reach below push_z (0.40 m) ahead of the feet is
  measured in the very pose, Lumi stands so it meets the deck's back edge; phase pi/2 + stride * distance; follow = true
  moves the camera with the cart. Side camera on this line: eye_off (-2.6, 0.2, 0.75), look (0.15, 0, 0.42) (the cart's
  axis runs along d here: (0.1, 1.9) sat behind Lumi). Raster checks media/s199/push-legs-a..e.png.

## s200: the pusher is a piglet
- Lumi (1.7 m) is ~4x the cart: two posts missed on scale. shove.jl's pusher was always 30 kg with hooves, so a Snootle
  (the cart's size) pushes now: cartbody_still(...; pusher = "Snootle", push_part = :body, push_z = 0.30, watch = true,
  watch_off = (1.4, 0.45)) puts Lumi on the cart's far side watching (placed once, no glide).
- ENGINE (species.jl pose_parts!): `:push` on a species with Step legs = hooves planted, legs slant back by the lean about
  the hoof, body shifted forward by H sin(lean) (H = hip height = 2x leg centre z) and pitched QUAD_PUSH_PITCH[] (0.6) of
  the lean. Before: the whole body tipped about the ground under its middle (front sank, rump rose: media/s200/snoot-b.png).
  After: media/s200/snoot-c.png; traced 64 spp site/img/shoulder-to-it-c.png (t 5.2, Fp 99 N, lean 18.6 deg).
- The DH line at s0 6 runs INTO the shed as the cart goes on (x grows toward it): films need s0 >= 6.9 and <= ~1.3 m travel.

## s201: the pig stands; the cart is the toy
- Engine fix seen: media/s201/snoot-push-a.png (raster, t 4.5): four legs under the body, no torn hind leg, belly up.
  t 4.5 is still the stall (Fp 0): shove-s198-push.jls pushes from ~t 4.6 (Fp 87 N at 5.0, 110-117 N after).
- Scale: friends are ~1 m (plugins/makeover.jl HEIGHT), the solved cart's wheelbase 0.48 m. The big goal carries three
  pony-sized friends, so the cart grows (re-solve with a ~1.6-2 m frame), the pig stays. The camera on the pig's side
  hides the cart behind it: shoot from the cart's far side or high and 3/4 behind.
