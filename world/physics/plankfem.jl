# A plank of the cart's road over a soft hollow, under a rolling wheel (s221).
# 2D plane-stress FEM through the plank's length and thickness (Q4, 2x2 Gauss), orthotropic wood
# (L along x, R through the thickness). The plank is two layers joined along the grain by a cohesive
# zone (bilinear traction-separation, mode II shear + mode I opening, measured fracture energies),
# so a split runs where the energy says, not where a layer is switched off. Lower-layer elements whose
# fibre stress passes the wood's tensile strength in bending break across the grain (secant damage).
# The plank rests on sand: Winkler springs (bearing modulus of dry/damp sand) under its bottom nodes,
# none over the hollow, a stiff stone where one is put. Quasi-static: the wheel load steps along the top,
# each step solved to a fixed point of damage.
using SparseArrays, LinearAlgebra

const WOODS = Dict(   # EL, ER (Pa), GLR, nuLR, rho, fibre tensile strength in bending (MOR), shear strength ‖, GIIc, ft⊥, GIc
    :pine => (EL = 9.0e9,  ER = 0.70e9, G = 0.60e9, nu = 0.37, rho = 500.0, mor = 40e6, tau = 6.5e6, GII = 600.0, ft = 2.5e6, GI = 250.0),
    :oak  => (EL = 12.0e9, ER = 1.40e9, G = 0.90e9, nu = 0.37, rho = 700.0, mor = 90e6, tau = 11e6,  GII = 1000.0, ft = 4.0e6, GI = 400.0))

Dmat(w) = (nuRL = w.nu * w.ER / w.EL; c = 1 / (1 - w.nu * nuRL);
    [c*w.EL c*nuRL*w.EL 0; c*nuRL*w.EL c*w.ER 0; 0 0 w.G])

function q4_K(D, dx, dy, b)
    K = zeros(8, 8); g = (-1/sqrt(3), 1/sqrt(3))
    for xi in g, eta in g
        dN = 0.25 .* [-(1-eta) (1-eta) (1+eta) -(1+eta); -(1-xi) -(1+xi) (1+xi) (1-xi)]
        dNx = dN[1, :] .* (2/dx); dNy = dN[2, :] .* (2/dy)
        B = zeros(3, 8)
        for a in 1:4
            B[1, 2a-1] = dNx[a]; B[2, 2a] = dNy[a]; B[3, 2a-1] = dNy[a]; B[3, 2a] = dNx[a]
        end
        K .+= B' * D * B .* (b * dx * dy / 4)
    end
    K
end
function q4_B0(dx, dy)   # strain at the centre
    dNx = [-1, 1, 1, -1] ./ (2dx); dNy = [-1, -1, 1, 1] ./ (2dy)
    B = zeros(3, 8)
    for a in 1:4; B[1, 2a-1] = dNx[a]; B[2, 2a] = dNy[a]; B[3, 2a-1] = dNy[a]; B[3, 2a] = dNx[a]; end
    B
end

