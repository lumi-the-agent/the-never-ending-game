# s244: the driven wheel digging into dry sand, from tools/dunesand/wheel2d_gpu.jl (Tesserae MPM on Mantle, 12 rad/s,
# 1500 N/m, 1 s simulated, 120 snapshots/s, top 3 cm of grains + all flying ones), placed on the beach's dry patch.
# The 2D run is extruded across the wheel's 12 cm width. Played 5x slowed down.
using NeverendingGame, Makie, Serialization, GeometryBasics
const NG = NeverendingGame

function wheelsand_film(path; hour = 17.0, slow = 5.0, samples = 16, size = (960, 540), rasterize = false,
                        spot = (4.0f0, -17.4f0), eye = (-0.80f0, -0.30f0, 0.40f0), layers = 40, width = 0.12f0, fps = 12, sink = 0.0f0,
                        data = "/sim/Programmieren/SimGame/world/media/dunesand/plume_plain.jls")
    D = deserialize(data); F = D.frames; R = D.R; depth = D.depth
    x0 = spot[1] - 0.45f0                                     # sim X = 0.45 sits on the spot
    isl = Ref{Any}(nothing)
    gz(x, y) = NG.ground(isl[], (x, y))[3]
    ys = range(spot[2] - width / 2, spot[2] + width / 2; length = layers)
    # s245: only sand the wheel moved shows (heap + flying grains above the bed's top); the bed itself is the beach,
    # so no extruded slab. Flying grains (> 2 cm up) spread wider than the wheel, as a real fan does, and draw bigger.
    hsh(i, k) = (sin(12.9898f0 * i + 78.233f0 * k) * 43758.547f0) % 1f0
    function world(fr; air = false)
        out = Point3f[]
        for i in axes(fr.pts, 2)
            h = fr.pts[2, i] - depth
            (h < 0.004f0 || (h > 0.02f0) != air) && continue
            n = air ? 8 : layers; w = air ? 2.4f0 * width : 2.6f0 * width
            for k in 1:n
                u = hsh(i, k); y = spot[2] + w * u / 2
                x = x0 + fr.pts[1, i] + 0.006f0 * hsh(k, i)
                hh = h * max(0f0, 1f0 - u * u)^(air ? 0.7f0 : 1.5f0)   # the heap is a mound across, not a box
                hh < 0.002f0 && continue
                push!(out, Point3f(x, y, gz(x, y) + hh - sink))
            end
        end
        out
    end
    pts = Observable(Point3f[]); apts = Observable(Point3f[]); plots = Ref{Any}(nothing)
    oak = NG.Hikari.Principled(base_color = (0.36f0, 0.21f0, 0.10f0), roughness = 0.55f0)
    iron = NG.Hikari.Metallic(; base_color = (0.32, 0.30, 0.28), roughness = 0.45f0)
    sandm = NG.Hikari.Principled(base_color = (0.82f0, 0.67f0, 0.45f0), roughness = 0.95f0)
    # the wheel in its own frame (axle along y): an oak disc with four spokes standing out on the camera side, an iron tyre
    disc = GeometryBasics.mesh(Cylinder(Point3f(0, -width / 2 - 0.004f0, 0), Point3f(0, width / 2 + 0.004f0, 0), R - 0.012f0))   # s245: oak shows on both faces
    tyre = GeometryBasics.mesh(Cylinder(Point3f(0, -width / 2, 0), Point3f(0, width / 2, 0), R))   # the oak face stands 4 mm proud of it
    hub = GeometryBasics.mesh(Cylinder(Point3f(0, -width / 2 - 0.05f0, 0), Point3f(0, width / 2 + 0.05f0, 0), 0.025f0))
    spokes = [GeometryBasics.mesh(Rect3f(Vec3f(-0.012f0, width / 2, -R + 0.02f0), Vec3f(0.024f0, 0.02f0, 2R - 0.04f0))),
              GeometryBasics.mesh(Rect3f(Vec3f(-R + 0.02f0, width / 2, -0.012f0), Vec3f(2R - 0.04f0, 0.02f0, 0.024f0)))]
    wheelplots = Any[]
    function place!(g, t)
        s = clamp(t / slow, 0f0, F[end].t)
        k = clamp(round(Int, s * 120) + 1, 1, length(F)); fr = F[k]
        pts[] = world(fr); apts[] = world(fr; air = true)
        c = Point3f(x0 + fr.xc[1], spot[2], gz(x0 + fr.xc[1], spot[2]) + fr.xc[2] - depth - sink)
        θ = 12f0 * fr.t
        for p in wheelplots
            Makie.rotate!(p, Vec3f(0, 1, 0), θ); Makie.translate!(p, c)
        end
        return c
    end
    setup = function (g)
        isl[] = g.world.island
        sc = g.stage.scene
        pts[] = world(F[1]); apts[] = world(F[1]; air = true)
        meshscatter!(sc, pts; markersize = 0.0019f0, color = RGBf(0.82, 0.67, 0.45), material = sandm, name = :wheel_sand)
        meshscatter!(sc, apts; markersize = 0.0026f0, color = RGBf(0.85, 0.70, 0.48), material = sandm, name = :wheel_spray)
        push!(wheelplots, mesh!(sc, disc; color = RGBf(0.36, 0.21, 0.10), material = oak, name = :wheel_disc))
        push!(wheelplots, mesh!(sc, tyre; color = RGBf(0.32, 0.30, 0.28), material = iron, name = :wheel_tyre))
        push!(wheelplots, mesh!(sc, hub; color = RGBf(0.32, 0.30, 0.28), material = iron, name = :wheel_hub))
        for (j, m) in enumerate(spokes)
            push!(wheelplots, mesh!(sc, m; color = RGBf(0.30, 0.17, 0.08), material = oak, name = Symbol(:wheel_spoke, j)))
        end
        place!(g, 0f0)
        nothing
    end
    rig = NG.CameraRig(); rig.mode = :fixed
    shot = function (g, rig, t)
        c = place!(g, Float32(t))
        mid = Point3f(spot[1] - 0.05f0, spot[2], gz(spot[1], spot[2]) + 0.06f0)
        rig.eye = mid + Point3f(eye...); rig.target = mid
        nothing
    end
    NG.game_clip(path; size, seconds = slow * F[end].t, fps, samples, hour, warmup = 3, rig, rasterize, setup, shot,
                 fade = 0.3, keep = ((spot[1], spot[2], 1.0f0), 1.5))
end
