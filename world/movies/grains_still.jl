# Two etched lead plate pieces on the cove sand (s209, project platerange): the grain maps solved by physics/grains.jl
# (Kobayashi phase field + Thevoz-Rappaz nucleation, physics/data/grains-s209.jls): left cooled slowly (q 0.3), right
# chilled (q 4). Each grain's crystal orientation sets how its etched facets catch the light: eight finishes from
# bright and smooth to dull, by |cos 2 theta|, so grains flash differently under the low sun. A slight relief per
# grain (etching takes grains down at different rates) so the boundaries read as fine grooves.
#   submit_job(:clip; script = "movies/grains_still.jl", call = "grains_still", path = ..., kwargs = ...)
using NeverendingGame, Makie, GeometryBasics, Serialization, LinearAlgebra
const NG = NeverendingGame

const GNBIN = 8

function grain_plate!(scene, G, o, side, name; cut = 160, rel = 0.00025f0)
    n = size(G.g, 1); m = min(cut, n); h = side / m
    ps = Point3f[]; fs = [GLTriangleFace[] for _ in 1:GNBIN]
    relief(i, j) = (gi = G.g[i, j]; gi > 0 ? rel * Float32(abs(cos(2G.th[gi]))) : 0f0)
    for j in 0:m, i in 0:m
        ii, jj = clamp(i, 1, m), clamp(j, 1, m)
        push!(ps, o + Point3f(i * h, j * h, relief(ii, jj)))
    end
    id(i, j) = j * (m + 1) + i + 1
    for j in 1:m, i in 1:m
        gi = G.g[i, j]
        # a boundary cell (neighbour in another grain) is the groove: darkest bin
        bnd = (i < m && G.g[i + 1, j] != gi) || (j < m && G.g[i, j + 1] != gi)
        b = (gi == 0 || bnd) ? 1 : clamp(floor(Int, abs(cos(2G.th[gi])) * (GNBIN - 1)) + 2, 2, GNBIN)
        a, bb, c, d = id(i - 1, j - 1), id(i, j - 1), id(i, j), id(i - 1, j)
        push!(fs[b], GLTriangleFace(a, bb, c), GLTriangleFace(a, c, d))
    end
    for b in 1:GNBIN
        isempty(fs[b]) && continue
        u = (b - 1) / (GNBIN - 1)                 # 0 groove .. 1 brightest facet
        col = b == 1 ? (0.16, 0.16, 0.18) : (0.42 + 0.45u, 0.43 + 0.45u, 0.46 + 0.42u)
        mesh!(scene, GeometryBasics.Mesh(ps, fs[b]); color = RGBf(col...), name = Symbol(name, "_", b),
              material = NG.Hikari.Principled(base_color = col, metallic = 1.0, roughness = 0.55 - 0.45u))
    end
    # the plate's body under the etched face: 6 mm of lead
    lo = o - Point3f(0, 0, 0.006); hi = o + Point3f(side, side, -0.00005)
    c = [Point3f(x, y, z) for z in (lo[3], hi[3]) for y in (lo[2], hi[2]) for x in (lo[1], hi[1])]
    q = ((1, 3, 4, 2), (5, 6, 8, 7), (1, 2, 6, 5), (3, 7, 8, 4), (1, 5, 7, 3), (2, 4, 8, 6))
    bf = GLTriangleFace[]
    for (a, b2, cc, d) in q; push!(bf, GLTriangleFace(a, b2, cc), GLTriangleFace(a, cc, d)); end
    mesh!(scene, GeometryBasics.Mesh(c, bf); color = RGBf(0.45, 0.46, 0.49), name = Symbol(name, "_body"),
          material = NG.Hikari.Principled(base_color = (0.45, 0.46, 0.49), metallic = 1.0, roughness = 0.6))
end

