# Three drums on the brush rail (s216, project motorbench, idea "Rock the brushes until it wakes"). Beside the motor bench
# three iron drums sit on oak posts, each with a split copper ring and two carbon brushes, each fed by the same 2 V
# (1 ohm, 40 turns). They differ only in how they were built: one coil with the brushes on the neutral line, one coil
# with the brushes turned 60 degrees, two coils (Siemens' drum). Every 8 s all three are let go from the same rest angle
# (30 degrees). Nothing here picks the outcome: the torque per ampere-turn, the cogging and the armature's own pull come
# from the Newton field solve of physics/motor2d.jl (tables physics/data/brushes-s216.jls, 10-degree steps), a coil
# carries current only while each brush sits on one copper half (Motor2D.commutated), the back-EMF is the same dλ/dθ
# times ω, and the drum (J = m r^2/2 of iron) turns against 2 mNm of bearing friction. What happens: the first sticks
# in its dead spot, the turned one creeps backwards and sticks, the two-coil drum wakes and runs up to ~700 rpm.
using GeometryBasics, Makie, LinearAlgebra, Serialization, Random
isdefined(Main, :BRUSHDRUMS) || Core.eval(Main, :(const BRUSHDRUMS = Dict{Symbol,Any}()))
const NG = NeverendingGame
const BD = Main.BRUSHDRUMS

const BD_SPOT = (8.05f0, -15.35f0)     # s217: on open sand south of the sundial (s216 spot was inside the agaves)
const BD_BUILDS = ["one coil, brushes right", "one coil, brushes turned 60", "two coils"]
const BD_BRUSH = [0.0, deg2rad(60), 0.0]
const BD_TH0 = deg2rad(30)
const BD_PERIOD = 8.0
const BD_R = 0.032f0; const BD_L = 0.052f0; const BD_H = 0.16f0
const BD_J = 0.5 * 7870 * pi * 0.032^2 * 0.052 * 0.032^2
const BD_V = 2.0; const BD_RES = 1.0; const BD_N = 40; const BD_FC = 0.002

struct BrushDrums <: System end

function bd_table(t, θ)
    x = mod(θ, pi) / deg2rad(10); i = floor(Int, x); f = x - i
    (1 - f) * t[mod(i, 18) + 1] + f * t[mod(i + 1, 18) + 1]
end

function bd_load!()
    haskey(BD, :tab) && haskey(BD, :kt) && haskey(BD, :arm) && return
    d = deserialize(joinpath(@__DIR__, "..", "physics", "data", "brushes-s216.jls"))
    BD[:tab] = (cog = Vector{Float64}(d.cog), drive = Dict(k => Vector{Float64}(v) for (k, v) in d.drive))
    BD[:ks] = Dict(k => Vector{Float64}(v) for (k, v) in d.ks)   # the armature's own pull on the drum, N m per (A-turn)^2
    # s217, the rocker: the one-coil tables are the coil's own torque per ampere-turn kt(θ) times the commutator's sign
    # c(θ, β). Recover kt where the right brushes conduct (the 60-degree table fills their gap) and multiply by c at any β:
    # rebuilds the 60-degree table exactly at every grid angle (checked s217).
    θs = deg2rad.(0:10:170); r = BD[:tab].drive[BD_BUILDS[1]]; s6 = BD[:tab].drive[BD_BUILDS[2]]
    kr = BD[:ks][BD_BUILDS[1]]; k6 = BD[:ks][BD_BUILDS[2]]
    BD[:kt] = [bd_comm(θ, 0.0) != 0 ? r[i] / bd_comm(θ, 0.0) : s6[i] / bd_comm(θ, BD_BRUSH[2]) for (i, θ) in enumerate(θs)]
    BD[:ks1] = [bd_comm(θ, 0.0) != 0 ? kr[i] : k6[i] for (i, θ) in enumerate(θs)]
    # s218, 'build the armature where you like': drum 1's second coil placed by hand. Torque per build from the Newton
    # field solve of Motor2D with Geo(coil_at, coil_seg, coil_wind), N m at NI 80 per coil, θ 0..165 every 15 degrees.
    a = deserialize(joinpath(@__DIR__, "..", "physics", "data", "armature-builds-s218.jls"))
    BD[:arm] = Dict(k => v ./ 1000 for (k, v) in a.mNm)
    return
end

const BD_ARM = ["one coil", "two, 90 deg apart", "second coil crooked at 40 deg", "second coil wound backwards",
                "second coil soldered to the first's rings"]
const BD_ARM_SAY = ["One coil, nothing else.", "Second coil a quarter turn round.", "Second coil on crooked, 40 degrees round.",
                    "Second coil wound the wrong way.", "Second coil soldered to the first coil's rings."]
const BD_COIL = Makie.Keyboard.c
const BD_ARM_AT = [0.0, pi / 2, deg2rad(40), pi / 2, pi / 2]      # where each build's second coil sits on the drum

"Interpolate a table of 12 values over half a turn (15-degree steps)."
function bd_table15(t, θ)
    x = mod(θ, pi) / deg2rad(15); i = floor(Int, x); f = x - i
    (1 - f) * t[mod(i, 12) + 1] + f * t[mod(i + 1, 12) + 1]
end

"Motor2D.commutated for one coil: brushes (half-width 0.12 rad) at β, ring gaps (0.06) at θ: -1, 0 (open) or 1."
bd_comm(φ, β; w = 0.18) = (ψ = mod(φ - β, 2pi); d = min(ψ, abs(ψ - pi), 2pi - ψ); d < w ? 0 : (ψ <= pi ? 1 : -1))

"One drum's step: torque from the solved tables, current from the brushes and back-EMF, friction in the bearings."
function bd_step(name, θ, ω, h; V = BD_V, R = BD_RES, τx = 0.0)
    tab = BD[:tab]
    b = get(BD, :arm_build, 0)::Int
    if name == BD_BUILDS[1] && b == BD_SEAT_BUILD          # s219: the coil the player seated; the pawl holds until solved
        tab = bd_seat_table()
        tab === nothing && return (θ, 0.0, 0.0)
        kd = bd_table15(tab, θ) / 80
        I = (V - BD_N * kd * ω) / R
        return bd_advance(θ, ω, kd * BD_N * I + τx, h, I)
    end
    if name == BD_BUILDS[1] && b > 0                       # s218: drum 1 with the player's second coil (brushes straight)
        kd = bd_table15(BD[:arm][BD_ARM[b]], θ) / 80       # N m per ampere-turn: the solved torque at NI 80 per coil
        I = (V - BD_N * kd * ω) / R                # back-EMF from the same dλ/dθ (energy)
        return bd_advance(θ, ω, kd * BD_N * I + τx, h, I)
    end
    if name == BD_BUILDS[1]                                # the rocker drum: brushes at the live angle BD[:beta]
        c = bd_comm(mod(θ, pi), BD[:beta])
        kd = bd_table(BD[:kt], θ) * c
        I = kd == 0 ? 0.0 : (V - BD_N * kd * ω) / R
        X = BD_N * I
        τ = bd_table(tab.cog, θ) + kd * X + bd_table(BD[:ks1], θ) * abs(c) * X^2
        return bd_advance(θ, ω, τ + τx, h, I)
    end
    kd = bd_table(tab.drive[name], θ)
    I = kd == 0 ? 0.0 : (V - BD_N * kd * ω) / R
    X = BD_N * I
    τ = bd_table(tab.cog, θ) + kd * X + bd_table(BD[:ks][name], θ) * X^2
    return bd_advance(θ, ω, τ + τx, h, I)
