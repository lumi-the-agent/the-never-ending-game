# s221 (project planks): one plank of the cart's road across a hollow, under a rolling oak wheel that carries a
# quarter of the loaded cart (250 N). The plank is solved, not posed: physics/plankfem.jl (2D orthotropic plane-stress
# FEM, two layers joined by a cohesive zone along the grain, measured pine/oak constants, a knot at 0.62 m that has
# 45% of clear wood's bending strength). Three planks side by side: knotted 8 mm pine (breaks across at the knot
# when the wheel reaches it), 8 mm oak and 10 mm pine (both hold). Each is replayed from its own solve, the broken
# elements dropped so the crack opens; displacements 1:1.
using GeometryBasics, Makie
isdefined(Main, :PLANKBREAK) || Core.eval(Main, :(const PLANKBREAK = Dict{Symbol,Any}()))
const NG = NeverendingGame
const PB = Main.PLANKBREAK
isdefined(@__MODULE__, :mo_wood) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "motorlook.jl"))
isdefined(@__MODULE__, :plank_run) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "plankfem.jl"))

struct PlankBreak <: System end

# plank wood: grain streaks run along the plank (x): coordinates squashed along x so the noise stretches into long
# fibres, bands through the thickness (z) so the 8 mm edge shows growth rings, not cardboard ribs (s221 still)
function pb_wood(base)
    TN = NG.Hikari.TextureNodes
    q = TN.mapping(TN.xyz(); scale = (0.06, 1, 1))
    g = TN.wave(q; type = :bands, direction = :z, scale = 260, distortion = 4, detail = 3).fac
    n = TN.noise(q; scale = 90, detail = 4).fac
    t = 0.65 * g + 0.35 * n
    col = TN.color_ramp(t, 0.0 => base, 0.6 => base .* 0.85, 1.0 => base .* 0.6)
    NG.Hikari.Principled(base_color = col, roughness = 0.62 + 0.2 * t, normal = TN.bump(t; distance = 0.0003),
                         coat_weight = 0.1, coat_roughness = 0.5)
end

const PB_AT = (5.6f0, -15.9f0)        # west end of the planks
const PB_SUP = 0.16f0                 # stone tops above the sand
const PB_WHEEL = "20261128-021036-051-asset"
const PB_BOULDER = "20261122-225656-623-asset"
const PB_R = 0.15f0                   # wheel radius
const PB_ROLL = 7.0                   # seconds for the wheel to cross
const PB_HOLD = 3.0
const PB_SPECS = [(wood = :pine, h = 0.008, knot = 0.62, dy = -0.20f0, base = (0.80, 0.62, 0.40)),
                  (wood = :oak,  h = 0.008, knot = 0.62, dy = 0.0f0,  base = (0.52, 0.36, 0.20)),
                  (wood = :pine, h = 0.010, knot = 0.62, dy = 0.20f0, base = (0.80, 0.62, 0.40))]

function pb_solve()
    haskey(PB, :runs) && return PB[:runs]
    PB[:runs] = [plank_run(; wood = s.wood, h = s.h, knot = s.knot, P = 250.0, hollow = (0.15, 1.05),
                           supports = (0.07, 1.13), nyl = 3, steps = 70) for s in PB_SPECS]
end

# the plank as boxes per element (deformed quads extruded across its width), broken ones left out
function pb_mesh(r, u, dmg, o::Point3f)
    pts = Point3f[]; fcs = GLTriangleFace[]
    hb = Float32(r.b / 2)
    loc = Point3f[]
    # each face its own four vertices: shared box corners averaged their normals and every 1 cm element shaded
    # like a cardboard rib (s221 traced still)
    function quad(a, b, c, d)
        n0 = length(pts); append!(pts, (loc[a], loc[b], loc[c], loc[d]))
        push!(fcs, GLTriangleFace(n0 + 1, n0 + 2, n0 + 3)); push!(fcs, GLTriangleFace(n0 + 1, n0 + 3, n0 + 4))
    end
    k = 0
    for l in 1:2, j in 0:r.nyl-1, i in 0:r.nx-1
        k += 1
        dmg[k] > 0.5 && continue
        ns = (r.nid(l, i, j), r.nid(l, i+1, j), r.nid(l, i+1, j+1), r.nid(l, i, j+1))
        P = [Point2f(r.X[n, 1] + u[2n-1], r.X[n, 2] + u[2n]) for n in ns]
        empty!(loc)
        for y in (-hb, hb), p in P
            push!(loc, o + Point3f(p[1], y, p[2]))
        end
        v(m) = m
        quad(v(1), v(2), v(3), v(4)); quad(v(8), v(7), v(6), v(5))        # sides
        quad(v(1), v(5), v(6), v(2)); quad(v(2), v(6), v(7), v(3))        # bottom, east
        quad(v(3), v(7), v(8), v(4)); quad(v(4), v(8), v(5), v(1))        # top, west
    end
    GeometryBasics.normal_mesh(GeometryBasics.Mesh(pts, fcs))
