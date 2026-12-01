# s244: wheel2d.jl on the Mantle GPU (Float32 everywhere: Vulkan has no Float64 in kernels).
include(joinpath(@__DIR__, "mantle_glue.jl"))
using LinearAlgebra, Serialization
Tesserae_serialize(path, x) = serialize(path, x)
const KAk = Tesserae.KernelAbstractions

struct DP32
    λ::Float32; G::Float32; B::Float32; b::Float32
end
function DP32(; λ, G, ϕ, ψ = 0.0)
    B = 3√2 * tan(ϕ) / sqrt(9 + 12tan(ϕ)^2); b = 3√2 * tan(ψ) / sqrt(9 + 12tan(ψ)^2)
    DP32(λ, G, B, b)
end

"Drucker-Prager (cohesionless, plane strain fit), Jaumann rate, tension cut to the apex. Float32 for the GPU."
@inline function dp_stress(mo::DP32, σⁿ, ∇u)
    δ = one(σⁿ)
    I4 = one(SymmetricFourthOrderTensor{3, Float32})
    cᵉ = mo.λ * δ ⊗ δ + 2mo.G * I4
    σt = σⁿ + cᵉ ⊡₂ symmetric(∇u) + 2 * symmetric(skew(∇u) * σⁿ)
    s = dev(σt); ns = norm(s); p = tr(σt) / 3
    f = ns + mo.B * p
    f ≤ 0 && p ≤ 0 && return σt
    # radial return in the deviator plus the dilatancy part (b = 0: no volume change while flowing)
    n = ns > 0 ? s / ns : zero(s)
    dfdσ = n + (mo.B / 3) * δ; dgdσ = n + (mo.b / 3) * δ
    Δλ = f / (dfdσ ⊡₂ cᵉ ⊡₂ dgdσ)
    σ = σt - cᵉ ⊡₂ (Δλ * dgdσ)
    if tr(σ) / 3 > 0                       # past the apex: no tension in sand
        σ = zero(σ)
    end
    return σ
end

KAk.@kernel function bc_kernel!(v, nx)
    I = KAk.@index(Global, Cartesian)
    i, j = I[1], I[2]
    vi = v[i, j]
    (i == 1 || i == nx) && (vi = Vec(0f0, vi[2]))
    j == 1 && (vi = zero(vi))
    v[i, j] = vi
end

