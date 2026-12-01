# s243: the hourglass by the sundial, a fixed camera close on the glass (plugins/hourglass.jl runs the sand).
using NeverendingGame, Makie
const NG = NeverendingGame

function hourglass_film(path; hour = 17.3, seconds = 8.0, samples = 24, rasterize = false, size = (540, 960),
                        spot = (8.62, -15.62), eye = (0.42, -0.30, 0.06), keep_radius = 1.5)
    # s243: the worker was stopped at 14.3 GB with keep = 4 m around the busy sundial bench: trace only the glass's surroundings
    samples = min(samples, 16)
    rig = NG.CameraRig(); rig.mode = :fixed
    shot = function (g, rig, t)
        c = Main.HOURGLASS[:centre]
        rig.eye = c + Point3f(eye...); rig.target = c + Point3f(0, 0, -0.01)
        nothing
    end
    NG.game_clip(path; size, seconds, fps = 24, samples, hour, warmup = 3, rig, rasterize, shot, fade = 0.3,
                 keep = ((spot[1], spot[2], 1.0f0), keep_radius))
end
