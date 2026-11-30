# s219 'Seat the coil with your wing': the second coil's angle is wherever the player's coil came to rest on drum 1.
# This solves THAT build's torque over half a turn (Motor2D, Newton, the same Geo as the s218 sweep: field arch NIf 300,
# brushes w 0.12, gaps 0.06, NI 80 a coil), and writes it where the brushdrums plugin picks it up. No preset table.
# Run as a :run job: submit_job(:run; script = "physics/seat_solve.jl", call = "seat_solve", kwargs = Dict(:deg => 37.5)).
import Pkg
Pkg.activate(joinpath(@__DIR__, "..", "tools", "magnet2d"))
include(joinpath(@__DIR__, "motor2d.jl"))
using Serialization

function seat_solve(; deg, wind = 1, out = joinpath(@__DIR__, "data", "seat-$(round(deg; digits = 1)).jls"))
    a = deg2rad(Float64(deg))
    g = Motor2D.Geo(; field = true, arch = true, NIf = 300.0, brush_w = 0.12, gap = 0.06,
                    coil_at = [0.0, a], coil_seg = [0.0, a], coil_wind = [1, Int(wind)])
    θs = range(0, pi; length = 13)[1:12]
    t0 = time()
    mNm = [1000 * Motor2D.torque(g; θ, NI = 80.0, newton = true).τ for θ in θs]
    # written whole, then renamed: the game polls for `out` and must never read it half written (s219: EOFError)
    tmp = out * ".part"
    serialize(tmp, (; deg = Float64(deg), wind, mNm, seconds = time() - t0))
    mv(tmp, out; force = true)
    return (; out, mNm, seconds = time() - t0)
end
