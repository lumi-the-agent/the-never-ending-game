# The night's wind drives the morning cart
Goal: (passed s184, round 3: surprise 7 fun 7 real 7 toward 9) At dusk the player sets the windmill by the pots (how much canvas, reefed or full) and leaves it on the jar; the mill turns all night in the island's real gusts; at dawn the player switches the cart onto that jar and it drives along the plank road exactly as far as the night's charge carries it, then slows and stops beside the plank that marks the record. Too much canvas: a gust over-speeds the mill and the sails flog; too little on a calm night: the cart barely leaves the pots. A choice today, answered by tonight's weather, played out by the cart tomorrow.
Next: s190 THE WORKS ARE DRAWN (plugins/windmill.jl wm_works!/wm_works_pose!, published): 48-cog oak wheel on the windshaft at the front wall (x -0.94), the drum motor's own bench model on an oak shelf under it with a 48/G-cog pinion, brushes spark when the solver's commutator does, leads into a glass jar with two lead plates; retake film job 20261129-025031-193-clip (works close 5 s, cut to wide) -> retake_post run 025045-612 swaps it into hear-the-mill-find-its-wind. WATCH it. NEXT: a load that draws the jar (glowing wire or the cart's run via Plante.discharge!); pinion should slide, not the whole drum, when G changes; check the 16:1 gale scream.

## Critic's risks (s184)
- The WaterLily box at the rotor must survive a whole night in the human's game and stay fast (the land yacht's sail server: 6 ms/step, its own process).
- The cart's stop must come from plante.jl's REAL capacity, never a number fitted to look right.
- The dawn film must not be the cord cart rolling down the same planks again (new place, new framing, the jar on the deck).
- The dusk sails must really flog in real gusts, or it is one more device left running at dusk.

## Parts that exist
- Generator: physics/motor.jl drum motor run backwards (EMF from speed, back torque I*kt).
- Jar: physics/plante.jl (Tafel split solid vs gas, capacity), projects/plante.md.
- Circuit: physics/circuit.jl. Cart: physics/cartcord.jl Sim + step!, plugins/cartcord.jl (shelf/cartcord.md).
- Solved sail flow: physics/sailflow.jl (Sail3D box hugging the sail, sail server in its own process, NOTES 'SAIL SERVER').
- Planks: projects/planks.md (PrintSim drops with the s184 CCD cap).

## s184 RomeoDB: what exists for the wind
- AtmosphericModels.jl (OpenSourceAWE, the same group as the AWE tether physics/rope.jl came from): WindField,
  calc_turbulent_wind, get_wind = a 3D turbulent wind field for kites/turbines. FIRST CANDIDATE for physics/weather.jl's
  gusts (check its spectrum, cost, whether it needs pre-computed field files, and if it runs per frame).
