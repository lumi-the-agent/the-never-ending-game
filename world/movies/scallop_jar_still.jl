# One scallop plating in the blue jar (s203, projects/electroplate.md, the retake of 'Copper where the current crowds'):
# the procedural scallop (physics/scallop.jl) with its solved copper thickness after 8 h (physics/data/scallop-s203.jls,
# Electroplate.solve at 0.25 A: ear tips 47 um, rim 35, dome 18, the cup's hollow 13) hangs on a copper wire from a twig
# across a glass jar of blue copper sulfate; an iron strip stands in the jar as the other side. Thickness drives the
# finish smoothly: per-vertex thickness averaged over neighbours, eight finishes in small steps (thin = bright pink
# copper, thick = satin-matte and darker), shared smooth normals so no facet shows. Dusk, a lantern beside the jar.
#   submit_job(:clip; script = "movies/scallop_jar_still.jl", call = "scallop_jar_still", path = ..., kwargs = ...)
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

function box_mesh(lo, hi)
    c = [Point3f(x, y, z) for z in (lo[3], hi[3]) for y in (lo[2], hi[2]) for x in (lo[1], hi[1])]
    q = ((1, 3, 4, 2), (5, 6, 8, 7), (1, 2, 6, 5), (3, 7, 8, 4), (1, 5, 7, 3), (2, 4, 8, 6))
    fs = GLTriangleFace[]
    for (a, b, cc, d) in q; push!(fs, GLTriangleFace(a, b, cc), GLTriangleFace(a, cc, d)); end
    return GeometryBasics.Mesh(c, fs)
end

"A thin rod (wire, twig) from a to b, radius r."
rod(a, b, r) = GeometryBasics.mesh(GeometryBasics.Cylinder(Point3f(a...), Point3f(b...), Float32(r)))

const NBIN = 8

