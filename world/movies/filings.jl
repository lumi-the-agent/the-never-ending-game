# Iron filings on a card over the cart's wound-field motor (s208, project filings). The motor stands on its end on the
# workshop sand, its axle vertical; a white card lies on its top face. Every filing's position and direction is
# physics/filings.jl's (motor2d.jl's saturating FEM field of the arch-yoke motor at 300 A-turns per pole, ironsand.jl's
# induced dipoles chaining, friction, taps), one state per tap, saved in physics/data/filings-s208.jls (the Ferrite
# env is not the game's). Between two states a filing hops the tap's flight. Nothing here places a filing.
using NeverendingGame, GeometryBasics, Makie, LinearAlgebra, Serialization
const NG = NeverendingGame

function fl_zto(d)
    x, y, z, w = -d[2], d[1], 0.0, 1.0 + d[3]
    n = sqrt(x^2 + y^2 + z^2 + w^2)
    Makie.Quaternionf(Float32(x / n), Float32(y / n), Float32(z / n), Float32(w / n))
end

const FL_IRON = NG.Hikari.Principled(base_color = (0.30f0, 0.29f0, 0.28f0), metallic = 1f0, roughness = 0.4f0)
const FL_COPPER = NG.Hikari.Principled(base_color = (0.95f0, 0.55f0, 0.36f0), metallic = 1f0, roughness = 0.3f0)
const FL_CARD = NG.Hikari.Diffuse(color = (0.90f0, 0.88f0, 0.82f0), roughness = 1f0)
const FL_FILE = NG.Hikari.Principled(base_color = (0.22f0, 0.22f0, 0.23f0), metallic = 1f0, roughness = 0.35f0)

"The motor's parts (cross-section (y, z) -> world (x, y), extruded up by L) as (mesh, material, colour)."
function fl_parts(G, C)
    L = Float32(G.L); top = G.pole + G.stone_t
    box(y0, y1, z0, z1) = GeometryBasics.normal_mesh(Rect3f(Point3f(C[1] + y0, C[2] + z0, C[3]), Vec3f(y1 - y0, z1 - z0, L)))
    cyl(y, z, r) = GeometryBasics.normal_mesh(GeometryBasics.Tessellation(Cylinder(Point3f(C[1] + y, C[2] + z, C[3]), Point3f(C[1] + y, C[2] + z, C[3] + L), Float32(r)), 64))
    parts = Any[]
    for s in (-1, 1)
        y0, y1 = s > 0 ? (G.pole, top) : (-top, -G.pole)
        push!(parts, (box(y0, y1, -G.stone_w, G.stone_w), FL_IRON, RGBf(0.3, 0.3, 0.3)))                     # pole piece
        push!(parts, (box(y0, y1, G.stone_w, G.stone_w + G.wc), FL_COPPER, RGBf(0.85, 0.5, 0.3)))             # field coil
        push!(parts, (box(y0, y1, -G.stone_w - G.wc, -G.stone_w), FL_COPPER, RGBf(0.85, 0.5, 0.3)))
        yb0, yb1 = s > 0 ? (top, top + G.yoke) : (-top - G.yoke, -top)
        push!(parts, (box(yb0, yb1, -G.stone_w, G.ztop + 2G.yoke), FL_IRON, RGBf(0.3, 0.3, 0.3)))             # arch leg
    end
    push!(parts, (box(-top - G.yoke, top + G.yoke, G.ztop, G.ztop + 2G.yoke), FL_IRON, RGBf(0.3, 0.3, 0.3)))   # arch top
    push!(parts, (cyl(0.0, 0.0, G.rd - 0.0005), FL_IRON, RGBf(0.3, 0.3, 0.3)))                                 # drum
    push!(parts, (cyl(G.rs, 0.0, G.rc), FL_COPPER, RGBf(0.85, 0.5, 0.3)))                                       # armature sides
    push!(parts, (cyl(-G.rs, 0.0, G.rc), FL_COPPER, RGBf(0.85, 0.5, 0.3)))
    parts
end

