# Tap tone of a plank (s222): what a sawmill's acoustic grader hears.
# The plank lies free (on two fingers of a wing at its nodal points), so it rings in its free-free
# bending modes. Same 2D orthotropic Q4 mesh as plankfem.jl (length x thickness, plane stress),
# consistent mass, dense generalized eigen solve. A knot is grain deviation: within its radius the
# fibre-direction stiffness drops (knot_E, ~0.5) and the wood loses more energy per cycle (knot_eta).
# Each mode's loss factor is the strain-energy weighted mean of the element loss factors (modal strain
# energy method), so a knot near a mode's bending peak damps that mode most. The tap is an impulse at
# the tapped point; each mode is excited by its shape there and decays by exp(-pi f eta t).
include(joinpath(@__DIR__, "plankfem.jl"))

const WOOD_ETA = Dict(:pine => 0.008, :oak => 0.012)   # clear-wood loss factors along the grain (Haines 1979; Brémaud 2012 range 0.006-0.015)

function q4_M(rho, dx, dy, b)
    M = zeros(8, 8); g = (-1/sqrt(3), 1/sqrt(3))
    for xi in g, eta in g
        N = 0.25 .* [(1-xi)*(1-eta), (1+xi)*(1-eta), (1+xi)*(1+eta), (1-xi)*(1+eta)]
        for a in 1:4, c in 1:4
            m = rho * N[a] * N[c] * b * dx * dy / 4
            M[2a-1, 2c-1] += m; M[2a, 2c] += m
        end
    end
    M
end

"""
    plank_modes(; wood, L, h, b, knot, knot_r, knot_E, knot_eta, nx, ny, nmodes)

Free-free bending modes. Returns (f = Hz, eta = loss factors, shape = vertical motion of the top row per mode, xs).
"""
function plank_modes(; wood = :pine, L = 1.2, h = 0.008, b = 0.12, knot = nothing, knot_r = 0.02,
                     knot_E = 0.5, knot_eta = 0.05, nx = 120, ny = 4, nmodes = 6)
    w = WOODS[wood]; dx = L / nx; dy = h / ny
    nid(i, j) = j * (nx + 1) + i + 1
    nn = (nx + 1) * (ny + 1); nd = 2nn
    K = zeros(nd, nd); Mm = zeros(nd, nd)
    elems = [(i, j) for j in 0:ny-1 for i in 0:nx-1]
    dofs(i, j) = (ns = (nid(i, j), nid(i+1, j), nid(i+1, j+1), nid(i, j+1)); vec([2n - k for k in (1, 0), n in ns]))
    Me = q4_M(w.rho, dx, dy, b)
    isknot(i) = knot !== nothing && abs((i + 0.5) * dx - knot) < knot_r
    Kc = q4_K(Dmat(w), dx, dy, b)
    Kk = q4_K(Dmat(merge(w, (EL = knot_E * w.EL,))), dx, dy, b)
    for (i, j) in elems
        d = dofs(i, j); Ke = isknot(i) ? Kk : Kc
        K[d, d] .+= Ke; Mm[d, d] .+= Me
    end
    F = eigen(Symmetric(K), Symmetric(Mm))
    keep = findall(>(1.0), F.values)[1:nmodes]          # drop the 3 rigid modes
    f = sqrt.(F.values[keep]) ./ 2pi
    eta = map(keep) do m
        v = F.vectors[:, m]; num = 0.0; den = 0.0
        for (i, j) in elems
            d = dofs(i, j); Ke = isknot(i) ? Kk : Kc
            e = dot(v[d], Ke * v[d]); den += e; num += e * (isknot(i) ? knot_eta : WOOD_ETA[wood])
        end
        num / den
    end
    shape = [F.vectors[2nid(i, ny), m] for i in 0:nx, m in keep]
    (; f, eta, shape, xs = collect(0:nx) .* dx)
end

