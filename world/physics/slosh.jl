# s233: the acid in one of the cart's lead jars as a Maelstrom FLIP liquid, shaken in the jar's own frame.
# The jar is Maelstrom's cylinder grid (issolid: r > radius or z < floor). In the jar's frame the acid feels
# gravity plus minus the jar's acceleration: a cart accelerating at a along x and tilted by θ about y gives a
# horizontal body force -a - g sin θ (the vertical part g cos θ ~ g is left to the solver's own gravity).
# Measured: how much of a vertical plate across the jar (y = 0, |x| < 6 cm) stays under the acid.
using Maelstrom, Mantle, StaticArrays
using Maelstrom: Vec3f

"Jar-frame forcing for Maelstrom's forces_kernel!: `(p, vel, ρ0, _, t) -> acc` (isbits)."
struct JarShake
    a::Float32       # m/s2, cart acceleration along x (jar frame)
    θ::Float32       # rad, cart tilt about y (nose up > 0)
    t0::Float32      # s, when the shake starts
end
@inline (j::JarShake)(p, vel, ρ0, _, t) = t < j.t0 ? Vec3f(0, 0, 0) : Vec3f(-j.a - 9.81f0 * sin(j.θ), 0, 0)

"Run one jar for `seconds`; returns times and the plate's wetted fraction (surface height sampled along the plate)."
function slosh(; radius = 0.09, depth = 0.16, dx = 0.006, a = 0.3 * 9.81, θ = 0.0, t0 = 0.2, seconds = 2.0, fps = 60)
    b = Basin(; radius = Float32(radius), depth = Float32(depth), spacing = Float32(dx / 2), Γ = 0f0, core = 0.01f0,
              drain = 0f0, band = 0f0, headroom = Float32(depth), rimwall = Float32(depth), shortest = 1f0, sound = 5f0)
    be = Mantle.Device()
    s = FlipBasin(b, be; dx = Float32(dx), stir = JarShake(Float32(a), Float32(θ), Float32(t0)), capacity = 2_000_000)
    initialize!(s)
    ts = Float64[]; wet = Float64[]
    for f in 1:round(Int, seconds * fps)
        step!(s, 1 / fps)
        push!(ts, f / fps)
        push!(wet, plate_wet(s; depth))
    end
    return (; t = ts, wet, a, θ)
end

"Fraction of the plate (|x| < 6 cm at y = 0, from the floor up to the rest surface) under the acid, from φ < 0."
function plate_wet(s; depth, half = 0.06)
    φ = Array(s.φ); g = s.grid
    nx, ny, nz = size(φ)
    j = clamp(round(Int, (0 - g.lo[2]) / g.dx + 0.5), 1, ny)
    wetc = 0; tot = 0
    for i in 1:nx, k in 1:nz
        x = g.lo[1] + (i - 0.5) * g.dx; z = g.lo[3] + (k - 0.5) * g.dx
        (abs(x) < half && z > g.floor && z < g.floor + depth) || continue
        tot += 1; φ[i, j, k] < 0 && (wetc += 1)
    end
    return tot == 0 ? NaN : wetc / tot
end