"""
    plank_run(; wood, L, h, b, hollow, stone, sand_k, P, nx, steps)

L length (m), h thickness, b width; hollow = (x0, x1) span with no sand under it; stone = x of a stone
under the plank or nothing; sand_k bearing modulus (Pa/m); P wheel load (N). Returns frames: node
positions of each layer, element damage, interface damage, wheel x, the wheel's sink.
"""
function plank_run(; wood = :pine, L = 1.2, h = 0.012, b = 0.12, hollow = (0.25, 0.95), stone = nothing,
                   sand_k = 2.0e7, P = 180.0, nx = 120, nyl = 2, steps = 60, knot = nothing, knot_r = 0.02, knot_f = 0.45, supports = nothing)
    w = WOODS[wood]; D = Dmat(w); dx = L / nx; dy = h / (2nyl)
    # nodes: layer 1 rows 0..nyl (y 0..h/2), layer 2 rows 0..nyl (y h/2..h); duplicated on the interface
    nid(l, i, j) = (l - 1) * (nx + 1) * (nyl + 1) + j * (nx + 1) + i + 1   # i 0..nx, j 0..nyl
    nn = 2 * (nx + 1) * (nyl + 1); nd = 2nn
    X = zeros(nn, 2)
    for l in 1:2, j in 0:nyl, i in 0:nx
        X[nid(l, i, j), :] = [i * dx, (l - 1) * h / 2 + j * dy]
    end
    elems = [(l, i, j) for l in 1:2 for j in 0:nyl-1 for i in 0:nx-1]
    conn(e) = ((l, i, j) = e; (nid(l, i, j), nid(l, i+1, j), nid(l, i+1, j+1), nid(l, i, j+1)))
    dofs(e) = (ns = conn(e); [2ns[1]-1, 2ns[1], 2ns[2]-1, 2ns[2], 2ns[3]-1, 2ns[3], 2ns[4]-1, 2ns[4]])
    Ke = q4_K(D, dx, dy, b); B0 = q4_B0(dx, dy)
    dmg = zeros(length(elems))            # 0 sound, 1 broken across the grain
    # cohesive interface: node pairs (layer 1 top row, layer 2 bottom row), tributary area
    k0 = 1e13; trib = [(i == 0 || i == nx ? 0.5 : 1.0) * dx * b for i in 0:nx]
    dmax = zeros(nx + 1); cd = zeros(nx + 1)
    d0s = w.tau / k0; dfs = 2w.GII / w.tau; d0n = w.ft / k0; dfn = 2w.GI / w.ft
    bed = [begin x = i * dx
              s = (hollow[1] < x < hollow[2]) ? 0.0 : sand_k
              stone !== nothing && abs(x - stone) < 0.03 && (s = 5e9)
              supports !== nothing && (s = any(xs -> abs(x - xs) < 0.025, supports) ? 5e9 : 0.0)   # rounded stone tops
              s * trib[i+1] end for i in 0:nx]
    frames = NamedTuple[]
    for s in 0:steps
        xw = 0.05 + (L - 0.1) * s / steps
        iw = clamp(round(Int, xw / dx), 0, nx)
        for it in 1:40
            I = Int[]; J = Int[]; V = Float64[]
            for (k, e) in enumerate(elems)
                d = dofs(e); f = 1 - 0.9999 * dmg[k]
                for a in 1:8, c in 1:8; push!(I, d[a]); push!(J, d[c]); push!(V, Ke[a, c] * f); end
            end
            addk(p, q, kv) = (push!(I, p); push!(J, p); push!(V, kv); push!(I, q); push!(J, q); push!(V, kv);
                               push!(I, p); push!(J, q); push!(V, -kv); push!(I, q); push!(J, p); push!(V, -kv))
            for i in 0:nx
                a = nid(1, i, nyl); c = nid(2, i, 0)
                ks = (1 - cd[i+1]) * k0 * trib[i+1]
                addk(2a-1, 2c-1, ks)                       # slip along the grain
                addk(2a, 2c, max(ks, 0.0) + 0.0)            # opening (compression keeps contact below)
                bot = nid(1, i, 0)
                push!(I, 2bot); push!(J, 2bot); push!(V, bed[i+1] + 1e-3)
            end
            push!(I, 1); push!(J, 1); push!(V, 1e6)          # hold the far end from sliding
            K = sparse(I, J, V, nd, nd)
            F = zeros(nd); F[2nid(2, iw, nyl)] = -P
            u = K \ F
            # interface damage from the effective separation (mixed mode, linear interaction)
            new = false
            for i in 0:nx
                a = nid(1, i, nyl); c = nid(2, i, 0)
                ds = abs(u[2c-1] - u[2a-1]); dn = max(u[2c] - u[2a], 0.0)
                lam = sqrt((ds / d0s)^2 + (dn / d0n)^2)
                if lam > 1
                    df = 1 / sqrt((ds / (lam * dfs))^2 + (dn / (lam * dfn))^2 + 1e-30) * 1   # scaled
                    deff = lam
                    m = max(dmax[i+1], deff); dmax[i+1] = m
                    # bilinear in the normalised separation: d0 at 1, failure at dfs/d0s (mode II dominated)
                    r = (ds > dn * d0s / d0n) ? dfs / d0s : dfn / d0n
                    dn_ = clamp(r * (m - 1) / (m * (r - 1)), 0.0, 1.0)
                    dn_ > cd[i+1] + 1e-6 && (cd[i+1] = dn_; new = true)
                end
            end
            for (k, e) in enumerate(elems)
                sig = D * (B0 * u[dofs(e)])
                xc = (e[2] + 0.5) * dx; mor = (knot !== nothing && abs(xc - knot) < knot_r) ? knot_f * w.mor : w.mor
                if sig[1] > mor && dmg[k] < 1; dmg[k] = 1.0; new = true; end
            end
            if !new || it == 40
                push!(frames, (x = xw, u = copy(u), dmg = copy(dmg), cd = copy(cd),
                               sink = -minimum(u[2 .* [nid(1, i, 0) for i in 0:nx]]),
                               smax = maximum(k -> (elems[k][1] == 1 ? (D * (B0 * u[dofs(elems[k])]))[1] : 0.0), eachindex(elems))))
                break
            end
        end
    end
    (; X, frames, nx, nyl, L, h, b, wood, nid)
end
