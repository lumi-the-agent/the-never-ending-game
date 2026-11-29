# s205: a rain gauge by the potter's wheel. A glass tube (3.2 cm bore, 30 cm tall) under a funnel with ten times its
# opening area stands on a driftwood post. While a shower rains on the island it collects a heavy shower's rate,
# 30 mm an hour of island time (the day runs at day_length sim seconds), and the funnel stacks it ten times as deep
# in the tube, the way real gauges magnify; between showers it evaporates from the tube's open water at 4 mm a day.
# Nothing sets the level but the rain that really fell: it fills over many showers and drains in a dry spell.
# Next: the same rain into the clay-pot cells (their brine thins and the voltage sags).
using GeometryBasics, Makie, LinearAlgebra
isdefined(Main, :RAINGAUGE) || Core.eval(Main, :(const RAINGAUGE = Dict{Symbol,Any}()))
const NG = NeverendingGame
const RG = Main.RAINGAUGE

const RG_SPOT = (6.75f0, -12.85f0)
const RG_RATE = 30.0          # mm of rain an hour while a shower falls
const RG_FUNNEL = 10.0        # funnel opening area / tube bore area
const RG_EVAP = 4.0           # mm a day off the tube's water surface
const RG_TUBE_R = 0.016f0
const RG_TUBE_H = 0.30f0
const RG_POST_H = 0.55f0
get!(RG, :mm, 0.0)            # water column in the tube, mm (kept across reloads)
RG[:scene] = nothing

struct RainGauge <: System end

"An open-ended solid of revolution about z from an (r, z) profile, `n` segments."
function rg_lathe(profile, n)
    m = length(profile); ps = Point3f[]; fs = GLTriangleFace[]
    for k in 0:(n - 1), (r, z) in profile
        a = 2pi * k / n
        push!(ps, Point3f(r * cos(a), r * sin(a), z))
    end
    id(k, i) = mod(k, n) * m + i
    for k in 0:(n - 1), i in 1:(m - 1)
        a, b, c, d = id(k, i), id(k + 1, i), id(k + 1, i + 1), id(k, i + 1)
        push!(fs, GLTriangleFace(a, b, c), GLTriangleFace(a, c, d))
    end
    return GeometryBasics.Mesh(ps, fs; normal = GeometryBasics.normals(ps, fs))
end
rg_moved(m, o) = GeometryBasics.Mesh([p + o for p in GeometryBasics.coordinates(m)], GeometryBasics.faces(m);
                                     normal = GeometryBasics.normals(m))

raining(game) = any(s -> nameof(typeof(s.system)) === :Shower && getfield(s.system, :active), game.systems)

function rg_build!(game)
    scene = game.stage.scene
    for p in copy(scene.plots)
        haskey(p.attributes, :name) && p.attributes[:name][] in (:rg_post, :rg_tube, :rg_funnel, :rg_water, :rg_marks) && delete!(scene, p)
    end
    base = Point3f(NG.ground(game.world.island, RG_SPOT)...)
    wood = NG.Hikari.Principled(base_color = (0.45, 0.36, 0.27), roughness = 0.8)
    post = rg_lathe([(0.0, 0.0), (0.035, 0.0), (0.035, RG_POST_H), (0.0, RG_POST_H)], 24)
    mesh!(scene, rg_moved(post, base); color = RGBf(0.45, 0.36, 0.27), name = :rg_post, material = wood)
    z0 = RG_POST_H
    tube = rg_lathe([(RG_TUBE_R + 0.002, z0), (RG_TUBE_R + 0.002, z0 + RG_TUBE_H), (RG_TUBE_R, z0 + RG_TUBE_H),
                     (RG_TUBE_R, z0 + 0.004), (0.0, z0 + 0.004)], 48)
    mesh!(scene, rg_moved(tube, base); color = RGBAf(0.85, 0.92, 0.95, 0.25), transparency = true, name = :rg_tube,
          material = NG.Hikari.Glass())
    # graduations fired onto the glass: a thin ring every 10 mm of column, a taller one every 50 mm
    marks = [rg_lathe([(RG_TUBE_R + 0.0024f0, z0 + z), (RG_TUBE_R + 0.0024f0, z0 + z + (k % 5 == 0 ? 0.0016f0 : 0.0007f0))], 32)
             for (k, z) in enumerate(0.01f0:0.01f0:(RG_TUBE_H - 0.01f0))]
    mesh!(scene, rg_moved(merge(marks), base); color = RGBf(0.12, 0.1, 0.08), name = :rg_marks,
          material = NG.Hikari.Principled(base_color = (0.08, 0.07, 0.06), roughness = 0.5))
    rf = RG_TUBE_R * sqrt(Float32(RG_FUNNEL))
    zt = z0 + RG_TUBE_H
    funnel = rg_lathe([(RG_TUBE_R + 0.002, zt - 0.01), (rf, zt + 0.05), (rf + 0.002, zt + 0.052)], 48)
    mesh!(scene, rg_moved(funnel, base); color = RGBf(0.78, 0.38, 0.17), name = :rg_funnel,
          material = NG.Hikari.Principled(base_color = (0.95, 0.64, 0.54), metallic = 1.0, roughness = 0.3))
    water = rg_lathe([(0.0, 0.0), (RG_TUBE_R - 0.0005f0, 0.0), (RG_TUBE_R - 0.0005f0, 1.0), (0.0, 1.0)], 48)
    w = mesh!(scene, rg_moved(water, Point3f(0)); color = RGBAf(0.55, 0.75, 0.85, 0.6), transparency = true,
              name = :rg_water, material = NG.Hikari.Glass(ior = 1.33))
    Makie.translate!(w, base[1], base[2], base[3] + z0 + 0.004f0)
    RG[:water] = w; RG[:shown] = -1.0; RG[:scene] = scene
    return
end

function NG.step!(::RainGauge, game, dt)
    w = game.world
    RG[:scene] === game.stage.scene || rg_build!(game)
    hours = dt * 24 / w.day_length
    wet = raining(game)
    RG[:mm] = clamp(RG[:mm] + (wet ? RG_RATE * RG_FUNNEL * hours : -RG_EVAP * hours / 24), 0.0, RG_TUBE_H * 1000 - 5)
    if abs(RG[:mm] - RG[:shown]) > 0.2
        Makie.scale!(RG[:water], 1, 1, max(Float32(RG[:mm]) / 1000, 1f-4))
        RG[:shown] = RG[:mm]
    end
    wet && !get(RG, :was_wet, false) && NG.emit!(w, :rain_gauge_filling; mm = round(RG[:mm]; digits = 1))
    RG[:was_wet] = wet
    return
end

register!(RainGauge())
