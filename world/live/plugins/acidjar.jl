# s233: an open glass jar of dilute acid by the prism, the first of the cart's jars to slosh.
# s235: the acid is no longer a rocking plane: it is Maelstrom's FLIP liquid (physics/slosh.jl cart_jars), stepped live
# in the jar's own frame. A creature's footfall within 0.6 m jolts the jar 3 cm/s away from the foot, a curious friend's
# flick 5 cm/s: the jolt is the jar's real acceleration for one step (JarAccel), the acid feels minus it and sloshes by
# itself. Size = the cart's Plante jars (9 cm radius, 16 cm of acid; the 6 cm jar lost volume at 1/30 s steps, s235).
# The surface drawn is the solved level set's zero crossing per column (surface_height), every frame.
using GeometryBasics, Makie, LinearAlgebra
const NG = NeverendingGame
isdefined(Main, :cart_jars) || Base.include(Main, joinpath(@__DIR__, "..", "physics", "slosh.jl"))
isdefined(Main, :ACIDJAR) || Core.eval(Main, :(const ACIDJAR = Dict{Symbol,Any}()))
const AJ = Main.ACIDJAR

struct AcidJar <: System end

const AJ_AT = (7.86f0, -15.00f0)     # on the sand beside the prism slab, in front of the jar bench
const AJ_R = 0.09f0; const AJ_H = 0.16f0; const AJ_WALL = 0.25f0; const AJ_DX = 0.006f0
const AJ_DT = 1 / 30
const AJ_NR = 14; const AJ_NT = 64

# glass a jar ring by ring: rows[k] a ring of points along a closed profile counter-clockwise in (r, z)
function aj_lathe(rows)
    nθ = length(rows[1]); pts = Point3f[]; fs = GLTriangleFace[]
    for k in 1:length(rows)-1
        o = length(pts); append!(pts, rows[k]); append!(pts, rows[k+1])
        for j in 1:nθ
            j2 = j % nθ + 1
            a, b = o + j, o + j2; c, d = o + nθ + j, o + nθ + j2
            push!(fs, GLTriangleFace(a, b, d)); push!(fs, GLTriangleFace(a, d, c))
        end
    end
    return GeometryBasics.Mesh(pts, fs)
end
function aj_cat(ms)
    pts = Point3f[]; fs = GLTriangleFace[]
    for m in ms
        o = length(pts); append!(pts, coordinates(m))
        append!(fs, [GLTriangleFace(f[1] + o, f[2] + o, f[3] + o) for f in faces(m)])
    end
    return GeometryBasics.Mesh(pts, fs)
end
aj_ring(base, r, z) = [Point3f(base[1] + r * cos(θ), base[2] + r * sin(θ), base[3] + z) for θ in range(0f0, 2f0 * pi; length = AJ_NT + 1)[1:AJ_NT]]

"The acid's surface height (m above the jar floor) at (x, y) in the jar's frame, from the solved columns well inside the wall."
function aj_height(sh, g, x, y, fallback)
    r = hypot(x, y); rin = AJ_R - 1.5f0 * AJ_DX
    r > rin && (x *= rin / r; y *= rin / r)
    fi = (x - sh.lo[1]) / sh.dx + 0.5f0; fj = (y - sh.lo[2]) / sh.dx + 0.5f0
    nx, ny = size(sh.h)
    i0 = clamp(floor(Int, fi), 1, nx - 1); j0 = clamp(floor(Int, fj), 1, ny - 1)
    tx = clamp(fi - i0, 0f0, 1f0); ty = clamp(fj - j0, 0f0, 1f0)
    acc = 0f0; wsum = 0f0
    for (ii, jj, ww) in ((i0, j0, (1 - tx) * (1 - ty)), (i0 + 1, j0, tx * (1 - ty)), (i0, j0 + 1, (1 - tx) * ty), (i0 + 1, j0 + 1, tx * ty))
        h = sh.h[ii, jj]
        cx = g.lo[1] + (ii - 0.5f0) * g.dx; cy = g.lo[2] + (jj - 0.5f0) * g.dx
        (isnan(h) || cx^2 + cy^2 > (AJ_R - AJ_DX)^2) && continue
        acc += ww * h; wsum += ww
    end
    return wsum < 1f-3 ? fallback : acc / wsum
end

