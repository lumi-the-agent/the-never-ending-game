# s236: Hill run, take the wheel. A small oak cart with the three open lead jars of the big goal, their acid ONE live
# Maelstrom FLIP grid (physics/slosh.jl cart_jars, 3 jars 11.4 ms/step). In Jump in: E by the cart climbs aboard,
# W = the switch (the jars drive the motor), S = the brake, A/D steer, Space hops off.
# Every frame the cart's real acceleration along its heading plus the slope (a + g sin(pitch)) and the turn's
# v^2 curvature are the jar frame's acceleration (JarAccel): the acid feels minus that and sloshes by itself.
# The jars feed the motor: a Plante cell's plate is many strips in parallel, a dry strip carries nothing, so a jar's
# internal resistance is R_wet / (wet fraction of its plate) (plates_wet, from the solved level set). Brake hard and
# the acid runs forward off the plates, the jars' resistance rises, the current and the pull sag: drive smooth.
using GeometryBasics, Makie, LinearAlgebra
const NG = NeverendingGame
(isdefined(Main, :cart_jars) && hasmethod(Main.surface_height, Tuple{Any}, (:φ,))) ||
    Base.include(Main, joinpath(@__DIR__, "..", "physics", "slosh.jl"))     # s236: surface_height/plates_wet take φ
isdefined(Main, :HILLRUN) || Core.eval(Main, :(const HILLRUN = Dict{Symbol,Any}()))
const HR = Main.HILLRUN

struct HillRun <: System end

const HR_AT = (8.50f0, -13.50f0)    # s236: at the foot of a 15% sand slope, 8 m clear ahead (first spot ran into a chime post)
const HR_YAW0 = 1.5f0
const HR_R = 0.09f0; const HR_H = 0.16f0; const HR_WALL = 0.25f0; const HR_DX = 0.006f0; const HR_PITCH = 0.21f0
const HR_DT = 1 / 30
const HR_SUB = 2
# the cart: shove.jl's jar cart (23.1 kg with its jars) + Lumi aboard (~4 kg), oak rims on sand
const HR_M = 27.0; const HR_G = 9.81
const HR_CRR = 0.06                 # oak rim 3 cm wide in firm damp sand (WheelSand dry sand ~0.1, plank 0.004)
const HR_RW = 0.10; const HR_BASE = 0.48; const HR_TRACK = 0.32
# electrics: three Plante jars in series, the drum motor through a 10:1 belt
const HR_EMF = 2.05                 # V per lead-acid cell
const HR_RJ = 0.04                  # ohm, one jar's internal resistance with its whole plate wet (0.03 m2 pair)
const HR_KM = 0.08                  # V s/rad = N m/A, the drum motor's constant
const HR_RA = 0.35                  # ohm, armature + brushes
# s238: the gear is a choice. Lumi carved three oak pinions for the motor shaft; they mesh a 120-tooth spur on the
# rear axle, so the ratio is 120/N (kinematics of meshed teeth; the contact-solved mesh is still projects/gears.md).
const HR_SPUR = 120
const HR_PINIONS = (8, 12, 16)
hr_gear() = HR_SPUR / get(HR, :pinion, 8)
const HR_MOD = 0.0013                     # m, module: the spur 15.6 cm across, inside the 20 cm wheel
const HR_GY = -0.255f0                    # gear plane, outboard of the camera-side rear wheel
hr_gc(N) = Point3f(-0.24f0, HR_GY, Float32(HR_RW + HR_MOD * (HR_SPUR + N) / 2))   # pinion centre: motor slid on its slot
# involute spur profile + extrusion (copied from physics/gears.jl, s211, so the plugin needs no PrintSim)
module HRGears
using GeometryBasics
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
hr_gearmesh(N; phase = 0.0) = (m = HRGears.extrude((0.0, 0.0, 0.0), HRGears.profile(N, HR_MOD; phase), 0.012; nz = 1);
    GeometryBasics.Mesh(Point3f.(GeometryBasics.coordinates(m)), GeometryBasics.faces(m)))
# copper heats: R = R20 (1 + 0.00393 (T - 20)). Armature ~0.45 kg copper (c 385 J/kg K), field coil ~0.6 kg;
# both shed heat to air at ~0.6 W/K (still air, a palm-sized wound surface). A stalled motor warms ~0.5 K/s.
const HR_ALPHA = 0.00393; const HR_CA = 0.45 * 385; const HR_CF = 0.6 * 385; const HR_HA = 0.6
hr_Ra() = HR_RA * (1 + HR_ALPHA * (get(HR, :Ta, 26.0) - 20))
hr_Rf() = HR_RF * (1 + HR_ALPHA * (get(HR, :Tf, 26.0) - 20))
const HR_BRAKE = 0.45               # oak block on the rims: mu 0.45 of the rear wheels' share of the weight
const HR_NT = 48; const HR_NR = 10

