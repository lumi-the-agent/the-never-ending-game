# s243: a Blackburn (Y) pendulum near the hourglass: a leaking brass funnel hangs from a Y of strings. Across the beam it
# swings about the beam (length L1), along the beam about the Y's knot (L2), so the two swings have their own periods
# (2 pi sqrt(L/g), solved as two real pendulums with air drag on the bob) and the sand it drops draws their Lissajous
# figure on the ground, a ratio sqrt(L1/L2). The funnel leaks at Beverloo's rate through its 4 mm hole until it is empty.
# In Jump in, Y near it pulls the funnel back (refilled) to where Lumi stands and lets go: a new figure.
using GeometryBasics, Makie, LinearAlgebra
const NG = NeverendingGame
isdefined(Main, :SANDPEND) || Core.eval(Main, :(const SANDPEND = Dict{Symbol,Any}()))
const SP = Main.SANDPEND

struct SandPendulum <: System end

const SP_AT = (7.75f0, -16.55f0)
const SP_BEAM = 1.55          # beam height above the sand (m)
const SP_L1 = 1.42            # beam -> bob
const SP_L2 = 0.63            # knot -> bob (sqrt(L1/L2) = 1.50: a 3:2 figure)
const SP_HALF = 0.42          # half the distance between the two strings on the beam
const SP_W = 0.58 * 1500 * sqrt(9.81) * (0.004 - 1.5 * 0.3e-3)^2.5   # kg/s Beverloo, 4 mm hole
const SP_FILL = 0.35          # kg of sand in a full funnel
const SP_MBOB = 0.15          # kg brass funnel
const SP_CD = 0.8 * 1.2 * 0.5 * pi * 0.04^2   # drag: Cd 0.8, air, 8 cm wide funnel -> F = k v^2
const SP_CAP = 6000

sp_cyl(a, b, r) = GeometryBasics.mesh(Cylinder(Point3f(a...), Point3f(b...), Float32(r)))
sp_mesh(ms) = (pts = Point3f[]; fs = GLTriangleFace[];
    for m in ms; o = length(pts); append!(pts, coordinates(m)); append!(fs, [GLTriangleFace(f[1] + o, f[2] + o, f[3] + o) for f in faces(m)]); end;
    GeometryBasics.normal_mesh(pts, fs))

"Bob position relative to the beam's middle (beam along y): ax swings across the beam, ay along it."
sp_bob(ax, ay) = Point3f((SP_L1 - SP_L2) * sin(ax) + SP_L2 * sin(ax) * cos(ay), SP_L2 * sin(ay), -(SP_L1 - SP_L2) * cos(ax) - SP_L2 * cos(ax) * cos(ay))

function sp_strings(base, ax, ay)
    b = base + sp_bob(ax, ay)
    knot = base + Point3f((SP_L1 - SP_L2) * sin(ax), 0, -(SP_L1 - SP_L2) * cos(ax))
    sp_mesh([sp_cyl(base + Point3f(0, -SP_HALF, 0), knot, 0.002), sp_cyl(base + Point3f(0, SP_HALF, 0), knot, 0.002),
             sp_cyl(knot, b + Point3f(0, 0, 0.07), 0.002)])
end

"""
By the pendulum in Jump in (perfectionist-0247: Y showed the A-frame cut by the left edge): the view stands 2 m
off, 36 deg down onto the sand under the funnel (the steepest the chase camera takes), so the figure the sand draws
fills the picture with the swinging funnel above it.
"""
function sp_view(w)
    get(SP, :near, false) || return nothing
    me = NG.creature(w, "Lumi"); me === nothing && return nothing
    g = NG.ground(w.island, SP_AT)[3]
    c = Point3f(SP_AT[1], SP_AT[2], g + 0.05f0)
    a = atan(me.pos[2] - c[2], me.pos[1] - c[1]) + deg2rad(155)      # across from Lumi: it stands behind the figure
    eye = c + Point3f(2.0f0 * cos(a), 2.0f0 * sin(a), 2.0f0 * tand(36))
    return me.id, [c, me.pos], (eye, c)
end

