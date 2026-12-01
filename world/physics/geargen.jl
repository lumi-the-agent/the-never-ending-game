# s251 (project gears, idea "One carved gear, both halves of the day"): the EVENING half of the carved gear pair.
# The kite's line turns the drum gear (N2 teeth); the carved pinion (N1) turns the motor, run as a generator into the
# lead jars. Meshing ONLY by IPC contact (physics/gears.jl): no ratio is typed in.
#   kite:  line tension falls as the line pays out faster: T = T0 (1 - v/U)^2, v = omega_drum * r_drum (traction phase)
#   motor: EMF = k omega_m; it charges only above the jar's voltage: I = max(0, (k omega_m - Vb) / R); torque -k I
# So a pinion with too few teeth on the drum's side (low ratio) never beats the jar voltage at the line's top speed and
# charges nothing; too many teeth (high ratio) charge early but the reflected load slows the drum. The carve decides.
#   submit_job(:run; script = "physics/geargen.jl", call = "geargen_job", kwargs = Dict("N1" => 10))
@isdefined(gear_pair) || include(joinpath(@__DIR__, "gears.jl"))
using Serialization

"""
A step the solver could not take (`accepted` 0: the step bound fell to 0 when a tooth came in fast) deletes the bodies'
momentum (NOTES s251 ROOT CAUSE). Guard until PrintSim's step! is fixed: put q and v back and take the step as 4
substeps, down to `depth` 4 (dt/256). Returns how many retries it took.
"""
function safe_step!(solver, state, dt; depth = 0)
    q0 = copy(state.q); v0 = copy(state.v)
    PS.step!(solver, state, dt)
    depth < 4 && Array(solver.accepted)[1] != 0 && return 0
    depth >= 4 && return 0
    copyto!(state.q, q0); copyto!(state.v, v0)
    return 1 + sum(safe_step!(solver, state, dt / 4; depth = depth + 1) for _ in 1:4)
end

function gear_generator(; N1 = 10, N2 = 30, m = 0.006, w = 0.015, T0 = 10.0, U = 3.0, r_drum = 0.035,
                        k = 0.02, R = 0.5, Vb = 2.0, seconds = 0.6, dt = 2e-4, backlash = 3e-4, mu = 0.4,
                        dev = Mantle.Device(), every = 0.005, w2 = 1.3w, guard = true, newton = 16)
    b = ModelBuilder(; gravity = Vec3f(0))
    a = m * (N1 + N2) / 2 + backlash
    c1 = Vec3(0.0, 0, 0); c2 = Vec3(a, 0, 0)
    p1 = add_body!(dev, b, Gears.extrude(c1, Gears.profile(N1, m), w); density = 700.0, young = 11e9, static = mu, kinetic = 0.8mu)
    p2 = add_body!(dev, b, Gears.extrude(c2, Gears.profile(N2, m; phase = pi / N2 + pi), w2); density = 700.0, young = 11e9,
                   static = mu, kinetic = 0.8mu)
    add_joint!(b, p1; position = c1, axis = Vec3(0.0, 0, 1), kind = :hinge)
    add_joint!(b, p2; position = c2, axis = Vec3(0.0, 0, 1), kind = :hinge)
    solver = BodySolver(dev, b; newton); state = AffineState(dev, b)
    PS.prime!(solver, state)
    ang(A) = atan(A[2, 1], A[1, 1])
    unwrap(prev, x) = prev + rem2pi(x - prev, RoundNearest)
    # the drum (wheel) turns NEGATIVE about z, the pinion positive
    th1 = 0.0; th2 = 0.0; w1 = 0.0; wd = 0.0; t = 0.0; next = 0.0; E = 0.0; Wline = 0.0
    out = (; ts = Float64[], th1 = Float64[], th2 = Float64[], w1 = Float64[], wd = Float64[], T = Float64[], I = Float64[],
           poses = Vector{Tuple{Vector{Float64},Matrix{Float64}}}[])
    wall = time(); bad = NaN; retries = 0
    while t < seconds - 1e-9
        v = max(wd, 0.0) * r_drum
        T = T0 * max(1 - v / U, 0.0)^2
        I = max(0.0, (k * w1 - Vb) / R)
        set_load!(solver, p2; torque = Vec3f(0, 0, -T * r_drum))
        set_load!(solver, p1; torque = Vec3f(0, 0, -k * I))
        retries += guard ? safe_step!(solver, state, dt) : (PS.step!(solver, state, dt); 0); t += dt
        ms = body_motions(state, b)
        n1 = unwrap(th1, ang(ms[1].A)); n2 = unwrap(th2, ang(ms[2].A))
        if !isfinite(n1) || !isfinite(n2)
            bad = t; @warn "gear generator went NaN" t N1; break
        end
        w1 = (n1 - th1) / dt; wd = -(n2 - th2) / dt; th1 = n1; th2 = n2
        E += Vb * I * dt; Wline += T * v * dt
        if t >= next - 1e-9
            push!(out.ts, t); push!(out.th1, th1); push!(out.th2, th2); push!(out.w1, w1); push!(out.wd, wd)
            push!(out.T, T); push!(out.I, I); push!(out.poses, [(collect(ms[k].p), Matrix(ms[k].A)) for k in 1:2])
            next += every
        end
    end
    wall = time() - wall
    h = max(length(out.ts) ÷ 2, 1)
    ratio = (out.th1[end] - out.th1[h]) / -(out.th2[end] - out.th2[h])
    (; out..., ratio, expected = N2 / N1, E_jar = E, W_line = Wline, nan_at = bad, retries, a, N1, N2, m, w, w2, r_drum,
     ms_per_step = 1000wall / max(round(t / dt), 1))
end

function geargen_job(; N1 = 10, N2 = 30, seconds = 0.6, tag = "s251", kw...)
    r = gear_generator(; N1, N2, seconds, (Symbol(k) => v for (k, v) in kw)...)
    path = joinpath(@__DIR__, "data", "geargen_$(tag)_N$(N1).jls")
    serialize(path, r)
    n = length(r.ts)
    return Dict("path" => path, "N1" => N1, "ratio" => r.ratio, "expected" => r.expected, "E_jar_J" => r.E_jar,
                "W_line_J" => r.W_line, "nan_at" => r.nan_at, "retries" => r.retries, "ms_per_step" => r.ms_per_step,
                "end_wd" => r.wd[end], "end_w1" => r.w1[end], "end_I" => r.I[end], "end_T" => r.T[end], "t_end" => r.ts[end])
end