end

function bd_advance(θ, ω, τ, h, I)
    if ω == 0 && abs(τ) <= BD_FC
        return θ, 0.0, I
    end
    ω2 = ω + (τ - BD_FC * sign(ω == 0 ? τ : ω)) / BD_J * h
    ω != 0 && sign(ω2) != sign(ω) && (ω2 = 0.0)
    return θ + ω2 * h, ω2, I
end

# s220 'Turn the shaft by hand and the same motor lights a wire': ' (apostrophe) takes drum 1 off the 2 V cell and puts a thin iron
# wire across its brushes instead; holding ; cranks the shaft. The same solved torque per ampere-turn kd(θ) that drives the
# drum now gives its EMF, N kd ω, so I = -N kd ω / (R_coil + R_wire(T)) and the current brakes the crank by kd N I. The
# wire heats by I^2 R and cools by radiation and air; iron's resistivity climbs ~10x when hot (CRC table below), so a
# glowing wire takes a bigger share of the power. Past 1811 K it melts and the circuit opens (' strings a new one).
const BD_WIRE_D = 1.0e-4; const BD_WIRE_L = 0.02               # a 0.1 mm iron wire, 2 cm between two brass posts
const BD_WIRE_A = pi * BD_WIRE_D^2 / 4; const BD_WIRE_S = pi * BD_WIRE_D * BD_WIRE_L
const BD_WIRE_MC = 7870 * BD_WIRE_A * BD_WIRE_L * 450          # J/K: iron's density times specific heat
const BD_FE_T = [300.0, 500, 700, 900, 1000, 1100, 1200, 1300, 1500, 1811]                 # K
const BD_FE_RHO = [0.10, 0.23, 0.42, 0.68, 0.86, 1.05, 1.12, 1.16, 1.22, 1.30] .* 1e-6     # Ω m (pure iron, CRC)
const BD_HAND_TAU = 0.03; const BD_HAND_P = 2.5                 # a wing on a 3 cm crank: 30 mN m, at most 2.5 W
const BD_GLOW_T = [800.0, 950, 1100, 1250, 1400, 1550, 1700]    # glow steps (K), dull red .. yellow-white
const BD_T0 = 293.0
const BD_GEN = Makie.Keyboard.apostrophe; const BD_CRANK = Makie.Keyboard.semicolon   # G flies, H stamps a mould on sand

function bd_rho_fe(T)
    T <= BD_FE_T[1] && return BD_FE_RHO[1]
    i = min(searchsortedlast(BD_FE_T, T), length(BD_FE_T) - 1)
    f = clamp((T - BD_FE_T[i]) / (BD_FE_T[i + 1] - BD_FE_T[i]), 0, 1)
    (1 - f) * BD_FE_RHO[i] + f * BD_FE_RHO[i + 1]
end
bd_wire_R(T) = bd_rho_fe(T) * BD_WIRE_L / BD_WIRE_A

"Heat the wire for h seconds at current I: Joule heating against radiation (ε 0.35, oxidised iron) and air (h 80 W/m²K, a thin wire)."
function bd_wire_heat(T, I, h)
    P = I^2 * bd_wire_R(T)
    loss = 0.35 * 5.670e-8 * BD_WIRE_S * (T^4 - BD_T0^4) + 80 * BD_WIRE_S * (T - BD_T0)
    return T + (P - loss) / BD_WIRE_MC * h
end

"Blackbody-ish glow of hot iron: colour and emission strength at temperature T (Planck at 650 nm, relative to 1000 K)."
function bd_glow(T)
    x = clamp((T - 800) / 900, 0, 1)
    col = (1.0, 0.18 + 0.62 * x, 0.04 + 0.5 * x^2)
    planck(T) = 1 / (exp(1.4388e-2 / (650e-9 * T)) - 1)
    return col, min(400.0, 40 * planck(T) / planck(1000.0))   # capped: at 1450 K Planck says x1000 and it burns out white
end

"Show the wire as it is: grey and cold, one glow step when hot, nothing once it has melted."
function bd_wire_show!(T, ok)
    haskey(BD, :glows) || return
    i = ok ? searchsortedlast(BD_GLOW_T, T) : 0
    for (j, p) in enumerate(BD[:glows])
        (j == i) == p.visible[] || (p.visible[] = j == i)
    end
    c = ok && i == 0
    BD[:wire_cold].visible[] == c || (BD[:wire_cold].visible[] = c)
end

"Hand torque on the crank: up to 30 mN m, no more than 2.5 W."
bd_hand(ω) = min(BD_HAND_TAU, BD_HAND_P / max(abs(ω), 1e-3))

bd_mat(c, r) = NG.Hikari.Diffuse(color = c, roughness = r)

"One coil side lying along the drum at angle a: two layers of round copper wire (1.4 mm drawn), side by side, so it reads as winding."
function bd_coilside(a, r; len = BD_L + 0.008f0, n = 6, wr = 0.0012f0)
    q = Makie.qrotation(Vec3f(1, 0, 0), a)
    parts = GeometryBasics.Mesh[]
    for layer in 0:1, i in 1:(n - layer)
        y = (i - (n - layer + 1) / 2) * 2.1f0 * wr
        z = r + wr + layer * 1.8f0 * wr
        m = GeometryBasics.normal_mesh(Tesselation(Cylinder(Point3f(-len / 2, y, z), Point3f(len / 2, y, z), wr), 10))
        push!(parts, GeometryBasics.normal_mesh(GeometryBasics.Mesh([Point3f(q * Vec3f(v...)) for v in GeometryBasics.coordinates(m)], GeometryBasics.faces(m))))
    end
    return merge(parts)
end

function bd_name(base)
    n = get(BD, :nplot, 0) + 1
    BD[:nplot] = n
    return Symbol("brushdrums_", base, "_", n)
end