hr_ring(c, r, z) = [Point3f(c[1] + r * cos(t), c[2] + r * sin(t), c[3] + z) for t in range(0f0, 2f0 * pi; length = HR_NT + 1)[1:HR_NT]]
function hr_lathe(rows)
    n = length(rows[1]); pts = Point3f[]; fs = GLTriangleFace[]
    for k in 1:length(rows)-1
        o = length(pts); append!(pts, rows[k]); append!(pts, rows[k+1])
        for j in 1:n
            j2 = j % n + 1
            push!(fs, GLTriangleFace(o + j, o + j2, o + n + j2)); push!(fs, GLTriangleFace(o + j, o + n + j2, o + n + j))
        end
    end
    return GeometryBasics.Mesh(pts, fs)
end
function hr_cat(ms)
    pts = Point3f[]; fs = GLTriangleFace[]
    for m in ms
        o = length(pts); append!(pts, coordinates(m))
        append!(fs, [GLTriangleFace(f[1] + o, f[2] + o, f[3] + o) for f in faces(m)])
    end
    return GeometryBasics.Mesh(pts, fs)
end
hr_box(lo, sz) = GeometryBasics.mesh(Rect3f(Point3f(lo...), Vec3f(sz...)))

const HR_DECK = 0.16f0              # deck top above the ground (wheel radius 10 cm + axle blocks)
jar_c(k) = Point3f((k - 2) * HR_PITCH, 0f0, HR_DECK)

"The acid in all three jars, in the cart's frame: per jar the floor, the side up to the solved surface, the surface."
function hr_acid_mesh(s; φ = Array(s.φ))
    sh = Main.surface_height(s; φ); g = s.grid
    ms = GeometryBasics.Mesh[]
    θs = range(0f0, 2f0 * pi; length = HR_NT + 1)[1:HR_NT]
    for k in 1:3
        xc = (k - 2) * HR_PITCH; base = jar_c(k)
        function hz(x, y)   # bilinear in the solved columns, kept well inside the wall
            r = hypot(x, y); rin = HR_R - 1.5f0 * HR_DX
            r > rin && (x *= rin / r; y *= rin / r)
            fi = (x + xc - sh.lo[1]) / sh.dx + 0.5f0; fj = (y - sh.lo[2]) / sh.dx + 0.5f0
            nx, ny = size(sh.h)
            i0 = clamp(floor(Int, fi), 1, nx - 1); j0 = clamp(floor(Int, fj), 1, ny - 1)
            tx = clamp(fi - i0, 0f0, 1f0); ty = clamp(fj - j0, 0f0, 1f0)
            acc = 0f0; ws = 0f0
            for (ii, jj, ww) in ((i0, j0, (1 - tx) * (1 - ty)), (i0 + 1, j0, tx * (1 - ty)), (i0, j0 + 1, (1 - tx) * ty), (i0 + 1, j0 + 1, tx * ty))
                h = sh.h[ii, jj]; isnan(h) && continue
                acc += ww * h; ws += ww
            end
            return ws < 1f-3 ? HR_H * 0.9f0 : acc / ws
        end
        get!(() -> fill(HR_H, 3), HR, :lvl)[k] = hz(0f0, 0f0)   # where the bubbles burst
        Ra = HR_R - 0.0005f0
        top = [[Point3f(base[1] + r * cos(t), base[2] + r * sin(t), base[3] + hz(r * cos(t), r * sin(t))) for t in θs]
               for r in (Ra * (1 - (i - 1) / HR_NR) for i in 1:HR_NR+1)]
        push!(ms, hr_lathe([hr_ring(base, 0f0, 0.0005f0), hr_ring(base, Ra, 0.0005f0)]))
        push!(ms, hr_lathe([hr_ring(base, Ra, 0.0005f0), top[1]]))
        push!(ms, hr_lathe(top))
    end
    return hr_cat(ms)
end

"""What the cart can run into: the world boxes of the things standing within 8 m (not the cart, not the ground or
the grass, nothing under 5 cm tall). Coarse: a bush is its box. Rebuilt when the cart has driven 4 m (s236)."""
function hr_solids!(game)
    P = HR[:st].P; is = game.world.island; boxes = Tuple{Point3f,Point3f}[]
    for p in Makie.collect_atomic_plots(game.stage.scene)
        nm = haskey(p.attributes, :name) ? string(p.attributes[:name][]) : ""
        startswith(nm, "hillrun_") && continue
        Makie.to_value(get(p.attributes, :visible, true)) || continue
        bb = Makie.boundingbox(p); lo = minimum(bb); hi = maximum(bb)
        all(isfinite, lo) && all(isfinite, hi) || continue
        maximum(hi - lo) < 5 || continue
        c = (lo + hi) / 2
        hypot(c[1] - P[1], c[2] - P[2]) < 8 || continue
        hi[3] - NG.terrain_height(is, c[1], c[2]) > 0.05f0 || continue
        # a creature is no wall (s237: Lumi's own box, left where it boarded, stopped the cart backing down the hill)
        any(cr -> lo[1] - 0.05f0 <= cr.pos[1] <= hi[1] + 0.05f0 && lo[2] - 0.05f0 <= cr.pos[2] <= hi[2] + 0.05f0 &&
                  maximum(hi - lo) < 1.5f0, game.world.creatures) && continue
        push!(boxes, (Point3f(lo), Point3f(hi)))
    end
    HR[:boxes] = boxes; HR[:built_at] = P
    return length(boxes)