function wheel_run_gpu(; R = 0.15f0, W = 1500f0, ω = 6f0, t_stop = 0.6f0, h = 0.01, μw = 0.6f0, k = 2f5, depth = 0.25,
                       len = 2.0, ϕdeg = 32, E = 1f6, every = 0.1f0, snaps = Float32[], snapfile = "")
    g = 9.81f0; CFL = 0.8f0
    ν = 0.3f0; λ = E*ν / ((1+ν)*(1-2ν)); G = E / 2(1+ν); ρ⁰ = 1.5f3
    mo = DP32(; λ, G, ϕ = deg2rad(ϕdeg))
    GridProp = @NamedTuple begin
        x::Vec{2,Float64}; m::Float64; m⁻¹::Float64; mv::Vec{2,Float64}; fint::Vec{2,Float64}
        fext::Vec{2,Float64}; v::Vec{2,Float64}; vⁿ::Vec{2,Float64}
    end
    ParticleProp = @NamedTuple begin
        x::Vec{2,Float64}; m::Float64; V::Float64; r::Float64; v::Vec{2,Float64}
        ∇v::SecondOrderTensor{2,Float64,4}; σ::SymmetricSecondOrderTensor{3,Float64,6}
    end
    grid = generate_grid(GridProp, CartesianMesh(h, (0, len), (0, depth + 2.5R)))
    particles = generate_particles(ParticleProp, grid.x)
    particles.V .= volume(grid.x) / length(particles)
    filter!(pt -> pt.x[2] < depth, particles)
    @. particles.m = ρ⁰ * particles.V
    @. particles.r = sqrt(particles.V) / 2
    for p in eachindex(particles)
        σy = -ρ⁰ * g * (depth - particles.x[p][2]); σx = ν/(1-ν) * σy
        particles.σ[p] = diagm(Vec(σx, σy, σx))
    end
    weights = generate_basis_weights(KernelCorrection(BSpline(Quadratic())), grid.x, length(particles))
    grid, particles, weights = mantle(grid), mantle(particles), mantle(weights)
    nx = size(grid, 1)
    bc! = bc_kernel!(Mantle.Device())
    ρc = sqrt((λ + 2G) / ρ⁰)                      # wave speed (density barely changes in sand)

    xc = Vec(0.3f0, Float32(depth) + R + 0.002f0); vc = Vec(0f0, 0f0); M = W / g
    t = 0f0; step = 0; log = NamedTuple[]; nextlog = 0f0; frames = []; snaps = copy(snaps)
    while t < t_stop
        Δt = CFL * Float32(h) / (ρc + maximum(norm, particles.v))
        update!(weights, particles, grid.x)
        let xc = xc, vc = vc, Δt = Δt
            fn(x, r) = (d = x - xc; k * max(R - (norm(d) - r), 0f0) * normalize(d))
            function ft(fₙ, v, m)
                iszero(fₙ) && return zero(fₙ)
                n = normalize(fₙ); fₜ = -m * (v - (v ⋅ n) * n) / Δt
                min(1f0, μw * norm(fₙ) / norm(fₜ)) * fₜ
            end
            rim(x) = (d = x - xc; vc + ω * Vec(d[2], -d[1]))
            @P2G grid=>i particles=>p weights=>ip begin
                m[i] = @∑ w[ip] * m[p]
                mv[i] = @∑ w[ip] * m[p] * (v[p] + ∇v[p] * (x[i] - x[p]))
                fint[i] = @∑ -V[p] * resize(σ[p], (2,2)) * ∇w[ip] + w[ip] * m[p] * Vec(0f0, -g)
                fext[i] = @∑ w[ip] * fn(x[p], r[p])
                m⁻¹[i] = inv(m[i]) * !iszero(m[i])
                vⁿ[i] = mv[i] * m⁻¹[i]
                v[i] = vⁿ[i] + fint[i] * m⁻¹[i] * Δt
                fext[i] += ft(fext[i], v[i] - rim(x[i]), m[i])
                v[i] += fext[i] * m⁻¹[i] * Δt
            end
        end
        bc!(grid.v, nx; ndrange = size(grid.v))
        let Δt = Δt
            @G2P grid=>i particles=>p weights=>ip begin
                v[p] = @∑ w[ip] * v[i]
                ∇v[p] = @∑ v[i] ⊗ ∇w[ip]
                x[p] += v[p] * Δt
                ∇uₚ = resize(∇v[p], (3,3)) * Δt
                σ[p] = dp_stress(mo, σ[p], ∇uₚ)
                V[p] *= det(one(∇uₚ) + ∇uₚ)
            end
        end
        F = -sum(grid.fext)
        vc += (F + Vec(0f0, -W)) / M * Δt
        xc += vc * Δt
        t += Δt; step += 1
        if t ≥ nextlog
            nextlog += every
            push!(log, (; t = round(t, digits = 2), x = round(xc[1], digits = 3), sink = round(Float32(depth) + R - xc[2], digits = 4),
                        v = round(vc[1], digits = 3), slip = round(1 - vc[1] / (ω*R), digits = 2)))
        end
        if !isempty(snaps) && t ≥ first(snaps)
            popfirst!(snaps)
            push!(frames, (; t, xc, θ = -ω * t, x = Array(particles.x), v = Array(particles.v)))
        end
        xc[1] > len - 2R && break
    end
    isempty(snapfile) || Tesserae_serialize(snapfile, (; frames, R, depth, len))
    return (; log, step, n = length(particles), frames = length(frames))
end
