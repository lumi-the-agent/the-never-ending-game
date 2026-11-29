# The clay wall folding on Lumi's kick wheel, filmed (s204, projects/pottery.md step 1): the MPM clay's surfaces
# (physics/clay_wall.jl run B, particles lerped between the 40 ms snapshots, physics/clay_surface.jl marching cubes,
# data/clay-wall-s204-b-film.jls), one surface per frame swapped into the same traced scene.
#   submit_job(:clip; script = "movies/clay_wall_film.jl", call = "clay_wall_film", path = "...mp4", kwargs = ...)
include(joinpath(@__DIR__, "clay_wall_still.jl"))

function clay_mesh(M, P, zw, head)
    ps = [P(M.V[1, i], M.V[2, i], M.V[3, i] - zw + head) for i in axes(M.V, 2)]
    fs = [GLTriangleFace(M.F[1, k], M.F[3, k], M.F[2, k]) for k in axes(M.F, 2)]   # MC winds inward: flip
    return GeometryBasics.Mesh(ps, fs; normal = GeometryBasics.normals(ps, fs))
end

function clay_wall_film(path; data = joinpath(@__DIR__, "..", "physics", "data", "clay-wall-s204-b-film.jls"),
                        at = (6.15, -13.35), eye_off = (0.1, -0.52, 0.72), look = (0.0, 0.0, 0.58),
                        size = (540, 960), samples = 24, hour = 17.4, fps = 24, hold = 12, stride = 1,
                        clay = (0.50, 0.33, 0.24), clay_rough = 0.32, wood_color = (0.42, 0.29, 0.18), rpm = 90.0,
                        still = false)   # s209: still = one traced PNG of the last state at `path`
    size = Tuple(Int.(size))
    D = deserialize(data)
    meshes = D.meshes[1:stride:end]
    tips = haskey(D, :tips) ? D.tips[1:stride:end] : nothing
    if still
        meshes = meshes[end:end]; tips === nothing || (tips = tips[end:end]); hold = 1
    end
    zw = Float32(D.prm.zw)
    D = nothing
    dir = mktempdir()
    NG.with_scratch_game(NG.game_root(), size) do g, root_scene
        w = g.world
        NG.skip_to_hour!(w, hour)
        scene = Scene(root_scene; viewport = Rect2i(0, 0, size...), lights = NG.stage_lights(w))
        cam3d!(scene)
        g.stage = NG.Stage(scene, w; show_names = false)
        # no warm-up step_systems! here: its first call compiles every system (+2.5 GB RSS, s204 measure) and
        # the sync! calls below place the stage and actors without it; the worker dies at 14 GB otherwise.
        base = Point3f(NG.ground(w.island, (Float32(at[1]), Float32(at[2])))...)
        P(x, y, z) = base + Point3f(x, y, z)
        head = 0.48
        wood = NG.Hikari.Principled(base_color = wood_color, roughness = 0.7)
        iron = NG.Hikari.Principled(base_color = (0.30, 0.29, 0.28), metallic = 1.0, roughness = 0.45)
        fly = lathe([(0.0, 0.06), (0.30, 0.06), (0.30, 0.13), (0.0, 0.13)], 128)
        mesh!(scene, moved(fly, base); color = RGBf(wood_color...), name = :kick_flywheel, material = wood)
        shaft = lathe([(0.0, 0.0), (0.018, 0.0), (0.018, head - 0.03), (0.0, head - 0.03)], 48)
        mesh!(scene, moved(shaft, base); color = RGBf(0.3, 0.3, 0.3), name = :wheel_shaft, material = iron)
        hd = lathe([(0.0, head - 0.035), (0.15, head - 0.035), (0.152, head - 0.005), (0.148, head), (0.0, head)], 128)
        mesh!(scene, moved(hd, base); color = RGBf(wood_color...), name = :wheel_head, material = wood)
        slip = lathe([(0.0, head), (0.14, head), (0.14, head + 0.0008), (0.0, head + 0.0008)], 128)
        mesh!(scene, moved(slip, base); color = RGBf(clay...), name = :wheel_slip,
              material = NG.Hikari.Principled(base_color = clay .* 0.85, roughness = 0.18))
        # pale ash-glaze marks on the head and the flywheel, built round the axis and turned each frame by the
        # solved spin (rpm), so the wheel is seen to turn
        mark = NG.Hikari.Principled(base_color = (0.80, 0.74, 0.62), roughness = 0.6)
        marks = map((0.0, 1.9, 3.6)) do a                  # uneven, so the turn can't alias into standing still
            box(r0, r1, z0, z1, wd) = GeometryBasics.normal_mesh(Rect3f(Vec3f(r0, -wd / 2, z0), Vec3f(r1 - r0, wd, z1 - z0)))
            hm = box(0.06, 0.145, head + 0.0009, head + 0.0016, 0.012)
            fm = box(0.10, 0.295, 0.1305, 0.1315, 0.03)
            ps = [plot for plot in (mesh!(scene, hm; color = RGBf(0.80, 0.74, 0.62), material = mark),
                                    mesh!(scene, fm; color = RGBf(0.80, 0.74, 0.62), material = mark))]
            for pl in ps
                Makie.translate!(pl, base); Makie.rotate!(pl, Vec3f(0, 0, 1), a)
            end
            (a, ps)
        end
        spin!(t) = for (a, ps) in marks, pl in ps
            Makie.rotate!(pl, Vec3f(0, 0, 1), a + Float32(rpm * 2pi / 60 * t))
        end
        clayplot = mesh!(scene, clay_mesh(meshes[1], P, zw, head); color = RGBf(clay...), name = :clay_wall,
                         material = NG.Hikari.Principled(base_color = clay, roughness = clay_rough))
        tipplots = tips === nothing ? () : map(1:2) do q            # Lumi's two wingtips pinching the wall
            c = tips[1][q]
            mesh!(scene, Sphere(P(c[1], c[2], c[3] - zw + head), 0.009f0); color = RGBf(0.95, 0.75, 0.15),
                  material = NG.Hikari.Principled(base_color = (0.95, 0.72, 0.12), roughness = 0.5))
        end
        NG.sync!(g.stage, w); NG.sync_actors!(g)
        foreach(p -> (p.visible[] = false), g.stage.overlay.plots)
        NG.sync_sun!(g.stage, w)
        rig = NG.CameraRig(; mode = :fixed); rig.eye = P(eye_off...); rig.target = P(look...)
        NG.update_camera!(rig, w, scene, 0.0; snap = true)
        NG.give_back_memory!()      # the scratch game's init leaves GPU pool blocks and C heap pages behind
        screen, oidn = NG.traced_screen(root_scene; denoise = true, max_depth = 8)
        n = 0
        for (k, M) in enumerate(meshes)
            k > 1 && (clayplot[1][] = clay_mesh(M, P, zw, head))
            spin!(M.t)
            if tips !== nothing && k > 1
                for q in 1:2
                    c = tips[k][q]
                    tipplots[q][1][] = Sphere(P(c[1], c[2], c[3] - zw + head), 0.009f0)
                end
            end
            img = Makie.colorbuffer(screen; samples)
            reps = (k == 1 || k == length(meshes)) ? hold : 1      # hold the first and last frames a moment
            for _ in 1:reps
                n += 1
                Makie.save(joinpath(dir, "f$(lpad(n, 5, '0')).png"), img)
            end
        end
        close(screen)
        NG.release_denoiser!(oidn)
    end
    still && (cp(joinpath(dir, "f00001.png"), path; force = true); return (; path))
    run(`timeout 600 ffmpeg -y -loglevel error -framerate $fps -i $(joinpath(dir, "f%05d.png")) -c:v libx264 -pix_fmt yuv420p -crf 20 -movflags +faststart $path`)
    return (; path, frames = length(meshes))
end
