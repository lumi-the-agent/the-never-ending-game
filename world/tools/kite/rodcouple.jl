# s248: the kite on a real line. A hemp rod (XPBD, stretch-only, drag, weight) stepped inside the kite's own
# 2e-4 s substeps; its pull at the bridle drives the kite and its tension at the drum drives the motor.
# Offline check: the same pumping cycle with the old one-spring tether and with the rod line.
module RodCouple
using LinearAlgebra, StaticArrays, Serialization
include(joinpath(@__DIR__, "..", "..", "physics", "kite.jl"))

include(joinpath(@__DIR__, "..", "..", "physics", "kiteline.jl"))

function run(; seconds = 120.0, U = 6.0, rod = true)
    P = KiteParams(; Lmax = 24.0)
    tab = kite_table(joinpath(@__DIR__, "..", "..", "physics", "data", "kite_vsm.jls"))
    s = kite_start(10.0; elev = 45, wdir = 0.0)
    wv = KV3(1, 0, 0); z0 = 0.0005; lz = log(10 / z0)
    wind = z -> (U * log(max(z + 0.55, 0.3) / z0) / lz) * wv
    r = KLine(KV3(0, 0, 0), s.p)
    ph = :out; side = Ref(1); h = 2e-4; Ts = Float64[]; Tk = Float64[]
    t0 = time()
    for k in 1:round(Int, seconds / h)
        ph === :out && s.L >= 22 && (ph = :in); ph === :in && s.L <= 10 && (ph = :out)
        out = ph === :out
        u = out ? kite_pilot(s, 0.0; side) : kite_pilot(s, 0.0; side, az = 0.0, el = 60.0)
        ln = rod ? line_step!(r, KV3(0, 0, 0), s.p, s.L, wind, h) : nothing
        kite_step!(s, P, tab, wind, h; steer = u, power = out ? 1.0 : 0.0, pol = out ? 1 : -1, line = ln)
        k % 500 == 0 && (push!(Ts, s.T); push!(Tk, rod ? norm(ln[1]) : s.T))
    end
    sag = rod ? maximum(norm(cross(r.x[i] - r.x[1], normalize(r.x[end] - r.x[1]))) for i in 1:KL_RN) : 0.0
    return (; Wh = s.E / 3600, z = s.p[3], T_mean = sum(Ts) / length(Ts), T_drum_vs_kite = sum(Ts) / max(sum(Tk), 1e-9),
            sag_m = sag, ms_per_sim_s = 1000 * (time() - t0) / seconds)
end
end