"""
    tap_sound(modes; at, seconds, sr) -> Vector{Float64}

Impulse tap at x = `at`: sum of modes weighted by their shape there (and by 1/f: equal impulse,
velocity amplitude ~ phi/omega... kept simple as phi), each decaying with its own loss factor.
"""
function tap_sound(md; at = 0.1, seconds = 1.5, sr = 44100)
    t = (0:round(Int, seconds * sr) - 1) ./ sr
    i = argmin(abs.(md.xs .- at)); y = zeros(length(t))
    for m in eachindex(md.f)
        md.f[m] > sr / 2 && continue
        a = md.shape[i, m] / maximum(abs, md.shape[:, m])
        y .+= a .* exp.(-pi * md.f[m] * md.eta[m] .* t) .* sin.(2pi * md.f[m] .* t)
    end
    # a felt-soft wing contact: 0.3 ms raised-cosine onset, no click
    n = round(Int, 3e-4 * sr); y[1:n] .*= 0.5 .* (1 .- cos.(pi .* (0:n-1) ./ n))
    y ./ maximum(abs, y)
end

# ── s222 b: knots grown in at random, the grain flowing round them, the tap's contact ───────────────────
# Flow-grain analogy (Phillips et al. 1981; Foley 2003): the fibres pass a knot like potential flow passes a
# cylinder. A knot of radius a at (xk, zk) in the board's face (x along, z across the width): u, v of the
# flow give the grain angle theta; inside the knot the grain runs through the thickness (theta = 90 deg).
# Each x-slice of the 2D (length x thickness) mesh gets the width-average of Hankinson's stiffness
# E(theta) = EL ER / (EL sin^2 + ER cos^2), and strength MOR(theta) = MOR ft / (MOR sin^2 + ft cos^2).
# Loss factor eta(theta) = etaL cos^2 + etaR sin^2, etaR = 2.5 etaL (across-grain damping ~2-3x, Ono & Norimoto 1985).
using Random

function grain_angle(x, z, knots)
    th = 0.0
    for k in knots
        dx = x - k.x; dz = z - k.z; r2 = dx^2 + dz^2; a2 = k.r^2
        r2 < a2 && return pi / 2
        u = 1 - a2 * (dx^2 - dz^2) / r2^2; v = -2a2 * dx * dz / r2^2
        th = max(th, abs(atan(v, u)))
    end
    th
end

"Random knots for a board: Poisson count (`per_m` per metre), diameters lognormal around `d` (pine grading 10-40 mm)."
function grow_knots(rng; L = 1.2, b = 0.12, per_m = 1.0, d = 0.022)
    n = 0; p = exp(-per_m * L); s = rand(rng)
    acc = p; while s > acc; n += 1; p *= per_m * L / n; acc += p; end   # Poisson
    [(x = 0.1 + (L - 0.2) * rand(rng), z = b * rand(rng), r = clamp(d * exp(0.35randn(rng)), 0.006, 0.025) / 2) for _ in 1:n]
end

"Per x-slice factors on E along the grain, MOR and the loss factor (width-averaged over the grain field)."
function slice_factors(knots; L = 1.2, b = 0.12, nx = 96, wood = :pine, nz = 24)
    w = WOODS[wood]; eL = WOOD_ETA[wood]
    map(0:nx-1) do i
        x = (i + 0.5) * L / nx; fe = 0.0; fm = 0.0; fh = 0.0
        for j in 1:nz
            th = grain_angle(x, (j - 0.5) * b / nz, knots); s2 = sin(th)^2; c2 = cos(th)^2
            fe += w.ER / (w.EL * s2 + w.ER * c2); fm += w.ft / (w.mor * s2 + w.ft * c2); fh += c2 + 2.5s2
        end
        (E = fe / nz, mor = fm / nz, eta = eL * fh / nz)
    end
end