- FLORIDyn.jl (wind farm wakes, dynamic), SurfaceFluxes.jl (Monin-Obukhov surface layer: log wind profile at hub
  height from roughness), Breeze.jl (GPU atmospheric LES, KernelAbstractions + Metal: maybe the island's own breeze).

## s185: the wind is one field (passed idea 'A gust you can watch cross the island and hit the mill')
- physics/weather.jl: Weibull synoptic days (Gaussian copula of a random-Fourier process, periods 1.5-12 d), night
  stable drop, afternoon sea breeze, Kaimal gusts (96 log-spaced components, fixed phases) as ONE field in space:
  Taylor frozen turbulence at Uc = U(5 m), each component tilted across the wind by a Cauchy wavenumber of scale
  12 f/Uc (gives the IEC coherence exp(-12 f dn/U) on average). GustField(U, z; Uc) precomputes amplitudes.
- Checks (day 31, 17 h): shore grass gust -> mill 20 m downwind at 4 m: lag 1.75 s (20/Uc = 1.77), cor 0.97.
  Lean across the meadow at one instant 15..80 deg (sd 11). Cross-wind cor 0.26 at 5 m, 0.03 at 15 m.
- plugins/wind.jl: each of the 517 tufts/flowers leans atan(0.04 U^2) by the wind where it stands (1.9 ms per
  update, every 2nd frame). WIND[:ms](t, z; x, y) for others. Published s185.
- Film: movies/gust.jl gust_film (day 31 17 h via setup adding a day), job 20261128-225106-015-clip ->
  site/films/a-gust-crosses-the-meadow.mp4, pending post pending/a-gust-crosses-the-meadow.json.
- s185 ROTOR IN THE GALE (temp env, Mill + Weather, day 31 17 h, mill at (10, 0), hub 4 m: 10.8 m/s, gusts 5.6..17.9):
  J = 61 kg m2 (4 oak arms 2 m x 8 cm + lattice/canvas), load k*Omega sized for lambda 2.65 at the MEAN wind.
  Torque follows the wind with NO lag; speed lags 3.7 s (tau = J Omega/Q = 6.2 s). The rotor FELL INTO THE STALLED
  BRANCH: mean 51.6 rpm (optimum 137), swinging 32..140 rpm as gusts kick it up and the load drags it down. Mean 330 W.
  => the load choice is real: too much load stalls the mill on the slow branch; the plugin needs the player to ease
  the load (fewer plates) to let it climb back. The sails' TORQUE surges at the gust, the speed over seconds.
- Gearing: the drum motor is cm-scale; at 50-140 rpm the mill needs the oak cog wheel + pinion (a-wheel-you-can-see-
  through) to step up into a generator. Size the generator from motor.jl's ke at the geared speed.
- s185 queued the mill BODY asset (post + cap + windshaft hub, no sails): job 20261128-225722-470-asset; the sails
  are built from parts (oak whips/lattice boxes + canvas planes) so they can turn and reef.


## s186: the mill stands (plugins/windmill.jl)
- Place WM_AT (5.0, -12.9): 1.7 m north of the pot row, no prop within 2.5 m. Hub 4 m, 0.95 m upwind of the post; the cap
  follows the wind's direction slowly (the miller at the tail pole), +x of the mill frame = downwind.
- Rotor posed ONLY by rotate!/translate! (qy * qrotation(x, -phi): anticlockwise seen from upwind). 0.22 ms per frame.
- STALL HUMP (sim, 4.6 m/s steady): from rest it settles at 8.6 rpm on the SLOW branch (Q0 8.8 N m vs bearing 7.7 N m);
  the fast branch (lambda 2.6, ~57 rpm, Q 25 N m) exists above a hump: a gust or a push gets it over. Sandbox with gusts:
  13.9 rpm. => a play hook: push the sails (Lumi's wing) or reef to get it going. Spin-up ~4 min (film warmup 240 s).
- Gale free-wheel ~200 rpm ALIASES at 24 fps (4 sails, 90 deg): film the gale only once the generator loads it.
- Look: the BODY is the generated asset 20261128-225722-470-asset at scale 4.6 (stub at 0.70 of its height -> hub
  3.2 m, WM_HUBX -1.50 clears stub -1.31 and eave -1.29); the drawn buck stays as the fallback for forks without it.
  Path traced: media/s186-mill-asset-traced3.png (film eye (2.0,-22.5,2.1) -> (4.8,-12.9,2.9)). Asset has a dark gash
  on its +y side (Trellis). The 8.6 rpm figure was simmed at a 4 m hub; at 3.2 m the wind is a little weaker.
## s187: the drum motor as the mill's generator (steady states, physics/mill.jl + motor.jl iron_drum_bench)
- Generator = iron drum bench run backwards: ke 0.052 V s/rad (mean |kt|), coil 2.0 Ohm (80 turns 0.7 mm, 159 g Cu),
  brushes 2x0.05, jar+cords 0.15, jar EMF 2.1 V. Load at the windshaft = G (kt I + 0.019) with I = (G ke Omega - 2.1)/R.
- IT DOES NOT LOAD THE MILL: fast-branch rpm at 4.6 m/s = 79.7 / 79.4 / 78.2 for G 6 / 10 / 16. The sails make
  90-250 W, almost all into the neck bearing (7.6 N m); the generator takes 1-3 W. The slow/fast branch is decided by
  the bearing and the push, NOT by how many plates hang on it (the s185 'too much load stalls it' needed a 330 W load).
- Cut-in (fast branch, EMF > jar): G 6 from ~4.6 m/s (2.6 V, 0.22 A); G 10 already at 3 m/s (2.4 V, 0.15 A).
- (CORRECTED below, s187 later: the drum is fan-cooled) THE LIMIT IS THE COIL'S HEAT: G 10 at 6 m/s = 1.6 A, 5.4 W in the coil; gale 10.8 m/s = 30 W. G 6 gale = 7.7 W.
  159 g Cu = 61 J/K: 7.7 W adiabatic is +100 K in 13 min (cotton/shellac goes ~110 C). Copper's R rises 0.39 %/K,
  which self-limits partly: model it (coil temperature state, cooling ~ h A dT) before trusting any overnight number.
- REEFING MAKES IT WORSE: a lightly loaded mill runs at its runaway lambda, which rises as the canvas narrows. Gale,
  G 6: full 200 rpm 7.7 W, half 231 rpm 11.4 W, quarter 247 rpm 13.7 W. Only these protect the coil: lift the pinion
  out of mesh, the brake on the brake wheel, or the tail pole turning the cap out of the wind. That is the miller's
  real dusk choice (and the critic's 'sails must flog' risk): set the gear and leave it, and a gale cooks the coil.
- Mismatch to decide: a 4 m rotor on a 2 W dynamo. Either many coils/jars on one wheel, a bigger wound dynamo (torque
  ~ volume), or the mill's surplus does other work. Check the cart's need in Wh (cartcord.jl) against 8 h x 1-2 W first.
- OPEN, decides the big goal's ending: the jar, not the wind, is the store. A dune run costs ~22 C (dune.md); the
  s182 formed jar holds 0.25 Ah = 900 C = ~40 runs, and one jar is 2.0 V where the cart ran on 5.2 V of pots (needs
  3 jars in series, each formed). 'Stops one plank short' is honest only if the cart's REAL draw with three friends
  aboard (mass into cartcord.jl, drum coil current and heat) meets a small, real capacity. Solve that before a film.

- s187 LATER, FAN-COOLED: the drum spins, h = 6.5 rad + 0.133 Re^(2/3) Pr^(1/3) k/D (D 54 mm), 33-98 W/m2K. 20 min coupled
  rotor+dynamo, steady coil surface / hot spot inside the bundle: G6 gale 24/27 C; G10 gale 40/52 C; G16 4.6 m/s 25/29 C,
  8 m/s 47/65 C, gale 68/102 C (cotton+shellac ~105). So only 16:1 in a gale scorches: high gear = charges from light wind
  but needs lifting in a gale. Adiabatic 'cooks in 13 min' above was wrong.
- s187 THE JAR: fresh plates on one polarity hold 0 mAh however long (the negative never forms spongy lead), so the mill
  needs plates formed by swaps first (six hourly swaps from the pots: 246 mAh, 1.1 s at dt 5, use dt 30 in a plugin).
  A formed pair is FULL in plante.jl (no discharge state): the dynamo's current all goes to gas (4.3 V: 0.58 A, 6 cm3/min;
  6.5 V: 1.5 A, 16 cm3/min). Fresh/full cell stands at ~2.58 V at small current, not 2.1. Plante.form one step 0.24 ms.
- s187: the model assumes a CUTOUT (no reverse current): without one the jar runs back through the coil in every lull
  (2 V / 2.3 Ohm = 0.9 A: a 246 mAh jar flat in ~17 min). A real part to build (a ratchet contact or a relay), not a given.

## s187 ideas rounds (none passed)
- R3 critic: "Ride the gust from the shore to the jar" real 7 toward 7 alike 5 (x0.46): the daylight oner moving at Uc is the first new form; risks: patch unreadable from height, sails quicken from the gust not the gear, scorch must show. "Listen to the night wind" alike 3, real 6, toward 5: the critic's strongest -> taken for s188 (todo). Both need the drum motor's OWN model as the generator first.
- s187 LATE: the drum motor's OWN model runs the mill as a generator with no new code: Motor.step! with st.E = jar 2.05 V,
  st.J += J_mill/G^2, tauload = -(Q_BEM - Q_bearing)/G. 6:1 at 6 m/s: 107.4 rpm, -0.63 A mean (lumped 0.62), ripple
  -1.02..-0.28 A, 128 sparks/3 s (4 per rev), max 5.3 mJ; 3.7 ms/frame at h 2e-4 (too slow live: h 5e-4 or own loop).

## s188 free time: the dynamo heard (physics/millsound.jl, offline, todo #826 steps 1+2)
- MillSound.run(wind; G, rpm0): the drum's OWN Motor.step! (iron_drum_bench, 8 mH, commutate!) at audio rate 16 kHz,
  driven by the BEM sails (J 92/G^2 + Q/G each 1/30 s), jar 2.05 V, cutout = clamp I <= 0. m_mill 70 kg ASSUMED.
- SLOW BRANCH IS REAL: started at 4.8 rpm the mill stays on the stalled branch even through a 10 m/s gust (max 32 rpm),
  drum EMF 0.78 V < jar, NOTHING charges. Started at 70 rpm (fast branch): G6 calm -0.15 A, gust -0.36 A; G16 calm
  -1.73 A, gust -2.33 A, sparks up to 83 mJ (G6: 5.9 mJ). The mill lags the gust by seconds (J 92): peak after it.
- Sound = d(tau)/dt high-passed 30 Hz + a 4 ms crack per spark (sqrt E). Spectrogram media/s188-millsound-spectrogram.png
  (left G6, right G16; 0-400 Hz, 22 s): harmonic stack of the 4/rev commutation (G6 28 Hz calm, G16 73 Hz) RISES with
  the gust and falls after; G16's spark crackle fills the background in the gust. WAVs media/s188-millsound-G6/G16.wav.
  Not heard by me (no audio here). Next: into the plugin (cost: 16 k steps/s of interp, ~0.1-0.4 s per 22 s = fine).


## s189 the mill heard live
- Every 1/4 s of the drum's solved torque becomes sound (the film's synth, HP state carried across pieces, fixed gain 40 N m/s at 3 m, 1/r) and goes to each open page as base64 Int16; Web Audio plays the pieces back to back. Event :mill_heard. Human's game: 1 page, ear 33 m, peak 0.046, 0.28 ms/frame. Unheard by me: headless Firefox has no sound device (NOTES s189).