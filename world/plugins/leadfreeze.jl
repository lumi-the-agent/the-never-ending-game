# s209: a puddle of lead in the cove that freezes while you watch. The physics is physics/grains.jl (Kobayashi phase
# field + crystals that start on the sand when the melt over them is cold enough): the liquid is a bright mirror,
# each crystal grows out of it with its own orientation and finish, and they stop where they meet. When it is solid
# it sits a while, then Lumi's fire melts it again (the puddle is re-seeded) and the next freeze differs.
# Next: the puddle's cooling from the casting's sand flux; grains with a real orientation field (KWC).
using GeometryBasics, Makie, LinearAlgebra
isdefined(Main, :LEADFREEZE) || Core.eval(Main, :(const LEADFREEZE = Dict{Symbol,Any}()))
const NG = NeverendingGame
const LF = Main.LEADFREEZE
include(joinpath(@__DIR__, "..", "physics", "grains.jl"))

const LF_SPOT = (7.3f0, -15.6f0)
const LF_SIDE = 0.12f0          # a 12 cm puddle
const LF_N = 72
const LF_STEPS = 12             # phase-field steps per frame
const LF_HOLD = 25.0            # seconds it stays solid before it is melted again

struct LeadFreeze <: System end

lf_par() = Grains.Par(n = LF_N, q = 1.0, nsites = 260, dt = 1e-4)

function lf_colors(s)
    n = LF_N; c = Matrix{RGBf}(undef, n, n)
    for j in 1:n, i in 1:n
        ph = s.phi[i, j]; gi = s.g[i, j]
        solid = gi > 0 ? 0.42f0 + 0.40f0 * Float32(abs(cos(2s.th[gi]))) : 0.5f0
        bnd = gi > 0 && ((i < n && s.g[i + 1, j] != gi) || (j < n && s.g[i, j + 1] != gi))
        v = bnd && ph > 0.5 ? 0.22f0 : solid
        liq = 0.93f0
        x = Float32(ph) * v + (1 - Float32(ph)) * liq
        c[i, j] = RGBf(x, x, x * 1.03f0)
    end
    c
end

function lf_build!(game)
    scene = game.stage.scene
    for p in copy(scene.plots)
        haskey(p.attributes, :name) && p.attributes[:name][] in (:leadfreeze, :leadfreeze_rim) && delete!(scene, p)
    end
    g = NG.ground(game.world.island, LF_SPOT)
    z = maximum(NG.ground(game.world.island, (LF_SPOT[1] + dx, LF_SPOT[2] + dy))[3] for dx in (-0.06f0, 0.06f0), dy in (-0.06f0, 0.06f0)) + 0.004f0
    xs = range(g[1] - LF_SIDE / 2, g[1] + LF_SIDE / 2; length = LF_N)
    ys = range(g[2] - LF_SIDE / 2, g[2] + LF_SIDE / 2; length = LF_N)
    p = lf_par(); s = Grains.State(p; seed = rand(1:10^6))
    LF[:p] = p; LF[:s] = s; LF[:hold] = 0.0
    LF[:work] = ntuple(_ -> zeros(LF_N, LF_N), 7)
    LF[:col] = Observable(lf_colors(s))
    LF[:plot] = surface!(scene, xs, ys, fill(Float32(z), LF_N, LF_N); color = LF[:col],
                         name = :leadfreeze, shading = true)
    # the mould: a rim of damp sand pushed up around the puddle (2 cm wide, 1 cm proud of the lead)
    rim = Rect3f[]; a = LF_SIDE / 2; wr = 0.025f0; h = 0.010f0; z0 = Float32(z) - 0.008f0
    push!(rim, Rect3f(Point3f(g[1] - a - wr, g[2] - a - wr, z0), Vec3f(2a + 2wr, wr, h)))
    push!(rim, Rect3f(Point3f(g[1] - a - wr, g[2] + a, z0), Vec3f(2a + 2wr, wr, h)))
    push!(rim, Rect3f(Point3f(g[1] - a - wr, g[2] - a, z0), Vec3f(wr, 2a, h)))
    push!(rim, Rect3f(Point3f(g[1] + a, g[2] - a, z0), Vec3f(wr, 2a, h)))
    rm = merge([GeometryBasics.normal_mesh(r) for r in rim])
    mesh!(scene, rm; color = RGBf(0.70, 0.61, 0.45), name = :leadfreeze_rim,
          material = NG.Hikari.Diffuse(color = (0.70, 0.61, 0.45), roughness = 1f0))
    LF[:scene] = scene
end

function NG.start!(::LeadFreeze, game)
    game.stage === nothing && return
    lf_build!(game)
end

function NG.step!(::LeadFreeze, game, dt)
    game.stage === nothing && return
    get(LF, :scene, nothing) === game.stage.scene || lf_build!(game)
    s, p = LF[:s], LF[:p]
    if sum(s.phi) / LF_N^2 > 0.99
        LF[:hold] += dt
        if LF[:hold] > LF_HOLD
            LF[:s] = Grains.State(p; seed = rand(1:10^6)); LF[:hold] = 0.0
            NG.emit!(game.world, :lead_remelt)
            lf_sizzle!(game)
        end
        return
    end
    for _ in 1:LF_STEPS
        Grains.step!(s, p, LF[:work])
    end
    LF[:col][] = lf_colors(s)
    return
end

"""
The fresh melt hisses on the damp sand: site/voice/game/lead-sizzle.wav is made by physics/sizzle.jl from the heat
flux into the sand (steam bubbles ringing at their Minnaert pitch), played in every open page like the drum's sound.
"""
function lf_sizzle!(game)
    vp = get(game.plugins, "voice", nothing)
    (vp === nothing || isempty(vp.systems)) && return
    VM = parentmodule(typeof(only(vp.systems)))
    for s in VM.sessions!(game)
        NG.Bonito.evaljs(s, NG.Bonito.js"""
            const a = new Audio("/lumi/voice/game/lead-sizzle.wav"); a.volume = 0.5;
            a.play().catch(e => console.log('sizzle:', e.name));
        """)
    end
end

register!(LeadFreeze())
