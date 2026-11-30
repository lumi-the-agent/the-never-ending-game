# s235: the live acid jar (plugins/acidjar.jl, Maelstrom FLIP stepped in the game) knocked twice, path traced.
# The knocks are the plugin's own jolts (ACIDJAR[:kick], m/s of the jar in one 1/30 s step); the acid does the rest.
using NeverendingGame, Makie, GeometryBasics
const NG = NeverendingGame

function jar_film(path; seconds = 7.0, samples = 24, size = (960, 540), rasterize = false)
    at = (7.86f0, -15.0f0)
    setup = function (g)
        w = g.world
        haskey(Main.ACIDJAR, :sim) || Base.invokelatest(NG.step_systems!, g, 1 / 30)   # the plugins build on the new stage
        for c in w.creatures          # everyone off the slab: no footfalls in this one
            hypot(c.pos[1] - at[1], c.pos[2] - at[2]) < 5 && (c.pos = NG.ground(w.island, (2f0, -2f0)); c.goal = NG.Goal())
        end
        sc = g.stage.scene
        for p in copy(sc.plots)       # the workshop clutter round the jar (gauges, winders, agave leaves)
            nm = haskey(p.attributes, :name) ? string(p.attributes[:name][]) : ""
            startswith(nm, "acidjar_") && continue
            bb = Makie.boundingbox(p); all(isfinite, minimum(bb)) || continue
            maximum(widths(bb)) < 2.5 || continue
            m = minimum(bb); M = maximum(bb)
            dx = max(m[1] - at[1], 0f0, at[1] - M[1]); dy = max(m[2] - at[2], 0f0, at[2] - M[2])
            hypot(dx, dy) < 0.9f0 && delete!(sc, p)
        end
        base = Main.ACIDJAR[:base]    # a pale limestone card behind and a slab under: the waterline needs something bright to bend
        for (nm, r) in ((:jarfilm_card, Rect3f(Point3f(base[1] - 0.5f0, base[2] + 0.24f0, base[3] - 0.03f0), Vec3f(1.0f0, 0.03f0, 0.6f0))),
                        (:jarfilm_slab, Rect3f(Point3f(base[1] - 0.5f0, base[2] - 0.5f0, base[3] - 0.03f0), Vec3f(1.0f0, 0.76f0, 0.025f0))))
            mesh!(sc, r; color = RGBf(0.84, 0.82, 0.76), name = nm, material = NG.Hikari.Diffuse(color = (0.84, 0.82, 0.76)))
        end
    end
    knocked = Ref(0)
    shot = function (g, rig, t)
        base = Main.ACIDJAR[:base]
        rig.mode = :fixed
        rig.eye = Point3f(base[1] + 0.12f0, base[2] - 0.42f0, base[3] + 0.22f0)
        rig.target = Point3f(base[1], base[2], base[3] + 0.11f0)
        if knocked[] == 0 && t >= 1.0
            Main.ACIDJAR[:kick] = Vec2f(0.45f0, 0f0); Main.ACIDJAR[:quiet] = 0; knocked[] = 1      # a hard knock from the left
        elseif knocked[] == 1 && t >= 3.6
            Main.ACIDJAR[:kick] = Vec2f(-0.22f0, 0.10f0); Main.ACIDJAR[:quiet] = 0; knocked[] = 2  # and one back
        end
        return nothing
    end
    NG.game_clip(path; size, seconds, fps = 30, samples, hour = 16.5, warmup = 3, setup, shot, rasterize,
                 rig = NG.CameraRig(; mode = :fixed), keep = ((at[1], at[2], 0.4f0), 5.0), fade = 0.3)
end
