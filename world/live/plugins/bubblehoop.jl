# s249: a soap-bubble hoop on an oak stake by the clothesline. The island's wind (Main.WIND, the gusts the kite and the
# washing feel) blows through the hoop's soap film; above ~1.5 m/s it bulges the film out into bubbles (the volume of
# air through the hoop, a few percent of it caught in film). Each bubble is a real thin shell: a 1 um water film
# (its weight is what makes it sink; the air inside is buoyant against the air outside), quadratic drag in the wind
# (Cd 0.47) with the air inside and half the displaced air (added mass) as its inertia. So big bubbles hang and
# sail, small ones dart, all of them sink at ~0.3 m/s in still air. A film drains and thins, so each lives an
# exponentially distributed time (mean 7 s); touching the grass pops it at once. Drawn as thin-film glass: Hikari's
# thin_film_thickness gives the real interference colours in the path tracer.
using GeometryBasics, Makie, LinearAlgebra
isdefined(Main, :BUBBLEHOOP) || Core.eval(Main, :(const BUBBLEHOOP = Dict{Symbol,Any}()))
const NG = NeverendingGame
const BH = Main.BUBBLEHOOP

struct BubbleHoop <: System end

const BH_AT = (-7.6f0, -3.3f0)     # beside the clothesline posts (-9.5..-5.5, -2)
const BH_H = 1.25f0                # hoop centre above the ground
const BH_A = 0.11f0                # hoop radius, m
const BH_N = 32                    # bubbles in the air at most
const BH_FILM = 1.0e-6             # film thickness, m (interference colours: 0.1-1 um)
const BH_CATCH = 0.004             # share of the air through the hoop that ends up inside bubbles

mutable struct Bub
    p::Vec3f; v::Vec3f; r::Float32; age::Float32; life::Float32; on::Bool; p0::Vec3f
end

function bh_torus(c::Point3f, R, a; n = 40, m = 10)
    pts = Point3f[]; fcs = GLTriangleFace[]
    for i in 0:n-1, j in 0:m-1
        u = 2pi * i / n; v = 2pi * j / m
        push!(pts, c + Point3f(0, (R + a * cos(v)) * cos(u), (R + a * cos(v)) * sin(u)) + Point3f(a * sin(v), 0, 0))
    end
    id(i, j) = mod(i, n) * m + mod(j, m) + 1
    for i in 0:n-1, j in 0:m-1
        push!(fcs, GLTriangleFace(id(i, j), id(i + 1, j), id(i + 1, j + 1)), GLTriangleFace(id(i, j), id(i + 1, j + 1), id(i, j + 1)))
    end
    GeometryBasics.normal_mesh(GeometryBasics.Mesh(pts, fcs))
end

function bh_build!(game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "bubblehoop_") && delete!(sc, p)
    end
    g = NG.ground(w.island, BH_AT)[3]
    c = Point3f(BH_AT[1], BH_AT[2], g + BH_H)
    stake = GeometryBasics.normal_mesh(Rect3f(Point3f(c[1] - 0.02, c[2] - 0.02, g - 0.2), Vec3f(0.04, 0.04, BH_H - BH_A + 0.2)))
    p1 = mesh!(sc, stake; color = RGBf(0.50, 0.36, 0.22), material = NG.Hikari.Principled(base_color = (0.50, 0.36, 0.22), roughness = 0.7),
               name = :bubblehoop_stake)
    p2 = mesh!(sc, bh_torus(c, BH_A, 0.008f0); color = RGBf(0.80, 0.15, 0.55),
               material = NG.Hikari.Principled(base_color = (0.80, 0.15, 0.55), roughness = 0.3, coat_weight = 0.6), name = :bubblehoop_ring)
    p3 = meshscatter!(sc, fill(Point3f(0, 0, -100), BH_N); marker = Sphere(Point3f(0), 1f0), markersize = fill(0f0, BH_N),
                      color = RGBAf(0.85, 0.92, 1.0, 0.18), transparency = true,
                      material = NG.Hikari.Principled(base_color = (1, 1, 1), transmission_weight = 1, roughness = 0, ior = 1.33,
                                                      thin_wall = true, thin_film_thickness = 450, thin_film_ior = 1.33),
                      name = :bubblehoop_bubbles)
    BH[:c] = c; BH[:g] = g; BH[:bubs] = [Bub(Vec3f(0), Vec3f(0), 0f0, 0f0, 0f0, false, Vec3f(0)) for _ in 1:BH_N]
    BH[:acc] = 0.0; BH[:plot] = p3; BH[:plots] = Any[p1, p2, p3]; BH[:scene] = sc; BH[:mod] = @__MODULE__
    BH[:blown] = 0; BH[:popped] = 0
end

"One bubble's step: film weight down, quadratic drag toward the wind, implicit in the drag (stiff for small bubbles)."
function bh_move!(b::Bub, wind::Vec3f, dt::Float32)
    r = b.r
    mf = 4f0 * Float32(pi) * r^2 * Float32(BH_FILM) * 1000f0           # the water film
    vol = 4f0 / 3f0 * Float32(pi) * r^3
    m = mf + 1.5f0 * 1.2f0 * vol                                      # + the air inside + half the displaced air
    k = 0.5f0 * 1.2f0 * 0.47f0 * Float32(pi) * r^2
    u = wind - b.v; ku = k * norm(u)
    b.v = (m * b.v + dt * (ku * wind - Vec3f(0, 0, mf * 9.81f0))) / (m + dt * ku)
    b.p += dt * b.v
    b.age += dt
