# s220: a stone hanging on a cord from an oak frame on the sand east of the drum rail. A spherical pendulum (Verlet with
# the cord as a length constraint, gravity, quadratic air drag on a 9 cm stone): whoever walks into it shoves it by
# their own speed, and it swings, circles and slowly settles. Nothing is timed; it only moves when bumped.
using GeometryBasics, Makie, LinearAlgebra
isdefined(Main, :BUMPSTONE) || Core.eval(Main, :(const BUMPSTONE = Dict{Symbol,Any}()))
const BS = Main.BUMPSTONE
const BS_NG = NeverendingGame
const BS_SPOT = (9.6f0, -15.2f0)
const BS_L = 0.9; const BS_R = 0.045; const BS_M = 2600 * 4 / 3 * pi * 0.045^3   # granite ball, ~1 kg
const BS_TOP = 1.25

struct BumpStone <: System end

function bs_ensure!(game)
    haskey(BS, :plots) && get(BS, :scene, nothing) === game.stage.scene && return
    sc = game.stage.scene
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "bumpstone_") && delete!(sc, p)
    end
    g = BS_NG.ground(game.world.island, BS_SPOT)
    oak = (0.42, 0.28, 0.16); n = Ref(0)
    nm() = (n[] += 1; Symbol("bumpstone_", n[]))
    plots = Any[]
    for sx in (-1, 1)
        post = GeometryBasics.normal_mesh(Cylinder(Point3f(g[1] + sx * 0.45f0, g[2], g[3] - 0.1f0), Point3f(g[1] + sx * 0.45f0, g[2], g[3] + Float32(BS_TOP) + 0.03f0), 0.035f0))
        push!(plots, mesh!(sc, post; color = RGBf(oak...), name = nm(), material = BS_NG.Hikari.Diffuse(color = oak, roughness = 0.8f0)))
    end
    beam = GeometryBasics.normal_mesh(Cylinder(Point3f(g[1] - 0.5f0, g[2], g[3] + Float32(BS_TOP)), Point3f(g[1] + 0.5f0, g[2], g[3] + Float32(BS_TOP)), 0.03f0))
    push!(plots, mesh!(sc, beam; color = RGBf(oak...), name = nm(), material = BS_NG.Hikari.Diffuse(color = oak, roughness = 0.8f0)))
    pivot = Point3f(g[1], g[2], g[3] + Float32(BS_TOP) - 0.03f0)
    stone = mesh!(sc, GeometryBasics.normal_mesh(Tesselation(Sphere(Point3f(0), Float32(BS_R)), 24)); color = RGBf(0.45, 0.43, 0.4), name = nm(),
                  material = BS_NG.Hikari.Diffuse(color = (0.45, 0.43, 0.4), roughness = 0.6f0))
    cord = Observable([pivot, pivot - Point3f(0, 0, BS_L)])
    push!(plots, lines!(sc, cord; color = RGBf(0.55, 0.45, 0.3), linewidth = 2, name = nm()))
    push!(plots, stone)
    BS[:plots] = plots; BS[:scene] = sc; BS[:stone] = stone; BS[:cord] = cord; BS[:pivot] = Vec3(Float64.(pivot)...)
    p = BS[:pivot] - Vec3(0, 0, BS_L)
    BS[:p] = p; BS[:pold] = p; BS[:hit] = Dict{Int,Vec3{Float64}}()
    return
end

# s221: in two games nobody ever walked into the stone (0 :stone_bumped): it stood off every path. Now, every 40 s or
# so, the nearest awake friend within 20 m who is only wandering or idling gets curious and trots THROUGH the spot the
# stone hangs (its target is 0.8 m past it, on the line from where it stands), so the shove is the walk's own speed.
function bs_curious!(w)
    # keep the trip on course: another wish may take the walker over; ask again at most every 2 s, 3 times, 30 s
    cu = get(BS, :cur, nothing)
    if cu !== nothing
        c = findfirst(x -> x.id == cu.id, w.creatures)
        if c === nothing || w.t > cu.t0 + 30 || cu.n >= 3 || w.creatures[c].goal.arrived
            delete!(BS, :cur)
        elseif w.creatures[c].goal.kind != :play && w.t > cu.last + 2
            w.creatures[c].goal = BS_NG.Goal(:play, cu.target, :idle, 2.0, 0.0, false, 0, false)
            BS[:cur] = (; cu..., n = cu.n + 1, last = w.t)
        end
    end
    w.t < get(BS, :next_curious, 0.0) && return
    BS[:next_curious] = w.t + 40.0
    s = Point2f(BS[:p][1], BS[:p][2])
    best = nothing; bd = 20f0
    for c in w.creatures
        (c.controlled || c.species == :Lumi || c.action in (:sleep, :lie_down)) && continue
        c.goal.kind in (:wander, :idle) || continue
        d = hypot(c.pos[1] - s[1], c.pos[2] - s[2])
        d > 1.5f0 && d < bd && (best = c; bd = d)
    end
    best === nothing && return
    dir = (s - Point2f(best.pos[1], best.pos[2])) / bd
    t2 = s + 0.8f0 * dir
    tg = BS_NG.ground(w.island, (t2[1], t2[2]))
    best.goal = BS_NG.Goal(:play, tg, :idle, 2.0, 0.0, false, 0, false)
    BS[:cur] = (id = best.id, target = tg, t0 = w.t, last = w.t, n = 0)
    BS_NG.emit!(w, :stone_curious; by = best.name)
end

function BS_NG.step!(::BumpStone, game, dt)
    game.stage === nothing && return
    bs_ensure!(game)
    w = game.world; h = min(Float64(dt), 1 / 20) / 8
    bs_curious!(w)
    p = BS[:p]::Vec3{Float64}; po = BS[:pold]::Vec3{Float64}; pv = BS[:pivot]::Vec3{Float64}
    # bumps: a creature whose body reaches the stone shoves it with its own walking speed (momentum shared by mass)
    for c in w.creatures
        q = Vec3(Float64(c.pos[1]), Float64(c.pos[2]), Float64(c.pos[3]) + 0.25)
        d = p - q; dist = hypot(d[1], d[2])
        if dist < 0.28 && abs(d[3]) < 0.45
            last = get(BS[:hit], c.id, Vec3(q...))
            v = (q - last) / max(Float64(dt), 1e-3); v = Vec3(v[1], v[2], 0.0)
            push = dot(v, Vec3(d[1], d[2], 0) / max(dist, 1e-6))
            if push > 0.05
                po = po - Vec3(d[1], d[2], 0) / max(dist, 1e-6) * min(push, 2.0) * 0.5 * h   # Δv = half the walker's speed (Verlet: shift by Δv·h)
                get(BS, :said, -1e9) < w.t - 6 && (BS[:said] = w.t; BS_NG.emit!(w, :stone_bumped; by = c.name, speed = round(push; digits = 2)))
            end
        end
        BS[:hit][c.id] = q
    end
    for _ in 1:8
        v = (p - po) / h
        a = Vec3(0, 0, -9.81) - 0.5 * 1.2 * 0.47 * pi * BS_R^2 * norm(v) * v / BS_M
        pn = p + (p - po) * 0.9999 + a * h^2
        r = pn - pv; pn = pv + r / norm(r) * BS_L          # the cord holds the stone at its length
        po = p; p = pn
    end
    BS[:p] = p; BS[:pold] = po
    Makie.translate!(BS[:stone], Vec3f(p...))
    BS[:cord][] = [Point3f(pv...), Point3f(p...)]
    return
end
register!(BumpStone())
