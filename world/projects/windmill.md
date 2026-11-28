# The night's wind drives the morning cart
Goal: (passed s184, round 3: surprise 7 fun 7 real 7 toward 9) At dusk the player sets the windmill by the pots (how much canvas, reefed or full) and leaves it on the jar; the mill turns all night in the island's real gusts; at dawn the player switches the cart onto that jar and it drives along the plank road exactly as far as the night's charge carries it, then slows and stops beside the plank that marks the record. Too much canvas: a gust over-speeds the mill and the sails flog; too little on a calm night: the cart barely leaves the pots. A choice today, answered by tonight's weather, played out by the cart tomorrow.
Next: physics/mill.jl EXISTS (s185, CCBlade BEM, canvas flat-plate polar cd0 0.10 stall 15 deg: Cp 0.20 at lambda 2.6, self-starts 13.7 N m at 6 m/s, runaway lambda 3.9; ~330 W shaft at 6 m/s = FAR above the drum generator, so over-speed is real). CCBlade is in the game env (s185). Then a plugin: rotor inertia (oak arms + canvas masses), wind = WIND[:ms](t, 4.0; x, y) at the mill's place, motor.jl generator torque into circuit.jl/plante.jl, the mill's parts drawn by the pots (generated assets, oak + canvas materials), K reefs.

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
