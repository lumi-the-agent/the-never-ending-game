# Grains in a cast lead plate (s209, idea 'The cart runs on plates it cast: grains to range', project platerange).
# The plate's surface freezes as many crystals at once: each starts on the sand (heterogeneous nucleation) at an
# undercooling of its own, grows as a dendrite along its own crystal axes, and stops where it meets its neighbours.
# What the grain map looks like then depends only on how fast the mould pulls heat out: fast = many nuclei fire
# before the latent heat stops the undercooling = fine grains; slow = few nuclei, coarse grains.
#
# Model: Kobayashi's phase field (Physica D 63, 1993) for phi (0 liquid, 1 solid) and reduced temperature u =
# (T - Tm) cp / L, with 4-fold anisotropy eps(theta - theta_g), where theta_g is the grain's own orientation
# (carried by the solid: a liquid cell takes the orientation of its most solid neighbour, the usual multi-seed
# shortcut instead of a full orientation-field model). Heat leaves through the sand under the plate as a uniform sink
# -q (reduced units per unit time) taken from Casting.step!'s contact flux over the plate's freezing time.
# Nucleation: Thevoz-Rappaz (1989) Gaussian distribution of site undercoolings; the site density and the mean/spread
# undercooling for lead on silica are ASSUMED (n_max, dT_mean, dT_sig below), not measured: they are the next thing
# to look up. Looked first (rule 6): RomeoDB has no phase-field solidification package (PhaseFields.jl absent,
# Trixi/Oceananigans not this); MicroStructure-like tools are Python. CPU threads now; Mantle kernel next.
module Grains

using Random

Base.@kwdef struct Par
    n::Int = 400              # cells a side
    dx::Float64 = 0.03        # Kobayashi length unit per cell
    dt::Float64 = 1e-4
    tau::Float64 = 3e-4
    eps0::Float64 = 0.01
    delta::Float64 = 0.02     # anisotropy strength (4-fold)
    K::Float64 = 1.6          # latent heat, reduced
    alpha::Float64 = 0.9
    gamma::Float64 = 10.0
    q::Float64 = 2.0          # heat sink of the mould (reduced/unit time): from the casting's sand flux
    nsites::Int = 400         # nucleation sites on the sand under this patch (ASSUMED density)
    dTm::Float64 = 0.05       # mean site undercooling (reduced) (ASSUMED)
    dTs::Float64 = 0.02       # spread (ASSUMED)
end

mutable struct State
    phi::Matrix{Float64}; u::Matrix{Float64}; g::Matrix{Int}; th::Vector{Float64}
    sites::Vector{Tuple{Int,Int,Float64}}; fired::BitVector; t::Float64
end

function State(p::Par; seed = 1)
    rng = MersenneTwister(seed); n = p.n
    sites = [(rand(rng, 1:n), rand(rng, 1:n), p.dTm + p.dTs * randn(rng)) for _ in 1:p.nsites]
    State(zeros(n, n), zeros(n, n), zeros(Int, n, n), Float64[], sites, falses(p.nsites), 0.0)
end

# s209: the 5-point Laplacian let slow-grown grains square up along the grid (post 'Slow and chilled'); the
# isotropic 9-point stencil (Patra & Karttunen 2006): 2/3 on edges, 1/6 on corners, -10/3 centre
@inline lap9(a, i, j, ip, im, jp, jm, h) = ((a[ip, j] + a[im, j] + a[i, jp] + a[i, jm]) * (2 / 3) +
    (a[ip, jp] + a[im, jp] + a[ip, jm] + a[im, jm]) * (1 / 6) - (10 / 3) * a[i, j]) / h^2
@inline wrap(i, n) = i < 1 ? i + n : (i > n ? i - n : i)

