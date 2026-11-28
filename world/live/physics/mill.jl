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

"Power coefficient at tip speed ratio λ (for checks and the journal)."
function cp(s::Sails, λ; V = 6.0, reef = 1.0, ρ = 1.225)
    rot, secs, r = rotor(s; reef)
    Ω = λ * V / s.R
    Q, T = torque(rot, secs, r, V, Ω; ρ)
    return Q * Ω / (0.5 * ρ * V^3 * π * s.R^2)
end

end
