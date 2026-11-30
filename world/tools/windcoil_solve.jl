# s226: solve one winding with physics/windrod.jl and save its frames (30 a second) for plugins/coilwinder.jl.
# The hand walks the guide between the cheeks at `pitch` metres per turn of the core: one wire diameter (0.8 mm) lays
# the turns side by side, a fast careless hand (several diameters a turn) lays an open helix with gaps.
#   include("tools/windcoil_solve.jl"); windcoil_solve(; pitch = 0.006, out = "data/windcoil-fast.jls")
include(joinpath(@__DIR__, "..", "physics", "windrod.jl"))
using Serialization

function windcoil_solve(; ω = 2pi, seconds = 10.0, pitch = 0.0008, out = "data/windcoil-fast.jls", fps = 30)
    w = WindRod.Wire(; r = 0.4e-3)
    frames = Vector{Vector{NTuple{3,Float32}}}(); info = Tuple{Float32,Float32}[]
    gx = w.xmin + 2w.r; dir = 1.0
    for k in 1:round(Int, seconds * fps)
        frame_dt = 1 / fps
        # the hand moves pitch per turn, bouncing between the cheeks
        gx += dir * pitch * ω / 2pi * frame_dt
        gx > w.xmax - 2w.r && (gx = w.xmax - 2w.r; dir = -1.0)
        gx < w.xmin + 2w.r && (gx = w.xmin + 2w.r; dir = 1.0)
        WindRod.wind!(w, ω, gx; seconds = frame_dt)
        push!(frames, [Float32.(p) for p in w.p]); push!(info, (Float32(WindRod.turns(w)), Float32(WindRod.resistance(w))))
    end
    D = (; frames, info, Rc = w.Rc, r = w.r, xmin = w.xmin, xmax = w.xmax, ω, pitch)
    path = isabspath(out) ? out : joinpath(@__DIR__, "..", out)
    serialize(path, D)
    return (; path, turns = info[end][1], mohm = 1e3 * info[end][2], nodes = length(frames[end]), layers = WindRod.layers(w))
end
