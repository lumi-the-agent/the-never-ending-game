# The night's wind drives the morning cart
Goal: (passed s184, round 3: surprise 7 fun 7 real 7 toward 9) At dusk the player sets the windmill by the pots (how much canvas, reefed or full) and leaves it on the jar; the mill turns all night in the island's real gusts; at dawn the player switches the cart onto that jar and it drives along the plank road exactly as far as the night's charge carries it, then slows and stops beside the plank that marks the record. Too much canvas: a gust over-speeds the mill and the sails flog; too little on a calm night: the cart barely leaves the pots. A choice today, answered by tonight's weather, played out by the cart tomorrow.
Next: A REAL WIND FIRST. s184 found the island's wind (plugins/wind.jl wind_now) is two sines, 'strength' 0.5..1.3, no m/s, no weather: nothing to charge a jar honestly. Build physics/weather.jl: mean wind in m/s that changes over days (calm and gale days, a sea breeze by day), gusts as a turbulence process with a real spectrum at hub height (RomeoDB first: Kaimal/von Karman, wind turbine, BEM packages), deterministic from the island clock so the human's game and films agree; wind.jl's grass then leans by it. Then the mill's parts by the pots, turning.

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
