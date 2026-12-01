# s248: a clothesline by Lumi's home. Two oak posts, a cotton line between them that sags under its own weight and
# the washing, and five cloths pegged on it that the island's wind (Main.WIND, the gusts the grass and the kite feel)
# lifts and flaps. Line and cloths are the kite line's physics (physics/kiteline.jl): beads with mass, stretch-only
# links solved directly, drag across the wind; a cloth is a strand whose free end flies, broad enough to catch the air.
using GeometryBasics, Makie, LinearAlgebra, StaticArrays
isdefined(Main, :CLOTHESLINE) || Core.eval(Main, :(const CLOTHESLINE = Dict{Symbol,Any}()))
const NG = NeverendingGame
const CL = Main.CLOTHESLINE
isdefined(@__MODULE__, :KV3) || (const KV3 = SVector{3,Float64})
isdefined(@__MODULE__, :line_step!) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "kiteline.jl"))
isdefined(@__MODULE__, :mo_wood) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "motorlook.jl"))

struct ClothesLine <: System end
const CL_TMAX = zeros(5)

const CL_A = (-9.5f0, -2.0f0); const CL_B = (-5.5f0, -2.0f0)   # the two posts, 4 m apart, among the flowers
const CL_H = 1.75f0                                             # line height above the ground
const CL_N = 25                                                 # beads on the line
const CL_PEGS = (5, 9, 13, 17, 21)                              # beads the cloths are pegged to
const CL_COLS = (RGBf(0.93, 0.90, 0.82), RGBf(0.85, 0.22, 0.20), RGBf(0.25, 0.45, 0.75), RGBf(0.95, 0.78, 0.25),
                 RGBf(0.93, 0.90, 0.82))
const CL_LEN = (0.55, 0.40, 0.65, 0.35, 0.50)                   # each cloth's drop, m
# what each wooden peg holds before the cloth slides out of its jaws (N): spring pegs, one old and slack
const CL_HOLD = (6.0, 7.0, 3.3, 6.0, 5.0)        # measured s248: 2-3 N at 3-7 m/s, so the old one goes in a gust

function cl_build!(game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "clothes_") && delete!(sc, p)
    end
    ga = NG.ground(w.island, CL_A)[3]; gb = NG.ground(w.island, CL_B)[3]
    a = Point3f(CL_A[1], CL_A[2], ga + CL_H); b = Point3f(CL_B[1], CL_B[2], gb + CL_H)
    posts = Makie.merge([GeometryBasics.normal_mesh(Rect3f(Point3f(p[1] - 0.05, p[2] - 0.05, p[3] - CL_H - 0.3), Vec3f(0.1, 0.1, CL_H + 0.38)))
                         for p in (a, b)])
    pp = mesh!(sc, posts; color = RGBf(0.45, 0.32, 0.20), material = mo_wood(; base = (0.45, 0.32, 0.20)), name = :clothes_posts)
    A = KV3(a...); B = KV3(b...)
    CL[:line] = KLine(A, B; n = CL_N); CL[:ends] = (A, B); CL[:span] = norm(B - A) * 1.01   # 1 % slack: it sags
    CL[:cloths] = [KLine(CL[:line].x[k], CL[:line].x[k] + KV3(0, 0, -CL_LEN[i]); n = 8) for (i, k) in enumerate(CL_PEGS)]
    CL[:lplot] = lines!(sc, Point3f.(CL[:line].x); color = RGBf(0.90, 0.88, 0.80), linewidth = 1.5, name = :clothes_line)
    CL[:cplots] = [lines!(sc, Point3f.(c.x); color = CL_COLS[i], linewidth = 14.0, name = Symbol("clothes_cloth$i"))
                   for (i, c) in enumerate(CL[:cloths])]
    CL[:ground] = Float64(min(ga, gb)) + 0.02
    CL[:t0] = w.t; CL[:pegged] = fill(true, length(CL_PEGS)); CL[:landed] = fill(false, length(CL_PEGS)); CL[:all_down_t] = nothing
    CL[:plots] = Any[pp, CL[:lplot], CL[:cplots]...]; CL[:scene] = sc; CL[:mod] = @__MODULE__
