# The windmill by the pots (s186, projects/windmill.md, idea 'The sails catch the gust the grass felt first'):
# a post mill of oak with four common sails of canvas on lattice frames, standing 1.7 m north of the pot row. The
# rotor is solved, not played: J dΩ/dt = Q_aero - Q_bearing - Q_load, where
#   Q_aero    blade element momentum (CCBlade, physics/mill.jl) at the wind the island's ONE gust field gives at the
#             hub's own x, y and height (WIND[:ms], the same field the grass leans in: a gust that bows the meadow
#             upwind reaches the sails seconds later),
#   J         summed from the parts drawn here (oak whips, sail bars, hemlaths, canvas by area), never typed in,
#   Q_bearing the windshaft's weight on its greased oak/iron neck bearing (mu 0.12, journal radius 6 cm),
#   Q_load    the generator: NOT CONNECTED YET (the mill's 50-140 rpm needs the cog wheel to gear up into the drum
#             generator: the next step), so in a gale it free-wheels towards its runaway speed (lambda ~3.9).
# K near the mill reefs the canvas: full -> half -> quarter -> furled, which changes the BEM rotor itself.
# Posed only by transforms (rotate!/translate!): the path tracer never sees a replaced mesh (NOTES, s184).
using GeometryBasics, Makie, LinearAlgebra, Base64
isdefined(Main, :WINDMILL) || Core.eval(Main, :(const WINDMILL = Dict{Symbol,Any}()))
const NG = NeverendingGame
const WM = Main.WINDMILL
isdefined(@__MODULE__, :mo_wood) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "motorlook.jl"))
isdefined(@__MODULE__, :Mill) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "mill.jl"))
isdefined(@__MODULE__, :Plante) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "plante.jl"))
isdefined(@__MODULE__, :Motor) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "motor.jl"))
# s188 the dynamo is the drum motor's OWN model (motor.jl iron_drum_bench: the FEM torque per angle, 8 mH, four
# segments under 30 deg copper brushes, commutate!'s sparks), stepped at audio rate WM_FS: the sails seen from the drum
# are an inertia J/G^2 and a torque Q/G, the jar is the loop's EMF, a cutout keeps the jar from driving the coil.
# Mill.Dynamo keeps only the coil's heat (fan-cooled by its spin). Each substep's torque is the stator's shake: when
# WM[:rec] is set, the plugin logs it with the sparks, and the film's sound is made from that log (movies/millsound.jl).
const WM_FS = 16020                   # substeps per second (534 per 30 fps frame): L/R of the loop is 3 ms
# s187 the dynamo: the oak cog wheel on the windshaft drives the drum motor run backwards (Mill.Dynamo) at G times the
# sails' speed, into a pair of lead plates in acid (Plante.form: the current where dynamo and cell agree, split by
# Tafel kinetics into formed layer or gas). 5 near the mill: pinion out -> 6:1 -> 10:1 -> 16:1. Solved s187: the
# dynamo takes 1-6 W of the sails' 90-250 W, so the mill's speed is the bearing's business; a high gear charges from
# a light wind but in a gale its coil runs at ~100 C inside (cotton and shellac's limit) and the jar mostly fizzes.
const WM_GEARS = (0, 6, 10, 16)
const WM_GEARKEY = Makie.Keyboard._5   # G is Jump in's fly; 5 is the magnet stone's only on the north beach
const WM_JAR_DT = 2.0                 # s of island time between jar updates (its state changes over minutes)
# s189 the mill heard LIVE in every open page: the same sound as the film (d(tau)/dt of the drum's solved torque at
# every substep, high-passed at 30 Hz, plus a crack per spark as sqrt of its energy), made from the frames just solved,
# sent to the browsers in 1/4 s pieces and played back to back by Web Audio. Loudness is fixed, not normalised: a
# point source falls as 1/r from the camera's eye to the hub, and a still or unmeshed drum is silent.
const WM_EAR_REF = 3.0                # m: this near the hub the shake below is full scale
const WM_EAR_FAR = 40.0               # m: no sound is sent beyond
const WM_SHAKE_REF = 40.0             # N m/s of filtered d(tau)/dt at full scale (a 5.8 m/s wind at 0.64 A peaks 21)
const WM_SPARK_REF = 0.01             # J: a spark this big cracks at 0.6 of full scale (5.8 m/s: 6.5 mJ typical)
const WM_CHUNK = 0.25                 # s of sound per message
const WM_PLATE = 0.03                 # m2 per plate (both faces), as plante.md's jar

struct WindmillSys <: System end

const WM_AT = (5.0f0, -12.9f0)        # the post's foot: clear ground north of the pots (no prop within 2.5 m)
const WM_POST = 2.5f0                 # the cap sits on the post's top
const WM_SOLID_R = 1.1f0              # m: nobody walks through the post and its quarter bars
const WM_HUBZ = 3.36                  # hub height above the ground: the body's stub centre (0.73 of 4.6 m, measured s189); tips sweep to 1.36 m
const WM_HUBX = -1.50f0               # the hub stands this far upwind of the post (the body's windshaft stub is at
                                      # -1.31, its roof eave at -1.29: the sails turn clear in front of both)
const WM_BODY = "20261128-225722-470-asset"   # the generated post mill body (trestle, boarded buck, shingles, stub)
const WM_BODYS = 4.6f0                # its scale: the stub's centre (0.70 of its unit height) at the 3.2 m hub
const WM_SAILS = Mill.Sails()         # R 2 m, heel 0.35 m, 4 sails, chord 0.45 m, weather 22 -> 6 deg
const WM_REEFS = (1.0, 0.5, 0.25, 0.0)
const WM_KEY = Makie.Keyboard.k
const OAK = 680.0                     # kg/m3, seasoned oak
const CANVAS = 0.45                   # kg/m2, heavy sailcloth with its ropes and rings
const WM_W = 0.09f0                   # whip section (m)
const WM_BAR = 0.035f0                # sail bars and hemlath section

# A box from p to q with a square section t, as a mesh (any direction).
function wm_bar(p, q, t)
    p = Vec3f(p); q = Vec3f(q)
    a = normalize(q - p)
    u = normalize(abs(a[3]) < 0.9f0 ? cross(a, Vec3f(0, 0, 1)) : cross(a, Vec3f(1, 0, 0)))
    v = cross(a, u)
    h = t / 2
    c = [p + h * (s1 * u + s2 * v) for (s1, s2) in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    pts = vcat(c, [x + (q - p) for x in c])
    quads = ((1, 2, 3, 4), (8, 7, 6, 5), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 8, 4), (4, 8, 5, 1))
    fcs = GLTriangleFace[]
    for (i, j, k, l) in quads
        push!(fcs, GLTriangleFace(i, k, j)); push!(fcs, GLTriangleFace(i, l, k))
    end
    return GeometryBasics.Mesh(Point3f.(pts), fcs)