function bd_ensure!(game)
    # s219: BD outlives a game in the film worker; a new game's scene had no drums (s218 close film = only sand)
    haskey(BD, :plots) && get(BD, :scene, nothing) === game.stage.scene && get(BD, :v, 0) == 225 && return
    bd_load!()
    BD[:brush1] = Any[]
    sc = game.stage.scene
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "brushdrums_") && delete!(sc, p)
    end
    g = NG.ground(game.world.island, BD_SPOT)
    # s217: the plank sits on the highest sand under it (the slope buried its west end and the left drum's posts)
    gz = maximum(NG.ground(game.world.island, (BD_SPOT[1] + Float32(x), BD_SPOT[2] + Float32(y)))[3] for x in -0.5:0.1:0.5, y in -0.18:0.09:0.18)
    g = Point3f(g[1], g[2], gz)
    plots = Any[]; centres = Point3f[]
    oak = (0.45, 0.30, 0.17); iron = (0.22, 0.22, 0.24); copper = (0.72, 0.38, 0.20); carbon = (0.08, 0.08, 0.08)
    # one oak plank under all three
    board = GeometryBasics.normal_mesh(Rect3f(Point3f(g[1] - 0.5f0, g[2] - 0.18f0, g[3]), Vec3f(1.0f0, 0.36f0, 0.03f0)))
    push!(plots, mesh!(sc, board; color = RGBf(oak...), name = bd_name("board"), material = bd_mat(oak, 0.7f0)))
    for k in 1:3
        c = Point3f(g[1] - 0.33f0 + 0.33f0 * (k - 1), g[2], g[3] + 0.03f0 + BD_H)
        push!(centres, c)
        for sx in (-1, 1)                                   # two oak posts holding the shaft
            post = GeometryBasics.normal_mesh(Rect3f(Point3f(c[1] + sx * 0.075f0 - 0.01f0, c[2] - 0.015f0, g[3] + 0.03f0),
                                                     Vec3f(0.02f0, 0.03f0, BD_H + 0.01f0)))
            push!(plots, mesh!(sc, post; color = RGBf(oak...), name = bd_name("post"), material = bd_mat(oak, 0.7f0)))
        end
        # the brushes: carbon blocks pressing on the ring at angle β and β + π (fixed)
        β = Float32(k == 1 ? get(BD, :beta, 0.0) : BD_BRUSH[k])
        for s in (0f0, Float32(pi))
            a = β + s; dir = Vec3f(0, sin(a), -cos(a))     # the rotor's (y, z) plane, angle from -z like motor2d's sides
            m = GeometryBasics.normal_mesh(Rect3f(Point3f(-0.006f0, -0.004f0, -0.004f0), Vec3f(0.012f0, 0.008f0, 0.016f0)))
            p = mesh!(sc, m; color = RGBf(carbon...), name = bd_name("brush"), material = bd_mat(carbon, 0.9f0))
            Makie.rotate!(p, Makie.qrotation(Vec3f(1, 0, 0), a + Float32(pi)))
            Makie.translate!(p, Vec3f(c + Point3f(BD_RX, 0, 0) + (BD_RO + 0.004f0) * dir))   # s225: on the split ring
            push!(plots, p)
            k == 1 && push!(get!(BD, :brush1, Any[]), (p, s, c))
        end
    end
    # s217: a moving-coil ammeter behind each drum, facing south: white face, black ticks, red needle (0..2.5 A)
    needles = Any[]
    for k in 1:3
        c = centres[k]; d = Point3f(c[1], c[2] + 0.11f0, c[3] + 0.01f0)
        face = GeometryBasics.normal_mesh(Cylinder(d + Point3f(0, 0.004f0, 0), d, 0.045f0))
        push!(plots, mesh!(sc, face; color = RGBf(0.93, 0.9, 0.82), name = bd_name("dialface"), material = bd_mat((0.93, 0.9, 0.82), 0.5f0)))
        case = GeometryBasics.normal_mesh(Cylinder(d + Point3f(0, 0.02f0, 0), d + Point3f(0, 0.0045f0, 0), 0.05f0))
        push!(plots, mesh!(sc, case; color = RGBf(oak...), name = bd_name("dialcase"), material = bd_mat(oak, 0.6f0)))
        stand = GeometryBasics.normal_mesh(Rect3f(Point3f(d[1] - 0.01f0, d[2] + 0.005f0, g[3] + 0.03f0), Vec3f(0.02f0, 0.015f0, d[3] - g[3] - 0.03f0)))
        push!(plots, mesh!(sc, stand; color = RGBf(oak...), name = bd_name("dialstand"), material = bd_mat(oak, 0.7f0)))
        for a in range(-1.05f0, 1.05f0; length = 6)            # ticks at 0, 0.5, ... 2.5 A
            tk = GeometryBasics.normal_mesh(Rect3f(Point3f(-0.0012f0, -0.001f0, 0.032f0), Vec3f(0.0024f0, 0.001f0, 0.009f0)))
            p = mesh!(sc, tk; color = RGBf(0.05, 0.05, 0.05), name = bd_name("tick"), material = bd_mat((0.05, 0.05, 0.05), 0.8f0))
            Makie.rotate!(p, Makie.qrotation(Vec3f(0, 1, 0), a)); Makie.translate!(p, Vec3f(d...) - Vec3f(0, 0.0005f0, 0.012f0))
            push!(plots, p)
        end
        nm = GeometryBasics.normal_mesh(Rect3f(Point3f(-0.0012f0, -0.002f0, 0f0), Vec3f(0.0024f0, 0.0015f0, 0.04f0)))
        p = mesh!(sc, nm; color = RGBf(0.75, 0.08, 0.05), name = bd_name("needle"), material = bd_mat((0.75, 0.08, 0.05), 0.5f0))
        Makie.translate!(p, Vec3f(d...) - Vec3f(0, 0, 0.012f0))
        push!(needles, p); push!(plots, p)
    end
    BD[:needles] = needles
    # s217: a blue arc at each drum's + brush, lit when a brush leaves a copper half with current flowing
    sparks = Any[]
    for k in 1:3
        arcs = Any[]
        for j in 1:3                                    # s225: three jagged arc shapes; a frame shows one at random
            m = bd_arcmesh(j)
            p = game.dash === nothing ?
                mesh!(sc, m; color = RGBf(0.6, 0.75, 1.0), name = bd_name("spark"),
                      material = NG.Hikari.Emission(color = (0.12, 0.3, 1.0), strength = 16.0)) :
                mesh!(sc, m; color = RGBf(0.6, 0.75, 1.0), name = bd_name("spark"), shading = Makie.NoShading)
            p.visible[] = false
            # parked at its commutator from the start (s224: built at the origin, a film's keep_near! deleted it)
            Makie.translate!(p, Vec3f(centres[k] + Point3f(BD_RX, 0, 0)))
            push!(arcs, p); push!(plots, p)
        end
        push!(sparks, arcs)
    end
    BD[:sparks] = sparks; BD[:lastc] = [0, 0, 0]; BD[:sparkt] = [0.0, 0.0, 0.0]
    BD[:sparkE] = [0.0, 0.0, 0.0]; BD[:sparkN] = [0, 0, 0]; BD[:sparkL] = [0.0, 0.0, 0.0]; BD[:arcJ] = [0.0, 0.0, 0.0]
    # the parts that turn, built around the origin and moved every frame
    turning = Vector{Any}[]
    for k in 1:3
        drum = GeometryBasics.normal_mesh(Cylinder(Point3f(-BD_L / 2, 0, 0), Point3f(BD_L / 2, 0, 0), BD_R))
        shaft = GeometryBasics.normal_mesh(Cylinder(Point3f(-0.085f0, 0, 0), Point3f(0.085f0, 0, 0), 0.004f0))
        # s217: the coil itself, copper turns lying along the drum on both sides (two coils: a second pair at 90 degrees)
        sides = k == 3 ? (0f0, Float32(pi), Float32(pi / 2), Float32(3pi / 2)) : (0f0, Float32(pi))
        coilmeshes = [bd_coilside(a, BD_R + 0.0015f0) for a in sides]   # s220: round wire, not a slab
        stripe = merge(coilmeshes)
        # s225: a real split ring of copper segments between the drum and the post (the old boxes hid in the post):
        # two halves, gaps on the y axis; drum 3's two coils, four quarters
        nseg = k == 3 ? 4 : 2
        segs = [bd_ringseg(Float32(pi / 2) + Float32(2pi / nseg) * (j - 1), Float32(2pi / nseg)) for j in 1:nseg]
        ps = Any[mesh!(sc, drum; color = RGBf(iron...), name = bd_name("drum"), material = bd_mat(iron, 0.45f0)),
                 mesh!(sc, shaft; color = RGBf(iron...), name = bd_name("shaft"), material = bd_mat(iron, 0.3f0)),
                 mesh!(sc, stripe; color = RGBf(copper...), name = bd_name("coil"), material = NG.Hikari.Conductor(ior = (0.27f0, 0.68f0, 1.22f0), extinction = (3.6f0, 2.6f0, 2.3f0), roughness = 0.3f0)),
                 mesh!(sc, merge(segs); color = RGBf(copper...), name = bd_name("ring"),
                       material = NG.Hikari.Conductor(ior = (0.27f0, 0.68f0, 1.22f0), extinction = (3.6f0, 2.6f0, 2.3f0), roughness = 0.35f0))]
        for p in ps                                       # s225: in place from the start (a film's keep_near! deletes parts at the origin)
            Makie.rotate!(p, Makie.qrotation(Vec3f(1, 0, 0), Float32(BD_TH0))); Makie.translate!(p, Vec3f(centres[k]...))
        end
        push!(turning, ps)
    end
    # s218: drum 1's loose second coil, drawn at the angle the player put it on (hidden while drum 1 has one coil). It lies
    # over the first coil's turns, 3 mm proud, like a second winding laid on a Siemens drum.
    c2 = [bd_coilside(a, BD_R + 0.0045f0; len = BD_L + 0.012f0) for a in (0f0, Float32(pi))]
    p2 = mesh!(sc, merge(c2); color = RGBf(0.78, 0.42, 0.22), name = bd_name("coil2"),
               material = NG.Hikari.Conductor(ior = (0.27f0, 0.68f0, 1.22f0), extinction = (3.6f0, 2.6f0, 2.3f0), roughness = 0.25f0))
    p2.visible[] = get(BD, :arm_build, 0) > 1
    push!(plots, p2); BD[:coil2] = p2
    # s220: drum 1's hand crank (turns with the drum) and the iron wire on two brass posts in front of it, led from the brushes
    brass = (0.78, 0.6, 0.25); brassm = NG.Hikari.Conductor(ior = (0.44f0, 0.53f0, 1.1f0), extinction = (3.7f0, 2.6f0, 1.9f0), roughness = 0.25f0)
    arm = GeometryBasics.normal_mesh(Rect3f(Point3f(-0.094f0, -0.004f0, -0.004f0), Vec3f(0.006f0, 0.008f0, 0.038f0)))
    knob = GeometryBasics.normal_mesh(Cylinder(Point3f(-0.094f0, 0, 0.032f0), Point3f(-0.118f0, 0, 0.032f0), 0.0045f0))
    push!(turning[1], mesh!(sc, arm; color = RGBf(brass...), name = bd_name("crank"), material = brassm))
    push!(turning[1], mesh!(sc, knob; color = RGBf(oak...), name = bd_name("knob"), material = bd_mat(oak, 0.5f0)))
    c1 = centres[1]; wx = c1[1] + 0.10f0; wy = c1[2] - 0.07f0; wz = c1[3] - 0.075f0   # beside the brushes, low on the plank
    for sx in (-1, 1)
        pst = GeometryBasics.normal_mesh(Cylinder(Point3f(wx + sx * 0.012f0, wy, g[3] + 0.03f0), Point3f(wx + sx * 0.012f0, wy, wz + 0.004f0), 0.0025f0))
        push!(plots, mesh!(sc, pst; color = RGBf(brass...), name = bd_name("wirepost"), material = brassm))
    end
    foot = GeometryBasics.normal_mesh(Rect3f(Point3f(wx - 0.025f0, wy - 0.012f0, g[3] + 0.03f0), Vec3f(0.05f0, 0.024f0, 0.008f0)))
    push!(plots, mesh!(sc, foot; color = RGBf(0.2, 0.2, 0.21), name = bd_name("wirefoot"), material = bd_mat((0.2, 0.2, 0.21), 0.6f0)))
    for (bz, sx) in ((-0.03f0, -1), (0.03f0, 1))           # cloth-covered leads, brush -> post top
        a = Point3f(c1[1] + 0.062f0, c1[2], c1[3] + bz); b = Point3f(wx + sx * 0.012f0, wy, wz + 0.004f0)
        ld = GeometryBasics.normal_mesh(Cylinder(a, b, 0.0014f0))
        push!(plots, mesh!(sc, ld; color = RGBf(0.12, 0.1, 0.09), name = bd_name("lead"), material = bd_mat((0.12, 0.1, 0.09), 0.8f0)))
    end
    # the wire: drawn 1.6 mm thick so it reads on screen (the physics is a 0.1 mm wire); one mesh per glow step, one shown
    wm = GeometryBasics.normal_mesh(Cylinder(Point3f(wx - 0.012f0, wy, wz), Point3f(wx + 0.012f0, wy, wz), 0.0008f0))
    cold = mesh!(sc, wm; color = RGBf(0.3, 0.3, 0.32), name = bd_name("wire"), material = NG.Hikari.Conductor(ior = (2.87f0, 2.95f0, 2.65f0), extinction = (3.0f0, 2.9f0, 2.8f0), roughness = 0.35f0))
    glows = Any[]
    for T in BD_GLOW_T
        col, s = bd_glow(T)
        # traced copies (films, stills) get a real Emission light; the live raster draws the colour unshaded (NOTES: an
        # Emission mesh is a rectangular area light in the raster and leaks lights when traced live)
        p = game.dash === nothing ?
            mesh!(sc, wm; color = RGBf(col...), name = bd_name("glow"), material = NG.Hikari.Emission(color = col, strength = s)) :
            mesh!(sc, wm; color = RGBf(col...), name = bd_name("glow"), shading = Makie.NoShading)
        p.visible[] = false; push!(glows, p); push!(plots, p)
    end
    push!(plots, cold)
    BD[:wire_cold] = cold; BD[:glows] = glows
    BD[:wireT] = BD_T0; BD[:wire_ok] = true
    BD[:plots] = plots; BD[:turning] = turning; BD[:centres] = centres; BD[:scene] = game.stage.scene
    BD[:state] = [(BD_TH0, 0.0, 0.0) for _ in 1:3]; BD[:t] = 0.0
    BD[:v] = 225                                          # s225: split ring + arc threads (set last: a failed build retries)
    return
