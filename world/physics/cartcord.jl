# The cart drives itself on a long cord (s177, project cartcord). The iron drum motor (motor.jl, iron_drum_bench: the
# same Build the winch runs) bolted on the cart's frame, a leather belt from its 10 mm pulley to a 60 mm pulley on the
# rear axle, and a twin copper cord back to the six clay pots on the block. Nothing sets a speed:
#   motor:  J dω/dt = τ_motor(I, θ) - F_belt r_p            (Motor.step!, its circuit now includes the cord's copper)
#   belt:   an elastic band, F = k δ + c δ', δ' = r_p ω - r_a ω_axle; it SLIPS at the capstan limit
#           F_max = 2 T0 (e^(μθ) - 1) / (e^(μθ) + 1) (Euler-Eytelwein, θ the wrap, T0 the pretension)
#   cart:   m dv/dt = F_belt r_a / r_w (at most the rear wheels' grip μ N_rear) - rolling - weight x slope - cord
#   cord:   Rope's tether (particles + springs that only pull, ground friction): one end clipped to the pots by a
#           spring clip, the other tied to the cart. Taut, it pulls the cart back and the clip off: when its tension
#           beats the clip's grip the clip lets go, the circuit opens and the cart coasts on, trailing a dead cord.
# The six pots (9 kg on oak, μ 0.5: 44 N to slide) are far beyond the ~4 N this motor gives at the wheels: the clip, not
# the pots, is what a yank moves. Looked first (rule 6): no belt/capstan or cart model in RomeoDB worth taking for
# these few lines; the motor, rope and soil are mine already (motor.jl, rope.jl, wheelsand.jl).
module CartCord

# Motor (motor.jl), Rope (rope.jl) and PotCell (potcell.jl, s180) are included into the same parent module first
import ..Motor, ..Rope, ..PotCell
using LinearAlgebra
const G = 9.81
const RHO_CU = 1.7e-8

Base.@kwdef mutable struct Cart
    m::Float64 = 8.0 + 2.6            # oak frame and wheels + the drum motor (iron 2.3 kg, copper, brushes)
    r_w::Float64 = 0.10               # wheel radius
    crr::Float64 = 0.02               # rolling resistance on planks (oak rim on oak plank)
    mu_grip::Float64 = 0.45           # oak rim on a dry plank: the most the driven wheels push
    rear::Float64 = 0.55              # share of the weight on the driven rear axle (the motor sits over it)
    slope::Float64 = 0.0              # rise per metre along the track (when `ground` is empty)
    ground::Vector{Float64} = Float64[]   # s178: the road's height every `dg` m of its length from the pots (a bent road
    dg::Float64 = 0.1                     # over real ground); the slope is then taken between the axles
    wheelbase::Float64 = 0.5
    x::Float64 = 0.3                  # metres from the pots along the track
    v::Float64 = 0.0
end

Base.@kwdef mutable struct Belt
    r_p::Float64 = 0.010              # small pulley (on the motor, or on the countershaft after the gear)
    r_a::Float64 = 0.060              # axle pulley (6:1); it must clear the ground: r_a < r_w - 2 cm
    gear::Float64 = 1.0               # s177: an oak cog pair before the belt (the winch's 6-cog pinion on a 36-cog wheel = 6)
    eta::Float64 = 0.9                # the wooden cogs' efficiency (sliding teeth, tallow)
    T0::Float64 = 15.0                # pretension (N)
    # s201 (idea 'Hold B: the belt squeals first', regen.md): leather on oak by Stribeck, not one typed mu: static 0.61,
    # sliding 0.52 (Engineering ToolBox, leather-oak), the drop over ~2 cm/s of slide. A grip that falls once it slides
    # is what makes a belt stick-slip and squeal; nothing else in the solve decides when or how fast.
    mu_s::Float64 = 0.61
    mu_k::Float64 = 0.52
    v_s::Float64 = 0.02               # m/s: Stribeck velocity of leather on a dry pulley
    C::Float64 = 0.15                 # m between the pulley centres: the wrap and the free span come from it
    rho_l::Float64 = 0.039            # kg/m: 15 x 3 mm leather at 860 kg/m3
    k::Float64 = 13e3                 # leather 2 kN EA over a 15 cm span
    c::Float64 = 20.0
    δ::Float64 = 0.0
    slipping::Bool = false
    F::Float64 = 0.0                  # the force it carries now (tight minus slack side)
    rate::Float64 = 0.0               # how fast the leather slides over the small pulley (0 while it grips)
end
"Wrap on the small pulley of an open belt: pi - 2 asin((R - r) / C)."
wrap(b::Belt) = pi - 2asin(abs(b.r_a - b.r_p) / b.C)
"The free span between the pulleys (m)."
span(b::Belt) = sqrt(b.C^2 - (b.r_a - b.r_p)^2)
"Leather on oak sliding at `v` m/s (Stribeck): mu_s at rest, falling to mu_k."
mu(b::Belt, v) = b.mu_k + (b.mu_s - b.mu_k) * exp(-(abs(v) / b.v_s)^2)
"The capstan limit: with T1 + T2 = 2 T0, T1 / T2 = e^(mu wrap) holds |T1 - T2| up to this."
fmax(b::Belt, v = 0.0) = (e = exp(mu(b, v) * wrap(b)); 2b.T0 * (e - 1) / (e + 1))
"The tight side's first transverse mode (Hz): a string of the span's length at that tension."
span_hz(b::Belt) = sqrt(max(b.T0 + abs(b.F) / 2, 1e-6) / b.rho_l) / (2span(b))

