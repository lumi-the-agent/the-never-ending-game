# s247: a kite on a line wound round the cart's drive drum (projects/kite.md).
#
# Kite: point mass with an orientation set by its tether (its "up" is along the line, outward) and a heading in the
# tangent plane. Aerodynamics: CL, CD, CS over angle of attack and sideslip from VortexStepMethod.jl on the TU Delft
# V3 leading-edge-inflatable kite with its CFD section polars (tools/kite/vsm_table.jl), at the island kite's own
# area. Steering: the turn-rate law measured on real LEI kites (Erhard & Strauch 2013, J. Guid. Control Dyn.:
# psi_dot = g_k * v_a * u_s), g_k scaled by span. Power/depower: the trim pitch moves the angle of attack.
# Line: a straight spring-damper (Dyneema, EA) of the reeled length, plus its own drag lumped at the kite.
# Drum: the cart's drive drum, geared to the drum motor; the motor is wired straight to the jars, so when the line
# pulls the drum faster than the motor's EMF equals the jars' voltage it CHARGES them. Wired one way, an unloaded DC
# motor runs at its no-load speed in the PAY-OUT direction (s247 lesson), so the reel-in needs the reversing switch
# (pol = -1), as real pumping kite stations reverse their machine. The cycle's net watt-hours are what falls out.
using StaticArrays, LinearAlgebra, Serialization

const KV3 = SVector{3,Float64}

Base.@kwdef struct KiteParams
    area::Float64 = 0.9            # m2 projected (V3 shape scaled 0.21: span 1.75 m)
    span::Float64 = 1.75
    mass::Float64 = 0.35           # kg, ripstop canopy + inflated tubes + bridle
    gk::Float64 = 0.072 * 8.3 / 1.75   # rad/m per unit steering: V3's measured g_k ~0.072, scaled by 1/span
    alpha_power::Float64 = -4.0    # deg trim added to the flow angle, powered
    alpha_depower::Float64 = -18.0  # deg, depowered (reel-in)
    line_d::Float64 = 0.0015       # m, Dyneema
    line_EA::Float64 = 4.0e4       # N
    line_cd::Float64 = 1.1
    rho::Float64 = 1.225
    rd::Float64 = 0.12             # m, line drum on the axle
    gear::Float64 = 15.0           # spur 120 : pinion 8
    J::Float64 = 0.15              # kg m2, drum + wheels + motor reflected
    km::Float64 = 0.08             # V s/rad, the drum motor (hillrun.jl HR_KM)
    R::Float64 = 0.35 + 3 * 0.04   # ohm, armature + brushes + three jars
    emf_jar::Float64 = 2.05
    njars::Int = 3
    Lmin::Float64 = 8.0            # m of line the drum stops at (a peg)
    Lmax::Float64 = 45.0
    mu_sand::Float64 = 0.6         # ripstop/Dacron on dry sand (s249)
end

mutable struct KiteState
    p::KV3          # kite relative to the drum, m (x east, y north, z up)
    v::KV3
    psi::Float64    # heading in the tangent plane: 0 = toward the zenith, + = toward the side
    L::Float64      # line paid out, m
    w::Float64      # drum angular speed, rad/s (+ = paying out)
    T::Float64      # line tension, N
    I::Float64      # current INTO the jars, A
    E::Float64      # J delivered into the jars (net)
    t::Float64
end

kite_table(path = joinpath(@__DIR__, "data", "kite_vsm.jls")) = deserialize(path)

function bilin(tab, M, a, b)
    as, bs = tab.alphas, tab.betas
    a = clamp(a, as[1], as[end]); b = clamp(b, bs[1], bs[end])
    i = clamp(searchsortedlast(as, a), 1, length(as) - 1); j = clamp(searchsortedlast(bs, b), 1, length(bs) - 1)
    fa = (a - as[i]) / (as[i+1] - as[i]); fb = (b - bs[j]) / (bs[j+1] - bs[j])
    (1 - fa) * (1 - fb) * M[i, j] + fa * (1 - fb) * M[i+1, j] + (1 - fa) * fb * M[i, j+1] + fa * fb * M[i+1, j+1]
end

"""
CL, CD at angle of attack `a` (deg): the VSM table up to its last angle, past it the Viterna-Corrigan post-stall
extrapolation (Viterna & Corrigan 1982, as in wind-turbine codes like AeroDyn): from the last solved point to a flat
plate broadside at 90 deg (CL -> 0, CD -> CDmax = 1.11 + 0.018 AR). The VSM's section polars hold CL ~0.9 to 90 deg
(they clamp past their data), which kept a depowered kite at the zenith pulling as hard as a powered one.
"""
function kite_clcd(tab, a, b; AR = 3.6)
    as = tab.alphas[end]
    a <= as && return bilin(tab, tab.CL, a, b), bilin(tab, tab.CD, a, b)
    CLs = bilin(tab, tab.CL, as, b); CDs = bilin(tab, tab.CD, as, b)
    CDmax = 1.11 + 0.018 * AR
    s_, c_ = sind(as), cosd(as)
    A2 = (CLs - CDmax * s_ * c_) * s_ / c_^2
    B2 = (CDs - CDmax * s_^2) / c_
    a = min(a, 90.0)
    CL = CDmax / 2 * sind(2a) + A2 * cosd(a)^2 / sind(a)
    CD = CDmax * sind(a)^2 + B2 * cosd(a)
    return CL, CD
end

function kite_start(L = 20.0; elev = 35.0, wdir = 0.0)
    e = KV3(cosd(elev) * cos(wdir), cosd(elev) * sin(wdir), sind(elev))
    KiteState(L .* e, zero(KV3), 0.0, L, 0.0, 0.0, 0.0, 0.0, 0.0)
