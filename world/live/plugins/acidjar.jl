# s233: an open glass jar of dilute acid by the prism, the first of the cart's jars to slosh. Its surface rocks in the
# jar's first antisymmetric sloshing mode (linear potential flow in an upright cylinder, Ibrahim, Liquid Sloshing
# Dynamics, ch. 2): omega^2 = (g xi / R) tanh(xi h / R), xi = 1.8412 (first zero of J1'). R = 6 cm, h = 10 cm ->
# f = 2.7 Hz. Damping from the wall boundary layer (Case & Parkinson / Miles): zeta = 0.5 sqrt(nu / (omega R^2))
# * (1 + ...) ~ 0.003-0.01; we use the Miles estimate with the acid's viscosity (1.3e-6 m2/s). A creature stepping
# within 0.6 m thumps the ground: a 3 cm/s horizontal kick of the jar (impulse to the mode by its participation
# factor Gamma: a_dot jumps by Gamma * dv, ~1.5 mm at the wall). The surface is drawn as the mode's best-fit plane (J1 shape -> tilt), a stand-in for the full mode shape.
using GeometryBasics, Makie, LinearAlgebra
const NG = NeverendingGame
isdefined(Main, :ACIDJAR) || Core.eval(Main, :(const ACIDJAR = Dict{Symbol,Any}()))
const AJ = Main.ACIDJAR

struct AcidJar <: System end

const AJ_AT = (7.86f0, -15.00f0)     # on the sand beside the prism slab, in front of the jar bench
const AJ_R = 0.06; const AJ_H = 0.10; const AJ_WALL = 0.13
const AJ_XI = 1.8412
const AJ_W = sqrt(9.81 * AJ_XI / AJ_R * tanh(AJ_XI * AJ_H / AJ_R))           # rad/s, 2.7 Hz
const AJ_NU = 1.3e-6
const AJ_ZETA = 0.5 * sqrt(AJ_NU / (AJ_W * AJ_R^2)) * (1 + 2 * AJ_R / AJ_H)   # Miles' wall + floor layer estimate
const AJ_GAIN = 2 * tanh(AJ_XI * AJ_H / AJ_R) / (AJ_XI^2 - 1)                 # wall-edge height per unit jar shift (participation, R scaled)

function NG.start!(::AcidJar, game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "acidjar_") && delete!(sc, p)
    end
    # s233: on a slope the centre's height sinks the uphill side: stand it on the highest point under its foot
    g = maximum(NG.ground(w.island, (AJ_AT[1] + 0.07f0 * cos(t), AJ_AT[2] + 0.07f0 * sin(t)))[3] for t in 0:0.5f0:6.3f0)
    base = Point3f(AJ_AT[1], AJ_AT[2], g)
    glass = mesh!(sc, GeometryBasics.normal_mesh(Tessellation(Cylinder(base, base + Point3f(0, 0, AJ_WALL), Float32(AJ_R + 0.004)), 48));
                  color = RGBAf(0.9, 0.95, 1.0, 0.25), transparency = true,
                  material = NG.Hikari.Glass(; ior = 1.5), name = :acidjar_glass)
    acid = mesh!(sc, GeometryBasics.normal_mesh(Tessellation(Cylinder(Point3f(0, 0, -0.004), Point3f(0, 0, 0.0), Float32(AJ_R)), 48));
                 color = RGBAf(0.85, 0.9, 0.8, 0.6), transparency = true,
                 material = NG.Hikari.Glass(; ior = 1.36), name = :acidjar_acid)
    Makie.translate!(acid, base + Point3f(0, 0, AJ_H))
    AJ[:plots] = Any[glass, acid]; AJ[:acid] = acid; AJ[:base] = base
    AJ[:a] = Vec2(0.0, 0.0); AJ[:v] = Vec2(0.0, 0.0)     # mode amplitude (wall height, m) along x and y, and its rate
    AJ[:near] = Dict{String,Vec2f}()
    return
end


# s233: the flick rings the glass. A wine-glass (n = 2) shell mode, lowered by the liquid that moves with the wall:
# French, Am. J. Phys. 51, 688 (1983): f = f0 / sqrt(1 + alpha (rho_l/rho_g)(R/a)(h/H)^4), alpha ~ 0.25 (a = wall
# 2.5 mm, R = 6 cm, rho 1100/2500, h/H = 10/13). f0 ~ 1.6 kHz for a jar this size (thick-walled tumblers ring 1-2 kHz).
const AJ_F0 = 1600.0
const AJ_F = AJ_F0 / sqrt(1 + 0.25 * (1100 / 2500) * (0.06 / 0.0025) * (AJ_H / AJ_WALL)^4)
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
    haskey(AJ, :acid) || return
    w = game.world
    a = AJ[:a]; v = AJ[:v]; near = AJ[:near]
    for c in w.creatures
        d = Vec2f(c.pos[1] - AJ_AT[1], c.pos[2] - AJ_AT[2])
        r = norm(d)
        if r < 1.5 && time() - get(get!(AJ, :tapped, Dict{String,Float64}()), c.name, -Inf) > 90
            AJ[:tapped][c.name] = time()     # a curious friend flicks the glass: a 5 cm/s jolt of the jar
            kick = 0.05 * AJ_GAIN * (r > 1e-3 ? -d / r : Vec2f(1, 0))
            v = v + Vec2(kick[1], kick[2])
            NG.say!(w, c, rand(w.rng, ("*tap* The water wobbles!", "Look, it rocks and rocks...", "Don't drink that, it's acid!",
                                       "Two and a bit wobbles a second. I counted.")); duration = 3.0)
            aj_ring!(game)
            NG.emit!(w, :acid_tap; who = c.name, hz = round(AJ_W / 2pi, digits = 2), ring_hz = round(Int, AJ_F))
        end
        if r < 0.6
            last = get(near, c.name, Vec2f(c.pos[1], c.pos[2]))
            step = Vec2f(c.pos[1], c.pos[2]) - last
            if norm(step) > 0.15          # a footfall: the ground jolts the jar 3 cm/s away from the foot
                kick = 0.03 * AJ_GAIN * (r > 1e-3 ? -d / r : Vec2f(1, 0))
                v = v + Vec2(kick[1], kick[2])
                near[c.name] = Vec2f(c.pos[1], c.pos[2])
                NG.emit!(w, :acid_slosh; who = c.name, amp_mm = round(1000 * norm(a), digits = 1))
            end
            haskey(near, c.name) || (near[c.name] = Vec2f(c.pos[1], c.pos[2]))
        else
            delete!(near, c.name)
        end
    end
    h = min(Float64(dt), 1 / 30); n = max(1, ceil(Int, dt / h))
    for _ in 1:n                                      # damped oscillator, semi-implicit
        v = v + (-AJ_W^2 * a - 2 * AJ_ZETA * AJ_W * v) * (dt / n)
        a = a + v * (dt / n)
    end
    norm(a) > 0.02 && (a = a * (0.02 / norm(a)))      # beyond 2 cm at the wall the linear mode no longer holds
    AJ[:a] = a; AJ[:v] = v
    acid = AJ[:acid]
    tilt = Float32(norm(a) / AJ_R)
    ax = norm(a) > 1e-6 ? Vec3f(-a[2], a[1], 0) / Float32(norm(a)) : Vec3f(1, 0, 0)
    Makie.rotate!(acid, Makie.qrotation(ax, atan(tilt)))
    return
end

NG.stop!(::AcidJar, game) = (for p in get(AJ, :plots, Any[]); p.parent === nothing || delete!(p.parent, p); end; nothing)
register!(AcidJar())
