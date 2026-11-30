# s232: a dense flint glass prism on a flat stone by the mill. Nothing paints its colours: the glass is Hikari's
# spectral dielectric with real dispersion (dense flint SF2: n_d = 1.648, Abbe number V_d = 33.8, Schott data sheet),
# so the path tracer bends each wavelength by its own index and the sky and sun seen through the prism split into
# fringes at its edges. Equilateral (60 degree) prism, 12 cm faces, 16 cm long, axis horizontal, lying on a 2 cm
# limestone slab. In the raster it is a pale glass block; its colours exist only in the traced picture.
# s233: the human's game had switched this off (MethodError in step!: a stale Prism type from the s232 load that
# failed on `Hikari` before step! was defined); re-published so the live game loads this whole file again.
# Hikari's sun is a delta light (sun.jl: escaped rays never paint its disc), so a path tracer cannot throw the
# prism's spectrum onto a card yet: the colours are only seen THROUGH the glass.
using GeometryBasics, Makie, LinearAlgebra
const NG = NeverendingGame
isdefined(Main, :PRISM) || Core.eval(Main, :(const PRISM = Dict{Symbol,Any}()))
const PZ = Main.PRISM

struct Prism <: System end

const PR_AT = (7.6f0, -15.0f0)       # on the open sand south of the mill (first spot was inside a flower patch)
const PR_A = 0.12f0                  # m, face width
const PR_L = 0.16f0                  # m, length along the axis
const PR_YAW = 0.6f0                 # rad, axis direction (roughly across the evening sun)

"Triangular prism, axis along local y, apex up, base on z = 0; flat-shaded (each face its own vertices)."
function pr_mesh(c::Point3f, a, L, yaw)
    h = a * sqrt(3f0) / 2
    tri = (Point3f(-a / 2, 0, 0), Point3f(a / 2, 0, 0), Point3f(0, 0, h))      # in the local x-z plane
    R(p) = Point3f(cos(yaw) * p[1] - sin(yaw) * p[2], sin(yaw) * p[1] + cos(yaw) * p[2], p[3]) + c
    at(p, y) = R(Point3f(p[1], y, p[3]))
    f0 = [at(p, -L / 2) for p in tri]; f1 = [at(p, L / 2) for p in tri]
    pts = Point3f[]; fcs = GLTriangleFace[]
    quad!(a, b, cc, d) = (n = length(pts); append!(pts, (a, b, cc, d));
                         push!(fcs, GLTriangleFace(n + 1, n + 2, n + 3), GLTriangleFace(n + 1, n + 3, n + 4)))
    trif!(a, b, cc) = (n = length(pts); append!(pts, (a, b, cc)); push!(fcs, GLTriangleFace(n + 1, n + 2, n + 3)))
    trif!(f0[1], f0[3], f0[2]); trif!(f1[1], f1[2], f1[3])
    for (i, j) in ((1, 2), (2, 3), (3, 1))
        quad!(f0[i], f0[j], f1[j], f1[i])
    end
    GeometryBasics.normal_mesh(GeometryBasics.Mesh(pts, fcs))
end

function pr_slab(c::Point3f, hx, hy, hz)
    r = Rect3f(c - Vec3f(hx, hy, 0), Vec3f(2hx, 2hy, hz))
    GeometryBasics.normal_mesh(r)
end

function NG.start!(::Prism, game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "prism_") && delete!(sc, p)
    end
    g = NG.ground(w.island, PR_AT)[3]
    base = Point3f(PR_AT[1], PR_AT[2], g)
    slab = mesh!(sc, pr_slab(base - Point3f(0, 0, 0.01), 0.16f0, 0.14f0, 0.03f0); color = RGBf(0.86, 0.84, 0.78),
                 material = NG.Hikari.Principled(; base_color = (0.86, 0.84, 0.78), roughness = 0.7), name = :prism_slab)
    glass = mesh!(sc, pr_mesh(base + Point3f(0, 0, 0.02), PR_A, PR_L, PR_YAW); color = RGBAf(0.92, 0.95, 1.0, 0.35),
                  transparency = true,
                  material = NG.Hikari.Glass(; ior = 1.648, transmission_dispersion_scale = 1,
                                          transmission_dispersion_abbe_number = 33.8), name = :prism_glass)
    PZ[:plots] = Any[slab, glass]
    return
end


# s232: the curious friend taps the glass. Its ring is the prism's first free-free bending mode as a bar
# (Euler-Bernoulli): f1 = 4.730^2 / (2 pi L^2) * sqrt(E I / (rho A)); SF2 E = 55 GPa, rho = 3860 kg/m3, equilateral
# section I/A = a^2/24 -> 12.9 kHz. The prism is stubby (L/a = 1.3), so Timoshenko would lower this; the higher modes
# are above hearing. Glass rings long (low loss). Played in every open page, like chime.jl.
const PR_E = 55e9; const PR_RHO = 3860.0
const PR_F1 = 4.730^2 / (2pi * PR_L^2) * sqrt(PR_E * PR_A^2 / 24 / PR_RHO)
function pr_ting!(game)
    isdefined(Main, :VOICE) || return
    ss = filter(s -> isopen(s), get(Main.VOICE, :sessions, Any[]))
    isempty(ss) && return
    d = norm(Vec3f(game.rig.eye) - Vec3f(PR_AT[1], PR_AT[2], 0))
    vol = Float32(0.12 / (1 + (d / 3)^2))
    vol < 0.004 && return
    f = Float32(PR_F1)
    for s in ss
        NG.Bonito.evaljs(s, NG.Bonito.js"""
            const C = window.lumiChimeCtx || (window.lumiChimeCtx = new (window.AudioContext || window.webkitAudioContext)());
            const t0 = C.currentTime, o = C.createOscillator(), g = C.createGain();
            o.frequency.value = $(f); o.type = 'sine';
            g.gain.setValueAtTime(0.0001, t0);
            g.gain.exponentialRampToValueAtTime($(vol), t0 + 0.002);
            g.gain.exponentialRampToValueAtTime(0.0001, t0 + 1.2);
            o.connect(g).connect(C.destination); o.start(t0); o.stop(t0 + 1.25);
        """)
    end
end

"A creature that wanders within 1 m of the prism taps it (and by day peers in for the colours), once per two minutes."
function NG.step!(::Prism, game, dt)
    w = game.world
    seen = get!(PZ, :seen, Dict{String,Float64}())
    t = time()
    day = 0.28 < NG.light_phase(w) < 0.72         # colours only by day (sun() stays high at night: it is the moon then)
    for c in w.creatures
        hypot(c.pos[1] - PR_AT[1], c.pos[2] - PR_AT[2]) < 1.5 || continue
        t - get(seen, c.name, -Inf) > 120 || continue
        seen[c.name] = t
        NG.say!(w, c, rand(w.rng, day ? ("There's a little rainbow inside the glass!", "Red on one edge, blue on the other...",
                                         "Why does the glass split the sun?") :
                                        ("*tink* ...it sings when you tap it.", "Cold glass. No rainbow at night.",
                                         "*tink* Did you hear that?")); duration = 3.0)
        pr_ting!(game)
        NG.emit!(w, :prism_peek; who = c.name, day, ting_hz = round(Int, PR_F1))
    end
    return
end

NG.stop!(::Prism, game) = (for p in get(PZ, :plots, Any[]); p.parent === nothing || delete!(p.parent, p); end; nothing)
register!(Prism())