end

function wm_merge(ms)
    pts = Point3f[]; fcs = GLTriangleFace[]
    for m in ms
        o = length(pts); append!(pts, coordinates(m))
        append!(fcs, [GLTriangleFace(f[1] + o, f[2] + o, f[3] + o) for f in faces(m)])
    end
    GeometryBasics.normal_mesh(GeometryBasics.Mesh(pts, fcs))
end

# The rotor in its own frame: the windshaft along +x (downwind), sails in the y-z plane, turning anticlockwise as
# seen from upwind (the way most European mills turn). Arm k at angle α: radial e_r = (0, cos α, sin α); the sail
# moves along m = (0, sin α, -cos α), and its canvas trails behind the whip (-m) and downwind (+x) by the weather β.
wm_radial(α) = Vec3f(0, cos(α), sin(α))
wm_trail(α, β) = Float32(cos(β)) * Vec3f(0, -sin(α), cos(α)) + Float32(sin(β)) * Vec3f(1, 0, 0)

"The rotor's meshes at reef `f` and its inertia J (kg m2) summed from the very same parts."
function wm_rotor(s::Mill.Sails, f)
    whips = GeometryBasics.Mesh[]; bars = GeometryBasics.Mesh[]
    canvas_pts = Point3f[]; canvas_f = GLTriangleFace[]
    J = 0.0
    nb = 7                                     # sail bars along the frame
    β(r) = deg2rad(s.twist_heel + (s.twist_tip - s.twist_heel) * (r - s.Rh) / (s.R - s.Rh))
    for k in 0:s.B-1
        α = k * 2π / s.B
        er = wm_radial(α)
        # the whip: through the hub out to the tip (a rod from the axis: m L^2 / 3)
        push!(whips, wm_bar(0.12f0 * er, Float32(s.R + 0.05) * er, WM_W))
        mw = OAK * WM_W^2 * (s.R + 0.05 - 0.12)
        J += mw * ((s.R + 0.05)^3 - 0.12^3) / (3 * (s.R + 0.05 - 0.12))
        # sail bars across the frame and the hemlath along its trailing edge (full frame width: the frame stays
        # when the canvas is reefed)
        rs = range(s.Rh, s.R; length = nb)
        edge = [Float32(r) * er + Float32(s.chord) * wm_trail(α, β(r)) for r in rs]
        for (i, r) in enumerate(rs)
            push!(bars, wm_bar(Float32(r) * er, edge[i], WM_BAR))
            J += OAK * WM_BAR^2 * s.chord * r^2
        end
        for i in 1:nb-1
            push!(bars, wm_bar(edge[i], edge[i+1], WM_BAR))
            J += OAK * WM_BAR^2 * (rs[i+1] - rs[i]) * ((rs[i] + rs[i+1]) / 2)^2
        end
        # the canvas: a twisted strip from the whip to `f` of the chord, sagging a little between the bars
        f > 0 || continue
        n = 16
        for (j, r) in enumerate(range(s.Rh, s.R; length = n))
            sag = 0.025f0 * Float32(sin(π * mod((j - 1) / (n - 1) * (nb - 1), 1.0)))
            a0 = Float32(r) * er + 0.05f0 * wm_trail(α, β(r))
            a1 = Float32(r) * er + Float32(s.chord * f) * wm_trail(α, β(r))
            mid = (a0 + a1) / 2 + sag * Vec3f(1, 0, 0)
            o = length(canvas_pts)
            push!(canvas_pts, a0, mid, a1)
            if j > 1
                for c in 0:1
                    a, b = o - 3 + 1 + c, o + 1 + c
                    push!(canvas_f, GLTriangleFace(a, b, a + 1)); push!(canvas_f, GLTriangleFace(a + 1, b, b + 1))
                end
            end
            r < s.R && (J += CANVAS * s.chord * f * (s.R - s.Rh) / (n - 1) * r^2)
        end
    end
    canvas = isempty(canvas_f) ? nothing : GeometryBasics.normal_mesh(GeometryBasics.Mesh(canvas_pts, canvas_f))
    stock = GeometryBasics.normal_mesh(Cylinder(Point3f(-0.25, 0, 0), Point3f(0.95, 0, 0), 0.13f0))
    J += 0.5 * (OAK * π * 0.13^2 * 1.2) * 0.13^2
    mass = OAK * (s.B * WM_W^2 * s.R + π * 0.13^2 * 1.2) + s.B * (nb * 2) * OAK * WM_BAR^2 * s.chord
    return (; whips = wm_merge(vcat(whips, [stock])), bars = wm_merge(bars), canvas, J, mass)
end

"The body in its own frame: post foot at the origin, the cap's front (upwind) towards -x."
function wm_body()
    oak = GeometryBasics.Mesh[]
    # crosstrees on brick piers and four quarter bars up to the post (the trestle)
    for d in (Vec3f(1, 0, 0), Vec3f(0, 1, 0))
        push!(oak, wm_bar(-1.1f0 * d + Vec3f(0, 0, 0.12), 1.1f0 * d + Vec3f(0, 0, 0.12), 0.16f0))
    end
    for d in (Vec3f(1, 0, 0), Vec3f(-1, 0, 0), Vec3f(0, 1, 0), Vec3f(0, -1, 0))
        push!(oak, wm_bar(0.95f0 * d + Vec3f(0, 0, 0.2), 0.08f0 * d + Vec3f(0, 0, 1.3), 0.11f0))
    end
    push!(oak, wm_bar(Vec3f(0, 0, 0), Vec3f(0, 0, WM_POST), 0.26f0))
    # the buck (the body): a boarded box on the post, its floor 0.2 m below the post's top
    cap = GeometryBasics.Mesh[]
    lo = WM_POST - 0.2f0; hi = lo + 1.55f0
    box = GeometryBasics.normal_mesh(Rect3f(Point3f(-0.73, -0.60, lo), Vec3f(1.51, 1.20, hi - lo)))   # the frame inside
    # weatherboards: 18 cm boards overlapping, every other one standing 12 mm proud, so each lap casts its line
    nbd = 10; bh = (hi - lo) / nbd
    for k in 0:nbd-1
        z0 = lo + k * bh; o = isodd(k) ? 0.012f0 : 0.0f0
        push!(cap, GeometryBasics.normal_mesh(Rect3f(Point3f(-0.76 - o, -0.63 - o, z0), Vec3f(1.57 + 2o, 1.26 + 2o, bh * 1.04f0))))
    end
    # corner posts and the breast beam the windshaft rests on
    for (x, y) in ((-0.77f0, -0.64f0), (-0.77f0, 0.64f0), (0.82f0, -0.64f0), (0.82f0, 0.64f0))
        push!(cap, wm_bar(Vec3f(x, y, lo - 0.02), Vec3f(x, y, hi + 0.02), 0.07f0))
    end
    push!(cap, wm_bar(Vec3f(-0.80, -0.68, hi - 0.25), Vec3f(-0.80, 0.68, hi - 0.25), 0.14f0))
    # pitched roof, ridge along the windshaft
    rp = Point3f[(-0.85, -0.72, hi), (0.9, -0.72, hi), (0.9, 0.72, hi), (-0.85, 0.72, hi), (-0.85, 0, hi + 0.55), (0.9, 0, hi + 0.55)]
    rf = GLTriangleFace[(1, 2, 6), (1, 6, 5), (4, 5, 6), (4, 6, 3), (1, 5, 4), (2, 3, 6)]
    roof = GeometryBasics.normal_mesh(GeometryBasics.Mesh(rp, rf))
    # the tail pole the miller turns the mill by, and a ladder of steps down to the ground at the back
    push!(oak, wm_bar(Vec3f(0.8, 0, lo + 0.1), Vec3f(2.6, 0, 0.35), 0.10f0))
    push!(oak, wm_bar(Vec3f(0.8, -0.3, lo), Vec3f(2.1, -0.3, 0.0), 0.07f0))
    push!(oak, wm_bar(Vec3f(0.8, 0.3, lo), Vec3f(2.1, 0.3, 0.0), 0.07f0))
    for k in 1:6
        t = k / 7f0
        a = Vec3f(0.8, -0.3, lo) + t * Vec3f(1.3, 0, -lo)
        push!(oak, wm_bar(a, a + Vec3f(0, 0.6, 0), 0.05f0))
    end
    door = GeometryBasics.normal_mesh(Rect3f(Point3f(0.80, -0.27, lo + 0.05), Vec3f(0.04, 0.54, 1.05)))
    return (; trestle = wm_merge(oak), buck = wm_merge(vcat([box], cap)), roof, door)
