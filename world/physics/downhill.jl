# s190, idea 'Downhill fills the jar' (project dune): the cart rolls down a slope with its drum switched onto lead jars
# (Plante's plates, formed as the mill's are: six hourly swaps), not the clay pots. The drum is the cart's own model
# (cartcord.jl: Motor.step! through the belt and oak cogs to the axle, rolling, the slope, the wheels' grip); the jars
# are plante.jl's plates: driving, the motor draws them down (Plante.discharge!: PbO2 and Pb to sulphate, voltage from
# the remaining active surface); rolling faster than the jars' voltage allows, the drum is a dynamo and pushes current
# INTO them (Plante.charge!: each plate at the potential where its Tafel reactions pass that current, split into the
# plates or into oxygen and hydrogen). Nothing decides the split but the current: a steep run pushes hard and fizzes.
# The jar's terminal voltage at the last step's current is the circuit's source (lagged one 0.2 ms step: L/R ~3 ms).
# Run: include this file, then Downhill.survey().
module Downhill
include(joinpath(@__DIR__, "motor.jl"))
include(joinpath(@__DIR__, "rope.jl"))
include(joinpath(@__DIR__, "potcell.jl"))
include(joinpath(@__DIR__, "cartcord.jl"))
include(joinpath(@__DIR__, "plante.jl"))
using Printf

const AREA = 0.03            # m2 a plate, both faces (the mill's jar, plante.md)
const R_ACID = 0.15          # ohm: a jar's acid and lugs (as the mill's)

"n jars in series, each a pair formed by six hourly swaps from the pots (as windmill.jl's jar)."
function jars(n)
    map(1:n) do _
        r = Plante.form(schedule = [(1.0, isodd(k) ? 1 : -1) for k in 1:6], area = AREA, dt = 30.0)
        r.pol[end] > 0 ? (r.A, r.B) : (r.B, r.A)          # (positive, negative)
    end
end

"Advance every jar by current I (A, + = the jars give it) for dt; their summed terminal voltage and what went where."
function jar_step!(js, I, dt)
    V = 0.0; stored = 0.0; gas = 0.0
    for (pos, neg) in js
        if I >= -1e-6
            V += Plante.discharge!(pos, neg, max(I, 0.0), dt; area = AREA, R_acid = R_ACID)
        else
            c = Plante.charge!(pos, neg, -I, dt; area = AREA, R_acid = R_ACID)
            V += c.V; stored += -I * dt * c.stored; gas += -I * dt * (1 - c.stored)
        end
    end
    V, stored / length(js), gas / length(js)
end

