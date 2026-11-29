# Shove it out of its own rut

Goal: (s197, the strongest of 3 rounds: like 4, surprise 6, fun 7, real 6, toward 6) The cart has run off the end of the planks the player laid and sits in the rut it cut, its drum humming but too weak to climb out. The player gets behind it and holds the push: past what its hooves can grip they slide and dig a scuff; pushing in time with the drum rocks it forward; friends each add only what their own feet hold. Getting it unstuck is a small physical puzzle you get better at, and where you lay the planks decides where you end up pushing.
Next: s199: (1) pick the side camera from media/s198/shove-push-raster-a/b.png and film the push (cartbody_still film = k range, pusher follows the cart: move the Lumi placement into pose_bodies!); (2) the planar cart live in Jump in (E drum, hold Q push, pusher force falls with speed); (3) ruts drawn from rut[:z]; (4) a :push body that bends its legs, not only pitch (critic: a tilted rig reads as a toy); (5) retake the missed post "Off the end of the planks".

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