"""
    transmit!(b, rate, dt) -> F

One step of any belt between two pulleys: `rate` = the small pulley's rim speed minus the big one's (m/s). Gripping, the
leather stretches (spring k, damper c); past the capstan limit at rest it slides, and sliding its grip falls (Stribeck),
so it slides on until the speeds meet again: stick-slip.
"""
function transmit!(b::Belt, rate, dt)
    F = b.k * b.δ + b.c * rate
    Fm = fmax(b, b.slipping ? rate : 0.0)
    if abs(F) > Fm
        F = sign(F) * Fm; b.δ = F / b.k
        b.slipping = true; b.rate = rate
    else
        b.slipping = false; b.rate = 0.0
        b.δ += rate * dt
    end
    b.F = F
end

"The road's height `s` metres along it from the pots (linear between samples, held past the ends)."
function road_h(c::Cart, s)
    g = c.ground
    u = clamp(s / c.dg, 0.0, length(g) - 1.0)
    i = min(floor(Int, u), length(g) - 2)
    g[i+1] + (u - i) * (g[i+2] - g[i+1])
end
"Rise per metre under the cart: the track's own `slope`, or the ground between its axles."
slope_at(c::Cart) = isempty(c.ground) ? c.slope : (road_h(c, c.x + c.wheelbase / 2) - road_h(c, c.x - c.wheelbase / 2)) / c.wheelbase

"Twin cord: two 0.75 mm^2 copper conductors there and back, in cloth."
cord_ohm(L; A = 0.75e-6) = 2RHO_CU * L / A

"The whole drive: motor, belt, cart, cord, clip. One `step!(sim, dt)` per millisecond (the game calls it in a loop)."
mutable struct Sim
    b::Motor.Build; st::Motor.State; cart::Cart; belt::Belt; cord::Rope.Tether
    clipped::Bool; F_clip::Float64; Fmax::Float64; F::Float64; Tc::Float64; t::Float64
    F_buf::Vector{Rope.V}; events::Vector{Tuple{Float64,String}}; taut::Bool
    F_ext::Float64                     # s177: a push on the cart along the track (N, + = away from the pots)
    pots::Vector{PotCell.Pot}          # s180: the six clay pots as cells that sag (PotCell.diffuse!) and come back at rest
end

"""
The drum's six big clay pots (r 9 cm, 16 cm of liquid, fired 900-950 C: ~0.6 Ohm, 0.87 V fresh each). s181: the
volumes are the drawn ones (irondrum.jl ID_POT): 3.4 L of blue salt inside the 8 mm wall, 2.6 L of brine in the jar
(inside r 11.5 cm) round it, an 18 mm iron bar 24 cm long; plate 0.02 m2 = the 7 cm copper plate, both faces wetted.
"""
function drum_pots(n; r = 0.09, h = 0.16, wall = 0.008, jar = 0.115)
    V_in = pi * (r - wall)^2 * h; V_out = pi * (jar^2 - r^2) * h
    [PotCell.layers!(PotCell.Pot(; r, h, wall, V_in, V_out, m_fe = 7870 * pi * 0.009^2 * 0.24, Tfire = 900.0 + 10k)) for k in 1:n]
end

"""
The pots as the motor's battery right now: the emf at their plates (Nernst with the concentrations AT the metal, s180)
and their resistance, into the motor's cached circuit (State.E, State.Rloop).
"""
function battery!(s)
    s.st.E = sum(PotCell.emf_surface, s.pots)
    s.st.Rloop = s.st.Rw + sum(PotCell.R, s.pots) + 2s.b.R_contact
    s
end

"Draw I amperes from every pot (in series) for dt: the layers at the plates move (sag) and the bulk pays (Faraday)."
function draw_pots!(s, I, dt)
    for p in s.pots
        PotCell.diffuse!(p, I, dt)
        I > 0 && PotCell.run!(p, I, dt)
    end
    battery!(s)
end
"The pots resting while the cart stands: their layers relax back towards the bulk (minutes)."
rest!(s, dt) = draw_pots!(s, 0.0, dt)

function Sim(; L_cord = 4.0, F_clip = 2.5, cart = Cart(), belt = Belt(), pots = 6, n = 12, on = true)
    belt.r_a < cart.r_w - 0.02 || error("the axle pulley (r $(belt.r_a)) would scrape the ground under wheels of r $(cart.r_w)")
    b = Motor.iron_drum_bench(; cells = pots)
    b.R_contact += cord_ohm(L_cord) / 2    # the motor counts R_contact twice (one per brush); cord_ohm is both conductors
    st = Motor.State(b; θ0 = 0.3, on)
    cord = Rope.Tether((0.0, 0.0, 0.0), (cart.x, 0.0, 0.0); n, slack = L_cord / cart.x, lin_mass = 0.03, EA = 40e3,
                       mu_ground = 0.5)
    cord.L = L_cord
    s = Sim(b, st, cart, belt, cord, true, F_clip, fmax(belt), 0.0, 0.0, 0.0, Vector{Rope.V}(undef, n + 1),
            Tuple{Float64,String}[], false, 0.0, drum_pots(pots))
    battery!(s)
