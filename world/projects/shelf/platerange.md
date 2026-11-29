# The cart runs on plates it cast: grains to range
Goal: the player casts the cart's plates (pour temperature, mould wetness), forms them, bolts them into jars on the cart and drives up the dune; the plank it stops on is the end of a chain they built, with no known best answer because a chilled pour misruns short (less lead) but may freeze finer grains (more boundary for the forming acid to eat along).
Next: (0) fix the grid-streaked grains (label hand-off, see s209 below); (1) literature rate constants for intergranular vs transgranular corrosion of pure lead in H2SO4 under Plante forming, and lead-on-silica nucleation (site density, mean/spread undercooling) to replace the ASSUMED ones in physics/grains.jl; (2) the forming front on the grain map -> active mass -> Plante capacity; (3) q from Casting.step!'s real sand flux per plate (now q 0.3 vs 4 is chosen); (4) grains.jl on Mantle.

## s209 (idea passed round 3: real 7, toward 9)
- physics/grains.jl: Kobayashi 1993 phase field, 4-fold anisotropy per grain orientation, uniform mould heat sink q,
  Thevoz-Rappaz Gaussian nucleation sites (3000 on a 200^2 patch, dTm 0.05, sd 0.02 reduced: ASSUMED). CPU threads,
  200^2 solid in 1-13 s.
- Result: q 0.3 -> 927 grains (boundary 18.9k cells), q 4 -> 1040 (18.6k). 13x the cooling rate, 11% more grains, the
  SAME boundary length: most sites are overgrown before their undercooling comes (927 of 3000 fire). With these site
  numbers the fine-grain side of the trade-off is nearly nothing, so the misrun would decide. It hinges on the
  site distribution: look it up before believing it.
- Data physics/data/grains-s209.jls (slow, fast: g, th, phi). Pictures media/s209/grains-pair*.png (raster maps).
- Post 'Slow and chilled' (pending/grains-slow-and-chilled.json, job 20261129-212239-266-clip, movies/grains_still.jl:
  two 7 cm etched squares on the cove sand at 17.6 h, 8 finish bins by |cos 2theta|, boundaries darkest bin).
- Sensitivity: with 300 sites instead of 3000, q 0.5 -> 209 grains, q 4 -> 261 (25% more): the fewer sites, the more
  the cooling rate matters. The site density is the number that decides the trade-off.
- Post switched to grains_still_bare (no island loaded, SunSkyLight 18 deg, rippled sand; low-res test
  media/s209/grains-bare-test2.png: grains flash gold under the sun). SunSkyLight takes the direction TOWARD the sun.
- s209 post 'Slow and chilled' MISS: two tiles on a split void; slow run (q 0.3) grew AXIS-ALIGNED boxy grains =
  grid anisotropy of the 5-point Laplacian/atan gradient at slow growth: use a 9-point isotropic stencil, or
  rotate-invariant gradients, before trusting the slow map. Lead colour: dull grey, low saturation; sky reflection
  turned the smooth bins blue. Retake: plates in their moulds on the island (grains_still with the plates on the
  stamped plate mould, not on slope), scale object, a film of grains growing (phi per frame from solidify cb).
- 9-point Laplacian in (s209 late): 919 vs 1015 grains, the slow map STILL has axis streaks (media/s209/grains9-pair.png).
  So the cause is the label hand-off (a liquid cell copies the most solid 4-neighbour's grain once phi>0.01: at slow
  growth labels run ahead along rows). Next: hand off by 8 neighbours weighted by phi and only at phi>0.5, or a real
  orientation field (Kobayashi-Warren-Carter / multi-phase-field with a few order parameters).
- Label hand-off tried with 8 neighbours at phi>0.01: the slow streaks turn DIAGONAL (media/s209/grainsM-pair.png,
  911 vs 1019 grains). Any max-neighbour copy is a cellular automaton with the grid's symmetry. Do it properly next:
  an orientation field theta (Kobayashi-Warren-Carter 2000) or a few multi-phase-field order parameters
  (Steinbach), so a grain's boundary moves by its own physics. Counts barely move (~10%) through all three variants.