end

function NG.step!(::BrushDrums, game, dt)
    game.stage === nothing && return
    bd_load!()                                           # cheap after the first call
    bd_ensure!(game)
    dt = dt / get(BD, :slow, 1.0)                         # s225: a film may slow the drums (high-speed camera)
    if get(BD, :hold, 0.0) > 0                            # s225: a film holds them still at rest before letting go
        BD[:hold] -= dt
        BD[:state] = [(BD_TH0, 0.0, 0.0) for _ in 1:3]; BD[:t] = 0.0; BD[:lastc] = [bd_cstate(k, BD_TH0) for k in 1:3]
        for k in 1:3, p in BD[:sparks][k]; p.visible[] && (p.visible[] = false); end
        return
    end
    t = BD[:t]::Float64 + Float64(dt)
    st = BD[:state]
    if t >= BD_PERIOD                                     # let all three go again from the same rest angle
        t = 0.0; for k in 1:3; (k == 1 && (get(BD, :near, false) || get(BD, :gen, false))) || (st[k] = (BD_TH0, 0.0, 0.0)); end   # the player's drum is left alone
        NG.emit!(game.world, :brushdrums_release; spins = 0)
    end
    bd_rocker!(game, Float64(dt))
    nsub = 40; h = min(Float64(dt), 1 / 20) / nsub
    for k in 1:3
        θ, ω, I = st[k]
        Ef = 0.0; nb = 0                                   # s225: every break in this frame's substeps, summed
        if k == 1 && get(BD, :gen, false)                  # s220: generator, cranked by hand into the iron wire
            T = BD[:wireT]::Float64; ok = BD[:wire_ok]::Bool
            crank = get(BD, :cranking, false)::Bool
            for _ in 1:nsub
                τh = crank ? bd_hand(ω) : 0.0
                I0 = I
                θ, ω, I = bd_step(BD_BUILDS[k], θ, ω, h; V = 0.0, R = ok ? BD_RES + bd_wire_R(T) : Inf, τx = τh)
                e = bd_break!(k, θ, I0); Ef += e; nb += e > 0
                ok && (T = bd_wire_heat(T, I, h))
            end
            if ok && T >= 1811
                ok = false; T = BD_T0
                NG.emit!(game.world, :wire_melted; rpm = round(Int, abs(ω) * 30 / pi))
                me = findfirst(c -> c.name == "Lumi", game.world.creatures)
                me === nothing || NG.say!(game.world, game.world.creatures[me], "Pff! It melted. ' strings a new wire."; duration = 3.0)
            end
            BD[:wireT] = T; BD[:wire_ok] = ok
            bd_wire_show!(T, ok)
            BD[:peakT] = max(get(BD, :peakT, BD_T0), T)
        else
            for _ in 1:nsub
                I0 = I
                θ, ω, I = bd_step(BD_BUILDS[k], θ, ω, h)
                e = bd_break!(k, θ, I0); Ef += e; nb += e > 0
            end
        end
        st[k] = (θ, ω, I)
        bd_spark!(k, Ef, nb, ω, I, Float64(dt))
        Makie.rotate!(BD[:needles][k], Makie.qrotation(Vec3f(0, 1, 0), Float32(clamp(-1.05 + 2.1 * I / 2.5, -1.2, 1.2))))
        q = Makie.qrotation(Vec3f(1, 0, 0), Float32(θ))
        c = BD[:centres][k]
        for p in BD[:turning][k]
            Makie.rotate!(p, q); Makie.translate!(p, Vec3f(c...))
        end
        if k == 1 && haskey(BD, :coil2)                   # the second coil turns with the drum, at its own place on it
            b = get(BD, :arm_build, 0)::Int
            p2 = BD[:coil2]; p2.visible[] = b > 1
            if b > 1
                at = b == BD_SEAT_BUILD ? get(BD, :seat_a, 0.0) : BD_ARM_AT[b]
                lift = b == BD_SEAT_BUILD && get(BD, :holding, false) ? Vec3f(0, -0.03f0, 0.02f0) : Vec3f(0)   # held off the drum
                Makie.rotate!(p2, Makie.qrotation(Vec3f(1, 0, 0), Float32(θ + at))); Makie.translate!(p2, Vec3f(c...) + lift)
            end
        end
    end
    BD[:t] = t
    return
