# Iron filings on the cart's motor
Goal: the player sprinkles iron filings on a card laid over anything built of iron and copper, taps it, and the filings jump into the real field: over the cart's stator they show where the flux leaks instead of crossing the rotor, the player reshapes the poles, adds yoke iron or turns where the field is weak, sprinkles again, and the cart's torque (from the same field) gets better. A toy and a diagnostic at once.
Next: (s208 done: physics/filings.jl joins motor2d's saturating FEM to ironsand's grains; movies/filings.jl film; data physics/data/filings-s208.jls) (1) a bottom bar closing the arch (the leak below the poles), filings again + torque before/after; (2) a 3D field at the card (end face fringe), not the 2D mid slice; (3) Jump in verbs sprinkle + tap on the card at the bench; (4) grains as a Mantle kernel.

## s208
- Idea passed round 3 (surprise 8, real 7, toward 8). Built from what exists: motor2d.jl (Ferrite, Newton on
  B = mu0 H + 1.7 tanh(..) iron), ironsand.jl (induced dipoles, chaining, tap friction). The card is the 2D slice
  (honest: a slot through the middle; the end face has a 3D fringe not solved yet).
- Arch yoke (s179, fits the bench), NIf 300 A-turns/pole, armature 80 A-turns: max |B| 1.16 T on the FEM grid,
  iron near 1.76 T at the poles (table). 3255 filings in air (ones that slide onto iron stop at its face),
  8 taps, mean move 3.4 mm per 15 taps. Picture media/s208/filings-air.png: the flux arcs out BELOW the poles where
  the arch is open (big leakage loops), only a few chains cross the 4 mm gap into the drum. That is the diagnosis.
- Grains over iron clumped into stars (s208 first try): the card is not inside iron; masked.
- MEASURED s208 (Motor2D.torque, NI 80, n 200): arch 300 A-t 0.0260 N m; CLOSED frame yoke 0.0261 (+0.5%, the
  leak the filings show costs almost nothing: the 4 mm gap rules the reluctance); 600 A-t 0.052 N m (x2, not
  saturated). So the filings' lesson for the player: the leak looks big but turns are the lever. A drum 2 mm from the
  poles gave LESS (0.023): check the stress annulus (r1, r2) placement before believing it.