end

"Kite frame: e_r (line, outward = kite up), x (nose), y (span)."
function kite_frame(s::KiteState)
    er = normalize(s.p)
    up = KV3(0, 0, 1) - dot(KV3(0, 0, 1), er) * er
    up = norm(up) < 1e-6 ? KV3(1, 0, 0) : normalize(up)
    side = cross(er, up)
    x = cos(s.psi) * up + sin(s.psi) * side
    return er, x, cross(er, x)
end

"""
One step. `wind(z)` gives the wind vector (m/s) at height z above the drum; `steer` in -1..1; `power` in 0..1
(1 = powered trim, 0 = depowered); `brake` true holds the drum (circuit open, pawl in).
"""
function kite_step!(s::KiteState, P::KiteParams, tab, wind, dt; steer = 0.0, power = 1.0, brake = false, pol = 1,
                    line = nothing)
    er, xk, yk = kite_frame(s)
    va = wind(max(s.p[3], 0.2)) - s.v                  # air relative to the kite
    V = norm(va); u = va / max(V, 1e-6)
    alpha = rad2deg(atan(dot(u, er), -dot(u, xk))) + P.alpha_depower + power * (P.alpha_power - P.alpha_depower)
    beta = rad2deg(asin(clamp(dot(u, yk), -1, 1)))
    q = 0.5 * P.rho * V^2
    CL, CD = kite_clcd(tab, alpha, beta); CS = bilin(tab, tab.CS, alpha, beta)
    # lift is perpendicular to the flow AND to the span (it lies in the kite's symmetry plane): a kite flying
    # sideways to its nose gets its lift tilted toward the nose, which is what makes it go where it points
    lhat = cross(yk, u); lhat = norm(lhat) < 1e-6 ? er : normalize(lhat)
    dot(lhat, er) < 0 && (lhat = -lhat)
    shat = yk - dot(yk, u) * u; shat = norm(shat) < 1e-6 ? yk : normalize(shat)
    CDl = P.line_cd * P.line_d * s.L / (4 * P.area)    # the line's drag, a quarter of it felt at the kite
    F = q * P.area * (CL * lhat + (CD + CDl) * u + CS * shat) + KV3(0, 0, -9.81 * P.mass)
    # line
    d = norm(s.p); vr = dot(s.v, er)
    k = P.line_EA / s.L; c = 2 * sqrt(k * P.mass)
    if line === nothing                                # the line as one damped spring along e_r
        T = d > s.L ? max(0.0, k * (d - s.L) + c * (vr - P.rd * s.w)) : 0.0
        F -= T * er
    else                                               # a real line (s248): (pull on the kite, tension at the drum)
        F += line[1]; T = line[2]
    end
    # ground
    s.v += dt * F / P.mass
    s.p += dt * s.v
    if s.p[3] < 0.3                                    # on the sand: Coulomb friction from the real normal force
        # (s249: it used to halve the sliding speed every step, a glue trap no wind could drag it out of, #1008)
        N = max(0.0, -F[3]); vh = KV3(s.v[1], s.v[2], 0.0); sp = norm(vh)
        dv = min(sp, dt * P.mu_sand * N / P.mass)
        vh = sp > 1e-9 ? vh * (1 - dv / sp) : vh
        s.p = KV3(s.p[1], s.p[2], 0.3); s.v = KV3(vh[1], vh[2], max(s.v[3], 0.0))
    end
    s.psi = mod(s.psi + dt * P.gk * V * clamp(steer, -1, 1) + pi, 2pi) - pi
    # drum: line torque against the motor wired to the jars
    Vb = P.njars * P.emf_jar
    wm = P.gear * s.w
    Ig = (P.km * wm - pol * Vb) / P.R                  # the machine's current, generator sense
    I = pol * Ig                                       # + = charging the jars
    if brake
        s.w = 0.0; I = 0.0
    else
        tau = T * P.rd - P.gear * P.km * Ig - 0.02 * s.w  # bearing friction
        s.w += dt * tau / P.J
        s.L += dt * P.rd * s.w
        if s.L < P.Lmin || s.L > P.Lmax           # the peg at either end lifts the brush: circuit open
            s.L = clamp(s.L, P.Lmin, P.Lmax); s.w = 0.0; I = 0.0
        end
    end
    s.T = T; s.I = I; s.E += dt * I * Vb; s.t += dt
    return s
end

"""
Autopilot that flies figure-eights downwind (the film's pilot; the player steers with the mouse): aims at two
points at +-`az` deg azimuth, `el` deg elevation, turning upward at each end (the way kite pilots fly them).
"""
function kite_pilot(s::KiteState, wdir; az = 28.0, el = 30.0, side = Ref(1), gain = 1.2)
    er, xk, yk = kite_frame(s)
    r = norm(s.p)
    azk = rad2deg(atan(s.p[2], s.p[1]) - wdir); azk = mod(azk + 180, 360) - 180
    if side[] * azk > az; side[] = -side[]; end
    tgt = KV3(cosd(el) * cos(wdir + deg2rad(side[] * az)), cosd(el) * sin(wdir + deg2rad(side[] * az)), sind(el))
    dvec = tgt - er; dvec -= dot(dvec, er) * er
    want = atan(dot(dvec, cross(er, normalize(KV3(0, 0, 1) - er[3] * er))), dot(dvec, normalize(KV3(0, 0, 1) - er[3] * er)))
    # turn through 'up', never through 'down': both angles in (-pi, pi], plain difference (crossing 0 = the zenith side)
    ps = mod(s.psi + pi, 2pi) - pi
    return clamp(gain * (want - ps), -1, 1)
end
