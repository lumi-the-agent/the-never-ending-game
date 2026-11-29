# s210 (project jarbreath): a jar with PASTED plates (1.5 mm of porous paste, Faure's kind) driving the drum at 20 A,
# replayed from physics/jarbreath.jl at 550 chemistry seconds a film second. White lead sulphate grows on each plate's
# face where the acid still reaches (the solved sulphate share of the outer paste cell); when the pores starve the
# voltage falls under the drum's stall and the cord is unclipped; during the rest the acid diffuses back and on the
# next clip the jar runs again, shorter. The plates are the same sheets as movies/plante.jl, the jar the same glass.
#   submit_job(:clip; path = ..., script = "movies/jarbreath.jl", call = "breath_film")
include(joinpath(@__DIR__, "plante.jl"))
include(joinpath(@__DIR__, "..", "physics", "jarbreath.jl"))

"White sulphate as fine speckle (s210: pf_patches' 8x12 cells read as stickers): NXxNZ cells, thresholds random."
function bf_speckle(c, thr, share)
    NX, NZ = size(thr)
    pts = Point3f[]; fcs = GLTriangleFace[]
    W, H, T = PF_PLATE.w, PF_PLATE.h, PF_PLATE.t / 2 + 0.0003f0
    for i in 1:NX, k in 1:NZ
        thr[i, k] < share || continue
        x0 = -W / 2 + W * (i - 1) / NX; x1 = x0 + W / NX
        z0 = H * (k - 1) / NZ; z1 = z0 + H / NZ
        for s in (-1, 1)
            o = length(pts)
            append!(pts, [c + Point3f(x0, s * T, z0), c + Point3f(x1, s * T, z0), c + Point3f(x1, s * T, z1), c + Point3f(x0, s * T, z1)])
            push!(fcs, GLTriangleFace(o + 1, o + 2, o + 3), GLTriangleFace(o + 1, o + 3, o + 4))
        end
    end
    isempty(pts) && (pts = [c + Point3f(0, 0, 0.05f0), c + Point3f(0.001f0, 0, 0.05f0), c + Point3f(0, 0, 0.051f0)]; fcs = [GLTriangleFace(1, 2, 3)])
    GeometryBasics.normal_mesh(GeometryBasics.Mesh(pts, fcs))
end

function breath_shot(; rate = 500.0, spot = (4.62f0, -15.06f0), eye = (0.17, -0.21, 0.13), target = (0.0, 0.0, 0.095), t0 = 0.0)
    p = JarBreath.Par(d = 1.5e-3, nl = 30, R_acid = 0.02)
    r = JarBreath.run(p; I = 20.0, on = 600, off = 600, cycles = 4, dt = 5.0, Vcut = 1.3)
    # replay: per record the face's sulphate share and whether current flows
    st = JarBreath.State(p); s0 = st.s[1]
    rec = NamedTuple[]
    let st = JarBreath.State(p), onph = true, tph = 0.0, cyc = 0
        while st.t < r.t[end]
            I = onph ? 20.0 : 0.0
            V = JarBreath.step!(p, st, I, 5.0)
            push!(rec, (t = st.t, on = onph, V, face = 1 - sum(st.s[1:3]) / (3s0)))
            if onph && (V < 1.3 || st.t - tph >= 600); onph = false; tph = st.t
            elseif !onph && st.t - tph >= 600; onph = true; tph = st.t; end
        end
    end
    at(t) = rec[clamp(1 + floor(Int, t * rate / 5.0), 1, length(rec))]
    made = Ref(false); P = Ref(Point3f(0)); obs = Dict{Symbol, Any}(); key = Ref(-1)
    thr = Dict(:A => rand(MersenneTwister(18), 48, 90), :B => rand(MersenneTwister(59), 48, 90))
    rig = NG.CameraRig(); rig.mode = :fixed
    cords(P, pots, on) = begin
        lug(s) = P + Point3f(0, s * PF_PLATE.gap, PF_JAR.h + 0.03f0)
        sag(p, q; d = 0.06f0) = [p + t * (q - p) - Point3f(0, 0, d * 4t * (1 - t)) for t in range(0, 1; length = 18)]
        b0 = on ? lug(1) : lug(1) + Point3f(0.05f0, 0.04f0, 0.02f0)          # unclipped: the end lies off the lug
        (mtube(sag(lug(-1), pots[1]), 0.0018f0; nring = 8), mtube(sag(b0, pots[2]), 0.0018f0; nring = 8))
    end
    shot = function (g, rig, t)
        sc = g.stage.scene
        if !made[]
            isl = g.world.island
            q = NG.ground(isl, spot); P[] = Point3f(q[1], q[2], q[3] - 0.01f0)
            top(x, y) = (h = NG.ground(isl, (x, y)); Point3f(h[1], h[2], h[3] + 0.25f0))
            obs[:pots] = (top(4.35f0, -14.70f0), top(4.35f0 + 5 * 0.28f0, -14.70f0))
            J = PF_JAR
            jar = [(0.0, 0.0), (J.r, 0.0), (J.r + 0.003, 0.01), (J.r + 0.003, J.h), (J.r - J.wall, J.h), (J.r - J.wall, J.wall), (0.0, J.wall)]
            mesh!(sc, pf_lathe(jar, P[]); color = RGBAf(0.85, 0.93, 0.9, 0.25), name = :breath_jar,
                  material = NG.Hikari.ThinDielectric(ior = 1.5f0))
            mesh!(sc, pf_lathe([(J.r - J.wall - 0.0005, 0.0), (0.0, 0.0)], P[] + Point3f(0, 0, J.acid)); color = RGBAf(0.9, 0.95, 0.95, 0.3),
                  name = :breath_acid, material = NG.Hikari.ThinDielectric(ior = 1.37f0))
            lead = NG.Hikari.Principled(base_color = (0.56, 0.57, 0.60), metallic = 0.85, roughness = 0.42)
            paste = Dict(:A => (0.16, 0.08, 0.045), :B => (0.33, 0.34, 0.36))      # PbO2 brown, spongy lead grey
            for (s, L) in ((-1, :A), (1, :B))
                c = P[] + Point3f(0, s * PF_PLATE.gap, PF_PLATE.z0); obs[Symbol("c", L)] = c
                T = PF_PLATE.t      # drawn as the 2 mm sheet (the solve's 1.5 mm paste a face is thicker; pf_patches sits on t/2)
                sheet = Rect3f(c + Point3f(-PF_PLATE.w / 2, -T / 2, 0), Vec3f(PF_PLATE.w, T, PF_PLATE.h))
                lug = Rect3f(c + Point3f(-0.006, -PF_PLATE.t / 2, PF_PLATE.h), Vec3f(0.012, PF_PLATE.t, PF_JAR.h + 0.035f0 - PF_PLATE.h - PF_PLATE.z0))
                mesh!(sc, GeometryBasics.normal_mesh(sheet); color = RGBf(paste[L]...), name = Symbol("breath_paste", L),
                      material = NG.Hikari.Principled(base_color = paste[L], roughness = 0.9))
                mesh!(sc, GeometryBasics.normal_mesh(lug); color = RGBf(0.56, 0.57, 0.6), material = lead, name = Symbol("breath_lug", L))
                obs[Symbol("so", L)] = Observable(bf_speckle(c, thr[L], 0.0))
                mesh!(sc, obs[Symbol("so", L)]; color = RGBf(0.86, 0.86, 0.83), name = Symbol("breath_sulphate", L),
                      material = NG.Hikari.Principled(base_color = (0.86, 0.86, 0.83), roughness = 0.85))
            end
            c1, c2 = cords(P[], obs[:pots], true)
            obs[:cord1] = Observable(c1); obs[:cord2] = Observable(c2); obs[:on] = true
            cu = NG.Hikari.Copper(roughness = 0.25f0)
            mesh!(sc, obs[:cord1]; color = RGBf(0.78, 0.42, 0.22), material = cu, name = :breath_cord1)
            mesh!(sc, obs[:cord2]; color = RGBf(0.78, 0.42, 0.22), material = cu, name = :breath_cord2)
            made[] = true
        end
        x = at(max(t + t0, 0.0))
        k = round(Int, 200 * x.face)
        if k != key[]
            key[] = k
            for L in (:A, :B)
                # paste is 3 mm a side over the 2 mm sheet: patches sit on its face
                obs[Symbol("so", L)][] = bf_speckle(obs[Symbol("c", L)], thr[L], x.face)
            end
        end
        if x.on != obs[:on]
            c1, c2 = cords(P[], obs[:pots], x.on); obs[:cord1][] = c1; obs[:cord2][] = c2; obs[:on] = x.on
        end
        rig.eye = P[] + Point3f(eye...); rig.target = P[] + Point3f(target...)
        nothing
    end
    (shot, rig)
