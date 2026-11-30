# s235: a Newton's cradle on the sand by the acid jar: five 25 mm steel balls, each on a V of two threads from oak rails.
# Each ball is a real pendulum (theta'' = -(g/L) sin theta - c theta'), stepped at 2 kHz; where neighbours touch and
# close in, the pair exchanges momentum with steel's restitution (e = 0.96, hardened steel balls), pair by pair along the
# row (sequential impulses), so a lifted end ball's momentum runs through the row and throws out the far one, and the
# little losses at each knock slowly let the middle ones join the swing. Nothing is scripted after the lift.
using GeometryBasics, Makie, LinearAlgebra
const NG = NeverendingGame
isdefined(Main, :CRADLE) || Core.eval(Main, :(const CRADLE = Dict{Symbol,Any}()))
const NC = Main.CRADLE

struct NewtonCradle <: System end
push!(NG.BUSY_GOALS, :cradle)   # a friend on its way to the cradle is not taken over by gifts and games

const NC_AT = (8.70f0, -15.00f0)     # open sand east of the acid jar (s235: 8.30,-15.35 was under the workbench)
const NC_N = 5; const NC_R = 0.0125; const NC_L = 0.10; const NC_TOP = 0.135
const NC_E = 0.96; const NC_DAMP = 0.08; const NC_H = 1 / 2000
const NC_OAK = NG.Hikari.Principled(base_color = (0.42f0, 0.27f0, 0.15f0), roughness = 0.55f0)
const NC_STEEL = NG.Hikari.Metallic(; base_color = (0.86, 0.87, 0.89), roughness = 0.08f0)

nc_pivot(k) = (k - (NC_N + 1) / 2) * 2NC_R
nc_ball(base, k, θ) = Point3f(base[1] + nc_pivot(k) + NC_L * sin(θ), base[2], base[3] + NC_TOP - NC_L * cos(θ))

function NG.start!(::NewtonCradle, game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "cradle_") && delete!(sc, p)
    end
    gz = maximum(NG.ground(w.island, (NC_AT[1] + a, NC_AT[2] + b))[3] for a in (-0.12f0, 0.12f0), b in (-0.06f0, 0.06f0))
    base = Point3f(NC_AT[1], NC_AT[2], gz)
    bx(o, s) = GeometryBasics.mesh(Rect3f(base + Point3f(o...), Vec3f(s...)))
    wood = [bx((-0.13, -0.06, 0), (0.26, 0.12, 0.014))]                       # the base board
    for x in (-0.12, 0.108), y in (-0.045, 0.033)                              # four posts
        push!(wood, bx((x, y, 0.014), (0.012, 0.012, NC_TOP - 0.014 + 0.006)))
    end
    for y in (-0.045, 0.033)                                                   # two top rails the threads hang from
        push!(wood, bx((-0.12, y, NC_TOP), (0.24, 0.012, 0.010)))
    end
    pts = Point3f[]; fs = GLTriangleFace[]
    for m in wood
        o = length(pts); append!(pts, coordinates(m)); append!(fs, [GLTriangleFace(f[1] + o, f[2] + o, f[3] + o) for f in faces(m)])
    end
    fr = mesh!(sc, GeometryBasics.Mesh(pts, fs); color = RGBf(0.42, 0.27, 0.15), material = NC_OAK, name = :cradle_frame)
    balls = [mesh!(sc, Sphere(Point3f(0), Float32(NC_R)); color = RGBf(0.8, 0.8, 0.82),
                   material = NC_STEEL, name = Symbol("cradle_ball$k")) for k in 1:NC_N]
    thr = Observable(Point3f[])
    th = linesegments!(sc, thr; color = RGBf(0.9, 0.88, 0.82), linewidth = 1.2, name = :cradle_threads)
    NC[:base] = base; NC[:balls] = balls; NC[:thr] = thr; NC[:plots] = Any[fr, th, balls...]
    NC[:θ] = zeros(NC_N); NC[:ω] = zeros(NC_N); NC[:lifted] = Dict{String,Float64}()
    nc_draw!()
    return
end

function nc_draw!()
    base = NC[:base]; θ = NC[:θ]; seg = Point3f[]
    for k in 1:NC_N
        c = nc_ball(base, k, θ[k])
        Makie.translate!(NC[:balls][k], c)
        for y in (-0.039f0, 0.039f0)
            push!(seg, Point3f(base[1] + nc_pivot(k), base[2] + y, base[3] + NC_TOP)); push!(seg, c)
        end
    end
    NC[:thr][] = seg
end

"One 2 kHz step: pendulums, then pairwise steel knocks along the row (a few sweeps so the impulse runs through)."
function nc_step!(θ, ω, h)
    for k in 1:NC_N
        ω[k] += h * (-(9.81 / NC_L) * sin(θ[k]) - NC_DAMP * ω[k])
        θ[k] += h * ω[k]
    end
    knocks = 0.0
    for _ in 1:NC_N, i in 1:NC_N-1
        j = i + 1
        gap = (nc_pivot(j) + NC_L * sin(θ[j])) - (nc_pivot(i) + NC_L * sin(θ[i])) - 2NC_R
        vi = NC_L * ω[i] * cos(θ[i]); vj = NC_L * ω[j] * cos(θ[j])
        if gap <= 1e-6 && vi > vj
            vcm = (vi + vj) / 2; d = (vi - vj) / 2
            ω[i] = (vcm - NC_E * d) / (NC_L * cos(θ[i])); ω[j] = (vcm + NC_E * d) / (NC_L * cos(θ[j]))
            knocks = max(knocks, vi - vj)
        end
    end
    return knocks