function grains_still(path; data = joinpath(@__DIR__, "..", "physics", "data", "grains-s209.jls"),
                      at = (6.8, -16.2), side = 0.07, gap = 0.02, eye_off = (0.0, -0.16, 0.10), look = (0.0, 0.02, 0.0),
                      size = (960, 540), samples = 64, hour = 17.6)
    D = deserialize(data)
    ENV["MANTLE_COMPILE_TASKS"] = "1"
    NG.with_scratch_game(NG.game_root(), size) do g, root_scene
    w = g.world
    NG.skip_to_hour!(w, hour)
    scene = Scene(root_scene; viewport = Rect2i(0, 0, size...), lights = NG.stage_lights(w))
    cam3d!(scene)
    g.stage = NG.Stage(scene, w; show_names = false)
    Base.invokelatest(NG.step_systems!, g, 1 / 30)
    base = Point3f(NG.ground(w.island, (Float32(at[1]), Float32(at[2])))...) + Point3f(0, 0, 0.004)
    grain_plate!(scene, D.slow, base + Point3f(-side - gap / 2, 0, 0), side, :grains_slow)
    grain_plate!(scene, D.fast, base + Point3f(gap / 2, 0, 0), side, :grains_fast)
    eye = base + Point3f(eye_off...)
    target = base + Point3f(look...)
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
    return (; path)
    end
end

"""
The same two plates without loading the island (s209: whole-game traces hit the worker's 14 GB limit): a patch of
rippled damp sand under the real sky model (SunSkyLight, the game's sun at `elev` degrees), no other geometry.
"""
function grains_still_bare(path; data = joinpath(@__DIR__, "..", "physics", "data", "grains-s209.jls"), side = 0.07,
                           gap = 0.02, eye_off = (0.0, -0.13, 0.075), look = (0.0, 0.025, 0.0), size = (960, 540),
                           samples = 64, elev = 14.0, azim = 70.0)
    D = deserialize(data)
    e, a = deg2rad(elev), deg2rad(azim)
    sdir = Vec3f(cos(e) * cos(a), cos(e) * sin(a), sin(e))         # toward the sun (s209: the other sign = night)
    root = Scene(; size)
    scene = Scene(root; viewport = Rect2i(0, 0, size...),
                  lights = [Makie.SunSkyLight(sdir; intensity = 1f0, turbidity = 2.5f0, ground_enabled = true),
                            Makie.AmbientLight(RGBf(0.3, 0.32, 0.4))])
    cam3d!(scene)
    # damp sand: a 60 cm patch with small wind ripples
    n = 300; L = 3.0
    ps = [Point3f(-L / 2 + L * i / n, -L / 2 + L * j / n,
                  0.0001f0 * sin(Float32(2pi * (i / n * L) / 0.035 + 0.6 * sin(6.0 * j / n))) - 0.006f0)
          for j in 0:n for i in 0:n]
    fs = GLTriangleFace[]
    id(i, j) = j * (n + 1) + i + 1
    for j in 1:n, i in 1:n
        push!(fs, GLTriangleFace(id(i - 1, j - 1), id(i, j - 1), id(i, j)), GLTriangleFace(id(i - 1, j - 1), id(i, j), id(i - 1, j)))
    end
    nrm = GeometryBasics.normals(ps, fs)
    dry = [f for f in fs if ps[f[1]][1] < 0]; wet = [f for f in fs if ps[f[1]][1] >= 0]
    mesh!(scene, GeometryBasics.Mesh(ps, dry; normal = nrm); color = RGBf(0.80, 0.70, 0.52),
          name = :sand_dry, material = NG.Hikari.Diffuse(color = (0.80, 0.70, 0.52), roughness = 1f0))
    mesh!(scene, GeometryBasics.Mesh(ps, wet; normal = nrm); color = RGBf(0.45, 0.37, 0.27),
          name = :sand_wet, material = NG.Hikari.Diffuse(color = (0.45, 0.37, 0.27), roughness = 1f0))
    base = Point3f(0, 0, 0)
    grain_plate!(scene, D.slow, base + Point3f(-side - gap / 2, 0, 0), side, :grains_slow; rel = 0f0)
    grain_plate!(scene, D.fast, base + Point3f(gap / 2, 0, 0), side, :grains_fast; rel = 0f0)
    update_cam!(scene, Vec3f(eye_off...), Vec3f(look...), Vec3f(0, 0, 1))
    screen, oidn = NG.traced_screen(root; denoise = true, max_depth = 8)
    img = Makie.colorbuffer(screen; samples)
    close(screen)
    NG.release_denoiser!(oidn)
    Makie.save(path, img)
    return (; path)
end
