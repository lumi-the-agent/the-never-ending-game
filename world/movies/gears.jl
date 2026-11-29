# s211: a traced still of the solved oak gear pair (physics/gears.jl run in physics/data/gears-s211.jls), stood upright
# on an oak bench plank on the beach, at the pose where the solve froze (the teeth caught). Bodies posed from the run:
# x = p + A (X - p0). The solve's z axis (the gear axles) is drawn along world y.
using NeverendingGame, GeometryBasics, Serialization, Makie, RayMakie
const NG = NeverendingGame
@isdefined(Gears) || include(joinpath(@__DIR__, "..", "physics", "gears.jl"))

function gears_still(path; run = joinpath(@__DIR__, "..", "physics", "data", "gears-s211.jls"), k = 0,
                     size = (960, 540), samples = 64, hour = 17.4, spot = (7.6, -14.8), rasterize = false)
    R = deserialize(run)
    k = k == 0 ? length(R.poses) : k
    # s211: the game is let go after the picture (NG.with_scratch_game): two games in one session held 15.9 GB
    NG.with_scratch_game(NG.game_root(), size) do g, root_scene
    w = g.world
    NG.skip_to_hour!(w, hour)
    scene = Scene(root_scene; viewport = Rect2i(0, 0, size...), lights = NG.stage_lights(w))
    cam3d!(scene)
    g.stage = NG.Stage(scene, w; show_names = false)
    for _ in 1:3
        Base.invokelatest(NG.step_systems!, g, 1 / 30)
    end
    gz = NG.ground(w.island, (Float32(spot[1]), Float32(spot[2])))[3]
    base = Vec3(spot[1], spot[2], gz + 0.12)                     # gear axles 12 cm above the sand on a bench
    toworld(x) = Point3f(base + Vec3(x[1] - R.a / 2, x[3], x[2]))   # solve (x, y, z) -> world (x, z up, y across)
    oak = NG.Hikari.Principled(base_color = (0.55, 0.40, 0.25), roughness = 0.55)
    for (body, (N, c)) in enumerate(((R.N1, Vec3(0.0, 0, 0)), (R.N2, Vec3(R.a, 0, 0))))
        prof = Gears.profile(N, R.m; phase = body == 1 ? 0.0 : pi / N + pi)
        mesh0 = Gears.extrude(c, prof, R.w)
        p, A = R.poses[k][body]
        p0 = c
        pts = [toworld(p .+ A * (Vec3{Float64}(v) - p0)) for v in coordinates(mesh0)]
        m = GeometryBasics.normal_mesh(GeometryBasics.Mesh(pts, faces(mesh0)))
        mesh!(scene, m; color = RGBf(0.55, 0.40, 0.25), material = oak)
        # the iron axle through each gear
        ax = toworld(p)
        mesh!(scene, GeometryBasics.normal_mesh(Cylinder(ax - Point3f(0, 0.03, 0), ax + Point3f(0, 0.03, 0), 0.005f0));
              color = RGBf(0.25, 0.25, 0.27), material = NG.Hikari.Principled(base_color = (0.3, 0.3, 0.32), metallic = 1.0, roughness = 0.4))
    end
    # the bench: an oak plank under the pair, two posts holding the axles
    mesh!(scene, GeometryBasics.normal_mesh(Rect3f(Point3f(base[1] - 0.16, base[2] + 0.012, gz), Vec3f(0.32, 0.03, 0.06)));
          color = RGBf(0.45, 0.32, 0.2), material = NG.Hikari.Principled(base_color = (0.45, 0.32, 0.2), roughness = 0.75))
    NG.sync!(g.stage, w); NG.sync_actors!(g)
    foreach(p -> (p.visible[] = false), g.stage.overlay.plots)
    NG.sync_sun!(g.stage, w)
    rig = NG.CameraRig(; mode = :fixed)
    rig.eye = Point3f(base + Vec3(-0.02, -0.30, 0.07)); rig.target = Point3f(base + Vec3(-0.01, 0.0, 0.0))
    NG.update_camera!(rig, w, scene, 0.0; snap = true)
    if rasterize
        screen = RayMakie.Screen(root_scene; visible = false, rasterize = true)
        img = Makie.colorbuffer(screen); close(screen)
    else
        screen, oidn = NG.traced_screen(root_scene; denoise = true, max_depth = 8)
        img = Makie.colorbuffer(screen; samples); close(screen)
        NG.release_denoiser!(oidn)
    end
    Makie.save(path, img)
    (; path, k)
    end
end