end

function wm_build!(game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "windmill_") && delete!(sc, p)
    end
    gz = NG.ground(w.island, WM_AT)[3]
    WM[:gz] = gz
    b = wm_body()
    oak = mo_wood(base = (0.46, 0.34, 0.22))
    TN = NG.Hikari.TextureNodes
    # weathered boards: no varnish coat (mo_wood's coat caught the sky and read as corrugated iron), grain bands, rough
    gb = TN.wave(TN.mapping(TN.xyz(); scale = (1, 1, 1)); type = :bands, direction = :x, scale = 30, distortion = 8, detail = 4).fac
    boards = NG.Hikari.Principled(base_color = TN.color_ramp(gb, 0.0 => (0.50, 0.40, 0.29), 0.6 => (0.42, 0.33, 0.24), 1.0 => (0.30, 0.23, 0.17)),
                                  roughness = 0.85, normal = TN.bump(gb; distance = 0.0008))
    shingle = NG.Hikari.Principled(base_color = TN.color_ramp(TN.noise(TN.xyz(); scale = 30, detail = 3).fac,
                                   0.0 => (0.22, 0.20, 0.18), 1.0 => (0.36, 0.33, 0.29)), roughness = 0.8)
    body = if isfile(joinpath(game.paths.world, "assets", WM_BODY, "mesh.jls"))
        a = NG.lifted_asset(game.paths, WM_BODY)
        p = mesh!(sc, a.mesh; color = a.color, material = a.material, name = :windmill_body)
        Makie.scale!(p, WM_BODYS, WM_BODYS, WM_BODYS)
        [p]
    else                                       # a fork without the asset: the body drawn from parts
        [mesh!(sc, b.trestle; color = RGBf(0.46, 0.34, 0.22), material = oak, name = :windmill_trestle),
         mesh!(sc, b.buck; color = RGBf(0.58, 0.47, 0.34), material = boards, name = :windmill_buck),
         mesh!(sc, b.roof; color = RGBf(0.30, 0.27, 0.24), material = shingle, name = :windmill_roof),
         mesh!(sc, b.door; color = RGBf(0.30, 0.21, 0.13), material = mo_wood(base = (0.30, 0.21, 0.13)), name = :windmill_door)]
    end
    WM[:body] = body
    WM[:built] = sc
    WM[:reef] = get(WM, :reef, 1)
    wm_rotor_plots!(game)
    wm_works!(game)
    WM[:Ω] = get(WM, :Ω, 0.0); WM[:φ] = get(WM, :φ, 0.0); WM[:yaw] = get(WM, :yaw, nothing)
    NG.emit!(w, :windmill_stood; J = round(WM[:J]; digits = 1), reef = WM_REEFS[WM[:reef]])
    return nothing
end

function wm_rotor_plots!(game)
    sc = game.stage.scene
    for p in get(WM, :rotor, [])
        p.parent === nothing || delete!(sc, p)
    end
    f = WM_REEFS[WM[:reef]]
    r = wm_rotor(WM_SAILS, f)
    TN = NG.Hikari.TextureNodes
    weave = TN.noise(TN.texture_coordinate().object; scale = 900, detail = 2).fac
    cloth = NG.Hikari.Principled(base_color = (0.80, 0.73, 0.60), roughness = 0.92, normal = TN.bump(weave; distance = 0.0004))
    ps = Any[mesh!(sc, r.whips; color = RGBf(0.44, 0.33, 0.22), material = mo_wood(moving = true, base = (0.44, 0.33, 0.22)), name = :windmill_whips),
             mesh!(sc, r.bars; color = RGBf(0.55, 0.43, 0.30), material = mo_wood(moving = true, base = (0.55, 0.43, 0.30)), name = :windmill_bars)]
    r.canvas === nothing || push!(ps, mesh!(sc, r.canvas; color = RGBf(0.80, 0.73, 0.60), material = cloth, name = :windmill_canvas))
    WM[:rotor] = ps
    WM[:J] = r.J; WM[:mass] = r.mass
    WM[:bem] = f > 0 ? Mill.rotor(WM_SAILS; reef = f) : nothing
    return nothing
end

# s190 THE WORKS, DRAWN (#823): the cog wheel, pinion, drum dynamo and jar the solver has had since s187, where you can
# see them: on the windshaft between the sails and the buck's front wall (measured s190: wall at -0.86 m from the post,
# stub -1.33..-1.01, roof eave from 3.67 m), an oak spur wheel of 48 cogs; under it the drum motor's own axle carries
# a pinion of 48/G cogs, so the wheel turns at the sails' speed and the drum G times faster the other way; the drum
# sits on its bench board on an oak shelf bolted to the wall, its brushes spark when the solver's commutator does,
# and its leads run into a glass jar of acid with the two lead plates. Mill frame: +x downwind, post foot at 0.
const WM_XW = -0.94f0                 # the wheel's mid-plane on the windshaft
const WM_RW = 0.285                   # its pitch radius (rim 0.27, cogs out to 0.30: its top stays under the eave)
const WM_NW = 48
const WM_MX = -1.05f0                 # the drum's bench board centre (its local +x points upwind: brushes face the sails)
const WM_RM = Makie.qrotation(Vec3f(0, 0, 1), Float32(π))
const WM_HIDE = Vec3f(0, 0, -3)
const WM_CLAIM_EYE = (-5.2, 3.6, 2.7)    # Jump in's view for 4 s after K or 5 (mill frame): sails and works in one frame
const WM_CLAIM_AT = (-1.3, -0.1, 2.9)
wm_rp(G) = WM_RW / max(G, 6)          # a lifted pinion keeps the 6:1 one's size
wm_axz(G) = Float32(WM_HUBZ - WM_RW - wm_rp(G) - (G == 0 ? 0.03 : 0.0))   # the drum's axle height: meshed, or 3 cm down

