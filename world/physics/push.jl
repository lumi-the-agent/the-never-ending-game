# s240 (project friendpush): can one friend push the jar cart? A bare PrintSim test.
# A pony-sized friend = torso + two hind legs (thigh + shin per leg), hips and knees are hinges along y with a
# torque-limited stepper each (PrintSim add_stepper!: a periodic magnetic potential, finite torque; past it the
# "muscle" slips behind its command instead of being prescribed). Its chest rests on the cart's back board
# (IPC contact); its hooves stand on a ground mesh with Coulomb friction (dry sand 0.45, oak plank 0.6).
# The cart is one affine box with the jar cart's mass (23.1 kg, shove.jl SH_M) on low-friction runners
# (rolling stand-in: kinetic mu 0.02, NOT the jointed wheels of cartbody.jl yet).
# The slope (15%) is the downhill component of gravity applied as a load on every body (ground stays flat);
# the normal-force reduction (cos 8.5 deg = 0.989) is ignored: 1%.
# Measure: cart displacement and the friend's hoof slip vs hip/knee torque and mu. Expect: on sand the hooves
# slide before the legs stall; on a plank the legs stall first.
# the run worker is shared: seat_solve.jl Pkg.activates tools/magnet2d in it, so later jobs lose the game env (s240)
import Pkg
let root = normpath(joinpath(@__DIR__, "..", ".."))
    dirname(Base.active_project()) == rstrip(root, '/') || Pkg.activate(root)
end
using PrintSim, Mantle, LinearAlgebra, GeometryBasics
import PrintSim as PS
isdefined(Main, :sampled_box) || include(joinpath(@__DIR__, "cartbody.jl"))

const PU_G = 9.81
pu_box(lo, hi) = sampled_box(Vec3{Float64}(lo...), Vec3{Float64}(hi...))

"""
    build_push(dev; mu = 0.45, m_friend = 60.0, hip = 80.0, knee = 60.0) -> (; b, cart, torso, legs, motors)

Cart box x in [0, 0.7]; the friend stands behind it (x < 0), chest at the back board, legs angled back.
"""
function build_push(dev; mu = 0.45, m_friend = 60.0, hip = 80.0, knee = 60.0, m_cart = 23.1, fix_torso = false, ground_z = 0.0)
    b = ModelBuilder()
    ground = add_mesh!(b, pu_box((-3.0, -1.0, ground_z - 0.1), (3.0, 1.0, ground_z)); static = mu, kinetic = 0.8mu)
    cart = add_body!(dev, b, pu_box((0.0, -0.2, 0.002), (0.7, 0.2, 0.35)); mass = m_cart, static = 0.02, kinetic = 0.02)
    # torso: 0.6 m long, its front end touching the back board at x = 0, at hip height 0.55 m
    torso = add_body!(dev, b, pu_box((-0.62, -0.12, 0.50), (-0.005, 0.12, 0.72)); mass = 0.7m_friend, static = 0.5, kinetic = 0.4, fixed = fix_torso)
    legs = NamedTuple[]; motors = Int[]
    for y in (-0.08, 0.08)
        hipp = Vec3(-0.55, y, 0.52)
        knp = Vec3(-0.75, y, 0.28)          # thigh slants back and down
        foot = Vec3(-0.70, y, 0.01)          # shin comes forward to the hoof
        thigh = add_body!(dev, b, pu_box((-0.77, y - 0.03, 0.27), (-0.53, y + 0.03, 0.53)); mass = 0.1m_friend, static = 0.5, kinetic = 0.4)
        shin = add_body!(dev, b, pu_box((-0.78, y - 0.025, 0.004), (-0.66, y + 0.025, 0.29)); mass = 0.05m_friend, static = mu, kinetic = 0.8mu)
        for (p, q) in ((thigh, torso), (shin, thigh))
            exclude_contacts!(b, b.bodies[p].mesh, b.bodies[q].mesh)
        end
        add_joint!(b, thigh, torso; position = hipp, axis = Vec3(0.0, 1, 0), kind = :hinge)
        add_joint!(b, shin, thigh; position = knp, axis = Vec3(0.0, 1, 0), kind = :hinge)
        push!(motors, add_stepper!(b, thigh, torso; axis = Vec3(0.0, 1, 0), torque = hip))
        push!(motors, add_stepper!(b, shin, thigh; axis = Vec3(0.0, 1, 0), torque = knee))
        push!(legs, (; thigh, shin, hip = hipp, knee = knp, foot))
    end
    masses = Dict(cart => m_cart, torso => 0.7m_friend)
    for l in legs
        masses[l.thigh] = 0.1m_friend; masses[l.shin] = 0.05m_friend
    end
    (; b, ground, cart, torso, legs, motors, masses)
