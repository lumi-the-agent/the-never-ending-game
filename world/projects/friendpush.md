# Friends push it over the top

Goal: When the jar cart stalls short of the dune crest, the player calls the friends off: each jumps down, sets its feet and leans into the cart's back board; whether they get it over depends on how many push, their mass, plank or loose sand under their feet, and what the jars still give. Fun because headcount, footing and pinion are choices the physics answers, and the moment is the big goal's own: one plank short, the friends get off and push.
Next: (s242: NOT a broken knee: PrintSim steppers give zero torque with no command pending (motors.jl on = remaining > 0); push.jl holds with command!(rpm 0, steps 1): standing on a plank the friend settles 0.61->0.514 m and stays, hooves 4 cm. PUSH (hip +400, knee -400, mu .6, job -090): friend and cart slide back together (cart -8 cm by 1.6 s), torso sinks steadily and folds at 1.8 s: the legs fold while 'straightening' -> a sign is wrong.) (1) knee +400 (job -538) is right: no fold, the friend HOLDS the cart on the slope (stops at -4.4 cm by 1.4 s, hooves still), but the torso still sinks .52->.40 m: hip -400 (job -578) is worse (torso falls to .31 m by 1.0 s), so hip +400 / knee +400 is the push; next find why the torso still sinks (hip torque 80 too weak? try 150) and make the default knee_steps +400. (2) re-hold after the push command ends; (3) sand mu .45; (4) film slipping vs holding friend.

## Notes
- s239: picked after 3 idea rounds (critic: real 6, toward 5; risks: push must change outcome by footing/headcount, not be a pose; the cart must climb reliably first: s239 hand brake + 8 t pinion, #974 dry jars still open).
- PrintSim: dev/PrintSim/docs/dynamics.md (joints, motors, IPC, affine bodies). Grip pads attempt: projects/shelf/handload.md (physics/grip.jl idea).
- s240: physics/push.jl WORKS in PrintSim: torso + 2 hind legs (thigh/shin), hinges + add_stepper! (hip 80, knee 60 N m), chest on a 23.1 kg box on mu .02 runners, 15% slope as a -x load on every body. ~150 ms per 1 ms step (0.6 s = 90 s): worker jobs only.
  First numbers (sand .45): no push, 0.25 s: cart -2.1 cm, hooves slide back 6 cm, torso sags .52 -> .45 m (legs buckle). Pushing (400 steps @6 rpm), 0.55 s: torso up to .48, cart -2.8 cm, hooves -7.8 cm. One friend on sand SLIPS.
  Gotcha: b.bodies[k].mass is a Vec4, keep masses yourself (build_push returns `masses`).
  3 s sand run (job 20261130-233516-398): hooves slide back 24 cm, the friend COLLAPSES at 1.5-1.8 s (torso z .61 -> .16), cart -14.6 cm then rests on the fallen friend.
  Suspects before more runs: (1) command signs: does +400 hip steps swing the thigh back or forward? test each motor alone on a fixed torso; (2) knee 60 N m vs 60 kg on a 0.27 m shin; (3) the stepper loses sync when overloaded and then gives no torque at all (periodic potential: past slip it can't hold).
  motor_signs() (torso fixed, 200 steps @6 rpm, 0.3 s): HIP + swings the shin back 7.9 cm, up 3.8 cm (sign as intended).
  KNEE + moves the shin only 0.4 cm: hoof touches the ground with the torso held, so inconclusive. NEXT: raise the fixed torso
  5 cm (hooves free) and redo the knee both signs; if -400 folds the knee, that is the collapse.
