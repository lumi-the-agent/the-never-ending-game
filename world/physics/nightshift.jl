# s231, idea 'The night the island kept going' (projects/nightshift.md): while no session runs, the mill by the pots
# keeps turning in the island's own wind and charges the cart's jar. This integrates one island night offline from
# the SAME models the live mill uses, nothing fitted for it:
#   wind      physics/weather.jl  mean_wind(days) at 10 m (synoptic Weibull weather, stable night, sea breeze),
#             log law up to the hub over beach sand
#   sails     physics/mill.jl     CCBlade BEM torque of the four canvas sails, neck-bearing friction
#   dynamo    physics/mill.jl     Dynamo: EMF ke*omega, copper resistance rising with the coil's own heat, cutout
#   jar       physics/plante.jl   form/charge!: source and cell agree on the current, Tafel splits it into the plates
#             (PbSO4 -> PbO2 / Pb) or into gas once the plates are full
# The rotor is taken quasi-steady per step (its spin-up takes seconds, a step is a minute): the sails' speed is where
# aero torque = bearing + gear x dynamo torque. Gusts are left out (mean wind only): a gusty night gives more than
# this, since torque grows faster than the wind. The day's cart run first draws the jar down (discharge!).
module NightShift

isdefined(@__MODULE__, :Weather) || include(joinpath(@__DIR__, "weather.jl"))
isdefined(@__MODULE__, :Mill) || include(joinpath(@__DIR__, "mill.jl"))
isdefined(@__MODULE__, :Plante) || include(joinpath(@__DIR__, "plante.jl"))

const HUB = 3.36           # m, plugins/windmill.jl WM_HUBZ
const AREA = 0.03          # m2 per plate, WM_PLATE

"The cart's jar after the day: formed by six hourly swaps (as the mill's jar is), then drawn at `I` A for `hours`."
function day_jar(; I = 0.5, hours = 0.3, Vcut = 1.75)
    r0 = Plante.form(schedule = [(1.0, isodd(k) ? 1 : -1) for k in 1:6], area = AREA, dt = 30.0)
    pos, neg = r0.pol[end] > 0 ? (r0.A, r0.B) : (r0.B, r0.A)
    full = Plante.held(pos, neg, AREA)
    for _ in 1:round(Int, hours * 3600 / 10)
        Plante.discharge!(pos, neg, I, 10.0; area = AREA, R_acid = 0.15) < Vcut && break
    end
    (; A = r0.A, B = r0.B, pol = r0.pol[end], full, left = Plante.held(pos, neg, AREA))
end

"""
    night(day; gear = 6, reef = 1.0, from = 18.0, to = 30.0, dt = 60.0, Qb = 4.0) -> NamedTuple

One island night of day `day` (island days since the start) from hour `from` to `to` (30 = 6 am next day).
`Qb` (N m) the neck bearing's friction torque (ASSUMED ~ mu 0.12 x journal 0.06 m x 57 kg of sails and stocks).
Returns the per-step trace (hour, wind at hub, sails rpm, amps, gas) and what the jar holds in the morning.
"""
function night(day; gear = 6, reef = 1.0, from = 18.0, to = 30.0, dt = 60.0, Qb = 4.0, jar = day_jar())
    bem = Mill.rotor(Mill.Sails(); reef)
    dyn = Mill.Dynamo()
    plates = (jar.A, jar.B); pol = jar.pol
    pos, neg = pol > 0 ? plates : reverse(plates)
    evening = Plante.held(pos, neg, AREA)
    k = Plante.Kin(); Erest = k.E_s - k.E_n
    tr = (h = Float64[], U = Float64[], rpm = Float64[], I = Float64[], gas = Float64[], held = Float64[], coil = Float64[])
    Ah_in = 0.0; gas_l = 0.0; Ω = 0.0
    for t in from*3600:dt:to*3600-dt
        h = t / 3600
        U10, _ = Weather.mean_wind(day + h / 24; hour = mod(h, 24))
        U = Weather.at_height(U10, HUB; z0 = Weather.Z0_SAND)
        R = Mill.coil_R(dyn) + dyn.R_ext - 0.15
        Idyn(Ωs) = max(0.0, (dyn.ke * gear * Ωs - Erest) / (R + 0.15))      # first guess of the loop current
        net(Ωs) = first(Mill.torque(bem..., U, Ωs)) - Qb - gear * dyn.ke * Idyn(Ωs)
        # the sails' speed: the highest Ω where the torques balance (bisection on the falling side), 0 if stalled
        if net(1e-3) <= 0
            Ω = 0.0
        else
            lo, hi = 1e-3, 40.0
            for _ in 1:60
                m = (lo + hi) / 2
                net(m) > 0 ? (lo = m) : (hi = m)
            end
            Ω = lo
        end
        E = dyn.ke * gear * Ω
        I = 0.0; gas = 0.0
        if E > Erest
            r = Plante.form(schedule = [(dt / 3600, pol)], E_src = E, R_src = R, area = AREA, R_acid = 0.15,
                            dt = dt, plates = plates)
            I = r.I[end]; gas = (r.O2[end] + r.H2[end]) * 22.4      # litres/s at STP
        end
        dyn.I = I
        Mill.step!(dyn, gear * Ω, E - I * R, dt)                     # the coil's heat at this current
        Ah_in += I * dt / 3600; gas_l += gas * dt
        push!(tr.h, h); push!(tr.U, U); push!(tr.rpm, Ω * 60 / 2π); push!(tr.I, I); push!(tr.gas, gas)
        push!(tr.held, Plante.held(pos, neg, AREA)); push!(tr.coil, Mill.hot_spot(dyn))
    end
    (; tr, evening, morning = Plante.held(pos, neg, AREA), full = jar.full, Ah_in, gas_l, day, gear, reef,
       plates = (pos, neg))   # s232: the morning jar itself, (positive, negative), for the cart's dawn run
end

"""
    nights(; days = 0:6, gear = 6, path) -> Vector

The :run job: one night each for `days`, each from the same drawn-down jar, written to `path` (Serialization).
"""
function nights(; days = 0:6, gear = 6, reef = 1.0, path = joinpath(@__DIR__, "data", "nightshift.jls"))
    out = [night(d; gear, reef) for d in days]
    open(io -> Main.Serialization.serialize(io, out), path, "w")
    [(n.day, round(1000n.evening; digits = 1), round(1000n.morning; digits = 1), round(1000n.Ah_in; digits = 1),
      round(n.gas_l; digits = 2)) for n in out]
end

end
