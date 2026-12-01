# s249 (projects/kite.md, #1009): the kite flown from the jar cart itself. The cart is cartbody.jl's PrintSim body
# (oak frame, four oak wheels on hinge joints, three loose lead jars, Bekker/Wong-Reece sand under each rim); its rear
# axle blocks rest on two oak jack pads (static meshes, Coulomb contact through PrintSim's IPC), so the rear wheels hang
# clear of the sand. The kite line is wound on a hub on the rear-left wheel: its tension is a force at that hub AND a
# torque about the axle, so it spins the wheel through the drum motor (wired to the jars, as in physics/kite.jl) and
# pushes the whole cart. Whether the cart creeps, rocks or slides off its jack is nobody's threshold: it is the force
# balance of the line, the jack pads' friction and the front rims in the sand.
isdefined(Main, :build_cart) || include(joinpath(@__DIR__, "cartbody.jl"))
isdefined(Main, :kite_step!) || include(joinpath(@__DIR__, "kite.jl"))

const CJ_RH = 0.035          # m, hub radius the hemp is wound on
const CJ_LIFT = 0.02         # m the cart starts above the sand (its rear rims stay up on the pads)

"The jack's oak head: one pad under the deck boards' centre at the rear axle, clear of the rims (a `planks` tuple
(x0, x1, yc, zn, zf) for build_cart; its box spans zn .. zn + 0.02, y +- 0.06). s249: pads under the axle blocks
overlapped the rims (blocks end at y 0.147, rims start at 0.145) and the contact locked the wheel."
function cj_pads(; sink = -CJ_LIFT)
    cz = CB_R - sink; top = cz + 0.07 - 0.002          # 2 mm under the deck boards
    [(-CB_BASE / 2 - 0.05, -CB_BASE / 2 + 0.05, 0.0, top - 0.02, top - 0.02)]
end

