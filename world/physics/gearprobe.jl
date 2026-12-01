# s252: step-by-step probe of the carved gear pair (geargen.jl's setup, no guard, no generator load): per step
# (t, drum speed, pinion speed, min step_bound, accepted). Found the Armijo-slack momentum deletion (NOTES s252);
# still shows single-step drum speed drops at tooth impacts, also with mu 0.
@isdefined(gear_generator) || include(joinpath(@__DIR__, "geargen.jl"))

function gear_probe(; N1 = 15, N2 = 30, m = 0.006, w = 0.015, dt = 1e-4, steps = 1500, T0 = 10.0, U = 3.0,
                    r_drum = 0.035, backlash = 3e-4, mu = 0.4, newton = 16)
    dev = Mantle.Device(); w2 = 1.3w
    b = ModelBuilder(; gravity = Vec3f(0)); a = m * (N1 + N2) / 2 + backlash
    c1 = Vec3(0.0, 0, 0); c2 = Vec3(a, 0, 0)
    p1 = add_body!(dev, b, Gears.extrude(c1, Gears.profile(N1, m), w); density = 700.0, young = 11e9, static = mu, kinetic = 0.8mu)
    p2 = add_body!(dev, b, Gears.extrude(c2, Gears.profile(N2, m; phase = pi / N2 + pi), w2); density = 700.0,
                   young = 11e9, static = mu, kinetic = 0.8mu)
    add_joint!(b, p1; position = c1, axis = Vec3(0.0, 0, 1), kind = :hinge)
    add_joint!(b, p2; position = c2, axis = Vec3(0.0, 0, 1), kind = :hinge)
    solver = BodySolver(dev, b; newton); state = AffineState(dev, b); PS.prime!(solver, state)
    ang(A) = atan(A[2, 1], A[1, 1]); th1 = 0.0; th2 = 0.0; wd = 0.0
    log = NTuple{5,Float64}[]
    for k in 1:steps
        v = max(wd, 0.0) * r_drum; T = T0 * max(1 - v / U, 0.0)^2
        set_load!(solver, p2; torque = Vec3f(0, 0, -T * r_drum))
        PS.step!(solver, state, dt)
        bnd = minimum(reinterpret(Float32, Array(solver.step_bound))); acc = Array(solver.accepted)[1]
        ms = body_motions(state, b)
        n1 = th1 + rem2pi(ang(ms[1].A) - th1, RoundNearest); n2 = th2 + rem2pi(ang(ms[2].A) - th2, RoundNearest)
        w1 = (n1 - th1) / dt; wd = -(n2 - th2) / dt; th1 = n1; th2 = n2
        push!(log, (k * dt, wd, w1, bnd, acc))
    end
    return log
end