end

"Free distance (m) from the cart's nose along its heading (dir = +1 forward, -1 back): rays at rim, deck and jar height."
function hr_clear(st, z, dir)
    f = Vec3f(cos(st.yaw), sin(st.yaw), 0) * Float32(dir); n = Vec3f(-sin(st.yaw), cos(st.yaw), 0)
    best = Inf32
    for y in (-0.17f0, 0f0, 0.17f0), hz in (0.06f0, 0.18f0, 0.34f0)
        o = Point3f(st.P[1], st.P[2], z + hz) + y * n
        for (lo, hi) in get(HR, :boxes, ())
            t0 = -Inf32; t1 = Inf32
            for k in 1:3          # slab test
                if abs(f[k]) < 1f-6
                    (o[k] < lo[k] || o[k] > hi[k]) && (t0 = Inf32; break)
                else
                    a = (lo[k] - o[k]) / f[k]; b = (hi[k] - o[k]) / f[k]
                    t0 = max(t0, min(a, b)); t1 = min(t1, max(a, b))
                end
            end
            0f0 <= t0 <= t1 && t0 < best && (best = t0)     # a box the ray starts inside (the cart in a bush's box) is no wall
        end
    end
    return best - 0.34f0      # the cart's nose is 34 cm ahead of its middle
end

"The terrain under the cart: ground height at its middle and the pitch (nose up > 0) along its heading."
function hr_ground(is, P, yaw)
    f = (cos(yaw), sin(yaw))
    hb = NG.terrain_height(is, P[1] - HR_BASE / 2 * f[1], P[2] - HR_BASE / 2 * f[2])
    hf = NG.terrain_height(is, P[1] + HR_BASE / 2 * f[1], P[2] + HR_BASE / 2 * f[2])
    return Float32((hb + hf) / 2), Float32(atan(hf - hb, HR_BASE))
end

function hr_place!(game, st)
    z, pitch = hr_ground(game.world.island, st.P, st.yaw)
    q = Makie.qrotation(Vec3f(0, 0, 1), Float32(st.yaw)) * Makie.qrotation(Vec3f(0, 1, 0), -pitch)
    for p in HR[:plots]
        Makie.translate!(p, Vec3f(st.P[1], st.P[2], z)); Makie.rotate!(p, q)
    end
    # the wheels turn about their axle (the cart's y) by the distance over the radius
    qw = Makie.qrotation(Vec3f(0, 1, 0), Float32(st.d / HR_RW)) * Makie.qrotation(Vec3f(1, 0, 0), Float32(pi / 2))
    for p in HR[:wheels]; Makie.update!(p; rotation = fill(qw, 4)); end
    if haskey(HR, :spur)                       # the spur turns with the axle, the pinion the other way, 120/N as fast
        Makie.update!(HR[:spur]; rotation = [qw])
        N = get(HR, :pinion, 8); q0 = Makie.qrotation(Vec3f(1, 0, 0), Float32(pi / 2))
        qp = Makie.qrotation(Vec3f(0, 1, 0), Float32(-st.d / HR_RW * HR_SPUR / N)) * q0
        for (i, n) in enumerate(HR_PINIONS)
            HR[:pins][i].visible[] = n == N; HR[:mots][i].visible[] = n == N
            n == N && Makie.update!(HR[:pins][i]; rotation = [qp])
        end
    end
    return z, pitch
end