"A cog wheel about x: rim from ri to ro, n square cogs out to rt, thickness th; spokes when `arms`."
function wm_cogwheel(ri, ro, rt, n, th; arms = true)
    ms = GeometryBasics.Mesh[]
    nr = 32
    for k in 0:nr-1                            # the rim as a ring of short bars
        a0 = 2π * k / nr; a1 = 2π * (k + 1) / nr
        r = (ri + ro) / 2
        push!(ms, wm_bar(Vec3f(0, r * cos(a0), r * sin(a0)), Vec3f(0, r * cos(a1), r * sin(a1)), Float32(max(ro - ri, th))))
    end
    for k in 0:n-1                             # cogs standing out of the rim
        a = 2π * (k + 0.5) / n
        push!(ms, wm_bar(Vec3f(0, ro * cos(a), ro * sin(a)) * 0.98f0, Vec3f(0, rt * cos(a), rt * sin(a)), Float32(min(0.6 * 2π * ro / n, th))))
    end
    if arms                                    # two arms crossing through the hub, a square block on the shaft
        for a in (π / 4, 3π / 4)
            push!(ms, wm_bar(Vec3f(0, ri * cos(a), ri * sin(a)), Vec3f(0, -ri * cos(a), -ri * sin(a)), 0.035f0))
        end
        push!(ms, wm_bar(Vec3f(-th / 2, 0, 0), Vec3f(th / 2, 0, 0), 0.11f0))
    else
        push!(ms, GeometryBasics.normal_mesh(Cylinder(Point3f(-th / 2, 0, 0), Point3f(th / 2, 0, 0), Float32(ri))))
    end
    return wm_merge(ms)
end

function wm_pinion_plot!(game, G)
    sc = game.stage.scene
    p = get(WM, :pinion, nothing)
    p === nothing || p.parent === nothing || delete!(sc, p)
    rp = wm_rp(G); n = max(round(Int, WM_NW / max(G, 6)), 3)
    m = wm_merge([wm_cogwheel(0.004, rp - 0.008, rp + 0.009, n, 0.04f0; arms = false),
                  GeometryBasics.normal_mesh(Cylinder(Point3f(-0.03, 0, 0), Point3f(0.06, 0, 0), 0.0045f0))])
    WM[:pinion] = mesh!(sc, m; color = RGBf(0.30, 0.30, 0.32), material = mo_iron(), name = :windmill_pinion)
    WM[:pinion_G] = G
    return nothing
end

function wm_works!(game)
    sc = game.stage.scene
    oak = mo_wood(base = (0.46, 0.34, 0.22))
    WM[:wheel] = mesh!(sc, wm_cogwheel(0.25, 0.27, 0.30, WM_NW, 0.07f0); color = RGBf(0.50, 0.37, 0.24),
                       material = mo_wood(moving = true, base = (0.50, 0.37, 0.24)), name = :windmill_cogwheel)
    # the drum at bench size on its board, built at the origin (its own frame), posed with the cap each frame
    before = Set(objectid.(sc.plots))
    mo = motor_plots!(sc, Motor.iron_drum_bench(), Point3f(0, 0, 0); prefix = "windmill_mo_")
    rotids = Set(objectid.(mo.rot))
    WM[:mo_static] = [p for p in sc.plots if !(objectid(p) in before) && !(objectid(p) in rotids)]
    WM[:mo_rot] = mo.rot; WM[:mo_A] = mo.A
    # the oak shelf under the board, two braces back to the wall, and the jar beside the drum (local frame of the board)
    sh = [GeometryBasics.normal_mesh(Rect3f(Point3f(-0.19, -0.42, -0.07), Vec3f(0.40, 0.58, 0.04))),
          wm_bar(Vec3f(-0.17, -0.38, -0.07), Vec3f(-0.19, -0.38, -0.55), 0.04f0),
          wm_bar(Vec3f(-0.17, 0.12, -0.07), Vec3f(-0.19, 0.12, -0.55), 0.04f0),
          wm_bar(Vec3f(0.18, -0.38, -0.09), Vec3f(-0.19, -0.38, -0.50), 0.035f0),
          wm_bar(Vec3f(0.18, 0.12, -0.09), Vec3f(-0.19, 0.12, -0.50), 0.035f0)]
    jc = Point3f(0.12, 0.30, -0.03)            # the jar's foot on the shelf (local +y: where the leads run)
    jar = GeometryBasics.normal_mesh(Cylinder(jc, jc + Point3f(0, 0, 0.17), 0.065f0))
    acid = GeometryBasics.normal_mesh(Cylinder(jc + Point3f(0, 0, 0.004), jc + Point3f(0, 0, 0.13), 0.060f0))
    plate(s) = GeometryBasics.normal_mesh(Rect3f(jc + Point3f(-0.045, s - 0.003, 0.01), Vec3f(0.09, 0.006, 0.19)))
    # s192: the plates by their chemistry (spongy lead grey -, lead peroxide chocolate brown +); the jar and the acid are
    # thin glass sheets (thin_wall): a solid dielectric round the plates traced black (s191 cart jars)
    lead = NG.Hikari.Principled(base_color = (0.42, 0.42, 0.44), metallic = 0.5, roughness = 0.6)
    pbo2 = NG.Hikari.Principled(base_color = (0.20, 0.10, 0.05), metallic = 0.0, roughness = 0.85)
    # the shelf stays at the lifted pinion's level; a meshed pinion is smaller the higher the gear, so the miller wedges
    # the drum's board and the jar up on an oak shim to mesh it (the shim's height = how far up, posed by scale!)
    WM[:shelf] = mesh!(sc, wm_merge(sh); color = RGBf(0.46, 0.34, 0.22), material = oak, name = :windmill_shelf)
    WM[:shim] = mesh!(sc, GeometryBasics.normal_mesh(Rect3f(Point3f(-0.17, -0.13, 0), Vec3f(0.39, 0.52, 1)));
                      color = RGBf(0.52, 0.39, 0.25), material = oak, name = :windmill_shim)
    st = Any[mesh!(sc, jar; color = RGBAf(0.85, 0.95, 0.9, 0.3), material = NG.Hikari.Glass(color = (0.95, 0.99, 0.97), ior = 1.5, thin_wall = true),
                   transparency = true, name = :windmill_jar),
             mesh!(sc, acid; color = RGBAf(0.8, 0.9, 0.85, 0.3), material = NG.Hikari.Glass(color = (0.96, 0.99, 0.97), ior = 1.38, thin_wall = true),
                   transparency = true, name = :windmill_acid),
             mesh!(sc, plate(-0.02f0); color = RGBf(0.42, 0.42, 0.44), material = lead, name = :windmill_plates),
             mesh!(sc, plate(0.02f0); color = RGBf(0.20, 0.10, 0.05), material = pbo2, name = :windmill_plate_pos)]
    # the leads from the brushes' wires (motor_plots!: base + (0.04, 0.28 / 0.22, -0.02)) to the plates' lugs
    for (k, s) in enumerate((0.02f0, -0.02f0))
        b0 = Point3f(0.093f0 + 0.05f0 + 0.04f0, k == 1 ? 0.31f0 : 0.19f0, -0.02f0)
        lug = jc + Point3f(0, s, 0.20)
        push!(st, mesh!(sc, mtube([b0, (b0 + lug) / 2 + Point3f(0, 0, 0.04), lug], 0.0018f0); color = RGBf(0.78, 0.42, 0.22),
                        material = mo_copper(), name = Symbol("windmill_lead", k)))
    end
    append!(WM[:mo_static], st)
    WM[:sparks] = [mesh!(sc, GeometryBasics.normal_mesh(Sphere(Point3f(0), 0.003f0)); color = RGBf(0.18, 0.14, 1.0),
                         material = NG.Hikari.Emission(color = (0.18f0, 0.14f0, 1.0f0), strength = 3.0f0, two_sided = true),
                         name = Symbol("windmill_spark", k)) for k in 1:2]
    wm_pinion_plot!(game, WM_GEARS[get!(WM, :gear, 2)])
    return nothing
