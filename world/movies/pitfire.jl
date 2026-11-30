# s227: the pit firing at night (plugins/pitfire.jl). The plugin plays its solved firing; this only sets the clock
# speed and the camera: low, on the far side of the bed from the near pot, slow push in.
using NeverendingGame, GeometryBasics, Makie
const NG = NeverendingGame
const PFM_SPOT = (-2.3f0, -17.6f0)
function pitfire_clip(path; rasterize = false, samples = 24, width = 960, height = 540, fps = 24, seconds = 10.0,
                      hour = 23.0, fade = 0.4, start = 2400.0, speed = 180.0, keep_radius = 1.3)
    ENV["MANTLE_COMPILE_TASKS"] = "1"
    s = PFM_SPOT
    G = Ref(0f0)
    LOG = Any[]
    setup = function (gm)
        for p in gm.stage.scene.plots
            haskey(p.attributes, :name) && p.attributes[:name][] in (:rain, :rainrings, :raincloud) && (p.visible[] = false)
        end
        isdefined(Main, :SHOWERS) && (Main.SHOWERS[:off] = true)
        w = gm.world
        G[] = NG.ground(w.island, s)[3]
        for c in w.creatures
            hypot(c.pos[1] - s[1], c.pos[2] - s[2]) < 3 && (c.pos = NG.ground(w.island, (s[1] + 12f0, s[2] - 10f0)); c.goal = NG.Goal())
        end
        isdefined(Main, :PITFIRE) && (Main.PITFIRE[:t] = start; Main.PITFIRE[:speed] = speed)
    end
    shot = function (gm, rig, t)
        u = Float32(clamp(t / seconds, 0, 1)); u = u * u * (3 - 2u)
        gz = G[]
        isdefined(Main, :PITFIRE) && push!(LOG, (t = round(t, digits = 2), fire_s = round(get(Main.PITFIRE, :t, -1.0))))
        rig.mode = :fixed
        # the near pot stands at angle 0 (+x): look at it across the bed from -x, a little to the south
        # s228 take 3: from the east, the hollow in the middle, the cracking pot right, the glowing one behind, the
        # far green one left; a slow push in
        rig.eye = Point3f(s[1] + 1.25f0 - 0.15f0u, s[2] - 0.15f0 - 0.03f0u, gz + 0.95f0 - 0.08f0u)
        rig.target = Point3f(s[1] - 0.1f0, s[2] - 0.25f0, gz + 0.0f0)
        return nothing
    end
    keep = keep_radius === nothing ? nothing : ((s[1], s[2], 1f0), keep_radius)
    res = NG.game_clip(path; size = (width, height), seconds, fps, samples, hour, warmup = 0.3, rasterize,
                       rig = NG.CameraRig(; mode = :fixed), setup, shot, fade, keep)
    return merge(res, (; path, firelog = LOG))
end
pitfire_still(path; t = 2.0, samples = 64, width = 960, height = 540, kw...) =
    pitfire_clip(path; seconds = t, samples, width, height, fps = 1, fade = 0, kw...)
