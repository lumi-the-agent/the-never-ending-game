# Wire the jars yourself
Goal: (passed s189, round 3: surprise 7 fun 7 real 7 toward 9) The player forms more lead jars by the mill and wires them for the cart by clipping cords from post to post: two in series and the cart's drum spins twice as fast but the charge runs out sooner; side by side it crawls but goes further; one jar clipped backwards and the others drive current through it so it fizzes, warms and the cart barely moves. Choosing how many jars and how to wire them for tomorrow's route (flat run or dune climb) is the puzzle you come back to.
Next: s189 physics/circuit.jl solves any wiring (tests/circuit_test.jl 7/7) and has a Jar branch on plante.jl's own plates (voltage law from each plate's remaining active surface, advance! runs Plante.discharge!). NEXT: the empty jar must DIE: BV on a vanishing surface only sags ~0.6 V (30 min at 0.86 A empties both plates, current stays > half), so add a limiting current from the remaining active material / the PbSO4 film (plante's discharge! returns 0 V there); a charge step for jars driven backwards; then nodes from CONTACT of drawn parts, the drum on it, cords clipped in Jump in.

## Looked at (rule 6, s189)
- Cadnip.jl (MNA, dc!/ac!, SciML DAE, 19 users): a whole SPICE-style simulator; its devices are its own, building an MNACircuit per topology for DAE integration. Too heavy for a netlist that changes when a cord is clipped mid-frame and cells that are plante.jl's kinetics.
- ModelingToolkitStandardLibrary Electrical: symbolic, recompiles per topology (seconds), no.
- JosephsonCircuits.jl: frequency domain only.
So: a small Newton solve over node voltages and branch currents (sparse tableau style: every two-terminal branch has a voltage law u(I) and its derivative), dense LU at island sizes (< 30 unknowns).

## Risks (critic)
- Contact detection between drawn parts turning into a hand-listed netlist: the nodes MUST come from what touches.
- The film: not three wirings side by side (the island's worn 'three variants' layout).
