# s247: the kite on its dynamo drum (plugins/kite.jl), filmed from low behind the drum looking up the line.
using NeverendingGame, Makie, LinearAlgebra
const NG = NeverendingGame

function kite_film(path; hour = 17.4, seconds = 9.0, samples = 16, rasterize = false, size = (540, 960),
                   back = 2.2, side = 0.9, up = 0.45, keep_radius = 9.0)
    rig = NG.CameraRig(); rig.mode = :fixed
    shot = function (g, rig, t)
        K = Main.KITE
        haskey(K, :s) || return nothing
        d = K[:drum]; p = K[:s].p
        h = Point3f(Float32(p[1]), Float32(p[2]), 0f0); h = h / max(norm(h), 1f-3)   # downwind, flat
        sd = Point3f(-h[2], h[1], 0f0)
        rig.eye = d - back * h + side * sd + Point3f(0, 0, up)
        rig.target = d + Point3f(Float32.(0.55 .* p)...)                           # between the drum and the kite
        nothing
    end
    NG.game_clip(path; size, seconds, fps = 24, samples, hour, warmup = 4, rig, rasterize, shot, fade = 0,
                 keep = ((12.0f0, -15.0f0, 1.0f0), keep_radius))
end
