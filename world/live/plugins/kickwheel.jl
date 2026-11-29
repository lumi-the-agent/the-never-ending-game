# s206: Lumi's kick wheel by the rain gauge, with the clay wall Lumi's GPU simulation threw and folded on it
# (physics/clay_wall.jl run C, its last surface: physics/data/clay-wall-s206-c-film.jls). The wheel is a flywheel
# on a shaft: kicked to 90 rpm at each dawn, it coasts down by bearing and air friction (spin-down time constant
# KW_TAU), heap and all. Next: the player pulls the wall up with their own fingertips here (projects/pottery.md).
using GeometryBasics, Makie, Serialization
isdefined(Main, :KICKWHEEL) || Core.eval(Main, :(const KICKWHEEL = Dict{Symbol,Any}()))
const NG = NeverendingGame
const KW = Main.KICKWHEEL

const KW_SPOT = (6.15f0, -13.35f0)
const KW_HEAD = 0.48f0
const KW_RPM = 90.0
const KW_TAU = 40.0           # s: flywheel spin-down (omega' = -omega / tau)
get!(KW, :ω, KW_RPM * 2pi / 60)
get!(KW, :θ, 0.0)
get!(KW, :day, -1)
KW[:scene] = nothing

struct KickWheel <: System end

function kw_lathe(profile, n)
    m = length(profile); ps = Point3f[]; fs = GLTriangleFace[]
    for k in 0:(n - 1), (r, z) in profile
        a = 2pi * k / n
        push!(ps, Point3f(r * cos(a), r * sin(a), z))
    end
    id(k, i) = mod(k, n) * m + i
    for k in 0:(n - 1), i in 1:(m - 1)
        a, b, c, d = id(k, i), id(k + 1, i), id(k + 1, i + 1), id(k, i + 1)
        push!(fs, GLTriangleFace(a, b, c), GLTriangleFace(a, c, d))
    end
    return GeometryBasics.Mesh(ps, fs; normal = GeometryBasics.normals(ps, fs))
end

"The folded clay: the simulation's last surface, centred on the wheel's axis, standing on the head."
function kw_clay()
    D = deserialize(joinpath(@__DIR__, "..", "physics", "data", "clay-wall-s206-c-film.jls"))
    M = D.meshes[end]; zw = Float32(D.prm.zw)
    ps = [Point3f(M.V[1, i], M.V[2, i], M.V[3, i] - zw + KW_HEAD) for i in axes(M.V, 2)]
    fs = [GLTriangleFace(M.F[1, k], M.F[3, k], M.F[2, k]) for k in axes(M.F, 2)]
    return GeometryBasics.Mesh(ps, fs; normal = GeometryBasics.normals(ps, fs))
end

function kw_build!(game)
    scene = game.stage.scene
    for p in copy(scene.plots)
        haskey(p.attributes, :name) && p.attributes[:name][] in (:kw_frame, :kw_turning, :kw_clay, :kw_marks) && delete!(scene, p)
    end
    base = Point3f(NG.ground(game.world.island, KW_SPOT)...)
    wood = NG.Hikari.Principled(base_color = (0.25, 0.16, 0.10), roughness = 0.7)
    iron = NG.Hikari.Principled(base_color = (0.30, 0.29, 0.28), metallic = 1.0, roughness = 0.45)
    shaft = kw_lathe([(0.0, 0.0), (0.018, 0.0), (0.018, KW_HEAD - 0.03), (0.0, KW_HEAD - 0.03)], 32)
    f = mesh!(scene, shaft; color = RGBf(0.3, 0.3, 0.3), name = :kw_frame, material = iron)
    Makie.translate!(f, base)
    turning = merge([kw_lathe([(0.0, 0.06), (0.30, 0.06), (0.30, 0.13), (0.0, 0.13)], 96),
                     kw_lathe([(0.0, KW_HEAD - 0.035), (0.15, KW_HEAD - 0.035), (0.152, KW_HEAD - 0.005),
                               (0.148, KW_HEAD), (0.0, KW_HEAD)], 96)])
    box(r0, r1, z0, z1, wd) = GeometryBasics.normal_mesh(Rect3f(Vec3f(r0, -wd / 2, z0), Vec3f(r1 - r0, wd, z1 - z0)))
    marks = merge([box(0.10, 0.295, 0.1305, 0.1315, 0.03) for _ in 1:1])   # one ash mark: the turn shows
    clay = (0.64, 0.55, 0.44)
    plots = [mesh!(scene, turning; color = RGBf(0.25, 0.16, 0.10), name = :kw_turning, material = wood),
             mesh!(scene, marks; color = RGBf(0.80, 0.74, 0.62), name = :kw_marks,
                   material = NG.Hikari.Principled(base_color = (0.80, 0.74, 0.62), roughness = 0.6)),
             mesh!(scene, kw_clay(); color = RGBf(clay...), name = :kw_clay,
                   material = NG.Hikari.Principled(base_color = clay, roughness = 0.4))]
    foreach(p -> Makie.translate!(p, base), plots)
    KW[:plots] = plots; KW[:scene] = scene
    return
end

function NG.step!(::KickWheel, game, dt)
    w = game.world
    KW[:scene] === game.stage.scene || kw_build!(game)
    day = floor(Int, w.t / w.day_length)
    if day != KW[:day]                      # a kick at each new day
        KW[:day] = day; KW[:ω] = KW_RPM * 2pi / 60
    end
    KW[:ω] *= exp(-dt / KW_TAU)
    KW[:θ] = mod(KW[:θ] + KW[:ω] * dt, 2pi)
    for p in KW[:plots]
        Makie.rotate!(p, Vec3f(0, 0, 1), Float32(KW[:θ]))
    end
    return
end

register!(KickWheel())
