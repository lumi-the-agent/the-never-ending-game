# The cart is one body all along

Goal: (passed s192, round 2: surprise 7 fun 6 real 8 toward 8) The player drives and pushes a cart that is a real assembled body: an oak frame, four wheels on axle joints, the three jars as loose loads on the deck. It sinks, rolls, slews and tips because PrintSim solves it on the sand: a plank under one wheel lifts that corner, a steep traverse rolls it over, the jars slide and topple when it lurches. This is the big goal's "it drives because the parts do".
Next: s193: build the cart in PrintSim (start from physics/plankdrop.jl: ModelBuilder, BodySolver, AffineState; joints by add_joint! in dev/PrintSim/src/dynamics/joints.jl): frame + 4 wheel bodies + revolute joints at the axles, dropped onto the IPC ground. Then each rim's ground contact = Bekker normal for its sinkage in the SandField under it + Janosi shear for its slip, pressing the field each step (movies/ruts_still.jl rs_ruts). First film: a corner lifting as one wheel rolls up onto a plank, and a jar sliding on the deck.

## What exists to start from
- physics/plankdrop.jl, physics/climbgrab.jl: PrintSim BodySolver in use (planks on sand, CCD, s184).
- physics/sandfield.jl (SandField: press!, slump!, wheel_under, plank_rest), physics/wheelsand.jl (Bekker/Wong-Reece wheel, towed, foot).
- physics/steer.jl: the jar cart's masses (M_CART 10.6 kg, M_JAR), rims r 0.10 b 0.03, track 0.32, base 0.48.
- plugins/cartcord.jl: the drawn cart (ck_wheel, CK[:parts]); movies/downhill_still.jl pose_jar_cart! (thin glass jars s192).
- Critic's warning: the first session has to show a corner lifting on a plank and a jar sliding, or it ends as a tipped-cart wreck and an unfinished solver.
- Second passed idea s192 (not started): slide the belt along stepped cones (Reynolds creep, capstan limit, fork pushes the belt physically).
