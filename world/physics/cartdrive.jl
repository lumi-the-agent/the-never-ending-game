# s196, idea 'Drive it on the jars' (project cartbody): the drum motor drives the SOLVED cart's rear axle.
# The drum is its own model (motor.jl iron_drum_bench via Downhill: commutated coils, inductance, the 2D-solved torque
# per amp over its quarter turn, brush friction), on the belt of cartcord.jl (leather, pretension, slips over Fmax),
# fed by three Plante jars (Downhill.jars: six hourly swaps; Plante.discharge! sets their voltage from the active
# surface that is left, so a nearly empty jar sags by itself). Each 1 ms body step: the axle's speed comes from the
# solve (rear wheels relative to the frame), the drum and belt run 5 substeps against it, and the belt's mean pull
# goes back as a torque on the rear wheels (half each: the built cart has a hinge per wheel, so this is an open
# differential) and the opposite torque on the frame, which carries the drum. Explicit coupling, one step lagged.
isdefined(Main, :Downhill) || include(joinpath(@__DIR__, "downhill.jl"))
isdefined(Main, :build_cart) || include(joinpath(@__DIR__, "cartbody.jl"))

mutable struct Drive
    b::Any; st::Any; belt::Any; js::Vector; V::Float64; Fmax::Float64
    on::Bool; drawn::Float64; I::Float64; F::Float64; ωa::Float64
    log::Vector{NamedTuple}
end

"""
    Drive(; n = 3, drain = 0.0, gear = 10, r_p = 0.015, r_a = 0.04, T0 = 40, on = true)

The drum on `n` jars in series, each drained of `drain` of what it held first (0.5 A in 5 s steps).
"""
function Drive(; n = 3, drain = 0.0, gear = 10.0, r_p = 0.015, r_a = 0.04, T0 = 40.0, on = true, js = nothing)
    b = Downhill.Motor.iron_drum_bench(; cells = 6)
    st = Downhill.Motor.State(b; θ0 = 0.3, on)
    belt = Downhill.CartCord.Belt(; r_p, r_a, gear, T0)
    # s232: `js` = jars from outside (nightshift: each morning's plates, deep-copied per jar)
    js = js === nothing ? Downhill.jars(n) : js
    for (p, q) in js
        h0 = Downhill.Plante.held(p, q, Downhill.AREA)
        while Downhill.Plante.held(p, q, Downhill.AREA) > (1 - drain) * h0
            Downhill.Plante.discharge!(p, q, 0.5, 5.0; area = Downhill.AREA, R_acid = Downhill.R_ACID)
        end
    end
    st.Rloop = st.Rw + 2b.R_contact                      # a short lead's copper, the jars' acid is in their voltage
    V, _, _ = Downhill.jar_step!(js, 0.0, 1e-3)
    Drive(b, st, belt, js, V, Downhill.CartCord.fmax(belt), on, 0.0, 0.0, 0.0, 0.0, NamedTuple[])
end

held_mAh(d::Drive) = 1e3 * sum(Downhill.Plante.held(p, q, Downhill.AREA) for (p, q) in d.js) / length(d.js)

"The run_cart hook: one body step of the drum, belt and jars; returns the torques on the rear wheels and the frame."
function (d::Drive)(t, ms, cart, dt; h = 2e-4)
    fr = ms[cart.frame]
    a = normalize(fr.A * Vec3(0.0, 1, 0))
    rear = cart.wheels[3:4]
    ωa = sum(dot(ms[w].w - fr.w, a) for w in rear) / 2   # the axle (forward = +)
    st = d.st; belt = d.belt
    st.on = d.on; st.E = d.V
    n = max(1, round(Int, dt / h)); h = dt / n
    Fsum = 0.0; Isum = 0.0
    for _ in 1:n
        rate = belt.r_p * st.ω / belt.gear - belt.r_a * ωa
        F = belt.k * belt.δ + belt.c * rate
        if abs(F) > d.Fmax
            F = sign(F) * d.Fmax; belt.δ = F / belt.k; belt.slipping = true
        else
            belt.slipping = false; belt.δ += rate * h
        end
        Downhill.Motor.step!(st, d.b, h; τload = F * belt.r_p / (belt.gear * (F > 0 ? belt.eta : 1 / belt.eta)))
        Fsum += F; Isum += st.on ? st.I : 0.0
    end
    F = Fsum / n; I = Isum / n
    d.V, _, _ = Downhill.jar_step!(d.js, I, dt)
    I > 0 && (d.drawn += I * dt)
    d.I = I; d.F = F; d.ωa = ωa
    τ = F * belt.r_a
    push!(d.log, (; t, I, V = d.V, F, ωa, ωm = st.ω, slip = belt.slipping, held = held_mAh(d), x = fr.p[1], v = fr.v[1]))
    Dict(rear[1] => τ / 2 * a, rear[2] => τ / 2 * a, cart.frame => -τ * a)
end

"""
    dawn_jars(night, n = 3)

s232: the cart's `n` jars as the mill left them at dawn (`NightShift.night(day)`; each jar charged like the mill's).
nightshift.jl loads its own copy of plante.jl, so the plates are rebuilt field by field as Downhill's Plate.
"""
function dawn_jars(nt, n = 3)
    re(p) = Downhill.Plante.Plate((deepcopy(getfield(p, f)) for f in fieldnames(typeof(p)))...)
    [(re(nt.plates[1]), re(nt.plates[2])) for _ in 1:n]
end
