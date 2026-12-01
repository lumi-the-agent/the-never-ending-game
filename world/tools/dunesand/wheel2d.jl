# s244: a driven rigid wheel on Drucker-Prager sand (2D plane strain, per metre of wheel width), Tesserae MPM on the CPU.
# The wheel carries a load W (N/m) and the motor turns it at ω (rad/s); its forward and vertical motion are free, so
# slip and sinkage come out of the sand. Contact: penalty normal + Coulomb tangent on particles (Tesserae's
# rigid_body_contact tutorial), with the rim's velocity v + ω × r. Sand: the collapse tutorial's Drucker-Prager.
# Outputs: sinkage, forward speed, slip = 1 - v/(ωR), and how many grains are flying above the surface.

using Tesserae, LinearAlgebra
include(joinpath(@__DIR__, "collapse_check2.jl"))   # DruckerPrager + cauchy_stress (its `main` is not used)

function wheel_run(; R = 0.15, W = 1500.0, ω = 6.0, t_stop = 2.0, h = 0.01, μw = 0.6, k = 2e5, depth = 0.25,
                   len = 2.0, ϕdeg = 32, verbose = false)
    g = 9.81; CFL = 0.8
    E = 1e6; ν = 0.3; λ = E*ν / ((1+ν)*(1-2ν)); G = E / 2(1+ν); ρ⁰ = 1.5e3
    model = DruckerPrager(; λ, G, ϕ = deg2rad(ϕdeg), ψ = 0.0)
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

    # the wheel: centre, velocity (free), angular speed (the motor's), mass from its load
    XC = Ref(Vec(0.3, depth + R + 0.002)); VC = Ref(Vec(0.0, 0.0)); M = W / g   # Refs: reassigned captured locals were boxed (6 G allocs)
    @inline fn(x, r) = (d = x - XC[]; k * max(R - (norm(d) - r), 0) * normalize(d))
    @inline function ft(fₙ, v, m, Δt)
        iszero(fₙ) && return zero(fₙ)
        n = normalize(fₙ); fₜ = -m * (v - (v ⋅ n) * n) / Δt
        min(1, μw * norm(fₙ) / norm(fₜ)) * fₜ
    end
    rim(x) = (d = x - XC[]; VC[] + ω * Vec(d[2], -d[1]))   # clockwise spin rolls it towards +x

    t = 0.0; step = 0; log = NamedTuple[]; nextlog = 0.0
    while t < t_stop
        Δt = CFL * h / maximum(@. sqrt((λ+2G) / (particles.m/particles.V)) + norm(particles.v))
        update!(weights, particles, grid.x)
        @P2G grid=>i particles=>p weights=>ip begin
            m[i] = @∑ w[ip] * m[p]
            mv[i] = @∑ w[ip] * m[p] * (v[p] + ∇v[p] * (x[i] - x[p]))
            fint[i] = @∑ -V[p] * resize(σ[p], (2,2)) * ∇w[ip] + w[ip] * m[p] * Vec(0, -g)
            fext[i] = @∑ w[ip] * fn(x[p], r[p])
            m⁻¹[i] = inv(m[i]) * !iszero(m[i])
            vⁿ[i] = mv[i] * m⁻¹[i]
            v[i] = vⁿ[i] + fint[i] * m⁻¹[i] * Δt
            fext[i] += ft(fext[i], v[i] - rim(x[i]), m[i], Δt)
            v[i] += fext[i] * m⁻¹[i] * Δt
        end
        for i in eachindex(grid)[[begin, end], :]; grid.v[i] = grid.v[i] .* (false, true); end
        for i in eachindex(grid)[:, begin]; grid.v[i] = zero(grid.v[i]); end
        @G2P grid=>i particles=>p weights=>ip begin
            v[p] = @∑ w[ip] * v[i]
            ∇v[p] = @∑ v[i] ⊗ ∇w[ip]
            x[p] += v[p] * Δt
            ∇uₚ = resize(∇v[p], (3,3)) * Δt
            σ[p] = cauchy_stress(model, σ[p], ∇uₚ)
            V[p] *= det(I + ∇uₚ)
        end
        F = -sum(grid.fext)                       # the sand's push on the wheel
        VC[] += (F + Vec(0, -W)) / M * Δt
        XC[] += VC[] * Δt
        xc, vc = XC[], VC[]
        t += Δt; step += 1
        if t ≥ nextlog
            nextlog += 0.1
            fly = count(p -> particles.x[p][2] > depth + 2h && norm(particles.v[p]) > 0.3, eachindex(particles))
            push!(log, (; t = round(t, digits = 2), x = round(xc[1], digits = 3), sink = round(depth + R - xc[2], digits = 4),
                        v = round(vc[1], digits = 3), slip = round(1 - vc[1] / (ω*R), digits = 2), fly,
                        drawbar = round(F[1], digits = 1), lift = round(F[2], digits = 1)))
            verbose && @show last(log)
        end
        XC[][1] > len - 2R && break
    end
    return (; log, step, n = length(particles), W, ω, R)
end