end

"Pose the works with the cap (yaw quaternion `qy`, post foot `foot`): wheel at the sails' angle, drum G times faster."
function wm_works_pose!(qy, foot)
    haskey(WM, :wheel) || return
    G = WM_GEARS[WM[:gear]]
    φ = WM[:φ]
    Makie.rotate!(WM[:wheel], qy * Makie.qrotation(Vec3f(1, 0, 0), -Float32(φ)))
    Makie.translate!(WM[:wheel], foot + qy * Vec3f(WM_XW, 0, Float32(WM_HUBZ)))
    az = wm_axz(G)
    M = Vec3f(WM_MX, 0, az - 0.075f0)           # the board's top centre (motor_plots!' P) in the mill frame
    qm = qy * WM_RM
    for p in WM[:mo_static]
        Makie.rotate!(p, qm); Makie.translate!(p, foot + qy * M)
    end
    M0 = Vec3f(WM_MX, 0, wm_axz(0) - 0.075f0)          # the board's place with the pinion lifted: the shelf's
    Makie.rotate!(WM[:shelf], qm); Makie.translate!(WM[:shelf], foot + qy * M0)
    Makie.rotate!(WM[:shim], qm); Makie.translate!(WM[:shim], foot + qy * (M0 - Vec3f(0, 0, 0.03)))
    Makie.scale!(WM[:shim], 1f0, 1f0, max(az - wm_axz(0), 1f-4))
    # meshed gears turn opposite ways: the wheel by -φ about the mill's x, so the drum by +Gφ about it, -Gφ about its own
    θ = G == 0 ? Float64(get(WM, :θ_free, 0.0)) : -G * φ
    qd = qm * Makie.qrotation(Vec3f(1, 0, 0), Float32(θ))
    A = foot + qy * (M + WM_RM * Vec3f(WM[:mo_A]))
    for p in WM[:mo_rot]
        Makie.rotate!(p, qd); Makie.translate!(p, A)
    end
    Makie.rotate!(WM[:pinion], qd)
    Makie.translate!(WM[:pinion], foot + qy * (M + WM_RM * Vec3f(-0.11, 0, 0.075)))
    # sparks at the brush tips while the solver's commutator sparked this frame
    nsp = get(WM, :sparks_frame, 0)
    for (k, p) in enumerate(WM[:sparks])
        sg = k == 1 ? 1f0 : -1f0
        loc = Vec3f(0.093f0, 0.004f0 * (2rand(Float32) - 1), sg * 0.0115f0) + Vec3f(0, 0, 0.075)
        Makie.translate!(p, nsp > 0 ? foot + qy * (M + WM_RM * loc) : WM_HIDE)
    end
    return nothing
end

"Wind direction (unit, where it blows to) and speed at the hub, from the island's one gust field."
function wm_wind(t, hub)
    d, _ = Base.invokelatest(Main.WIND[:now], t)
    U, _ = Base.invokelatest(Main.WIND[:ms], t, WM_HUBZ; x = Float64(hub[1]), y = Float64(hub[2]))   # (m/s, direction)
    return d, U
end

function wm_pose!(gz)
    yaw = WM[:yaw]
    qy = Makie.qrotation(Vec3f(0, 0, 1), Float32(yaw))
    foot = Vec3f(WM_AT[1], WM_AT[2], gz)
    # the generated body's windshaft stub points along its OWN +x (measured s189: 128 vertices at x 0.22..0.29,
    # z 0.71..0.75 of its height; the -x side is the roof's overhang), so it is turned half round to face upwind,
    # where the hub is (until s189 the sails turned in front of the buck's back wall, the stub poking out behind)
    qb = qy * Makie.qrotation(Vec3f(0, 0, 1), Float32(π))
    for p in WM[:body]
        Makie.rotate!(p, qb); Makie.translate!(p, foot)
    end
    hub = foot + qy * Vec3f(WM_HUBX, 0, Float32(WM_HUBZ))
    q = qy * Makie.qrotation(Vec3f(1, 0, 0), -Float32(WM[:φ]))   # anticlockwise seen from upwind
    for p in WM[:rotor]
        Makie.rotate!(p, q); Makie.translate!(p, hub)
    end
    wm_works_pose!(qy, foot)
    return hub
end

