# s193 (project cartbody): the jar cart as ONE assembled body that PrintSim solves. An oak frame (rails, deck boards,
# axle blocks; the drum motor's mass lumped in), four oak wheels on hinge joints at the axle blocks, three lead jars
# standing loose on the deck (IPC contact, glass on oak). The wheels do NOT touch a rigid ground on the sand: each step
# every rim's sinkage under the sand surface gives the soil's push from WheelSand.arc (Bekker normal stress, Janosi
# shear for its slip, Wong-Reece), applied as that wheel's load (force at the hub + the soil's torque against turning).
# Where a plank lies, the plank is a static mesh and the rim rolls on it by contact; over the plank the rim stands
# above the sand, so the sand carries nothing there. Nothing about how the cart sits, tilts or lurches is set by hand.
using PrintSim, Mantle, LinearAlgebra, GeometryBasics
import PrintSim as PS
isdefined(Main, :WheelSand) || include(joinpath(@__DIR__, "wheelsand.jl"))

const CB_R = 0.10; const CB_BW = 0.03           # rims (steer.jl RW, BW)
const CB_TRACK = 0.32; const CB_BASE = 0.48     # wheels at y = +-0.16, axles at x = +-0.24
const CB_MWHEEL = 0.66                          # oak disc r 10 cm, 3 cm thick
const CB_MFRAME = 10.6 - 4 * 0.66               # steer.jl M_CART minus the wheels: frame, axles, drum motor
const CB_MJAR = 0.6 + 1.2 * 1.25 + 2 * 0.08 * 0.19 * 0.006 * 11300   # glass, acid, two lead plates (steer.jl M_JAR)

"A closed cylinder (end caps fanned) around `axis` through `c`, radius r, length w, n sides."
function cyl_mesh(c, axis, r, w; n = 64)
    a = normalize(Vec3{Float64}(axis))
    u = normalize(cross(a, abs(a[3]) < 0.9 ? Vec3(0.0, 0, 1) : Vec3(1.0, 0, 0))); v = cross(a, u)
    pts = Point3d[]
    for s in (-0.5, 0.5), k in 0:n-1
        θ = 2π * k / n
        push!(pts, Point3d(c + s * w * a + r * (cos(θ) * u + sin(θ) * v)))
    end
    push!(pts, Point3d(c - 0.5w * a)); push!(pts, Point3d(c + 0.5w * a))
    lo, hi = 2n + 1, 2n + 2
    fcs = GLTriangleFace[]
    for k in 1:n
        k2 = k % n + 1
        push!(fcs, GLTriangleFace(k, k2, n + k2), GLTriangleFace(k, n + k2, n + k))
        push!(fcs, GLTriangleFace(lo, k2, k), GLTriangleFace(hi, n + k, n + k2))
    end
    GeometryBasics.Mesh(pts, fcs)
end

const EYE3 = (Vec3(1.0, 0, 0), Vec3(0.0, 1, 0), Vec3(0.0, 0, 1))
"Box from its low corner `o` and size `s` (cartcord.jl ck_box), shifted by `c`."
cb_box(c, o, s) = box_mesh(c + Vec3(o...) + Vec3(s...) / 2, EYE3, Vec3(s...) / 2)