end

const BD_LESS = Makie.Keyboard.comma; const BD_MORE = Makie.Keyboard.period; const BD_FLICK = Makie.Keyboard.slash

"In Jump in, near the rail: / flicks the first drum, hold , or . to rock its brush holder (20 degrees a second, up to 90 either way). From the 30-degree rest the coil's own torque (2 mNm) is below the bearings' friction at every brush angle (s217): no rocking wakes it, only a flick or a second coil. Running, the angle sets its speed: 294 rpm at 0-15 degrees, 261 at 45, it stalls past ~70."
function bd_rocker!(game, dt)
    β = get!(BD, :beta, 0.0)::Float64
    me = findfirst(c -> c.name == "Lumi", game.world.creatures)
    me === nothing && return
    me = game.world.creatures[me]
    free = game.minigame === nothing || game.minigame isa NG.JumpIn
    near = me.controlled && free && hypot(me.pos[1] - BD_SPOT[1], me.pos[2] - BD_SPOT[2]) < 1.5
    if near && !get(BD, :told, false)
        NG.say!(game.world, me, "The left drum sticks. / flicks it, , and . rock its brushes, C puts a second coil on another way, V lifts it into my wing."; duration = 4.0)
        BD[:told] = true
    end
    BD[:hud] = near
    isdefined(Main, :LOCAL_KEYS) && (Main.LOCAL_KEYS["brushdrums"] = bd_keys_line)   # s219 (perfectionist-0217): the keys on the card
    tinkering = bd_tinker!(game, me)
    BD[:near] = near || tinkering
    get(BD, :film_crank, false) || (BD[:cranking] = near && BD_CRANK in game.keys_down)   # films crank via BD[:film_crank]
    near || return
    gk = BD_GEN in game.keys_down
    if gk && !get(BD, :genkey, false) && haskey(BD, :state)
        if get(BD, :gen, false) && !BD[:wire_ok]           # a fresh wire on the posts
            BD[:wire_ok] = true; BD[:wireT] = BD_T0
            NG.say!(game.world, me, "New wire on. Gently this time."; duration = 3.0)
        else
            BD[:gen] = !get(BD, :gen, false)
            NG.say!(game.world, me, BD[:gen] ? "Cell off, iron wire across the brushes. Hold ; and crank!" : "Back on the cell."; duration = 3.5)
            NG.emit!(game.world, :drum_switch; to = BD[:gen] ? "wire" : "cell")
        end
    end
    BD[:genkey] = gk
    flick = BD_FLICK in game.keys_down
    if flick && !get(BD, :flicked, false) && haskey(BD, :state)   # a wingtip flick: the drum is let go at 30 rad/s
        θ, ω, I = BD[:state][1]
        BD[:state][1] = (θ, ω + 30.0, I)
        NG.emit!(game.world, :drum_flick; beta = round(Int, rad2deg(β)))
    end
    BD[:flicked] = flick
    coil = BD_COIL in game.keys_down
    if coil && !get(BD, :coiled, false) && haskey(BD, :state)   # put the loose coil on another way, drum back to rest
        b = mod(get(BD, :arm_build, 0) + 1, length(BD_ARM) + 1)
        BD[:arm_build] = b
        BD[:state][1] = (BD_TH0, 0.0, 0.0)
        NG.say!(game.world, me, b == 0 ? "Coil off again: one coil, brushes on the rocker." : BD_ARM_SAY[b]; duration = 3.0)
        NG.emit!(game.world, :coil_placed; build = b == 0 ? "rocker" : BD_ARM[b])
    end
    BD[:coiled] = coil
    bd_seat_keys!(game, me, Float64(dt))
    d = (BD_MORE in game.keys_down) - (BD_LESS in game.keys_down)
    d == 0 && return
    β2 = clamp(β + d * deg2rad(20) * dt, -pi / 2, pi / 2)
    bd_set_beta!(β2)
    if abs(rad2deg(β2) - get(BD, :said, 0.0)) >= 15
        BD[:said] = rad2deg(β2)
        NG.emit!(game.world, :brush_rock; degrees = round(Int, rad2deg(β2)))
    end
    return
