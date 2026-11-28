# Form the plates the way Plante did
Goal: (passed s182, round 2: surprise 7 fun 7 real 7 toward 9) The player hangs two cast lead sheets in a jar of dilute acid, wires them to the pots and forms them: charge until they fizz, reverse the leads, charge again. Every reversal eats deeper into the lead and the jar holds more charge, but a lazy player who just leaves them on gets mostly bubbles. How much the cart can carry tomorrow is how well you formed tonight.
Next: RETAKE 'Swap the leads' (post id swap-the-leads, film site/films/plante-swaps-the-leads.mp4; s183 critic: redo, a still brown block in a glass, the lead teleports, no bubbles): bubbles as particles from the gas current (Faraday count) that visibly thin out after the swap, Lumi's wing moves the clip, lead-grey sheets and acid with a surface/meniscus, the whole jar and the cords to the pots in frame; the cords SAG (catenary, Rope from physics/rope.jl) and end on a visible clip on the pot's copper plate, not inside the pot wall; the jar fill must not be an opaque slab (plates visible through clear acid); the last frame's light changed (fade? check the hour/fade) ; look at a traced frame BEFORE queuing. Then the fast plugin (draft 430 ms/frame).

## s182: physics/plante.jl (module Plante)
- Each plate: formed depth d, share x of the layer that is PbO2, fresh film on the bare lead under it. Current splits
  between the solid reaction and water splitting by Tafel kinetics at the plate's one potential (bisection), the pots
  as 5.2 V behind 3.8 ohm, acid 0.05 ohm. Constants (orders): PbSO4/PbO2 1.69 V b 0.04 i0 0.1 A/m2; O2 on PbO2 1.229 V
  b 0.12 i0 1e-5; PbSO4/Pb -0.356 V b 0.04 i0 0.1; H2 on Pb 0 V b 0.12 i0 1e-8 (Pavlov 2011; Bockris & Reddy).
  Layer inner surface a_v 2e5 m2/m3, porosity 0.5, passivating film e-folds at 0.15 um.
- Results, 6 h from the pots at ~0.57 A, plates 0.03 m2: left on one way 0 Ah (the negative only makes H2, nothing to
  discharge; 2.2 L of gas); reversed hourly 0.246 Ah (both ~5.6 um deep); every 15 min 0.093 Ah (deeper, but the last
  short charge leaves the positive unfinished). Cell 2.9-3.1 V while forming (high: lead's H2 overpotential).
- After a swap the jar goes quiet for ~20 min (A's oxide reduces, B's spongy lead oxidises) before O2 (~45 min) and H2
  (~53 min) come back: that's the film (movies/plante.jl, rate 600 chemistry s per film s, swap at 3 s).
- What is still lumped: one potential per plate (no current distribution), the acid's strength does not change with
  charge (no Nernst on H2SO4), no self-discharge, the oxide's patchiness is drawn from thresholds (edges first),
  not solved.

## s187: discharge, designed (todo #822; the windmill's jar is always 'full' without it)
- The mill (plugins/windmill.jl, published s187) charges plates pre-formed by six hourly swaps (246.6 mAh) through
  Plante.form. With no discharge state a formed pair is FULL forever, so the dynamo's current all goes to gas.
- The acid tells NOTHING: 1 L of 1.20 acid, full -> empty 246 mAh consumes 0.9 g H2SO4: SG 1.2000 -> 1.1996, OCV
  (0.84 + SG) 2.040 both. A hydrometer float and the rest voltage can't show a Plante jar's charge (pasted cells starve
  their acid on purpose; this jar does not). The charge must come from the plates' own state.
- Plan: Plate gets a sulphate share `s` beside the oxide share `x` (positive: PbO2 x, PbSO4 s, Pb 1-x-s; negative:
  Pb 1-x-s spongy, PbSO4 s). Discharge: PbO2 -> PbSO4 (positive) and Pb -> PbSO4 (negative) by the same Tafel pairs
  run backwards (b 0.04, i0 0.1 A/m2 of true surface = A_V d x resp. A_V d (1-x-s)), so the voltage sags when the
  remaining active surface gets small: the cart stops where the plates run out, not where a number says. Charge then
  converts the sulphate first (surface A_V d s), and only a full plate gasses. Keep Plate(d, x, film) working
  (outer constructor with s = 0) for movies/plante.jl. Rest potential floor 2.05 V stays.