function filings_parts(; hold = 1.4, every = 0.9, flight = 0.16, spot = (-2.4f0, 18.8f0), ntaps = 8,
                       cam = (0.30f0, -0.12f0, 0.13f0), data = joinpath(@__DIR__, "..", "physics", "data", "filings-s208.jls"))
    D = deserialize(data); states = D.states; G = D.geo
    ntaps = min(ntaps, length(states) - 1)
    N = length(states[1][1]); a = Float32(D.a)
    S = Dict{Symbol,Any}()
    setup = function (gm)
        for p in gm.stage.scene.plots
            haskey(p.attributes, :name) && p.attributes[:name][] in (:rain, :rainrings, :raincloud) && (p.visible[] = false)
        end
        isdefined(Main, :SHOWERS) && (Main.SHOWERS[:off] = true)
        w = gm.world
        g = NG.ground(w.island, spot)
        # the motor stands on the highest ground under its footprint (the slope must not bury it)
        gz = maximum(NG.ground(w.island, (spot[1] + Float32(x), spot[2] + Float32(y)))[3] for x in -0.11:0.02:0.11, y in -0.11:0.02:0.11)
        C = Point3f(g[1], g[2], gz + 0.002f0)
        for (k, (m, mat, col)) in enumerate(fl_parts(G, C))
            mesh!(gm.stage.scene, m; color = col, material = mat, name = Symbol(:filings_motor_, k))
        end
        zc = C[3] + Float32(G.L) + 0.0015f0                         # card top
        mesh!(gm.stage.scene, GeometryBasics.normal_mesh(Rect3f(Point3f(C[1] - 0.105f0, C[2] - 0.105f0, zc - 0.0015f0), Vec3f(0.21f0, 0.21f0, 0.0015f0)));
              color = RGBf(0.9, 0.88, 0.82), material = FL_CARD, name = :filings_card)
        S[:C] = Point3f(C[1], C[2], zc)
        marker = GeometryBasics.normal_mesh(Cylinder(Point3f(0, 0, -3a), Point3f(0, 0, 3a), 0.45a))
        S[:plot] = meshscatter!(gm.stage.scene, fill(S[:C], N); marker, markersize = 1f0,
                                rotation = fill(Makie.Quaternionf(0, 0, 0, 1), N), color = RGBf(0.2, 0.2, 0.21),
                                material = FL_FILE, name = :filings)
        for c in w.creatures
            hypot(c.pos[1] - spot[1], c.pos[2] - spot[2]) < 3 && (c.pos = NG.ground(w.island, (spot[1] + 12f0, spot[2] - 10f0)); c.goal = NG.Goal())
            c.name == "Lumi" && (c.controlled = true)
        end
    end
    shot = function (gm, rig, t)
        C = S[:C]
        u = (t - hold) / every
        k = clamp(floor(Int, u), 0, ntaps - 1) + 1
        s = u < 0 ? 0.0 : u >= ntaps ? 1.0 : clamp((u - floor(u)) * every / flight, 0.0, 1.0)
        u < 0 && (k = 1)
        (p0, d0) = states[k]; (p1, d1) = states[k+1]
        hop = Float32(0.003 * 4 * s * (1 - s))
        pos = Vector{Point3f}(undef, N); rot = Vector{Makie.Quaternionf}(undef, N)
        for i in 1:N
            x = (1 - s) * p0[i][1] + s * p1[i][1]; y = (1 - s) * p0[i][2] + s * p1[i][2]
            d = normalize([(1 - s) * d0[i][1] + s * d1[i][1], (1 - s) * d0[i][2] + s * d1[i][2], 0.0] .+ 1e-9)
            d = [d[1], d[2], 0.0]; d = normalize(d .+ [0, 0, 1e-6])
            pos[i] = Point3f(C[1] + x, C[2] + y, C[3] + 0.45f0a + hop)
            rot[i] = fl_zto(d[3] < 0 ? -d : d)
        end
        Makie.update!(S[:plot]; arg1 = pos, rotation = rot)
        rig.mode = :fixed
        rig.target = C + Point3f(0, 0.02f0, -0.025f0)
        rig.eye = C + Point3f(cam...)
        return nothing
    end
    setup, shot
end

function filings_clip(path; rasterize = false, samples = 24, width = 960, height = 540, fps = 24, seconds = 10.0,
                      hour = 17.6, kw...)
    ENV["MANTLE_COMPILE_TASKS"] = "1"            # lean: the full trace was killed twice at 14 GB (s207, s208)
    setup, shot = filings_parts(; kw...)
    res = NG.game_clip(path; size = (width, height), seconds, fps, samples, hour, warmup = 0.3, rasterize,
                       rig = NG.CameraRig(; mode = :fixed), setup, shot, fade = 0.3)
    return merge(res, (; path))
end

"One still at time t (the filings after the taps), path traced."
filings_still(path; t = 9.5, samples = 96, width = 1080, height = 1080, kw...) =
    filings_clip(path; seconds = t, samples, width, height, fps = 1, kw...)
