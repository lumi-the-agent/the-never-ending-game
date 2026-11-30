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

# s241: the solved pair MOVING. physics/data/gears-s241.jls (gear_pair, dt 0.4 ms, torque 0.05 N m, load 0.06: no freeze,
# measured ratio ~2). Poses every 2 ms over 0.3 s; the film plays them 1 pose a frame at 30 fps (15x slow motion).
function gears_shot(; run = joinpath(@__DIR__, "..", "physics", "data", "gears-s241.jls"), spot = (7.6, -14.8),
                    eye = (-0.03, -0.26, 0.09), target = (0.0, 0.0, 0.0), fps = 15)
    R = deserialize(run)
    made = Ref(false); base = Ref(Vec3(0.0)); obs = Observable[]; m0 = Any[]
    rig = NG.CameraRig(); rig.mode = :fixed
    toworld(x) = Point3f(base[] + Vec3(x[1] - R.a / 2, x[3], x[2]))
    centres = (Vec3(0.0, 0, 0), Vec3(R.a, 0, 0))
    posed(body, k) = begin       # k fractional: blend the two neighbouring solve poses (2 ms apart) so no frame repeats
        k0 = clamp(floor(Int, k), 1, length(R.poses)); k1 = min(k0 + 1, length(R.poses)); f = clamp(k - k0, 0, 1)
        p = (1 - f) .* R.poses[k0][body][1] .+ f .* R.poses[k1][body][1]
        A = (1 - f) .* R.poses[k0][body][2] .+ f .* R.poses[k1][body][2]
        pts = [toworld(p .+ A * (Vec3{Float64}(v) - centres[body])) for v in coordinates(m0[body])]
        GeometryBasics.normal_mesh(GeometryBasics.Mesh(pts, faces(m0[body])))
    end
    shot = function (g, rig, t)
        sc = g.stage.scene
        if !made[]
            gz = NG.ground(g.world.island, (Float32(spot[1]), Float32(spot[2])))[3]
            base[] = Vec3(spot[1], spot[2], gz + 0.12)
            push!(m0, Gears.extrude(centres[1], Gears.profile(R.N1, R.m), R.w))
            push!(m0, Gears.extrude(centres[2], Gears.profile(R.N2, R.m; phase = pi / R.N2 + pi), R.w2))
            for (body, col) in ((1, (0.60, 0.43, 0.26)), (2, (0.50, 0.36, 0.22)))
                o = Observable(posed(body, 1)); push!(obs, o)
                mesh!(sc, o; color = RGBf(col...), material = NG.Hikari.Principled(base_color = col, roughness = 0.55))
                ax = toworld(centres[body])
                mesh!(sc, GeometryBasics.normal_mesh(Cylinder(ax - Point3f(0, 0.035, 0), ax + Point3f(0, 0.035, 0), 0.005f0));
                      color = RGBf(0.3, 0.3, 0.32), material = NG.Hikari.Principled(base_color = (0.3, 0.3, 0.32), metallic = 1.0, roughness = 0.4))
            end
            b = base[]
            mesh!(sc, GeometryBasics.normal_mesh(Rect3f(Point3f(b[1] - 0.17, b[2] + 0.015, gz), Vec3f(0.34, 0.03, 0.17)));
                  color = RGBf(0.45, 0.32, 0.2), material = NG.Hikari.Principled(base_color = (0.45, 0.32, 0.2), roughness = 0.75))
            made[] = true
        end
        k = clamp(1 + t * fps, 1.0, Float64(length(R.poses)))
        obs[1][] = posed(1, k); obs[2][] = posed(2, k)
        rig.eye = Point3f(base[] + Vec3(eye...)); rig.target = Point3f(base[] + Vec3(target...))
        nothing
    end
    (shot, rig)
end

gears_film(path; hour = 16.8, seconds = 5.3, samples = 16, rasterize = false, size = (960, 540), kw...) =
    ((shot, rig) = gears_shot(; kw...); NG.game_clip(path; size, seconds, fps = 30, samples, hour, warmup = 3, rig, rasterize, shot, fade = 0.3))
