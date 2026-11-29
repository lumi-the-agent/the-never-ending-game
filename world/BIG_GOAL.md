# The cart that runs on yesterday's wind

Lumi builds an electric cart from what the island has, and the island's real limits decide the build: sea-water cells give a lemon battery's milliwatts, so Lumi fires clay pots for proper cells, winds an iron-cored motor, and stores a whole windy day in lead plates; that evening the cart carries three pony-sized friends along the plank track it laid and runs out of charge on the dune where the numbers say it will.

Play: Every part is a choice the physics answers. Copper in its own blue salt behind a kiln-fired clay wall gives 0.3 W a pot where the sea-water cell gave 1.5 mW (the motor that would not twitch now spins). Wind more turns on the iron stator and it pulls harder but heats. Turn the windmill into the wind, choose sail area, and the lead plates fizz as they charge; a stormy day charges them in an hour, a calm one never does. Lay planks where the sand is softest: on planks the cart needs a twentieth of the push it needs in dry sand. Too few charged plates and it stops halfway up with the friends aboard; braking down the far side charges them back. You come back every day to see how far yesterday's wind will carry them.

The moment people share: Dusk after a gale: Lumi pulls the switch, the commutator sparks blue in the dark, the cart creaks off the plank track with three friends on board and grinds up the dune, slowing, slowing, and stops one plank short of the top. The friends get off and push.

## Road

- [x] Done: magnet fields (em.jl), 3-pole drum motor, feet+wheels in sand, power budget (cart 550 W)
- [x] Done: potcell.jl six pots drive the bench (s159); pots sag and recover (s180); iron drum rotor, sparks, L 8 mH (s172-175); winch on oak cogs (s176); sand keeps ruts and planks rest on it (s160); stick force in damp sand (s171); fence wind in 3D (s161-162); sail force and telltales from the solved flow (s163-164)
- [ ] A circuit solver from what touches what, with cells that polarise (projects/circuit.md; s189: physics/circuit.jl solves any wiring; next: plante cells, contact nodes)
- [ ] The clay-pot cell: copper in blue salt inside a kiln-fired porous pot, iron in brine outside; copper grows on the plate, the blue fades
  - [ ] Copper grows where the current crowds (shelf/electroplate.md)
  - [ ] Throw the pots that turn the wheel (projects/pottery.md; s206: kernel fixed, fold re-run w/o frozen shards; next: fingertips)
  - [ ] The friends carry the pots, cords clip by contact, the motor winds their berry basket (projects/friends-battery.md)
- [ ] The bench motor runs on four clay pots, turning the potter's wheel
- [ ] An iron-cored wound stator (electromagnet): the motor gets strong enough for a wheel
  - [ ] Iron filings show the stator's field (projects/filings.md; s208: filings on the FEM field, leak below the poles; next: close the arch)
  - [ ] Wind the field coil yourself (shelf/fieldcoil.md; s179 solved, 1/9 of the stones on six pots; the drum still runs on the stones' table)
- [ ] The motor run backwards: a windmill generator that lights a wire
  - [ ] The night's wind drives the morning cart (projects/windmill.md; s190: wheel, pinion, drum, jar drawn; next: a load draws the jar)
  - [ ] Land yacht: the cart sails on the flow around its own sail, a dynamo on its axle charges the pots (projects/landyacht.md, todo #763)
    - [ ] Sail it yourself: sheet, tiller, friends leaning out, over-sheeting stalls (sails in Jump in s167; next: Lumi seated, ruts, film)
- [ ] Lead plates in acid that store what the windmill makes (Plante's accumulator: charge, fizz, discharge)
  - [ ] Form the plates the way Plante did (projects/plante.md; hourly swaps hold 0.25 Ah; next: fast plugin, bubbles, swap by wing)
  - [ ] Cast the plates in beach sand (casting.md + platerange.md; s209: grains solved, 13x cooling = 11% more; next: acid on the boundaries)
- [ ] Wheels, axle and a wooden frame on a plank track and in sand; the friends push it
  - [ ] The plank road on the dune: player lays planks in Jump in, friends push the empty cart (todo #755)
    - [ ] Lay the plank road yourself (projects/planks.md; s184: CCD, planks land without diving; next: drop by hand in Jump in)
  - [ ] Shove it out of its own rut (projects/shove.md; s201: the piglet stands and shoves; next: a cart the friends' size)
  - [ ] Sand fences: the solved wind builds drifts the player shapes into the cart's ramp (projects/wind.md)
- [ ] The cart: accumulator, motor and switch on the frame; it drives because the parts do, and stops when the charge runs out
  - [ ] The cart drives itself on a long cord (projects/cartcord.md; s180: pale thick cord, retake renders; next: drawn pots = real pots)
  - [ ] The cart stops where its jars run out of breath, and creeps on after a rest (projects/jarbreath.md; s210: Fick solved, only pasted plates starve; next: paste, couple to cart)
- [ ] Gears for the dune, braking that charges the plates, friends ride along
  - [ ] Carve the pinion (projects/gears.md; s211: oak gears mesh by contact, freeze at 0.1 rad; next: the penetration)
  - [ ] The cart takes the dune (shelf/dune.md; s192: rims press real ruts; next: ruts live, friends push)
  - [ ] The cart is one body: PrintSim frame, jointed wheels on the sand, jars loose (cartbody.md; s196 drives itself on its jars; next: the solver's brake)
  - [ ] Brake that charges: feather the dynamo down the dune; greed squeals the belt (projects/regen.md; s200 slip measured; next: squeal)