"""
    board_tone(knots; wood, h, L, b, nx, ny, nmodes, support) -> NamedTuple

The board's free modes with the grain field, plus the point stiffness under a tap at every top node
while it rests on two bearers at `support` (the stack's battens): the contact pulse depends on that.
"""
function board_tone(knots; wood = :pine, h = 0.008, L = 1.2, b = 0.12, nx = 96, ny = 3, nmodes = 16, support = (0.15, 1.05))
    w = WOODS[wood]; dx = L / nx; dy = h / ny; sf = slice_factors(knots; L, b, nx, wood)
    nid(i, j) = j * (nx + 1) + i + 1
    nn = (nx + 1) * (ny + 1); nd = 2nn
    K = zeros(nd, nd); Mm = zeros(nd, nd)
    dofs(i, j) = (ns = (nid(i, j), nid(i+1, j), nid(i+1, j+1), nid(i, j+1)); vec([2n - k for k in (1, 0), n in ns]))
    Me = q4_M(w.rho, dx, dy, b); Kes = [q4_K(Dmat(merge(w, (EL = sf[i+1].E * w.EL,))), dx, dy, b) for i in 0:nx-1]
    for j in 0:ny-1, i in 0:nx-1
        d = dofs(i, j); K[d, d] .+= Kes[i+1]; Mm[d, d] .+= Me
    end
    F = eigen(Symmetric(K), Symmetric(Mm))
    keep = findall(>(1.0), F.values)[1:nmodes]
    f = sqrt.(F.values[keep]) ./ 2pi
    eta = map(keep) do m
        v = F.vectors[:, m]; num = 0.0; den = 0.0
        for j in 0:ny-1, i in 0:nx-1
            d = dofs(i, j); e = dot(v[d], Kes[i+1] * v[d]); den += e; num += e * sf[i+1].eta
        end
        num / den
    end
    # on two bearers: pin the bottom nodes there (vertical), one also horizontally; compliance under each top node
    Ks = copy(K)
    for (q, xs) in enumerate(support)
        i = round(Int, xs / dx); n = nid(i, 0); Ks[2n, 2n] += 1e12; q == 1 && (Ks[2n-1, 2n-1] += 1e12)
    end
    C = inv(Symmetric(Ks))
    kpt = [1 / C[2nid(i, ny), 2nid(i, ny)] for i in 0:nx]
    shape = [F.vectors[2nid(i, ny), m] for i in 0:nx, m in keep]
    (; f, eta, shape, kpt, xs = collect(0:nx) .* dx, sf, knots)
end

"""
    tap_at(bt, x; m_tip, k_tip, seconds, sr) -> (y, tau)

A tap of a striker of mass `m_tip` (Lumi's wing tip, a stiff quill: k_tip) at x: the contact lasts
tau = pi sqrt(m / k), k the series stiffness of tip and board there (Hertz, linearised); the force is a
half-sine of that length, whose spectrum weights each mode: a longer contact cuts the highs. Each mode
rings with its own shape at x and decays by its loss factor.
"""
function tap_at(bt, x; m_tip = 0.02, k_tip = 2.0e5, seconds = 0.6, sr = 44100)
    i = argmin(abs.(bt.xs .- x)); k = 1 / (1 / bt.kpt[i] + 1 / k_tip); tau = pi * sqrt(m_tip / k)
    t = (0:round(Int, seconds * sr) - 1) ./ sr; y = zeros(length(t))
    for m in eachindex(bt.f)
        fm = bt.f[m]; fm > sr / 2 && continue
        q = 2fm * tau; Fh = abs(q - 1) < 1e-6 ? pi / 4 : abs(cos(pi * fm * tau) / (1 - q^2))   # half-sine spectrum
        a = bt.shape[i, m] * Fh / maximum(abs, bt.shape[:, m])
        y .+= a .* exp.(-pi * fm * bt.eta[m] .* t) .* sin.(2pi * fm .* t)
    end
    (; y, tau, k)
end

"How bright a tap is: the modes' initial amplitude-weighted mean frequency, and the ring's energy (Hz, a.u.)."
function tap_bright(bt, x; kw...)
    r = tap_at(bt, x; seconds = 0.01, kw...); i = argmin(abs.(bt.xs .- x))
    A = map(eachindex(bt.f)) do m
        q = 2bt.f[m] * r.tau; abs(bt.shape[i, m] * cos(pi * bt.f[m] * r.tau) / (1 - q^2 + 1e-9)) / maximum(abs, bt.shape[:, m])
    end
    (hz = sum(A .* bt.f) / sum(A), tau_ms = 1000r.tau, k = r.k)
