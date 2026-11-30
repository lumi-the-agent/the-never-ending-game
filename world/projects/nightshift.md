# The night the island kept going
Goal: (s231, round 3 strongest: alike 3, surprise 7, fun 6, real 6, toward 8) When a session ends Lumi leaves the mill wired to the cart's jars; the next session the jars hold exactly what that night's real wind gave, and the player plans the day's run on it: a calm night means a short trip, a gale a long one (if there are plates enough to take it). Fun: weather you did not choose sets today's challenge.
Next: write each night's morning charge into the cart plugin's jars (cartbody/jarbreath) so the cart's dawn run really spends it, and run nightshift.nights as a :run job between sessions on the island's real date; then more plates (capacity) so a gale isn't wasted as gas. Critic risk: a hydrometer still is a meter reading; the post must be the run that spends the charge.

## s231 first step
- physics/nightshift.jl: `night(day; gear 6, reef, Qb 4 N m ASSUMED)` 18:00->06:00, 1 min steps: Weather.mean_wind at hub
  3.36 m over sand (log law), Mill BEM sails quasi-steady (aero = bearing + G ke I), Mill.Dynamo coil heat, Plante.form
  for the jar (Tafel split into plates or gas). `day_jar()`: six hourly swaps (247 mAh), day run 0.5 A x 0.3 h -> 97 mAh.
  `nights(days)` serialises to physics/data/nightshift.jls. 1.8 s per night.
- Nights 0-6 (mAh evening -> morning, mAh sent, L gas, max hub wind m/s): 0: 97->247, 1929, 1.1, 7.6 | 1: 3470, 2.1 |
  2: 6466, 3.9, 7.5 | 3: 5713, 3.5 | 4: 97->97, 0, calm 1.9 | 5: 258 | 6: 331. The jar (one pair, 0.03 m2) is the limit,
  not the wind: most of a windy night goes into gas.
- Weak: mean wind only (no gusts: underestimates), Qb assumed, one jar, cart doesn't yet read the result.
- Post still: movies/post_stills.jl post "nightshift" (dawn 6.6 h, keep 4.5 m) -> site/img/mill-after-the-night.png
