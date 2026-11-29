# Copper grows where the current crowds (s202, projects/electroplate.md). Anything hung in the blue copper sulfate of a
# clay-pot cell as its copper side gets plated: copper deposits where the current density into its surface is highest.
# This is the SECONDARY current distribution: the potential in the electrolyte (Laplace, conductivity kappa) with full
# Butler-Volmer kinetics on every voxel face of the object (Newton on the boundary), the pot's porous wall carrying the
# current in from the iron outside (Dirichlet 0), the free surface closed. The cathode's metal potential is found so the
# total current is the cell's I. Faraday's law turns the local current density into copper thickness.
# Not yet: Cu2+ transport (diffusion + migration, the blue fading near the cathode, the limiting current falling as the
# salt is used), the GPU (Mantle) solve. Both are the next step.
module Electroplate

using SparseArrays, LinearAlgebra, GeometryBasics

const F = 96485.0            # C/mol
const RT = 8.314 * 293.0     # J/mol at 20 C
const M_CU = 0.06355         # kg/mol
const RHO_CU = 8960.0        # kg/m3
const Z = 2

Base.@kwdef struct Bath
    kappa::Float64 = 4.5        # S/m, 0.5 M CuSO4 (literature 4-5 S/m at 20 C)
    i0::Float64 = 5.0           # A/m2, Cu/Cu2+ exchange current density in sulfate (0.1-1 mA/cm2)
    alpha_c::Float64 = 0.5
    c::Float64 = 500.0          # mol/m3 Cu2+
    D::Float64 = 7.2e-10        # m2/s
    delta_n::Float64 = 5e-4     # m, Nernst diffusion layer in a still jar (natural convection)
end

"Limiting current density of an unstirred bath, A/m2: above ~0.6 of it the deposit burns (dark, powdery)."
limiting(b::Bath) = Z * F * b.D * b.c / b.delta_n

"Cathodic Butler-Volmer current density (A/m2, positive = copper depositing) and its derivative in eta (V)."
function bv(b::Bath, eta)
    f = F / RT
    e1 = exp(-b.alpha_c * f * eta); e2 = exp((1 - b.alpha_c) * f * eta)
    j = b.i0 * (e1 - e2)
    g = b.i0 * (-b.alpha_c * f * e1 - (1 - b.alpha_c) * f * e2)
    return j, g
end

"""
Voxelise a closed-ish mesh (positions in metres) on the grid: surface voxels from dense samples on every triangle,
then everything the outside cannot reach by a flood fill is solid too. Returns a Bool array (true = metal).
"""
function voxelise(ps, faces, o, h, n)
    solid = falses(n)
    cell(p) = CartesianIndex(ntuple(k -> clamp(floor(Int, (p[k] - o[k]) / h) + 1, 1, n[k]), 3))
    for f in faces
        a, b, c = ps[f[1]], ps[f[2]], ps[f[3]]
        m = max(2, ceil(Int, 2 * max(norm(b - a), norm(c - a), norm(c - b)) / h))
        for i in 0:m, j in 0:(m - i)
            u, v = i / m, j / m
            solid[cell(a + u * (b - a) + v * (c - a))] = true
        end
    end
    outside = falses(n); stack = [CartesianIndex(1, 1, n[3])]; outside[stack[1]] = true
    while !isempty(stack)
        I = pop!(stack)
        for d in (CartesianIndex(1, 0, 0), CartesianIndex(-1, 0, 0), CartesianIndex(0, 1, 0), CartesianIndex(0, -1, 0),
                  CartesianIndex(0, 0, 1), CartesianIndex(0, 0, -1))
            J = I + d
            checkbounds(Bool, outside, J) || continue
            (outside[J] || solid[J]) && continue
            outside[J] = true; push!(stack, J)
        end
    end
    return .!outside
end

const DIRS = (CartesianIndex(1, 0, 0), CartesianIndex(-1, 0, 0), CartesianIndex(0, 1, 0), CartesianIndex(0, -1, 0),
              CartesianIndex(0, 0, 1), CartesianIndex(0, 0, -1))