function NG.start!(::HillRun, game)
    sc = game.stage.scene
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "hillrun_") && delete!(sc, p)
    end
    oak = NG.Hikari.Plastic(; color = (0.55, 0.40, 0.25), roughness = 0.6f0)
    D = HR_DECK
    frame = hr_cat([hr_box((-0.34, -0.17, D - 0.03), (0.68, 0.34, 0.03)),           # oak deck boards
                    hr_box((-0.34, -0.17, D), (0.68, 0.02, 0.05)), hr_box((-0.34, 0.15, D), (0.68, 0.02, 0.05)),   # side rails
                    hr_box((-0.27, -0.19, 0.08), (0.06, 0.38, 0.05)), hr_box((0.21, -0.19, 0.08), (0.06, 0.38, 0.05))])  # axle blocks
    fp = mesh!(sc, frame; color = RGBf(0.55, 0.40, 0.25), material = oak, name = :hillrun_frame)
    Ro, Ri, Tb = HR_R + 0.0045f0, HR_R + 0.0005f0, 0.007f0
    glass = hr_cat([hr_cat([hr_lathe([hr_ring(b, 0f0, -Tb), hr_ring(b, Ro, -Tb)]), hr_lathe([hr_ring(b, Ro, -Tb), hr_ring(b, Ro, HR_WALL)]),
                            hr_lathe([hr_ring(b, Ro, HR_WALL), hr_ring(b, Ri, HR_WALL)]), hr_lathe([hr_ring(b, Ri, HR_WALL), hr_ring(b, Ri, 0f0)]),
                            hr_lathe([hr_ring(b, Ri, 0f0), hr_ring(b, 0f0, 0f0)])]) for b in (jar_c(1) + Point3f(0, 0, Tb), jar_c(2) + Point3f(0, 0, Tb), jar_c(3) + Point3f(0, 0, Tb))])
    gp = mesh!(sc, glass; color = RGBAf(0.85, 0.95, 0.92, 0.25), transparency = true,
               material = NG.Hikari.Glass(; ior = 1.5), name = :hillrun_glass)
    # each jar's lead plate across it (y = 0, |x| < 6 cm in the jar), as plate_wet measures it, lug up out of the acid
    plates = hr_cat([hr_cat([hr_box((jar_c(k)[1] - 0.06, -0.003, D + Tb + 0.006), (0.12, 0.006, 0.205)),
                             hr_box((jar_c(k)[1] + 0.035, -0.003, D + Tb + 0.21), (0.018, 0.006, 0.07))]) for k in 1:3])
    pp = mesh!(sc, plates; color = RGBf(0.6, 0.6, 0.63), name = :hillrun_plates,
               material = NG.Hikari.Metallic(; base_color = (0.80, 0.81, 0.84), roughness = 0.35f0))
    # spoked oak wheels with a shrunk-on iron tyre (axis z in the marker, 3 cm wide): hub, six spokes, felloe; tyre apart
    O = Point3f(0, 0, 0)
    band(r1, r2, z1, z2) = hr_lathe([hr_ring(O, r1, z1), hr_ring(O, r2, z1), hr_ring(O, r2, z2), hr_ring(O, r1, z2), hr_ring(O, r1, z1)])
    spoke(t) = begin
        c, sn = cos(t), sin(t); u = Vec3f(c, sn, 0); v = Vec3f(-sn, c, 0); hw = 0.007f0
        pts = Point3f[]
        for (r, a) in ((0.018f0, -1), (0.018f0, 1), (0.082f0, 1), (0.082f0, -1)), zz in (0.009f0, 0.021f0)
            push!(pts, Point3f(r * u + a * hw * v + Vec3f(0, 0, zz)))
        end
        # 8 corners: (r, side, z) -> a box
        fs = GLTriangleFace[(1,3,5),(1,5,7),(2,8,6),(2,6,4),(1,2,4),(1,4,3),(5,6,8),(5,8,7),(3,4,6),(3,6,5),(7,8,2),(7,2,1)]
        GeometryBasics.Mesh(pts, fs)
    end
    wood = hr_cat(vcat([band(0.0f0, 0.02f0, 0.0f0, 0.03f0), band(0.078f0, 0.094f0, 0.004f0, 0.026f0)], [spoke(k * pi / 3) for k in 0:5]))
    tyre = band(0.094f0, HR_RW, 0.002f0, 0.028f0)
    # four wheels: turned onto the axle (y) and copied to the corners, each drawn as one meshscatter
    wpos = [Point3f(x, y, HR_RW) for x in (-0.24f0, 0.24f0) for y in (-0.21f0, 0.18f0)]
    q0 = Makie.qrotation(Vec3f(1, 0, 0), Float32(pi / 2))
    wp = meshscatter!(sc, wpos; marker = wood, markersize = 1f0, rotation = q0, color = RGBf(0.45, 0.32, 0.2), material = oak,
                      name = :hillrun_wheels)
    tp = meshscatter!(sc, wpos; marker = tyre, markersize = 1f0, rotation = q0, color = RGBf(0.28, 0.27, 0.26), name = :hillrun_tyres,
                      material = NG.Hikari.Metallic(; base_color = (0.42, 0.40, 0.38), roughness = 0.45f0))
    s = hr_fill()
    ap = mesh!(sc, hr_acid_mesh(s); color = RGBAf(0.70, 0.88, 0.80, 0.6), transparency = true,
               material = NG.Hikari.Glass(; color = (0.80, 0.95, 0.88), ior = 1.36), name = :hillrun_acid)
    HR[:bub] = Point3f[]
    bp = meshscatter!(sc, [Point3f(0, 0, -10)]; markersize = Float32(HR_RB), color = RGBAf(0.95, 1.0, 0.97, 0.7),
                      transparency = true, material = NG.Hikari.Glass(; ior = 1.33), name = :hillrun_gas)
    HR[:bubp] = bp
    # s238 the drivetrain you can see: oak spur on the rear axle, the chosen pinion meshing on top, the iron motor behind it
    spur = meshscatter!(sc, [Point3f(-0.24f0, HR_GY, HR_RW)]; marker = hr_gearmesh(HR_SPUR), markersize = 1f0, rotation = q0,
                        color = RGBf(0.50, 0.36, 0.22), material = oak, name = :hillrun_spur)
    pins = Any[]; mots = Any[]
    for N in HR_PINIONS
        push!(pins, meshscatter!(sc, [hr_gc(N)]; marker = hr_gearmesh(N; phase = -pi / 2 + pi / N), markersize = 1f0, rotation = q0,
                                 color = RGBf(0.58, 0.42, 0.26), material = oak, name = Symbol("hillrun_pinion", N), visible = N == get(HR, :pinion, 8)))
        push!(mots, meshscatter!(sc, [hr_gc(N)]; marker = GeometryBasics.mesh(Cylinder(Point3f(0, 0, 0.012), Point3f(0, 0, 0.09), 0.034f0)),
                                 markersize = 1f0, rotation = q0, color = RGBf(0.30, 0.29, 0.28), name = Symbol("hillrun_motor", N),
                                 material = NG.Hikari.Metallic(; base_color = (0.45, 0.44, 0.43), roughness = 0.5f0), visible = N == get(HR, :pinion, 8)))
    end
    HR[:spur] = spur; HR[:pins] = pins; HR[:mots] = mots
    HR[:plots] = Any[fp, gp, pp, ap, wp, tp, bp, spur, pins..., mots...]; HR[:wheels] = [wp, tp]; HR[:acid] = ap; HR[:sim] = s
    HR[:st] = (P = Point2f(HR_AT...), yaw = HR_YAW0, v = 0.0, d = 0.0)
    isdefined(Main, :LOCAL_CAMS) || Core.eval(Main, :(const LOCAL_CAMS = Dict{String,Any}()))
    (Main.LOCAL_CAMS["hillrun"] = g -> haskey(HR, :view) ? (HR[:view][1], HR[:view][2], :claim) : nothing)
    hr_solids!(game)
    HR[:quiet] = 0; HR[:aboard] = false; HR[:pinion] = 8; HR[:wet] = [1.0, 1.0, 1.0]; HR[:I] = 0.0; HR[:prev_v] = 0.0
    hr_place!(game, HR[:st])
    return
