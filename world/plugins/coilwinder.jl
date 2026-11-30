# s224: the island's first coil winder, beside the brush rail. An iron pole piece between two oak cheeks turns once a
# second while a hand walks the copper wire along it; the wire lands turn by turn where it really lies. The winding is
# solved by physics/windrod.jl (3D XPBD wire: inextensible copper segments, bending, its own weight, contact with the
# core and the cheeks and with itself, a spool that pays out only when the wire is pulled taut): 10 s of it at
# dt 0.2 ms gave 9.9 turns, 26 mOhm (data/windcoil.jls, made by the s224 session run). That solve runs at a third of
# real time on the CPU, so the game plays the solved frames (the brush drums' way with their solved tables) until the
# GPU kernel lets it run live: wind 10 s, rest, unwind (the same frames backwards: the wire comes off the way it went
# on), rest. Every node is drawn where the solver put it, turned with the core.
using GeometryBasics, Makie, LinearAlgebra, Serialization
isdefined(Main, :COILWINDER) || Core.eval(Main, :(const COILWINDER = Dict{Symbol,Any}()))
const NG = NeverendingGame
const CW = Main.COILWINDER

const CW_AT = (8.05f0, -14.78f0)            # 0.57 m north of the brush rail
const CW_H = 0.09f0                          # axle height above the sand
const CW_FILE = joinpath(NG.game_root(), "world", "data", "windcoil.jls")   # the published copy runs from world/live/plugins
const CW_CYCLE = (10.0, 25.0, 35.0, 42.0)    # wound by, rests until, unwound by, rests until (s)

struct CoilWinder <: System end

cw_rot(p, a) = Point3f(p[1], p[2] * cos(a) - p[3] * sin(a), p[2] * sin(a) + p[3] * cos(a))

function cw_build!(game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "coilw_") && delete!(sc, p)
    end
    haskey(CW, :data) || (CW[:data] = deserialize(CW_FILE))
    D = CW[:data]
    g = NG.ground(w.island, CW_AT)[3]
    c = Point3f(CW_AT[1], CW_AT[2], g + CW_H); CW[:c] = c
    oak = NG.Hikari.Principled(base_color = (0.42, 0.28, 0.16), roughness = 0.75)
    iron = NG.Hikari.Principled(base_color = (0.3, 0.3, 0.32), metallic = 1.0, roughness = 0.45)
    cu = NG.Hikari.Conductor(ior = (0.27f0, 0.68f0, 1.22f0), extinction = (3.6f0, 2.6f0, 2.3f0), roughness = 0.2f0)
    wood(r, nm) = mesh!(sc, GeometryBasics.normal_mesh(r); color = RGBf(0.42, 0.28, 0.16), material = oak, name = nm)
    wood(Rect3f(Vec3f(c[1] - 0.07f0, c[2] - 0.05f0, g - 0.01f0), Vec3f(0.14f0, 0.10f0, 0.015f0)), :coilw_base)
    for sx in (-1f0, 1f0)
        wood(Rect3f(Vec3f(c[1] + sx * 0.045f0 - 0.006f0, c[2] - 0.01f0, g), Vec3f(0.012f0, 0.02f0, CW_H + 0.012f0)), Symbol("coilw_post", sx > 0 ? "R" : "L"))
    end
    turning = Any[]
    core = GeometryBasics.normal_mesh(Cylinder(Point3f(D.xmin, 0, 0), Point3f(D.xmax, 0, 0), Float32(D.Rc)))
    push!(turning, mesh!(sc, core; color = RGBf(0.3, 0.3, 0.32), material = iron, name = :coilw_core))
    for (j, x) in enumerate((D.xmin, D.xmax))
        ch = GeometryBasics.normal_mesh(Cylinder(Point3f(x - 0.002f0, 0, 0), Point3f(x + 0.002f0, 0, 0), 0.024f0))
        push!(turning, mesh!(sc, ch; color = RGBf(0.42, 0.28, 0.16), material = oak, name = Symbol("coilw_cheek", j)))
    end
    sh = GeometryBasics.normal_mesh(Cylinder(Point3f(-0.05f0, 0, 0), Point3f(0.05f0, 0, 0), 0.003f0))
    push!(turning, mesh!(sc, sh; color = RGBf(0.3, 0.3, 0.32), material = iron, name = :coilw_shaft))
    # the crank the hand turns: an oak arm on the shaft's east end and a round handle (it turns with the core)
    arm = GeometryBasics.normal_mesh(Rect3f(Point3f(0.052f0, -0.005f0, -0.004f0), Vec3f(0.008f0, 0.042f0, 0.008f0)))
    push!(turning, mesh!(sc, arm; color = RGBf(0.42, 0.28, 0.16), material = oak, name = :coilw_crankarm))
    hd = GeometryBasics.normal_mesh(Cylinder(Point3f(0.056f0, 0.034f0, 0), Point3f(0.085f0, 0.034f0, 0), 0.0045f0))
    push!(turning, mesh!(sc, hd; color = RGBf(0.42, 0.28, 0.16), material = oak, name = :coilw_handle))
    CW[:turning] = turning; CW[:v] = 2
    CW[:N] = maximum(length, D.frames)
    CW[:wire] = meshscatter!(sc, fill(c, CW[:N]); markersize = Float32(D.r) * 1.15f0, color = RGBf(0.72, 0.38, 0.2),
                             material = cu, name = :coilw_wire)
    CW[:t] = CW_CYCLE[1] + 0.5; CW[:scene] = sc          # start at the wound rest: a fresh game or a still sees the coil
    cw_show!(length(D.frames), D.ω * (length(D.frames) - 1) / 30)
end

"Draw solved frame `k` with the core turned by `θ`."
function cw_show!(k, θ)
    D = CW[:data]; c = CW[:c]; f = D.frames[k]; N = CW[:N]
    pts = Vector{Point3f}(undef, N)
    for i in 1:N
        pts[i] = c + cw_rot(f[min(i, length(f))], Float32(θ))
    end
    Makie.update!(CW[:wire]; arg1 = pts)
    q = Makie.qrotation(Vec3f(1, 0, 0), Float32(θ))
    for p in CW[:turning]
        Makie.rotate!(p, q); Makie.translate!(p, Vec3f(c...))
    end
    CW[:turns] = D.info[k][1]; CW[:ohm] = D.info[k][2]
end

function NG.step!(::CoilWinder, game, dt)
    game.stage === nothing && return
    (get(CW, :scene, nothing) === game.stage.scene && get(CW, :v, 0) == 2) || cw_build!(game)   # v2: the crank
    D = CW[:data]; nf = length(D.frames)
    t = mod(CW[:t] + Float64(dt), CW_CYCLE[4]); CW[:t] = t
    a, b, u, e = CW_CYCLE
    tw = t < a ? t : t < b ? a : t < u ? a - (t - b) * a / (u - b) : 0.0   # time along the solved winding
    k = clamp(1 + floor(Int, tw * 30), 1, nf)
    k == get(CW, :k, 0) && return
    CW[:k] = k
    cw_show!(k, D.ω * (k - 1) / 30)
    t < a && (CW[:said] = false)
    if k == nf && !get(CW, :said, false)
        CW[:said] = true
        NG.emit!(game.world, :coil_wound; turns = round(D.info[k][1], digits = 1), mohm = round(1e3 * D.info[k][2], digits = 1))
    end
    return nothing
end

register!(CoilWinder())