end

function cl_step!(line::KLine, cloths::Vector{KLine}, pegged::Vector{Bool}, A::KV3, B::KV3, span::Float64, wind,
                  dt::Float64, gz::Float64, settled::Bool)
    sub = 12; h = dt / sub; popped = Int[]
    for _ in 1:sub
        line_step!(line, A, B, span, wind, h; ground = gz, rho = 0.02, EA = 4.0e3, dia = 0.004)
        for (i, c) in enumerate(cloths)
            p = line.x[CL_PEGS[i]]
            _, T = line_step!(c, p, p, CL_LEN[i], wind, h; ground = gz, rho = 0.25, EA = 3.0e2, dia = 0.35, free = true,
                              loose = !pegged[i])
            pegged[i] && settled && (CL_TMAX[i] = max(CL_TMAX[i], T))   # the strongest pull each peg has felt
            if pegged[i] && settled && T > CL_HOLD[i]                 # the gust pulls harder than the peg's jaws hold
                pegged[i] = false; push!(popped, i)
            end
        end
    end
    return popped
end

function NG.step!(::ClothesLine, game, dt)
    game.stage === nothing && return
    (get(CL, :scene, nothing) === game.stage.scene && get(CL, :mod, nothing) === @__MODULE__) || cl_build!(game)
    isdefined(Main, :WIND) && haskey(Main.WIND, :now) || return
    d, _ = Base.invokelatest(Main.WIND[:now], game.world.t)
    U, _ = Base.invokelatest(Main.WIND[:ms], game.world.t, 2.0; x = Float64(CL_A[1]), y = Float64(CL_A[2]))
    wdir = atan(Float64(d[2]), Float64(d[1])); wv = KV3(cos(wdir), sin(wdir), 0) * Float64(U)
    A, B = CL[:ends]
    w = game.world
    popped = cl_step!(CL[:line], CL[:cloths], CL[:pegged], A, B, CL[:span], z -> wv, min(dt, 1 / 20), CL[:ground], w.t - CL[:t0] > 2.0)
    for i in popped
        NG.emit!(w, :peg_popped; cloth = i, wind = round(Float64(U); digits = 1))
    end
    for (i, c) in enumerate(CL[:cloths])                # a loose cloth that lies still on the grass has landed
        (CL[:pegged][i] || CL[:landed][i]) && continue
        if all(x -> x[3] <= CL[:ground] + 0.02, c.x)
            CL[:landed][i] = true
            o = CL[:line].x[CL_PEGS[i]]; e = c.x[1]
            NG.emit!(w, :washing_landed; cloth = i, metres = round(hypot(e[1] - o[1], e[2] - o[2]); digits = 1))
        end
    end
    # all of it on the grass for two minutes: it is hung out again (washing day starts over)
    if !any(CL[:pegged])
        CL[:all_down_t] === nothing && (CL[:all_down_t] = w.t)
        if w.t - CL[:all_down_t] > 120
            for (i, k) in enumerate(CL_PEGS); CL[:cloths][i] = KLine(CL[:line].x[k], CL[:line].x[k] + KV3(0, 0, -CL_LEN[i]); n = 8); end
            fill!(CL[:pegged], true); fill!(CL[:landed], false); CL[:all_down_t] = nothing; CL[:t0] = w.t
            NG.emit!(w, :washing_hung_out)
        end
    end
    CL[:lplot][1] = Point3f.(CL[:line].x)
    for (i, c) in enumerate(CL[:cloths]); CL[:cplots][i][1] = Point3f.(c.x); end
end

NG.stop!(::ClothesLine, game) = (for p in get(CL, :plots, Any[]); p.parent === nothing || delete!(p.parent, p); end; delete!(CL, :scene); nothing)

register!(ClothesLine())
