# The clay's surface from its MPM particles (s204, projects/pottery.md): splat each particle into a density field
# (trilinear, voxel = particle spacing), blur it 3x3x3, and take the 0.5 level set by marching cubes (MarchingCubes.jl).
# Runs in dev/mpmtry with physics/clay_wall.jl's output; the mesh it writes is plain arrays the game env can load.
using MarchingCubes, Serialization

function clay_surface(X::AbstractMatrix{<:Real}; dx = 0.00125, iso = 0.5, pad = 3)
    lo = vec(minimum(X; dims = 2)) .- pad * dx
    hi = vec(maximum(X; dims = 2)) .+ pad * dx
    n = ceil.(Int, (hi .- lo) ./ dx) .+ 1
    ρ = zeros(Float32, n...)
    for p in axes(X, 2)
        g = (X[:, p] .- lo) ./ dx
        i = floor.(Int, g); f = g .- i
        for a in 0:1, b in 0:1, c in 0:1
            w = (a == 0 ? 1 - f[1] : f[1]) * (b == 0 ? 1 - f[2] : f[2]) * (c == 0 ? 1 - f[3] : f[3])
            ρ[i[1] + 1 + a, i[2] + 1 + b, i[3] + 1 + c] += w
        end
    end
    s = similar(ρ)
    for k in axes(ρ, 3), j in axes(ρ, 2), i in axes(ρ, 1)
        acc = 0f0
        for c in -1:1, b in -1:1, a in -1:1
            acc += ρ[clamp(i + a, 1, n[1]), clamp(j + b, 1, n[2]), clamp(k + c, 1, n[3])]
        end
        s[i, j, k] = acc / 27
    end
    xs = Float32.(lo[1] .+ dx .* (0:(n[1] - 1)))
    ys = Float32.(lo[2] .+ dx .* (0:(n[2] - 1)))
    zs = Float32.(lo[3] .+ dx .* (0:(n[3] - 1)))
    mc = MC(s, Int; x = xs, y = ys, z = zs)
    march(mc, Float32(iso))
    V = reduce(hcat, [Vector{Float32}(v) for v in mc.vertices])
    F = reduce(hcat, [Vector{Int32}(t) for t in mc.triangles])
    N = reduce(hcat, [Vector{Float32}(v) for v in mc.normals])
    return (; V, F, N)
end

"Surfaces for frames `which` of a clay_wall result file; writes `out` as a Vector of (; t, V, F, N)."
function clay_surfaces(src, out; which = nothing)
    r = deserialize(src)
    ks = which === nothing ? eachindex(r.frames) : which
    meshes = [(; t = r.times[k], clay_surface(r.frames[k])...) for k in ks]
    serialize(out, (; meshes, prm = r.prm))
    return [(m.t, size(m.V, 2), size(m.F, 2)) for m in meshes]
end
