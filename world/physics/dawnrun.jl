# s232: the dawn run (projects/nightshift.md). Each night's morning jars (NightShift.night(d).plates, three jars
# charged like the mill's) drive the solved cart (cartbody.jl + cartdrive.jl) on the plank track until it stops or
# `seconds` run out. As a worker :clip job (the :run runner is an old process without CCBlade, s232):
# submit_job(:clip; path = "physics/data/dawnrun.jls", script = "physics/dawnrun.jl", call = "dawn_clip", kwargs = ...).
using Serialization
isdefined(@__MODULE__, :NightShift) || include(joinpath(@__DIR__, "nightshift.jl"))
isdefined(@__MODULE__, :Drive) || include(joinpath(@__DIR__, "cartdrive.jl"))

function dawn(; days = [2, 4], seconds = 60.0, path = joinpath(@__DIR__, "data", "dawnrun.jls"))
    out = map(days) do d
        nt = NightShift.night(d)
        dr = Drive(; js = dawn_jars(nt))
        run_cart(; seconds, drive = dr, every = 0.1)
        L = dr.log
        (; day = d, morning_mAh = 1000nt.morning, x = L[end].x - L[1].x, v_end = L[end].v,
           V0 = L[1].V, V_end = L[end].V, held_end = L[end].held,
           trace = [(l.t, l.x - L[1].x, l.v, l.I, l.V) for l in L[1:100:end]])
    end
    open(io -> serialize(io, out), path, "w")
    [(o.day, round(o.morning_mAh; digits = 1), round(o.x; digits = 2), round(o.v_end; digits = 3)) for o in out]
end

"The :clip-job entry: `path` is where the runs are serialised."
dawn_clip(path; kw...) = (r = dawn(; path, kw...); (; runs = r))
