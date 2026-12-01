# The kite's line as a real hemp rod (s248): KL_RN beads with the line's mass, stretch-only constraints with hemp's KL_EA
# solved directly (the chain is tridiagonal), drag across the wind and weight on each bead, the sand under it.
# Stepped inside the kite's own substeps: its pull at the bridle flies the kite, its tension at the drum turns the motor.
# Positions are relative to the drum axle. Offline check: tools/kite/rodcouple.jl (s248: drum/kite tension 1.002,
# 0.56 Wh net in 120 s at 6 m/s vs 0.61 with the old one-spring tether, sag 0.64 m on reel-in, ~1 ms a frame).
const KL_RN = 40; const KL_RHO = 0.007; const KL_EA = 6.0e3; const KL_DIA = 0.003

mutable struct KLine
    x::Vector{KV3}; xo::Vector{KV3}
    g::Vector{KV3}; C::Vector{Float64}; lam::Vector{Float64}; act::Vector{Bool}      # solver scratch, one per segment
    dg::Vector{Float64}; of::Vector{Float64}; rhs::Vector{Float64}; cp::Vector{Float64}; dp::Vector{Float64}; dl::Vector{Float64}
end
function KLine(a::KV3, b::KV3; n::Int = KL_RN)
    x = [a + (b - a) * (i - 1) / (n - 1) for i in 1:n]; ns = n - 1
    KLine(x, copy(x), zeros(KV3, ns), zeros(ns), zeros(ns), fill(false, ns), zeros(ns), zeros(ns), zeros(ns), zeros(ns), zeros(ns), zeros(ns))
end

"One substep of the line between the drum `a` and the bridle `b`. Returns (pull on the kite, tension at the drum)."
function line_step!(r::KLine, a::KV3, b::KV3, L::Float64, wind, h::Float64; ground = -0.55,  # ground: Real or per-bead Vector
                    rho = KL_RHO, EA = KL_EA, dia = KL_DIA, free = false, loose = false)  # loose: the near end flies too   # free: the far end flies loose (a tail)
    n = length(r.x); l0 = L / (n - 1); m = rho * l0; w = 1 / m
    alpha = l0 / EA / h^2
    last = free ? n : n - 1; first = loose ? 1 : 2
    for i in first:last
        seg = r.x[min(i + 1, n)] - r.x[max(i - 1, 1)]; t = seg / max(norm(seg), 1e-9)
        vr = wind(r.x[i][3]) - (r.x[i] - r.xo[i]) / h
        vn = vr - dot(vr, t) * t
        f = 0.5 * 1.2 * 1.1 * dia * l0 * norm(vn) * vn + KV3(0, 0, -9.81 * m)
        v = r.x[i] - r.xo[i]
        r.xo[i] = r.x[i]; r.x[i] = r.x[i] + v + h^2 * w * f
    end
    loose || (r.xo[1] = r.x[1]; r.x[1] = a)
    free || (r.xo[n] = r.x[n]; r.x[n] = b)
    # the chain's stretch constraints are tridiagonal: solve them directly (Thomas), a few Newton passes, with
    # slack segments switched off (a rope does not push); each segment's force is its multiplier / h^2
    ns = n - 1; lam = r.lam; fill!(lam, 0.0)
    g = r.g; C = r.C; act = r.act; dg = r.dg; of = r.of; rhs = r.rhs; cp = r.cp; dp = r.dp; dl = r.dl
    wv(i) = ((i == 1 && !loose) || (i == n && !free)) ? 0.0 : w
    for _ in 1:3
        for i in 1:ns
            d = r.x[i+1] - r.x[i]; nd = norm(d)
            g[i] = d / max(nd, 1e-12); C[i] = nd - l0
            act[i] = C[i] > 0 || lam[i] < 0
            dg[i] = act[i] ? wv(i) + wv(i + 1) + alpha : 1.0
            rhs[i] = act[i] ? -C[i] - alpha * lam[i] : 0.0
        end
        for i in 1:ns-1
            of[i] = act[i] && act[i+1] ? -wv(i + 1) * dot(g[i], g[i+1]) : 0.0
        end
        # Thomas
        cp[1] = ns > 1 ? of[1] / dg[1] : 0.0; dp[1] = rhs[1] / dg[1]
        for i in 2:ns
            den = dg[i] - of[i-1] * cp[i-1]
            i < ns && (cp[i] = of[i] / den); dp[i] = (rhs[i] - of[i-1] * dp[i-1]) / den
        end
        dl[ns] = dp[ns]
        for i in ns-1:-1:1; dl[i] = dp[i] - cp[i] * dl[i+1]; end
        for i in 1:ns
            act[i] || continue
            lam[i] += dl[i]
            r.x[i] -= wv(i) * dl[i] * g[i]; r.x[i+1] += wv(i + 1) * dl[i] * g[i]
        end
        for i in 1:ns; lam[i] = min(lam[i], 0.0); end
    end
    for i in first:last                              # the sand at the drum's foot (z relative to the drum axle)
        gi = ground isa Real ? ground : ground[i]   # the sand under bead i (a number, or one per bead)
        if r.x[i][3] < gi                            # on the sand: friction holds it where it lies
            r.x[i] = KV3(r.xo[i][1], r.xo[i][2], gi)
        end
    end
    dk = r.x[n-1] - r.x[n]
    return (-lam[ns] / h^2 * dk / max(norm(dk), 1e-9), -lam[1] / h^2)
end

