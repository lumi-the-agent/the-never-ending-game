# s211 (project gears): the cart's wooden spur gears as PrintSim affine bodies on hinge joints, meshing ONLY by contact.
# No ratio is typed in anywhere: the pinion gets a torque, the wheel a load, and the teeth push. The gate before any
# film: the speed ratio that comes out must equal the tooth ratio within 1 %.
# Tooth form: involute, pressure angle 20 deg, addendum m, dedendum 1.25 m (ISO 53 basic rack), radial flank below the
# base circle. Oak: 700 kg/m^3, E 11 GPa along the grain.
using PrintSim, Mantle, LinearAlgebra, GeometryBasics
import PrintSim as PS
@isdefined(body_motions) || include(joinpath(@__DIR__, "cartbody.jl"))

module Gears
using LinearAlgebra, GeometryBasics

involute(a) = tan(a) - a

"Closed CCW profile (2-D points) of an involute spur gear, `N` teeth, module `m`, tooth 1 centred on angle `phase`."
function profile(N, m; alpha = deg2rad(20), phase = 0.0, nf = 6)
    r = m * N / 2; rb = r * cos(alpha); ra = r + m; rf = r - 1.25m
    psi = pi / (2N)                                            # half tooth thickness at the pitch circle, as an angle
    half(ρ) = psi + involute(alpha) - involute(acos(min(1.0, rb / ρ)))
    ρs = range(max(rb, rf + 1e-6), ra; length = nf)
    pts = Point2d[]
    for k in 0:N-1
        φ = phase + 2pi * k / N
        rb > rf && push!(pts, Point2d(rf * cos(φ - half(rb)), rf * sin(φ - half(rb))))
        for ρ in ρs;          push!(pts, Point2d(ρ * cos(φ - half(ρ)), ρ * sin(φ - half(ρ)))); end
        for ρ in reverse(ρs); push!(pts, Point2d(ρ * cos(φ + half(ρ)), ρ * sin(φ + half(ρ)))); end
        rb > rf && push!(pts, Point2d(rf * cos(φ + half(rb)), rf * sin(φ + half(rb))))
        push!(pts, Point2d(rf * cos(φ + pi / N), rf * sin(φ + pi / N)))   # root between teeth
    end
    pts
end

"The profile extruded along z (centre `c`, thickness `w`, `nz` layers so the flanks carry vertices across), caps fanned."
function extrude(c, prof, w; nz = 4)
    n = length(prof)
    pts = Point3d[]
    for j in 0:nz, p in prof
        push!(pts, Point3d(c[1] + p[1], c[2] + p[2], c[3] - w / 2 + w * j / nz))
    end
    lo = length(pts) + 1; push!(pts, Point3d(c[1], c[2], c[3] - w / 2))
    hi = length(pts) + 1; push!(pts, Point3d(c[1], c[2], c[3] + w / 2))
    id(j, k) = j * n + k
    fcs = GLTriangleFace[]
    for j in 0:nz-1, k in 1:n
        k2 = k % n + 1
        push!(fcs, GLTriangleFace(id(j, k), id(j, k2), id(j + 1, k2)), GLTriangleFace(id(j, k), id(j + 1, k2), id(j + 1, k)))
    end
    for k in 1:n
        k2 = k % n + 1
        push!(fcs, GLTriangleFace(hi, id(nz, k), id(nz, k2)), GLTriangleFace(lo, id(0, k2), id(0, k)))
    end
    GeometryBasics.Mesh(pts, fcs)
end
end

"""
    gear_pair(; N1, N2, m, torque, load, seconds) -> NamedTuple

Pinion (N1 teeth) at the origin driven by `torque` (N m), wheel (N2) beside it loaded with `-load`; both on hinges to the
world about z. Returns the time series of both angles and the measured ratio over the second half.
"""
function gear_pair(; N1 = 10, N2 = 20, m = 0.006, w = 0.015, torque = 0.5, load = 0.6, seconds = 0.5, dt = 1e-3,
                   backlash = 3e-4, mu = 0.4, dev = Mantle.Device(), every = 0.005, w2 = 1.3w)
    b = ModelBuilder(; gravity = Vec3f(0))
    a = m * (N1 + N2) / 2 + backlash
    # s211: the wheel is wider than the pinion (w2): with equal widths the pinion's rim vertices lie IN the wheel's cap
    # plane, the gap sign there is ambiguous and the pair froze (base energy Inf at the first contact).
    c1 = Vec3(0.0, 0, 0); c2 = Vec3(a, 0, 0)
    p1 = add_body!(dev, b, Gears.extrude(c1, Gears.profile(N1, m), w); density = 700.0, young = 11e9, static = mu, kinetic = 0.8mu)
    # wheel: a tooth gap faces the pinion (angle pi) so the teeth interleave
    p2 = add_body!(dev, b, Gears.extrude(c2, Gears.profile(N2, m; phase = pi / N2 + pi), w2); density = 700.0, young = 11e9,
                   static = mu, kinetic = 0.8mu)
    add_joint!(b, p1; position = c1, axis = Vec3(0.0, 0, 1), kind = :hinge)
    add_joint!(b, p2; position = c2, axis = Vec3(0.0, 0, 1), kind = :hinge)
    solver = BodySolver(dev, b); state = AffineState(dev, b)
    PS.prime!(solver, state)
    set_load!(solver, p1; torque = Vec3f(0, 0, torque))
    set_load!(solver, p2; torque = Vec3f(0, 0, load))     # the wheel turns the other way (negative): + resists it
    ang(A) = atan(A[2, 1], A[1, 1])
    ts = Float64[]; th1 = Float64[]; th2 = Float64[]; poses = Vector{Tuple{Vector{Float64},Matrix{Float64}}}[]
    unwrap(prev, x) = isempty(prev) ? x : prev[end] + rem2pi(x - prev[end], RoundNearest)
    t = 0.0; next = 0.0; wall = time()
    while t < seconds - 1e-9
        if t >= next - 1e-9
            ms = body_motions(state, b)
            push!(ts, t); push!(th1, unwrap(th1, ang(ms[1].A))); push!(th2, unwrap(th2, ang(ms[2].A)))
            push!(poses, [(collect(ms[k].p), Matrix(ms[k].A)) for k in 1:2])
            next += every
        end
        PS.step!(solver, state, dt); t += dt
    end
    wall = time() - wall
    h = length(ts) ÷ 2
    ratio = (th1[end] - th1[h]) / -(th2[end] - th2[h])
    (; ts, th1, th2, poses, ratio, expected = N2 / N1, ms_per_step = 1000wall / round(seconds / dt), a, b, solver, state)
end