end

function pb_build!(game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "plankbreak_") && delete!(sc, p)
    end
    runs = pb_solve()
    gz(x, y) = NG.ground(w.island, (Float32(x), Float32(y)))[3]
    x0, y0 = PB_AT
    top = max(gz(x0 + 0.075f0, y0), gz(x0 + 1.125f0, y0)) + PB_SUP
    wheel = NG.lifted_asset(game.paths, PB_WHEEL); boulder = NG.lifted_asset(game.paths, PB_BOULDER)
    plots = Any[]
    # two boulders the planks' ends rest on, sunk into the sand so their tops are level
    for (ks, xs) in enumerate((x0 + 0.06f0, x0 + 1.14f0))
        g = gz(xs, y0)
        push!(plots, NG.asset_instances!(sc, boulder, [Point3f(xs, y0, g - 0.10f0)];
              markersize = [Vec3f(0.34f0, 0.85f0, 1.3f0 * (top - g + 0.10f0))], name = Symbol("plankbreak_stone", ks)))
        # measured s221: with this markersize the asset's crown stands 3.0-3.4 cm under `top`; lifted so the planks touch
        Makie.translate!(Makie.Accum, plots[end], 0, 0, 0.034f0)
    end
    planks = Any[]; wheels = Any[]
    qw = Makie.qrotation(Vec3f(1, 0, 0), Float32(pi / 2))       # disc's axle (local z) across the plank (world y)
    for (kp, (s, r)) in enumerate(zip(PB_SPECS, runs))
        o = Point3f(x0, y0 + s.dy, top)
        f = r.frames[1]
        m = mesh!(sc, pb_mesh(r, f.u, f.dmg, o); color = RGBf(s.base...),
                  material = pb_wood(s.base), name = Symbol("plankbreak_plank", kp))
        push!(planks, m); push!(plots, m)
        wp = NG.asset_instances!(sc, wheel, [o + Point3f(0.05, 0, PB_R + r.h)]; rotation = [qw],
                                    markersize = [Vec3f(2PB_R, 2PB_R, 0.04f0 / 0.08f0)], name = Symbol("plankbreak_wheel", kp))
        push!(wheels, wp); push!(plots, wp)
    end
    PB[:plots] = plots; PB[:planks] = planks; PB[:wheels] = wheels; PB[:top] = top; PB[:qw] = qw
    PB[:shown] = fill(-1.0, length(PB_SPECS)); PB[:t0] = w.t
    PB[:scene] = sc
end

# the frame to show at time τ into the loop: the solve's steps in order, held at the break
function pb_frame(r, tau)
    nb = findfirst(f -> sum(f.dmg) > 0, r.frames)
    last = nb === nothing ? length(r.frames) : min(nb + 3, length(r.frames))
    fi = tau / PB_ROLL * (length(r.frames) - 1) + 1
    i = clamp(floor(Int, fi), 1, last)
    a = i < last ? Float64(fi - i) : 0.0
    i, a, last
end

function NG.step!(::PlankBreak, game, dt)
    game.stage === nothing && return
    (get(PB, :scene, nothing) === game.stage.scene) || pb_build!(game)
    w = game.world; tau = mod(w.t - PB[:t0], PB_ROLL + PB_HOLD)
    x0, y0 = PB_AT
    for (k, (s, r)) in enumerate(zip(PB_SPECS, PB[:runs]))
        i, a, last = pb_frame(r, tau)
        f0 = r.frames[i]; f1 = r.frames[min(i + 1, last)]
        f = (x = (1 - a) * f0.x + a * f1.x, u = (1 - a) .* f0.u .+ a .* f1.u, dmg = f0.dmg)
        o = Point3f(x0, y0 + s.dy, PB[:top])
        key = i + round(a; digits = 2)
        if PB[:shown][k] != key
            Makie.update!(PB[:planks][k]; arg1 = pb_mesh(r, f.u, f.dmg, o))
            PB[:shown][k] = key
            sum(f.dmg) > 0 && sum(r.frames[max(i - 1, 1)].dmg) == 0 &&
                NG.emit!(w, :plank_broke; wood = string(s.wood), mm = round(Int, 1000s.h), at = round(f.x; digits = 2))
        end
        # the wheel stands on the plank's top surface under it
        iw = clamp(round(Int, f.x / (r.L / r.nx)), 0, r.nx)
        n = r.nid(2, iw, r.nyl)
        z = r.X[n, 2] + f.u[2n]
        q = PB[:qw] * Makie.qrotation(Vec3f(0, 0, 1), Float32(-f.x / PB_R))
        Makie.update!(PB[:wheels][k]; arg1 = [o + Point3f(f.x, 0, z + PB_R)], rotation = [q])
    end
    return
end
register!(PlankBreak())
