# The mill's dynamo as its own machine, heard (s188 free time, todo #826 step 1+2 offline).
# The drum motor (motor.jl iron_drum_bench: FEM torque per angle, 8 mH, 4 segments, 30 deg copper brushes bridging the
# 20 deg gaps, commutate!) is driven by the sails through the cog wheel: the BEM rotor (mill.jl) seen from the drum is
# an inertia J_mill/G^2 and a torque Q/G. The jar is the circuit's EMF; a cutout lets current through only while it
# CHARGES the jar (I < 0 in motor.jl's sign: the drum overdriven past its own no-load speed).
# Sound, sample by sample from what the solver did: the stator is shaken by the reaction to the drum's torque, so the
# pressure follows d(tau)/dt (the ripple of kt(theta) I as each coil passes its neutral, 4 per turn); every spark
# commutate!/step! logs (its 1/2 L I^2) is a crack whose pressure goes as the square root of that energy.
module MillSound

isdefined(Main, :Mill) || Base.include(@__MODULE__, joinpath(@__DIR__, "mill.jl"))
isdefined(Main, :Motor) || Base.include(@__MODULE__, joinpath(@__DIR__, "motor.jl"))
const Mi = isdefined(Main, :Mill) ? Main.Mill : Mill
const Mo = isdefined(Main, :Motor) ? Main.Motor : Motor

"""
    run(wind; G = 6, seconds, fs = 16000, E_jar = 2.05, J_mill = 92.0, m_mill = 70.0, warm = 40.0)

`wind(t)`: hub wind (m/s). The mill + drum are first run `warm` s at wind(0) to settle. Returns the drum current and
torque at every audio sample, the mill's rpm every frame, and the sparks (time, J).
"""
function run(wind; G = 6, seconds = 20.0, fs = 16000, E_jar = 2.05, J_mill = 92.0, m_mill = 70.0, warm = 40.0,
             frame = 1 / 30, rpm0 = 4.8)
    b = Mo.iron_drum_bench()
    st = Mo.State(b; ω0 = 0.0)
    st.E = E_jar
    st.Rloop = st.Rw + 2b.R_contact + 0.15          # coil + brushes + acid and cords (no clay pots in this loop)
    st.J += J_mill / G^2
    rot, secs, r = Mi.rotor(Mi.Sails())
    Qb = 0.12 * 0.06 * m_mill * 9.81                 # the mill's neck bearing, as plugins/windmill.jl
    h = 1 / fs
    nf = round(Int, frame * fs)
    I = Float64[]; τ = Float64[]; rpm = Float64[]; tq = Float64[]
    function advance!(t0, n, rec)
        for k in 1:n
            t = t0 + (k - 1) * h
            if (k - 1) % nf == 0
                Ω = st.ω / G
                Q = first(Mi.torque(rot, secs, r, wind(max(t, 0.0)), Ω))
                Qn = Q - Qb * (Ω > 1e-3 ? 1 : min(1.0, max(Q, 0) / Qb))
                global_τload[] = -Qn / G
                rec && (push!(rpm, Ω * 60 / 2π); push!(tq, t))
            end
            Mo.step!(st, b, h; h, τload = global_τload[])
            st.I > 0 && (st.I = 0.0)                 # the cutout: the jar never drives the coil
            rec && (push!(I, st.I); push!(τ, st.τ))
        end
    end
    st.ω = rpm0 * 2π / 60 * G                        # the mill's speed at the start (slow or fast branch); warm-up settles it
    advance!(-warm, round(Int, warm * fs), false)
    empty!(st.sparks); st.t = 0.0
    advance!(0.0, round(Int, seconds * fs), true)
    return (; I, τ, rpm, t_rpm = tq, sparks = copy(st.sparks), fs, G)
end
const global_τload = Ref(0.0)

"The sound (Float32, -1..1 after `gain`) of a run: d(tau)/dt through the stator plus a crack per spark."
function synth(rec; spark_gain = 1.0, seed = 1)
    fs = rec.fs; n = length(rec.τ)
    y = zeros(n)
    for k in 2:n
        y[k] = (rec.τ[k] - rec.τ[k-1]) * fs
    end
    # the frame is not a loudspeaker: a one-pole high-pass at 30 Hz (a box of wood and iron radiates little below)
    a = exp(-2π * 30 / fs); yp = 0.0; xp = 0.0
    for k in 1:n
        x = y[k]; yp = a * (yp + x - xp); xp = x; y[k] = yp
    end
    s1 = maximum(abs, y) + 1e-12
    y ./= s1
    st = UInt64(seed)
    rnd() = (st = st * 6364136223846793005 + 1442695040888963407; ((st >> 11) / 2.0^53) * 2 - 1)
    Emax = maximum(last, rec.sparks; init = 1e-9)
    for (t, E) in rec.sparks
        k0 = round(Int, t * fs) + 1
        A = spark_gain * sqrt(E / Emax)
        for j in 0:round(Int, 0.004 * fs)               # a 4 ms crack, falling in 0.6 ms
            k = k0 + j; k > n && break
            y[k] += A * rnd() * exp(-j / (0.0006 * fs))
        end
    end
    y ./= maximum(abs, y)
    return Float32.(0.9 .* y)
end

"Write mono 16-bit PCM."
function wav(path, y, fs)
    open(path, "w") do io
        n = length(y)
        write(io, b"RIFF", UInt32(36 + 2n), b"WAVE", b"fmt ", UInt32(16), UInt16(1), UInt16(1), UInt32(fs),
              UInt32(2fs), UInt16(2), UInt16(16), b"data", UInt32(2n))
        for v in y
            write(io, round(Int16, clamp(v, -1, 1) * 32767))
        end
    end
    path
end

end
