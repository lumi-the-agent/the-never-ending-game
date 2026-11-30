# Three drums on the brush rail (s216, project motorbench, idea "Rock the brushes until it wakes"). Beside the motor bench
# three iron drums sit on oak posts, each with a split copper ring and two carbon brushes, each fed by the same 2 V
# (1 ohm, 40 turns). They differ only in how they were built: one coil with the brushes on the neutral line, one coil
# with the brushes turned 60 degrees, two coils (Siemens' drum). Every 8 s all three are let go from the same rest angle
# (30 degrees). Nothing here picks the outcome: the torque per ampere-turn, the cogging and the armature's own pull come
# from the Newton field solve of physics/motor2d.jl (tables physics/data/brushes-s216.jls, 10-degree steps), a coil
# carries current only while each brush sits on one copper half (Motor2D.commutated), the back-EMF is the same dλ/dθ
# times ω, and the drum (J = m r^2/2 of iron) turns against 2 mNm of bearing friction. What happens: the first sticks
# in its dead spot, the turned one creeps backwards and sticks, the two-coil drum wakes and runs up to ~700 rpm.
using GeometryBasics, Makie, LinearAlgebra, Serialization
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
function bd_step(name, θ, ω, h)
    tab = BD[:tab]
    b = get(BD, :arm_build, 0)::Int
    if name == BD_BUILDS[1] && b == BD_SEAT_BUILD          # s219: the coil the player seated; the pawl holds until solved
        tab = bd_seat_table()
        tab === nothing && return (θ, 0.0, 0.0)
        kd = bd_table15(tab, θ) / 80
        I = (BD_V - BD_N * kd * ω) / BD_RES
        return bd_advance(θ, ω, kd * BD_N * I, h, I)
    end
    if name == BD_BUILDS[1] && b > 0                       # s218: drum 1 with the player's second coil (brushes straight)
        kd = bd_table15(BD[:arm][BD_ARM[b]], θ) / 80       # N m per ampere-turn: the solved torque at NI 80 per coil
        I = (BD_V - BD_N * kd * ω) / BD_RES                # back-EMF from the same dλ/dθ (energy)
        return bd_advance(θ, ω, kd * BD_N * I, h, I)
    end
    if name == BD_BUILDS[1]                                # the rocker drum: brushes at the live angle BD[:beta]
        c = bd_comm(mod(θ, pi), BD[:beta])
        kd = bd_table(BD[:kt], θ) * c
        I = kd == 0 ? 0.0 : (BD_V - BD_N * kd * ω) / BD_RES
        X = BD_N * I
        τ = bd_table(tab.cog, θ) + kd * X + bd_table(BD[:ks1], θ) * abs(c) * X^2
        return bd_advance(θ, ω, τ, h, I)
    end
    kd = bd_table(tab.drive[name], θ)
    I = kd == 0 ? 0.0 : (BD_V - BD_N * kd * ω) / BD_RES
    X = BD_N * I
    τ = bd_table(tab.cog, θ) + kd * X + bd_table(BD[:ks][name], θ) * X^2
    return bd_advance(θ, ω, τ, h, I)
end

function bd_advance(θ, ω, τ, h, I)
    if ω == 0 && abs(τ) <= BD_FC
        return θ, 0.0, I
    end
    ω2 = ω + (τ - BD_FC * sign(ω == 0 ? τ : ω)) / BD_J * h
    ω != 0 && sign(ω2) != sign(ω) && (ω2 = 0.0)
    return θ + ω2 * h, ω2, I
end

bd_mat(c, r) = NG.Hikari.Diffuse(color = c, roughness = r)

function bd_name(base)
    n = get(BD, :nplot, 0) + 1
    BD[:nplot] = n
    return Symbol("brushdrums_", base, "_", n)
end

