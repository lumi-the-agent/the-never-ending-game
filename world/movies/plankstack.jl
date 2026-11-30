# s222: the plank stack (plugins/plankstack.jl), low and close in the afternoon: the clear board and the board
# with the 40 mm knot side by side on their battens, the grain on each drawn from its own flow-grain field.
using NeverendingGame, GeometryBasics, Makie
const NG = NeverendingGame

const PSF_MID = (6.0f0, -16.6f0)

function plankstack_still(path; samples = 96, width = 960, height = 540, hour = 16.3, keep_radius = 3, t = 1.0)
    ENV["MANTLE_COMPILE_TASKS"] = "1"
    s = PSF_MID
    setup = function (gm)
        for p in gm.stage.scene.plots
            haskey(p.attributes, :name) && p.attributes[:name][] in (:rain, :rainrings, :raincloud) && (p.visible[] = false)
        end
        isdefined(Main, :SHOWERS) && (Main.SHOWERS[:off] = true)
        w = gm.world
        for c in w.creatures
            hypot(c.pos[1] - s[1], c.pos[2] - s[2]) < 3 && (c.pos = NG.ground(w.island, (s[1] + 12f0, s[2] - 10f0)); c.goal = NG.Goal())
        end
    end
    shot = function (gm, rig, tt)
        top = isdefined(Main, :PLANKSTACK) && haskey(Main.PLANKSTACK, :top) ? Main.PLANKSTACK[:top] : 0.75f0
        rig.mode = :fixed
        rig.eye = Point3f(s[1] - 0.05f0, s[2] - 0.95f0, top + 0.42f0)
        rig.target = Point3f(s[1] + 0.0f0, s[2] - 0.05f0, top - 0.02f0)
        return nothing
    end
    tmp = path * ".tmp.mp4"
    res = NG.game_clip(tmp; size = (width, height), seconds = t, fps = 1, samples, hour, warmup = 0.3, rasterize = false,
                       rig = NG.CameraRig(; mode = :fixed), setup, shot, fade = 0, keep = ((s[1], s[2], 1f0), keep_radius))
    ff = "ffmpeg"   # the last frame of the one-frame take, as the post's png
    src = isfile(tmp) ? tmp : String(get(res, :path, tmp))   # s222: the first take left no png
    isfile(src) || error("game_clip wrote neither $tmp nor $src: $(res)")
    run(`$ff -y -loglevel error -i $src -frames:v 1 $path`)
    isfile(path) || error("no png came out of $src")
    rm(src)
    return merge(res, (; path))
end