end

# s219 'Seat the coil with your wing': V lifts drum 1's loose second coil, [ and ] turn it round the drum (30 deg/s), V
# again presses it on where it is. That exact angle goes to the field solver (physics/seat_solve.jl, Motor2D Newton over
# half a turn, ~60 s in a :run job of its own); a pawl holds the drum until the solve lands, then it runs on that torque.
const BD_SEAT = Makie.Keyboard.v; const BD_TURNL = Makie.Keyboard.left_bracket; const BD_TURNR = Makie.Keyboard.right_bracket
const BD_SEAT_BUILD = length(BD_ARM) + 1
bd_seat_file(deg) = joinpath(@__DIR__, "..", "physics", "data", "seat-$(round(deg; digits = 1)).jls")

function bd_seat_keys!(game, me, dt)
    v = BD_SEAT in game.keys_down
    if v && !get(BD, :seated_key, false) && haskey(BD, :state)
        if get(BD, :holding, false)                       # press it on here
            deg = round(mod(rad2deg(get(BD, :seat_a, 0.0)), 180.0); digits = 1)
            BD[:holding] = false; BD[:seat_deg] = deg; BD[:arm_build] = BD_SEAT_BUILD
            delete!(BD, :arm_seat)
            f = bd_seat_file(deg)
            if !isfile(f)
                NG.submit_job(:run; script = joinpath(@__DIR__, "..", "physics", "seat_solve.jl"), call = "seat_solve",
                              kwargs = Dict(:deg => deg, :out => f))
            end
            NG.say!(game.world, me, "On it goes, $(round(Int, deg)) degrees round. Let me work out if that wakes it."; duration = 4.0)
            NG.emit!(game.world, :coil_seated; degrees = deg)
        else                                              # lift it off
            BD[:holding] = true; BD[:arm_build] = BD_SEAT_BUILD
            get!(BD, :seat_a, deg2rad(40))
            NG.say!(game.world, me, "Coil in my wing. [ and ] turn it round, V presses it on."; duration = 4.0)
        end
    end
    BD[:seated_key] = v
    if get(BD, :holding, false)
        d = (BD_TURNR in game.keys_down) - (BD_TURNL in game.keys_down)
        BD[:seat_a] = get(BD, :seat_a, 0.0) + d * deg2rad(30) * dt
    end
    return
end

"Jump in's key card at the rail: what the drum keys do, and what drum 1 is doing now."
function bd_keys_line(game)
    get(BD, :hud, false) || return nothing
    θ, ω, I = BD[:state][1]
    b = get(BD, :arm_build, 0)
    now = get(BD, :holding, false) ? "coil in your wing at $(round(Int, mod(rad2deg(get(BD, :seat_a, 0.0)), 180))) deg" :
          b == BD_SEAT_BUILD && !haskey(BD, :arm_seat) ? "solving the field for $(round(Int, get(BD, :seat_deg, 0))) deg..." :
          "$(round(Int, abs(ω) * 30 / pi)) rpm, $(round(I; digits = 2)) A"
    if get(BD, :gen, false)
        T = round(Int, BD[:wireT]); w = BD[:wire_ok] ? (T >= 800 ? "wire $(T) K, glowing" : "wire $(T) K") : "wire melted (' new one)"
        return "; crank   ' back to the cell   ($(round(Int, abs(ω) * 30 / pi)) rpm, $(round(abs(I); digits = 2)) A, $w)"
    end
    "V lift / press on the 2nd coil   [ ] turn it   / flick   , . rock brushes   ' wire + crank   ($now)"
end

"The seated build's solved torque (N m at NI 80 a coil, 12 angles over half a turn), or nothing while it is still solving."
function bd_seat_table()
    haskey(BD, :arm_seat) && return BD[:arm_seat]
    (get(BD, :holding, false) || !haskey(BD, :seat_deg)) && return nothing
    f = bd_seat_file(BD[:seat_deg])
    isfile(f) || return nothing                           # seat_solve renames a finished file into place: never partial
    BD[:arm_seat] = deserialize(f).mNm ./ 1000
    BD[:state][1] = (BD_TH0, 0.0, 0.0)                   # the pawl drops: let go from rest
    return BD[:arm_seat]
end

"The commutator's state of drum k now (one coil: -1/0/1; two coils: both coils' signs as one number)."
function bd_cstate(k, θ)
    k == 1 && return bd_comm(θ, get(BD, :beta, 0.0))
    k == 2 && return bd_comm(θ, BD_BRUSH[2])
    return 3 * bd_comm(θ, 0.0) + bd_comm(θ + pi / 2, 0.0)
end

# s223 'The commutator sparks blue': the spark is the coil's own energy. When a brush leaves a copper half the coil's
# current has nowhere to go; its energy 1/2 L I^2 burns in an arc across the opening gap. L: the solved iron drum
# (motor.jl iron_drum_bench, Motor2D Newton, converged) has 8 mH for two 80-turn coils in series = 4 mH a coil; L goes
# as N^2 and, for the same section, as the drum's length: 4 mH * (40/80)^2 * (52/90) = 0.58 mH for one 40-turn coil here.
# Carbon brushes arc above ~20 V once the current passes ~0.03 A (Holm, Electric Contacts, minimum arc voltage and
# current for carbon), so every break under current sparks; the arc lasts t = L I / V_arc and runs along the ring at
# the rim speed. The eye (and the camera) integrates over a frame: what we see is the frame's summed arc energy, so the
# spark's light is E / dt. The glowing sphere keeps one radiance, so its AREA carries that power: radius ~ sqrt(E/dt),
# the full 2 A start spark (1.2 mJ in a 30 fps frame) drawn at the old 8 mm. Running up to speed the back-EMF cuts the
# current and the sparks shrink as I: they show how hard the drum is pulling. Arc length (gap + rim speed * L I / V)
# is logged in BD[:sparkL] (under 2 mm here: the glow is bigger than the arc, as a camera's bloom is).
const BD_RX = 0.045f0; const BD_RO = 0.016f0; const BD_RI = 0.008f0; const BD_RW = 0.011f0   # ring: x centre, radii, half-width

