# s190 'Downhill fills the jar' (projects/dune.md, todo #832): where it stands. The cart (plugins/cartcord.jl, its own
# drawn parts) with three lead jars on its deck, parked at the top of the line physics/downhill.jl found on the real
# ground: from the crest by the road's west end (1.0, -14.72), 3 m along -160 deg, then 8.2 m down to the water
# (half-drained jars come down +0.57 mAh fuller at 6:1). The cart stands on that slope, nose down, pitched by the
# ground under its axles. A still of the moment before the run (the cart in the game on jars is the next step).
using NeverendingGame, Makie, GeometryBasics, RayMakie, LinearAlgebra
const NG = NeverendingGame

const DH_O = (1.0, -14.72)
const DH_HEAD = deg2rad(-160.0)

"Pose the cart on the slope with jars aboard; returns (eye, target) for the still."
function pose_jar_cart!(g; s0 = 3.4, side = 1.0, origin = DH_O, head = DH_HEAD, sink = 0.0, cam = (1.55, 0.55, 0.75), solved = nothing)
    # s191: any line (`origin`, compass `head`), the wheels `sink` metres into the sand (physics/steer.jl: WheelSand's
    # sinkage at each rim's load), the cart rolled by the ground under its left and right wheels
    w = g.world; sc = g.stage.scene; CK = Main.CARTCORD
    d = (cos(head), sin(head))
    at(s) = (Float32(origin[1] + s * d[1]), Float32(origin[2] + s * d[2]))
    gz(s) = Float64(NG.ground(w.island, at(s))[3])
    gxy(x, y) = Float64(NG.ground(w.island, (Float32(x), Float32(y)))[3])
    α = atan(gz(s0 + 0.24) - gz(s0 - 0.24), 0.48)             # rise per metre along the heading (negative: downhill)
    ψ = Float32(atan(-d[2], -d[1]))                            # the cart's +x points back up the hill
    p0 = at(s0)
    ly = (d[2], -d[1])                                         # the cart's +y on the ground
    β = atan(gxy(p0[1] + 0.16 * ly[1], p0[2] + 0.16 * ly[2]) - gxy(p0[1] - 0.16 * ly[1], p0[2] - 0.16 * ly[2]), 0.32)
    q = Makie.qrotation(Vec3f(0, 0, 1), ψ) * Makie.qrotation(Vec3f(0, 1, 0), Float32(α)) * Makie.qrotation(Vec3f(1, 0, 0), Float32(β))
    c = Point3f(p0[1], p0[2], gz(s0) + 0.10f0 - Float32(sink))  # the cart's middle at axle height (wheel r 0.10)
    solved === nothing || ((q, c) = solved(q, c))             # s193: the frame where PrintSim put it (cartbody_still.jl)
    for p in CK[:parts]
        Makie.rotate!(p, q); Makie.translate!(p, c)
    end
    for (wh, p) in CK[:wheels]
        Makie.rotate!(wh, q); Makie.translate!(wh, c + q * Vec3f(p))
    end
    # s191: a rim sunk `sink` into loose sand has shoved that sand up beside and ahead of it (Bekker's bulldozing): a
    # low ridge round each wheel's foot, as much sand as the rim displaced, so the sinkage reads above the surface
    for p in copy(sc.plots)
        startswith(string(get(p.attributes, :name, Observable(:x))[]), "dhsand_") && delete!(sc, p)
    end
    if sink > 0
        sandm = NG.Hikari.Principled(base_color = (0.80, 0.68, 0.49), roughness = 0.95)
        for (k, (_, p)) in enumerate(CK[:wheels])
            foot = c + q * Vec3f(p[1], p[2], -0.10f0 + Float32(sink))     # where the sand's surface meets the rim
            for (dx, ax, nm) in ((0.0f0, Vec3f(0.085, 0.032, 0.022), "side"), (-0.06f0, Vec3f(0.04, 0.03, 0.026), "front"))
                m = mesh!(sc, GeometryBasics.normal_mesh(Sphere(Point3f(0), 1.0f0)); color = RGBf(0.80, 0.68, 0.49), material = sandm,
                          name = Symbol("dhsand_", nm, k))
                Makie.scale!(m, ax); Makie.rotate!(m, q)
                Makie.translate!(m, foot + q * Vec3f(dx * sign(p[1] == 0 ? 1 : 1), 0, -0.006f0))
            end
        end
    end
    mc = c + q * Vec3f(0.195, 0, 0.126)
    Makie.rotate!(CK[:drum], q); Makie.translate!(CK[:drum], mc)
    Makie.rotate!(CK[:coil], q); Makie.translate!(CK[:coil], mc)
    Makie.rotate!(CK[:pinion], q); Makie.translate!(CK[:pinion], mc + q * Vec3f(0, 0.11, 0))
    cs = mc + q * Vec3f(-0.050, 0.11, 0)
    for k in (:cog, :pegs)
        Makie.rotate!(CK[k], q); Makie.translate!(CK[k], cs)
    end
    Makie.rotate!(CK[:pulley], q); Makie.translate!(CK[:pulley], c + q * Vec3f(0.24, 0.13, 0))
    # the belt and the cord are drawn in world coordinates along the level road: not on this cart
    for p in sc.plots
        nm = string(get(p.attributes, :name, Observable(:x))[])
        nm in ("cartcord_belt", "cartcord_cord", "cartcord_clip") && (p.visible[] = false)
    end
    # three lead jars on the deck in front of the motor: glass, acid, two plates each, a lead from jar to jar
    # s192: the jar is a thin glass wall (thin_wall: one sheet, no solid block of dielectric round the plates, which
    # rendered as black tins); the plates read by their chemistry: lead peroxide chocolate brown (+), spongy lead grey (-)
    glass = NG.Hikari.Glass(color = (0.95, 0.99, 0.97), ior = 1.5, thin_wall = true)
    lead = NG.Hikari.Principled(base_color = (0.42, 0.42, 0.44), metallic = 0.5, roughness = 0.6)
    pbo2 = NG.Hikari.Principled(base_color = (0.20, 0.10, 0.05), metallic = 0.0, roughness = 0.85)
    cu = NG.Hikari.Principled(base_color = (0.86, 0.46, 0.24), metallic = 1.0, roughness = 0.35)
    for p in copy(sc.plots)                                    # a second call replaces the first one's jars
        startswith(string(get(p.attributes, :name, Observable(:x))[]), "dh_") && delete!(sc, p)
    end
    deck = 0.086f0
    lugs = Point3f[]
    for (k, x) in enumerate((-0.235f0, -0.105f0, 0.025f0))
        b = Point3f(x, 0, deck)
        for (m, mat, col, nm) in ((Cylinder(b, b + Point3f(0, 0, 0.17), 0.06f0), glass, RGBAf(0.85, 0.95, 0.9, 0.3), "jar"),)   # s191: no nested acid dielectric (jars rendered black)
            p = mesh!(sc, GeometryBasics.normal_mesh(m); color = col, material = mat, transparency = true, name = Symbol("dh_", nm, k))
            Makie.rotate!(p, q); Makie.translate!(p, c)
        end
        for (j, sy) in enumerate((-0.018f0, 0.018f0))
            pm, pc = j == 2 ? (pbo2, RGBf(0.20, 0.10, 0.05)) : (lead, RGBf(0.42, 0.42, 0.44))
            p = mesh!(sc, GeometryBasics.normal_mesh(Rect3f(b + Point3f(-0.04, sy - 0.003, 0.01), Vec3f(0.08, 0.006, 0.19)));
                      color = pc, material = pm, name = Symbol("dh_plate", k, "_", j))
            Makie.rotate!(p, q); Makie.translate!(p, c)
            push!(lugs, b + Point3f(0, sy, 0.20))
        end
    end
    mtube = g.plugins["cartcord"].mod.mtube                  # the cord's tube maker (physics/motorlook.jl)
    # in series: each jar's positive lug to the next one's negative, the ends to the motor's brushes
    tubes = [(lugs[2], lugs[3]), (lugs[4], lugs[5]), (lugs[1], Point3f(0.15, -0.06, 0.15)), (lugs[6], Point3f(0.15, 0.06, 0.15))]
    for (k, (a, b)) in enumerate(tubes)
        mid = (a + b) / 2 + Point3f(0, 0, 0.035)
        p = mesh!(sc, mtube([a, mid, b], 0.0018f0); color = RGBf(0.86, 0.46, 0.24), material = cu, name = Symbol("dh_lead", k))
        Makie.rotate!(p, q); Makie.translate!(p, c)
    end
    # Lumi stands beside it, up the hill, the friends play elsewhere
    me = NG.creature(w, "Lumi")
    for cr in w.creatures
        cr === me && continue
        hypot(cr.pos[1] - c[1], cr.pos[2] - c[2]) < 8 && (cr.pos = NG.ground(w.island, (Float32(c[1] + 14), Float32(c[2] + 10))); cr.goal = NG.Goal())
    end
    if me !== nothing
        lp = at(s0 - 0.9)
        me.pos = NG.ground(w.island, (lp[1] + Float32(0.55 * side * -d[2]), lp[2] + Float32(0.55 * side * d[1])))
        me.controlled = true; me.goal = NG.Goal(); me.action = :idle
        me.yaw = Float32(atan(c[2] - me.pos[2], c[1] - me.pos[1])) - NG.species_of(me).heading
    end
    # the camera across the slope, a little downhill and above: the cart big, the slope and the sea beyond it
    px, py = -d[2] * side, d[1] * side
    eye = Point3f(c[1] + Float32(cam[1]) * px + Float32(cam[2]) * d[1], c[2] + Float32(cam[1]) * py + Float32(cam[2]) * d[2], c[3] + Float32(cam[3]))
    target = Point3f(c[1] + 0.25f0 * d[1], c[2] + 0.25f0 * d[2], c[3] + 0.05f0)
    return eye, target
end

function downhill_still(path; size = (1280, 720), samples = 128, hour = 16.5, rasterize = false, side = 1.0, s0 = 3.4,
                        origin = DH_O, head = DH_HEAD, sink = 0.0, cam = (1.55, 0.55, 0.75))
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
    eye, target = Base.invokelatest(pose_jar_cart!, g; side, s0, origin = Tuple(origin), head, sink, cam = Tuple(cam))
    NG.sync!(g.stage, w); NG.sync_actors!(g)
    foreach(p -> (p.visible[] = false), g.stage.overlay.plots)
    NG.sync_sun!(g.stage, w)
    rig = NG.CameraRig(; mode = :fixed); rig.eye = eye; rig.target = target
    NG.update_camera!(rig, w, scene, 0.0; snap = true)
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
    return (; path, eye, target)
end
