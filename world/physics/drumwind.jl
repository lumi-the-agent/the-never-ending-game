# s250 (projects/kite.md, idea "the hemp lays itself on the drum"): the kite's hemp line winding onto the cart's oak
# drum BY CONTACT. The rope is a chain of beads one diameter apart (XPBD stretch-only, Gauss-Seidel), each bead a sphere
# of the rope's radius: it collides with the drum barrel, both flanges and every other bead (its own earlier turns),
# with Coulomb friction (position-based: static while the slip is under mu x the push-out, else kinetic). The first bead
# is tied to the barrel and turns with it. A wooden fairlead eye rides a screw geared to the drum (a level-wind): the
# rope passes through the eye and nothing else steers it. Whether the turns lie side by side, cross or pile up comes
# out of contact and tension. The effective radius is measured where the beads lie.
# CPU prototype (s250): check the physics, then port the contact loop to a Mantle kernel.
using LinearAlgebra, StaticArrays
const V3 = SVector{3,Float64}

Base.@kwdef struct DrumSpec
    R::Float64 = 0.035           # m, barrel radius (CJ_RH)
    W::Float64 = 0.045           # m, half width between the flanges
    Rf::Float64 = 0.075          # m, flange radius
    dia::Float64 = 0.004         # m, hemp line
    rho::Float64 = 0.009         # kg/m
    mu::Float64 = 0.45           # hemp on oak and hemp on hemp
    eye::V3 = V3(0.0, 0.0, 0.30) # fairlead eye centre (drum axis = y, through the origin), straight above
    eye_r::Float64 = 0.004       # eye bore radius (beyond the rope radius)
    lead::Float64 = 0.0          # m of eye travel per drum turn; 0 -> one rope diameter (a level wind)
end

mutable struct DrumWind
    s::DrumSpec
    x::Vector{V3}; xo::Vector{V3}
    theta::Float64               # drum angle
    eyey::Float64; eyedir::Float64
    t::Float64
end

"Rope of `L` metres hanging from the eye up toward the kite (direction `up`), its first bead tied to the barrel."
function DrumWind(s::DrumSpec = DrumSpec(); L = 3.0, up = normalize(V3(0.6, 0, 1.0)))
    l0 = s.dia; n = round(Int, L / l0) + 1
    a = V3(0.0, -s.W + s.dia, s.R + s.dia / 2)          # tie point, top of the barrel by the left flange
    x = V3[]
    push!(x, a)
    # first straight up to the eye, then on toward the kite
    while norm(s.eye - x[end]) > l0; push!(x, x[end] + l0 * normalize(s.eye - x[end])); end
    while length(x) < n; push!(x, x[end] + l0 * up); end
    DrumWind(s, x, copy(x), 0.0, a[2], 1.0, 0.0)
end

rotY(th) = SMatrix{3,3}(cos(th), 0, -sin(th), 0, 1, 0, sin(th), 0, cos(th))   # columns; rotation about y