end

breath_film(path; hour = 17.6, seconds = 9.0, samples = 16, rasterize = false, size = (960, 540), fade = 0.3, kw...) =
    ((shot, rig) = breath_shot(; kw...); NG.game_clip(path; size, seconds, fps = 24, samples, hour, warmup = 3, rig, rasterize, shot, fade))

"""
Lean traced film (s207/s209 lesson): scratch game, NO warm-up step_systems! (the full one dies at 14 GB in the worker),
own traced frame loop. still = true writes one PNG at `path` (the frame at t0).
"""
function breath_lean(path; hour = 18.3, seconds = 4.0, fps = 24, samples = 16, size = (960, 540), still = false, kw...)
    size = Tuple(Int.(size)); (shot, rig) = breath_shot(; kw...)
    dir = mktempdir()
    NG.with_scratch_game(NG.game_root(), size) do g, root_scene
        w = g.world
        NG.skip_to_hour!(w, hour)
        scene = Scene(root_scene; viewport = Rect2i(0, 0, size...), lights = NG.stage_lights(w))
        cam3d!(scene)
        g.stage = NG.Stage(scene, w; show_names = false)
        NG.step_systems!(g, 1 / 30)     # ONE warm-up step: the island's colours come from a system's first step (s207)
        shot(g, rig, 0.0)
        NG.sync!(g.stage, w); NG.sync_actors!(g)
        foreach(p -> (p.visible[] = false), g.stage.overlay.plots)
        NG.sync_sun!(g.stage, w)
        NG.update_camera!(rig, w, scene, 0.0; snap = true)
        NG.give_back_memory!()
        screen, oidn = NG.traced_screen(root_scene; denoise = true, max_depth = 8)
        nf = still ? 1 : round(Int, seconds * fps)
        for n in 1:nf
            shot(g, rig, (n - 1) / fps)
            img = Makie.colorbuffer(screen; samples)
            Makie.save(joinpath(dir, "f$(lpad(n, 5, '0')).png"), img)
        end
        close(screen)
        NG.release_denoiser!(oidn)
    end
    still && (cp(joinpath(dir, "f00001.png"), path; force = true); return (; path))
    run(`timeout 600 ffmpeg -y -loglevel error -framerate $fps -i $(joinpath(dir, "f%05d.png")) -c:v libx264 -pix_fmt yuv420p -crf 20 -movflags +faststart $path`)
    (; path)
end
