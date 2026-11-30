# s212: a brass moving-coil voltmeter on a little oak box by the sundial, wired to one pasted lead jar.
# Live, nothing scripted: JarBreath.step! (Fick in the plate pores + Nernst) runs the jar at 100x game time under
# a 1.5 A load; Meter.step! (coil torque, hair spring, eddy damping, suppressed zero 1.7-2.1 V) moves the needle
# at real time. When the cell falls under 1.75 V the load lets go (the drum would stall), the jar rests until its
# open-circuit voltage has crept back for 15 sim-minutes, then the load clicks on again.
using GeometryBasics, Makie, LinearAlgebra
const NG = NeverendingGame
isdefined(Main, :BREATHMETER) || Core.eval(Main, :(const BREATHMETER = Dict{Symbol,Any}()))
const BM = Main.BREATHMETER
isdefined(Main, :Meter) || Base.include(Main, joinpath(@__DIR__, "..", "physics", "meter.jl"))
isdefined(Main, :JarBreath) || Base.include(Main, joinpath(@__DIR__, "..", "physics", "jarbreath.jl"))

const BM_SPOT = (8.75f0, -14.75f0)
const BM_SPEED = 100.0     # sim seconds of jar per game second
const BM_I = 1.5           # A under load
const BM_REST = 900.0      # sim s of rest after the stall

struct BreathMeter <: System end

"A finely tessellated cylinder (the default 16-gon showed as a faceted bezel in traces)."
bm_round(a, b, r) = Tesselation(Cylinder(a, b, r), 72)

"A round tube of radius r along the points (cords, probe handles)."
function bm_tube(pts, r; nring = 10)
    n = length(pts); P = Point3f[]; F = GLTriangleFace[]
    for i in 1:n
        t = normalize(pts[min(i + 1, n)] - pts[max(i - 1, 1)])
        u = normalize(cross(t, abs(t[3]) < 0.9f0 ? Vec3f(0, 0, 1) : Vec3f(1, 0, 0))); v = cross(t, u)
        for k in 0:nring-1
            φ = 2f0 * π * k / nring
            push!(P, pts[i] + r * (cos(φ) * u + sin(φ) * v))
        end
    end
    for i in 1:n-1, k in 0:nring-1
        a = (i - 1) * nring + k + 1; b = (i - 1) * nring + mod(k + 1, nring) + 1
        push!(F, GLTriangleFace(a, b, b + nring), GLTriangleFace(a, b + nring, a + nring))
    end
    GeometryBasics.normal_mesh(GeometryBasics.Mesh(P, F))
end

"A flat bar from p to q, w wide (in the plane facing -y), th thick: the needle and the switch blade."
function bm_bar(p, q, w, th)
    d = q - p; s = normalize(Vec3f(-d[3], 0, d[1])) * (w / 2); o = Vec3f(0, th, 0)
    P = [p - s, q - s, q + s, p + s, p - s + o, q - s + o, q + s + o, p + s + o]
    F = GLTriangleFace[(1,2,3),(1,3,4),(5,7,6),(5,8,7),(1,5,6),(1,6,2),(2,6,7),(2,7,3),(3,7,8),(3,8,4),(4,8,5),(4,5,1)]
    GeometryBasics.normal_mesh(GeometryBasics.Mesh(P, F))
end

"Many bars p=>q (w wide, th thick) as one mesh: the dial's numbers."
function bm_bars(segs, w, th)
    P = Point3f[]; F = GLTriangleFace[]
    for (p, q) in segs
        m = bm_bar(p, q, w, th); o = length(P)
        append!(P, GeometryBasics.coordinates(m)); append!(F, [GLTriangleFace((f .+ o)...) for f in GeometryBasics.faces(m)])
    end
    GeometryBasics.normal_mesh(GeometryBasics.Mesh(P, F))
end

# seven-segment glyphs, segments a..g as (x0,z0,x1,z1) on a 1 x 2 cell
const BM_SEG = Dict('a' => (0, 2, 1, 2), 'b' => (1, 2, 1, 1), 'c' => (1, 1, 1, 0), 'd' => (0, 0, 1, 0),
                    'e' => (0, 0, 0, 1), 'f' => (0, 1, 0, 2), 'g' => (0, 1, 1, 1))
const BM_GLYPH = Dict('0' => "abcdef", '1' => "bc", '2' => "abged", '7' => "abc", '8' => "abcdefg", '9' => "abcdfg")