end

"Three jars filled to 16 cm and settled (FLIP's one-time settle). A crash can throw the acid out over the rims for good."
function hr_fill()
    s = Main.cart_jars(; jars = 3, pitch = HR_PITCH, radius = HR_R, depth = HR_H, dx = HR_DX, stir = Main.JarAccel(0f0, 0f0))
    for _ in 1:90; Main.Maelstrom.step!(s, HR_DT / 2); end
    return s
end
"Fill the jars afresh (tests, films; a player's refill at the bench is still to come)."
hr_refill!() = (HR[:sim] = hr_fill(); HR[:wet] = [1.0, 1.0, 1.0]; HR[:quiet] = 0; HR[:acid][1][] = hr_acid_mesh(HR[:sim]); nothing)

"E by the cart (or on it) is the cart's, not a wave (greetings.jl flower_e asks)."
uses_e(w, me) = haskey(HR, :st) && (HR[:aboard] || hypot(me.pos[1] - HR[:st].P[1], me.pos[2] - HR[:st].P[2]) < 1.5)

# ── the motor's own field (s237) ─────────────────────────────────────────────
# The field coil sits across the jars (shunt wound): field current V/R_f, flux from a magnetic circuit of iron
# pole pieces and an air gap, wrought iron by Frohlich's B = H/(a + bH) (initial mu_r 1500, saturating at 1.6 T).
# The armature constant k = C * flux, C fixed once so that full-field at 6.15 V gives the drum motor's measured
# 0.08 V s/rad. So nothing says 'flat jars, soft brake': a lower jar voltage is a weaker field and a weaker brake.
const HR_NF = 600; const HR_RF = 24.0                     # field: 600 turns, 24 ohm
const HR_LFE = 0.20; const HR_GAP = 0.6e-3; const HR_AP = 10e-4   # iron path m, air gap m (both poles), pole area m2
const HR_MU0 = 4pi * 1e-7
const HR_FA = 1 / (HR_MU0 * 1500); const HR_FB = 1 / 1.6
const HR_CAP = 0.25                                       # Ah each jar (Plante's hourly swaps, plante.md)
"Flux density in the gap for the field's ampere-turns: NI = H_fe(B) l_fe + B g / mu0, solved by bisection."
function hr_gapB(NI)
    lo, hi = 0.0, 1 / HR_FB - 1e-6
    for _ in 1:40
        B = (lo + hi) / 2
        HR_FA * B / (1 - HR_FB * B) * HR_LFE + B * HR_GAP / HR_MU0 > NI ? (hi = B) : (lo = B)
    end
    return (lo + hi) / 2
