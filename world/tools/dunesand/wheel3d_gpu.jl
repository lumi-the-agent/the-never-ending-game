# s246: the driven wheel in a THIN 3D STRIP of DP sand (Tesserae MPM on Mantle), so the rut, the berms beside it and the
# heap behind are real 3D, not a 2D slice extruded (the s245 film's 'bale'). Same law as wheel2d_gpu.jl.
# Axes: x along the drive, y across, z up. The wheel is a rigid cylinder, axle along y, width b, centred at y = wid/2.
include(joinpath(@__DIR__, "wheel2d_gpu.jl"))   # DP32, dp_stress, mantle()

KAk.@kernel function bc3_kernel!(v, nx, ny)
    I = KAk.@index(Global, Cartesian)
    i, j, k = I[1], I[2], I[3]
    vi = v[i, j, k]
    (i == 1 || i == nx) && (vi = Vec(0f0, vi[2], vi[3]))
    (j == 1 || j == ny) && (vi = Vec(vi[1], 0f0, vi[3]))
    k == 1 && (vi = zero(vi))
    v[i, j, k] = vi
end

function wheel3d_run(; R = 0.15f0, b = 0.12f0, W = 180f0, ω = 12f0, t_stop = 1.0f0, h = 0.0125, μw = 0.6f0, k = 1f5,
                     depth = 0.12, len = 1.4, wid = 0.42, ϕdeg = 32, E = 1f5, every = 0.1f0, fps = 30, snapfile = "", dtevery = 1)
    g = 9.81f0; CFL = 0.8f0
    ν = 0.3f0; λ = E*ν / ((1+ν)*(1-2ν)); G = E / 2(1+ν); ρ⁰ = 1.5f3
    mo = DP32(; λ, G, ϕ = deg2rad(ϕdeg))
    GridProp = @NamedTuple begin
        x::Vec{3,Float64}; m::Float64; m⁻¹::Float64; mv::Vec{3,Float64}; fint::Vec{3,Float64}
        fext::Vec{3,Float64}; v::Vec{3,Float64}; vⁿ::Vec{3,Float64}
    end
    ParticleProp = @NamedTuple begin
        x::Vec{3,Float64}; m::Float64; V::Float64; r::Float64; v::Vec{3,Float64}
        ∇v::SecondOrderTensor{3,Float64,9}; σ::SymmetricSecondOrderTensor{3,Float64,6}
    end
    grid = generate_grid(GridProp, CartesianMesh(h, (0, len), (0, wid), (0, depth + 2.5R)))
    particles = generate_particles(ParticleProp, grid.x)
    particles.V .= volume(grid.x) / length(particles)
    filter!(pt -> pt.x[3] < depth, particles)
    @. particles.m = ρ⁰ * particles.V
    @. particles.r = cbrt(particles.V) / 2
    for p in eachindex(particles)
        σz = -ρ⁰ * g * (depth - particles.x[p][3]); σh = ν/(1-ν) * σz
        particles.σ[p] = diagm(Vec(σh, σh, σz))
    end
    weights = generate_basis_weights(KernelCorrection(BSpline(Quadratic())), grid.x, length(particles))
    grid, particles, weights = mantle(grid), mantle(particles), mantle(weights)
    nx, ny = size(grid, 1), size(grid, 2)
    bc! = bc3_kernel!(Mantle.Device())
    ρc = sqrt((λ + 2G) / ρ⁰)
    yc = Float32(wid / 2); hb = b / 2

    xc = Vec(0.3f0, Float32(depth) + R + 0.002f0); vc = Vec(0f0, 0f0); M = W / g   # (x, z) of the axle
    t = 0f0; step = 0; log = NamedTuple[]; nextlog = 0f0; frames = []; nextsnap = 0f0; Δt = 0f0
    while t < t_stop
        step % dtevery == 0 && (Δt = CFL * Float32(h) / (ρc + maximum(norm, particles.v)))   # a readback (GPU sync)
        update!(weights, particles, grid.x)
        let xc = xc, vc = vc, Δt = Δt
            function fn(x, r)
                abs(x[2] - yc) > hb && return zero(Vec{3,Float32})
                d = Vec(x[1] - xc[1], x[3] - xc[2]); dn = norm(d)
                pen = max(R - (dn - r), 0f0); u = d / dn
                Vec(k * pen * u[1], 0f0, k * pen * u[2])
            end
            function ft(fₙ, v, m)
                iszero(fₙ) && return zero(fₙ)
                n = normalize(fₙ); fₜ = -m * (v - (v ⋅ n) * n) / Δt
                min(1f0, μw * norm(fₙ) / norm(fₜ)) * fₜ
            end
            rim(x) = (dx = x[1] - xc[1]; dz = x[3] - xc[2]; Vec(vc[1] + ω * dz, 0f0, vc[2] - ω * dx))
            @P2G grid=>i particles=>p weights=>ip begin
                m[i] = @∑ w[ip] * m[p]
                mv[i] = @∑ w[ip] * m[p] * (v[p] + ∇v[p] * (x[i] - x[p]))
                fint[i] = @∑ -V[p] * σ[p] * ∇w[ip] + w[ip] * m[p] * Vec(0f0, 0f0, -g)
                fext[i] = @∑ w[ip] * fn(x[p], r[p])
                m⁻¹[i] = inv(m[i]) * !iszero(m[i])
                vⁿ[i] = mv[i] * m⁻¹[i]
                v[i] = vⁿ[i] + fint[i] * m⁻¹[i] * Δt
                fext[i] += ft(fext[i], v[i] - rim(x[i]), m[i])
                v[i] += fext[i] * m⁻¹[i] * Δt
            end
        end
        bc!(grid.v, nx, ny; ndrange = size(grid.v))
        let Δt = Δt
            @G2P grid=>i particles=>p weights=>ip begin
                v[p] = @∑ w[ip] * v[i]
                ∇v[p] = @∑ v[i] ⊗ ∇w[ip]
                x[p] += v[p] * Δt
                ∇uₚ = ∇v[p] * Δt
                σ[p] = dp_stress(mo, σ[p], ∇uₚ)
                V[p] *= det(one(∇uₚ) + ∇uₚ)
            end
        end
        F3 = -sum(grid.fext); F = Vec(F3[1], F3[3])
        vc += (F + Vec(0f0, -W)) / M * Δt
        xc += vc * Δt
        t += Δt; step += 1
        if t ≥ nextlog
            nextlog += every
            push!(log, (; t = round(t, digits = 2), x = round(xc[1], digits = 3), sink = round(Float32(depth) + R - xc[2], digits = 4),
                        v = round(vc[1], digits = 3), slip = round(1 - vc[1] / (ω*R), digits = 2)))
            @info "wheel3d" log[end]... step
        end
        if !isempty(snapfile) && t ≥ nextsnap
            nextsnap += 1f0 / fps
            push!(frames, (; t, xc, θ = -ω * t, x = Array(particles.x)))
        end
        xc[1] > len - 2R && break
    end
    isempty(snapfile) || serialize(snapfile, (; frames, R, b, depth, len, wid, h, ω))
    return (; log, step, n = length(particles), frames = length(frames))
end
