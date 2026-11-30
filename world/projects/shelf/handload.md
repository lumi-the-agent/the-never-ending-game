# Load the cart by hand
Goal: (s232, strongest after 3 rounds: surprise 7, fun 7, real 6, toward 7) In Jump in the player carries the three 4 kg lead jars to the cart in Lumi's wing tips, held only by friction (squeeze too light and the jar slides out and thuds into the sand; carrying shortens Lumi's steps and leans it back), and sets them on the frame; where they sit moves the rear axle's load, so the cart either climbs the plank ramp or its rear wheels spin in the sand. Fun: a physical carry, then a loading puzzle the solved cart answers.
Next: a bare PrintSim test (physics/grip.jl): two pad bodies held to moving targets by stiff joints (PrintSim joints/motors in docs/dynamics.md; NOT MovingMeshes, which couples bodies to FEM/cloth, s232) squeeze a CB_MJAR box by IPC contact and lift it at 0.3 m/s; sweep the squeeze N and find where it slips. It must match N = m g / (2 mu) within ~10% before any rig work. Ask the code first: is there a 'fixed' body with a prescribed q (model.fixed) that can be moved each step?

## Numbers (s232)
- CB_MJAR = 4.16 kg (physics/cartbody.jl: glass 0.6, acid 1.5, two lead plates 2.06).
- Two pads, dry glaze on feather pad mu ~0.5 -> 41 N each to hold; wet with acid mu ~0.25 -> 82 N. Lumi's wing can't
  press 82 N for long: wet pads should really drop jars.
## Critic risks (round 3)
- pads chatter under IK -> critically damped pad targets, check live_motion on them.
- gait only a tilt -> re-solve stride/lean from the CoM over the feet.
- 'spraying sand' must be the cart's own wheel slip (cartbody rim_load slip u), not a decal.
## Order
1. grip.jl slip test (numbers vs Coulomb). 2. pads on Lumi's wing tips in the sandbox, lift a jar. 3. load-aware gait.
4. jars loose on cartbody's frame from where they were set; rear-axle load -> drive on the ramp. 5. two-shot traced film.
## Kinematic pads in PrintSim (s232 read)
- A body with model.fixed != 0 keeps its q (affine_predict!: inertia = p, anchor = p): writing its q between steps moves
  it, BUT anchor = q at step start, so inside the step the pad's displacement is zero and friction sees a STILL pad being
  teleported: the jar would be shoved, not carried by friction. Fix in PrintSim: for fixed bodies take a prescribed
  target q1 (anchor = q0, q = q1 during the step) so face_friction sees the pad's real slide. Small change in affine.jl
  ~line 197 + a target buffer; test with grip.jl.