"Segments of the label s (like \"1.8\") centred at o on the dial card (x right, z up), cell width u."
function bm_label(s, o, u)
    segs = Pair{Point3f,Point3f}[]; x = -0.5f0 * u * (1.6f0 * (count(!=('.'), s)) - 0.6f0)
    for ch in s
        if ch == '.'
            push!(segs, (o + Point3f(x - 0.2u, 0, 0)) => (o + Point3f(x - 0.05u, 0, 0))); continue
        end
        for sg in BM_GLYPH[ch]
            (a, b, c, d) = BM_SEG[sg]
            push!(segs, (o + Point3f(x + a * u, 0, b * u)) => (o + Point3f(x + c * u, 0, d * u)))
        end
        x += 1.6f0 * u
    end
    segs
end

"The probe i's brass point, handle and lead from its tip position."
function bm_probe(i, tip, term)
    back = tip + Point3f(-0.035, (i == 1 ? -1 : 1) * 0.01f0, 0.06)   # the handle leans back to the box
    point = GeometryBasics.normal_mesh(bm_round(tip, tip + 0.3f0 * (back - tip), 0.0016f0))
    handle = bm_tube([tip + f * (back - tip) for f in range(0.3f0, 1f0; length = 6)], 0.0045f0)
    a = term + Point3f(0, 0, 0.012)
    lead = bm_tube([a + f * (back - a) - Point3f(0, 0, 0.05f0 * 4f0 * f * (1 - f)) for f in range(0f0, 1f0; length = 24)], 0.0022f0)
    point, handle, lead
end

# s213: the jar the probes test, beside the box; its lugs are where the probe tips must touch
const BM_JAR = (dx = 0.24f0, r = 0.065f0, h = 0.17f0, acid = 0.13f0, gap = 0.018f0, pw = 0.085f0, ph = 0.10f0, lug = 0.045f0)
const BM_TOUCH = 0.004f0      # m: a tip farther than this from its lug's top makes no contact

