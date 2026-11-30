# s222 (project planks): the plank stack beside the hollow. Every board has its own knots, grown at random
# (physics/planktone.jl grow_knots: Poisson count, lognormal size), and its grain flows round them by the
# flow-grain analogy. The face texture is drawn from that same field: the grain lines are streamlines of
# potential flow round each knot (stream function psi = z (1 - a^2 / r^2) summed), the knot itself a dark
# disc of end grain with its own rings. The tap sound and the strength come from the same knots (board_tone).
using GeometryBasics, Makie, Random
isdefined(Main, :PLANKSTACK) || Core.eval(Main, :(const PLANKSTACK = Dict{Symbol,Any}()))
const NG = NeverendingGame
const PS = Main.PLANKSTACK
isdefined(@__MODULE__, :board_tone) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "planktone.jl"))

struct PlankStack <: System end
NG.register_action!(:tap)   # also in species.jl; a running game revised to it never ran that line

const PS_AT = (5.4f0, -16.75f0)     # west end of the stack, just south of the hollow's planks
const PS_LEG = 0.32f0               # trestle height: off the shells, at Lumi's wing height
const PS_L = 1.2f0; const PS_B = 0.12f0; const PS_H = 0.008f0
# the two boards of the post: A clear, B with a 40 mm knot at mid-span (the s222 tap result); C, D grown at random
const PS_BOARDS = [(knots = NamedTuple[], base = (0.80, 0.62, 0.40)),
                   (knots = [(x = 0.6, z = 0.06, r = 0.02)], base = (0.80, 0.62, 0.40)),
                   (knots = grow_knots(Random.MersenneTwister(222)), base = (0.78, 0.60, 0.38))]

"Face texture (along x, across z) from the grain field: streamlines round the knots, end-grain rings inside."
function ps_texture(knots, base; nx = 1200, nz = 120, seed = 1)
    rng = Random.MersenneTwister(seed); ph = 2pi * rand(rng)
    img = Matrix{RGBf}(undef, nx, nz)
    c0 = RGBf(base...); dark = RGBf((base .* 0.55)...); knotc = RGBf((base .* (0.42, 0.36, 0.30))...)
    for i in 1:nx, j in 1:nz
        x = (i - 0.5) * PS_L / nx; z = (j - 0.5) * PS_B / nz
        psi = z; inside = false; rr = 0.0
        for k in knots
            dx = x - k.x; dz = z - k.z; r2 = dx^2 + dz^2
            r2 < k.r^2 && (inside = true; rr = sqrt(r2) / k.r)
            psi -= (z - k.z) * k.r^2 / max(r2, k.r^2)
        end
        if inside
            # end grain of the branch: its own tight rings, a reddish heart, a dark rim where the bark was grown in
            t = 0.5 + 0.5 * sin(55rr + ph)
            heart = (0.62 + 0.25 * rr) .* (1.25, 1.0, 0.85) .* (knotc.r, knotc.g, knotc.b) ./ 0.75
            col = (1 - 0.3t) .* heart
            rr > 0.86 && (col = col .* 0.55)
            img[i, j] = RGBf(clamp.(col, 0, 1)...)
        else
            # growth rings seen on a flat-sawn face: bands of psi, slightly wavy along the board
            # each growth ring: wide pale earlywood, then a narrow dark latewood band with a soft inner edge;
            # ring widths wander (a slow wave along the board and a faster one), never a ruled pattern
            q = psi / 0.0048 + 0.7sin(2pi * x / 0.41 + ph) + 0.25sin(2pi * x / 0.13 + 2ph) + 0.15sin(2pi * z / 0.05 + ph)
            fr = q - floor(q)
            t = fr < 0.62 ? 0.08 * fr / 0.62 : (fr < 0.80 ? 0.08 + 0.92 * ((fr - 0.62) / 0.18)^2 : 1.0 - 0.6 * (fr - 0.80) / 0.20)
            t *= 0.75 + 0.25 * sin(2pi * floor(q) * 0.618)^2   # some rings darker than others
            img[i, j] = RGBf((c0.r * (1 - t) + dark.r * t), (c0.g * (1 - t) + dark.g * t), (c0.b * (1 - t) + dark.b * t))
        end
    end
    img
end