end
const HR_C = HR_KM / (hr_gapB(HR_NF * 6.15 / HR_RF) * HR_AP)
"Open-circuit volts of one lead cell at state of charge soc (acid strength follows the charge)."
hr_ocv(soc) = 1.95 + 0.17 * soc
"""Share of a charging current that only splits water. Plante plates have only a thin formed skin of lead dioxide, so
they stop taking charge early: none below 60%, all of it full."""
hr_gassing(soc) = clamp((soc - 0.6) / 0.4, 0.0, 1.0)^2
const HR_RB = 0.0006                                      # m, a gas bubble leaving the plate
"Rise speed of a gas bubble of radius r in the acid: buoyancy against Schiller-Naumann drag, by fixed point."
function hr_rise(r; ρ = 1200.0, μ = 1.6e-3)
    u = 0.05
    for _ in 1:20
        Re = max(ρ * u * 2r / μ, 1e-6); Cd = 24 / Re * (1 + 0.15 * Re^0.687)
        u = 0.5 * u + 0.5 * sqrt(8 / 3 * r * HR_G / Cd)
    end
    return u
end
const HR_UB = hr_rise(HR_RB)
# Faraday: 1 C splits 1/(2F) mol water into H2 + half as much O2: 1.5/(2*96485) mol gas = 0.19 mL at 1 atm
const HR_BUB_PER_C = 1.5 / (2 * 96485) * 0.0245 / (4 / 3 * pi * HR_RB^3)
"""The gas: bubbles born on both faces of each jar's plate at the rate Faraday gives for the gassing current, rising at
their drag-limited speed with a little wobble, gone at the jar's solved surface. Cart frame, so they ride along."""
function hr_bubbles!(h)
    bub = HR[:bub]; lvl = get(HR, :lvl, fill(HR_H, 3))
    n = HR[:gas] * h * HR_BUB_PER_C            # bubbles per jar this frame (same current through all three)
    born = floor(Int, n) + (rand() < n - floor(n))
    for k in 1:3, _ in 1:born
        length(bub) > 2400 && break
        push!(bub, Point3f(jar_c(k)[1] + (rand(Float32) - 0.5f0) * 0.11f0, rand(Bool) ? 0.004f0 : -0.004f0,
                           HR_DECK + 0.013f0 + rand(Float32) * 0.2f0 * Float32(clamp(lvl[k] / HR_H, 0, 1))))
    end
    keep = trues(length(bub))
    for (i, b) in pairs(bub)
        k = clamp(round(Int, b[1] / HR_PITCH) + 2, 1, 3)
        y = b[2] + sign(b[2]) * 0.002f0 * Float32(h) + 0.004f0 * (rand(Float32) - 0.5f0)     # drift off the plate
        bub[i] = p = Point3f(b[1] + 0.003f0 * (rand(Float32) - 0.5f0), y, b[3] + Float32(HR_UB * h))
        keep[i] = p[3] < HR_DECK + 0.007f0 + lvl[k] && hypot(p[1] - jar_c(k)[1], p[2]) < HR_R - 0.002f0
    end
    keepat!(bub, keep)
    HR[:bubp][1] = isempty(bub) ? [Point3f(0, 0, -10)] : copy(bub)
    return length(bub)
end
"""
    hr_motor(ωm, pol, soc, Rj)

The jars (3 in series, internal Rj), the shunt field and the armature (pol = switch direction) at motor speed ωm.
Terminal voltage V: V = E - Rj (pol Ia + V/R_f), Ia = (pol V - k ωm)/R_a, k = k(V) through the field: linear in V for a
given k, k from V by fixed point (it changes a few % per pass). Ij = current out of the jars (negative = charging).
"""
function hr_motor(ωm, pol, soc, Rj)
    E = 3 * hr_ocv(soc)
    V = E; k = HR_KM; Ra = hr_Ra(); Rf = hr_Rf()
    for _ in 1:6
        k = HR_C * hr_gapB(HR_NF * V / Rf) * HR_AP
        V = (E + Rj * pol * k * ωm / Ra) / (1 + Rj / Ra + Rj / Rf)
    end
    Ia = (pol * V - k * ωm) / Ra
    return (Ia = Ia, Ij = pol * Ia + V / Rf, k = k, Vt = V, Pa = Ia^2 * Ra, Pf = V^2 / Rf)
end

