# s247: a kite on a line wound round a drum that is a dynamo wired to three lead jars (projects/kite.md).
# Physics in physics/kite.jl: VortexStepMethod.jl's TU Delft V3 LEI kite (CFD section polars) over angle of attack
# and sideslip, the measured LEI turn-rate law, a Dyneema line as a spring-damper, and a drum whose motor is wired
# straight to the jars: the kite's pull turns it faster than the motor's EMF matches the jars and they CHARGE.
# The wind is the island's own (Main.WIND: the gusts the grass, the mill and the vane feel, log-law with height).
# The kite's shape is the V3's own surface (data/TUDELFT_V3_KITE/V3_25.obj from the VSM package) scaled to 1.75 m.
# s247: it pumps: reel out powered to 22 m (charging), then depowered and the drum switch reversed it reels in to 10 m
# (Viterna post-stall past the table; net +0.84 Wh per 150 s at 6 m/s offline). Next: the player steers and pumps.
using GeometryBasics, Makie, FileIO, LinearAlgebra, StaticArrays
isdefined(Main, :KITE) || Core.eval(Main, :(const KITE = Dict{Symbol,Any}()))
const NG = NeverendingGame
const KT = Main.KITE
isdefined(@__MODULE__, :mo_wood) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "motorlook.jl"))
isdefined(@__MODULE__, :kite_step!) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "kite.jl"))
isdefined(@__MODULE__, :line_step!) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "kiteline.jl"))

struct Kite <: System end

const KT_AT = (12.0f0, -15.0f0)      # the drum's stake on the shore sand, 7.8 m clear of the mill
const KT_DRUMZ = 0.55f0              # drum axle above the sand
const KT_SCALE = 0.21f0              # V3 (8.3 m span) -> 1.75 m
const KT_REF = Point3f(0.15, 0, 9.4) # the V3 canopy's centre in its own frame (bridle point at the origin)
const KT_DT = 2e-4
const KT_TAILN = 16; const KT_TAILL = 3.0      # the ribbon tail: beads, metres

function kt_canopy()
    pd = pkgdir(Base.require(Base.PkgId(Base.UUID("ed3cd733-9f0f-46a9-93e0-89b8d4998dd9"), "VortexStepMethod")))
    m = load(joinpath(pd, "data", "TUDELFT_V3_KITE", "V3_25.obj"))
    pts = [Point3f((p .- KT_REF) .* KT_SCALE) for p in coordinates(m)]
    GeometryBasics.normal_mesh(GeometryBasics.Mesh(pts, faces(m)))
end

"Ripstop nylon: dyed, a soft sheen, thin enough that the sun glows through it."
kt_ripstop(c) = NG.Hikari.Principled(base_color = c, roughness = 0.45, sheen_weight = 0.4,
                                     transmission_weight = 0.25)