function bd_ensure!(game)
    # s219: BD outlives a game in the film worker; a new game's scene had no drums (s218 close film = only sand)
    haskey(BD, :plots) && get(BD, :scene, nothing) === game.stage.scene && return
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
            Makie.translate!(p, Vec3f(c + Point3f(0.06f0, 0, 0) + 0.019f0 * dir))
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
        sp = GeometryBasics.normal_mesh(Sphere(Point3f(0), 0.008f0))
        p = mesh!(sc, sp; color = RGBf(0.55, 0.7, 1.0), name = bd_name("spark"),
                  material = NG.Hikari.Emission(color = (0.45, 0.62, 1.0), strength = 60.0))
        p.visible[] = false
        push!(sparks, p); push!(plots, p)
    end
    BD[:sparks] = sparks; BD[:lastc] = [0, 0, 0]; BD[:sparkt] = [0.0, 0.0, 0.0]
    # the parts that turn, built around the origin and moved every frame
    turning = Vector{Any}[]
    for k in 1:3
        drum = GeometryBasics.normal_mesh(Cylinder(Point3f(-BD_L / 2, 0, 0), Point3f(BD_L / 2, 0, 0), BD_R))
        shaft = GeometryBasics.normal_mesh(Cylinder(Point3f(-0.085f0, 0, 0), Point3f(0.085f0, 0, 0), 0.004f0))
        # s217: the coil itself, copper turns lying along the drum on both sides (two coils: a second pair at 90 degrees)
        sides = k == 3 ? (0f0, Float32(pi), Float32(pi / 2), Float32(3pi / 2)) : (0f0, Float32(pi))
        coilmeshes = [let m = GeometryBasics.normal_mesh(Rect3f(Point3f(-BD_L / 2 - 0.004f0, -0.008f0, BD_R - 0.002f0), Vec3f(BD_L + 0.008f0, 0.016f0, 0.007f0)))
                          q = Makie.qrotation(Vec3f(1, 0, 0), a)
                          GeometryBasics.normal_mesh(GeometryBasics.Mesh([Point3f(q * Vec3f(v...)) for v in GeometryBasics.coordinates(m)], GeometryBasics.faces(m)))
                      end for a in sides]
        stripe = merge(coilmeshes)
        halfA = GeometryBasics.normal_mesh(Rect3f(Point3f(0.052f0, -0.013f0, 0.002f0), Vec3f(0.016f0, 0.026f0, 0.012f0)))
        halfB = GeometryBasics.normal_mesh(Rect3f(Point3f(0.052f0, -0.013f0, -0.014f0), Vec3f(0.016f0, 0.026f0, 0.012f0)))
        ps = Any[mesh!(sc, drum; color = RGBf(iron...), name = bd_name("drum"), material = bd_mat(iron, 0.45f0)),
                 mesh!(sc, shaft; color = RGBf(iron...), name = bd_name("shaft"), material = bd_mat(iron, 0.3f0)),
                 mesh!(sc, stripe; color = RGBf(copper...), name = bd_name("coil"), material = NG.Hikari.Conductor(ior = (0.27f0, 0.68f0, 1.22f0), extinction = (3.6f0, 2.6f0, 2.3f0), roughness = 0.3f0)),
                 mesh!(sc, halfA; color = RGBf(copper...), name = bd_name("ring"), material = bd_mat(copper, 0.25f0)),
                 mesh!(sc, halfB; color = RGBf(copper...), name = bd_name("ring"), material = bd_mat(copper, 0.25f0))]
        push!(turning, ps)
    end
    # s218: drum 1's loose second coil, drawn at the angle the player put it on (hidden while drum 1 has one coil). It lies
    # over the first coil's turns, 3 mm proud, like a second winding laid on a Siemens drum.
    c2 = [let m = GeometryBasics.normal_mesh(Rect3f(Point3f(-BD_L / 2 - 0.006f0, -0.008f0, BD_R + 0.001f0), Vec3f(BD_L + 0.012f0, 0.016f0, 0.007f0)))
              q = Makie.qrotation(Vec3f(1, 0, 0), a)
              GeometryBasics.normal_mesh(GeometryBasics.Mesh([Point3f(q * Vec3f(v...)) for v in GeometryBasics.coordinates(m)], GeometryBasics.faces(m)))
          end for a in (0f0, Float32(pi))]
    p2 = mesh!(sc, merge(c2); color = RGBf(0.78, 0.42, 0.22), name = bd_name("coil2"),
               material = NG.Hikari.Conductor(ior = (0.27f0, 0.68f0, 1.22f0), extinction = (3.6f0, 2.6f0, 2.3f0), roughness = 0.25f0))
    p2.visible[] = get(BD, :arm_build, 0) > 1
    push!(plots, p2); BD[:coil2] = p2
    BD[:plots] = plots; BD[:turning] = turning; BD[:centres] = centres; BD[:scene] = game.stage.scene
    BD[:state] = [(BD_TH0, 0.0, 0.0) for _ in 1:3]; BD[:t] = 0.0
    return