function ps_board_mesh(o::Point3f, rot)
    # a box: the top face carries the uv (x along 0..1, z across 0..1); the other faces sample its edges
    L, B, H = PS_L, PS_B, PS_H
    R(p) = o + Point3f(rot * Vec3f(p))
    c = [Vec3f(x, y, z) for z in (0f0, H) for y in (0f0, B) for x in (0f0, L)]
    pts = Point3f[]; uv = Vec2f[]; fcs = GLTriangleFace[]
    function quad(a, b, cc, d, ua, ub, uc, ud)
        n0 = length(pts); append!(pts, R.((c[a], c[b], c[cc], c[d]))); append!(uv, (ua, ub, uc, ud))
        push!(fcs, GLTriangleFace(n0 + 1, n0 + 2, n0 + 3)); push!(fcs, GLTriangleFace(n0 + 1, n0 + 3, n0 + 4))
    end
    U(x, y) = Vec2f(x, y)
    quad(5, 6, 8, 7, U(0, 0), U(1, 0), U(1, 1), U(0, 1))      # top
    quad(1, 3, 4, 2, U(0, 0), U(0, 1), U(1, 1), U(1, 0))      # bottom
    quad(1, 2, 6, 5, U(0, 0), U(1, 0), U(1, 0.02), U(0, 0.02))  # south edge
    quad(3, 7, 8, 4, U(0, 1), U(0, 0.98), U(1, 0.98), U(1, 1))  # north edge
    quad(1, 5, 7, 3, U(0, 0), U(0.002, 0), U(0.002, 1), U(0, 1))
    quad(2, 4, 8, 6, U(1, 0), U(1, 1), U(0.998, 1), U(0.998, 0))
    # normal_mesh drops the uv (s222: the boards came out untextured): normals per face, uv kept
    GeometryBasics.Mesh(pts, fcs; normal = GeometryBasics.normals(pts, fcs), uv = uv)
end

function ps_build!(game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "plankstack_") && delete!(sc, p)
    end
    gz(x, y) = NG.ground(w.island, (Float32(x), Float32(y)))[3]
    x0, y0 = PS_AT
    # two trestles across the boards (oak beams), the boards resting on them at 0.15 and 1.05 m
    g = max(gz(x0 + 0.15f0, y0), gz(x0 + 1.05f0, y0), gz(x0 + 0.15f0, y0 + 0.5f0), gz(x0 + 1.05f0, y0 + 0.5f0))
    plots = Any[]
    for (kb, xb) in enumerate((0.15f0, 1.05f0))
        bm = Rect3f(Vec3f(x0 + xb - 0.02f0, y0 - 0.06f0, g - 0.02f0), Vec3f(0.05f0, 0.55f0, PS_LEG + 0.02f0))
        push!(plots, mesh!(sc, GeometryBasics.normal_mesh(bm); color = RGBf(0.42, 0.30, 0.18),
                           material = NG.Hikari.Principled(base_color = RGBf(0.42, 0.30, 0.18), roughness = 0.8),
                           name = Symbol("plankstack_batten", kb)))
    end
    for (k, bd) in enumerate(PS_BOARDS)
        o = Point3f(x0, y0 + 0.16f0 * (k - 1), g + PS_LEG)
        # s223: a mesh texture's FIRST matrix index runs along v (across), the second along u: the (x, z)
        # image went on crosswise (1.2 m of grain squeezed into 12 cm -> speckle). Transpose it.
        img = permutedims(ps_texture(bd.knots, bd.base; seed = k))
        m = mesh!(sc, ps_board_mesh(o, Makie.qrotation(Vec3f(0, 0, 1), 0f0)); color = img,
                  material = NG.Hikari.Principled(roughness = 0.7, coat_weight = 0.05, coat_roughness = 0.5),
                  name = Symbol("plankstack_board", k))
        push!(plots, m)
    end
    PS[:plots] = plots; PS[:top] = g + PS_LEG + PS_H; PS[:scene] = sc
end

function NG.step!(::PlankStack, game, dt)
    game.stage === nothing && return
    (get(PS, :scene, nothing) === game.stage.scene) || ps_build!(game)
    # Lumi at the stack, tapping a board (set PS[:tap_until] = t + seconds, PS[:tap_x] = x along the board)
    w = game.world
    if get(PS, :tap_until, -Inf) > w.t
        i = findfirst(c -> c.name == "Lumi", w.creatures)
        if i !== nothing
            c = w.creatures[i]; x0, y0 = PS_AT
            c.pos = NG.ground(w.island, (x0 + Float32(get(PS, :tap_x, 0.6)), y0 + get(PS, :tap_dy, -0.55f0)))
            c.yaw = get(PS, :tap_yaw, Float32(pi / 2))
            c.goal = NG.Goal(:tap, c.pos, :tap, 1.0, w.t + 1.0, true, 0, false); c.action = :tap
        end
    end
    return nothing
end

register!(PlankStack())