"The acid as a mesh: the floor disc, the side up to the solved surface, the surface itself."
function aj_acid_mesh(s, base)
    sh = Main.surface_height(s); g = s.grid
    v = Float32[]
    for i in axes(sh.h, 1), j in axes(sh.h, 2)
        cx = g.lo[1] + (i - 0.5f0) * g.dx; cy = g.lo[2] + (j - 0.5f0) * g.dx
        (cx^2 + cy^2 < (AJ_R - AJ_DX)^2 && !isnan(sh.h[i, j])) && push!(v, sh.h[i, j])
    end
    mean = isempty(v) ? AJ_H : sum(v) / length(v)
    Ra = AJ_R - 0.0005f0; θs = range(0f0, 2f0 * pi; length = AJ_NT + 1)[1:AJ_NT]
    hz(x, y) = aj_height(sh, g, x, y, mean)
    ringz(r) = [Point3f(base[1] + r * cos(θ), base[2] + r * sin(θ), base[3] + hz(r * cos(θ), r * sin(θ))) for θ in θs]
    top = [ringz(Ra * (1 - (k - 1) / AJ_NR)) for k in 1:AJ_NR+1]
    return aj_cat([aj_lathe([aj_ring(base, 0f0, 0.0005f0), aj_ring(base, Ra, 0.0005f0)]),
                   aj_lathe([aj_ring(base, Ra, 0.0005f0), top[1]]),
                   aj_lathe(top)]), mean
end

function NG.start!(::AcidJar, game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "acidjar_") && delete!(sc, p)
    end
    # s233: on a slope the centre's height sinks the uphill side: stand it on the highest point under its foot
    gz = maximum(NG.ground(w.island, (AJ_AT[1] + 0.1f0 * cos(t), AJ_AT[2] + 0.1f0 * sin(t)))[3] for t in 0:0.3f0:6.3f0) + 0.006f0
    base = Point3f(AJ_AT[1], AJ_AT[2], gz)
    Ro, Ri, Tb = AJ_R + 0.0045f0, AJ_R + 0.0005f0, 0.007f0
    glass = aj_cat([aj_lathe([aj_ring(base, 0f0, -Tb), aj_ring(base, Ro, -Tb)]), aj_lathe([aj_ring(base, Ro, -Tb), aj_ring(base, Ro, AJ_WALL)]),
                    aj_lathe([aj_ring(base, Ro, AJ_WALL), aj_ring(base, Ri, AJ_WALL)]), aj_lathe([aj_ring(base, Ri, AJ_WALL), aj_ring(base, Ri, 0f0)]),
                    aj_lathe([aj_ring(base, Ri, 0f0), aj_ring(base, 0f0, 0f0)])])
    gp = mesh!(sc, glass; color = RGBAf(0.9, 0.95, 1.0, 0.25), transparency = true,
               material = NG.Hikari.Glass(; ior = 1.5), name = :acidjar_glass)
    # the jar's lead plate (Plante: a bare lead sheet), across the jar, its lug standing out of the acid
    plate = Rect3f(Point3f(base[1] - 0.06f0, base[2] - 0.003f0, base[3] + 0.006f0), Vec3f(0.12f0, 0.006f0, 0.205f0))
    lug = Rect3f(Point3f(base[1] + 0.035f0, base[2] - 0.003f0, base[3] + 0.21f0), Vec3f(0.018f0, 0.006f0, 0.07f0))
    pp = mesh!(sc, aj_cat([GeometryBasics.mesh(plate), GeometryBasics.mesh(lug)]); color = RGBf(0.6, 0.6, 0.63), name = :acidjar_plate,
               material = NG.Hikari.Metallic(; base_color = (0.80, 0.81, 0.84), roughness = 0.35f0))
    s = Main.cart_jars(; jars = 1, radius = AJ_R, depth = AJ_H, dx = AJ_DX, stir = Main.JarAccel(0f0, 0f0))
    for _ in 1:45; Main.Maelstrom.step!(s, AJ_DT); end        # the one-time settle (s234: FLIP loses ~10% here, then holds)
    m, _ = aj_acid_mesh(s, base)
    ap = mesh!(sc, m; color = RGBAf(0.82, 0.92, 0.95, 0.55), transparency = true,
               material = NG.Hikari.Glass(; color = (0.86, 0.95, 0.97), ior = 1.36), name = :acidjar_acid)
    AJ[:plots] = Any[gp, pp, ap]; AJ[:acid] = ap; AJ[:base] = base; AJ[:sim] = s
    AJ[:kick] = Vec2f(0, 0); AJ[:near] = Dict{String,Vec2f}(); AJ[:quiet] = 0
    return
end