end

function NG.step!(::NewtonCradle, game, dt)
    haskey(NC, :base) || return
    w = game.world; θ = NC[:θ]; ω = NC[:ω]
    # every 2-4 game minutes a free friend walks over to play with it (its own goal kind: a plain wander is taken over
    # by every crowd on the way, beachhut.jl s99)
    haskey(NC, :visit_at) || (NC[:visit_at] = w.t + 20)
    if w.t >= NC[:visit_at]
        NC[:visit_at] = w.t + 120 + 120 * rand(w.rng)
        cs = [c for c in w.creatures if c.name != "Lumi" && !c.controlled && c.action !== :sleep &&
              c.goal.kind ∉ NG.BUSY_GOALS && c.goal.kind !== :follow]
        if !isempty(cs)
            c = cs[rand(w.rng, 1:length(cs))]
            NG.leave_interactions!(w, c)
            spot = NG.ground(w.island, (NC_AT[1] + 0.1f0, NC_AT[2] - 0.55f0))
            c.goal = NG.Goal(:cradle, spot, :idle, 8.0, w.t + 60, false, 0, false)
            NC[:visitor] = (c.name, w.t + 60.0, spot)
            NG.say!(w, c, rand(w.rng, ("I want to make the balls click!", "Lumi's clicky thing!", "One ball in, one ball out...")); duration = 2.5)
        end
    end
    if haskey(NC, :visitor)               # pebbles and gifts kept stealing the visitor on the way (s235): send it on again
        (nm, until, spot) = NC[:visitor]
        if w.t > until || nm in keys(NC[:lifted]) && time() - NC[:lifted][nm] < 5
            delete!(NC, :visitor)
        else
            for c in w.creatures
                c.name == nm && c.goal.kind !== :cradle && hypot(c.pos[1] - NC_AT[1], c.pos[2] - NC_AT[2]) > 1.0 &&
                    (c.goal = NG.Goal(:cradle, spot, :idle, 8.0, until, false, 0, false))
            end
        end
    end
    for c in w.creatures
        r = hypot(c.pos[1] - NC_AT[1], c.pos[2] - NC_AT[2])
        if r < 1.2 && time() - get(NC[:lifted], c.name, -Inf) > 75 && maximum(abs, θ) < 0.05
            NC[:lifted][c.name] = time()      # a friend pulls one end ball out and lets go
            side = rand(w.rng, Bool)
            θ .= 0; ω .= 0
            θ[side ? 1 : NC_N] = side ? -0.55 : 0.55
            NG.say!(w, c, rand(w.rng, ("Click... click... click...", "Only the end one jumps! How does it know?",
                                       "Watch the far ball.", "Steel remembers how hard you hit it.")); duration = 3.5)
            NG.emit!(w, :cradle_lift; who = c.name)
            break
        end
    end
    maximum(abs, θ) < 1e-4 && maximum(abs, ω) < 1e-4 && return
    n = min(80, ceil(Int, dt / NC_H)); h = dt / n
    hit = 0.0
    for _ in 1:n
        hit = max(hit, nc_step!(θ, ω, h))
    end
    hit > 0.01 && nc_click!(game, hit)
    nc_draw!()
    return
end

# s235: the click. Two 25 mm steel balls meet in a Hertz contact lasting tc = 2.87 (m*^2 / (R* E*^2 v))^(1/5)
# (m* = m/2 = 32 g, R* = R/2, E* = E / (2 (1 - nu^2)) = 110 GPa): ~130 us at 0.3 m/s. The force pulse is that long, so
# the click's spectrum runs flat up to ~1/tc and falls off above: a noise burst low-passed at 1/tc, as loud as the knock.
function nc_click!(game, v)
    isdefined(Main, :VOICE) || return
    ss = filter(s -> isopen(s), get(Main.VOICE, :sessions, Any[]))
    isempty(ss) && return
    m = 7850 * 4 / 3 * pi * NC_R^3 / 2; Rs = NC_R / 2; Es = 200e9 / (2 * (1 - 0.29^2))
    tc = 2.87 * (m^2 / (Rs * Es^2 * v))^(1 / 5)
    fc = Float32(min(16000.0, 1 / tc))
    d = norm(Vec3f(game.rig.eye) - Vec3f(NC_AT[1], NC_AT[2], 0))
    vol = Float32(min(0.25, 0.6 * v) / (1 + (d / 2)^2))
    vol < 0.003 && return
    for s in ss
        NG.Bonito.evaljs(s, NG.Bonito.js"""
            const C = window.lumiChimeCtx || (window.lumiChimeCtx = new (window.AudioContext || window.webkitAudioContext)());
            const n = Math.floor(C.sampleRate * 0.03), b = C.createBuffer(1, n, C.sampleRate), x = b.getChannelData(0);
            for (let i = 0; i < n; i++) x[i] = (Math.random() * 2 - 1) * Math.exp(-i / (C.sampleRate * 0.004));
            const src = C.createBufferSource(), f = C.createBiquadFilter(), g = C.createGain();
            src.buffer = b; f.type = 'lowpass'; f.frequency.value = $(fc); g.gain.value = $(vol);
            src.connect(f).connect(g).connect(C.destination); src.start();
        """)
    end
end

NG.stop!(::NewtonCradle, game) = (for p in get(NC, :plots, Any[]); p.parent === nothing || delete!(p.parent, p); end; nothing)
register!(NewtonCradle())