function kt_build!(game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "kite_") && delete!(sc, p)
    end
    g = NG.ground(w.island, KT_AT)[3]
    drum = Point3f(KT_AT[1], KT_AT[2], g + KT_DRUMZ)
    # an oak drum on an iron axle between two stakes
    stakes = Makie.merge([GeometryBasics.normal_mesh(Rect3f(drum + Point3f(-0.04, s * 0.22 - 0.025, -KT_DRUMZ - 0.25),
                                                           Vec3f(0.08, 0.05, KT_DRUMZ + 0.32))) for s in (-1, 1)])
    p1 = mesh!(sc, stakes; color = RGBf(0.42, 0.30, 0.19), material = mo_wood(; base = (0.42, 0.30, 0.19)), name = :kite_stakes)
    # built about its own axle at the origin, then moved to the stakes: rotate! turns it in place (s248, was a 12 m circle)
    cyl = GeometryBasics.normal_mesh(Cylinder(Point3f(0, -0.15, 0), Point3f(0, 0.15, 0), 0.12f0))
    p2 = mesh!(sc, cyl; color = RGBf(0.50, 0.32, 0.17), material = mo_wood(; moving = true), name = :kite_drum)
    Makie.translate!(p2, drum)
    ax = GeometryBasics.normal_mesh(Cylinder(drum + Point3f(0, -0.24, 0), drum + Point3f(0, 0.24, 0), 0.015f0))
    p3 = mesh!(sc, ax; color = RGBf(0.3, 0.3, 0.31), material = mo_iron(), name = :kite_axle)
    can = mesh!(sc, kt_canopy(); color = RGBf(0.93, 0.55, 0.12), material = kt_ripstop((0.93, 0.55, 0.12)), name = :kite_canopy)
    line = lines!(sc, [drum, drum]; color = RGBf(0.92, 0.90, 0.85), linewidth = 1.2, name = :kite_line)
    bridle = linesegments!(sc, fill(drum, 8); color = RGBf(0.92, 0.90, 0.85), linewidth = 0.8, name = :kite_bridle)
    # a ripstop ribbon tail (s248): 3 m loose off the trailing edge, flown by its own drag (physics/kiteline.jl, free end)
    # where it is tied: the canopy's own vertex at mid-span furthest along the chord (x toward the trailing edge)
    cv = coordinates(can[1][]); mid = [v for v in cv if abs(v[2]) < 0.25]
    KT[:te_local] = Point3f(mid[argmax([v[1] for v in mid])]...)
    tail = lines!(sc, fill(drum, KT_TAILN); color = RGBf(0.86, 0.12, 0.16), linewidth = 5.0, name = :kite_tail)
    KT[:drum] = drum; KT[:canopy] = can; KT[:line] = line; KT[:bridle] = bridle; KT[:drumplot] = p2; KT[:tailplot] = tail
    KT[:plots] = Any[p1, p2, p3, can, line, bridle, tail]; KT[:scene] = sc
    KT[:P] = KiteParams(; Lmax = 24.0);   # a short line keeps the kite big in the frame
    KT[:tab] = kite_table(joinpath(@__DIR__, "..", "physics", "data", "kite_vsm.jls"))
    d, _ = Base.invokelatest(Main.WIND[:now], w.t)
    KT[:s] = kite_start(10.0; elev = 45, wdir = atan(Float64(d[2]), Float64(d[1])))
    KT[:side] = Ref(1); KT[:spin] = 0.0; KT[:phase] = Ref(:out); KT[:mod] = @__MODULE__
    KT[:kline] = KLine(zero(KV3), KT[:s].p)      # the hemp line, beads relative to the drum axle (s248)
end


function kt_draw!()
    s = KT[:s]; drum = KT[:drum]
    er, xk, yk = kite_frame(s)
    # V3 frame: x chordwise (toward the trailing edge), y span, z up (toward the canopy): columns -xk, -yk, er
    R = Makie.Mat3f(-xk[1], -xk[2], -xk[3], -yk[1], -yk[2], -yk[3], er[1], er[2], er[3])
    c = drum + Point3f(s.p...)
    Makie.rotate!(KT[:canopy], Makie.Quaternionf(rot_quat(R)...))
    Makie.translate!(KT[:canopy], c)
    br = c - 0.40f0 * Point3f(er...)                    # the bridle point, 40 cm under the canopy
    KT[:line][1] = [drum + Point3f(p...) for p in KT[:kline].x]   # the line's own beads: it sags, lifts and lies
    # the tail, tied at the trailing edge's middle; world coordinates, 10 substeps a frame
    tl0 = KT[:te_local]
    te = c + tl0[1] * Point3f((-xk)...) + tl0[2] * Point3f((-yk)...) + tl0[3] * Point3f(er...)
    a = KV3(te[1], te[2], te[3])
    tl = get(KT, :tail, nothing)
    tl isa KLine || (tl = KT[:tail] = KLine(a, a + KV3(0, 0, -KT_TAILL); n = KT_TAILN))
    wz = get(KT, :tailwind, nothing)
    if wz !== nothing
        for _ in 1:10
            line_step!(tl, a, a, KT_TAILL, wz, KT[:tail_dt] / 10; ground = Float64(drum[3]) - KT_DRUMZ + 0.01,
                       rho = 0.012, EA = 2.0e3, dia = 0.05, free = true)
        end
    end
    KT[:tailplot][1] = [Point3f(p...) for p in tl.x]
    tips = Point3f[]
    for (fx, fy) in ((0.10, 0.75), (0.10, -0.75), (0.10, 0.30), (0.10, -0.30), (-0.15, 0.6), (-0.15, -0.6), (0.0, 0.0), (-0.2, 0.0))
        push!(tips, br, c + Point3f((fx .* 1.4 .* (-xk) .+ fy .* 0.9 .* (-yk))...))
    end
    KT[:bridle][1] = tips
    Makie.rotate!(KT[:drumplot], Makie.Vec3f(0, 1, 0), Float32(KT[:spin]))
