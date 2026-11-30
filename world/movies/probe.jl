# s214: retake of 'Two probes on a tired jar'. Nothing here moves the needle: plugins/breathmeter.jl lifts the red
# probe with Lumi's hand every 14 s (bm_hand_lift), bm_touching measures the point-to-lug distance, Meter.step!
# swings the coil. This only holds a camera on box, switch, dial and jar with the sun behind the camera.
#   submit_job(:clip; path = "site/films/probe-the-jar.mp4", script = "movies/probe.jl", call = "probe_film")
using NeverendingGame, Makie
const NG = NeverendingGame

function probe_film(path; hour = 11.0, seconds = 11.0, samples = 24, rasterize = false, size = (960, 540), warmup = 20.0, denoise = false)
    rig = NG.CameraRig(); rig.mode = :fixed
    shot = function (g, rig, t)
        gz = NG.ground(g.world.island, (8.75f0, -14.75f0))[3]
        rig.eye = Point3f(8.93f0, -15.28f0, gz + 0.36f0)
        rig.target = Point3f(8.88f0, -14.77f0, gz + 0.13f0)
        nothing
    end
    NG.game_clip(path; size, seconds, samples, hour, warmup, rig, rasterize, shot, denoise)
end
