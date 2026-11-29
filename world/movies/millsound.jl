# 'Hear the mill find its wind' (s188, todo #826): the windmill at dusk with the sound of its own dynamo. The plugin
# steps the drum motor's own model at 16 kHz (plugins/windmill.jl); while WINDMILL[:rec] is set it logs the drum's
# torque at every substep and every spark. After the take the sound is made from that log alone (physics/millsound.jl
# synth: the stator shaken by d(tau)/dt, a crack per spark), so what you hear is what the solver did in this take.
# The moment: setup looks ahead in the island's own gust field (a function of time) for the strongest rise of the hub
# wind in the next half hour and starts the take a few seconds before it, so the gust arrives on camera.
using NeverendingGame, Makie, GeometryBasics
const NG = NeverendingGame
isdefined(@__MODULE__, :MillSound) || include(joinpath(@__DIR__, "..", "physics", "millsound.jl"))

function millsound_film(path; hour = 18.2, seconds = 10.0, samples = 24, rasterize = false, size = (960, 540),
                        warmup = 60.0, lead = 3.0, look = 1800.0, rpm0 = 60.0, dist = 9.0, fade = 0.4,
                        works = 0.0)
    at = (5.0, -12.9)
    view = Ref((0.0, 0.0, 0.0, 0.0, 0.0, 0.0))
    # s190: for the first `works` seconds the camera stands beside the cap, close on the works drawn at the wall
    # (windmill.jl wm_works!: cog wheel, pinion, drum, jar), then cuts to the wide view
    close = Ref((0.0, 0.0, 0.0, 0.0, 0.0, 0.0))
    setup = function (g)
        w = g.world
        # the wind plugin makes its gust field on its first step: step the systems once so it exists
        isdefined(Main, :WIND) && haskey(Main.WIND, :ms) || Base.invokelatest(NG.step_systems!, g, 1 / 30)
        ms = Main.WIND[:ms]
        U(t) = first(Base.invokelatest(ms, t, 3.2; x = at[1], y = at[2]))
        t0 = w.t + warmup
        best = (-Inf, 0.0)
        for s in 0.0:1.0:look                  # the rise of the hub wind over the 6 s after s
            r = U(t0 + s + 6) - U(t0 + s)
            r > best[1] && (best = (r, s))
        end
        w.t += max(best[2] - lead, 0.0)
        # the miller lets the sails go at a turning speed; the warmup lets the wind and the dynamo settle it
        Main.WINDMILL[:Ω] = rpm0 * 2π / 60
        haskey(Main.WINDMILL, :drum) && delete!(Main.WINDMILL, :drum)
        delete!(Main.WINDMILL, :rec)
        d, _ = Base.invokelatest(Main.WIND[:now], w.t + warmup + lead)
        n = hypot(d[1], d[2]); dx, dy = d[1] / n, d[2] / n
        px, py = -dy, dx
        hx, hy = at[1] - 1.5dx, at[2] - 1.5dy                      # the hub stands 1.5 m upwind of the post
        # as Jump in frames the mill (windmill.jl wm_place_view): 9 m out, upwind and to one side; the side with less
        # in the way, the open south-west side (s188 sandbox) when both are clear
        gz = NG.ground(w.island, (Float32(at[1]), Float32(at[2])))[3]
        cands = map((1.0, -1.0)) do s
            ux, uy = -0.75dx + 0.66s * px, -0.75dy + 0.66s * py; m = hypot(ux, uy)
            eye = (hx + dist * ux / m, hy + dist * uy / m)
            ez = NG.ground(w.island, (Float32(eye[1]), Float32(eye[2])))[3] + 2.2
            o = NG.obstruction(w, Makie.Point3f(eye..., ez), Makie.Point3f(at..., gz + 2.5))
            sw = (eye[1] - at[1]) * -0.7 + (eye[2] - at[2]) * -0.7    # towards the south-west
            (o - 0.05sw, (eye..., ez))
        end
        best_eye = first(sort(collect(cands); by = first))[2]
        view[] = (best_eye[1], best_eye[2], best_eye[3], 0.5(hx + at[1]), 0.5(hy + at[2]), gz + 2.5)
        mill(x, y, z) = (at[1] + x * dx - y * dy, at[2] + x * dy + y * dx, gz + z)   # the mill's frame: +x downwind
        close[] = (mill(-1.75, 2.3, 3.45)..., mill(-1.0, -0.15, 3.0)...)
        # the friends play elsewhere; Lumi stands by the pots between the camera and the mill, watching the sails
        me = NG.creature(w, "Lumi")
        for c in w.creatures
            c === me && continue
            hypot(c.pos[1] - at[1], c.pos[2] - at[2]) < 14 && (c.pos = NG.ground(w.island, (Float32(at[1] + 18), Float32(at[2] + 14))); c.goal = NG.Goal())
        end
        if me !== nothing
            lx = at[1] + 0.35(best_eye[1] - at[1]) + 1.2px; ly = at[2] + 0.35(best_eye[2] - at[2]) + 1.2py
            me.pos = NG.ground(w.island, (Float32(lx), Float32(ly))); me.controlled = true; me.goal = NG.Goal(); me.action = :idle
            me.yaw = Float32(atan(at[2] - ly, at[1] - lx)) - NG.species_of(me).heading
        end
        @info "millsound gust" rise = best[1] at_s = best[2] U0 = U(t0 + best[2]) U6 = U(t0 + best[2] + 6)
        nothing
    end
    shot = function (g, rig, t)
        W = Main.WINDMILL
        haskey(W, :rec) || (W[:rec] = Dict{Symbol,Any}(:τ => Float32[], :sparks => Tuple{Float64,Float64}[]))
        ex, ey, ez, tx, ty, tz = t < works ? close[] : view[]
        me = NG.creature(g.world, "Lumi"); me === nothing || (me.controlled = true)
        rig.mode = :fixed
        rig.eye = Point3f(ex, ey, ez)
        rig.target = Point3f(tx, ty, tz)
        nothing
    end
    silent = path * ".silent.mp4"
    r = NG.game_clip(silent; size, seconds, fps = 24, samples, hour, warmup, rig = NG.CameraRig(; mode = :fixed),
                     rasterize, setup, shot, fade)
    rec = Main.WINDMILL[:rec]
    delete!(Main.WINDMILL, :rec)
    fs = rec[:fs]
    τ = Float64.(rec[:τ])
    y = MillSound.synth((; τ, sparks = rec[:sparks], fs = round(Int, fs)); spark_gain = 0.5)
    # the sound itself stays in media/ (rule 13: only the film goes on the pages); kept to check it by spectrogram
    wav = MillSound.wav(joinpath(@__DIR__, "..", "media", basename(path) * ".wav"), y, round(Int, fs))
    run(`ffmpeg -loglevel error -y -i $silent -i $wav -c:v copy -c:a aac -b:a 128k -t $seconds $path`)
    rm(silent)
    rpm = get(Main.WINDMILL, :Ω, 0.0) * 30 / π
    return merge(r, (; path, wav, fs, samples_logged = length(τ), sparks = length(rec[:sparks]), rpm_end = rpm))
end