function bm_build!(game)
    scene = game.stage.scene
    for p in copy(scene.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "breathmeter") && delete!(scene, p)
    end
    gz = NG.ground(game.world.island, BM_SPOT)[3]
    H = NG.Hikari
    oak = H.Principled(base_color = (0.45, 0.3, 0.17), roughness = 0.55)
    brass = H.Principled(base_color = (0.85, 0.65, 0.3), metallic = 1.0, roughness = 0.25)
    card = H.Principled(base_color = (0.93, 0.9, 0.8), roughness = 0.7)
    lead = H.Principled(base_color = (0.56, 0.57, 0.60), metallic = 0.85, roughness = 0.42)
    x, y = BM_SPOT
    top = gz + 0.22f0
    mesh!(scene, GeometryBasics.normal_mesh(Rect3f(Vec3f(x - 0.09, y - 0.05, gz), Vec3f(0.18, 0.1, 0.22)));
          color = RGBf(0.45, 0.3, 0.17), material = oak, name = :breathmeter_box)
    c = Point3f(x, y - 0.05f0, gz + 0.14f0)                  # dial centre on the box's -y face
    mesh!(scene, GeometryBasics.normal_mesh(bm_round(c + Point3f(0, 0.005, 0), c + Point3f(0, -0.012, 0), 0.075f0));
          color = RGBf(0.85, 0.65, 0.3), material = brass, name = :breathmeter_bezel)
    mesh!(scene, GeometryBasics.normal_mesh(bm_round(c + Point3f(0, -0.012, 0), c + Point3f(0, -0.014, 0), 0.066f0));
          color = RGBf(0.93, 0.9, 0.8), material = card, name = :breathmeter_card)
    ink = H.Principled(base_color = (0.05, 0.05, 0.05), roughness = 0.6)
    for k in 0:8                                              # scale ticks every 0.1 V, 1.7 (left) to 2.1 (right)
        φ = deg2rad(135 - 90 * k / 8); d = Point3f(cos(φ), 0, sin(φ))
        r1, r2 = 0.05f0, (iseven(k) ? 0.063f0 : 0.057f0)
        f = c + Point3f(0, -0.0145, 0)
        mesh!(scene, bm_bar(f + r1 * d, f + r2 * d, iseven(k) ? 0.0022f0 : 0.0014f0, 0.0004f0); color = :black, material = ink,
              name = Symbol("breathmeter_tick", k))
    end
    f0 = c + Point3f(0, -0.0145, 0)
    labels = reduce(vcat, [let φ = deg2rad(135 - 90 * k / 8); bm_label(string(round(1.7 + 0.05k; digits = 1)), f0 + 0.039f0 * Point3f(cos(φ), 0, sin(φ)) - Point3f(0, 0, 0.0035), 0.0035f0) end
                           for k in 0:2:8])
    push!(labels, (f0 + Point3f(-0.004, 0, -0.03)) => (f0 + Point3f(-0.001, 0, -0.036)), (f0 + Point3f(-0.001, 0, -0.036)) => (f0 + Point3f(0.002, 0, -0.03)))  # V
    mesh!(scene, bm_bars(labels, 0.0009f0, 0.0004f0); color = :black, material = ink, name = :breathmeter_numbers)
    BM[:c] = c
    BM[:needle] = Observable(bm_bar(c, c + Point3f(0, 0, 0.058), 0.0025f0, 0.001f0))
    mesh!(scene, BM[:needle]; color = RGBf(0.6, 0.08, 0.05), name = :breathmeter_needle,
          material = H.Principled(base_color = (0.6, 0.08, 0.05), roughness = 0.4))
    # the jar: glass, acid, a brown (PbO2) and a grey (spongy lead) plate, each with a lead lug standing out of the acid
    J = BM_JAR; jc = Point3f(x + J.dx, y, gz)
    mesh!(scene, GeometryBasics.normal_mesh(bm_round(jc, jc + Point3f(0, 0, J.h), J.r)); color = RGBAf(0.85, 0.93, 0.9, 0.25),
          material = H.ThinDielectric(ior = 1.5f0), name = :breathmeter_jar)
    mesh!(scene, GeometryBasics.normal_mesh(bm_round(jc + Point3f(0, 0, 0.004), jc + Point3f(0, 0, J.acid), J.r - 0.004f0));
          color = RGBAf(0.9, 0.95, 0.95, 0.3), material = H.ThinDielectric(ior = 1.37f0), name = :breathmeter_acid)
    lugs = Point3f[]
    for (s, col) in ((-1, (0.16, 0.08, 0.045)), (1, (0.33, 0.34, 0.36)))
        pc = jc + Point3f(0, s * J.gap, 0.015)
        mesh!(scene, GeometryBasics.normal_mesh(Rect3f(pc + Vec3f(-J.pw / 2, -0.0015, 0), Vec3f(J.pw, 0.003, J.ph)));
              color = RGBf(col...), material = H.Principled(base_color = col, roughness = 0.9), name = Symbol("breathmeter_plate", s + 2))
        lt = pc + Point3f(0, 0, J.ph) + Point3f(s * (J.pw / 2 - 0.012f0), 0, 0)   # lugs at opposite ends
        mesh!(scene, GeometryBasics.normal_mesh(Rect3f(lt + Vec3f(-0.006, -0.0015, 0), Vec3f(0.012, 0.003, J.h + J.lug - J.ph - 0.015f0)));
              color = RGBf(0.56, 0.57, 0.6), material = lead, name = Symbol("breathmeter_lug", s + 2))
        push!(lugs, lt + Point3f(0, 0, J.h + J.lug - J.ph - 0.015f0))
    end
    BM[:lugs] = lugs                                  # (+) brown, (-) grey
    # brass terminals on the box top, leads sagging over to the probes, probes resting with their points on the lugs
    terms = [Point3f(x + 0.05f0, y + 0.02f0, top), Point3f(x + 0.05f0, y - 0.025f0, top)]
    for (i, t) in enumerate(terms)
        mesh!(scene, GeometryBasics.normal_mesh(bm_round(t, t + Point3f(0, 0, 0.012), 0.007f0)); color = RGBf(0.85, 0.65, 0.3),
              material = brass, name = Symbol("breathmeter_term", i))
    end
    BM[:rest_tips] = [l + Point3f(0, 0, 0.001) for l in lugs]   # where a point sits when it is set down on its lug
    BM[:tips] = copy(BM[:rest_tips]); BM[:terms] = terms
    rubber = ((0.55, 0.06, 0.04), (0.06, 0.06, 0.06))
    BM[:probe] = [Observable(bm_probe(i, BM[:tips][i], terms[i])) for i in 1:2]
    for i in 1:2
        pr = BM[:probe][i]
        mesh!(scene, lift(p -> p[1], pr); color = RGBf(0.85, 0.65, 0.3), material = brass, name = Symbol("breathmeter_point", i))
        mesh!(scene, lift(p -> p[2], pr); color = RGBf(rubber[i]...),
              material = H.Principled(base_color = rubber[i], roughness = 0.5), name = Symbol("breathmeter_handle", i))
        mesh!(scene, lift(p -> p[3], pr); color = RGBf(rubber[i]...),
              material = H.Principled(base_color = rubber[i], roughness = 0.55), name = Symbol("breathmeter_lead", i))
    end
    # the load's knife switch on the box top: blade down = the drum pulls 1.5 A, up = the jar rests
    hinge = Point3f(x - 0.05f0, y, top + 0.012f0)
    mesh!(scene, GeometryBasics.normal_mesh(Rect3f(Vec3f(x - 0.065, y - 0.012, top), Vec3f(0.07, 0.024, 0.006))); color = RGBf(0.2, 0.18, 0.16),
          material = H.Principled(base_color = (0.2, 0.18, 0.16), roughness = 0.35), name = :breathmeter_slate)
    BM[:hinge] = hinge
    BM[:blade] = Observable(bm_bar(hinge, hinge + Point3f(0.05, 0, 0), 0.008f0, 0.002f0))
    mesh!(scene, BM[:blade]; color = RGBf(0.85, 0.65, 0.3), material = brass, name = :breathmeter_blade)
    BM[:blade_down] = nothing
    BM[:scene] = scene
