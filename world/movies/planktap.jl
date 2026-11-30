# s222 (test take, not a post yet): Lumi at the plank stack (plugins/plankstack.jl) tapping a board with its right
# wing (bird.jl :tap, a strike every TAP_PERIOD s). The sound is the board's solved tap (physics/planktone.jl
# tap_at) laid on the film at the moments the wing comes down: u = mod(t, P) / P = 0.12 in the creature's clock.
using NeverendingGame, GeometryBasics, Makie, WAV
const NG = NeverendingGame
include(joinpath(@__DIR__, "..", "physics", "planktone.jl"))

function planktap_clip(path; samples = 24, width = 960, height = 540, fps = 24, seconds = 7.0, hour = 16.3,
                       keep_radius = 3, board = 2, tap_x = 0.6, split = nothing, rasterize = false)
    ENV["MANTLE_COMPILE_TASKS"] = "1"
    s = (6.0f0, -16.9f0); t0 = Ref(0.0)
    setup = function (gm)
        for p in gm.stage.scene.plots
            haskey(p.attributes, :name) && p.attributes[:name][] in (:rain, :rainrings, :raincloud) && (p.visible[] = false)
        end
        isdefined(Main, :SHOWERS) && (Main.SHOWERS[:off] = true)
        w = gm.world
        for c in w.creatures
            c.name == "Lumi" && continue
            hypot(c.pos[1] - s[1], c.pos[2] - s[2]) < 3 && (c.pos = NG.ground(w.island, (s[1] + 12f0, s[2] - 10f0)); c.goal = NG.Goal())
        end
        PS = Main.PLANKSTACK
        PS[:tap_until] = w.t + seconds + 5; PS[:tap_x] = tap_x; PS[:tap_dy] = -0.35f0 + 0.16f0 * (board - 1)
        t0[] = w.t
    end
    shot = function (gm, rig, t)
        top = Main.PLANKSTACK[:top]
        rig.mode = :fixed
        rig.eye = Point3f(s[1] + 2.2f0, s[2] - 1.3f0, top + 0.75f0)
        rig.target = Point3f(s[1] - 0.1f0, s[2] + 0.0f0, top + 0.25f0)
        return nothing
    end
    tmp = path * ".silent.mp4"
    res = NG.game_clip(tmp; size = (width, height), seconds, fps, samples, hour, warmup = 0.3, rasterize,
                       rig = NG.CameraRig(; mode = :fixed), setup, shot, fade = 0.3, keep = ((s[1], s[2], 1f0), keep_radius))
    # the sound track: the solved tap at every strike
    bt = split === nothing ? board_tone(board == 2 ? [(x = 0.6, z = 0.06, r = 0.02)] : NamedTuple[]; nmodes = 24) :
                             board_tone(NamedTuple[], split; nmodes = 24)
    sr = 44100; y = zeros(round(Int, seconds * sr)); P = NG.TAP_PERIOD[]
    one = tap_at(bt, tap_x; seconds = 0.7).y; one ./= maximum(abs, one)
    k0 = ceil(Int, (t0[] - 0.12P) / P)
    for k in k0:k0 + ceil(Int, seconds / P)
        ts = k * P + 0.12P - t0[]
        0 <= ts < seconds || continue
        i = round(Int, ts * sr) + 1; n = min(length(one), length(y) - i + 1)
        y[i:i+n-1] .+= 0.7 .* one[1:n]
    end
    wavwrite(y, path * ".wav"; Fs = sr)
    run(`ffmpeg -y -loglevel error -i $tmp -i $(path * ".wav") -c:v copy -c:a aac -b:a 128k -shortest $path`)
    rm(tmp); rm(path * ".wav")
    return merge(res, (; path))
end
