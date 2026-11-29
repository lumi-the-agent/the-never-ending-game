# s191, idea 'Steer it down the beach' (project dune, todo #832): the cart on its three lead jars steered down the
# beach face. Nothing here is a heading knob: the tiller turns the front axle on its kingpin and the cart follows the
# path its wheels can hold (kinematic bicycle, curvature tan(delta)/wheelbase), over the island's real ground (a height
# grid sampled from the game). Along the path the coupled solve of downhill.jl (gravity on the ground under the axles,
# the drum as dynamo, Plante's charge split into plates or gas) gives speed and current; its rolling loss is the sand's
# own (WheelSand.towed: Bekker sinkage and Wong-Reece shear under each rim at its share of the weight). Sideways, at
# every point: the cross slope and the turn ask for a lateral force m (g sin phi + v^2 kappa); each wheel's sand can
# give at most A c + W tan(phi_s) (Janosi-Hanamoto at full shear) at its own load, the downhill wheels carrying more
# (load transfer by the centre of mass's height over the track). More asked than the sand gives: the cart side-slips
# off its line. The uphill wheels' load reaching zero: it rolls over. Solids (the beach hut, the yacht, rocks) end it.
# Run: include this file, then Steer.lines(G) with G = (; xs, ys, H, S) from the game.
module Steer
include(joinpath(@__DIR__, "downhill.jl"))
include(joinpath(@__DIR__, "wheelsand.jl"))
using .Downhill, .WheelSand, Printf

const G0 = 9.81
const TRACK = 0.32           # cartcord.jl: wheels at y = +-0.16
const BASE = 0.48            # axles at x = +-0.24
const RW = 0.10; const BW = 0.03
const M_CART = 10.6          # oak frame, wheels, the drum motor (cartcord.jl Cart.m)
"A jar: glass 0.6 kg, 1.2 l of acid (1.25 kg/l), two lead plates 8 x 19 x 0.6 cm (11.3 g/cm3)."
const M_JAR = 0.6 + 1.2 * 1.25 + 2 * 0.08 * 0.19 * 0.006 * 11300
const H_CART = 0.17; const H_JAR = 0.27   # centres of mass above the ground (frame and motor; the jars on the deck)

"Bilinear height and gradient of the grid at (x, y)."
function hgrad(G, x, y)
    dx = G.xs[2] - G.xs[1]; dy = G.ys[2] - G.ys[1]
    fx = (x - G.xs[1]) / dx; fy = (y - G.ys[1]) / dy
    i = clamp(floor(Int, fx) + 1, 1, length(G.xs) - 1); j = clamp(floor(Int, fy) + 1, 1, length(G.ys) - 1)
    u = fx - (i - 1); v = fy - (j - 1)
    h00 = G.H[i, j]; h10 = G.H[i+1, j]; h01 = G.H[i, j+1]; h11 = G.H[i+1, j+1]
    h = (1 - u) * (1 - v) * h00 + u * (1 - v) * h10 + (1 - u) * v * h01 + u * v * h11
    gx = ((1 - v) * (h10 - h00) + v * (h11 - h01)) / dx
    gy = ((1 - u) * (h01 - h00) + u * (h11 - h10)) / dy
    h, gx, gy
end

"""
    path(G, start, heading, tiller; ds = 0.05, water = 0.0, smax = 25)

Drive the tiller program `tiller(s, x, y, ψ) -> delta` (front axle angle, clamped to +-35 deg) from `start` along the
ground until the front wheels reach the water, a solid, or `smax`. Returns the points, headings, curvatures and why it ended.
"""
function path(G, start, heading, tiller; ds = 0.05, water = 0.0, smax = 25.0)
    x, y = start; ψ = heading; s = 0.0
    P = [(x, y)]; Ψ = [ψ]; K = [0.0]; why = "end"
    while s < smax
        δ = clamp(tiller(s, x, y, ψ), -deg2rad(35), deg2rad(35))
        κ = tan(δ) / BASE
        ψ += κ * ds; x += ds * cos(ψ); y += ds * sin(ψ); s += ds
        push!(P, (x, y)); push!(Ψ, ψ); push!(K, κ)
        fx = x + 0.34 * cos(ψ); fy = y + 0.34 * sin(ψ)            # the front wheels' rims
        hgrad(G, fx, fy)[1] < water && (why = "reaches the water"; break)
        hit = findfirst(o -> hypot(fx - o[2], fy - o[3]) < o[4] + 0.2, G.S)
        hit === nothing || (why = "runs into the " * G.S[hit][1]; break)
    end
    (; P, Ψ, K, why, s)