end

"The creature whose body the bubble touches (its footprint radius, from its feet to its height), or nothing."
function bh_toucher(w, b::Bub)
    for c in w.creatures
        sp = NG.species_of(c)
        rr = NG.body_radius(sp) + b.r
        dx = b.p[1] - c.pos[1]; dy = b.p[2] - c.pos[2]
        dx * dx + dy * dy < rr * rr || continue
        c.pos[3] - b.r < b.p[3] < c.pos[3] + 2.2f0 * NG.body_radius(sp) + b.r && return c.name
    end
    return nothing
end

function NG.step!(::BubbleHoop, game, dt)
    game.stage === nothing && return
    (get(BH, :scene, nothing) === game.stage.scene && get(BH, :mod, nothing) === @__MODULE__) || bh_build!(game)
    isdefined(Main, :WIND) && haskey(Main.WIND, :now) || return
    w = game.world; dt = Float32(min(dt, 1 / 20))
    d, _ = Base.invokelatest(Main.WIND[:now], w.t)
    dir = Vec3f(Float32(d[1]), Float32(d[2]), 0f0); dir /= max(norm(dir), 1f-6)
    U, _ = Base.invokelatest(Main.WIND[:ms], w.t, Float64(BH_H); x = Float64(BH_AT[1]), y = Float64(BH_AT[2]))
    c = BH[:c]::Point3f; bubs = BH[:bubs]::Vector{Bub}
    # the film bulges and breaks off when the wind through the hoop is strong enough to stretch it past a hemisphere
    if U > 1.5
        BH[:acc] += BH_CATCH * U * pi * BH_A^2 * dt
        r = Float32(BH_A * (0.35 + 0.65 * rand(w.rng)))
        if BH[:acc] >= 4 / 3 * pi * r^3
            k = findfirst(b -> !b.on, bubs)
            if k !== nothing
                BH[:acc] -= 4 / 3 * pi * r^3
                p = Vec3f(c...) + dir * (r + 0.02f0)
                b = bubs[k]; b.p = p; b.p0 = p; b.v = 0.5f0 * Float32(U) * dir; b.r = r; b.age = 0f0
                b.life = Float32(-7 * log(1 - rand(w.rng))); b.on = true
                BH[:blown] += 1
            end
        end
    end
    pos = Vector{Point3f}(undef, BH_N); siz = Vector{Float32}(undef, BH_N)
    for (i, b) in enumerate(bubs)
        if b.on
            Ub, _ = Base.invokelatest(Main.WIND[:ms], w.t, Float64(max(b.p[3] - BH[:g], 0.3)); x = Float64(b.p[1]), y = Float64(b.p[2]))
            bh_move!(b, Float32(Ub) * dir, dt)
            gz = NG.ground(w.island, (b.p[1], b.p[2]))[3]
            # s249: a creature's body is a wall of feathers or fur to a film 1 um thick: touching one bursts it
            hit = bh_toucher(w, b)
            if b.p[3] - b.r < gz || b.age > b.life || hit !== nothing
                b.on = false; BH[:popped] += 1
                NG.emit!(w, :bubble_popped; on = hit !== nothing ? hit : b.p[3] - b.r < gz ? "grass" : "air",
                         flew = round(Float64(norm(b.p - b.p0)); digits = 1), r_cm = round(Float64(100b.r); digits = 1))
            end
        end
        pos[i] = b.on ? Point3f(b.p...) : Point3f(0, 0, -100); siz[i] = b.on ? b.r : 0f0
    end
    Makie.update!(BH[:plot]; arg1 = pos, markersize = siz)
    bh_chase!(w, bubs)
    nothing
end

"""
s249 (#1014): friends with nothing better to do chase a low bubble drifting near them: run to where it will be in a
moment (its own velocity, not a script) and hop there; whether they burst it is up to the bubble's flight and their
body (bh_toucher). Checked twice a second.
"""
function bh_chase!(w, bubs::Vector{Bub})
    w.t - get(BH, :chase_t, -Inf) < 0.5 && return
    BH[:chase_t] = w.t
    for c in w.creatures
        c.name == "Lumi" && continue
        c.controlled && continue
        c.goal.kind in (:wander, :idle, :bubble) || continue
        best = nothing; bd = 8f0
        for b in bubs
            b.on || continue
            gz = NG.ground(w.island, (b.p[1], b.p[2]))[3]
            b.p[3] - gz < 1.6f0 || continue                       # one they can reach with a hop
            d = hypot(b.p[1] - c.pos[1], b.p[2] - c.pos[2])
            d < bd && (bd = d; best = b)
        end
        best === nothing && (c.goal.kind === :bubble && (c.goal = NG.Goal(:wander, c.pos, :idle, 1.0, 0.0, false, 0, false)); continue)
        ahead = best.p + 0.8f0 * best.v                               # where it drifts to while they run
        c.goal = NG.Goal(:bubble, NG.ground(w.island, (ahead[1], ahead[2])), :jump, 0.6, 0.0, false, 0, true)
    end
end

NG.stop!(::BubbleHoop, game) = (for p in get(BH, :plots, Any[]); p.parent === nothing || delete!(p.parent, p); end; delete!(BH, :scene); nothing)

register!(BubbleHoop())