# s233: the flick rings the glass. A wine-glass (n = 2) shell mode, lowered by the liquid that moves with the wall:
# French, Am. J. Phys. 51, 688 (1983): f = f0 / sqrt(1 + alpha (rho_l/rho_g)(R/a)(h/H)^4), alpha ~ 0.25 (a = wall
# 4 mm, R = 9 cm, rho 1100/2500, h/H = 16/25). f0 ~ 1.2 kHz for a jar this size.
const AJ_F0 = 1200.0
const AJ_F = AJ_F0 / sqrt(1 + 0.25 * (1100 / 2500) * (AJ_R / 0.004) * (AJ_H / AJ_WALL)^4)
function aj_ring!(game)
    isdefined(Main, :VOICE) || return
    ss = filter(s -> isopen(s), get(Main.VOICE, :sessions, Any[]))
    isempty(ss) && return
    d = norm(Vec3f(game.rig.eye) - Vec3f(AJ_AT[1], AJ_AT[2], 0))
    vol = Float32(0.10 / (1 + (d / 3)^2))
    vol < 0.004 && return
    f = Float32(AJ_F)
    for s in ss
        NG.Bonito.evaljs(s, NG.Bonito.js"""
            const C = window.lumiChimeCtx || (window.lumiChimeCtx = new (window.AudioContext || window.webkitAudioContext)());
            const t0 = C.currentTime;
            for (const [m, a] of [[1, 1], [2.9, 0.25]]) {
                const o = C.createOscillator(), g = C.createGain();
                o.frequency.value = $(f) * m; o.type = 'sine';
                g.gain.setValueAtTime(0.0001, t0);
                g.gain.exponentialRampToValueAtTime($(vol) * a, t0 + 0.002);
                g.gain.exponentialRampToValueAtTime(0.0001, t0 + 0.9 / m);
                o.connect(g).connect(C.destination); o.start(t0); o.stop(t0 + 1.0);
            }
        """)
    end
end

function NG.step!(::AcidJar, game, dt)
    haskey(AJ, :sim) || return
    w = game.world; near = AJ[:near]; kick = AJ[:kick]
    for c in w.creatures
        d = Vec2f(c.pos[1] - AJ_AT[1], c.pos[2] - AJ_AT[2])
        r = norm(d)
        if r < 1.5 && time() - get(get!(AJ, :tapped, Dict{String,Float64}()), c.name, -Inf) > 90
            AJ[:tapped][c.name] = time()     # a curious friend flicks the glass: a 5 cm/s jolt of the jar
            kick += 0.05f0 * (r > 1e-3 ? -d / r : Vec2f(1, 0))
            NG.say!(w, c, rand(w.rng, ("*tap* The acid wobbles!", "Look, it climbs the glass...", "Don't drink that, it's acid!",
                                       "It sloshes off the plate and back.")); duration = 3.0)
            aj_ring!(game)
            NG.emit!(w, :acid_tap; who = c.name, ring_hz = round(Int, AJ_F))
        end
        if r < 0.6
            last = get(near, c.name, Vec2f(c.pos[1], c.pos[2]))
            if norm(Vec2f(c.pos[1], c.pos[2]) - last) > 0.15     # a footfall: the ground jolts the jar 3 cm/s away from the foot
                kick += 0.03f0 * (r > 1e-3 ? -d / r : Vec2f(1, 0))
                near[c.name] = Vec2f(c.pos[1], c.pos[2])
                NG.emit!(w, :acid_slosh; who = c.name)
            end
            haskey(near, c.name) || (near[c.name] = Vec2f(c.pos[1], c.pos[2]))
        else
            delete!(near, c.name)
        end
    end
    s = AJ[:sim]
    kicked = norm(kick) > 0
    kicked && (AJ[:quiet] = 0)
    # the acid only needs stepping while it moves: 4 s after the last jolt it is still again (the mode rings down in ~2 s)
    AJ[:quiet] > round(Int, 4 / AJ_DT) && (AJ[:kick] = kick; return)
    s.stir = Main.JarAccel(Float32(kick[1] / AJ_DT), Float32(kick[2] / AJ_DT))   # the jolt as this step's acceleration
    Main.Maelstrom.step!(s, AJ_DT)
    s.stir = Main.JarAccel(0f0, 0f0)
    AJ[:kick] = Vec2f(0, 0); AJ[:quiet] += 1
    m, _ = aj_acid_mesh(s, AJ[:base])
    AJ[:acid][1][] = m
    return
end

NG.stop!(::AcidJar, game) = (for p in get(AJ, :plots, Any[]); p.parent === nothing || delete!(p.parent, p); end; nothing)
register!(AcidJar())
