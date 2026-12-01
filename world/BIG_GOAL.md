# Fly tonight's wind into tomorrow's climb

Every evening you fly a kite whose line is wound on your home-built electric cart's own drum, pumping the wind into its lead jars; every morning the cart carries three friends up the dune exactly as far as your flying earned, and stops where the charge runs out.

Play: In the evening you read the gusts and fly figure-eights low through the wind window while the line pays out and the jars fizz, then park the kite overhead and reel it in for a fraction of what it gave: timing and steering decide the net watt-hours, and you get visibly better at it. In the morning you spend them: where you laid planks, which gear you carved, who rides and how gently you ease off in soft sand decide whether the cart makes the crest. Each part on the cart (clay-pot cells, wound motor, Plante plates, oak frame) was built by you and works by its own physics, so a better part changes both halves of the day.

The moment people share: Dawn after a gusty evening of flying: the switch closes, the commutator sparks, the cart grinds up the dune with three friends aboard, slowing, slowing, and stops one plank short of the top. The friends get off and push.

## Road

- [x] The kite pumps: fly eights, reel in depowered, net Wh into the jars (s247: works, published)
- [ ] Motor and jars at the drum with a gauge you read at a glance
- [ ] The drum is the jacked-up cart's own axle
  - [x] A real hemp line between kite and drum: its pull flies the kite and turns the motor (s248)
  - [x] Jack the cart and tie the line round its own wheel hub: PrintSim cart on a jack pad, spins + charges (s249)
  - [ ] Will it walk off the jack? 12 s run, then a film of the cart and the kite together
  - [ ] Motor reaction on the frame (PrintSim frame-torque bug), gears by contact (#1009; s252 momentum loss FIXED in PrintSim)
  - [ ] Fast enough to fly live
  - [ ] Film the kite big with Lumi at the reel (s252: the swings are real eights; kite_film2 shoots from downwind looking back)
  - [ ] The hemp winds onto the drum by contact (CPU proto s250, physics/drumwind.jl); kite on its end, net Wh per pumping cycle
  - [ ] The cart's line lifts its corner at 500 N (s250): stake it or ballast it
- [ ] The morning run spends the stored charge on the dune
- [ ] The dune yields under the wheels and keeps the ruts
- [ ] Friends ride (their mass counts) and push when it stalls
- [ ] Each part built by hand: clay-pot cells, wound stator, Plante plates, carved pinion
  - [ ] The carved gear pair as the kite drum's generator, by contact (s251 physics/geargen.jl): N15 meshes 2:1 but loses spin at handovers, N6 jams (s252); fix the handover in PrintSim
  - [ ] The same carved pair at dawn: drives the cart up the dune
