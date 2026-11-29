# A thrown clay wall on Lumi's kick wheel (s204, projects/pottery.md step 1): the surface of the MPM clay
# (physics/clay_wall.jl solved on the GPU, physics/clay_surface.jl's marching cubes) at frame `frame`, standing on
# the wheel head of a wooden kick wheel by the pots, wet clay in low evening sun.
#   submit_job(:clip; script = "movies/clay_wall_still.jl", call = "clay_wall_still", path = ..., kwargs = ...)
# One Lava kernel compile at a time (Mantle compilekernels!): four at once took the worker past 14 GB (s205).
ENV["MANTLE_COMPILE_TASKS"] = "1"
using NeverendingGame, Makie, GeometryBasics, Serialization, LinearAlgebra
const NG = NeverendingGame

"A closed solid of revolution about z from a closed (r, z) profile, `n` segments."
function lathe(profile, n)
    m = length(profile)
    ps = Point3f[]; fs = GLTriangleFace[]
    for k in 0:(n - 1), (r, z) in profile
        a = 2pi * k / n
        push!(ps, Point3f(r * cos(a), r * sin(a), z))
    end
    id(k, i) = mod(k, n) * m + mod(i - 1, m) + 1
    for k in 0:(n - 1), i in 1:m
        a, b, c, d = id(k, i), id(k + 1, i), id(k + 1, i + 1), id(k, i + 1)
        push!(fs, GLTriangleFace(a, b, c), GLTriangleFace(a, c, d))
    end
    return GeometryBasics.Mesh(ps, fs; normal = GeometryBasics.normals(ps, fs))
end
moved(m, o) = GeometryBasics.Mesh([p + o for p in GeometryBasics.coordinates(m)], GeometryBasics.faces(m))

function clay_wall_still(path; data = joinpath(@__DIR__, "..", "physics", "data", "clay-wall-s204-mesh.jls"),
                         frame = 1, at = (6.15, -13.35), eye_off = (0.42, -0.62, 0.78), look = (0.0, 0.0, 0.58),
                         size = (1280, 720), samples = 96, hour = 17.4, flip = false,
                         clay = (0.50, 0.33, 0.24), clay_rough = 0.32)
    D = deserialize(data)
    M = D.meshes[frame]
    NG.with_scratch_game(NG.game_root(), size) do g, root_scene
    w = g.world
    NG.skip_to_hour!(w, hour)
    scene = Scene(root_scene; viewport = Rect2i(0, 0, size...), lights = NG.stage_lights(w))
    cam3d!(scene)
    g.stage = NG.Stage(scene, w; show_names = false)
    for _ in 1:3
        Base.invokelatest(NG.step_systems!, g, 1 / 30)
    end
    base = Point3f(NG.ground(w.island, (Float32(at[1]), Float32(at[2])))...)
    P(x, y, z) = base + Point3f(x, y, z)
    head = 0.48                                     # the wheel head's top, 48 cm over the sand
    wood = NG.Hikari.Principled(base_color = (0.42, 0.29, 0.18), roughness = 0.7)
    iron = NG.Hikari.Principled(base_color = (0.30, 0.29, 0.28), metallic = 1.0, roughness = 0.45)
    # the kick wheel: a heavy wooden flywheel at the foot, an iron shaft, the wooden head with a slip-wet rim
    fly = lathe([(0.0, 0.06), (0.30, 0.06), (0.30, 0.13), (0.0, 0.13)], 128)
    mesh!(scene, moved(fly, base); color = RGBf(0.42, 0.29, 0.18), name = :kick_flywheel, material = wood)
    shaft = lathe([(0.0, 0.0), (0.018, 0.0), (0.018, head - 0.03), (0.0, head - 0.03)], 48)
    mesh!(scene, moved(shaft, base); color = RGBf(0.3, 0.3, 0.3), name = :wheel_shaft, material = iron)
    hd = lathe([(0.0, head - 0.035), (0.15, head - 0.035), (0.152, head - 0.005), (0.148, head), (0.0, head)], 128)
    mesh!(scene, moved(hd, base); color = RGBf(0.42, 0.29, 0.18), name = :wheel_head, material = wood)
    slip = lathe([(0.0, head), (0.14, head), (0.14, head + 0.0008), (0.0, head + 0.0008)], 128)
    mesh!(scene, moved(slip, base); color = RGBf(clay...), name = :wheel_slip,
          material = NG.Hikari.Principled(base_color = clay .* 0.85, roughness = 0.18))
    # the clay: the solved surface, the wheel head's top at the sim's z_wheel
    zw = Float32(D.prm.zw)
    ps = [P(M.V[1, i], M.V[2, i], M.V[3, i] - zw + head) for i in axes(M.V, 2)]
    fs = [flip ? GLTriangleFace(M.F[1, k], M.F[3, k], M.F[2, k]) : GLTriangleFace(M.F[1, k], M.F[2, k], M.F[3, k])
          for k in axes(M.F, 2)]
    ns = GeometryBasics.normals(ps, fs)
    mesh!(scene, GeometryBasics.Mesh(ps, fs; normal = ns); color = RGBf(clay...), name = :clay_wall,
          material = NG.Hikari.Principled(base_color = clay, roughness = clay_rough))
    eye = P(eye_off...)
    target = P(look...)
    NG.sync!(g.stage, w); NG.sync_actors!(g)
    foreach(p -> (p.visible[] = false), g.stage.overlay.plots)
    NG.sync_sun!(g.stage, w)
    rig = NG.CameraRig(; mode = :fixed); rig.eye = eye; rig.target = target
    NG.update_camera!(rig, w, scene, 0.0; snap = true)
    NG.give_back_memory!()      # the scratch game's init leaves GPU pool blocks and C heap pages behind
    screen, oidn = NG.traced_screen(root_scene; denoise = true, max_depth = 8)
    img = Makie.colorbuffer(screen; samples)
    close(screen)
    NG.release_denoiser!(oidn)
    Makie.save(path, img)
    return (; path, t = M.t)
    end
end