end

"Quaternion (x, y, z, w) of a rotation matrix (Shepperd)."
function rot_quat(R)
    t = R[1, 1] + R[2, 2] + R[3, 3]
    if t > 0
        S = sqrt(t + 1) * 2; return ((R[3, 2] - R[2, 3]) / S, (R[1, 3] - R[3, 1]) / S, (R[2, 1] - R[1, 2]) / S, S / 4)
    elseif R[1, 1] > R[2, 2] && R[1, 1] > R[3, 3]
        S = sqrt(1 + R[1, 1] - R[2, 2] - R[3, 3]) * 2; return (S / 4, (R[1, 2] + R[2, 1]) / S, (R[1, 3] + R[3, 1]) / S, (R[3, 2] - R[2, 3]) / S)
    elseif R[2, 2] > R[3, 3]
        S = sqrt(1 + R[2, 2] - R[1, 1] - R[3, 3]) * 2; return ((R[1, 2] + R[2, 1]) / S, S / 4, (R[2, 3] + R[3, 2]) / S, (R[1, 3] - R[3, 1]) / S)
    else
        S = sqrt(1 + R[3, 3] - R[1, 1] - R[2, 2]) * 2; return ((R[1, 3] + R[3, 1]) / S, (R[2, 3] + R[3, 2]) / S, S / 4, (R[2, 1] - R[1, 2]) / S)
    end
end

# the substep loop behind a function barrier (the Dict's Any values made it 264 ms a frame)
const KT_LOUT = 22.0; const KT_LIN = 10.0      # the pumping cycle: reel out powered to 22 m, reel in depowered to 10 m

function kt_advance!(s::KiteState, P::KiteParams, tab, U::Float64, z::Float64, wdir::Float64, h::Float64, n::Int, side, ph::Base.RefValue{Symbol}, hand::Float64, byhand::Bool, line::KLine, gz::Vector{Float64})
    z0 = 0.0005                                            # beach sand: the log law carries U to other heights
    wv = KV3(cos(wdir), sin(wdir), 0); lz = log(z / z0)
    wind = zz -> (U * log(max(zz + KT_DRUMZ, 0.3) / z0) / lz) * wv
    spin = 0.0
    for _ in 1:n
        if !byhand                                  # the autopilot pumps on its own; by hand, J does it
            ph[] === :out && s.L >= KT_LOUT && (ph[] = :in)
            ph[] === :in && s.L <= KT_LIN && (ph[] = :out)
        end
        out = ph[] === :out
        # out: figure-eights, powered, the drum a dynamo; in: parked high, depowered, the switch reversed (pol -1)
        u = byhand ? hand : out ? kite_pilot(s, wdir; side) : kite_pilot(s, wdir; side, az = 0.0, el = 60.0)
        ln = line_step!(line, zero(KV3), s.p, s.L, wind, h; ground = gz)
        kite_step!(s, P, tab, wind, h; steer = u, power = out ? 1.0 : 0.0, pol = out ? 1 : -1, line = ln)
        spin += h * s.w
    end
    return spin
end