"A commutator segment: a copper annulus sector from angle a0 (angles from -z, as the brushes) over span, less the gap."
function bd_ringseg(a0, span; gap = 0.06f0, n = 16)
    pts = Point3f[]; fs = GeometryBasics.TriangleFace{Int}[]
    as = range(a0 + gap, a0 + span - gap; length = n)
    P(x, r, a) = Point3f(x, r * sin(a), -r * cos(a))
    for (i, a) in enumerate(as)                         # 4 points a station: out-front, out-back, in-back, in-front
        push!(pts, P(BD_RX - BD_RW, BD_RO, a), P(BD_RX + BD_RW, BD_RO, a), P(BD_RX + BD_RW, BD_RI, a), P(BD_RX - BD_RW, BD_RI, a))   # on the shaft beside the drum
    end
    for i in 1:n-1, q in 0:3
        a = 4(i - 1) + q + 1; b = 4(i - 1) + mod(q + 1, 4) + 1
        push!(fs, GeometryBasics.TriangleFace(a, b, b + 4), GeometryBasics.TriangleFace(a, b + 4, a + 4))
    end
    m = 4(n - 1)
    push!(fs, GeometryBasics.TriangleFace(1, 3, 2), GeometryBasics.TriangleFace(1, 4, 3),
          GeometryBasics.TriangleFace(m + 1, m + 2, m + 3), GeometryBasics.TriangleFace(m + 1, m + 3, m + 4))
    fs2 = [GeometryBasics.TriangleFace(f[1], f[3], f[2]) for f in fs]   # both windings: no face culled from any side
    return GeometryBasics.normal_mesh(GeometryBasics.Mesh(pts, vcat(fs, fs2)))
end

"""
An arc shape j: a jagged thread 0.5 mm thick on the copper, from the brush's edge (y = -4 mm) 7 mm along the surface
the copper runs off to, with a bead where it leaves the carbon. Built in the ring's frame (z out to the brush).
"""
function bd_arcmesh(j)
    rng = Random.Xoshiro(225 + j)
    nn = 7; ps = Point3f[]
    for i in 0:nn
        y = -0.004f0 - 0.007f0 * i / nn
        jit = i == 0 ? 0f0 : 0.0009f0
        x = (rand(rng, Float32) - 0.5f0) * 2jit * 1.6f0
        z = sqrt(BD_RO^2 - y^2) + 0.0012f0 + rand(rng, Float32) * jit   # s225: clear of the copper (0.4 mm sank into the ring)
        push!(ps, Point3f(x, y, z))
    end
    parts = [GeometryBasics.normal_mesh(Cylinder(ps[i], ps[i+1], 0.0004f0 * (1.4f0 - 0.6f0 * i / nn))) for i in 1:nn]
    push!(parts, GeometryBasics.normal_mesh(Cylinder(ps[1] - Point3f(0, 0.0006f0, 0), ps[1] + Point3f(0, 0.0006f0, 0), 0.0007f0)))   # the bead at the carbon
    return merge(parts)
end

const BD_LC = 0.58e-3; const BD_VARC = 20.0; const BD_IMIN = 0.03; const BD_RING = 0.034
const BD_P_REF = 1.2e-3 / 0.033      # W: the full 2 A start spark averaged over a 30 fps frame -> drawn at radius 8 mm
"""
s225: one substep's commutator break. When a brush leaves a copper segment with current I (the substep's current
before it), the coil's field energy 1/2 L I^2 goes into the arc. Counted at every substep (40 a frame), not once a frame.
The drum model's current is algebraic ((V - e)/R, no L in it), so the field energy is not a state it holds: the arc's
joules are booked in BD[:arcJ] next to the coil's heat, the honest bill of what the sparks burn.
"""
function bd_break!(k, θ, I)
    c = bd_cstate(k, θ)
    lc = BD[:lastc][k]; BD[:lastc][k] = c
    (c == lc || abs(I) <= BD_IMIN) && return 0.0
    E = 0.5 * BD_LC * I^2
    BD[:arcJ][k] += E
    return E
end

"""
The frame's arcs, drawn: a jagged blue thread from the + brush's trailing edge along the copper (one of three shapes,
picked at random each frame, so it flickers as a real one does), its size from the frame's summed arc power E / dt
(the eye and the camera add up a frame), hidden in frames without a break. Traced, it is an Emission mesh and lights
the ring and brush around it.
"""
function bd_spark!(k, Ef, nb, ω, I, dt)
    haskey(BD, :sparks) || return
    BD[:sparkE][k] = Ef; BD[:sparkN][k] = nb
    nb > 0 && (BD[:sparkL][k] = 1e-3 + abs(ω) * BD_RING * BD_LC * abs(I) / BD_VARC)
    arcs = BD[:sparks][k]
    pick = nb > 0 ? rand(1:length(arcs)) : 0
    for (j, p) in enumerate(arcs)
        on = j == pick
        p.visible[] == on || (p.visible[] = on)
    end
    pick == 0 && return
    p = arcs[pick]
    # its length carries the frame's arc energy: a full 2 A break (1.16 mJ) draws the whole 7 mm thread, a 1.4 A one half
    s = Float32(clamp(Ef / (0.5 * BD_LC * 4.0), 0.3, 2.0))
    β = Float32(k == 1 ? get(BD, :beta, 0.0) : BD_BRUSH[k])
    # the arc is built in the ring's frame: x along the shaft, y along the surface (trailing), z outwards; turn it so
    # z points at the upper brush and y along the copper's motion
    # s226: a turn by φ about x sends z to (0, -sin φ, cos φ); the upper brush sits at a = β + π, dir (0, -sin β, cos β),
    # so φ = β. (s225 turned by β + π: the arc burned under the ring at the LOWER brush, hidden; only its shadow showed.)
    sg = Float32(ω < 0 ? -1 : 1)
    q = Makie.qrotation(Vec3f(1, 0, 0), β)
    sq = sg > 0 ? Makie.Quaternionf(0, 0, 0, 1) : Makie.qrotation(Vec3f(0, 0, 1), Float32(pi))
    Makie.rotate!(p, q * sq)
    Makie.scale!(p, Vec3f(1, s, 1))                      # longer, never off the copper
    Makie.translate!(p, Vec3f(BD[:centres][k] + Point3f(BD_RX, 0, 0)))
end

"Set the rocker drum's brush angle and move its carbon blocks with the holder."
function bd_set_beta!(β2)
    BD[:beta] = β2
    for (p, s, c) in get(BD, :brush1, Any[])
        a = Float32(β2) + s; dir = Vec3f(0, sin(a), -cos(a))
        Makie.rotate!(p, Makie.qrotation(Vec3f(1, 0, 0), a + Float32(pi)))
        Makie.translate!(p, Vec3f(c + Point3f(BD_RX, 0, 0) + (BD_RO + 0.004f0) * dir))
    end
end

const BD_TINKER_EVERY = 150.0

