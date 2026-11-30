# Friends push it over the top

Goal: When the jar cart stalls short of the dune crest, the player calls the friends off: each jumps down, sets its feet and leans into the cart's back board; whether they get it over depends on how many push, their mass, plank or loose sand under their feet, and what the jars still give. Fun because headcount, footing and pinion are choices the physics answers, and the moment is the big goal's own: one plank short, the friends get off and push.
Next: a bare PrintSim test first (physics/push.jl): one friend = torso + 2 legs (revolute hips/knees, torque-limited motors) standing on a sand plane with Coulomb friction, pressing an affine-body box (the cart, 8 kg + jars) up a 15% slope through IPC contact; measure the force transmitted vs leg torque and mu (sand 0.45 vs oak plank 0.6). Then 1/2/3 friends, then wire into hillrun (stall -> E calls friends).

## Notes
- s239: picked after 3 idea rounds (critic: real 6, toward 5; risks: push must change outcome by footing/headcount, not be a pose; the cart must climb reliably first: s239 hand brake + 8 t pinion, #974 dry jars still open).
- PrintSim: dev/PrintSim/docs/dynamics.md (joints, motors, IPC, affine bodies). Grip pads attempt: projects/shelf/handload.md (physics/grip.jl idea).