function NG.start!(::SandPendulum, game)
    isdefined(NG, :CAMERA_GROUPS) && (NG.CAMERA_GROUPS["sandpendulum"] = sp_view)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "sandpend_") && delete!(sc, p)
    end
    g = NG.ground(w.island, SP_AT)
    base = Point3f(SP_AT[1], SP_AT[2], g[3] + SP_BEAM)
    SP[:base] = base; SP[:gz] = g[3]
    if !haskey(SP, :ax)
        SP[:ax] = 0.32; SP[:ay] = 0.0; SP[:wx] = 0.0; SP[:wy] = 0.55; SP[:sand] = SP_FILL
        SP[:trail] = Point3f[]; SP[:acc] = 0.0; SP[:drop] = 0.0
    end
    oak = NG.Hikari.Principled(base_color = (0.38f0, 0.22f0, 0.11f0), roughness = 0.5f0)
    brass = NG.Hikari.Metallic(; base_color = (0.85, 0.66, 0.32), roughness = 0.3f0)
    sandm = NG.Hikari.Principled(base_color = (0.80f0, 0.64f0, 0.42f0), roughness = 0.95f0)
    frame = sp_mesh(vcat([sp_cyl((base[1], base[2] + s * 0.6, g[3]), (base[1], base[2] + s * 0.6, base[3] + 0.04), 0.03) for s in (-1, 1)],
                    [sp_cyl((base[1], base[2] - 0.66, base[3] + 0.02), (base[1], base[2] + 0.66, base[3] + 0.02), 0.035)]))
    funnel = sp_mesh([GeometryBasics.mesh(Cylinder(Point3f(0, 0, 0.01), Point3f(0, 0, 0.07), 0.04f0)),
                      GeometryBasics.mesh(Cylinder(Point3f(0, 0, -0.02), Point3f(0, 0, 0.01), 0.012f0))])
    trail = SP[:trail]
    tp = isempty(trail) ? [Point3f(base[1], base[2], g[3] - 1)] : copy(trail)
    plots = Any[
        mesh!(sc, frame; color = RGBf(0.38, 0.22, 0.11), material = oak, name = :sandpend_frame),
        mesh!(sc, sp_strings(base, SP[:ax], SP[:ay]); color = RGBf(0.85, 0.8, 0.7), name = :sandpend_strings),
        mesh!(sc, funnel; color = RGBf(0.85, 0.66, 0.32), material = brass, name = :sandpend_funnel),
        meshscatter!(sc, tp; marker = GeometryBasics.mesh(Cylinder(Point3f(0, 0, 0), Point3f(0, 0, 0.004), 0.006f0)),
                     markersize = 1, color = RGBf(0.80, 0.64, 0.42), material = sandm, name = :sandpend_trail)]
    translate!(plots[3], base + sp_bob(SP[:ax], SP[:ay]))
    SP[:plots] = plots
    return nothing
end

function sp_release!(game, to)
    base = SP[:base]
    d = to .- (base[1], base[2])
    SP[:ax] = clamp(asin(clamp(d[1] / SP_L1, -1, 1)), -0.45, 0.45)
    SP[:ay] = clamp(asin(clamp(d[2] / SP_L2, -1, 1)), -0.6, 0.6)
    SP[:wx] = 0.0; SP[:wy] = 0.0; SP[:sand] = SP_FILL
    empty!(SP[:trail])
    sp_gasp_near!(game.world, SP_AT); NG.emit!(game.world, :sandpendulum_released; ax = round(rad2deg(SP[:ax]); digits = 1), ay = round(rad2deg(SP[:ay]); digits = 1))
end

function sp_keys_line(game)
    get(SP, :near, false) || return nothing
    "Y pulls the sand pendulum back to you and lets go · $(round(Int, 1000 * SP[:sand])) g of sand left"
end

function NG.step!(::SandPendulum, game, dt)
    dt = min(Float64(dt), 0.05)
    mi = findfirst(c -> c.name == "Lumi", game.world.creatures)
    near = false
    if mi !== nothing
        me = game.world.creatures[mi]
        free = game.minigame === nothing || game.minigame isa NG.JumpIn
        near = me.controlled && free && hypot(me.pos[1] - SP_AT[1], me.pos[2] - SP_AT[2]) < 1.3
        ydown = Makie.Keyboard.y in game.keys_down
        near && ydown && !get(SP, :ydown, false) && sp_release!(game, (me.pos[1], me.pos[2]))
        SP[:ydown] = ydown
    end
    SP[:near] = near
    isdefined(Main, :LOCAL_KEYS) && (Main.LOCAL_KEYS["sandpendulum"] = sp_keys_line)
    # two pendulums, drag on the bob (quadratic, along each swing), 4 substeps
    m = SP_MBOB + SP[:sand]
    for _ in 1:4
        h = dt / 4
        vx = SP_L1 * SP[:wx]; vy = SP_L2 * SP[:wy]; v = hypot(vx, vy)
        SP[:wx] += h * (-9.81 / SP_L1 * sin(SP[:ax]) - SP_CD * v * vx / (m * SP_L1))
        SP[:wy] += h * (-9.81 / SP_L2 * sin(SP[:ay]) - SP_CD * v * vy / (m * SP_L2))
        SP[:ax] += h * SP[:wx]; SP[:ay] += h * SP[:wy]
    end
    base = SP[:base]; b = base + sp_bob(SP[:ax], SP[:ay])
    out = min(SP_W * dt, SP[:sand]); SP[:sand] -= out; SP[:drop] += out
    trail = SP[:trail]
    if SP[:drop] > 5e-5 && length(trail) < SP_CAP     # one grain heap per 0.05 g
        SP[:drop] = 0.0
        push!(trail, Point3f(b[1], b[2], SP[:gz] - 0.001))
    end
    p = SP[:plots]
    translate!(p[3], b)
    SP[:acc] += dt
    if SP[:acc] > 0.05
        SP[:acc] = 0.0
        p[2][1] = sp_strings(base, SP[:ax], SP[:ay])
        isempty(trail) || (p[4][1] = trail)
    end
    return nothing
end

function NG.stop!(::SandPendulum, game)
    isdefined(NG, :CAMERA_GROUPS) && delete!(NG.CAMERA_GROUPS, "sandpendulum")
    sc = game.stage.scene
    for p in get(SP, :plots, Any[]); p in sc.plots && delete!(sc, p); end
    return nothing
end

"Friends within 3 m look up at it (a moment worth a gasp)."
function sp_gasp_near!(w, at)
    for c in w.creatures
        c.name == "Lumi" && continue
        hypot(c.pos[1] - at[1], c.pos[2] - at[2]) < 3 && NG.feel!(w, c, :gasp; seconds = 1.5)
    end
end

register!(SandPendulum())