end

"""
    board_tone(knots, shake; ...) -- the same board with a shake: two layers (as in plankfem.jl) tied by stiff
interface springs everywhere except over `shake = (x0, x1)`, where the top half lies loose on the bottom one
(contact only: a no-penetration spring pushes, nothing pulls; for the linear tap the loose half is free to lift).
"""
function board_tone(knots, shake; wood = :pine, h = 0.008, L = 1.2, b = 0.12, nx = 96, nyl = 2, nmodes = 16, support = (0.15, 1.05))
    w = WOODS[wood]; dx = L / nx; dy = h / (2nyl); sf = slice_factors(knots; L, b, nx, wood)
    nid(l, i, j) = (l - 1) * (nx + 1) * (nyl + 1) + j * (nx + 1) + i + 1
    nn = 2 * (nx + 1) * (nyl + 1); nd = 2nn
    K = zeros(nd, nd); Mm = zeros(nd, nd)
    dofs(l, i, j) = (ns = (nid(l, i, j), nid(l, i+1, j), nid(l, i+1, j+1), nid(l, i, j+1)); vec([2n - k for k in (1, 0), n in ns]))
    Me = q4_M(w.rho, dx, dy, b); Kes = [q4_K(Dmat(merge(w, (EL = sf[i+1].E * w.EL,))), dx, dy, b) for i in 0:nx-1]
    for l in 1:2, j in 0:nyl-1, i in 0:nx-1
        d = dofs(l, i, j); K[d, d] .+= Kes[i+1]; Mm[d, d] .+= Me
    end
    k0 = 1e12
    for i in 0:nx
        x = i * dx; inshake = shake[1] < x < shake[2]
        tr = (i == 0 || i == nx ? 0.5 : 1.0) * dx * b
        a = nid(1, i, nyl); c = nid(2, i, 0)
        # over the shake the halves stay pressed together (closed crack, frictionless): they slide, never pass
        for (p, q) in (inshake ? ((2a, 2c),) : ((2a-1, 2c-1), (2a, 2c)))
            K[p, p] += k0 * tr; K[q, q] += k0 * tr; K[p, q] -= k0 * tr; K[q, p] -= k0 * tr
        end
    end
    F = eigen(Symmetric(K), Symmetric(Mm))
    keep = findall(>(1.0), F.values)[1:nmodes]
    f = sqrt.(F.values[keep]) ./ 2pi
    eta = map(keep) do m
        v = F.vectors[:, m]; num = 0.0; den = 0.0
        for l in 1:2, j in 0:nyl-1, i in 0:nx-1
            d = dofs(l, i, j); e = dot(v[d], Kes[i+1] * v[d]); den += e; num += e * sf[i+1].eta
        end
        num / den
    end
    Ks = copy(K)
    for (q, xs) in enumerate(support)
        i = round(Int, xs / dx); n = nid(1, i, 0); Ks[2n, 2n] += 1e12; q == 1 && (Ks[2n-1, 2n-1] += 1e12)
    end
    # the loose half under a tap is pressed onto the lower one: tie the shake's opening against closing only where
    # the tap pushes, i.e. for the static point stiffness the two halves are in contact (vertical tie), free to slide
    Kc = copy(Ks)
    for i in 0:nx
        x = i * dx; shake[1] < x < shake[2] || continue
        tr = dx * b; a = nid(1, i, nyl); c = nid(2, i, 0)
        Kc[2a, 2a] += k0 * tr; Kc[2c, 2c] += k0 * tr; Kc[2a, 2c] -= k0 * tr; Kc[2c, 2a] -= k0 * tr
    end
    C = inv(Symmetric(Kc))
    kpt = [1 / C[2nid(2, i, nyl), 2nid(2, i, nyl)] for i in 0:nx]
    shape = [F.vectors[2nid(2, i, nyl), m] for i in 0:nx, m in keep]
    (; f, eta, shape, kpt, xs = collect(0:nx) .* dx, sf, knots)
end