function step!(s::State, p::Par, work)
    n = p.n; phi, u, g = s.phi, s.u, s.g; h = p.dx
    lap_phi, lap_u, epsm, epsd, px, py = work
    # nucleation: a site fires once the melt over it is undercooled past its own threshold
    for (k, (i, j, dT)) in enumerate(s.sites)
        s.fired[k] && continue
        if -u[i, j] > dT && phi[i, j] < 0.5
            s.fired[k] = true; push!(s.th, rand() * pi / 2); gid = length(s.th)
            for a in -2:2, b in -2:2
                a^2 + b^2 <= 4 || continue
                ii, jj = wrap(i + a, n), wrap(j + b, n); phi[ii, jj] = 1.0; g[ii, jj] = gid
            end
        end
    end
    Threads.@threads for j in 1:n
        jp, jm = wrap(j + 1, n), wrap(j - 1, n)
        for i in 1:n
            ip, im = wrap(i + 1, n), wrap(i - 1, n)
            gx = (phi[ip, j] - phi[im, j]) / 2h; gy = (phi[i, jp] - phi[i, jm]) / 2h
            lap_phi[i, j] = lap9(phi, i, j, ip, im, jp, jm, h)
            lap_u[i, j] = lap9(u, i, j, ip, im, jp, jm, h)
            th0 = g[i, j] > 0 ? s.th[g[i, j]] : 0.0
            ang = atan(gy, gx) - th0
            epsm[i, j] = p.eps0 * (1 + p.delta * cos(4ang))
            epsd[i, j] = -4p.eps0 * p.delta * sin(4ang)
            px[i, j] = epsm[i, j] * epsd[i, j] * gx; py[i, j] = epsm[i, j] * epsd[i, j] * gy
        end
    end
    Threads.@threads for j in 1:n
        jp, jm = wrap(j + 1, n), wrap(j - 1, n)
        for i in 1:n
            ip, im = wrap(i + 1, n), wrap(i - 1, n)
            gx = (phi[ip, j] - phi[im, j]) / 2h; gy = (phi[i, jp] - phi[i, jm]) / 2h
            t1 = (py[i, jp] - py[i, jm]) / 2h        # d/dy (eps eps' dphi/dx)
            t2 = -(px[ip, j] - px[im, j]) / 2h       # -d/dx (eps eps' dphi/dy)
            m = p.alpha / pi * atan(p.gamma * (-u[i, j]))   # driving force from undercooling
            pc = phi[i, j]
            dphi = (t1 + t2 + epsm[i, j]^2 * lap_phi[i, j] + pc * (1 - pc) * (pc - 0.5 + m)) / p.tau
            # no new solid in a cell no grain reaches (phase field cannot nucleate by itself here)
            work[7][i, j] = dphi
        end
    end
    @inbounds for j in 1:n, i in 1:n
        dphi = work[7][i, j]
        phi[i, j] = clamp(phi[i, j] + p.dt * dphi, 0.0, 1.0)
        u[i, j] += p.dt * (lap_u[i, j] + p.K * dphi - p.q)
    end
    # liquid cells near solid take the orientation of the most solid neighbour
    @inbounds for j in 1:n, i in 1:n
        # s209: 8 neighbours (4 squared the slow grains along the grid); only once the cell starts to freeze (phi > 0.01:
        # labelling all liquid let the first grains flood the melt, media/s209/grainsL-pair.png)
        g[i, j] == 0 && phi[i, j] > 0.01 || continue
        best, bg = 0.0, 0
        for a in -1:1, b in -1:1
            ii, jj = wrap(i + a, n), wrap(j + b, n)
            if g[ii, jj] > 0 && phi[ii, jj] > best; best, bg = phi[ii, jj], g[ii, jj]; end
        end
        g[i, j] = bg
    end
    s.t += p.dt
end

"""
    solidify(p; tmax, seed) -> State

Cool the patch at the mould's rate until it is solid (or tmax).
"""
function solidify(p::Par = Par(); tmax = 2.0, seed = 1, every = 0, cb = nothing)
    s = State(p; seed); n = p.n
    work = (zeros(n, n), zeros(n, n), zeros(n, n), zeros(n, n), zeros(n, n), zeros(n, n), zeros(n, n))
    k = 0
    while s.t < tmax
        step!(s, p, work); k += 1
        every > 0 && k % every == 0 && cb !== nothing && cb(s, k)
        sum(s.phi) / n^2 > 0.995 && break
    end
    s
end

ngrains(s) = length(unique(filter(>(0), s.g)))
mean_grain_area(s, p) = (p.n * p.dx)^2 / max(ngrains(s), 1)
"total grain boundary length (cells): where the forming acid attacks first"
function boundary_length(s)
    n = size(s.g, 1); L = 0
    for j in 1:n, i in 1:n
        s.g[i, j] != s.g[wrap(i + 1, n), j] && (L += 1)
        s.g[i, j] != s.g[i, wrap(j + 1, n)] && (L += 1)
    end
    L
end

end
