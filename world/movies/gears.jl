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

# s241: the solved pair MOVING. physics/data/gears-s241.jls (gear_pair, dt 0.2 ms, torque 0.05 N m, load 0.06: no freeze,
# measured ratio ~2). Poses every 2 ms; the film plays them at `fps` poses a second (blended between neighbours).
# s242: each gear is ONE fixed mesh moved by its plot transform (rotate!/translate!), not a new mesh every frame:
# rebuilding both meshes per frame took the worker to 18 GB (11 GB GPU) and the host killed it twice.
# The solve's z (axles) is world y, so a turn in the solve's xy plane is a turn about world y.
gear_angle(A) = atan(A[2, 1], A[1, 1])                      # solve rotation in its xy plane (affine A ~ rotation)
gear_q(A) = Makie.qrotation(Vec3f(0, 1, 0), Float32(-gear_angle(A)))  # world (x, z, y): solve +theta = world -theta about y

function gears_shot(; run = joinpath(@__DIR__, "..", "physics", "data", "gears-s241.jls"), spot = (7.6, -14.8),
                    eye = (-0.03, -0.26, 0.09), target = (0.0, 0.0, 0.0), fps = 15, line = false)
    R0 = deserialize(run)
    # s251: geargen runs (physics/geargen.jl) before s251 did not save m, w, w2: their defaults
    R = merge((; m = 0.006, w = 0.015, w2 = 0.0195, r_drum = 0.035), R0)
    made = Ref(false); base = Ref(Vec3(0.0)); plots = Any[]
    rig = NG.CameraRig(); rig.mode = :fixed
    sw(x) = Vec3f(x[1], x[3], x[2])                         # solve (x, y, z) -> world axes
    centres = (Vec3(0.0, 0, 0), Vec3(R.a, 0, 0))
    pose(body, k) = begin       # k fractional: blend the two neighbouring solve poses (2 ms apart) so no frame repeats
        k0 = clamp(floor(Int, k), 1, length(R.poses)); k1 = min(k0 + 1, length(R.poses)); f = clamp(k - k0, 0, 1)
        p = (1 - f) .* R.poses[k0][body][1] .+ f .* R.poses[k1][body][1]
        A = (1 - f) .* R.poses[k0][body][2] .+ f .* R.poses[k1][body][2]
        (p, A)
    end
    place!(pl, body, k) = begin
        p, A = pose(body, k)
        Makie.rotate!(pl, gear_q(A))
        Makie.translate!(pl, Vec3f(base[] + Vec3(-R.a / 2, 0, 0)) + sw(p))
    end
    shot = function (g, rig, t)
        sc = g.stage.scene
        if !made[]
            gz = NG.ground(g.world.island, (Float32(spot[1]), Float32(spot[2])))[3]
            base[] = Vec3(spot[1], spot[2], gz + 0.12)
            m1 = Gears.extrude(centres[1], Gears.profile(R.N1, R.m), R.w)
            m2 = Gears.extrude(centres[2], Gears.profile(R.N2, R.m; phase = pi / R.N2 + pi), R.w2)
            for (body, m, col) in ((1, m1, (0.60, 0.43, 0.26)), (2, m2, (0.50, 0.36, 0.22)))
                local_pts = [Point3f(sw(Vec3{Float64}(v) - centres[body])) for v in coordinates(m)]   # about its own axle
                lm = GeometryBasics.normal_mesh(GeometryBasics.Mesh(local_pts, faces(m)))
                pl = mesh!(sc, lm; color = RGBf(col...), material = NG.Hikari.Principled(base_color = col, roughness = 0.55))
                push!(plots, pl)
                ax = Point3f(base[] + Vec3(-R.a / 2, 0, 0)) + sw(centres[body])
                mesh!(sc, GeometryBasics.normal_mesh(Cylinder(ax - Point3f(0, 0.035, 0), ax + Point3f(0, 0.035, 0), 0.005f0));
                      color = RGBf(0.3, 0.3, 0.32), material = NG.Hikari.Principled(base_color = (0.3, 0.3, 0.32), metallic = 1.0, roughness = 0.4))
            end
            if line    # s251: the kite's hemp leaves the drum gear's hub, taut, up toward the kite out of frame
                hub = Point3f(base[] + Vec3(-R.a / 2, 0, 0)) + sw(centres[2])
                r = Float32(R.r_drum)
                mesh!(sc, GeometryBasics.normal_mesh(Cylinder(hub - Point3f(0, 0.03, 0), hub + Point3f(0, 0.03, 0), r));
                      color = RGBf(0.42, 0.27, 0.15), material = NG.Hikari.Principled(base_color = (0.42, 0.27, 0.15), roughness = 0.6))
                a0 = hub + Point3f(r, 0, 0)
                mesh!(sc, GeometryBasics.normal_mesh(Cylinder(a0, a0 + Point3f(1.2, 0.4, 3.0), 0.002f0));
                      color = RGBf(0.72, 0.6, 0.38), material = NG.Hikari.Principled(base_color = (0.72, 0.6, 0.38), roughness = 0.9))
            end
            b = base[]
            mesh!(sc, GeometryBasics.normal_mesh(Rect3f(Point3f(b[1] - 0.17, b[2] + 0.015, gz), Vec3f(0.34, 0.03, 0.17)));
                  color = RGBf(0.45, 0.32, 0.2), material = NG.Hikari.Principled(base_color = (0.45, 0.32, 0.2), roughness = 0.75))
            made[] = true
        end
        k = clamp(1 + t * fps, 1.0, Float64(length(R.poses)))
        place!(plots[1], 1, k); place!(plots[2], 2, k)
        rig.eye = Point3f(base[] + Vec3(eye...)); rig.target = Point3f(base[] + Vec3(target...))
        nothing
    end
    (shot, rig)
end

# s242: keep = only plots within 6 m of the bench are traced. Without it the whole island (and every plugin's plots)
# went to the GPU: even a 0.4 s check clip held 16-24 GB and the host killed it (twice per job, s241-s242).
gears_film(path; hour = 16.8, seconds = 5.3, samples = 16, rasterize = false, size = (960, 540), spot = (7.6, -14.8),
           keep_radius = 6.0, kw...) =
    ((shot, rig) = gears_shot(; spot, kw...);
     NG.game_clip(path; size, seconds, fps = 30, samples, hour, warmup = 3, rig, rasterize, shot, fade = 0.3,
                  keep = ((spot[1], spot[2], 1.0f0), keep_radius)))
