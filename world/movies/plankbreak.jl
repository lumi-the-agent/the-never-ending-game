# s221: three planks over a hollow (plugins/plankbreak.jl), each under a rolling oak wheel; the near one (8 mm pine
# with a knot) breaks across when the wheel reaches the knot. Nothing is staged: the plugin replays its FEM solve
# (physics/plankfem.jl); this only places the camera and restarts the plugin's clock with the film.
using NeverendingGame, GeometryBasics, Makie
const NG = NeverendingGame

const PBF_MID = (6.2f0, -15.9f0)

pbf_cam(top, u) = (Point3f(PBF_MID[1] - 0.12f0 + 0.10f0u, PBF_MID[2] - 1.30f0 + 0.15f0u, top + 0.10f0),
                   Point3f(PBF_MID[1] + 0.03f0, PBF_MID[2] - 0.10f0, top - 0.07f0))

function plankbreak_clip(path; rasterize = false, samples = 24, width = 960, height = 540, fps = 24, seconds = 10.0,
                         hour = 17.2, keep_radius = 5, fade = 0.3)
    ENV["MANTLE_COMPILE_TASKS"] = "1"
    s = PBF_MID
    setup = function (gm)
        for p in gm.stage.scene.plots
            haskey(p.attributes, :name) && p.attributes[:name][] in (:rain, :rainrings, :raincloud) && (p.visible[] = false)
        end
        isdefined(Main, :SHOWERS) && (Main.SHOWERS[:off] = true)
        w = gm.world
        for c in w.creatures
            hypot(c.pos[1] - s[1], c.pos[2] - s[2]) < 3 && (c.pos = NG.ground(w.island, (s[1] + 12f0, s[2] - 10f0)); c.goal = NG.Goal())
        end
        isdefined(Main, :PLANKBREAK) && (Main.PLANKBREAK[:t0] = w.t + 0.8)   # the wheels start 0.8 s in
    end
    shot = function (gm, rig, t)
        u = Float32(clamp(t / seconds, 0, 1)); u = u * u * (3 - 2u)
        top = isdefined(Main, :PLANKBREAK) && haskey(Main.PLANKBREAK, :top) ? Main.PLANKBREAK[:top] : 0.9f0
        rig.mode = :fixed
        rig.eye, rig.target = pbf_cam(top, u)
        return nothing
    end
    keep = keep_radius === nothing ? nothing : ((s[1], s[2], 1f0), keep_radius)
    res = NG.game_clip(path; size = (width, height), seconds, fps, samples, hour, warmup = 0.3, rasterize,
                       rig = NG.CameraRig(; mode = :fixed), setup, shot, fade, keep)
    return merge(res, (; path))
end

plankbreak_still(path; t = 2.0, samples = 64, width = 960, height = 540, kw...) =
    plankbreak_clip(path; seconds = t, samples, width, height, fps = 1, fade = 0, kw...)