end

"Both probe points within BM_TOUCH of their lugs: the meter is across the jar."
bm_touching() = all(norm(BM[:tips][i] - BM[:lugs][i]) <= BM_TOUCH for i in 1:2)

function NG.start!(::BreathMeter, game)
    game.stage === nothing && return
    if !haskey(BM, :jar)
        BM[:jp] = Main.JarBreath.Par(d = 1.5e-3); BM[:jar] = Main.JarBreath.State(BM[:jp])
        BM[:mp] = Main.Meter.Par(zero = 1.7, full = 0.4); BM[:ms] = Main.Meter.State()
        BM[:load] = true; BM[:rest_t] = 0.0; BM[:V] = Main.JarBreath.E0
    end
    bm_build!(game)
end

"Lumi's hand on the red probe: every 14 s it lifts it 3 cm for 4 s and sets it down again (eased, 0.6 s each way).
The meter does not know: bm_touching measures the point's distance to the lug."
function bm_hand_lift(t; period = 14.0, up = 8.0, hold = 4.0, ease = 0.6, height = 0.03f0)
    τ = mod(t, period) - up
    s = τ < 0 ? 0.0 : τ < ease ? τ / ease : τ < ease + hold ? 1.0 : τ < 2ease + hold ? 1 - (τ - ease - hold) / ease : 0.0
    Float32(height * (3s^2 - 2s^3))
end

function NG.step!(::BreathMeter, game, dt)
    game.stage === nothing && return
    get(BM, :scene, nothing) === game.stage.scene || bm_build!(game)
    sim = dt * BM_SPEED
    I = BM[:load] ? BM_I : 0.0
    V = Main.JarBreath.step!(BM[:jp], BM[:jar], I, sim)
    if BM[:load] && V < 1.75
        BM[:load] = false; BM[:rest_t] = 0.0            # the drum stalls: the load lets go
        NG.emit!(game.world, :jar_out_of_breath)
    elseif !BM[:load]
        BM[:rest_t] += sim
        if BM[:rest_t] >= BM_REST
            BM[:load] = true
            NG.emit!(game.world, :jar_breath_back)
        end
    end
    BM[:V] = V
    BM[:t] = get(BM, :t, 0.0) + dt
    h = bm_hand_lift(BM[:t])                              # the hand's lift of the red probe, m
    tip = BM[:rest_tips][1] + Point3f(-0.4f0 * h, 0, h)
    if norm(tip - BM[:tips][1]) > 1f-5
        BM[:tips][1] = tip; BM[:probe][1][] = bm_probe(1, tip, BM[:terms][1])
    end
    Vm = bm_touching() ? V : 0.0                          # lifted probes: no circuit, the needle drops to its stop
    θ = Main.Meter.step!(BM[:mp], BM[:ms], Vm, dt)
    φ = deg2rad(135) - θ                                   # 0 rad at 1.7 V on the left, sweep pi/2 to the right
    c = BM[:c] + Point3f(0, -0.016, 0)
    BM[:needle][] = bm_bar(c, c + 0.058f0 * Point3f(cos(φ), 0, sin(φ)), 0.0025f0, 0.001f0)
    if BM[:blade_down] !== BM[:load]
        BM[:blade_down] = BM[:load]; h = BM[:hinge]; a = BM[:load] ? 0f0 : deg2rad(65f0)
        BM[:blade][] = bm_bar(h, h + 0.05f0 * Point3f(cos(a), 0, sin(a)), 0.008f0, 0.002f0)
    end
end

register!(BreathMeter())