function NG.step!(::Kite, game, dt)
    game.stage === nothing && return
    isdefined(Main, :WIND) && haskey(Main.WIND, :ms) || return
    # a reloaded plugin is a new module with new types: rebuild then, not only for a new stage
    (get(KT, :scene, nothing) === game.stage.scene && get(KT, :mod, nothing) === @__MODULE__) || kt_build!(game)
    w = game.world; s = KT[:s]; P = KT[:P]; tab = KT[:tab]
    d, _ = Base.invokelatest(Main.WIND[:now], w.t)
    wdir = atan(Float64(d[2]), Float64(d[1]))
    z = max(s.p[3] + KT_DRUMZ, 1.0)
    U, _ = Base.invokelatest(Main.WIND[:ms], w.t, z; x = Float64(KT_AT[1]), y = Float64(KT_AT[2]))
    n = clamp(round(Int, dt / KT_DT), 1, 400)
    # by hand in Jump in, within 5 m of the drum: arrows steer, J switches reel-out (powered, dynamo) / reel-in
    # (depowered, switch reversed); 3 s without a key and the autopilot flies again
    me = NG.creature(w, "Lumi")
    near = me !== nothing && me.controlled && (game.minigame === nothing || game.minigame isa NG.JumpIn) &&
           hypot(me.pos[1] - KT_AT[1], me.pos[2] - KT_AT[2]) < 5.0
    KT[:near] = near
    isdefined(Main, :LOCAL_KEYS) && (Main.LOCAL_KEYS["kite"] = kt_keys_line)
    kd = game.keys_down
    hand = (Makie.Keyboard.right in kd ? 1.0 : 0.0) - (Makie.Keyboard.left in kd ? 1.0 : 0.0)
    jdown = Makie.Keyboard.j in kd; jwas = get(KT, :j_was, false); KT[:j_was] = jdown
    if near && (hand != 0 || jdown)
        KT[:hand_until] = w.t + 3.0
    end
    if near && jdown && !jwas
        KT[:phase][] = KT[:phase][] === :out ? :in : :out
        NG.emit!(w, :kite_switch; phase = KT[:phase][], line = round(s.L; digits = 1), wh = round(s.E / 3600; digits = 3))
    end
    byhand = near && w.t < get(KT, :hand_until, -Inf)
    # the beach under each bead of the line, relative to the drum axle (once a frame: the beads move cm, not m)
    gz = get!(() -> zeros(KL_RN), KT, :gz)::Vector{Float64}; dr = KT[:drum]; isl = w.island
    for (i, b) in enumerate(KT[:kline].x)
        gz[i] = Float64(NG.ground(isl, (Float32(dr[1] + b[1]), Float32(dr[2] + b[2])))[3] - dr[3]) + KL_DIA
    end
    KT[:spin] += kt_advance!(s, P, tab, U, z, wdir, dt / n, n, KT[:side], KT[:phase], hand, byhand, KT[:kline], gz)
    KT[:U] = U; KT[:wdir] = wdir
    let g0 = Float64(KT[:drum][3]) - KT_DRUMZ, wv = KV3(cos(wdir), sin(wdir), 0), lz = log(z / 0.0005), U = U
        KT[:tailwind] = zz -> (U * log(max(zz - g0, 0.3) / 0.0005) / lz) * wv     # the same log-law wind, world height
    end
    KT[:tail_dt] = dt
    kt_draw!()
end

"""
Flying by hand (Jump in at the drum): the view stands upwind behind the drum and a little to the side, looking
down the wind window, so Lumi, the drum and the kite's eights are all in the picture (perfectionist-0247: the
follow view looked down at Lumi and the kite was off the top of the frame). The heading follows the wind, slowly,
not the kite, so the camera does not swing with each turn.
"""
function kt_view(w)
    get(KT, :near, false) || return nothing
    me = NG.creature(w, "Lumi"); me === nothing && return nothing
    d = KT[:drum]; wd = Float64(get(KT, :wdir, 0.0))
    hd = get!(KT, :cam_wdir, wd)::Float64
    hd += 0.02 * atan(sin(wd - hd), cos(wd - hd)); KT[:cam_wdir] = hd
    h = Point3f(cos(hd), sin(hd), 0f0); sd = Point3f(-h[2], h[1], 0f0)
    eye = d - 13f0 * h + 3.0f0 * sd + Point3f(0, 0, 1.4)      # far enough back for a kite parked at 60 deg
    target = d + 9f0 * h + Point3f(0, 0, 7.5)
    return me.id, [me.pos, d, d + Point3f(KT[:s].p...)], (eye, target)
end

function kt_keys_line(game)
    get(KT, :near, false) || return nothing
    s = KT[:s]
    string("Kite: arrows steer, J ", KT[:phase][] === :out ? "reel in (depower, switch reversed)" : "reel out (power, dynamo)",
           "  (", round(s.L; digits = 1), " m line, ", round(s.T; digits = 0), " N, ", round(s.I; digits = 1), " A, ",
           round(s.E / 3600; digits = 2), " Wh net)")
end

NG.start!(::Kite, game) = (isdefined(NG, :CAMERA_GROUPS) && (NG.CAMERA_GROUPS["kite"] = kt_view); nothing)
NG.stop!(::Kite, game) = (isdefined(NG, :CAMERA_GROUPS) && delete!(NG.CAMERA_GROUPS, "kite"); for p in get(KT, :plots, Any[]); p.parent === nothing || delete!(p.parent, p); end; delete!(KT, :scene); nothing)
register!(Kite())
