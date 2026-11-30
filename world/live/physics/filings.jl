# Iron filings on a card over the cart's motor (s208, idea 'Iron filings on the cart's motor', project filings).
# Nothing new is solved here, two solvers the island already has are joined:
#   - the FIELD: motor2d.jl's Ferrite solve of the wound-field motor's cross-section (Geo(field = true, arch = true),
#     the s179 arch yoke that fits the bench), Newton on soft iron's saturating B-H curve; B = curl A in the plane;
#   - the FILINGS: ironsand.jl's grains (induced soft-iron dipoles, grad |B|^2 pull, dipole-dipole chaining, contact,
#     Coulomb friction that a TAP nearly lifts), lying on a card instead of on sand.
# The card here is a slot through the motor's middle, where the 2D cross-section IS the field (the 3D fringe at the end
# face is not solved yet: that is the next step). Card plane (u, v) = the motor's (y, z); out of plane B = 0.
#   F = Filings.card(; NIf, NI, θ, N); Filings.tap!(F.sand; t) ; F.sand.pos, F.sand.dir
module Filings

using LinearAlgebra, Serialization
include(joinpath(@__DIR__, "motor2d.jl"))
module Parent
    include(joinpath(@__DIR__, "em.jl"))
    include(joinpath(@__DIR__, "ironsand.jl"))
end
const IronSand = Parent.IronSand

"B (By, Bz) on the FEM grid's nodes (n+1)^2 from A: B_y = dA/dz, B_z = -dA/dy, central differences."
function field_grid(g, s)
    n = g.n; h = 2g.W / n
    An = Motor2D.Ferrite.evaluate_at_grid_nodes(s.dh, s.A, :A)     # node order of generate_grid: x fastest
    A = reshape(An, n + 1, n + 1)
    By = zeros(n + 1, n + 1); Bz = zeros(n + 1, n + 1)
    for j in 2:n, i in 2:n
        By[i, j] = (A[i, j+1] - A[i, j-1]) / 2h
        Bz[i, j] = -(A[i+1, j] - A[i-1, j]) / 2h
    end
    (; By, Bz, h, x0 = -g.W)
end

"""
A card of `N` filings scattered over a `w` wide square in the motor's field (field coils NIf A-turns per pole,
armature NI A-turns at rotor angle θ). Returns (; sand, geo, sol, B).
"""
function card(; NIf = 300.0, NI = 80.0, θ = pi / 2, N = 3000, w = 0.2, n = 200, seed = 1, grain = IronSand.Grain(a = 0.0005),
              geo = Motor2D.Geo(field = true, arch = true, stone_w = 0.026, wc = 0.008, L = 0.052, NIf = NIf, n = n))
    sol = Motor2D.solve_newton(geo; θ, NI)
    B = field_grid(geo, sol)
    nn = n + 1
    s = seed % UInt32
    rnd() = (s = s * UInt32(1664525) + UInt32(1013904223); s / typemax(UInt32))
    pos = [(-w / 2 + w * rnd(), -w / 2 + w * rnd()) for _ in 1:N]
    sand = IronSand.Sand(grain, pos, fill((0.0, 0.0, 1.0), N), zeros(N), IronSand.EM.Magnet[], B.x0, B.x0, B.h, nn, nn,
                         B.By, B.Bz, zeros(nn, nn))
    IronSand.orient!(sand)
    (; sand, geo, sol, B)
end

tap!(F; t = 0.04, dt = 0.002) = IronSand.tap!(F.sand; t, dt)

"""
s215 (motorbench): filings over a motor built from placed parts (Motor2D.Part list `parts`, e.g. Motor2D.bench_parts
with a coil wound backwards or a part left out), `ntaps` taps, every state saved to `path` the way movies/filings.jl
reads them (states [(pos, dir)], geo, a).
"""
function record(path; parts, ntaps = 8, NIf = 300.0, kw...)
    g0 = Motor2D.Geo(field = true, arch = true, stone_w = 0.026, wc = 0.008, L = 0.052, NIf = NIf, n = 200)
    geo = Motor2D.Geo(; (f => (f === :parts ? parts(g0) : getfield(g0, f)) for f in fieldnames(Motor2D.Geo))...)
    F = card(; geo, kw...)
    states = [(copy(F.sand.pos), copy(F.sand.dir))]
    for _ in 1:ntaps
        tap!(F); push!(states, (copy(F.sand.pos), copy(F.sand.dir)))
    end
    # plain NamedTuples only: the film's process has no Motor2D types
    G = (; (f => getfield(geo, f) for f in fieldnames(Motor2D.Geo) if f !== :parts)...,
         parts = [(; p.name, p.poly, p.mat, p.NI) for p in geo.parts])
    D = (; states, geo = G, a = F.sand.g.a)
    open(io -> serialize(io, D), path, "w")
    D
end

end
