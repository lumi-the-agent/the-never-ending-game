# s193 (projects/cartbody.md): the jar cart where PrintSim put it. physics/cartbody.jl solved the cart as one body
# (oak frame, four wheels on hinge joints, three loose jars; every rim's sand load from Bekker/Janosi each step),
# pushed 150 N by the friends at a plank dug into the dry sand under its right wheels; the run is in
# physics/data/cartbody-s193-a.jls. This poses the game's drawn cart (cartcord.jl parts, downhill_still.jl jars) at
# one solved instant: the frame, each wheel and each jar by its own solved pose, on the beach face.
include(joinpath(@__DIR__, "downhill_still.jl"))
using Serialization

const CB_BASE_S = 0.48            # physics/cartbody.jl CB_BASE: axles at x = +-0.24
const PUSH_LEAN = Ref(0f0)
by_name_cb(w, n) = only(c for c in w.creatures if c.name == n)
# s198: pushing a cart (s199: the :push action and its bent-legged bird body are in the engine, species.jl/bird.jl)

"Rotation matrix (orthonormalised) -> Makie quaternion."
function cb_quat(A)
    F = svd(A); R = F.U * F.Vt
    t = R[1, 1] + R[2, 2] + R[3, 3]
    if t > 0
        s = 2sqrt(1 + t); w = s / 4; x = (R[3, 2] - R[2, 3]) / s; y = (R[1, 3] - R[3, 1]) / s; z = (R[2, 1] - R[1, 2]) / s
    elseif R[1, 1] > R[2, 2] && R[1, 1] > R[3, 3]
        s = 2sqrt(1 + R[1, 1] - R[2, 2] - R[3, 3]); w = (R[3, 2] - R[2, 3]) / s; x = s / 4; y = (R[1, 2] + R[2, 1]) / s; z = (R[1, 3] + R[3, 1]) / s
    elseif R[2, 2] > R[3, 3]
        s = 2sqrt(1 + R[2, 2] - R[1, 1] - R[3, 3]); w = (R[1, 3] - R[3, 1]) / s; x = (R[1, 2] + R[2, 1]) / s; y = s / 4; z = (R[2, 3] + R[3, 2]) / s
    else
        s = 2sqrt(1 + R[3, 3] - R[1, 1] - R[2, 2]); w = (R[2, 1] - R[1, 2]) / s; x = (R[1, 3] + R[3, 1]) / s; y = (R[2, 3] + R[3, 2]) / s; z = s / 4
    end
    Makie.Quaternionf(x, y, z, w)
end