end

"Steer to hold a compass heading: the tiller turns the wheels towards it, at most 35 deg (a person's gentle hand: gain 1.5)."
hold(target; gain = 1.5) = (s, x, y, ψ) -> gain * rem2pi(target - ψ, RoundNearest)

"""
    run(G, start, heading, tiller; n = 3, drain = 0.5, soil = :firm_sand, gear = 6.0)

The cart on `n` jars (part-drained by `drain`) let go along the steered path with the drum on the jars: speed and charge
from Downhill.roll over the ground under the path, then sideways at every point: lateral demand vs the sand's grip at
each wheel, and the uphill wheels' load.
"""
function run(G, start, heading, tiller; n = 3, drain = 0.5, soil = :firm_sand, gear = 6.0, on = true, seconds = 30.0, bw = BW)
    pa = path(G, start, heading, tiller)
    m = M_CART + n * M_JAR
    hcg = (M_CART * H_CART + n * M_JAR * H_JAR) / m
    sd = WheelSand.SOILS[soil]
    t = WheelSand.towed(sd, m * G0 / 4, RW, bw)                 # each rim in the sand at a quarter of the weight
    crr = 4 * t.resistance / (m * G0)
    dg = 0.05
    ground = [hgrad(G, p...)[1] for p in pa.P]
    r = Downhill.roll(0.0; n, on, gear, drain, ground, dg, seconds, m, crr)
    # sideways along the path, with the speed the roll found at each point (v(s) from the run's own samples)
    worst = (; ratio = 0.0, s = 0.0, uphill_load = Inf, cross = 0.0)
    for (k, p) in enumerate(pa.P)
        s = (k - 1) * dg
        s > r.x && break
        _, gx, gy = hgrad(G, p...)
        ψ = pa.Ψ[k]
        cross = -gx * sin(ψ) + gy * cos(ψ)                       # rise to the cart's left per metre
        v = Downhill_v(r, s)
        φ = atan(cross)
        Flat = m * (G0 * sin(φ) + v^2 * pa.K[k])                 # sideways force the ground must hold (+: to the left)
        N = m * G0 * cos(φ)
        ΔN = abs(Flat) * hcg / TRACK                             # load moved from the uphill to the downhill wheels
        Wd = (N / 2 + ΔN) / 2; Wu = (N / 2 - ΔN) / 2             # a downhill wheel, an uphill wheel
        cap(W) = W <= 0 ? 0.0 : begin
            z = WheelSand.towed(sd, W, RW, bw).z
            l = sqrt(max(2RW * z - z^2, 1e-8))                  # half the contact chord
            2l * bw * sd.c + W * tan(sd.phi)
        end
        grip = 2cap(Wd) + 2cap(max(Wu, 0.0))
        ratio = abs(Flat) / grip
        ratio > worst.ratio && (worst = (; ratio, s, uphill_load = Wu, cross))
    end
    (; why = pa.why, length = pa.s, m, hcg, crr, sink_cm = 100t.z, roll = r, worst, P = pa.P, Ψ = pa.Ψ)
end

"The cart's speed `s` metres along (from the roll's recorded samples)."
function Downhill_v(r, s)
    isempty(r.vs) && return r.v
    k = searchsortedfirst(r.xs, s)
    r.vs[clamp(k, 1, length(r.vs))]
end

function report(name, R)
    w = R.worst; r = R.roll
    @printf("%-28s %5.1f m (%s), %4.1f kg, crr %.3f (sinks %.1f cm): %4.1f s, %4.2f m/s at the end, drawn %5.2f C, into the plates %5.2f C, gas %5.2f C, held %+5.2f mAh; sideways worst %3.0f%% of the sand's grip at %.1f m (cross %+3.0f%%), uphill wheel %5.1f N%s\n",
            name, R.length, R.why, R.m, R.crr, R.sink_cm, r.t, r.v, r.drawn, r.stored, r.gas, r.dheld_mAh,
            100w.ratio, w.s, 100w.cross, w.uphill_load, w.ratio > 1 ? "  SIDE-SLIPS" : (w.uphill_load < 0 ? "  ROLLS OVER" : ""))
end
end