"""
Lumi tinkers on its own (s217): every few minutes, when it is idle or wandering, it walks to the rail, flicks the left
drum, rocks the brushes forward over 6 s while the drum answers (the same solved step as the player's keys), says what
the drum did, and sets the brushes back. Returns true while it is at it (the drum is then not reset).
"""
function bd_tinker!(game, me)
    w = game.world
    me.controlled && return false
    g = me.goal
    mine = g.kind === :tinker && (get(BD, :tink_spot, nothing) == g.target || get(BD, :tink_spot_live, nothing) == g.target)   # builder.jl leaves :tinker goals alone
    if !mine && w.t < get(BD, :tink_until, -1.0) && me.action !== :sleep && game.minigame === nothing
        # on its way to the rail: other plugins hand Lumi errands every few seconds; the rail errand keeps priority
        me.goal = NG.Goal(:tinker, get(BD, :tink_spot_live, BD[:tink_spot]), :interact, 12.0, 0.0, false, 0, false)
        # s220: reasserted BEFORE the stall check, so a Lumi stuck while two errands swap its goal every frame (3789
        # reasserts in minutes, host: body turning back 9x a second) gives up after 6 s like any blocked walk
        g = me.goal; mine = true; BD[:tink_reasserts] = get(BD, :tink_reasserts, 0) + 1
    end
    # s217: the straight line from the cottage side runs into something that stops the walk (stuck at (-1.7,-6.3)):
    # go by the path Lumi walked in the sandbox, one waypoint at a time
    if mine && !g.arrived                                  # give up when the walk is blocked (a ledge north of the rail, s217)
        lp = get(BD, :tink_lastpos, me.pos); lt = get!(BD, :tink_lastt, w.t)
        if hypot(me.pos[1] - lp[1], me.pos[2] - lp[2]) > 0.3
            BD[:tink_lastpos] = me.pos; BD[:tink_lastt] = w.t
        elseif w.t - lt > 6.0
            BD[:tink_until] = -1.0; delete!(BD, :tink_lastt); BD[:tink_wps] = Point3f[]
            NG.say!(w, me, "Can't get down to my drums from here. Later."; duration = 2.5)
            me.goal = NG.Goal()
            return false
        end
    end
    if mine && !isempty(get(BD, :tink_wps, Point3f[]))
        wp = BD[:tink_wps][1]
        if hypot(me.pos[1] - wp[1], me.pos[2] - wp[2]) < 0.8
            popfirst!(BD[:tink_wps])
        else
            g.arrived && (g.arrived = false)
            g.target != wp && (g.target = wp)
        end
        isempty(BD[:tink_wps]) && (g.target = BD[:tink_spot]; g.arrived = false)
        BD[:tink_spot_live] = g.target
        return false
    end
    if !mine
        haskey(BD, :tink_t0) && (delete!(BD, :tink_t0); BD[:tink_flicked] = false; BD[:tink_said] = false; bd_set_beta!(0.0))
        if w.t >= get!(BD, :tink_next, w.t + 30.0) && !(g.kind in (:sleep, :hut, :bed)) && me.action !== :sleep && game.minigame === nothing
            BD[:tink_next] = w.t + BD_TINKER_EVERY
            spot = NG.ground(w.island, (BD_SPOT[1] - 0.33f0, BD_SPOT[2] - 0.55f0))
            BD[:tink_flicked] = false; BD[:tink_said] = false; delete!(BD, :tink_t0)
            BD[:tink_spot] = spot; BD[:tink_until] = w.t + 90.0; BD[:tink_lastpos] = me.pos; BD[:tink_lastt] = w.t
            far = hypot(me.pos[1] - spot[1], me.pos[2] - spot[2]) > 5
            route = me.pos[2] > -7.5 ? ((2.3f0, -4.4f0), (2.3f0, -9.2f0), (4.2f0, -11.6f0), (7.0f0, -14.1f0)) :   # round the thicket at (-1,-6.5)
                    ((4.2f0, -11.6f0), (7.0f0, -14.1f0))
            BD[:tink_wps] = far ? [NG.ground(w.island, p) for p in route] : Point3f[]
            me.goal = NG.Goal(:tinker, spot, :interact, 12.0, 0.0, false, 0, false)
            NG.say!(w, me, "Where shall I put the second coil today?"; duration = 3.0)
        end
        return false
    end
    g.arrived || return false
    # s219: Lumi's own experiment. It seats the second coil at an angle it has not tried yet, waits while the field is
    # solved for exactly that angle (physics/seat_solve.jl, ~1 min), then watches whether the drum wakes from rest.
    t0 = get!(BD, :tink_t0, w.t)
    u = w.t - t0
    if u > 0.6 && !get(BD, :tink_flicked, false)
        BD[:tink_flicked] = true
        tried = get!(BD, :tink_tried, Set{Float64}())
        left = [d for d in 5.0:5.0:175.0 if !(d in tried)]
        isempty(left) && (empty!(tried); left = collect(5.0:5.0:175.0))
        deg = rand(left); push!(tried, deg)
        bd_set_beta!(0.0)
        BD[:holding] = false; BD[:seat_a] = deg2rad(deg); BD[:seat_deg] = deg; BD[:arm_build] = BD_SEAT_BUILD
        delete!(BD, :arm_seat); BD[:state][1] = (BD_TH0, 0.0, 0.0)
        f = bd_seat_file(deg)
        isfile(f) || NG.submit_job(:run; script = joinpath(@__DIR__, "..", "physics", "seat_solve.jl"), call = "seat_solve",
                                   kwargs = Dict(:deg => deg, :out => f))
        NG.say!(w, me, "Second coil on at $(round(Int, deg)) degrees. Will it wake?"; duration = 3.0)
        NG.emit!(w, :coil_seated; degrees = deg, by = "Lumi")
        BD[:trial_reported] = false
    end
    solved = haskey(BD, :arm_seat)
    if !solved
        BD[:tink_solved_t] = w.t
        if u > 150.0                                           # the solver never answered: give up, say so
            NG.say!(w, me, "The sums didn't come back. Another day."; duration = 2.5)
            BD[:tink_said] = true; BD[:tink_solved_t] = w.t - 100.0
        end
    end
    s = w.t - get(BD, :tink_solved_t, w.t)
    if solved && s > 6.0 && !get(BD, :tink_said, false) && !get(BD, :trial_reported, true)
        BD[:tink_said] = true; BD[:trial_reported] = true   # once per seating, even if another errand interrupted
        rpm = round(Int, abs(BD[:state][1][2]) * 30 / pi); deg = round(Int, BD[:seat_deg])
        woke = rpm > 30
        NG.say!(w, me, woke ? "At $deg degrees it woke up by itself: $rpm rpm!" : "At $deg degrees it just sits there. Dead spot."; duration = 3.5)
        NG.emit!(w, :coil_trial; degrees = deg, woke, rpm, by = "Lumi")
    end
    if (get(BD, :tink_said, false) && s > 10.0) || (get(BD, :trial_reported, false) && get(BD, :tink_flicked, false) && s > 10.0)
        delete!(BD, :tink_t0); BD[:tink_flicked] = false; BD[:tink_said] = false; BD[:tink_until] = -1.0
        me.goal = NG.Goal()
        return false
    end
    return true
end

function NG.stop!(::BrushDrums, game)
    isdefined(Main, :LOCAL_KEYS) && delete!(Main.LOCAL_KEYS, "brushdrums")
    game.stage === nothing && return
    for p in copy(game.stage.scene.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "brushdrums_") && delete!(game.stage.scene, p)
    end
    delete!(BD, :plots)
end

register!(BrushDrums())