"""
    wind_step!(d, h, omega; T, up, iters) -> tension at the eye

One step of `h` s with the drum turning at `omega` rad/s (+ = reeling in) and a pull `T` N on the free end along `up`.
"""
function wind_step!(d::DrumWind, h, omega; T = 20.0, up = normalize(V3(0.6, 0, 1.0)), iters = 8,
                    grid = Dict{NTuple{3,Int},Vector{Int}}())
    s = d.s; x = d.x; xo = d.xo; n = length(x); l0 = s.dia; r = s.dia / 2
    m = s.rho * l0; g = V3(0, 0, -9.81)
    dth = omega * h; d.theta += dth; d.t += h
    # level wind: the eye moves one rope diameter (or `lead`) per turn, reversing at the flanges
    lead = s.lead > 0 ? s.lead : s.dia
    d.eyey += d.eyedir * lead * dth / (2pi)
    lim = s.W - r
    d.eyey > lim && (d.eyey = 2lim - d.eyey; d.eyedir = -1.0)
    d.eyey < -lim && (d.eyey = -2lim - d.eyey; d.eyedir = 1.0)
    eye = V3(s.eye[1], d.eyey, s.eye[3])
    # predict: inertia, weight, light air damping; the free end carries the kite's pull
    xp = copy(x)
    for i in 2:n
        v = (x[i] - xo[i]) * 0.999
        f = m * g + (i == n ? T * up : zero(V3))
        xo[i] = x[i]; x[i] = x[i] + v + h^2 * f / m
    end
    # the tie bead turns with the barrel
    Rm = rotY(dth); xo[1] = x[1]; x[1] = Rm * x[1]
    # spatial hash of the beads near the drum (only they can touch each other on the barrel)
    empty!(grid); cs = 2r
    key(p) = (floor(Int, p[1] / cs), floor(Int, p[2] / cs), floor(Int, p[3] / cs))
    near(p) = hypot(p[1], p[3]) < s.Rf + 2r && abs(p[2]) < s.W + 2r
    for it in 1:iters
        # stretch-only links (a rope does not push)
        for i in 1:n-1
            dv = x[i+1] - x[i]; L = norm(dv); L <= l0 && continue
            wa = i == 1 ? 0.0 : 1.0; wb = 1.0
            c = (L - l0) / (wa + wb) * dv / L
            x[i] += wa * c; x[i+1] -= wb * c
        end
        # the fairlead eye: a bead in the eye's plane (z band) stays within the bore
        for i in 2:n
            dz = x[i][3] - eye[3]; abs(dz) > l0 && continue
            q = V3(x[i][1] - eye[1], x[i][2] - eye[2], 0.0); qn = norm(q)
            qn > s.eye_r && (x[i] -= (qn - s.eye_r) * q / qn)
        end
        # bead-bead contact (non-neighbours), with friction
        if it == 1 || it == iters ÷ 2
            empty!(grid)
            for i in 1:n; near(x[i]) && push!(get!(grid, key(x[i]), Int[]), i); end
        end
        for (k, list) in grid, i in list
            for a in -1:1, b in -1:1, c in -1:1
                other = get(grid, (k[1] + a, k[2] + b, k[3] + c), nothing); other === nothing && continue
                for j in other
                    j <= i + 2 && continue
                    dv = x[j] - x[i]; L = norm(dv); L >= 2r && continue
                    nn = dv / max(L, 1e-12); pen = 2r - L
                    wi = i == 1 ? 0.0 : 1.0; wj = 1.0; ws = wi + wj
                    x[i] -= wi / ws * pen * nn; x[j] += wj / ws * pen * nn
                    # friction: relative slip this step, tangential part
                    du = (x[j] - xo[j]) - (x[i] - xo[i]); dt = du - dot(du, nn) * nn; dtl = norm(dt)
                    dtl < 1e-12 && continue
                    corr = dtl <= s.mu * pen ? dt : dt * (s.mu * pen / dtl)
                    x[i] += wi / ws * corr; x[j] -= wj / ws * corr
                end
            end
        end
        # barrel and flanges, with friction against the turning surface
        for i in 2:n
            p = x[i]; rr = hypot(p[1], p[3])
            if abs(p[2]) < s.W && rr < s.R + r                         # on the barrel
                nn = V3(p[1], 0, p[3]) / max(rr, 1e-12); pen = s.R + r - rr
                p += pen * nn
                vs = Rm * xo[i] - xo[i]                                 # where the surface carried this point
                du = (p - xo[i]) - vs; dt = du - dot(du, nn) * nn; dtl = norm(dt)
                dtl > 1e-12 && (p -= dtl <= s.mu * pen ? dt : dt * (s.mu * pen / dtl))
                x[i] = p
            end
            p = x[i]; rr = hypot(p[1], p[3])
            if rr < s.Rf && abs(p[2]) > s.W - r && abs(p[2]) < s.W + 0.01  # against a flange's inner face
                x[i] = V3(p[1], sign(p[2]) * (s.W - r), p[3])
            end
        end
    end
    dv = x[end] - x[end-1]
    return T
end

"Effective radius where the rope lies: mean distance from the axis of the beads on the drum, and how many turns."
function wound(d::DrumWind)
    s = d.s; r = s.dia / 2
    on = [p for p in d.x if hypot(p[1], p[3]) < s.Rf && abs(p[2]) < s.W + r]
    isempty(on) && return (; reff = s.R, n = 0, layers = 0.0, len = 0.0)
    rr = [hypot(p[1], p[3]) for p in on]
    (; reff = sum(rr) / length(rr), n = length(on), len = length(on) * s.dia, layers = (maximum(rr) - s.R) / s.dia + 0.5)
end

"Reel in for `seconds` at `omega`; returns snapshots every `every` s (bead positions, eye y, wound())."
function run_wind(; seconds = 4.0, h = 2e-4, omega = 6.0, T = 15.0, L = 2.0, every = 0.05, s = DrumSpec())
    d = DrumWind(s; L)
    snaps = []; next = 0.0; grid = Dict{NTuple{3,Int},Vector{Int}}()
    while d.t < seconds
        if d.t >= next - 1e-12
            push!(snaps, (; t = d.t, x = copy(d.x), eyey = d.eyey, theta = d.theta, w = wound(d)))
            next += every
        end
        wind_step!(d, h, omega; T, grid)
        all(p -> all(isfinite, p), d.x) || error("drumwind: rope blew up at t = $(d.t)")
    end
    (; d, snaps)
end
