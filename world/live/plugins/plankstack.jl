# s183 (project planks): the stack the plank road is laid from. Oak planks the size of the ones PrintSim drops on the
# sand (0.60 x 0.12 x 0.02 m, physics/plankdrop.jl), stacked the way sawn timber is air-dried: two bearers on the ground,
# then layers of planks with thin crosswise stickers between them so the air gets through. It stands beside the cart
# road, north of its boards; the planks the player will carry and drop come from here.
using GeometryBasics, Makie
isdefined(Main, :PLANKSTACK) || Core.eval(Main, :(const PLANKSTACK = Dict{Symbol,Any}()))
const NG = NeverendingGame
const PK = Main.PLANKSTACK
isdefined(@__MODULE__, :mo_wood) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "motorlook.jl"))

struct PlankStackSys <: System end

const PK_AT = (3.05f0, -14.28f0)      # the stack's centre: 0.28 m north of the road's north boards (cartcord.jl CK_Y
                                      # +- 0.16), west of the stone bench on logs (at 3.55 its east end ran into it)
const PK_L, PK_W, PK_T = 0.60f0, 0.12f0, 0.02f0
const PK_LAYERS = 4                   # planks per layer: 3, 15 mm apart
const PK_STICK = 0.012f0              # sticker thickness

pk_box(c, s) = GeometryBasics.normal_mesh(Rect3f(Point3f(c .- s ./ 2), Vec3f(s...)))

function pk_merge(ms)
    pts = Point3f[]; fcs = GLTriangleFace[]
    for m in ms
        o = length(pts); append!(pts, coordinates(m))
        append!(fcs, [GLTriangleFace(f[1] + o, f[2] + o, f[3] + o) for f in faces(m)])
    end
    GeometryBasics.normal_mesh(GeometryBasics.Mesh(pts, fcs))
end

function pk_build!(game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "plankstack_") && delete!(sc, p)
    end
    gz(x, y) = NG.ground(w.island, (Float32(x), Float32(y)))[3]
    x0, y0 = PK_AT
    # bearers: 7 x 7 cm oak across the planks, each standing on the ground under its own middle
    bx = (x0 - 0.20f0, x0 + 0.20f0)
    top = maximum(gz(b, y0) for b in bx) + 0.07f0
    # each bearer from 2 cm down in the ground up to the common top (the sand is not level under both)
    bearers = [(lo = gz(b, y0) - 0.02f0; pk_box((b, y0, (top + lo) / 2), (0.07f0, 0.50f0, top - lo))) for b in bx]
    planks = typeof(first(bearers))[]; stickers = typeof(first(bearers))[]
    z = top
    for layer in 1:PK_LAYERS
        for (k, dy) in enumerate((-0.135f0, 0.0f0, 0.135f0))
            # sawn boards never sit perfectly in line: a few mm of a deterministic offset per board
            ox = 0.006f0 * Float32(sin(7.3 * layer + 2.1 * k)); oy = 0.004f0 * Float32(cos(5.1 * layer + 3.7 * k))
            push!(planks, pk_box((x0 + ox, y0 + dy + oy, z + PK_T / 2), (PK_L, PK_W, PK_T)))
        end
        z += PK_T
        layer == PK_LAYERS && break
        for b in bx                    # stickers right over the bearers, so the load goes straight down
            push!(stickers, pk_box((b, y0, z + PK_STICK / 2), (0.025f0, 0.44f0, PK_STICK)))
        end
        z += PK_STICK
    end
    mesh!(sc, pk_merge(bearers); color = RGBf(0.42, 0.30, 0.19), material = mo_wood(base = (0.42, 0.30, 0.19)), name = :plankstack_bearers)
    mesh!(sc, pk_merge(planks); color = RGBf(0.60, 0.44, 0.28), material = mo_wood(base = (0.60, 0.44, 0.28)), name = :plankstack_planks)
    mesh!(sc, pk_merge(stickers); color = RGBf(0.70, 0.60, 0.45), material = mo_wood(base = (0.70, 0.60, 0.45)), name = :plankstack_stickers)
    PK[:built] = sc
    NG.emit!(w, :plank_stack_stood; planks = 3PK_LAYERS, metres = round(3PK_LAYERS * PK_L; digits = 2))
    return nothing
end

function NG.step!(::PlankStackSys, game, dt)
    game.stage === nothing && return
    get(PK, :built, nothing) === game.stage.scene || pk_build!(game)
    return nothing
end

function NG.stop!(::PlankStackSys, game)
    game.stage === nothing && return
    for p in copy(game.stage.scene.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "plankstack_") && delete!(game.stage.scene, p)
    end
    delete!(PK, :built)
end

register!(PlankStackSys())