function cartbody_still(path; t = 1.40, run = joinpath(@__DIR__, "..", "physics", "data", "cartbody-s193-a.jls"),
                        size = (1280, 720), samples = 128, hour = 16.8, rasterize = false, side = 1.0, s0 = 3.4,
                        origin = DH_O, head = DH_HEAD, eye_off = (0.95, -0.05, 0.26), look = (-0.30, 0.0, 0.04),
                        film = nothing, fps = 30, pusher = false, push_z = 0.40f0, follow = false, push_part = :body,
                        watch = true, watch_off = (1.3f0, 0.2f0), extra = nothing,
                        lineup = false, lineup_gap = 0.72, lineup_back = 0.75, sink = 0.035)   # s249: cartjack runs start lifted (sink -0.02)
    R = deserialize(run)
    K = Ref(argmin([abs(p[1] - t) for p in R.poses[1]]))
    k = K[]
    C0 = [0.0, 0.0, 0.10 - sink]                           # the cart's axle middle at rest in the solve (sink 0.035)
    g = NG.Game(NG.game_root(); quiet = true)
    w = g.world
    NG.skip_to_hour!(w, hour)
    root_scene = Scene(; size)
    scene = Scene(root_scene; viewport = Rect2i(0, 0, size...), lights = NG.stage_lights(w))
    cam3d!(scene)
    g.stage = NG.Stage(scene, w; show_names = false)
    for _ in 1:3
        Base.invokelatest(NG.step_systems!, g, 1 / 30)
    end
    G = Ref{Any}(nothing)
    # a body's drawn mesh in cart-local coordinates goes where its solved pose (p, A) puts it
    world(qg, cg, body) = begin
        _, p0, _ = R.poses[body][1]; _, p, A = R.poses[body][K[]]
        (qg * cb_quat(A), cg + qg * Vec3f(p + A * (C0 - p0) - C0))
    end
    solved(qg, cg) = (G[] = (qg, cg); world(qg, cg, 1))
    _, _ = Base.invokelatest(pose_jar_cart!, g; side, s0, origin = Tuple(origin), head, sink, solved)
    qg, cg = G[]
    sc = scene; CK = Main.CARTCORD
    for p in copy(sc.plots)
        startswith(string(get(p.attributes, :name, Observable(:x))[]), "dhsand_") && delete!(sc, p)
    end
    # s194 film: everything the frame carries (rails, deck, drum, cog, leads) keeps its place relative to the frame
    wheelplots = Set(first.(CK[:wheels]))
    isbody(nm) = match(r"^dh_(jar|plate)(\d)", nm) !== nothing
    qf0, cf0 = world(qg, cg, 1)
    # s194: the leads are drawn from jar to jar where the jars STARTED; once the solve slides the jars they hang in the
    # air (the s194 film shows it). Hide them until a lead is drawn from the jars' solved lugs.
    for p in sc.plots
        startswith(string(get(p.attributes, :name, Observable(:x))[]), "dh_lead") && (p.visible[] = false)
    end
    carried = [(p, inv(qf0) * p.transformation.rotation[], inv(qf0) * (Vec3f(p.transformation.translation[]) - Vec3f(cf0)))
               for p in sc.plots if !(p in wheelplots) && !isbody(string(get(p.attributes, :name, Observable(:x))[])) &&
               (p in CK[:parts] || startswith(string(get(p.attributes, :name, Observable(:x))[]), "dh_") ||
                any(p === CK[s] for s in (:drum, :coil, :pinion, :cog, :pegs, :pulley)))]
    function pose_bodies!()
        qf, cf = world(qg, cg, 1)
        for (p, q, d) in carried
            Makie.rotate!(p, qf * q); Makie.translate!(p, Vec3f(cf) + qf * d)
        end
        # wheels: bodies 2..5 at hubs FL (+x,+y), FR (+x,-y), RL, RR; the drawn wheel sits at its local hub p
        for (wh, pl) in CK[:wheels]
            b = 2 + (pl[1] > 0 ? 0 : 2) + (pl[2] > 0 ? 0 : 1)
            _, p, A = R.poses[b][K[]]
            Makie.rotate!(wh, qg * cb_quat(A)); Makie.translate!(wh, cg + qg * Vec3f(p - C0))
        end
        # jars 6..8 at x -0.235, -0.105, 0.025: glass and plates by their jar's own pose
        for p in sc.plots
            nm = string(get(p.attributes, :name, Observable(:x))[])
            m = match(r"^dh_(jar|plate)(\d)", nm)
            m === nothing && continue
            q, c = world(qg, cg, 5 + parse(Int, m.captures[2]))
            Makie.rotate!(p, q); Makie.translate!(p, c)
        end
    end
    # s198: the pusher behind the cart (a shove.jl run: its log has the force Fp the hooves held). Lumi leans until the
    # torque about its hooves balances: centre of mass ahead of the feet by tan(theta) = Fp / (m g), m = shove's m_push 30 kg.
    # s199: placed every frame (the film follows the cart), its breast against the deck's back edge, its feet stepping
    # with the distance the cart has gone (Lumi's gait: species stride rad per metre; phase pi/2 = braced, both feet down)
    # s200: `pusher` may name a species ("Snootle"): Lumi is ~4x the cart's height and reads as a heap on a toy, while
    # shove.jl's pusher was always a 30 kg hoofed friend. `push_part` is the part that touches the deck (:snoot for a piglet).
    lm = pusher === false || !hasproperty(R, :log) ? nothing :
         pusher === true ? by_name_cb(w, "Lumi") :
         w.creatures[findfirst(c -> NG.species_of(c).name == pusher, w.creatures)]
    watcher = pusher isa AbstractString && watch ? by_name_cb(w, "Lumi") : nothing
    xref = Ref(NaN)
    watched = Ref(false)
    function place_pusher!()
        lm === nothing && return
        l = R.log[clamp(K[] - 1, 1, length(R.log))]
        θ = Float32(atan(l.Fp / (30 * 9.81)))
        PUSH_LEAN[] = θ
        fwd = qg * Vec3f(1, 0, 0)
        sp = NG.species_of(lm)
        _, p, _ = R.poses[1][K[]]
        isnan(xref[]) && (xref[] = p[1])
        ϕ = Float32(pi / 2 + sp.stride * (p[1] - xref[]))
        # how far ahead of its feet the breast reaches below the deck's top, in this very pose
        out = [(Point3f[], Makie.Quaternionf[], Vec3f[], Any[]) for _ in sp.parts]
        NG.pose_parts!(out, sp, Point3f(0), 0f0, :push, ϕ, 0f0, θ, Float32(lm.seed), NG.anim_time(w))
        jb = findfirst(q -> q.name === Symbol(push_part), sp.parts)   # a job passes it as a String
        reach = maximum(v -> (P = out[jb][1][1] + out[jb][2][1] * (out[jb][3][1] .* v); P[3] < push_z ? P[1] : -1f0),
                        GeometryBasics.coordinates(NG.SHAPES[sp.parts[jb].shape]))
        rear = cg + qg * Vec3f(p[1] - CB_BASE_S / 2 - 0.14, 0, 0)        # the deck's back edge
        at = rear - (reach - 0.01f0) * fwd
        lm.pos = NG.ground(w.island, (at[1], at[2])); lm.controlled = true; lm.goal = NG.Goal()
        lm.yaw = Float32(atan(fwd[2], fwd[1])) - sp.heading                # facing the cart, along its +x
        lm.action = :push; lm.extra = θ; lm.phase = ϕ
        NG.DRAWN_YAW[lm] = lm.yaw      # s199: a yaw set outright is eased at 4.5 rad/s (0.08 rad a sync): snap it
        if watcher !== nothing && watcher !== lm && !watched[]   # s200: Lumi watches from the cart's far side (placed once: no glide)
            watched[] = true
            cc = cg + qg * Vec3f(p[1] - C0[1], 0, 0)
            sv = -Float32(sign(eye_off[1]) * side) * Vec3f(-sin(head), cos(head), 0)   # the side away from the camera
            wat = cc + watch_off[1] * sv + watch_off[2] * fwd
            watcher.pos = NG.ground(w.island, (wat[1], wat[2])); watcher.controlled = true; watcher.goal = NG.Goal()
            watcher.yaw = Float32(atan(-sv[2], -sv[1])) - NG.species_of(watcher).heading
            NG.DRAWN_YAW[watcher] = watcher.yaw
        end
        @info "pusher" Fp = l.Fp lean_deg = rad2deg(θ) t = l.t x = l.x reach maxlog = 3
    end
    pose_bodies!(); place_pusher!()
    # s201: `extra(w, cart_centre, fwd)` places anything else around the cart (the size lineup)
    extra === nothing || extra(w, cg + qg * Vec3f(R.poses[1][K[]][2][1] - C0[1], 0, 0), qg * Vec3f(1, 0, 0))
    # s202: the size lineup as a kwarg (a worker job cannot pass a function): one of each species in `lineup`, in a
    # row along the cart `lineup_back` m behind it on the side away from the camera, `lineup_gap` m apart, facing the lens
    if lineup !== false
        cc = cg + qg * Vec3f(R.poses[1][K[]][2][1] - C0[1], 0, 0); fwd = qg * Vec3f(1, 0, 0)
        sv = -Float32(sign(eye_off[1]) * side) * Vec3f(-sin(head), cos(head), 0)
        names = lineup === true ? ("Blorbo", "Fluffkin", "Snootle", "Lumi") : Tuple(lineup)
        for (i, nm) in enumerate(names)
            c = nm == "Lumi" ? by_name_cb(w, "Lumi") : w.creatures[findfirst(c -> NG.species_of(c).name == nm, w.creatures)]
            at = cc + lineup_back * sv + Float32((i - (length(names) + 1) / 2) * lineup_gap) * fwd
            c.pos = NG.ground(w.island, (at[1], at[2])); c.controlled = true; c.goal = NG.Goal(); c.action = :idle
            c.yaw = Float32(atan(-sv[2], -sv[1])) - NG.species_of(c).heading
            NG.DRAWN_YAW[c] = c.yaw
        end
    end
    # the herd blends a new action in from the old one over POSE_BLEND, starting at 0: a single sync! drew the OLD pose
    (lm === nothing && lineup === false) || empty!(NG.POSE_MEMORY)
    # the plank, dug in at its near end as in the solve, laid on the island's own ground (the beach face is not the
    # solve's flat plane: s193's first raster had the plank's far end buried under the rising terrain)
    gzw(P) = Float64(NG.ground(w.island, (Float32(P[1]), Float32(P[2])))[3])
    for (ip, (x0, x1, yc, zn, zf)) in enumerate(R.planks)
        a = cg + qg * Vec3f(Vec3(x0, yc, 0.0) - C0); b = cg + qg * Vec3f(Vec3(x1, yc, 0.0) - C0)
        Pn = Vec3(a[1], a[2], gzw(a) + zn); Pf = Vec3(b[1], b[2], gzw(b) + zf)
        u = normalize(Pf - Pn); ey = Vec3{Float64}(qg * Vec3f(0, 1, 0)); v = normalize(ey - dot(ey, u) * u); n = cross(u, v)
        L = norm(Pf - Pn)
        pl = mesh!(sc, GeometryBasics.normal_mesh(Rect3f(Point3f(-L / 2, -0.06, -0.01), Vec3f(L, 0.12, 0.02)));
                   color = RGBf(0.56, 0.42, 0.27), material = NG.Hikari.Principled(base_color = (0.56, 0.42, 0.27), roughness = 0.7), name = Symbol("cb_plank_", ip))
        Makie.rotate!(pl, cb_quat(hcat(u, v, n))); Makie.translate!(pl, Point3f((Pn + Pf) / 2 + 0.01n))
    end
    # the camera low on the side of the right wheels, looking along the cart to the plank
    d = (cos(head), sin(head)); px, py = -d[2] * side, d[1] * side
    c0 = (origin[1] + s0 * d[1], origin[2] + s0 * d[2])
    gc = NG.ground(w.island, (Float32(c0[1]), Float32(c0[2])))[3]
    ex, ey = c0[1] + eye_off[1] * px + eye_off[2] * d[1], c0[2] + eye_off[1] * py + eye_off[2] * d[2]
    ge = NG.ground(w.island, (Float32(ex), Float32(ey)))[3]
    eye = Point3f(ex, ey, max(ge, gc) + eye_off[3])
    target = Point3f(c0[1] + look[1] * d[1] + look[2] * px, c0[2] + look[1] * d[2] + look[2] * py, gc + look[3])
    NG.sync!(g.stage, w); NG.sync_actors!(g)
    foreach(p -> (p.visible[] = false), g.stage.overlay.plots)
    NG.sync_sun!(g.stage, w)
    rig = NG.CameraRig(; mode = :fixed); rig.eye = eye; rig.target = target
    NG.update_camera!(rig, w, scene, 0.0; snap = true)
    if film !== nothing
        # one traced take: the cart where the solve put it, frame by frame (poses every 1/30 s in the run file)
        dir = mktempdir(); n = 0
        screen, oidn = NG.traced_screen(root_scene; denoise = true, max_depth = 8)
        _, c00 = world(qg, cg, 1)
        for kk in film
            K[] = kk; pose_bodies!()
            if follow                          # s199: the camera tracks the cart (eye and target shift with its frame)
                _, cnow = world(qg, cg, 1); δ = Vec3f(cnow - c00); δ = Vec3f(δ[1], δ[2], 0)
                rig.eye = eye + δ; rig.target = target + δ
                NG.update_camera!(rig, w, scene, 0.0; snap = true)
            end
            if lm !== nothing                  # the pusher walks on with the cart, its body animated on the film's clock
                w.t += 1 / fps; place_pusher!(); NG.sync!(g.stage, w)
            end
            n += 1
            Makie.save(joinpath(dir, "f" * lpad(n, 4, '0') * ".png"), Makie.colorbuffer(screen; samples))
        end
        close(screen)
        NG.release_denoiser!(oidn)
        Base.run(`ffmpeg -y -loglevel error -framerate $fps -i $(joinpath(dir, "f%04d.png")) -c:v libx264 -pix_fmt yuv420p -crf 18 $path`)
        return (; path, frames = n)
    end
    if rasterize
        screen = RayMakie.Screen(root_scene; visible = false, rasterize = true)
        img = Makie.colorbuffer(screen)
        close(screen)
    else
        screen, oidn = NG.traced_screen(root_scene; denoise = true, max_depth = 8)
        img = Makie.colorbuffer(screen; samples)
        close(screen)
        NG.release_denoiser!(oidn)
    end
    Makie.save(path, img)
    (; path, t = R.poses[1][k][1])
end
