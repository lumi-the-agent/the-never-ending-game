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

"""
s252 take, two shots and a cut at `cut` s: riding the line 6 m under the kite (canopy big), then over Lumi's
shoulder at the reel looking up the line. Lumi is parked beside the drum every frame, facing the mean downwind
direction (fixed at the first frame so it does not slide round the drum with the eights). Offline (s252) the figure-eights at 8-11 m/s swing +-30-40 deg azimuth with a
~1.6 s period on 10-15 m of line: that fast swing is real for a 1.75 m kite on a short line, not a bug.
"""
function kite_film2(path; hour = 18.2, seconds = 9.0, samples = 24, rasterize = false, size = (540, 960),
                    cut = 5.0, tau = 0.25, keep_radius = 30.0)
    rig = NG.CameraRig(); rig.mode = :fixed
    E = Ref{Union{Nothing, Point3f}}(nothing); A = Ref{Union{Nothing, Point3f}}(nothing); tl = Ref(0.0); tl2 = Ref(false)
    H = Ref{Union{Nothing, Point3f}}(nothing)
    shot = function (g, rig, t)
        K = Main.KITE
        haskey(K, :s) || return nothing
        d = K[:drum]; p = K[:s].p; w = g.world
        if H[] === nothing
            hz = Point3f(Float32(p[1]), Float32(p[2]), 0f0); H[] = hz / max(norm(hz), 1f-3)
        end
        h = H[]
        me = NG.creature(w, "Lumi")
        if me !== nothing                         # at the reel: 0.7 m to the side of the drum, facing the kite
            sd = Point3f(-h[2], h[1], 0f0)
            me.pos = NG.ground(w.island, (d[1] + 0.7f0 * sd[1] - 0.3f0 * h[1], d[2] + 0.7f0 * sd[2] - 0.3f0 * h[2]))
            me.goal = NG.Goal(); me.yaw = atan(h[2], h[1])
        end
        kite = d + Point3f(Float32(p[1]), Float32(p[2]), Float32(p[3]))
        # (s252, after simulating the path: the kite flies to 19 m downwind, past any fixed spot 'beyond' it, and no
        # one fixed eye holds a 1.75 m kite >= 120 px AND the drum.) Two shots and a cut:
        #   1 (t < cut): riding the line 6 m below the kite, a little to the side, the canopy fills the top half
        #   2: over Lumi's shoulder at the reel, looking up the line, the drum and Lumi big in front
        a = clamp((t - tl[]) / tau, 0.0, 1.0); tl[] = t
        er = Point3f(Float32(p[1]), Float32(p[2]), Float32(p[3])); er = er / max(norm(er), 1f-3)
        sd = Point3f(-h[2], h[1], 0f0)
        if t < cut
            eye = kite - 6f0 * er + 1.6f0 * sd - Point3f(0, 0, 0.6)
            # tied rigidly to the kite (a lagging eye falls metres behind a 20 m/s kite): the sea and sky swing instead
            E[] = eye; A[] = kite - 0.12f0 * (kite - eye)
        else
            eye = d - 2.0f0 * h - 1.0f0 * sd + Point3f(0, 0, 0.9)
            want = d + 0.45f0 * (kite - d)
            if !tl2[]                                  # the cut: no blend across it
                E[] = eye; A[] = want; tl2[] = true
            end
            E[] = eye; A[] = A[] + Float32(a) * (want - A[])
        end
        rig.eye = E[]; rig.target = A[]
        nothing
    end
    NG.game_clip(path; size, seconds, fps = 24, samples, hour, warmup = 4, rig, rasterize, shot, fade = 0,
                 keep = ((12.0f0, -15.0f0, 1.0f0), keep_radius, (:kite_,)))   # s248: spare the flying canopy + line
end
