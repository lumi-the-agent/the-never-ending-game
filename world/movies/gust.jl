# A gust crossing the meadow (s185, projects/windmill.md): the island's wind is one gust field in space now
# (physics/weather.jl, Taylor's frozen turbulence with the IEC coherence across the wind), and every grass tuft and
# flower leans by the wind where it stands (plugins/wind.jl). Filmed across the wind on the gale afternoon of island
# day 31 (7.7 m/s at the grass, 10.8 at 4 m), so the gusts roll through the frame.
using NeverendingGame, Makie, GeometryBasics
const NG = NeverendingGame

function gust_film(path; hour = 17.0, days_ahead = 1, seconds = 8.0, samples = 24, rasterize = false, size = (960, 540),
                   eye = (-21.0, 3.0, 1.6), target = (0.0, 3.0, 0.2), warmup = 6, fade = 0.4)
    rig = NG.CameraRig(); rig.mode = :fixed
    rig.eye = Point3f(eye...); rig.target = Point3f(target...)
    setup = g -> (g.world.t += days_ahead * g.world.day_length; nothing)   # the gale day: the weather is the clock's
    shot = (g, rig, t) -> (rig.eye = Point3f(eye...); rig.target = Point3f(target...); nothing)
    return NG.game_clip(path; size, seconds, fps = 24, samples, hour, warmup, rig, rasterize, setup, shot, fade)
end