function NG.step!(::WindmillSys, game, dt)
    game.stage === nothing && return
    isdefined(Main, :WIND) && haskey(Main.WIND, :ms) || return
    get(WM, :built, nothing) === game.stage.scene || wm_build!(game)
    # the post and its quarter bars are solid (s189: creatures walked through the trestle): measured from the body
    # mesh, the crosstrees reach 0.31 of its height (1.4 m) from the post; their low ends can be stepped over
    isdefined(Main, :EXTRA_SOLIDS) && !haskey(Main.EXTRA_SOLIDS, "windmill") &&
        (Main.EXTRA_SOLIDS["windmill"] = [(Point2f(WM_AT[1], WM_AT[2]), WM_SOLID_R)])
    w = game.world
    gz = WM[:gz]
    # the miller keeps the sails into the wind by the tail pole: the cap follows the wind's mean direction slowly
    yaw0 = WM[:yaw]
    hubxy = Vec3f(WM_AT[1], WM_AT[2], 0)
    d, U = wm_wind(w.t, hubxy)
    target = atan(d[2], d[1])                  # +x of the mill frame points downwind
    WM[:yaw] = yaw0 === nothing ? target : yaw0 + 0.02 * dt * (mod(target - yaw0 + π, 2π) - π)
    # the rotor: J dΩ/dt = Q_aero - Q_bearing - G Q_dynamo, integrated in small steps
    J = WM[:J]; Ω = WM[:Ω]
    Qb = 0.12 * 0.06 * WM[:mass] * 9.81       # neck bearing: mu * journal radius * weight
    G = WM_GEARS[get!(WM, :gear, 2)]      # 6:1 meshed unless the player lifted it
    # WM lives in Main and outlives a plugin reload, but Mill and Plante are new modules each load: an object of the
    # old module's type has no methods here (s187: the system was switched off). Rebuild what is not this load's.
    get(WM, :dyn, nothing) isa Mill.Dynamo || (WM[:dyn] = Mill.Dynamo())
    get(WM, :plates, nothing) isa Tuple{Plante.Plate,Plante.Plate} || delete!(WM, :plates)
    dyn = WM[:dyn]
    Ecell = get!(WM, :Ecell, 2.1)
    aero(Ωm) = WM[:bem] === nothing ? 0.0 : first(Mill.torque(WM[:bem]..., U, Ωm))
    bearing(Ωm, Q) = Ωm > 1e-3 ? Qb : clamp(Q, 0.0, Qb)     # the neck bearing holds a stopped shaft up to Qb
    n = max(1, round(Int, dt * WM_FS)); hs = dt / n
    rec = get(WM, :rec, nothing)
    live = wm_live_buffer(game)
    if G == 0
        for _ in 1:4
            Q = aero(Ω)
            Ω = max(0.0, Ω + dt / 4 * (Q - bearing(Ω, Q)) / J)
        end
        Mill.step!(dyn, 0.0, Ecell, dt)                      # the coil cools, no current
        rec === nothing || append!(rec[:τ], zeros(Float32, n))
        if live !== nothing                                  # the drum stands: its torque holds, nothing shakes
            WM[:live_fs] = 1 / hs
            append!(live, fill(isempty(live) ? Float32(get(WM, :live_hp, (0.0,))[1]) : live[end], n))
        end
    else
        b, st = wm_drum!(G, J, Ω)
        st.E = Ecell
        st.Rloop = Mill.coil_R(dyn) + 2b.R_contact + 0.15        # hot coil + brushes + the jar's acid and cords
        haskey(WM, :rec) && !haskey(rec, :t0) && (rec[:t0] = st.t; rec[:fs] = 1 / hs)
        Isum = 0.0; I2 = 0.0; τload = 0.0; q = max(1, n ÷ 4)
        t_frame = st.t; k_frame = live === nothing ? 0 : length(live)
        for k in 1:n
            if (k - 1) % q == 0                                  # the sails' torque four times a frame
                Ωm = max(st.ω / G, 0.0); Q = aero(Ωm)
                τload = -(Q - bearing(Ωm, Q)) / G
            end
            Motor.step!(st, b, hs; h = hs, τload, cutout = true)
            Isum += st.I; I2 += st.I^2
            rec === nothing || push!(rec[:τ], Float32(st.τ))
            live === nothing || push!(live, Float32(st.τ))
        end
        st.ω < 0 && (st.ω = 0.0)
        rec === nothing || append!(rec[:sparks], [(t - rec[:t0], E) for (t, E) in st.sparks])
        if live !== nothing
            WM[:live_fs] = 1 / hs
            for (t, E) in st.sparks                             # each spark at the sample where it struck
                push!(WM[:live_sparks], (k_frame + clamp(round(Int, (t - t_frame) / hs), 0, n - 1) + 1, E))
            end
        end
        WM[:sparks_frame] = length(st.sparks); empty!(st.sparks)
        Ω = st.ω / G
        # the coil's heat from the current it really carried this frame; the drum's spin fans it
        dyn.I = -Isum / n
        dyn.T += dt * (I2 / n * Mill.coil_R(dyn) - Mill.coil_h(dyn, st.ω) * dyn.A * (dyn.T - 15.0)) / dyn.C
    end
    WM[:Ω] = Ω; WM[:U] = U
    live === nothing || wm_sound_out!(game, live)
    wm_note!(w, G)
    WM[:φ] = mod(WM[:φ] + Ω * dt, 2π)
    wm_jar!(w, G * dyn.ke * Ω, dyn, dt)
    wm_pose!(gz)
    # K near the mill: reef (full -> half -> quarter -> furled -> full); 5: the pinion out, or in at 6, 10, 16 to 1
    me = NG.creature(w, "Lumi")
    near = me !== nothing && me.controlled && (game.minigame === nothing || game.minigame isa NG.JumpIn) &&
           hypot(me.pos[1] - WM_AT[1], me.pos[2] - WM_AT[2]) < 4.0
    WM[:near] = near
    isdefined(Main, :LOCAL_KEYS) && (Main.LOCAL_KEYS["windmill"] = wm_keys_line)
    isdefined(Main, :LOCAL_CAMS) && (Main.LOCAL_CAMS["windmill"] = wm_place_view)
    down = WM_KEY in game.keys_down; was = get(WM, :key_was, false); WM[:key_was] = down
    if near && down && !was
        WM[:reef] = WM[:reef] % length(WM_REEFS) + 1
        wm_rotor_plots!(game)
        WM[:claim_until] = w.t + 4.0
        NG.emit!(w, :windmill_reefed; reef = WM_REEFS[WM[:reef]], rpm = round(Ω * 60 / 2π; digits = 1), wind = round(U; digits = 1))
    end
    gdown = WM_GEARKEY in game.keys_down; gwas = get(WM, :gkey_was, false); WM[:gkey_was] = gdown
    if near && gdown && !gwas
        WM[:gear] = WM[:gear] % length(WM_GEARS) + 1
        G = WM_GEARS[WM[:gear]]
        wm_pinion_plot!(game, G)
        WM[:claim_until] = w.t + 4.0
        NG.emit!(w, G == 0 ? :pinion_lifted : :pinion_meshed; gear = G, rpm = round(Ω * 60 / 2π; digits = 1),
                 wind = round(U; digits = 1))
    end
    return nothing
end

