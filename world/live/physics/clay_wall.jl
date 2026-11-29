# A thrown clay wall on a turning wheel head, in 3D MPM on the GPU (s204, projects/pottery.md step 1).
# Runs in the trial env dev/mpmtry (Tesserae on Mantle: dev/mpmtry/mantle_glue.jl), not in the game's env.
#
# Wet throwing clay as an elasto-viscoplastic von Mises solid (Bingham with an elastic predictor): shear modulus G,
# bulk modulus K, yield shear stress tau_y on tau = |dev sigma| / sqrt 2, the overstress relaxing with a plastic
# viscosity eta_p (Perzyna). Hypoelastic with the Jaumann rate, so the stress turns with the spinning clay.
# The wheel head is a sticky floor turning at omega (the grid nodes under z_wheel take its velocity); gravity and
# the spin (centrifugal pull) load the wall. A wall pulled too high or too thin yields at its foot and folds.
# The wall's thickness varies a little round the pot (+-dthick cos theta), the way a hand-pulled wall does: that is
# what makes it go lopsided.
#   include("physics/clay_wall.jl"); r = clay_wall(; H = 0.24, wall = 0.005)
using Tesserae, Mantle, KernelAbstractions, LinearAlgebra, Serialization
include(joinpath(@__DIR__, "..", "..", "dev", "mpmtry", "mantle_glue.jl"))

module ClayWall
using Tesserae, LinearAlgebra
const T = Float32

const GridProp = @NamedTuple begin
    x   :: Vec{3,T}
    m   :: T
    m⁻¹ :: T
    v   :: Vec{3,T}
    vⁿ  :: Vec{3,T}
    mv  :: Vec{3,T}
    f   :: Vec{3,T}
end
const ParticleProp = @NamedTuple begin
    x  :: Vec{3,T}
    m  :: T
    V  :: T
    v  :: Vec{3,T}
    ∇v :: SecondOrderTensor{3,T,9}
    σ  :: SymmetricSecondOrderTensor{3,T,6}
end

"Elastic predictor (Jaumann), then von Mises return with Perzyna overstress relaxation."
@inline function clay_stress(σ, ∇v, dt, G, K, τy, ηp)
    D = symmetric(∇v); W = skew(∇v)
    σr = σ + symmetric(W * σ - σ * W) * dt                     # the stress turns with the clay
    σt = σr + (2G * dev(D) + K * tr(D) * one(D)) * dt
    s = dev(σt); p = tr(σt) / 3
    τ = norm(s) / sqrt(T(2))
    τ <= τy && return σt
    # overstress relaxes over eta_p / G: tau_new = tau_y + (tau - tau_y) / (1 + G dt / eta_p)
    τn = τy + (τ - τy) / (1 + G * dt / ηp)
    return s * (τn / τ) + p * one(s)
end

"Grid velocity with the wheel head (sticky, turning at ω about z) under z_w and still side walls."
@inline function wheel_bc(x, v, ω, zw, rw)
    r2 = x[1]^2 + x[2]^2
    if x[3] < zw
        return r2 < rw^2 ? Vec(-ω * x[2], ω * x[1], zero(T)) : zero(v)
    end
    return v
end

"""
A fingertip: a rigid sphere (centre c, radius rt, velocity vt) the clay cannot flow into. Grid nodes within it lose the
part of their velocity (relative to the tip) that goes into the sphere: frictionless contact, so the clay turning on
the wheel slides past the finger while the finger pushes it aside and carries it up.
"""
@inline function tip_bc(x, v, c, rt, vt)
    d = x - c
    r = norm(d)
    (r < rt && r > T(1e-6)) || return v
    n = d / r
    vn = (v - vt) ⋅ n
    return vn < 0 ? v - vn * n : v
end

"""
The force the clay puts on a fingertip this step: the momentum tip_bc takes out of the grid nodes inside it, per dt,
reversed (what the tip does to the clay, the clay does to the tip). Call after step! (grid holds vⁿ, f, m).
"""
@inline function tip_push(x, m, vn, f, mi, dt, ω, zw, rw, c, rt, vt)
    vtrial = wheel_bc(x, vn + (f * mi) * dt, ω, zw, rw)
    return (m / dt) * (vtrial - tip_bc(x, vtrial, c, rt, vt))
end
function tip_reaction(grid, dt, prm, c, vt)
    (; ω, zw, rw, rt) = prm
    return reduce(+, tip_push.(grid.x, grid.m, grid.vⁿ, grid.f, grid.m⁻¹, dt, ω, zw, rw, Ref(c), rt, Ref(vt));
                  init = zero(Vec{3,T}))
end

function step!(grid, ps, weights, dt, prm)
    (; G, K, τy, ηp, ω, zw, rw, gz, c1, c2, v1, v2, rt) = prm
    update!(weights, ps, grid.x)
    @P2G grid=>i ps=>p weights=>ip begin
        m[i]  = @∑ w[ip] * m[p]
        mv[i] = @∑ w[ip] * m[p] * v[p]
        f[i]  = @∑ -V[p] * σ[p] * ∇w[ip] + w[ip] * m[p] * Vec(zero(T), zero(T), gz)
        m⁻¹[i] = inv(m[i]) * !iszero(m[i])
        vⁿ[i]  = wheel_bc(x[i], mv[i] * m⁻¹[i], ω, zw, rw)
        v[i]   = tip_bc(x[i], tip_bc(x[i], wheel_bc(x[i], vⁿ[i] + (f[i] * m⁻¹[i]) * dt, ω, zw, rw), c1, rt, v1), c2, rt, v2)
    end
    @G2P grid=>i ps=>p weights=>ip begin
        v[p] += @∑ w[ip] * (v[i] - vⁿ[i])
        ∇v[p] = @∑ v[i] ⊗ ∇w[ip]
        x[p] += @∑ w[ip] * v[i] * dt
        σ[p] = clay_stress(σ[p], ∇v[p], dt, G, K, τy, ηp)
        V[p] = (1 + tr(∇v[p]) * dt) * V[p]
    end
