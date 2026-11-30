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

const BD_SPOT = (7.4f0, -14.3f0)       # east of the motor bench (5.6, -14.3)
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
    haskey(BD, :tab) && !isempty(get(BD, :ks, Dict())) && return
    d = deserialize(joinpath(@__DIR__, "..", "physics", "data", "brushes-s216.jls"))
    BD[:tab] = (cog = Vector{Float64}(d.cog), drive = Dict(k => Vector{Float64}(v) for (k, v) in d.drive))
    BD[:ks] = Dict(k => Vector{Float64}(v) for (k, v) in d.ks)   # the armature's own pull on the drum, N m per (A-turn)^2
    return
end

"One drum's step: torque from the solved tables, current from the brushes and back-EMF, friction in the bearings."
function bd_step(name, θ, ω, h)
    tab = BD[:tab]
    kd = bd_table(tab.drive[name], θ)
    I = kd == 0 ? 0.0 : (BD_V - BD_N * kd * ω) / BD_RES
    X = BD_N * I
    τ = bd_table(tab.cog, θ) + kd * X + bd_table(BD[:ks][name], θ) * X^2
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
    haskey(BD, :plots) && return
    bd_load!()
    sc = game.stage.scene
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "brushdrums_") && delete!(sc, p)
    end
    g = NG.ground(game.world.island, BD_SPOT)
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
        β = Float32(BD_BRUSH[k])
        for s in (0f0, Float32(pi))
            a = β + s; dir = Vec3f(0, sin(a), -cos(a))     # the rotor's (y, z) plane, angle from -z like motor2d's sides
            m = GeometryBasics.normal_mesh(Rect3f(Point3f(-0.006f0, -0.004f0, -0.004f0), Vec3f(0.012f0, 0.008f0, 0.016f0)))
            p = mesh!(sc, m; color = RGBf(carbon...), name = bd_name("brush"), material = bd_mat(carbon, 0.9f0))
            Makie.rotate!(p, Makie.qrotation(Vec3f(1, 0, 0), a + Float32(pi)))
            Makie.translate!(p, Vec3f(c + Point3f(0.06f0, 0, 0) + 0.019f0 * dir))
            push!(plots, p)
        end
    end
    # the parts that turn, built around the origin and moved every frame
    turning = Vector{Any}[]
    for k in 1:3
        drum = GeometryBasics.normal_mesh(Cylinder(Point3f(-BD_L / 2, 0, 0), Point3f(BD_L / 2, 0, 0), BD_R))
        shaft = GeometryBasics.normal_mesh(Cylinder(Point3f(-0.085f0, 0, 0), Point3f(0.085f0, 0, 0), 0.004f0))
        stripe = GeometryBasics.normal_mesh(Rect3f(Point3f(-BD_L / 2, -0.004f0, BD_R - 0.001f0), Vec3f(BD_L, 0.008f0, 0.003f0)))
        halfA = GeometryBasics.normal_mesh(Rect3f(Point3f(0.052f0, -0.013f0, 0.002f0), Vec3f(0.016f0, 0.026f0, 0.012f0)))
        halfB = GeometryBasics.normal_mesh(Rect3f(Point3f(0.052f0, -0.013f0, -0.014f0), Vec3f(0.016f0, 0.026f0, 0.012f0)))
        ps = Any[mesh!(sc, drum; color = RGBf(iron...), name = bd_name("drum"), material = bd_mat(iron, 0.45f0)),
                 mesh!(sc, shaft; color = RGBf(iron...), name = bd_name("shaft"), material = bd_mat(iron, 0.3f0)),
                 mesh!(sc, stripe; color = RGBf(0.9, 0.88, 0.8), name = bd_name("stripe"), material = bd_mat((0.9, 0.88, 0.8), 0.6f0)),
                 mesh!(sc, halfA; color = RGBf(copper...), name = bd_name("ring"), material = bd_mat(copper, 0.25f0)),
                 mesh!(sc, halfB; color = RGBf(copper...), name = bd_name("ring"), material = bd_mat(copper, 0.25f0))]
        push!(turning, ps)
    end
    BD[:plots] = plots; BD[:turning] = turning; BD[:centres] = centres
    BD[:state] = [(BD_TH0, 0.0, 0.0) for _ in 1:3]; BD[:t] = 0.0
    return
end

function NG.step!(::BrushDrums, game, dt)
    game.stage === nothing && return
    bd_ensure!(game)
    t = BD[:t]::Float64 + Float64(dt)
    st = BD[:state]
    if t >= BD_PERIOD                                     # let all three go again from the same rest angle
        t = 0.0; st .= [(BD_TH0, 0.0, 0.0) for _ in 1:3]
        NG.emit!(game.world, :brushdrums_release; spins = 0)
    end
    nsub = 40; h = min(Float64(dt), 1 / 20) / nsub
    for k in 1:3
        θ, ω, I = st[k]
        for _ in 1:nsub
            θ, ω, I = bd_step(BD_BUILDS[k], θ, ω, h)
        end
        st[k] = (θ, ω, I)
        q = Makie.qrotation(Vec3f(1, 0, 0), Float32(θ))
        c = BD[:centres][k]
        for p in BD[:turning][k]
            Makie.rotate!(p, q); Makie.translate!(p, Vec3f(c...))
        end
    end
    BD[:t] = t
    return
end

function NG.stop!(::BrushDrums, game)
    game.stage === nothing && return
    for p in copy(game.stage.scene.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "brushdrums_") && delete!(game.stage.scene, p)
    end
    delete!(BD, :plots)
end

register!(BrushDrums())