end

function step!(s::Sim, dt)
    cart = s.cart; belt = s.belt; st = s.st
    # belt between the small pulley (after the cogs) and the axle pulley (the axle turns with the wheels on planks)
    ωa = cart.v / cart.r_w
    rate = belt.r_p * st.ω / belt.gear - belt.r_a * ωa
    was = belt.slipping
    F = transmit!(belt, rate, dt)
    s.Fmax = fmax(belt, belt.rate)
    belt.slipping && !was && push!(s.events, (s.t, "belt slips"))
    Motor.step!(st, s.b, dt; τload = F * belt.r_p / (belt.gear * (F > 0 ? belt.eta : 1 / belt.eta)))
    draw_pots!(s, st.on ? abs(st.I) : 0.0, dt)       # s180: the pots sag under the current, rest when it stops
    # the cart: belt at the ground (grip-limited), rolling, the slope, the cord
    Fd = clamp(F * belt.r_a / cart.r_w, -cart.mu_grip * cart.rear * cart.m * G, cart.mu_grip * cart.rear * cart.m * G)
    sl = slope_at(cart)
    Fs = -cart.m * G * sl / sqrt(1 + sl^2)
    Tc, Tclip = cord_step!(s.cord, cart, s.clipped, dt, s.F_buf)
    Fn = Fd + Fs - Tc + s.F_ext
    roll = cart.crr * cart.m * G
    if abs(cart.v) < 1e-6 && abs(Fn) <= roll
        cart.v = 0.0
    else
        vn = cart.v + dt * (Fn - roll * sign(abs(cart.v) > 1e-6 ? cart.v : Fn)) / cart.m
        cart.v = (cart.v != 0 && vn * cart.v < 0) ? 0.0 : vn
    end
    cart.x += cart.v * dt
    if s.clipped && Tclip > s.F_clip
        s.clipped = false; st.on = false
        push!(s.events, (s.t, "the clip pulls off the pot: circuit open"))
    end
    !s.taut && Tc > 0.5 && (s.taut = true; push!(s.events, (s.t, "cord taut")))
    s.F = F; s.Tc = Tc; s.t += dt
    s
end

"""
    drive(; L_cord = 4.0, seconds = 40, F_clip = 2.5, cart = Cart(), belt = Belt(), pots = 6, dt = 1e-3)

The motor switched on with the cart standing 0.3 m from the pots and `L_cord` metres of cord lying in a heap by them.
Returns a time series (t, x, v, rev_s, I, F_belt, T_cord, clip, slipping) and the events.
"""
function drive(; seconds = 40.0, dt = 1e-3, every = 0.1, kw...)
    s = Sim(; kw...); out = NamedTuple[]
    while s.t < seconds
        step!(s, dt)
        if isempty(out) || s.t - out[end].t >= every - 1e-9
            push!(out, (; t = s.t, x = s.cart.x, v = s.cart.v, rev_s = s.st.ω / 2pi, I = s.st.I, F_belt = s.F, T_cord = s.Tc,
                        clip = s.clipped, slipping = s.belt.slipping))
        end
    end
    (; series = out, events = s.events, R_cord = cord_ohm(s.cord.L), F_belt_max = s.Fmax)
end

"Advance the cord over dt: first particle at the pots (held by the clip, or free once it let go), last at the cart."
function cord_step!(r::Rope.Tether, cart::Cart, clipped::Bool, dt, F::Vector{Rope.V})
    n = length(r.x) - 1
    L0 = r.L / n
    h = min(1e-4, 0.3 * L0 / sqrt(r.EA / r.lin_mass))
    ns = max(1, ceil(Int, dt / h)); h = dt / ns
    Tend = 0.0; T1 = 0.0
    for _ in 1:ns
        fill!(F, zero(Rope.V))
        for k in 1:n
            T, u = Rope.tension(r, k)
            F[k] += T * u; F[k+1] -= T * u
            k == n && (Tend = T)
            k == 1 && (T1 = T)
        end
        m = r.lin_mass * L0
        for i in (clipped ? 2 : 1):n
            Fi = F[i] + Rope.V(0.0, 0.0, -m * G)
            Fi += Rope.ground_friction(F[i], r.v[i], m, r.mu_ground, h)
            Fi = Rope.V(Fi[1], Fi[2], 0.0)
            v = Rope.slide(r.v[i], Fi, m, h)
            r.v[i] = Rope.t3(v); r.x[i] = Rope.t3(Rope.v3(r.x[i]) + h * v)
        end
        r.x[n+1] = (cart.x, 0.0, 0.0); r.v[n+1] = (cart.v, 0.0, 0.0)
    end
    Tend, T1
end

end
