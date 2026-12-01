# s250 (projects/kite.md): the hemp line laying itself onto the oak drum, turn by turn, by contact (physics/drumwind.jl).
# The drum, its flanges and the level-wind (fairlead eye on a brass screw) stand on the shore sand by the kite's stake;
# the rope is drawn bead by bead (meshscatter: one cheap position update a frame, no per-frame meshes).
#   submit_job(:clip; path, script = "movies/drumwind.jl", call = "drumwind_clip", kwargs = Dict(...))
using NeverendingGame, GeometryBasics, Makie, LinearAlgebra
const NG = NeverendingGame
Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "drumwind.jl"))

const DW_SPOT = (13.2f0, -16.0f0)
const DW_AXZ = 0.32f0                       # drum axle above the sand

function drumwind_clip(path; rasterize = false, samples = 24, width = 540, height = 960, fps = 24, seconds = 8.0,
                       hold = 0.6, hour = 17.4, sim_s = 7.0, omega = 6.0, T = 15.0, eye_off = (0.19f0, 0.09f0, 0.14f0), look = (0.0f0, -0.03f0, 0.015f0))
    run = run_wind(; seconds = sim_s, omega, T, L = 2.2, every = 1 / fps)
    s = run.d.s
    S = Dict{Symbol,Any}()
    setup = function (gm)
        for p in gm.stage.scene.plots
            haskey(p.attributes, :name) && p.attributes[:name][] in (:rain, :rainrings, :raincloud) && (p.visible[] = false)
        end
        isdefined(Main, :SHOWERS) && (Main.SHOWERS[:off] = true)
        w = gm.world
        g = NG.ground(w.island, DW_SPOT)
        O = Point3f(g[1], g[2], g[3] + DW_AXZ); S[:O] = O
        sc = gm.stage.scene
        oak = NG.Hikari.Diffuse(color = (0.42, 0.27, 0.15), roughness = 0.6f0)
        oakc = RGBf(0.42, 0.27, 0.15)
        # the drum (barrel + flanges) in its own frame, axis along y; rotated about y each frame
        barrel = GeometryBasics.normal_mesh(Cylinder(Point3f(0, -s.W - 0.006, 0), Point3f(0, s.W + 0.006, 0), Float32(s.R)))
        fl = [GeometryBasics.normal_mesh(Cylinder(Point3f(0, sg * s.W, 0), Point3f(0, sg * (s.W + 0.008), 0), Float32(s.Rf))) for sg in (-1, 1)]
        spoke = GeometryBasics.normal_mesh(Rect3f(Point3f(-s.Rf * 0.9, s.W + 0.008, -0.006), Vec3f(1.8s.Rf, 0.004, 0.012)))   # a dark batten so the turning shows
        S[:drum] = [mesh!(sc, m; color = oakc, material = oak, name = Symbol(:dw_drum, i)) for (i, m) in enumerate([barrel; fl])]
        push!(S[:drum], mesh!(sc, spoke; color = RGBf(0.2, 0.12, 0.07), name = :dw_spoke,
                              material = NG.Hikari.Diffuse(color = (0.2, 0.12, 0.07), roughness = 0.7f0)))
        foreach(p -> Makie.translate!(p, O), S[:drum])
        # axle (iron) and two oak posts into the sand
        mesh!(sc, GeometryBasics.normal_mesh(Cylinder(O + Point3f(0, -0.13, 0), O + Point3f(0, 0.13, 0), 0.008f0));
              color = RGBf(0.3, 0.3, 0.32), name = :dw_axle, material = NG.Hikari.Silver(roughness = 0.55f0))
        for sg in (-1, 1)
            mesh!(sc, GeometryBasics.normal_mesh(Rect3f(O + Point3f(-0.03, sg * 0.11 - 0.02, -DW_AXZ - 0.1), Vec3f(0.06, 0.04, DW_AXZ + 0.13)));
                  color = oakc, material = oak, name = Symbol(:dw_post, sg))
        end
        # level-wind: brass screw across, above the drum, and the oak eye block riding it
        E = O + Point3f(s.eye...)
        mesh!(sc, GeometryBasics.normal_mesh(Cylinder(E + Point3f(-0.02, -0.11, 0), E + Point3f(-0.02, 0.11, 0), 0.005f0));
              color = RGBf(0.8, 0.6, 0.3), name = :dw_screw, material = NG.Hikari.Brass(roughness = 0.3f0))
        for sg in (-1, 1)
            mesh!(sc, GeometryBasics.normal_mesh(Rect3f(O + Point3f(-0.035, sg * 0.11 - 0.012, 0.0), Vec3f(0.03, 0.024, s.eye[3] + 0.02)));
                  color = oakc, material = oak, name = Symbol(:dw_cheek, sg))
        end
        S[:eye] = mesh!(sc, GeometryBasics.normal_mesh(Rect3f(Point3f(-0.035, -0.012, -0.012), Vec3f(0.035, 0.024, 0.024)));
                        color = RGBf(0.33, 0.2, 0.1), name = :dw_eye, material = NG.Hikari.Diffuse(color = (0.33, 0.2, 0.1), roughness = 0.5f0))
        S[:E] = E
        # the hemp, bead by bead
        S[:pts] = Observable([O + Point3f(p...) for p in run.snaps[1].x])
        S[:rope] = meshscatter!(sc, S[:pts]; markersize = Float32(0.7 * s.dia), color = RGBf(0.72, 0.6, 0.38),
                                name = :dw_rope, material = NG.Hikari.Diffuse(color = (0.72, 0.6, 0.38), roughness = 0.9f0))
        for c in w.creatures
            hypot(c.pos[1] - DW_SPOT[1], c.pos[2] - DW_SPOT[2]) < 3 && (c.pos = NG.ground(w.island, (DW_SPOT[1] + 9f0, DW_SPOT[2] + 6f0)); c.goal = NG.Goal())
        end
    end
    shot = function (gm, rig, t)
        k = clamp(round(Int, max(t - hold, 0.0) * fps) + 1, 1, length(run.snaps))
        sn = run.snaps[k]; O = S[:O]
        S[:pts][] = [O + Point3f(p...) for p in sn.x]
        q = Makie.qrotation(Vec3f(0, 1, 0), Float32(sn.theta))
        foreach(p -> Makie.rotate!(p, q), S[:drum])
        Makie.translate!(S[:eye], S[:E] + Point3f(0, sn.eyey, 0))
        rig.mode = :fixed
        # s251: look ACROSS the axle (from +x, a little above), at the barrel: s250's view along the axle put the 15 cm
        # flange in front of the 7 cm barrel and only the falling rope showed
        T = O + Point3f(look...)
        rig.target = T
        rig.eye = T + Point3f(eye_off...)
        return nothing
    end
    res = NG.game_clip(path; size = (width, height), seconds, fps, samples, hour, warmup = 0.3, rasterize,
                       rig = NG.CameraRig(; mode = :fixed), setup, shot, fade = 0.3, keep = ((DW_SPOT[1], DW_SPOT[2], 1.0f0), 8.0))
    w = run.snaps[end].w
    return merge(res, (; path, turns = run.d.theta / 2pi, wound_m = w.len, reff = w.reff))
end
