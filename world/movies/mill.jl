# The windmill by the pots turning in the island's wind (s186, plugins/windmill.jl, projects/windmill.md): the
# rotor is J dΩ/dt = BEM torque at the hub's own wind - bearing friction, J summed from the drawn parts. The warmup
# lets it spin up from rest (tau ~ 6 s). Filmed from the south-east of the pots so the land yacht's sail is not in
# front. NOT the gale: free-wheeling (no generator yet) the gale's ~200 rpm aliases at 24 fps (4 sails, 90 deg).
using NeverendingGame, Makie, GeometryBasics
const NG = NeverendingGame

function mill_film(path; hour = 16.8, days_ahead = 0, seconds = 8.0, samples = 24, rasterize = false, size = (960, 540),
                   eye = (2.0, -22.5, 2.1), target = (4.8, -12.9, 2.9), warmup = 240, fade = 0.4)
    # warmup 240 s: from rest at 4.6 m/s the rotor needs ~4 min to settle (8.6 rpm on the slow branch, s186 sim)
    rig = NG.CameraRig(); rig.mode = :fixed
    rig.eye = Makie.Point3f(eye...); rig.target = Makie.Point3f(target...)
    setup = g -> (g.world.t += days_ahead * g.world.day_length; nothing)
    shot = (g, rig, t) -> (rig.eye = Makie.Point3f(eye...); rig.target = Makie.Point3f(target...); nothing)
    return NG.game_clip(path; size, seconds, fps = 24, samples, hour, warmup, rig, rasterize, setup, shot, fade)
end