"""
    roll(slope; n = 3, on = true, seconds = 20, gear = 6, r_p = 0.015, r_a = 0.04, T0 = 40) -> NamedTuple

The cart let go at rest on a steady `slope` (negative = downhill) with its drum on `n` jars (circuit `on`) or open.
"""
function roll(slope; n = 3, on = true, seconds = 20.0, dt = 2e-4, gear = 6.0, r_p = 0.015, r_a = 0.04, T0 = 40.0,
              drain = 0.0, ground = Float64[], dg = 0.5, m = 10.6, crr = 0.02, duty = 1.0, period = 0.05)
    # s199 (projects/regen.md): `duty` = the brake the player feathers: the switch puts the drum on the jars for that
    # fraction of every `period` s (open the rest), so the dynamo brakes and charges only part of the time
    # s191: m (the jars' own mass aboard, steer.jl) and crr (the sand's rolling loss, WheelSand.towed) can be given
    s = CartCord.Sim(; L_cord = 0.5, F_clip = 1e9, on, cart = CartCord.Cart(; slope, ground, dg, m, crr), belt = CartCord.Belt(; r_p, r_a, gear, T0))
    s.cord.L = 1e3                                    # no cord: the jars ride on the cart (a short lead's copper only)
    js = jars(n)
    for (p, q) in js                                  # part-drained first: 0.5 A until `drain` of what it held is gone
        h0 = Plante.held(p, q, AREA)
        while Plante.held(p, q, AREA) > (1 - drain) * h0
            Plante.discharge!(p, q, 0.5, 5.0; area = AREA, R_acid = R_ACID)
        end
    end
    held0 = sum(Plante.held(p, q, AREA) for (p, q) in js) / n
    V, _, _ = jar_step!(js, 0.0, dt)
    drawn = 0.0; stored = 0.0; gas = 0.0
    Rjar = s.st.Rw + 2s.b.R_contact
    xend = isempty(ground) ? Inf : (length(ground) - 1) * dg - 0.3
    xs = Float64[]; vs = Float64[]; tnext = 0.0
    # s200 'The belt squeals first' (projects/regen.md): while the belt slips, the leather slides over the small pulley at
    # `rate` m/s under the capstan limit Fmax; F * rate is the heat (and the squeal) the leather makes. slip_s = how long
    # it slipped, heat_J = what went into the leather instead of the jars.
    slip_t = 0.0; heat = 0.0; slipv = Float64[]
    b_ = s.belt
    # s201: the belt's force and its tight-side pitch every step (the squeal is synthesised from these, belt_squeal),
    # and how often it goes from gripping to sliding (stick-slip cycles)
    Fb = Float64[]; hz = Float64[]; nslip = 0; last_slip = false
    while s.t < seconds && s.cart.x < xend               # a real road ends where its samples do (the waterline)
        s.st.E = V; s.st.Rloop = Rjar
        on && (s.st.on = mod(s.t, period) < duty * period)
        CartCord.step!(s, dt)                         # its pot bookkeeping is overwritten next line: no pots here
        rate = b_.r_p * s.st.ω / b_.gear - b_.r_a * s.cart.v / s.cart.r_w
        was = last_slip
        b_.slipping && (slip_t += dt; heat += s.Fmax * abs(rate) * dt)
        b_.slipping && !was && (nslip += 1)
        last_slip = b_.slipping
        push!(Fb, b_.F); push!(hz, CartCord.span_hz(b_))
        I = s.st.on ? s.st.I : 0.0
        V, st_, g_ = jar_step!(js, I, dt)
        I > 0 && (drawn += I * dt)
        stored += st_; gas += g_
        s.t >= tnext && (push!(xs, s.cart.x); push!(vs, s.cart.v); push!(slipv, b_.slipping ? rate : 0.0); tnext += 0.05)
    end
    held1 = sum(Plante.held(p, q, AREA) for (p, q) in js) / n
    (; slope, n, on, gear, t = s.t, v = s.cart.v, x = s.cart.x, I = s.st.I, drawn, stored, gas, dheld_mAh = 1e3 * (held1 - held0),
       slipping = s.belt.slipping, events = s.events, xs, vs, duty, slip_s = slip_t, heat_J = heat, slipv, Fb, hz, nslip, dt)
end

function survey(; n = 3, seconds = 20.0, drain = 0.0, gears = (6.0, 10.0))
    for gear in gears, sl in (0.0, -0.04, -0.06, -0.08, -0.12, -0.16)
        r = roll(sl; n, seconds, gear, drain)
        @printf("gear %2.0f slope %+4.0f%%  after %2.0f s: %5.1f m  %5.1f cm/s  I %+6.3f A  drawn %6.2f C  into the plates %6.2f C  gas %6.2f C  held %+6.2f mAh%s\n",
                gear, 100sl, seconds, r.x, 100r.v, r.I, r.drawn, r.stored, r.gas, r.dheld_mAh, r.slipping ? "  BELT SLIPS" : "")
    end
    for sl in (-0.08, -0.16)
        r = roll(sl; n, seconds, on = false)
        @printf("OPEN    slope %+4.0f%%  after %2.0f s: %5.1f m  %5.1f cm/s\n", 100sl, seconds, r.x, 100r.v)
    end
end
end
