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

function bm_build!(game)
    scene = game.stage.scene
    for p in copy(scene.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "breathmeter") && delete!(scene, p)
    end
    gz = NG.ground(game.world.island, BM_SPOT)[3]
    oak = NG.Hikari.Principled(base_color = (0.45, 0.3, 0.17), roughness = 0.55)
    brass = NG.Hikari.Principled(base_color = (0.85, 0.65, 0.3), metallic = 1.0, roughness = 0.25)
    card = NG.Hikari.Principled(base_color = (0.93, 0.9, 0.8), roughness = 0.7)
    x, y = BM_SPOT
    mesh!(scene, GeometryBasics.normal_mesh(Rect3f(Vec3f(x - 0.09, y - 0.05, gz), Vec3f(0.18, 0.1, 0.22)));
          color = RGBf(0.45, 0.3, 0.17), material = oak, name = :breathmeter_box)
    c = Point3f(x, y - 0.05f0, gz + 0.14f0)                  # dial centre on the box's -y face
    mesh!(scene, GeometryBasics.normal_mesh(Cylinder(c + Point3f(0, 0.005, 0), c + Point3f(0, -0.012, 0), 0.075f0));
          color = RGBf(0.85, 0.65, 0.3), material = brass, name = :breathmeter_bezel)
    mesh!(scene, GeometryBasics.normal_mesh(Cylinder(c + Point3f(0, -0.012, 0), c + Point3f(0, -0.014, 0), 0.066f0));
          color = RGBf(0.93, 0.9, 0.8), material = card, name = :breathmeter_card)
    # scale ticks every 0.1 V from 1.7 (left) to 2.1 (right), over a 90 degree arc
    for k in 0:8
        φ = deg2rad(135 - 90 * k / 8)
        d = Point3f(cos(φ), 0, sin(φ))
        r1, r2 = 0.05f0, (iseven(k) ? 0.062f0 : 0.057f0)
        lines!(scene, [c + Point3f(0, -0.016, 0) + r1 * d, c + Point3f(0, -0.016, 0) + r2 * d];
               color = :black, linewidth = 2, name = Symbol("breathmeter_tick", k))
    end
    BM[:needle] = Observable([c, c])
    lines!(scene, BM[:needle]; color = RGBf(0.6, 0.08, 0.05), linewidth = 3, name = :breathmeter_needle)
    BM[:c] = c
    BM[:scene] = scene
end

function NG.start!(::BreathMeter, game)
    game.stage === nothing && return
    if !haskey(BM, :jar)
        BM[:jp] = Main.JarBreath.Par(d = 1.5e-3); BM[:jar] = Main.JarBreath.State(BM[:jp])
        BM[:mp] = Main.Meter.Par(zero = 1.7, full = 0.4); BM[:ms] = Main.Meter.State()
        BM[:load] = true; BM[:rest_t] = 0.0; BM[:V] = Main.JarBreath.E0
    end
    bm_build!(game)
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
    θ = Main.Meter.step!(BM[:mp], BM[:ms], V, dt)
    φ = deg2rad(135) - θ                                   # 0 rad at 1.7 V on the left, sweep pi/2 to the right
    c = BM[:c] + Point3f(0, -0.018, 0)
    BM[:needle][] = [c, c + 0.058f0 * Point3f(cos(φ), 0, sin(φ))]
end

register!(BreathMeter())