end

"""
    push_test(; seconds = 2.0, dt = 1e-3, slope = 0.15, mu = 0.45, hip = 80.0, knee = 60.0, rpm = 6.0, push = true)

The friend straightens its legs (hips swing the thighs back, knees open) at `rpm`; returns the cart's travel, the
torso's travel and each hoof's slide, sampled every 0.05 s.
"""
function push_test(; seconds = 2.0, dt = 1e-3, slope = 0.15, mu = 0.45, hip = 80.0, knee = 60.0, rpm = 6.0, push = true,
                   m_friend = 60.0, hip_steps = 400, knee_steps = 400, dev = Mantle.Device())  # s242: knee +400 opens it (job -538); -400 folds
    P = build_push(dev; mu, hip, knee, m_friend)
    solver = BodySolver(dev, P.b); state = AffineState(dev, P.b)
    PS.prime!(solver, state)
    th = atan(slope)
    for (k, m) in P.masses               # downhill pull along -x on every body
        set_load!(solver, k; force = Vec3f(-m * PU_G * sin(th), 0, 0))
    end
    # s242: a PrintSim stepper is energised only while it has steps left (motors.jl: on = remaining > 0); with no
    # command its holding torque is ZERO, which is why every 'hold still' run folded whatever hip/knee torque was set.
    # Holding = energised at standstill: a command at rpm 0 keeps one step pending forever, the coils on, the rotor in its well.
    for (i, m) in enumerate(P.motors)  # hips (odd) swing the thigh back (+y rotation tips it back), knees open
        push ? command!(solver, m; rpm, steps = isodd(i) ? hip_steps : knee_steps) : command!(solver, m; rpm = 0.0, steps = 1)
    end
    ms0 = body_motions(state, P.b)
    log = NamedTuple[]; t = 0.0; next = 0.0
    while t < seconds - 1e-9
        if t >= next - 1e-9
            ms = body_motions(state, P.b)
            push!(log, (; t, cart = ms[P.cart].p[1] - ms0[P.cart].p[1], torso = ms[P.torso].p[1] - ms0[P.torso].p[1],
                        hooves = [ms[l.shin].p[1] - ms0[l.shin].p[1] for l in P.legs], torso_z = ms[P.torso].p[3]))
            next += 0.05
        end
        PS.step!(solver, state, dt); t += dt
    end
    (; log, P)
end

"Worker entry (:run job): the log only (no GPU objects), as plain named tuples."
push_run(; kw...) = (r = push_test(; kw...); (; log = r.log, kw = Dict(kw)))

"Which way does each command turn its joint? Torso held fixed, one motor at a time, `steps` at `rpm` for `seconds`: shin centre travel (x, z)."
function motor_signs(; steps = 200, rpm = 6.0, seconds = 0.3, dt = 1e-3, ground_z = 0.0, dev = Mantle.Device())
    map(1:2) do which      # 1: left hip, 2: left knee
        P = build_push(dev; fix_torso = true, ground_z)
        solver = BodySolver(dev, P.b); state = AffineState(dev, P.b); PS.prime!(solver, state)
        foreach(m -> command!(solver, m; rpm = 0.0, steps = 1), P.motors)   # s242: all energised, holding
        command!(solver, P.motors[which]; rpm, steps)
        s0 = body_motions(state, P.b)[P.legs[1].shin].p
        t = 0.0
        while t < seconds - 1e-9
            PS.step!(solver, state, dt); t += dt
        end
        d = body_motions(state, P.b)[P.legs[1].shin].p - s0
        (; motor = which == 1 ? :hip : :knee, steps, dx_cm = 100d[1], dz_cm = 100d[3])
    end
end

"Worker entry: motor_signs with the ground dropped `ground_z` (hooves hang free), both signs of each motor."
signs_run(; ground_z = -0.1, steps = 200) = (; plus = motor_signs(; ground_z, steps), minus = motor_signs(; ground_z, steps = -steps))