"""
The drum as the mill's dynamo at gear `G`: built once (its FEM torque table read from disk), its inertia plus the
sails' J/G^2, its speed G times the windshaft's whenever the gear changes.
"""
function wm_drum!(G, J, Ω)
    d = get(WM, :drum, nothing)
    if !(d isa Tuple{Motor.Build,Motor.State,Float64,Int})
        b = Motor.iron_drum_bench()
        st = Motor.State(b; ω0 = G * Ω)
        WM[:drum] = d = (b, st, st.J, 0)
    end
    b, st, Jd, Gd = d
    st.J = Jd + J / G^2                                   # J changes with the reef
    if Gd != G
        st.ω = G * Ω
        WM[:drum] = (b, st, Jd, G)
    end
    return b, st
end

"""
Where this frame's live sound is gathered: the drum's torque at every substep. `nothing` (and the piece so far
dropped) when no page of the game is open or the camera's eye is more than WM_EAR_FAR from the hub.
"""
function wm_live_buffer(game)
    op = isdefined(Main, :VOICE) ? get(Main.VOICE, :open, nothing) : nothing
    pages = op === nothing ? nothing : Base.invokelatest(op, game)
    eye = game.rig.eye
    hub = Vec3f(WM_AT[1], WM_AT[2], get(WM, :gz, 0.0) + WM_HUBZ)
    d = Float64(norm(Vec3f(eye[1], eye[2], eye[3]) - hub))
    WM[:ear_d] = d
    if pages === nothing || isempty(pages) || d > WM_EAR_FAR || get(WM, :live_off, false)
        for k in (:live, :live_sparks, :live_hp)
            delete!(WM, k)
        end
        return nothing
    end
    WM[:live_pages] = pages
    if !haskey(WM, :live)
        WM[:live_sparks] = Tuple{Int,Float64}[]
        w = game.world
        if w.t - get(WM, :heard_said, -Inf) > 120
            WM[:heard_said] = w.t
            NG.emit!(w, :mill_heard; pages = length(pages), ear_m = round(d; digits = 1), wind = round(get(WM, :U, 0.0); digits = 1),
                     rpm = round(get(WM, :Ω, 0.0) * 30 / π; digits = 1), gear = WM_GEARS[get(WM, :gear, 2)])
        end
    end
    return get!(() -> Float32[], WM, :live)
end

"""
Once a quarter second of torque is gathered: the sound as the film's (d(tau)/dt through a 30 Hz high-pass whose
state runs on across pieces, a 4 ms crack per spark), at a fixed gain falling as 1/r from the eye, sent as 16-bit
samples to every open page, where Web Audio plays the pieces back to back.
"""
function wm_sound_out!(game, live)
    fs = get(WM, :live_fs, Float64(WM_FS))
    length(live) < WM_CHUNK * fs && return nothing
    τp, yp, xp = get(WM, :live_hp, (Float64(live[1]), 0.0, 0.0))
    a = exp(-2π * 30 / fs)
    g = min(1.0, WM_EAR_REF / max(WM[:ear_d], 0.1))
    m = length(live)
    y = Vector{Float64}(undef, m)
    for k in 1:m
        x = (live[k] - τp) * fs; τp = Float64(live[k])
        yp = a * (yp + x - xp); xp = x
        y[k] = g * yp / WM_SHAKE_REF
    end
    WM[:live_hp] = (τp, yp, xp)
    for (k0, E) in WM[:live_sparks]
        A = g * 0.6 * sqrt(E / WM_SPARK_REF)
        for j in 0:round(Int, 0.004fs)
            k = k0 + j; k > m && break
            y[k] += A * (2rand() - 1) * exp(-j / (0.0006fs))
        end
    end
    WM[:live_peak] = maximum(abs, y)
    s16 = [round(Int16, 32767 * clamp(v, -1.0, 1.0)) for v in y]
    b64 = base64encode(reinterpret(UInt8, s16))
    empty!(live); empty!(WM[:live_sparks])
    rate = round(Int, fs)
    for s in WM[:live_pages]
        isopen(s) || continue
        NG.Bonito.evaljs(s, NG.Bonito.js"""
            try {
                const m = window.millAudio || (window.millAudio = {t: 0, n: 0, got: 0, peak: 0});
                if (!m.ctx) {
                    m.ctx = new (window.AudioContext || window.webkitAudioContext)();
                    const wake = () => { if (m.ctx.state !== 'running') m.ctx.resume(); };
                    window.addEventListener('pointerdown', wake, true);
                    window.addEventListener('keydown', wake, true);
                }
                const ctx = m.ctx;
                const bin = atob($(b64));
                const n = bin.length >> 1;
                const buf = ctx.createBuffer(1, n, $(rate));
                const ch = buf.getChannelData(0);
                let pk = 0;
                for (let i = 0; i < n; i++) {
                    let v = bin.charCodeAt(2 * i) | (bin.charCodeAt(2 * i + 1) << 8);
                    if (v > 32767) v -= 65536;
                    ch[i] = v / 32768; pk = Math.max(pk, Math.abs(ch[i]));
                }
                m.got += 1; m.peak = pk; m.last = buf;
                if (ctx.state !== 'running') ctx.resume().catch(() => {});
                if (ctx.state === 'running') {
                    const src = ctx.createBufferSource();
                    src.buffer = buf; src.connect(ctx.destination);
                    const now = ctx.currentTime;
                    if (m.t < now + 0.03 || m.t > now + 1.5) m.t = now + 0.3;
                    src.start(m.t); m.t += buf.duration; m.n += 1;
                }
            } catch (e) { console.log('mill sound:', e); }
        """)
    end
    return nothing
end

"""
While Lumi stands at the mill (K reefs, 5 gears) the follow camera frames the whole mill from upwind and to Lumi's
side: all four sails, the post and the pots at its foot, so a reef or a gear change is seen, not just read.
"""
function wm_place_view(game)
    get(WM, :near, false) || return nothing
    c = NG.creature(game.world, "Lumi"); c === nothing && return nothing
    yaw = WM[:yaw]; yaw === nothing && return nothing
    dx, dy = cos(yaw), sin(yaw)                             # downwind
    px, py = -dy, dx
    hx = WM_AT[1] + WM_HUBX * dx; hy = WM_AT[2] + WM_HUBX * dy
    s = sign((c.pos[1] - WM_AT[1]) * px + (c.pos[2] - WM_AT[2]) * py); s == 0 && (s = 1.0)
    ux, uy = -0.75dx + 0.66s * px, -0.75dy + 0.66s * py
    n = hypot(ux, uy); ux /= n; uy /= n
    gz = get(WM, :gz, 0.0)
    eye = Point3f(hx + 9.0ux, hy + 9.0uy, gz + 2.2)
    target = Point3f(0.5(hx + WM_AT[1]), 0.5(hy + WM_AT[2]), gz + 2.5)
    # for 4 s after a reef or a gear change the mill holds the view, so the change is seen (the magnet top's slate
    # under the trestle would otherwise win whenever Lumi stands nearer to it)
    # s190: the claim's view stands closer, on the mill's open +y side (a tree stands on -y), upwind of the sails'
    # plane, so all four sails AND the works at the front wall (wheel, drum, jar) are in one frame: a press of K or 5
    # shows the canvas, the pinion and the jar change (perfectionist 187: you changed a machine you could not see)
    if game.world.t < get(WM, :claim_until, -Inf)
        mill(x, y, z) = Point3f(WM_AT[1] + x * dx - y * dy, WM_AT[2] + x * dy + y * dx, gz + z)
        return mill(WM_CLAIM_EYE...), mill(WM_CLAIM_AT...), :claim
    end
    return eye, target
