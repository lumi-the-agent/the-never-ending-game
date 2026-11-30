# s224: the island's first coil winder, beside the brush rail. An iron pole piece between two oak cheeks turns once a
# second while a hand walks the copper wire along it; the wire lands turn by turn where it really lies. The winding is
# solved by physics/windrod.jl (3D XPBD wire: inextensible copper segments, bending, its own weight, contact with the
# core and the cheeks and with itself, a spool that pays out only when the wire is pulled taut). That solve runs at a
# third of real time on the CPU, so the game plays the solved frames (the brush drums' way with their solved tables)
# until the GPU kernel lets it run live: wind 10 s, rest, unwind (the same frames backwards), rest.
# s226: TWO winders side by side, the same core and wire, two hands: the careful one walks the guide one wire
# diameter (0.8 mm) a turn and lays the turns side by side (data/windcoil.jls, s224), the careless one walks 6 mm a
# turn and lays an open helix with gaps (data/windcoil-fast.jls, tools/windcoil_solve.jl). Each draws its wire off
# a real supply spool below: the spool turns by exactly the copper the solve pulled onto the core (nodes x 1.2 mm /
# spool radius), and the free wire runs from the spool up to the hand's guide where the solve holds it.
using GeometryBasics, Makie, LinearAlgebra, Serialization
isdefined(Main, :COILWINDER) || Core.eval(Main, :(const COILWINDER = Dict{Symbol,Any}()))
const NG = NeverendingGame
const CW = Main.COILWINDER

const CW_AT = (8.05f0, -14.78f0)            # 0.57 m north of the brush rail
const CW_H = 0.09f0                          # axle height above the sand
const CW_DATA = joinpath(NG.game_root(), "world", "data")   # the published copy runs from world/live/plugins
const CW_WINDERS = (("windcoil.jls", 0f0), ("windcoil-fast.jls", 0.17f0))   # careful hand, careless hand 17 cm east
const CW_CYCLE = (10.0, 25.0, 35.0, 42.0)    # wound by, rests until, unwound by, rests until (s)
const CW_SPOOL_R = 0.011f0; const CW_SPOOL_DY = -0.045f0; const CW_SPOOL_Z = 0.03f0   # supply spool: radius, offset
const CW_LEAD = 24                           # beads of free wire from the spool up to the hand

struct CoilWinder <: System end

"A unique plot name: two winders build the same parts."
cw_nm(s) = (CW[:nid] = get(CW, :nid, 0) + 1; Symbol(s, "_", CW[:nid]))

cw_rot(p, a) = Point3f(p[1], p[2] * cos(a) - p[3] * sin(a), p[2] * sin(a) + p[3] * cos(a))

function cw_build_one!(sc, w, file, dx)
    D = deserialize(joinpath(CW_DATA, file))
    at = (CW_AT[1] + dx, CW_AT[2])
    g = NG.ground(w.island, at)[3]
    c = Point3f(at[1], at[2], g + CW_H)
    oak = NG.Hikari.Principled(base_color = (0.42, 0.28, 0.16), roughness = 0.75)
    iron = NG.Hikari.Principled(base_color = (0.3, 0.3, 0.32), metallic = 1.0, roughness = 0.45)
    cu = NG.Hikari.Conductor(ior = (0.27f0, 0.68f0, 1.22f0), extinction = (3.6f0, 2.6f0, 2.3f0), roughness = 0.2f0)
    wood(r, nm) = mesh!(sc, GeometryBasics.normal_mesh(r); color = RGBf(0.42, 0.28, 0.16), material = oak, name = cw_nm(nm))
    wood(Rect3f(Vec3f(c[1] - 0.07f0, c[2] - 0.07f0, g - 0.01f0), Vec3f(0.14f0, 0.12f0, 0.015f0)), :coilw_base)
    for sx in (-1f0, 1f0)
        wood(Rect3f(Vec3f(c[1] + sx * 0.045f0 - 0.006f0, c[2] - 0.01f0, g), Vec3f(0.012f0, 0.02f0, CW_H + 0.012f0)), Symbol("coilw_post", sx > 0 ? "R" : "L"))
        # the spool's two little uprights, its axle along x like the core's
        wood(Rect3f(Vec3f(c[1] + sx * 0.03f0 - 0.004f0, c[2] + CW_SPOOL_DY - 0.006f0, g), Vec3f(0.008f0, 0.012f0, CW_SPOOL_Z + 0.004f0)), :coilw_spoolpost)
    end
    turning = Any[]
    core = GeometryBasics.normal_mesh(Cylinder(Point3f(D.xmin, 0, 0), Point3f(D.xmax, 0, 0), Float32(D.Rc)))
    push!(turning, mesh!(sc, core; color = RGBf(0.3, 0.3, 0.32), material = iron, name = cw_nm(:coilw_core)))
    for (j, x) in enumerate((D.xmin, D.xmax))
        ch = GeometryBasics.normal_mesh(Cylinder(Point3f(x - 0.002f0, 0, 0), Point3f(x + 0.002f0, 0, 0), 0.024f0))
        push!(turning, mesh!(sc, ch; color = RGBf(0.42, 0.28, 0.16), material = oak, name = cw_nm(Symbol("coilw_cheek", j))))
    end
    sh = GeometryBasics.normal_mesh(Cylinder(Point3f(-0.05f0, 0, 0), Point3f(0.05f0, 0, 0), 0.003f0))
    push!(turning, mesh!(sc, sh; color = RGBf(0.3, 0.3, 0.32), material = iron, name = cw_nm(:coilw_shaft)))
    arm = GeometryBasics.normal_mesh(Rect3f(Point3f(0.052f0, -0.005f0, -0.004f0), Vec3f(0.008f0, 0.042f0, 0.008f0)))
    push!(turning, mesh!(sc, arm; color = RGBf(0.42, 0.28, 0.16), material = oak, name = cw_nm(:coilw_crankarm)))
    hd = GeometryBasics.normal_mesh(Cylinder(Point3f(0.056f0, 0.034f0, 0), Point3f(0.085f0, 0.034f0, 0), 0.0045f0))
    push!(turning, mesh!(sc, hd; color = RGBf(0.42, 0.28, 0.16), material = oak, name = cw_nm(:coilw_handle)))
    # the supply spool: oak flanges and hub, a fat roll of copper on it, a spoke on each flange so you see it turn
    sc0 = c + Point3f(0, CW_SPOOL_DY, CW_SPOOL_Z - CW_H)
    spool = Any[]
    for x in (-0.024f0, 0.02f0)
        fl = GeometryBasics.normal_mesh(Cylinder(Point3f(x, 0, 0), Point3f(x + 0.004f0, 0, 0), CW_SPOOL_R + 0.007f0))
        push!(spool, mesh!(sc, fl; color = RGBf(0.42, 0.28, 0.16), material = oak, name = cw_nm(:coilw_spoolflange)))
        sp = GeometryBasics.normal_mesh(Rect3f(Point3f(x - 0.0015f0, -0.002f0, 0), Vec3f(0.0015f0, 0.004f0, CW_SPOOL_R + 0.006f0)))
        push!(spool, mesh!(sc, sp; color = RGBf(0.2, 0.12, 0.06), material = oak, name = cw_nm(:coilw_spoolspoke)))
    end
    roll = GeometryBasics.normal_mesh(Cylinder(Point3f(-0.02f0, 0, 0), Point3f(0.02f0, 0, 0), CW_SPOOL_R))
    push!(spool, mesh!(sc, roll; color = RGBf(0.72, 0.38, 0.2), material = cu, name = cw_nm(:coilw_spoolroll)))
    N = maximum(length, D.frames)
    wire = meshscatter!(sc, fill(c, N + CW_LEAD); markersize = Float32(D.r) * 1.15f0, color = RGBf(0.72, 0.38, 0.2),
                        material = cu, name = cw_nm(:coilw_wire))
    return Dict{Symbol,Any}(:data => D, :c => c, :sc0 => sc0, :turning => turning, :spool => spool, :wire => wire, :N => N, :k => 0)
