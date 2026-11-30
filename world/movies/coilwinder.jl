# s226: the two coil winders (plugins/coilwinder.jl) from the south, both starting from a bare core at the film's
# first frame: the careful hand (1 turn/s) on the left, the hasty one (3 turns/s) on the right, each pulling copper
# off its own spool. Nothing is staged: the plugin plays the solved windings; this only resets the clock and the camera.
using NeverendingGame, GeometryBasics, Makie
const NG = NeverendingGame

function coilwinder_clip(path; rasterize = false, samples = 24, width = 960, height = 540, fps = 24, seconds = 11.0,
                         hour = 16.5, keep_radius = 1, fade = 0.3)
    ENV["MANTLE_COMPILE_TASKS"] = "1"
    at = (8.05f0 + 0.085f0, -14.78f0)
    setup = function (gm)
        for p in gm.stage.scene.plots
            haskey(p.attributes, :name) && p.attributes[:name][] in (:rain, :rainrings, :raincloud) && (p.visible[] = false)
        end
        isdefined(Main, :SHOWERS) && (Main.SHOWERS[:off] = true)
        for c in gm.world.creatures
            hypot(c.pos[1] - at[1], c.pos[2] - at[2]) < 3 && (c.pos = NG.ground(gm.world.island, (at[1] + 12f0, at[2] - 10f0)); c.goal = NG.Goal())
        end
        isdefined(Main, :COILWINDER) && (Main.COILWINDER[:t] = 0.0)        # bare cores at the first frame
    end
    shot = function (gm, rig, t)
        u = Float32(clamp(t / seconds, 0, 1)); u = u * u * (3 - 2u)
        c = Main.COILWINDER[:winders][1][:c]
        rig.mode = :fixed
        # s226 take 2: closer and higher, the cores big: take 1 hid the windings behind the near cheeks
        rig.eye = c + Point3f(0.085f0, -0.16f0 + 0.02f0u, 0.21f0 - 0.02f0u)   # s227: from above, both whole, the cores' tops in view
        rig.target = c + Point3f(0.085f0, 0.015f0, -0.04f0)
        return nothing
    end
    keep = keep_radius === nothing ? nothing : ((at[1], at[2], 1f0), keep_radius)
    res = NG.game_clip(path; size = (width, height), seconds, fps, samples, hour, warmup = 0.3, rasterize,
                       rig = NG.CameraRig(; mode = :fixed), setup, shot, fade, keep)
    return merge(res, (; path))
end