"""
    run_cartjack(; seconds, dt, U, wdir, elev, L0, every) -> (; poses, log, cart)

The kite (point-mass V3, kite.jl) on a line from the rear-left hub of the jacked cart, wind U m/s at 10 m toward
`wdir`. Each step: kite force balance with the line (spring-damper, the drum held: the WHEEL is the drum), its tension
applied at the hub; the wheel's spin relative to the frame pays the line out and turns the drum motor (generator into
the jars, its reaction on the frame).
"""
function run_cartjack(; seconds = 3.0, dt = 1e-3, U = 7.0, wdir = pi / 2, elev = 30.0, L0 = 15.0, every = 0.02,
                      dev = Mantle.Device(), soil = WheelSand.SOILS[:dry_sand], mu_jack = 0.5, steer_pilot = true,
                      reaction = false)   # s249: the motor's reaction torque on the frame freezes PrintSim's hinge (see NOTES)
    sink = -CJ_LIFT
    cart = build_cart(dev; sink, planks = cj_pads(; sink), mu_plank = mu_jack)
    solver = BodySolver(dev, cart.b; tangential = 0.5); state = AffineState(dev, cart.b)
    PS.prime!(solver, state)
    P = KiteParams(); tab = kite_table()
    wv = KV3(cos(wdir), sin(wdir), 0); z0 = 0.0005; lz = log(10 / z0)
    wind = zz -> (U * log(max(zz + 0.3, 0.3) / z0) / lz) * wv
    s = kite_start(L0; elev, wdir); side = Ref(1)
    hw = cart.wheels[3]                                   # rear left: the drum wheel
    ms0 = body_motions(state, cart.b); hub0 = ms0[hw].p
    nb = length(cart.b.bodies)
    poses = [Tuple{Float64,Vector{Float64},Matrix{Float64}}[] for _ in 1:nb]
    rec = NamedTuple[]; kite = Tuple{Float64,Vector{Float64}}[]
    t = 0.0; next = 0.0; E = 0.0; hubprev = hub0
    Vb = P.njars * P.emf_jar
    frozen = Ref(NaN); stall = Ref(0); lastp = Ref(ms0[cart.frame].p)
    while t < seconds - 1e-9
        ms = body_motions(state, cart.b)
        hub = ms[hw].p
        s.p -= (hub - hubprev); hubprev = hub             # the kite's position is kept relative to the moving hub
        u = steer_pilot ? kite_pilot(s, wdir; side) : 0.0
        kite_step!(s, P, tab, wind, dt; steer = u, power = 1.0, brake = true)   # the wheel, not kite.jl, is the drum
        T = s.T; er = normalize(s.p)
        a = normalize(ms[hw].A * Vec3(0.0, 1, 0))
        wrel = dot(ms[hw].w - ms[cart.frame].w, a)        # + = paying out (sign of the line's torque below)
        tl = cross(a, er); sgn = dot(tl, Vec3(0.0, 0, 1)) >= 0 ? 1.0 : -1.0   # line leaves over the top of the hub
        Ig = (P.km * P.gear * wrel * sgn - Vb) / P.R      # motor current, generator sense (+ = charging)
        Ig = (s.L <= P.Lmin && wrel * sgn < 0) || (s.L >= P.Lmax && wrel * sgn > 0) ? 0.0 : Ig
        tq_line = sgn * T * CJ_RH * a
        tq_mot = -sgn * P.gear * P.km * Ig * a
        s.L = clamp(s.L + dt * CJ_RH * wrel * sgn, P.Lmin, P.Lmax)
        E += dt * Ig * Vb
        loads = [rim_load(soil, ms[w], (x, y) -> 0.0; dt) for w in cart.wheels]
        for (w, Ld) in zip(cart.wheels, loads)
            w == hw ? set_load!(solver, w; force = Vec3f(Ld.F + T * er), torque = Vec3f(Ld.T + tq_line + tq_mot)) :
                      set_load!(solver, w; force = Vec3f(Ld.F), torque = Vec3f(Ld.T))
        end
        set_load!(solver, cart.frame; force = Vec3f(0, 0, 0), torque = Vec3f(reaction ? -tq_mot : zero(tq_mot)))
        if t >= next - 1e-9
            for k in 1:nb
                push!(poses[k], (t, collect(ms[k].p), Matrix(ms[k].A)))
            end
            push!(kite, (t, collect(hub + s.p)))
            push!(rec, (; t, T, L = s.L, I = Ig, E, wrel, frame = ms[cart.frame].p, hub, z = [Ld.z for Ld in loads]))
            next += every
        end
        PS.step!(solver, state, dt); t += dt
        # s250: the s249 run froze every body at t 1.98 (PrintSim stopped advancing, the log then drained the jars
        # for 10 s). A real cart under a 500 N line never holds every coordinate bit-for-bit still: stop and say so.
        pf = body_motions(state, cart.b)[cart.frame].p
        stall[] = pf == lastp[] ? stall[] + 1 : 0; lastp[] = pf
        all(isfinite, pf) || (@warn "cartjack: PrintSim state went NaN" t T; frozen[] = t; break)   # s250 rerun: NaN at t 1.81, T 500 N
        if stall[] >= 20       # keep what ran (the lift is real) and say where it stopped, loudly
            @warn "cartjack: PrintSim stopped advancing (frame pose identical for 20 steps)" t T
            frozen[] = t; break
        end
    end
    (; poses, log = rec, kite, cart, frozen = frozen[])
end

"Worker entry (:run job): a run saved to data/cartjack_<tag>.jls (log + kite path + frame and hub-wheel poses)."
function cartjack_job(; seconds = 12.0, U = 9.0, tag = "s249")
    r = run_cartjack(; seconds, U, every = 0.02)
    out = joinpath(@__DIR__, "..", "data", "cartjack_$(tag).jls")
    serialize(out, (; log = [(; l.t, l.T, l.L, l.I, l.E, l.wrel, frame = Vector(l.frame), hub = Vector(l.hub), z = l.z) for l in r.log],
                     kite = r.kite, poses = r.poses, frame = r.poses[r.cart.frame], wheel = r.poses[r.cart.wheels[3]]))   # poses: every body (cartbody_still.jl)
    return (; file = out, last = r.log[end].frame, E = r.log[end].E, frozen = r.frozen)
end
