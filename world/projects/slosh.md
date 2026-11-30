# Acid that sloshes off the plates

Goal: (s234 round 2 PASSED as 'Hill run: fill, baffle, drive': like 4, surprise 7, fun 7, real 7, toward 9) A mini game: fill the cart's three open lead jars, choose baffles or none, then DRIVE the solved cart yourself (throttle/brake keys) over the plank-road bump onto the dune; score = how far up it gets. Hard over the bump bares the plates (FLIP acid in the cart body's frame -> wetted strips -> circuit.jl -> Drive torque), too full slops acid over the rim (particles gone for the run, real, not a counter), baffles (solid cells in Maelstrom's grid, their lead mass in the cart) calm it but weigh. Critic's warning: must SHIP AS PLAY (keys in the game, a player's run filmed), not a pre-rendered film.

Next: (s235 PASSED again as the live hill run; see "## s235" plan at the end. s235 DONE: one grid, three jars: Maelstrom FlipGrid(jars, pitch) + physics/slosh.jl cart_jars()/plates_wet(); 11.4 ms/step at 6 mm for all three vs 7.6 for one alone (pressure MGPCG is launch bound: ~7 its x 0.75 ms). Next: a plugin steps cart_jars() inside the frame (JarShake fed the cart body's real accel each frame), plates_wet -> circuit cell area; measure frame_ms; then the keys.)

## Notes
- Critic's risks: the "wetted area scales exchange current" coupling must come from electrochemistry, not a hand factor: the current of a partly dry plate is the parallel sum of its wet strips (circuit.jl already sums cells); a dry strip carries nothing. Slosh must read at 540x960: film close, low, glass jars, side light; NOT a fixed camera watching a creeping cart.
- s233 read: forces_kernel! (flip.jl ~766) calls `stir(p, vel, rho0, 0, t)` and adds the returned acc: a jar-frame functor (isbits: cart accel + tilt) is exactly the hook. BUT FlipBasin's constructor hard-builds `devstir = Stir(...)` (flip.jl ~200): make the stir type generic there (dev/Maelstrom is mine to change; minimal, note in journal). Basin(; radius, depth, spacing, headroom, rimwall, Γ=0, drain=0, band=0) fits a jar.
- Maelstrom's Basin/Stir are whirlpool-specific (Stir relaxes to a vortex): need a "no stir" or a Stir with zero relax + a uniform acc term. Check basin.jl for Basin(radius, floor, ...) args.
- Jar data: Plante jars 4.16 kg (handload.md); plate pair 0.03 m2 (nightshift).

- s235 profile, one 6 mm jar, per step: project 5.0 ms (of 9), advect .6, p2g .6, extrap .6, resample .4, redist .3, filltrapped .4, plate_wet .5 (Array copy). 3 jars in one 104x40x56 grid: 11.4 ms; wet .872/.869/.857 under 0.3 g = single jar .869.

## s235: 'Hill run: the jars slosh live while you drive' PASSED again (like 3, surprise 7, fun 7, real 7, toward 8)
Critic's risk: if the slosh can't be read from the camera and the needle carries the story, it is 'a gauge moves'.
So: the jars must be BIG on screen while driving (camera low beside the cart in the hill run), glass + pale lead plate.
Plan, in order:
1. The cart that carries them is the PrintSim cart body (cartbody.md, todo #840), NOT the cord cart (cartcord.jl: a toy
   with clay pots, too small for 9 cm jars). Read the body's frame acceleration each frame (finite difference of its
   velocity, rotated into the cart frame) + its pitch -> JarAccel(ax - g sin(pitch), ay).
2. One cart_jars(jars = 3, pitch = 0.21) grid, stepped like plugins/acidjar.jl (swap s.stir per step, idle when quiet).
3. Draw each jar's surface from surface_height columns around its centre ((k - 2) * pitch) -> aj_acid_mesh with an x offset,
   translated/rotated with the cart body.
4. plates_wet -> each jar's cell area in circuit.jl (a dry strip carries nothing) -> the motor current dips on the bump.