end

function cw_build!(game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "coilw_") && delete!(sc, p)
    end
    CW[:winders] = [cw_build_one!(sc, w, f, dx) for (f, dx) in CW_WINDERS]
    CW[:t] = get(CW, :t, CW_CYCLE[1] + 0.5); CW[:scene] = sc; CW[:v] = 3   # s227: keep a clock a film set (setup runs BEFORE this build; it reset t=0 to the wound rest, the s226 film froze)
    for W in CW[:winders]
        nf = length(W[:data].frames); cw_show!(W, nf, W[:data].ω * (nf - 1) / 30)
    end
end

"Draw winder W at solved frame `k` with the core turned by `θ`; the spool turns by the copper pulled off it."
function cw_show!(W, k, θ)
    D = W[:data]; c = W[:c]; f = D.frames[k]; N = W[:N]
    pts = Vector{Point3f}(undef, N + CW_LEAD)
    for i in 1:N
        pts[i] = c + cw_rot(f[min(i, length(f))], Float32(θ))
    end
    # the free wire: from the hand's end (the solve's last node) down to the top of the spool roll, a slight sag
    h = pts[length(f)]; s = W[:sc0] + Point3f(h[1] - c[1], 0, CW_SPOOL_R + Float32(D.r))
    for j in 1:CW_LEAD
        u = Float32(j / (CW_LEAD + 1))
        pts[N + j] = h + u * (s - h) - Point3f(0, 0, 0.004f0 * 4u * (1 - u))
    end
    Makie.update!(W[:wire]; arg1 = pts)
    q = Makie.qrotation(Vec3f(1, 0, 0), Float32(θ))
    for p in W[:turning]
        Makie.rotate!(p, q); Makie.translate!(p, Vec3f(c...))
    end
    paid = (length(f) - length(D.frames[1])) * 1.2f-3              # the solve's segment length: copper pulled on
    qs = Makie.qrotation(Vec3f(1, 0, 0), -paid / CW_SPOOL_R)
    for p in W[:spool]
        Makie.rotate!(p, qs); Makie.translate!(p, Vec3f(W[:sc0]...))
    end
    W[:turns] = D.info[k][1]; W[:ohm] = D.info[k][2]
end

function NG.step!(::CoilWinder, game, dt)
    game.stage === nothing && return
    (get(CW, :scene, nothing) === game.stage.scene && get(CW, :v, 0) == 3) || cw_build!(game)   # v3: two hands, spools
    t = mod(CW[:t] + Float64(dt), CW_CYCLE[4]); CW[:t] = t
    a, b, u, e = CW_CYCLE
    tw = t < a ? t : t < b ? a : t < u ? a - (t - b) * a / (u - b) : 0.0   # time along the solved winding
    for (j, W) in enumerate(CW[:winders])
        D = W[:data]; nf = length(D.frames)
        k = clamp(1 + floor(Int, tw * 30), 1, nf)
        k == W[:k] && continue
        W[:k] = k
        cw_show!(W, k, D.ω * (k - 1) / 30)
        t < a && (W[:said] = false)
        if k == nf && !get(W, :said, false)
            W[:said] = true
            NG.emit!(game.world, :coil_wound; hand = j == 1 ? "careful" : "careless", turns = round(D.info[k][1], digits = 1),
                     mohm = round(1e3 * D.info[k][2], digits = 1))
        end
    end
    return nothing
end

register!(CoilWinder())