"""
    build_cart(dev; x, y, sink, planks, soil) -> (; b, frame, wheels, jars, hubs)

The cart with its axle-height middle at (x, y, CB_R - sink) over sand whose undisturbed surface is z = 0.
`planks`: (x0, x1, yc, z_near, z_far) planks along x, 12 cm wide, 2 cm thick, bottom from z_near at x0 to z_far at x1.
"""
function build_cart(dev; x = 0.0, y = 0.0, sink = 0.035, planks = [], mu_deck = 0.3, mu_plank = 0.6)
    b = ModelBuilder()
    plank_meshes = Int[]
    for (x0, x1, yc, zn, zf) in planks
        L = x1 - x0; tilt = atan(zf - zn, L)
        ax = (Vec3(cos(tilt), 0.0, sin(tilt)), Vec3(0.0, 1, 0), Vec3(-sin(tilt), 0.0, cos(tilt)))
        c = Vec3((x0 + x1) / 2, yc, (zn + zf) / 2) + 0.01 * ax[3]
        push!(plank_meshes, add_mesh!(b, box_mesh(c, ax, Vec3(L / 2 / cos(tilt), 0.06, 0.01)); static = mu_plank, kinetic = 0.8mu_plank))
    end
    c = Vec3(x, y, CB_R - sink)
    parts = NamedTuple[]
    for dy in (-0.125, 0.125)
        push!(parts, (; mesh = cb_box(c, (-0.33, dy - 0.02, 0.02), (0.66, 0.04, 0.05)), density = 700.0, static = mu_deck))   # side rails
        for ax in (-CB_BASE / 2, CB_BASE / 2)
            push!(parts, (; mesh = cb_box(c, (ax - 0.025, dy - 0.022, -0.012), (0.05, 0.044, 0.034)), density = 700.0, static = mu_deck))
        end
    end
    for xd in range(-0.33, 0.33 - 0.075; length = 8)
        push!(parts, (; mesh = cb_box(c, (xd, -0.15, 0.07), (0.075, 0.30, 0.016)), density = 700.0, static = mu_deck))   # deck boards
    end
    m0 = length(b.meshes)
    frame = add_body!(dev, b, parts; mass = CB_MFRAME)
    frame_meshes = collect(m0+1:length(b.meshes))
    wheels = Int[]; hubs = Vec3{Float64}[]
    for ax in (CB_BASE / 2, -CB_BASE / 2), sy in (1, -1)          # FL, FR, RL, RR
        h = c + Vec3(ax, sy * CB_TRACK / 2, 0.0)
        w = add_body!(dev, b, cyl_mesh(h, Vec3(0.0, 1, 0), CB_R, CB_BW); mass = CB_MWHEEL, static = mu_plank, kinetic = 0.8mu_plank)
        for fm in frame_meshes
            exclude_contacts!(b, b.bodies[w].mesh, fm)
        end
        add_joint!(b, w, frame; position = h, axis = Vec3(0.0, 1, 0), kind = :hinge)
        push!(wheels, w); push!(hubs, h)
    end
    jars = Int[]
    for xj in (-0.235, -0.105, 0.025)
        push!(jars, add_body!(dev, b, cyl_mesh(c + Vec3(xj, 0.0, 0.086 + 0.085), Vec3(0.0, 0, 1), 0.06, 0.17; n = 32);
                              mass = CB_MJAR, static = mu_deck, kinetic = 0.8mu_deck))
    end
    (; b, frame, wheels, jars, hubs, c)
end

"Pose and motion of every body: centre p, map A (x = p + A (X - X_rest)), velocity v, angular velocity w."
function body_motions(state, b)
    q = Array(state.q); qv = Array(state.v)
    pr(x) = Vec3{Float64}(x.hi) + Vec3{Float64}(x.lo)
    map(eachindex(b.bodies)) do k
        o = 4(k - 1); bd = b.bodies[k]
        A = hcat((pr(q[o + j]) / bd.scale for j in 2:4)...) * bd.axes'
        Ad = hcat((pr(qv[o + j]) / bd.scale for j in 2:4)...) * bd.axes'
        W = Ad / A
        (; p = pr(q[o + 1]), A, v = pr(qv[o + 1]), w = Vec3((W[3, 2] - W[2, 3]) / 2, (W[1, 3] - W[3, 1]) / 2, (W[2, 1] - W[1, 2]) / 2))
    end
end

