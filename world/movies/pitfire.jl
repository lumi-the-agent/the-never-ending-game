# s227: the pit firing at night (plugins/pitfire.jl). The plugin plays its solved firing; this only sets the clock
# speed and the camera: low, on the far side of the bed from the near pot, slow push in.
using NeverendingGame, GeometryBasics, Makie
const NG = NeverendingGame
const PFM_SPOT = (-2.3f0, -17.6f0)
function pitfire_clip(path; rasterize = false, samples = 24, width = 960, height = 540, fps = 24, seconds = 10.0,
                      hour = 23.0, fade = 0.4, start = 2400.0, speed = 180.0, keep_radius = 1.3, bury = false)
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
        # s229: the first pot set INTO the bed cold (d = -0.15: its centre inside the ember disc), both wall columns solved
        # buried from t = 0 (physics/pitfire.jl bury_at); the plugin builds from this cached solve
        if bury
            Base.include(Main, joinpath(@__DIR__, "..", "physics", "pitfire.jl"))
            sol = collect(Base.invokelatest(Main.pf_solve))
            nr = Base.invokelatest(Main.pf_column, 0.0; bury_at = 0.0)
            k = findfirst(x -> x.sigma > x.strength, nr)
            x = nr[end].xmin
            sol[1] = (; d = -0.15, near = nr, far = nr, crack = k === nothing ? nothing : nr[k].t, x, porosity = sol[1].porosity, ceramic = x > 0.95)
            Main.PITFIRE[:sol] = Tuple(sol)
        end
    end
    shot = function (gm, rig, t)
        u = Float32(clamp(t / seconds, 0, 1)); u = u * u * (3 - 2u)
        gz = G[]
        isdefined(Main, :PITFIRE) && push!(LOG, (t = round(t, digits = 2), fire_s = round(get(Main.PITFIRE, :t, -1.0))))
        rig.mode = :fixed
        # the near pot stands at angle 0 (+x): look at it across the bed from -x, a little to the south
        # s228 take 3: from the east, the hollow in the middle, the cracking pot right, the glowing one behind, the
        # far green one left; a slow push in
        # s229 take 4: from the south-west, so the agave and the post (north-east) stand behind the pots, not in front;
        # all three pots round the hollow, a slow push in
        rig.eye = Point3f(s[1] - 0.72f0 + 0.12f0u, s[2] - 1.05f0 + 0.16f0u, gz + 0.62f0 - 0.08f0u)
        rig.target = Point3f(s[1] + 0.1f0, s[2] - 0.05f0, gz + 0.05f0)
        return nothing
    end
    keep = keep_radius === nothing ? nothing : ((s[1], s[2], 1f0), keep_radius)
    res = NG.game_clip(path; size = (width, height), seconds, fps, samples, hour, warmup = 0.3, rasterize,
                       rig = NG.CameraRig(; mode = :fixed), setup, shot, fade, keep)
    return merge(res, (; path, firelog = LOG))
end
pitfire_still(path; t = 2.0, samples = 64, width = 960, height = 540, kw...) =
    pitfire_clip(path; seconds = t, samples, width, height, fps = 1, fade = 0, kw...)
