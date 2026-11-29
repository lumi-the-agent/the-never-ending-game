# s192 (todo #837, projects/dune.md): the retake of 'Stuck in the dry sand' with REAL ruts. The jar cart is pushed
# `push` metres down the beach line over a patch of loose sand (physics/sandfield.jl) and let go: each of its four
# 3 cm oak rims (r 0.10 m) carries a quarter of the cart and the jars, sinks by Bekker/Wong-Reece for that load
# (WheelSand.wheel, dry sand) and at every centimetre of the way presses its arc into the field: the packed part stays
# down, the rest is shoved into berms beside the rut and a bow wave ahead, and slumps to the sand's 33 deg. On dry
# sand the rims' rolling loss (crr ~0.45, physics/steer.jl) is far above the slope's pull, so the cart stops dead
# where the push ends: the still shows it there, sunk in the end of its own ruts.
include(joinpath(@__DIR__, "downhill_still.jl"))
isdefined(@__MODULE__, :WheelSand) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "wheelsand.jl"))
isdefined(@__MODULE__, :SandField) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "sandfield.jl"))

const RS_LIFT = 0.012f0          # the loose layer stands this far above the drawn terrain (beachprints.jl)
const RS_SAND = (0.80, 0.68, 0.49)

"Sinkage of one rim of the jar cart in dry sand (m) and the load it carries (N)."
function rs_sinkage(; soil = :dry_sand)
    W = (10.6 + 3 * (0.6 + 1.2 * 1.25 + 2 * 0.08 * 0.19 * 0.006 * 11300)) * 9.81 / 4   # steer.jl M_CART + 3 M_JAR
    w = WheelSand.towed(WheelSand.SOILS[soil], W, 0.10, 0.03)
    (; z = w.z, W, resistance = w.resistance)
end

"""
Roll the four rims from `s0 - push` to `s0` along the line over a fresh field; returns the field and its frame.
The patch runs along the heading (u, downhill) and across it (v, the cart's +y).
"""
function rs_ruts(; s0, push, z, dx = 0.01, back = 0.45, ahead = 0.45, half = 0.38, steps_per_cell = 1)
    u0 = s0 - push - 0.24 - back                       # the patch starts behind the rear wheels' first spot
    nu = round(Int, (push + 0.48 + back + ahead) / dx); nv = round(Int, 2half / dx)
    f = SandField.Field(nu, nv, dx; depth = 0.4)
    wheels = [(x, y) for x in (-0.24, 0.24) for y in (-0.16, 0.16)]   # cart frame: +x points back up the hill
    n = round(Int, push / dx * steps_per_cell)
    for k in 0:n
        s = s0 - push + push * k / n
        U = fill(Inf32, nu, nv)
        for (px, py) in wheels
            Uw = SandField.wheel_under(f, (s - px) - u0, py + half, 0.10, 0.03, -z)
            U .= min.(U, Uw)
        end
        SandField.press!(f, U; bulb = 0.03)
        k < n && fill!(f.under, Inf32)        # behind the rims the rut is free to slump back towards 33 deg
        SandField.slump!(f, 3)
    end
    # the cart stays where it stopped: its rims keep the sand under them (still covered), the rest settles
    SandField.slump!(f, 40)
    fill!(f.under, Inf32)
    (; f, u0, v0 = -half)
end

"Mesh the field on the island's ground along the line, its edges fading into the drawn terrain."
function rs_mesh(w, f, u0, v0, origin, head; fade = 0.12)
    d = (cos(head), sin(head)); ly = (d[2], -d[1])
    h = Array(f.h); nu, nv = size(h)
    pts = Vector{Point3f}(undef, nu * nv)
    k = 0
    for j in 1:nv, i in 1:nu
        k += 1
        u = u0 + (i - 0.5) * f.dx; v = v0 + (j - 0.5) * f.dx
        x = origin[1] + u * d[1] + v * ly[1]; y = origin[2] + u * d[2] + v * ly[2]
        e = min(i - 0.5, nu - i + 0.5, j - 0.5, nv - j + 0.5) * f.dx
        wt = Float32(clamp(e / fade, 0, 1))
        gzv = NG.ground(w.island, (Float32(x), Float32(y)))[3]
        pts[k] = Point3f(x, y, gzv + wt * (RS_LIFT + h[i, j]) - (1 - wt) * 0.01f0)
    end
    idx(i, j) = (j - 1) * nu + i
    fs = GLTriangleFace[]
    for j in 1:nv-1, i in 1:nu-1
        push!(fs, GLTriangleFace(idx(i, j), idx(i + 1, j + 1), idx(i + 1, j)), GLTriangleFace(idx(i, j), idx(i, j + 1), idx(i + 1, j + 1)))
    end
    GeometryBasics.mesh(pts, fs; normal = GeometryBasics.normals(pts, fs))
end

function ruts_still(path; size = (1280, 720), samples = 128, hour = 16.8, rasterize = false, side = 1.0, s0 = 3.4,
                    push = 1.1, origin = DH_O, head = DH_HEAD, eye_off = (0.75, 0.55, 0.22), look = (-0.15, 0.0, 0.02))
    S = rs_sinkage()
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
    _, _ = Base.invokelatest(pose_jar_cart!, g; side, s0, origin = Tuple(origin), head, sink = S.z - RS_LIFT)
    for p in copy(scene.plots)            # the drawn ridges of s191 give way to the real field
        startswith(string(get(p.attributes, :name, Observable(:x))[]), "dhsand_") && delete!(scene, p)
    end
    R = rs_ruts(; s0, push, z = S.z)
    m = rs_mesh(w, R.f, R.u0, R.v0, origin, head)
    mesh!(scene, m; color = RGBf(RS_SAND...), name = :ruts_sand,
          material = NG.Hikari.Principled(base_color = RS_SAND, roughness = 0.95))
    # the camera low, ahead of the cart and to its side, looking back up its ruts
    d = (cos(head), sin(head)); px, py = -d[2] * side, d[1] * side
    c0 = (origin[1] + s0 * d[1], origin[2] + s0 * d[2])
    gc = NG.ground(w.island, (Float32(c0[1]), Float32(c0[2])))[3]
    ex, ey = c0[1] + eye_off[1] * px + eye_off[2] * d[1], c0[2] + eye_off[1] * py + eye_off[2] * d[2]
    ge = NG.ground(w.island, (Float32(ex), Float32(ey)))[3]        # the eye's height over the ground under the EYE
    eye = Point3f(ex, ey, max(ge, gc) + eye_off[3])
    target = Point3f(c0[1] + look[1] * d[1] + look[2] * px, c0[2] + look[1] * d[2] + look[2] * py, gc + look[3])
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
    h = Array(R.f.h)
    return (; path, sink_cm = 100S.z, rut_cm = -100minimum(h), berm_cm = 100maximum(h), W = S.W, resistance = S.resistance)
end