"""
The soil's push on one rim: force at the hub and torque. `hsand(x, y)`: the sand surface. Steady Wong-Reece stresses
for the rim's sinkage and slip; the horizontal (rolling resistance, thrust, soil torque) parts fade in below `v0`
because a rim standing still in its own hollow has sand on both sides, not only ahead.
"""
function rim_load(s, m, hsand; dt = 1e-3, r = CB_R, bw = CB_BW, v0 = 0.02, cz = 150.0)
    a = normalize(m.A * Vec3(0.0, 1, 0))
    d = Vec3(0.0, 0, -1) + a[3] * a; d = normalize(d)
    rb = m.p + r * d                                            # lowest point of the rim
    z = hsand(rb[1], rb[2]) - rb[3]
    z <= 0 && return (; F = Vec3(0.0, 0, 0), T = Vec3(0.0, 0, 0), z, i = 0.0, W = 0.0, u = 0.0, vf = 0.0)
    f = normalize(cross(a, Vec3(0.0, 0, 1)))
    vf = dot(m.v, f); u = dot(m.w, a) * r; vl = dot(m.v, a)
    dir = abs(vf) + abs(u) < 1e-9 ? 1.0 : sign(vf + u)
    i = clamp((dir * u - dir * vf) / max(abs(u), abs(vf), v0), -1.0, 1.0)
    θ1 = acos(clamp(1 - min(z, r) / r, -1.0, 1.0))
    ar = WheelSand.arc(s, r, bw, θ1, i; nq = 60)
    fade = tanh(max(abs(vf), abs(u)) / v0)
    # The loads are explicit (held through the implicit step), so a shear that could more than undo the rim's slip
    # in one step chatters (s193: rear rims spun at -0.7 rad/s, flipping every step, and dug in to 7.4 cm). Like
    # Coulomb friction, the soil can stop the slip but not reverse it: cap the torque and the side force at half what
    # would bring the slip to zero in one step for the rim alone.
    Tc = 0.5 * CB_MWHEEL * r^2 / 2 * abs(u - vf) / r / dt
    Ts = clamp(fade * dir * ar.T, -Tc, Tc)
    Fc = 0.5 * CB_MWHEEL * abs(vl) / dt
    Fl = -sign(vl) * min((s.c * bw * r * θ1 + ar.W * tan(s.phi)) * tanh(abs(vl) / v0), Fc)
    F = ar.W * Vec3(0.0, 0, 1) + fade * dir * ar.DP * f + Fl * a - cz * m.v[3] * Vec3(0.0, 0, 1)
    T = -Ts * a + cross(rb - m.p, Fl * a)
    (; F, T, z, i, W = ar.W, u, vf)
end

"""
    run_cart(; seconds, dt, push, soil, planks, every) -> (; poses, log, cart)

Steps the cart; `push(t)` is the friends' push on the frame (N, along +x). `poses[k]` = (t, p, A) per body every
`every` s; `log` per record: (t, sinkage and load of each rim).
"""
function run_cart(; seconds = 1.0, dt = 1e-3, push = t -> 0.0, soil = WheelSand.SOILS[:dry_sand], planks = [],
                  hsand = (x, y) -> 0.0, every = 0.02, sink = 0.035, dev = Mantle.Device(), kw...)
    cart = build_cart(dev; sink, planks, kw...)
    solver = BodySolver(dev, cart.b); state = AffineState(dev, cart.b)
    PS.prime!(solver, state)
    nb = length(cart.b.bodies)
    poses = [Tuple{Float64,Vector{Float64},Matrix{Float64}}[] for _ in 1:nb]
    log = NamedTuple[]
    t = 0.0; next = 0.0
    while t < seconds - 1e-9
        ms = body_motions(state, cart.b)
        loads = [rim_load(soil, ms[w], hsand; dt) for w in cart.wheels]
        for (w, L) in zip(cart.wheels, loads)
            set_load!(solver, w; force = Vec3f(L.F), torque = Vec3f(L.T))
        end
        set_load!(solver, cart.frame; force = Vec3f(push(t), 0, 0))
        if t >= next - 1e-9
            for k in 1:nb
                push!(poses[k], (t, collect(ms[k].p), Matrix(ms[k].A)))
            end
            push!(log, (; t, z = [L.z for L in loads], W = [L.W for L in loads], i = [L.i for L in loads], u = [L.u for L in loads], vf = [L.vf for L in loads],
                        x = ms[cart.frame].p[1], jars = [ms[j].p for j in cart.jars]))
            next += every
        end
        PS.step!(solver, state, dt); t += dt
    end
    (; poses, log, cart, solver, state)
end
