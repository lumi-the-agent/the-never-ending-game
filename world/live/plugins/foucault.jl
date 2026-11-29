# s197: a Foucault pendulum on the meadow. A 10 cm brass bob (4.45 kg) on a 2.4 m cord under an oak tripod swings
# under gravity, slowed by the air's drag on a sphere (0.5 rho Cd A v^2, Cd 0.47), and the Coriolis force of an island
# at 48 deg north turns its swing plane by Omega sin(lat) = 11.2 deg an hour (clockwise seen from above). Nothing
# turns it but the equations: x'' = -g/L x + 2 Omega sin(lat) y' - drag, y'' = -g/L y - 2 Omega sin(lat) x' - drag
# (small swing, 7 deg). Lumi gave it its first push when it was set up.
using GeometryBasics, Makie, LinearAlgebra
isdefined(Main, :FOUCAULT) || Core.eval(Main, :(const FOUCAULT = Dict{Symbol,Any}()))
const NG = NeverendingGame
const FC = Main.FOUCAULT

const FC_SPOT = (5.5f0, -19.0f0)
const FC_L = 2.4                      # cord, m
const FC_TOP = 2.65                   # pivot height over the ground, m
const FC_R = 0.05                     # bob radius, m
const FC_M = 8500 * 4 / 3 * pi * FC_R^3
const FC_K = 0.5 * 1.2 * 0.47 * pi * FC_R^2 / FC_M   # quadratic drag per metre
const FC_F = 2 * 7.2921e-5 * sin(deg2rad(48.0))       # Coriolis
FC[:scene] = nothing
haskey(FC, :s) || (FC[:s] = [0.30, 0.0, 0.0, 0.0])    # x, y, vx, vy: the first push, 30 cm out

struct Foucault <: System end

function fc_drop!(scene)
    for p in copy(scene.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "foucault_") && delete!(scene, p)
    end
end

function fc_draw!(game)
    scene = game.stage.scene
    fc_drop!(scene)
    g = NG.ground(game.world.island, FC_SPOT)
    pivot = Point3f(g[1], g[2], g[3] + FC_TOP)
    oak = NG.Hikari.Principled(base_color = (0.45, 0.32, 0.2), roughness = 0.75)
    for k in 0:2
        a = 2pi * k / 3 + 0.3
        foot = Point3f(g[1] + 1.1cos(a), g[2] + 1.1sin(a), NG.ground(game.world.island, (Float32(g[1] + 1.1cos(a)), Float32(g[2] + 1.1sin(a))))[3])
        mesh!(scene, Cylinder(foot, pivot + Point3f(0, 0, 0.08), 0.035f0); color = RGBf(0.45, 0.32, 0.2), material = oak,
              name = Symbol("foucault_leg", k))
    end
    cord = mesh!(scene, Cylinder(Point3f(0, 0, 0), Point3f(0, 0, -1), 0.004f0); color = RGBf(0.85, 0.8, 0.7),
                 material = NG.Hikari.Principled(base_color = (0.85, 0.8, 0.7), roughness = 0.9), name = :foucault_cord)
    bob = mesh!(scene, Sphere(Point3f(0, 0, 0), Float32(FC_R)); color = RGBf(0.78, 0.6, 0.28),
                material = NG.Hikari.Principled(base_color = (0.78, 0.6, 0.28), metallic = 1, roughness = 0.22), name = :foucault_bob)
    FC[:pivot] = pivot; FC[:cord] = cord; FC[:bob] = bob; FC[:scene] = scene
    NG.emit!(game.world, :pendulum_set_up; cord_m = FC_L, bob_kg = round(FC_M; digits = 2), turn_deg_per_hour = round(rad2deg(FC_F / 2) * 3600; digits = 1))
end

function fc_pose!()
    x, y = FC[:s][1], FC[:s][2]
    z = -sqrt(max(FC_L^2 - x^2 - y^2, 0.0))
    d = Vec3f(x, y, z)
    p = FC[:pivot]
    Makie.translate!(FC[:cord], p)
    Makie.rotate!(FC[:cord], Makie.rotation_between(Vec3f(0, 0, -1), normalize(d)))
    Makie.scale!(FC[:cord], 1, 1, Float32(FC_L))
    Makie.translate!(FC[:bob], p + d * Float32((FC_L + FC_R) / FC_L))
end

function NG.step!(::Foucault, game, dt)
    get(FC, :scene, nothing) === game.stage.scene || fc_draw!(game)
    s = FC[:s]; w2 = 9.81 / FC_L
    n = max(1, ceil(Int, dt / 0.005)); h = dt / n
    for _ in 1:n                                   # semi-implicit Euler, 5 ms steps (period 3.1 s)
        v = hypot(s[3], s[4])
        ax = -w2 * s[1] + FC_F * s[4] - FC_K * v * s[3]
        ay = -w2 * s[2] - FC_F * s[3] - FC_K * v * s[4]
        s[3] += ax * h; s[4] += ay * h
        s[1] += s[3] * h; s[2] += s[4] * h
    end
    # the swing plane's heading: the main axis of where the bob has been (running x^2, xy, y^2 over ~10 swings)
    c = get!(FC, :cov, [0.0, 0.0, 0.0]); r = min(dt / 30, 1.0)
    c[1] += r * (s[1]^2 - c[1]); c[2] += r * (s[1] * s[2] - c[2]); c[3] += r * (s[2]^2 - c[3])
    heading = mod(rad2deg(0.5 * atan(2c[2], c[1] - c[3])), 180)
    turned = mod(round(Int, heading / 5), 36)        # 0 and 180 deg are the same plane
    turned != get(FC, :turned, turned) && NG.emit!(game.world, :pendulum_turned; heading_deg = round(heading; digits = 1))
    FC[:turned] = turned
    fc_pose!()
    return
end

register!(Foucault())
