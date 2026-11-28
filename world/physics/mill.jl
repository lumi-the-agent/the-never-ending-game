# The windmill's rotor (s185, projects/windmill.md): four canvas common sails on lattice arms, solved by blade element
# momentum theory with CCBlade.jl (BYU FLOW Lab, RomeoDB s185: Rotor, Section, simple_op, solve, thrusttorque, nondim;
# guaranteed-convergence BEM with Prandtl tip/hub loss). Nothing is tabulated per rotor: any number of sails, any chord,
# twist or reef gives its own torque from the section polar below. The wind it sees is weather.jl's at the mill's own
# place and hub height (the same gust field the grass leans in).
#
# s185 check (6 m/s, R 2 m, 4 sails, chord 0.45 m, twist 22 -> 6 deg): Cp peaks at 0.20 near tip speed ratio 2.6
# (traditional European mills measure 0.15-0.2 at 2-2.5), starting torque 13.7 N m (self-starting), runaway near
# lambda 3.9 unloaded; half-reefed (chord/2) peaks at 0.18 near lambda 3. 0.02 ms per solve.
# CCBlade 1.0 is in the game env since s185 (added with preserve = PRESERVE_ALL: no other version changed).
module Mill

using CCBlade

"""
Canvas on a lattice as a thin flat plate (angle `α` in rad): attached, thin-airfoil lift 2πα (x0.9 for the sag);
separated, a flat plate's normal force cn = 1.3 sin α (low aspect ratio) split into lift and drag. A sail of aspect
ratio about 4 stalls late and gently (`stall` 15 deg, over `width` 2 deg). `cd0` 0.10: the bars, hems and sag of a
common sail, far above a smooth airfoil's 0.01 (with 0.02 the rotor gave Cp 0.35, beyond any canvas mill measured).
"""
function canvas(α, Re, M; cd0 = 0.10, stall = 15.0, width = 2.0)
    a = abs(α); s = sign(α)
    cl_att = 0.9 * 2π * sin(a) * cos(a)
    cn = 1.3 * sin(a)
    w = 1 / (1 + exp(-(rad2deg(a) - stall) / width))
    cl = (1 - w) * cl_att + w * cn * cos(a)
    cd = cd0 + (1 - w) * 0.3 * sin(a)^2 + w * cn * sin(a)
    return s * cl, cd
end

"A mill's sails: tip radius `R`, heel radius `Rh` (where the canvas starts), `B` sails, chord and twist at the heel and tip."
Base.@kwdef struct Sails
    R::Float64 = 2.0
    Rh::Float64 = 0.35
    B::Int = 4
    chord::Float64 = 0.45
    twist_heel::Float64 = 22.0     # deg from the plane of the sails: the millwrights' 'weather'
    twist_tip::Float64 = 6.0
    n::Int = 12
end

"The BEM rotor and its sections with the canvas set to `reef` (1 = full, 0.5 = rolled to half its width)."
function rotor(s::Sails; reef = 1.0)
    r = range(s.Rh + 0.07, s.R - 0.07; length = s.n)
    tw = deg2rad.(range(s.twist_heel, s.twist_tip; length = s.n))
    secs = Section.(r, fill(s.chord * reef, s.n), tw, Ref(canvas))
    return Rotor(s.Rh, s.R, s.B; turbine = true), secs, collect(r)
end

"""
Aerodynamic torque (N m) and thrust (N) on the sails at wind `V` (m/s) and rotor speed `Ω` (rad/s), air density `ρ`.
"""
function torque(rot, secs, r, V, Ω; ρ = 1.225)
    V < 0.05 && return 0.0, 0.0
    Ω = max(Ω, 1e-3)
    ops = simple_op.(V, Ω, r, ρ)
    out = solve.(Ref(rot), secs, ops)
    T, Q = thrusttorque(rot, secs, out)
    return Q, T
end

"""
The drum motor run backwards as the mill's dynamo (s187): commutated EMF = `ke` x its own speed, coil resistance
rising with the copper's temperature (0.39 %/K), and a coil temperature from I^2 R in against air out. The drum spins,
so it cools itself: a rotating cylinder of diameter `D` in still air, Nu = 0.133 Re^(2/3) Pr^(1/3) (Becker; Kays &
Bjorklund), never below natural convection (h 10), plus radiation (h 6.5 at a dull enamel's 0.8). The inside of the
wound bundle (side `a`, wound copper and cotton k ~ 0.5 W/m K) runs hotter than its surface by q''' a^2 / 8k.
Defaults are the iron drum bench (physics/motor.jl iron_drum_bench: 2 coils x 80 turns of 0.7 mm, 46 m, 159 g Cu,
ke 0.052 V s/rad, coil 2.01 Ohm at 20 C, drum 54 mm).
"""
Base.@kwdef mutable struct Dynamo
    ke::Float64 = 0.0517
    Rw20::Float64 = 2.01
    R_ext::Float64 = 0.25          # two copper brushes 0.05 each + jar acid and cords 0.15
    τfric::Float64 = 0.019         # N m at the dynamo's shaft
    C::Float64 = 61.2              # J/K: 159 g copper
    A::Float64 = 0.0153            # m2: outer surface of the two wound bundles
    a::Float64 = 0.0066            # m: bundle side
    vol::Float64 = 2.53e-5         # m3: the two bundles
    D::Float64 = 0.054
    T::Float64 = 15.0              # coil surface, C
    I::Float64 = 0.0
end

coil_R(d::Dynamo) = d.Rw20 * (1 + 0.0039 * (d.T - 20))

"Heat transfer coefficient (W/m2 K) of the spinning drum at `ω` rad/s."
function coil_h(d::Dynamo, ω)
    ν, k, Pr = 1.6e-5, 0.027, 0.71
    Re = abs(ω) * d.D^2 / ν
    return 6.5 + max(10.0, 0.133 * Re^(2 / 3) * Pr^(1 / 3) * k / d.D)
end

"The hottest turn, inside the bundle (C)."
hot_spot(d::Dynamo) = d.T + d.I^2 * coil_R(d) / d.vol * d.a^2 / (8 * 0.5)

"""
One step of the dynamo at its own speed `ω` (rad/s) on a cell that stands at `E_cell` volts: current only while the
EMF beats the cell (a CUTOUT; without one the jar would run back through the coil in every lull), the coil's heat.
Returns the torque it takes at its shaft (N m).
"""
function step!(d::Dynamo, ω, E_cell, dt; T_air = 15.0)
    R = coil_R(d) + d.R_ext
    d.I = max(0.0, (d.ke * ω - E_cell) / R)
    P = d.I^2 * coil_R(d)
    d.T += dt * (P - coil_h(d, ω) * d.A * (d.T - T_air)) / d.C
    return d.ke * d.I + (ω > 1e-3 ? d.τfric : 0.0)
end

"Power coefficient at tip speed ratio λ (for checks and the journal)."
function cp(s::Sails, λ; V = 6.0, reef = 1.0, ρ = 1.225)
    rot, secs, r = rotor(s; reef)
    Ω = λ * V / s.R
    Q, T = torque(rot, secs, r, V, Ω; ρ)
    return Q * Ω / (0.5 * ρ * V^3 * π * s.R^2)
end

end