function scallop_jar_still(path; data = joinpath(@__DIR__, "..", "physics", "data", "scallop-s203.jls"),
                           at = (6.15, -13.35), eye_off = (0.05, -0.34, 0.15), look = (0.0, 0.0, 0.075),
                           size = (1280, 720), samples = 64, hour = 17.9, lamp = 10.0,
                           absorb = (9.0, 2.4, 0.5), lamp_at = (0.17, -0.06, 0.13), lamp_r = 0.022, shell_dy = 0.0,
                           shell_dz = 0.0, rough = (0.12, 0.62))
    D = deserialize(data)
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
    # the jar: glass, 7 cm radius, 17 cm tall, 3 mm wall, open top; the liquid to 13 cm
    R, H, t, Hl = 0.07, 0.17, 0.003, 0.13
    jar = lathe([(0.0, 0.0), (R, 0.0), (R, H), (R - t, H), (R - t, t), (0.0, t)], 96)
    jar = GeometryBasics.Mesh([p + base for p in GeometryBasics.coordinates(jar)], GeometryBasics.faces(jar))
    mesh!(scene, jar; color = RGBf(0.85, 0.92, 0.95), name = :jar_glass, material = NG.Hikari.MediumInterface(NG.Hikari.Glass(ior = 1.5); inside = nothing, shadows = 1.5f0))
    rl = R - t - 0.0006
    liq = lathe([(0.0, t + 0.0006), (rl, t + 0.0006), (rl, Hl), (0.0, Hl)], 96)
    liq = GeometryBasics.Mesh([p + base for p in GeometryBasics.coordinates(liq)], GeometryBasics.faces(liq))
    # copper sulfate: absorbs red strongly, green a little (Cu2+ band near 800 nm): deep clear blue over 13 cm
    blue = NG.Hikari.HomogeneousMedium(σ_a = NG.Hikari.RGBSpectrum(Float32(absorb[1]), Float32(absorb[2]), Float32(absorb[3])), σ_s = NG.Hikari.RGBSpectrum(0.05f0))
    mesh!(scene, liq; color = RGBf(0.2, 0.45, 0.9), name = :jar_liquid,
          material = NG.Hikari.MediumInterface(NG.Hikari.Glass(ior = 1.33); inside = blue, shadows = 1.33f0))
    # the scallop, hung hinge-up: its cup's hollow faces the camera (-y), the bottom of the fan 2.5 cm off the floor
    ps = D.ps; faces = D.faces
    cy = (minimum(p -> p[2], ps) + maximum(p -> p[2], ps)) / 2
    pw = [P(p[1], p[2] - cy + shell_dy, p[3] + 0.025 + shell_dz) for p in ps]
    th = Float64.(D.th_um)
    nb = [Int[] for _ in ps]
    for f in faces, a in Tuple(f), b in Tuple(f); a != b && push!(nb[a], b); end
    for _ in 1:4
        th = [0.5 * th[i] + 0.5 * sum(th[j] for j in nb[i]) / max(length(nb[i]), 1) for i in eachindex(th)]
    end
    lo, hi = 12.0, 42.0
    s(x) = clamp((x - lo) / (hi - lo), 0.0, 1.0)
    # s203: Scallop.mesh() wound its skins inward (normals into the shell: a black silhouette in takes a-d): flip
    allf = [GLTriangleFace(f[1], f[3], f[2]) for f in faces]
    ns = GeometryBasics.normals(pw, allf)
    for b in 1:NBIN
        fs = [f for f in allf if clamp(floor(Int, s(sum(th[i] for i in Tuple(f)) / 3) * NBIN) + 1, 1, NBIN) == b]
        isempty(fs) && continue
        u = (b - 0.5) / NBIN
        col = (0.97 - 0.25u, 0.70 - 0.27u, 0.60 - 0.30u)
        mesh!(scene, GeometryBasics.Mesh(pw, fs; normal = ns); color = RGBf(col...), name = Symbol("plate_", b),
              material = NG.Hikari.Principled(base_color = col, metallic = 1.0, roughness = rough[1] + (rough[2] - rough[1]) * u))
    end
    hinge = maximum(p -> p[3], ps) + 0.025 + shell_dz
    copper = NG.Hikari.Principled(base_color = (0.95, 0.62, 0.50), metallic = 1.0, roughness = 0.25)
    mesh!(scene, rod(P(0, 0, hinge - 0.004), P(0, 0, H + 0.008), 0.0007); color = RGBf(0.9, 0.55, 0.4),
          name = :plate_wire, material = copper)
    wood = NG.Hikari.Principled(base_color = (0.36, 0.25, 0.16), roughness = 0.8)
    mesh!(scene, rod(P(-0.095, 0, H + 0.006), P(0.095, 0.004, H + 0.006), 0.005); color = RGBf(0.36, 0.25, 0.16),
          name = :jar_twig, material = wood)
    # the iron side: a dark strip standing at the jar's left wall, its wire over the rim
    iron = NG.Hikari.Principled(base_color = (0.32, 0.31, 0.30), metallic = 1.0, roughness = 0.55)
    mesh!(scene, box_mesh(P(-0.061, -0.016, 0.012), P(-0.0585, 0.016, H + 0.02)); color = RGBf(0.3, 0.3, 0.3),
          name = :jar_iron, material = iron)
    mesh!(scene, rod(P(-0.06, 0, H + 0.02), P(-0.15, 0.02, 0.02), 0.0008); color = RGBf(0.9, 0.55, 0.4),
          name = :iron_wire, material = copper)
    # a lantern beside the jar: a warm area light
    if lamp > 0
    lampc = P(lamp_at...)
    mesh!(scene, GeometryBasics.mesh(Sphere(lampc, Float32(lamp_r))); color = RGBf(1, 0.7, 0.4), name = :jar_lamp,
          material = NG.Hikari.Emission(color = (1.0, 0.66, 0.36), strength = Float32(lamp)))
    end
    eye = P(eye_off...)
    target = P(look...)
    NG.sync!(g.stage, w); NG.sync_actors!(g)
    foreach(p -> (p.visible[] = false), g.stage.overlay.plots)
    NG.sync_sun!(g.stage, w)
    rig = NG.CameraRig(; mode = :fixed); rig.eye = eye; rig.target = target
    NG.update_camera!(rig, w, scene, 0.0; snap = true)
    screen, oidn = NG.traced_screen(root_scene; denoise = true, max_depth = 12)
    img = Makie.colorbuffer(screen; samples)
    close(screen)
    NG.release_denoiser!(oidn)
    Makie.save(path, img)
    return (; path, hours = D.hours)
    end
end
