# s247: the kite on its dynamo drum (plugins/kite.jl), filmed from low behind the drum looking up the line.
using NeverendingGame, Makie, LinearAlgebra
const NG = NeverendingGame

function kite_film(path; hour = 17.4, seconds = 9.0, samples = 16, rasterize = false, size = (960, 540),
                   back = 13.0, side = 3.0, up = 1.4, tz = 7.5, keep_radius = 9.0, aim = 0.55, tau = 0.8)   # s249: kt_view's framing (s248's 8 m sat behind the swing frame)
    rig = NG.CameraRig(); rig.mode = :fixed
    H = Ref{Union{Nothing, Point3f}}(nothing)        # downwind, fixed at the first frame: the camera stays put
    A = Ref{Union{Nothing, Point3f}}(nothing)        # s251: the aim follows the kite (smoothed), s249's fixed aim lost it above the frame
    tl = Ref(0.0)
    shot = function (g, rig, t)
        K = Main.KITE
        haskey(K, :s) || return nothing
        d = K[:drum]; p = K[:s].p
        if H[] === nothing
            h0 = Point3f(Float32(p[1]), Float32(p[2]), 0f0); H[] = h0 / max(norm(h0), 1f-3)
        end
        h = H[]
        sd = Point3f(-h[2], h[1], 0f0)
        rig.eye = d - back * h + side * sd + Point3f(0, 0, up)
        want = d + Float32(aim) * Point3f(Float32(p[1]), Float32(p[2]), Float32(p[3]))   # between the drum and the canopy
        a = clamp((t - tl[]) / tau, 0.0, 1.0); tl[] = t
        A[] = A[] === nothing ? want : A[] + Float32(a) * (want - A[])
        rig.target = A[]
        nothing
    end
    NG.game_clip(path; size, seconds, fps = 24, samples, hour, warmup = 4, rig, rasterize, shot, fade = 0,
                 keep = ((12.0f0, -15.0f0, 1.0f0), keep_radius, (:kite_,)))   # s248: spare the flying canopy + line
end
