# s211: a sundial on the beach by the cove. The island's sun (NG.sun) moves on a cone around the world y axis:
# dir = normalize(cos a, -0.45, sin a), a = pi (h - 6) / 14 between 6:00 and 20:00. So this sky's pole is the y axis,
# and a dial is EQUATORIAL here when its face stands upright facing -y with its bronze rod (the gnomon) along y.
# Nothing moves the shadow but the sun: the renderer casts it. The hour studs sit where that sun's shadow of the
# rod tip falls at each full hour (angle a + pi on the face), big ones at 6, 12 and 18.
using GeometryBasics, Makie, LinearAlgebra
const NG = NeverendingGame
isdefined(Main, :SUNDIAL) || Core.eval(Main, :(const SUNDIAL = Dict{Symbol,Any}()))
const SD = Main.SUNDIAL

const SD_SPOT = (8.0f0, -14.6f0)
const SD_R = 0.30f0          # face radius
const SD_H = 0.55f0          # face centre above the sand
const SD_L = 0.11f0          # gnomon length: its tip's shadow falls 24-26 cm from the foot

struct Sundial <: System end

function sd_build!(game)
    scene = game.stage.scene
    for p in copy(scene.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "sundial") && delete!(scene, p)
    end
    gz = NG.ground(game.world.island, SD_SPOT)[3]
    c = Point3f(SD_SPOT[1], SD_SPOT[2], gz + SD_H)
    stone = NG.Hikari.Principled(base_color = (0.78, 0.72, 0.62), roughness = 0.8)
    dark = NG.Hikari.Principled(base_color = (0.22, 0.2, 0.18), roughness = 0.6)
    bronze = NG.Hikari.Principled(base_color = (0.72, 0.45, 0.2), metallic = 1.0, roughness = 0.3)
    # pedestal and the upright face (a thick disc whose axis is y)
    mesh!(scene, GeometryBasics.normal_mesh(Cylinder(Point3f(c[1], c[2], gz - 0.05f0), Point3f(c[1], c[2], c[3] - SD_R + 0.04f0), 0.09f0));
          color = RGBf(0.7, 0.65, 0.56), material = stone, name = :sundial_post)
    mesh!(scene, GeometryBasics.normal_mesh(Cylinder(c + Point3f(0, -0.015, 0), c + Point3f(0, 0.025, 0), SD_R));
          color = RGBf(0.78, 0.72, 0.62), material = stone, name = :sundial_face)
    # the gnomon along -y (toward the sun's side), out of the face's centre
    mesh!(scene, GeometryBasics.normal_mesh(Cylinder(c + Point3f(0, -0.01, 0), c + Point3f(0, -0.015f0 - SD_L, 0), 0.01f0));
          color = RGBf(0.72, 0.45, 0.2), material = bronze, name = :sundial_gnomon)
    # the nodus: a bronze bead at the rod's tip; its shadow dot is the reading (a 6 mm rod's shadow was too thin to see)
    mesh!(scene, GeometryBasics.normal_mesh(Sphere(c + Point3f(0, -0.015f0 - SD_L, 0), 0.022f0));
          color = RGBf(0.72, 0.45, 0.2), material = bronze, name = :sundial_nodus)
    # hour studs where the rod tip's shadow falls at each full hour
    # the studs sit exactly where NG.sun's shadow of the rod tip falls (its evening elevation floor included:
    # elev = max(0.2 + 0.15 night_factor, sin a)); the shadow offset on the face is L (-cos a, -elev) / 0.45
    sstep(e0, e1, x) = (t = clamp((x - e0) / (e1 - e0), 0, 1); t * t * (3 - 2t))
    for h in 6:20
        a = pi * (h - 6) / 14
        nf = 1 - sstep(-0.1, 0.25, sin(a))
        e = max(0.2 + 0.15 * nf, sin(a))
        off = SD_L .* (-cos(a), -e) ./ 0.45
        p = c + Point3f(off[1], -0.016f0, off[2])
        big = h in (6, 12, 18)
        mesh!(scene, GeometryBasics.normal_mesh(Sphere(p, big ? 0.014f0 : 0.008f0));
              color = RGBf(0.22, 0.2, 0.18), material = dark, name = Symbol("sundial_h", h))
    end
    SD[:scene] = scene
end

function NG.start!(::Sundial, game)
    game.stage === nothing && return
    sd_build!(game)
end

function NG.step!(::Sundial, game, dt)
    game.stage === nothing && return
    get(SD, :scene, nothing) === game.stage.scene || sd_build!(game)
end

register!(Sundial())
