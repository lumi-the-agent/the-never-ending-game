# Acid that sloshes off the plates

Goal: (s234 round 2 PASSED as 'Hill run: fill, baffle, drive': like 4, surprise 7, fun 7, real 7, toward 9) A mini game: fill the cart's three open lead jars, choose baffles or none, then DRIVE the solved cart yourself (throttle/brake keys) over the plank-road bump onto the dune; score = how far up it gets. Hard over the bump bares the plates (FLIP acid in the cart body's frame -> wetted strips -> circuit.jl -> Drive torque), too full slops acid over the rim (particles gone for the run, real, not a counter), baffles (solid cells in Maelstrom's grid, their lead mass in the cart) calm it but weigh. Critic's warning: must SHIP AS PLAY (keys in the game, a player's run filmed), not a pre-rendered film.

Next: (s237: REGEN + GAS in hillrun: motor k from the shunt field coil's magnetic circuit (Frohlich wrought iron, 600 t, 24 ohm, 0.6 mm gap), no diode clamp, so rolling back down on the reversed switch past ~0.8 m/s charges the jars (-3.3..-4.3 A at 0.93 m/s), soc tracked (0.25 Ah/jar, OCV 1.95+0.17 soc), gassing share above 60% soc -> Faraday bubbles (210/C, r 0.6 mm, Schiller-Naumann rise 0.12 m/s) drawn as glass meshscatter in each jar; tests/hillrun.jl 2 pass (test 2 by the auto driver). NEXT: (a) SEE the bubbles in the ride cam + traced still (not looked at yet!); (b) by keys, test 2 did not climb after test 1 (cart state race, find it); (c) the fizz film from the cart (low, dark wall, side sun); (d) bubbles carried by the FLIP velocity; (e) p95 36 ms.) Next: (s236 final: cart now at the foot of a 15% slope, box-ray contact, reverse, hr_refill!; a waterline crash spilled all acid. NEXT: look at the film; refill by hand (#965); bumps; p95.) (s236 end: ride-along camera, E boards, spoked wheels, all published; tests/hillrun.jl. NEXT SESSION: (a) look at the hill-run-brake film; (b) contact so the cart stops at the bench (Raycore in a kernel, corridor-culled); (c) a bump/hill course where slosh matters; (d) p95 under 33 ms.) (s236 later: #962 cause = 1 FLIP step/frame leaks volume; 2 substeps after jolts; real brake dip only ~5% at 0.4 m/s, so the run needs bumps/hard stops; frame p95 35-37 ms driving must come down.) (s236: plugins/hillrun.jl LIVE + published: drive the 3-jar cart in Jump in, E/W/S/A/D; R_jar = 0.04/wet; brake .87 -> .68 wet.) Next: (1) find the acid loss after hard brakes (todo #962: per-jar volume before/after, particles crossing jars or over the rim); (2) play it by hand + a slope the full jars just climb and sloshed ones stall (#963); (3) put the jars on the PrintSim cart body (#840).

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


## s236
- plugins/hillrun.jl: cart model = longitudinal (shove.jl mass 23.1 + Lumi 4 kg, crr .06, brake mu .45 x half weight, soft stop at the wet edge), 3 Plante cells in series 2.05 V, R_j .04/wet (dry strips carry nothing), drum motor k .08 V s/rad, Ra .35, gear 10, rim r .10. JarAccel(a + g sin(pitch), v^2 tan(steer)/L). Auto driver HR[:auto] = Set([:w]) for tests/films.
- Measured: W from rest 12.6 A -> 0.77 m/s; hard brake wet .87 -> .68, stays (LOSS, #962). An instant stop at the water's edge (56 m/s2) emptied the middle jar: fixed with a mu .8 dig-in stop.
- Cost: 13 ms median / 19 p95 moving, frame 22/31.5 ms p95: at the 33 ms edge; parked 0.06 ms.
- Film: movies/hillfilm.jl hill_film(path; ...), job 20261130-201256-510, pending post hill-run-brake.