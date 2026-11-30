# s217: the three drums on the brush rail (plugins/brushdrums.jl), in daylight, close, with their ammeters.
# Nothing is staged: the plugin steps the drums from the solved tables in the scratch game; this only places the camera.
using NeverendingGame, GeometryBasics, Makie
const NG = NeverendingGame

const BDF_SPOT = (8.05f0, -15.35f0)

function brushdrums_clip(path; rasterize = false, samples = 24, width = 960, height = 540, fps = 24, seconds = 10.0,
                         hour = 14.0, keep_radius = 5, build = 0, close = false, fade = 0.3, gen = false, crank_at = 1.0,
                         spark = false, sdrum = 3, wide = false, slow = 1.0, hold = 0.0)
    ENV["MANTLE_COMPILE_TASKS"] = "1"
    s = BDF_SPOT
    G = Ref(0f0)
    LOG = Any[]                                                 # s224: what the spark did in each frame
    setup = function (gm)
        for p in gm.stage.scene.plots
            haskey(p.attributes, :name) && p.attributes[:name][] in (:rain, :rainrings, :raincloud) && (p.visible[] = false)
        end
        isdefined(Main, :SHOWERS) && (Main.SHOWERS[:off] = true)
        w = gm.world
        # s219: the same height as the plugin's plank (highest sand under it), not the sand at the centre:
        # the s218 close film sat below the drums and filmed only sand (media/rejected/crooked-coil-s218-sheet.png)
        G[] = maximum(NG.ground(w.island, (s[1] + Float32(x), s[2] + Float32(y)))[3] for x in -0.5:0.1:0.5, y in -0.18:0.09:0.18)
        for c in w.creatures
            hypot(c.pos[1] - s[1], c.pos[2] - s[2]) < 3 && (c.pos = NG.ground(w.island, (s[1] + 12f0, s[2] - 10f0)); c.goal = NG.Goal())
        end
        isdefined(Main, :BRUSHDRUMS) && haskey(Main.BRUSHDRUMS, :t) && (Main.BRUSHDRUMS[:t] = 7.9)   # let go right as the film starts
        isdefined(Main, :BRUSHDRUMS) && (Main.BRUSHDRUMS[:slow] = slow; Main.BRUSHDRUMS[:hold] = hold)   # s225: slowed, held still first
        isdefined(Main, :BRUSHDRUMS) && (Main.BRUSHDRUMS[:arm_build] = build)   # s218: drum 1's second coil as the player put it
        if gen && isdefined(Main, :BRUSHDRUMS)             # s220: drum 1 on the iron wire, at rest, crank let go at crank_at
            B = Main.BRUSHDRUMS
            B[:gen] = true; B[:film_crank] = true; B[:cranking] = false; B[:wireT] = 293.0; B[:wire_ok] = true
            haskey(B, :state) && (B[:state][1] = (deg2rad(30), 0.0, 0.0))
        end
    end
    shot = function (gm, rig, t)
        u = Float32(clamp(t / seconds, 0, 1)); u = u * u * (3 - 2u)
        gz = G[]
        rig.mode = :fixed
        if gen                                                  # s220: the crank, drum 1 and its wire in front
            isdefined(Main, :BRUSHDRUMS) && (Main.BRUSHDRUMS[:cranking] = t >= crank_at)
            x = s[1] - 0.33f0
            rig.eye = Point3f(x - 0.14f0 + 0.03f0u, s[2] - 0.36f0 + 0.04f0u, gz + 0.26f0)
            rig.target = Point3f(x + 0.025f0, s[2] - 0.04f0, gz + 0.15f0)
            return nothing
        end
        if spark && isdefined(Main, :BRUSHDRUMS)
            B = Main.BRUSHDRUMS; ps = B[:sparks][sdrum]
            push!(LOG, (t = round(t, digits = 3), vis = any(p -> p.visible[], ps), n = B[:sparkN][sdrum], E = round(get(B, :sparkE, [0.0, 0.0, 0.0])[sdrum] * 1e3, digits = 3),
                        inscene = all(p -> any(x -> x === p, B[:scene].plots), ps), I = round(B[:state][sdrum][3], digits = 3),
                        w = round(B[:state][sdrum][2], digits = 2)))
        end
        if spark                                                # s223: drum 1's commutator end from the south:
            c = Main.BRUSHDRUMS[:centres][sdrum]                    # the arcs burn at the brush's trailing edge (+y)
            if wide                                             # s224: the whole drum, its ring and brushes, slow push in
                rig.eye = c + Point3f(0.085f0 - 0.01f0u, -0.19f0 + 0.03f0u, 0.08f0 - 0.01f0u)   # s225: closer, the ring big
                rig.target = c + Point3f(0.035f0, 0.0f0, 0.0f0)
                return nothing
            end
            rig.eye = c + Point3f(0.03f0, -0.17f0 + 0.04f0u, 0.05f0 - 0.01f0u)   # south: the upper brush's trailing edge
            rig.target = c + Point3f(0.065f0, 0.0f0, 0.01f0)
            return nothing
        end
        if close                                                # s218: drum 1 alone, its two coils big in frame
            x = s[1] - 0.33f0
            rig.eye = Point3f(x - 0.16f0 + 0.04f0u, s[2] - 0.30f0, gz + 0.30f0)
            rig.target = Point3f(x + 0.01f0, s[2] + 0.02f0, gz + 0.19f0)
            return nothing
        end
        rig.eye = Point3f(s[1] + 0.10f0 - 0.06f0u, s[2] - 0.78f0 + 0.2f0u, gz + 0.40f0 - 0.06f0u)
        rig.target = Point3f(s[1], s[2] + 0.03f0, gz + 0.17f0)
        return nothing
    end
    keep = keep_radius === nothing ? nothing : ((s[1], s[2], 1f0), keep_radius)
    res = NG.game_clip(path; size = (width, height), seconds, fps, samples, hour, warmup = 0.3, rasterize,
                       rig = NG.CameraRig(; mode = :fixed), setup, shot, fade, keep)
    return merge(res, (; path, sparklog = LOG))
end

brushdrums_still(path; t = 2.0, samples = 64, width = 960, height = 540, kw...) =
    brushdrums_clip(path; seconds = t, samples, width, height, fps = 1, fade = 0, kw...)   # s218: a fade blacks every frame of a 2-frame still
