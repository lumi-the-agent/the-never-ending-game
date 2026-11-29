# A shell copper-plated in a clay-pot cell (s202, projects/electroplate.md): the solved secondary current distribution
# (physics/electroplate.jl, result in physics/data/electroplate-s202.jls) turned into copper thickness after a night, laid
# by the pots on the bench. Four finishes by the solved thickness: under 0.3 um the shell barely blushes, a flash, bright
# plate, and thick plate going matte as its grains coarsen. Worker:
#   submit_job(:clip; script = "movies/plating_still.jl", call = "plating_still", path = ..., kwargs = Dict(...))
using NeverendingGame, Makie, GeometryBasics, Serialization, LinearAlgebra
const NG = NeverendingGame

# Copper is opaque from ~0.1 um, so every bin is copper: thin plate copies the shell's smooth skin (bright), plate grown
# fast and thick (the ridges, where the current crowds) has coarse grains and goes satin, then matte and darker.
const PLATE_FINISH = (
    (base = (0.96, 0.68, 0.58), metallic = 1.0, roughness = 0.10),   # < 0.3 um: a bright flash in the hollows
    (base = (0.95, 0.64, 0.54), metallic = 1.0, roughness = 0.16),   # 0.3-3 um: bright plate
    (base = (0.90, 0.57, 0.44), metallic = 1.0, roughness = 0.38),   # 3-8 um: satin
    (base = (0.74, 0.45, 0.33), metallic = 0.9, roughness = 0.62))   # > 8 um: matte, coarse grains on the ridges
const PLATE_EDGES = (0.3e-6, 3e-6, 8e-6)

function plating_still(path; data = joinpath(@__DIR__, "..", "physics", "data", "electroplate-s202.jls"),
                       at = (6.15, -13.35), yaw = 0.6, eye_off = (0.18, 0.20, 0.13), look_z = 0.035,
                       size = (1280, 720), samples = 64, hour = 16.8)
    D = deserialize(data)
    # s202: a scratch game, released when the picture is made (a kept Game held a whole world per call: 59 GB once)
    NG.with_scratch_game(NG.game_root(), size) do g, root_scene
    w = g.world
    NG.skip_to_hour!(w, hour)
    scene = Scene(root_scene; viewport = Rect2i(0, 0, size...), lights = NG.stage_lights(w))
    cam3d!(scene)
    g.stage = NG.Stage(scene, w; show_names = false)
    for _ in 1:3
        Base.invokelatest(NG.step_systems!, g, 1 / 30)
    end
    base = NG.ground(w.island, (Float32(at[1]), Float32(at[2])))
    c, s = cos(yaw), sin(yaw)
    cx = sum(p -> p[1], D.ps) / length(D.ps); cy = sum(p -> p[2], D.ps) / length(D.ps)
    pw = [Point3f(base[1] + c * (p[1] - cx) - s * (p[2] - cy), base[2] + s * (p[1] - cx) + c * (p[2] - cy), base[3] + p[3] - 0.004f0)
          for p in D.ps]
    bins = [t < PLATE_EDGES[1] ? 1 : t < PLATE_EDGES[2] ? 2 : t < PLATE_EDGES[3] ? 3 : 4 for t in D.th_face]
    allf = [GLTriangleFace(f...) for f in D.faces]
    ns = GeometryBasics.normals(pw, allf)          # smooth normals from the whole heap, shared by every finish
    # the asset splits its vertices at uv seams: average the normals of vertices at the same place (no crumpled facets)
    key = Dict{NTuple{3,Int32},Vec3f}(); kf(p) = (round(Int32, p[1] * 1f4), round(Int32, p[2] * 1f4), round(Int32, p[3] * 1f4))
    for (p, n) in zip(pw, ns); key[kf(p)] = get(key, kf(p), Vec3f(0)) + n; end
    ns = [normalize(key[kf(p)]) for p in pw]
    for (b, fin) in enumerate(PLATE_FINISH)
        fs = [f for (f, k) in zip(allf, bins) if k == b]
        isempty(fs) && continue
        m = GeometryBasics.Mesh(pw, fs; normal = ns)
        mesh!(scene, m; color = RGBf(fin.base...), name = Symbol("plated_", b),
              material = NG.Hikari.Principled(base_color = fin.base, metallic = fin.metallic, roughness = fin.roughness))
    end
    eye = Point3f(base[1] + eye_off[1], base[2] + eye_off[2], base[3] + eye_off[3])
    target = Point3f(base[1], base[2], base[3] + look_z)
    NG.sync!(g.stage, w); NG.sync_actors!(g)
    foreach(p -> (p.visible[] = false), g.stage.overlay.plots)
    NG.sync_sun!(g.stage, w)
    rig = NG.CameraRig(; mode = :fixed); rig.eye = eye; rig.target = target
    NG.update_camera!(rig, w, scene, 0.0; snap = true)
    screen, oidn = NG.traced_screen(root_scene; denoise = true, max_depth = 8)
    img = Makie.colorbuffer(screen; samples)
    close(screen)
    NG.release_denoiser!(oidn)
    Makie.save(path, img)
    return (; path, I = D.I, hours = D.hours)
    end
end