function NG.step!(::HillRun, game, dt)
    haskey(HR, :sim) || return
    w = game.world; st = HR[:st]; k = game.keys_down; K = Makie.Keyboard
    me = findfirst(c -> c.controlled, w.creatures)
    lumi = me === nothing ? nothing : w.creatures[me]
    playing = lumi !== nothing && game.minigame isa NG.JumpIn
    aboard = HR[:aboard]
    e_now = K.e in k
    if playing && !aboard && e_now && !get(HR, :e_was, false) && hypot(lumi.pos[1] - st.P[1], lumi.pos[2] - st.P[2]) < 1.5
        HR[:aboard] = aboard = true; HR[:park] = true     # s239: the hand brake stays on until the first W (it rolled back on boarding)
        NG.say!(w, lumi, "W: switch on. S: brake. P: swap the pinion. Gently, or the acid leaves the plates!"; duration = 4.0)
        NG.log_event!(game.log, w.t, :hillrun_board)
    end
    HR[:e_was] = e_now
    # P (G is flight in Jump in): Lumi wants the next pinion. The brake block goes on, and once the cart stands the pinion comes off the shaft
    g_now = Makie.Keyboard.p in k
    aboard && g_now && !get(HR, :g_was, false) && (HR[:swap] = true)
    HR[:g_was] = g_now
    if get(HR, :swap, false) && abs(st.v) < 0.02
        i = findfirst(==(get(HR, :pinion, 8)), HR_PINIONS)
        HR[:pinion] = HR_PINIONS[mod1(i + 1, length(HR_PINIONS))]; HR[:swap] = false
        lumi === nothing || NG.say!(w, lumi, string(HR[:pinion], " teeth on the motor: 120/", HR[:pinion], " = ",
            round(hr_gear(), digits = 1), " to 1"); duration = 3.0)
        NG.log_event!(game.log, w.t, :pinion_swap; teeth = HR[:pinion])
    end
    auto = get(HR, :auto, nothing)              # a test/film driver: HR[:auto] = Set([:w]) etc., no Lumi needed
    auto === nothing || (k = Set(getfield(K, x) for x in auto); aboard = true; playing = true)
    if aboard && auto === nothing && (!playing || K.space in k)
        HR[:aboard] = aboard = false
        if lumi !== nothing
            lumi.pos = NG.ground(w.island, (st.P[1] - 0.8f0 * sin(st.yaw), st.P[2] + 0.8f0 * cos(st.yaw))); lumi.action = :jump
        end
        NG.log_event!(game.log, w.t, :hillrun_leave; d = round(st.d, digits = 1))
    end
    h = Float64(HR_DT)
    aboard && K.w in k && (HR[:park] = false)
    on = aboard && K.w in k && !get(HR, :swap, false)
    brake = (aboard && K.s in k) || !aboard || get(HR, :swap, false) || get(HR, :park, false)   # nobody aboard: parked; a pinion swap: braked until it stands
    # S held on a stopped cart throws the switch the other way: the jars drive the motor backwards (reverse)
    if aboard && K.s in k && !(K.w in k)
        abs(st.v) < 0.01 && !haskey(HR, :s_from) && (HR[:s_from] = w.t)
        if haskey(HR, :s_from) && w.t - HR[:s_from] > 0.6
            on = true; brake = false; HR[:rev] = true
        end
    else
        delete!(HR, :s_from); HR[:rev] = false
    end
    pol = get(HR, :rev, false) ? -1.0 : 1.0
    steer = aboard ? 0.4 * ((K.a in k) - (K.d in k)) : 0.0
    z, pitch = hr_ground(w.island, st.P, st.yaw)
    v = st.v
    # the jars: three in series, each R_wet / wet (a dry strip of plate carries nothing)
    wet = HR[:wet]
    Rj = sum(HR_RJ / max(x, 0.02) for x in wet)
    ωm = v / HR_RW * hr_gear()
    soc = get!(HR, :soc, 0.75)
    m = on ? hr_motor(ωm, pol, soc, Rj) : (Ia = 0.0, Ij = 0.0, k = 0.0, Vt = 3 * hr_ocv(soc))
    I = m.Ia                                                      # armature current, + = torque forward (k Ia)
    # charge: the jars give Ij (negative = the motor, run past its own speed downhill, pushes current back in)
    HR[:soc] = soc = clamp(soc - m.Ij * h / (HR_CAP * 3600), 0.0, 1.0)
    HR[:gas] = m.Ij < 0 ? -m.Ij * hr_gassing(soc) : 0.0           # A of the charge current that only makes gas
    HR[:Ij] = m.Ij; HR[:k] = m.k; HR[:Vt] = m.Vt
    Tair = 26.0                                                   # copper warms by I^2 R, cools to the air
    HR[:Ta] = get(HR, :Ta, Tair) + h * (get(m, :Pa, 0.0) - HR_HA * (get(HR, :Ta, Tair) - Tair)) / HR_CA
    HR[:Tf] = get(HR, :Tf, Tair) + h * (get(m, :Pf, 0.0) - HR_HA * (get(HR, :Tf, Tair) - Tair)) / HR_CF
    F = m.k * I * hr_gear() / HR_RW                                 # the pull at the rims (negative when it brakes)
    W = HR_M * HR_G * cos(pitch)
    Fg = -HR_M * HR_G * sin(pitch)
    Rroll = HR_CRR * W
    Fb = brake ? HR_BRAKE * 0.5 * W : 0.0
    push = F + Fg
    resist = Rroll + Fb
    a = if abs(v) > 1e-3
        (push - sign(v) * resist) / HR_M
    else
        abs(push) > resist ? (push - sign(push) * resist) / HR_M : -v / h / 1   # held by the sand and the brake
    end
    vn = v + a * h
    # contact: the nose meets something standing in the way; oak and whatever it hit give ~3 cm, so it stops over that
    if abs(vn) > 1e-3
        gap = hr_clear(st, z, sign(vn))
        if gap < abs(vn) * h + 0.03
            vn = sign(vn) * max(abs(vn) - vn^2 / (2 * 0.03) * h, 0.0)
            gap < 0.005 && (vn = 0.0)
            w.t - get(HR, :bumped, -Inf) > 1 && (HR[:bumped] = w.t; NG.emit!(w, :cart_bump; who = "Lumi", v = round(v, digits = 2)))
        end
    end
    hypot(st.P[1] - HR[:built_at][1], st.P[2] - HR[:built_at][2]) > 4 && hr_solids!(game)
    (abs(v) > 1e-3 && sign(vn) != sign(v) && (brake || abs(push) < resist)) && (vn = 0.0)
    a = (vn - v) / h
    f = (cos(st.yaw), sin(st.yaw))
    nx, ny = st.P[1] + vn * h * f[1], st.P[2] + vn * h * f[2]
    if !NG.on_land(w.island, nx, ny; margin = 0.5f0)       # the wet edge: the rims dig in, mu 0.8 of the weight stops it
        vn = sign(v) * max(abs(v) - 0.8 * HR_G * h, 0.0); a = (vn - v) / h
        NG.on_land(w.island, st.P[1] + vn * h * f[1], st.P[2] + vn * h * f[2]; margin = 0.3f0) || (vn = 0.0; a = 0.0)
        nx, ny = st.P[1] + vn * h * f[1], st.P[2] + vn * h * f[2]
    end
    yaw = st.yaw + vn * tan(steer) / HR_BASE * h
    HR[:st] = st = (P = Point2f(nx, ny), yaw = Float32(yaw), v = vn, d = st.d + vn * h)
    HR[:I] = I
    hr_place!(game, st)
    if aboard && auto === nothing && lumi !== nothing
        NG.HELD[Int(lumi.id)] = w.t + 0.3                       # Jump in's walking keys are the cart's now
        # the cart is knee-high to Lumi: it walks behind it, a wing on the switch, rather than sitting in the acid
        lumi.pos = NG.ground(w.island, (nx - 0.62f0 * f[1], ny - 0.62f0 * f[2]))
        lumi.yaw = Float32(yaw) - NG.species_of(lumi).heading
        lumi.action = abs(vn) > 0.05 ? :walk : :idle
        HR[:who] = lumi.id
    end
    if aboard
        # a low camera riding beside the jars, a little behind, so the acid is big on screen while you drive
        # (greetings.jl's Jump in camera takes it from LOCAL_CAMS, claimed, whatever camera the player picked)
        n = (-f[2], f[1])
        HR[:view] = (Point3f(nx - 1.1f0 * n[1] + 0.15f0 * f[1], ny - 1.1f0 * n[2] + 0.15f0 * f[2], z + 0.55f0),
                     Point3f(nx + 0.1f0 * f[1], ny + 0.1f0 * f[2], z + 0.28f0))
    else
        delete!(HR, :view)
    end
    # the jar frame: the cart's acceleration along its heading plus the slope's pull, and the turn's centripetal pull
    ax = Float32(a + HR_G * sin(pitch)); ay = Float32(vn^2 * tan(steer) / HR_BASE)
    s = HR[:sim]
    moving = abs(a) > 0.05 || abs(ay) > 0.05
    moving && (HR[:quiet] = 0)
    (HR[:gas] > 0 || !isempty(HR[:bub])) && hr_bubbles!(h)
    HR[:quiet] > round(Int, 4 / HR_DT) && return        # still for 4 s: the acid has come to rest in the tilted jar
    s.stir = Main.JarAccel(ax, ay)
    # s236: two FLIP steps a frame. One 1/30 s step lets the 6 mm grid lose volume: a 0.45 g brake left the jars at
    # 52% of their acid 5 s later (solver's own volume()), two 1/60 s steps hold 93% through the same brake (#962)
    # two steps only while the acid is thrown about (a jolt over 1 m/s2 and 2 s after it); cruising one is enough
    (abs(ax - HR_G * sin(pitch)) > 1 || abs(ay) > 1) && (HR[:hot] = w.t)
    n = w.t - get(HR, :hot, -Inf) < 2 ? HR_SUB : 1
    for _ in 1:n; Main.Maelstrom.step!(s, HR_DT / n); end
    HR[:quiet] += 1
    φ = Array(s.φ)                      # one copy off the GPU for both the plates and the drawn surface
    HR[:wet] = Main.plates_wet(s; depth = HR_H, φ)
    HR[:acid][1][] = hr_acid_mesh(s; φ)
    (on || brake) && w.t - get(HR, :logged, -Inf) > 1 && (HR[:logged] = w.t; NG.log_event!(game.log, w.t, :hillrun_drive; v = round(vn, digits = 2), I = round(I, digits = 1),
                                    wet = round.(HR[:wet], digits = 2)))
    return
end

NG.stop!(::HillRun, game) = (isdefined(Main, :LOCAL_CAMS) && delete!(Main.LOCAL_CAMS, "hillrun"); delete!(HR, :view); for p in get(HR, :plots, Any[]); p.parent === nothing || delete!(p.parent, p); end; nothing)
register!(HillRun())
