# The island's weather (s185, projects/windmill.md): a wind in m/s that a mill can honestly charge a jar from.
# Three time scales, each from a standard model, and all of it a pure function of the island clock (no state),
# so the human's game, a film and an overnight charge computed ahead all see the same wind:
#   1. Days: the 10-minute mean wind at 10 m drifts with passing weather systems (periods of 1.5 to 12 days, the
#      synoptic peak of Van der Hoven's spectrum). A Gaussian process (random Fourier features, fixed phases) is
#      mapped onto a Weibull distribution (k = 2, c = 7 m/s: an exposed coast) by its CDF, so calm days and gale
#      days come as often as they do on a real coast. The direction veers with the same systems.
#   2. Hours: the land heats by day and the boundary layer mixes (the surface wind picks up in the afternoon),
#      a stable layer at night lets it drop; a sea breeze blows onshore on sunny afternoons when the gradient
#      wind is light.
#   3. Seconds: gusts. Turbulence with the Kaimal spectrum (IEC 61400-1) at the mill's own height, intensity
#      1/ln(z/z0) of the neutral surface layer, synthesised as a sum of sines with fixed random phases.
# Height: the log law U(z) = U10 ln(z/z0)/ln(10/z0) over the ground's roughness z0.
module Weather

using Random

const WEIBULL_K = 2.0
const WEIBULL_C = 7.0          # m/s at 10 m: mean 6.2 m/s, an exposed coast
# Headings are where the wind blows TOWARD (as plugins/wind.jl has always had it), in rad from +x.
const PREVAILING = 0.6         # rad, the old wind.jl's mean heading
const SEA_TO = 0.6             # rad, the sea breeze blows onshore this way
const Z0_SAND = 0.0005         # m, roughness of bare beach sand
const Z0_GRASS = 0.03          # m, short grass

# Fixed phases and frequencies: the weather is the same in every process that loads this file.
struct Fourier
    f::Vector{Float64}       # cycles per day (synoptic) or per second (gusts)
    a::Vector{Float64}       # amplitudes, normalised (synoptic) or per unit spectrum (gusts)
    φ::Vector{Float64}
end

function synoptic_terms(seed; n = 24, pmin = 1.5, pmax = 12.0)
    rng = Xoshiro(seed)
    periods = exp.(range(log(pmin), log(pmax); length = n)) .* exp.(0.08 .* randn(rng, n))
    f = 1 ./ periods
    # flat in log-frequency around the synoptic peak (Van der Hoven), unit variance overall
    a = ones(n)
    a ./= sqrt(sum(a .^ 2) / 2)
    Fourier(f, a, 2π .* rand(rng, n))
end

const SPEED = synoptic_terms(185_001)
const HEADING = synoptic_terms(185_002)
const SEA = synoptic_terms(185_003; n = 12, pmin = 1.0, pmax = 5.0)     # cloud cover: whether the sun drives a breeze

evalf(F::Fourier, t) = sum(F.a[i] * cos(2π * F.f[i] * t + F.φ[i]) for i in eachindex(F.f))

"Standard normal CDF (Abramowitz & Stegun 26.2.17, error below 7.5e-8)."
function Φ(x)
    t = 1 / (1 + 0.2316419 * abs(x))
    p = t * (0.319381530 + t * (-0.356563782 + t * (1.781477937 + t * (-1.821255978 + t * 1.330274429))))
    q = exp(-x^2 / 2) / sqrt(2π) * p
    return x >= 0 ? 1 - q : q
end
weibull_quantile(u; k = WEIBULL_K, c = WEIBULL_C) = c * (-log1p(-u))^(1 / k)

"Gradient-level mean wind at 10 m from the passing weather alone (m/s) and the heading it blows toward (rad)."
function synoptic(days)
    u = clamp(Φ(evalf(SPEED, days)), 1e-9, 1 - 1e-9)
    return weibull_quantile(u), PREVAILING + 0.9 * evalf(HEADING, days)
end

"""
The 10-minute mean wind at 10 m (m/s) and the heading it blows toward (rad) at island time `days` (days since the start,
the fraction is the hour). Includes the day's mixing, the night's stable drop and the afternoon sea breeze.
"""
function mean_wind(days; hour = 24 * mod(days, 1.0))
    U, θ = synoptic(days)
    h = hour
    sun = max(0.0, sin(π * (h - 6) / 12))                        # 0 at night, 1 at noon
    stable = 0.5 * (1 + cos(2π * (h - 2) / 24))                 # deepest at 2 am
    # a stable night decouples the surface wind, strongly when the gradient wind is light, hardly in a gale
    U *= 1 - 0.35 * stable * exp(-U / 8)
    # sea breeze: up to 4 m/s onshore on a clear afternoon (lagging the sun by 2 h), smothered by strong gradient wind
    clear = Φ(evalf(SEA, days))
    sb = 4.0 * clear * max(0.0, sin(π * (h - 8) / 12)) * exp(-U / 6)
    vx = U * cos(θ) + sb * cos(SEA_TO)
    vy = U * sin(θ) + sb * sin(SEA_TO)
    return hypot(vx, vy), atan(vy, vx)