end

const WM_NOTES = ("C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B")
"The note nearest `f` Hz (A4 = 440), as a musician names it."
wm_notename(f) = (n = round(Int, 12 * log2(f / 440) + 69); string(WM_NOTES[mod(n, 12)+1], fld(n, 12) - 1))

"""
The mill sings (s188): the drum's commutation note is 4 ticks a turn at its OWN solved speed, f = 4 omega / 2 pi. When
it climbs two semitones or more within 6 s (a gust taking the sails, or the pinion moved up a gear) the nearest friend
awake within 12 m hears it and names the notes. Once in 90 s at most.
"""
function wm_note!(w, G)
    d = get(WM, :drum, nothing)
    f = (G > 0 && d isa Tuple) ? 4 * d[2].ω / 2π : 0.0
    hist = get!(WM, :note_hist, Tuple{Float64,Float64}[])
    push!(hist, (w.t, f))
    filter!(x -> w.t - x[1] <= 6.0, hist)
    f < 20 && return nothing
    lo = minimum(last, hist)
    (lo < 20 || f / lo < 2^(2 / 12)) && return nothing
    w.t - get(WM, :note_said, -Inf) < 90 && return nothing
    WM[:note_said] = w.t
    empty!(hist)
    a, b = wm_notename(lo), wm_notename(f)
    NG.emit!(w, :mill_note_rose; from_hz = round(lo; digits = 1), to_hz = round(f; digits = 1), from = a, to = b,
             gear = G, rpm = round(WM[:Ω] * 30 / π; digits = 1), amps = round(WM[:dyn].I; digits = 2))
    best = nothing; bd = 12.0
    for c in w.creatures
        c.action === :sleep && continue
        dd = hypot(c.pos[1] - WM_AT[1], c.pos[2] - WM_AT[2])
        dd < bd && (best = c; bd = dd)
    end
    best === nothing || NG.say!(w, best, a == b ? "The mill's humming higher!" : "The mill went from $(a) up to $(b)!"; duration = 3.0)
    return nothing
end

"Jump in's key card by the mill: what K and 5 do, and what the sails and the dynamo are doing right now."
function wm_keys_line(game)
    get(WM, :near, false) || return nothing
    G = WM_GEARS[get(WM, :gear, 2)]
    d = get(WM, :dyn, nothing)
    now = d === nothing ? "" : string(" (", round(Int, get(WM, :Ω, 0.0) * 30 / π), " rpm, ", round(d.I; digits = 2), " A)")
    reef = ("full", "half", "quarter", "furled")[get(WM, :reef, 1)]
    "K reef the sails (now $reef)   5 pinion " * (G == 0 ? "out" : "in at $G:1") * now
end

"""
The jar on the dynamo: every WM_JAR_DT s of island time Plante.form runs one step at the mean EMF of that window
behind the dynamo's own resistance (hot coil + brushes), so the plates form, take charge or fizz by their kinetics.
The cell's voltage at that current is what the dynamo works against until the next update.
"""
function wm_jar!(w, emf, dyn, dt)
    WM[:emf_sum] = get(WM, :emf_sum, 0.0) + emf * dt
    WM[:jar_t] = get(WM, :jar_t, 0.0) + dt
    WM[:jar_t] < WM_JAR_DT && return nothing
    Δt = WM[:jar_t]; E = WM[:emf_sum] / Δt
    WM[:jar_t] = 0.0; WM[:emf_sum] = 0.0
    # Fresh plates would hold nothing however long one polarity runs (the negative never turns to spongy lead: s182),
    # so the jar on the mill is one Lumi formed by the pots first, six hourly swaps (246 mAh), and the dynamo is wired
    # the way it was formed. plante.jl has no discharge yet: this pair is FULL, so what the mill sends now goes to
    # gas until the cart draws it down (next step: discharge in plante.jl).
    if !haskey(WM, :plates)
        r0 = Plante.form(schedule = [(1.0, isodd(k) ? 1 : -1) for k in 1:6], area = WM_PLATE, dt = 30.0)
        WM[:plates] = (r0.A, r0.B); WM[:pol] = r0.pol[end]
    end
    R = Mill.coil_R(dyn) + dyn.R_ext - 0.15            # the acid's own 0.15 is the cell's R_acid below
    r = Plante.form(schedule = [(Δt / 3600, WM[:pol])], E_src = max(E, 1e-6), R_src = R, area = WM_PLATE, R_acid = 0.15,
                    dt = Δt, plates = WM[:plates])
    I = r.I[end]
    # the cell's own EMF + overpotentials at this current; never below the formed couple's rest potential (PbO2/PbSO4
    # minus Pb/PbSO4 = 2.05 V): pure Tafel has no rest potential, so a weak source would drag the solved V down with it
    k = Plante.Kin()
    WM[:Ecell] = max(r.V[end] - I * 0.15, k.E_s - k.E_n)
    WM[:Ah] = get(WM, :Ah, 0.0) + I * Δt / 3600
    WM[:held] = Plante.capacity(r)
    gas = (r.O2[end] + r.H2[end]) * 22.4e3              # cm3/s of gas at STP
    WM[:gas] = gas
    charging = I > 0.02
    if charging != get(WM, :charging, false)
        WM[:charging] = charging
        NG.emit!(w, charging ? :jar_charging : :jar_quiet; amps = round(I; digits = 2), held_mAh = round(1000WM[:held]; digits = 1),
                 fizz_cm3_min = round(60gas; digits = 2))
    end
    hot = Mill.hot_spot(dyn) > 105
    if hot != get(WM, :coil_hot, false)
        WM[:coil_hot] = hot
        hot && NG.emit!(w, :coil_scorching; hot_C = round(Mill.hot_spot(dyn); digits = 1), amps = round(dyn.I; digits = 2))
    end
    return nothing
end

function NG.stop!(::WindmillSys, game)
    game.stage === nothing && return
    for p in copy(game.stage.scene.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "windmill_") && delete!(game.stage.scene, p)
    end
    delete!(WM, :built)
    isdefined(Main, :LOCAL_CAMS) && delete!(Main.LOCAL_CAMS, "windmill")
    isdefined(Main, :EXTRA_SOLIDS) && delete!(Main.EXTRA_SOLIDS, "windmill")
end

register!(WindmillSys())