end
end # module

"""
    clay_wall(; H, wall, R, ...) -> (; frames, times, prm, n)

Simulate a thrown cylinder (inner radius R, wall thickness `wall` +- `dthick`, height H) standing on the wheel head
turning at `rpm`, for `t_end` seconds; particle positions every `every` seconds (3 x n Float32 matrices).
`pull = (; gap, rt, t_close, u, z0, ztop)`: two fingertips (spheres of radius rt) pinch the wall at azimuth 0, one
inside and one outside, closing from the wall's thickness to `gap` over `t_close` s at height z0 over the head, then
rising at u m/s to ztop: the wall turns through the pinch and is thinned and carried up, the way a potter pulls.
"""
function clay_wall(; H = 0.24, wall = 0.005, dthick = 0.0012, R = 0.045, h = 0.0025, rpm = 90.0, t_end = 1.6,
                   every = 0.04, ρ = 1800.0, G = 6e4, K = 4e5, τy = 1500.0, ηp = 60.0, ramp = 0.15,
                   out = nothing, pull = nothing, margin = 0.06, react = false)
    T = ClayWall.T
    zw = T(2h)                                             # the wheel head's top: two cells of floor below
    ext = R + wall + margin                                # room round the pot: clay flung past it would freeze
    mesh = CartesianMesh(T, T(h), (-ext, ext), (-ext, ext), (0, zw + H + 0.04))
    grid = generate_grid(ClayWall.GridProp, mesh)
    ps = generate_particles(ClayWall.ParticleProp, grid.x)
    ps.V .= volume(grid.x) / length(ps)
    filter!(ps) do pt
        x, y, z = pt.x
        r = hypot(x, y); θ = atan(y, x)
        t = wall + dthick * cos(θ)
        zw < z < zw + H && R < r < R + t || (zw < z < zw + 0.012 && r < R + t)   # wall + a base
    end
    ω = T(rpm * 2pi / 60)
    @. ps.m = T(ρ) * ps.V
    ps.v .= map(x -> Vec(-ω * x[2], ω * x[1], zero(T)), ps.x)   # spinning with the wheel
    @. ps.σ = zero(ps.σ)
    weights = generate_basis_weights(T, BSpline(Quadratic()), grid.x, length(ps))
    n = length(ps)
    gg, pg, wg = mantle(grid), mantle(ps), mantle(weights)
    c = sqrt((K + 4G / 3) / ρ)
    dt = T(0.4h / (c + ω * (R + wall)))
    frames = Matrix{Float32}[]; times = Float64[]; tipframes = Any[]; reactions = Any[]
    far = Vec{3,T}(10, 10, 10); still = zero(Vec{3,T})
    function tipsat(t)
        (; gap, rt, t_close, u, z0, ztop) = pull
        rc = R + wall / 2
        g = wall + (gap - wall) * min(t / t_close, 1.0)
        z = zw + min(z0 + max(t - t_close, 0.0) * u, ztop)
        return Vec{3,T}(rc - g / 2 - rt, 0, z), Vec{3,T}(rc + g / 2 + rt, 0, z)
    end
    function tips(t, dt)
        pull === nothing && return far, far, still, still, T(-1)
        a1, a2 = tipsat(t); b1, b2 = tipsat(t + dt)
        return a1, a2, (b1 - a1) / T(dt), (b2 - a2) / T(dt), T(pull.rt)
    end
    snap!() = (x = Tesserae.cpu(pg.x); push!(frames, collect(reinterpret(reshape, Float32, x))); push!(times, t); push!(tipframes, pull === nothing ? nothing : tipsat(t)))
    t = 0.0; nextsnap = 0.0; steps = 0
    t0 = time()
    while t < t_end
        if t >= nextsnap
            snap!(); nextsnap += every
        end
        gz = T(-9.81 * min(t / ramp, 1.0))                   # gravity ramps in: no drop shock
        c1, c2, v1, v2, rt = tips(t, dt)
        prm = (; G = T(G), K = T(K), τy = T(τy), ηp = T(ηp), ω, zw, rw = T(0.15), gz, c1, c2, v1, v2, rt)
        ClayWall.step!(gg, pg, wg, dt, prm)
        if react && pull !== nothing                       # the clay's push on each fingertip (N), every step
            push!(reactions, (t, ClayWall.tip_reaction(gg, dt, prm, c1, v1), ClayWall.tip_reaction(gg, dt, prm, c2, v2)))
        end
        t += dt; steps += 1
    end
    snap!()
    KA.synchronize(Mantle.Device())
    prm = (; H, wall, dthick, R, h, rpm, ρ, G, K, τy, ηp, dt, steps, seconds = time() - t0, zw)
    r = (; frames, times, prm, n, tipframes, pull, reactions)
    out === nothing || serialize(out, r)
    return r
end