end

"Mean wind at height `z` (m) over roughness `z0` from the 10 m wind (log law, neutral)."
at_height(U10, z; z0 = Z0_GRASS) = U10 * log(z / z0) / log(10 / z0)

"Turbulence intensity of the neutral surface layer at height z over roughness z0."
intensity(z; z0 = Z0_GRASS) = 1 / log(z / z0)

"Kaimal spectrum of the along-wind gusts (m²/s² per Hz) at frequency f, mean U, height z (IEC 61400-1)."
function kaimal(f, U, σ, z)
    L = 8.1 * 0.7 * min(z, 60.0)
    return σ^2 * 4L / U / (1 + 6f * L / U)^(5 / 3)
end

function gust_terms(seed; n = 96, fmin = 1 / 600, fmax = 2.0)
    rng = Xoshiro(seed)
    edges = exp.(range(log(fmin), log(fmax); length = n + 1))
    f = sqrt.(edges[1:end-1] .* edges[2:end])
    Fourier(f, diff(edges), 2π .* rand(rng, n))    # a holds the bin widths; amplitudes come from the spectrum
end

const GUSTS = gust_terms(185_004)
# Each gust component is a plane wave: it travels downwind at the mean wind (Taylor's frozen turbulence) and is
# tilted across the wind by its own wavenumber, drawn from a Cauchy distribution of scale 12 f / U so that two
# points dn apart across the wind stay coherent as exp(-12 f dn / U) (the IEC 61400-1 Kaimal coherence).
const TILT = tan.(π .* (rand(Xoshiro(185_005), length(GUSTS.f)) .- 0.5))
const COHERENCE = 12.0
const KMAX = 2π / 2.0          # rad/m: nothing finer across the wind than 2 m

"""
The gust (m/s, along the mean wind) at real time `t` (s) for mean `U` at height `z`, at a point `s` m downwind and
`n` m across the wind (both measured from the island's origin): Kaimal turbulence, the part faster than the
10-minute mean, as ONE field in space that rolls downwind at U. A gust that bends the grass at the shore reaches a
mill 20 m downwind 20/U seconds later. Stateless: the same place and time always give the same gust.
"""
function gust(t, U, z; z0 = Z0_GRASS, s = 0.0, n = 0.0, Uc = U)
    U < 0.1 && return 0.0
    return gust(GustField(U, z; z0, Uc), t, s, n)
end

# One field for every height: the gusts travel at the mean wind at Z_CONV (the big eddies that carry them reach
# that high), so the grass at 1 m and the sails at 4 m feel the same gust, each with its own strength.
const Z_CONV = 5.0
convection(U10; z0 = Z0_GRASS) = max(at_height(U10, Z_CONV; z0), 0.1)

"The gust components for one mean wind and height (amplitude and crosswind wavenumber), to read many places at once."
struct GustField
    U::Float64              # the speed the field travels downwind at (m/s)
    amp::Vector{Float64}
    k::Vector{Float64}
end

"Gust components at height z for the mean wind U there; the field travels at Uc (`convection`)."
function GustField(U, z; z0 = Z0_GRASS, Uc = U)
    G = GUSTS
    U = max(U, 0.1)
    σ = intensity(z; z0) * U
    amp = [sqrt(2 * kaimal(G.f[i], U, σ, z) * G.a[i]) for i in eachindex(G.f)]
    k = [clamp(COHERENCE * G.f[i] / Uc * TILT[i], -KMAX, KMAX) for i in eachindex(G.f)]
    GustField(Uc, amp, k)
end

function gust(F::GustField, t, s, n)
    tl = t - s / F.U
    g = 0.0
    G = GUSTS
    @inbounds for i in eachindex(G.f)
        g += F.amp[i] * cos(2π * G.f[i] * tl + G.φ[i] + F.k[i] * n)
    end
    return g
end

"""
The wind a thing at height `z` and island position (`x`, `y`) feels: speed (m/s, never below 0) and the heading it
blows toward (rad). `days` is island time (the weather), `t` real seconds (the gusts: a film or the game's clock).
"""
function wind(days, t, z; z0 = Z0_GRASS, x = 0.0, y = 0.0, hour = 24 * mod(days, 1.0))
    U10, θ = mean_wind(days; hour)
    U = at_height(U10, z; z0)
    c, sn = cos(θ), sin(θ)
    return max(0.0, U + gust(t, U, z; z0, s = x * c + y * sn, n = -x * sn + y * c, Uc = convection(U10; z0))), θ
end

end