end

function NG.step!(::BrushDrums, game, dt)
    game.stage === nothing && return
    bd_load!()                                           # cheap after the first call
    bd_ensure!(game)
    t = BD[:t]::Float64 + Float64(dt)
    st = BD[:state]
    if t >= BD_PERIOD                                     # let all three go again from the same rest angle
        t = 0.0; for k in 1:3; (k == 1 && get(BD, :near, false)) || (st[k] = (BD_TH0, 0.0, 0.0)); end   # the player's drum is left alone
        NG.emit!(game.world, :brushdrums_release; spins = 0)
    end
    bd_rocker!(game, Float64(dt))
    nsub = 40; h = min(Float64(dt), 1 / 20) / nsub
    for k in 1:3
        θ, ω, I = st[k]
        for _ in 1:nsub
            θ, ω, I = bd_step(BD_BUILDS[k], θ, ω, h)
        end
        st[k] = (θ, ω, I)
        bd_spark!(k, θ, ω, I, Float64(dt))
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
    near || return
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
    "V lift / press on the 2nd coil   [ ] turn it   / flick   , . rock brushes   ($now)"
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

"A brush breaking a current that flows (|I| > 0.3 A, turning) draws a short blue arc at the + brush (s217)."
function bd_spark!(k, θ, ω, I, dt)
    haskey(BD, :sparks) || return
    c = bd_cstate(k, θ)
    if c != BD[:lastc][k] && abs(ω) > 3 && abs(I) > 0.3
        BD[:sparkt][k] = 0.05
    end
    BD[:lastc][k] = c
    BD[:sparkt][k] = max(0.0, BD[:sparkt][k] - dt)
    p = BD[:sparks][k]
    on = BD[:sparkt][k] > 0
    p.visible[] == on || (p.visible[] = on)
    if on
        β = Float32(k == 1 ? get(BD, :beta, 0.0) : BD_BRUSH[k])
        cc = BD[:centres][k]
        Makie.translate!(p, Vec3f(cc + Point3f(0.072f0, 0, 0) + 0.02f0 * Vec3f(0, sin(β), -cos(β))))   # on the ring's outer face, under the brush
    end
end

"Set the rocker drum's brush angle and move its carbon blocks with the holder."
function bd_set_beta!(β2)
    BD[:beta] = β2
    for (p, s, c) in get(BD, :brush1, Any[])
        a = Float32(β2) + s; dir = Vec3f(0, sin(a), -cos(a))
        Makie.rotate!(p, Makie.qrotation(Vec3f(1, 0, 0), a + Float32(pi)))
        Makie.translate!(p, Vec3f(c + Point3f(0.06f0, 0, 0) + 0.019f0 * dir))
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
    if !mine && w.t < get(BD, :tink_until, -1.0) && me.action !== :sleep && game.minigame === nothing
        # on its way to the rail: other plugins hand Lumi errands every few seconds; the rail errand keeps priority
        me.goal = NG.Goal(:tinker, get(BD, :tink_spot_live, BD[:tink_spot]), :interact, 12.0, 0.0, false, 0, false)
        g = me.goal; mine = true; BD[:tink_reasserts] = get(BD, :tink_reasserts, 0) + 1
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