"""
    solve(ps, faces; I = 0.25, h = 0.003, margin = 0.03, bath = Bath()) -> result

The object (mesh `ps` in metres, lowest point at z = 0) hung in a pot whose wall stands `margin` from it all round
(and below), the liquid `margin` over its top. Finds the cathode potential that draws `I` amperes and returns the
current density on every liquid-metal face, and per mesh vertex the current density of the nearest face.
"""
function solve(ps, faces; I = 0.25, h = 0.003, margin = 0.03, bath = Bath(), newton = 8, verbose = true)
    lo = Point3(minimum(p -> p[1], ps), minimum(p -> p[2], ps), minimum(p -> p[3], ps)) .- margin
    hi = Point3(maximum(p -> p[1], ps), maximum(p -> p[2], ps), maximum(p -> p[3], ps)) .+ margin
    n = Tuple(ceil.(Int, (hi .- lo) ./ h))
    o = Vec3(lo...)
    metal = voxelise([Vec3{Float64}(p...) for p in ps], [Int.(GeometryBasics.value.(Tuple(f))) for f in faces], o, h, n)
    L = LinearIndices(n)
    idx = zeros(Int, n); k = 0
    for J in CartesianIndices(n); metal[J] || (k += 1; idx[J] = k); end
    N = k
    # faces of liquid cells: to liquid, to the pot wall (sides and bottom: Dirichlet 0), to the metal (Robin)
    rows = Int[]; cols = Int[]; vals = Float64[]
    diag0 = zeros(N)
    cath = Tuple{Int,Int}[]          # (liquid cell index, direction) for every liquid-metal face
    for J in CartesianIndices(n)
        i = idx[J]; i == 0 && continue
        for (di, d) in enumerate(DIRS)
            K = J + d
            if !checkbounds(Bool, idx, K)
                di == 5 && continue                         # the free surface on top: no flux
                diag0[i] += 2 * bath.kappa * h              # the porous wall: half a cell to phi = 0
            elseif idx[K] == 0
                push!(cath, (i, di))
            else
                diag0[i] += bath.kappa * h
                push!(rows, i); push!(cols, idx[K]); push!(vals, -bath.kappa * h)
            end
        end
    end
    A0 = sparse(rows, cols, vals, N, N)
    area = length(cath) * h^2
    phi = zeros(N)
    function at(Vm)
        eta0 = fill(-0.1, length(cath))
        for it in 1:newton
            d = copy(diag0); rhs = zeros(N)
            for (m, (i, _)) in enumerate(cath)
                j0, g = bv(bath, eta0[m])
                d[i] += -g * h^2
                rhs[i] -= (j0 + g * (Vm - eta0[m])) * h^2
            end
            phi = cholesky(Symmetric(A0 + spdiagm(0 => d), :L)) \ rhs
            eta = [Vm - phi[i] for (i, _) in cath]
            maximum(abs, eta .- eta0) < 1e-5 && (eta0 = eta; break)
            eta0 = eta
        end
        js = [bv(bath, e)[1] for e in eta0]
        return sum(js) * h^2, js, eta0
    end
    # the cathode potential for the cell's current: secant from two guesses
    V1, V2 = -0.08, -0.16
    I1, _, _ = at(V1); I2, js, eta = at(V2)
    for s in 1:12
        abs(I2 - I) < 1e-3 * I && break
        V3 = V2 + (I - I2) * (V2 - V1) / (I2 - I1)
        V1, I1 = V2, I2
        V2 = V3
        I2, js, eta = at(V2)
        verbose && @info "electroplate" Vm = V2 I = I2
    end
    # per vertex: the current density of the nearest liquid-metal face
    cellof = Vector{CartesianIndex{3}}(undef, N)
    for J in CartesianIndices(n); idx[J] > 0 && (cellof[idx[J]] = J); end
    fc = [o .+ (Tuple(cellof[i]) .- 0.5) .* h .+ 0.5 .* h .* Tuple(DIRS[di]) for (i, di) in cath]
    jv = similar(ps, Float64)
    for (q, p) in enumerate(ps)
        best = Inf; bj = 0.0
        for (m, c) in enumerate(fc)
            dd = (p[1] - c[1])^2 + (p[2] - c[2])^2 + (p[3] - c[3])^2
            dd < best && (best = dd; bj = js[m])
        end
        jv[q] = bj
    end
    return (; Vm = V2, I = I2, area, j = js, eta, jv, n, h, cells = N, faces = length(cath), j_avg = I2 / area,
            j_lim = limiting(bath), bath)
end

"Copper thickness (m) after `hours` at current density j (A/m2), Faraday's law."
thickness(j, hours) = j * hours * 3600 * M_CU / (Z * F * RHO_CU)

end
