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
function plate_wet(s; depth, half = 0.06, φ = Array(s.φ), centre = 0.0)
    g = s.grid
    nx, ny, nz = size(φ)
    j = clamp(round(Int, (0 - g.lo[2]) / g.dx + 0.5), 1, ny)
    wetc = 0; tot = 0
    for i in 1:nx, k in 1:nz
        x = g.lo[1] + (i - 0.5) * g.dx; z = g.lo[3] + (k - 0.5) * g.dx
        (abs(x - centre) < half && z > g.floor && z < g.floor + depth) || continue
        tot += 1; φ[i, j, k] < 0 && (wetc += 1)
    end
    return tot == 0 ? NaN : wetc / tot
end

"s235: each of a shared grid's jars' plate wetness (one copy of φ): jars sit at (k - (n + 1) / 2) * pitch along x."
plates_wet(s; depth, half = 0.06, φ = Array(s.φ)) = (n = Int(s.grid.jars);
    [plate_wet(s; depth, half, φ, centre = (k - (n + 1) / 2) * s.grid.pitch) for k in 1:n])

"s235: three jars in ONE Maelstrom grid (the cart's row), all shaken by the same cart frame."
function cart_jars(; jars = 3, pitch = 0.21, radius = 0.09, depth = 0.16, dx = 0.006, stir = JarShake(0f0, 0f0, 0f0),
                   capacity = 600_000)     # s236: 3 jars at 6 mm use ~90k particles; 4M reserved helped push the worker to 14 GB
    b = Basin(; radius = Float32(radius), depth = Float32(depth), spacing = Float32(dx / 2), Γ = 0f0, core = 0.01f0,
              drain = 0f0, band = 0f0, headroom = Float32(depth), rimwall = Float32(depth), shortest = 1f0, sound = 5f0)
    s = FlipBasin(b, Mantle.Device(); dx = Float32(dx), stir, capacity, jars, pitch = Float32(pitch))
    return initialize!(s)
end

"s234: a bump: the cart is jolted at `a` along x for `dur` seconds from `t0` (after the 1.5 s settle), then coasts."
struct JarBump
    a::Float32; t0::Float32; dur::Float32
end
@inline (j::JarBump)(p, vel, ρ0, _, t) = (t >= j.t0 && t < j.t0 + j.dur) ? Vec3f(-j.a, 0, 0) : Vec3f(0, 0, 0)

"Surface height (m above the jar floor) per (x, y) column from the zero crossing of φ, NaN outside the jar."
function surface_height(s; φ = Array(s.φ))
    g = s.grid
    nx, ny, nz = size(φ); h = fill(NaN32, nx, ny)
    for i in 1:nx, j in 1:ny
        for k in 1:nz-1
            if φ[i, j, k] < 0 && φ[i, j, k+1] >= 0
                z = g.lo[3] + (k - 0.5f0) * g.dx + g.dx * φ[i, j, k] / (φ[i, j, k] - φ[i, j, k+1])
                h[i, j] = z - g.floor; break
            end
        end
    end
    return (; h, lo = (g.lo[1], g.lo[2]), dx = g.dx)
end

"Run a still jar and a bumped one side by side; keep the bumped jar's surface every frame from the bump on."
function bump_run(; dx = 0.003, a = 9.81, dur = 0.15, t0 = 1.5, seconds = 3.5, fps = 60, radius = 0.09, depth = 0.16)
    mk(stir) = (b = Basin(; radius = Float32(radius), depth = Float32(depth), spacing = Float32(dx / 2), Γ = 0f0, core = 0.01f0,
                          drain = 0f0, band = 0f0, headroom = Float32(depth), rimwall = Float32(depth), shortest = 1f0, sound = 5f0);
                s = FlipBasin(b, Mantle.Device(); dx = Float32(dx), stir, capacity = 4_000_000); initialize!(s); s)
    still = mk(JarBump(0f0, 1f9, 0f0)); bump = mk(JarBump(Float32(a), Float32(t0), Float32(dur)))
    ts = Float64[]; ws = Float64[]; wb = Float64[]; surf = Any[]
    for f in 1:round(Int, seconds * fps)
        step!(still, 1 / fps); step!(bump, 1 / fps)
        t = f / fps
        push!(ts, t); push!(ws, plate_wet(still; depth)); push!(wb, plate_wet(bump; depth))
        t >= t0 - 0.05 && push!(surf, (t, surface_height(bump)))
    end
    return (; t = ts, still = ws, bump = wb, surf, a, dur)
end

"s235: the jar's own horizontal acceleration this step (m/s2, world x/y); the acid feels minus it (isbits stir)."
struct JarAccel
    ax::Float32; ay::Float32
end
@inline (j::JarAccel)(p, vel, ρ0, _, t) = Vec3f(-j.ax, -j.ay, 0)
