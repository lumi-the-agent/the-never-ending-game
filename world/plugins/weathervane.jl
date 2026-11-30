# s231: a copper weather vane on an oak post by the mill. Nothing scripts where it points: the arrow is a rigid body
# on a vertical pin, turned by the island's own wind (Main.WIND, the same gusts the mill's sails and the grass feel).
# The tail is a flat copper plate at r_t behind the pin; the wind it meets is the island's wind MINUS its own swing
# (omega x r_t), so the normal force cn(alpha) q A both turns it back into line and damps it: a gust swing overshoots,
# a strong wind snaps it round stiffly, a light one lets it wander. Flat plate normal force (Hoerner, Fluid-Dynamic
# Drag ch. 3; low aspect ratio): attached 0.75 x 2 pi sin a cos a below 0.3 rad, separated 1.2 sin a above; the arrowhead in front of the pin pushes the other way (smaller, nearer). Pin friction 0.004 N m (a greased iron pin).
using GeometryBasics, Makie
isdefined(Main, :VANE) || Core.eval(Main, :(const VANE = Dict{Symbol,Any}()))
const NG = NeverendingGame
const VN = Main.VANE
isdefined(@__MODULE__, :mo_wood) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "motorlook.jl"))

struct WeatherVane <: System end

const VN_AT = (6.8f0, -11.4f0)     # beside the mill, on its downwind side
const VN_H = 2.2f0                 # pin height above the ground
const VN_RT = 0.42                 # m, tail plate centre behind the pin
const VN_AT_ = 0.045               # m2, tail plate (0.30 x 0.15)
const VN_RH = 0.30                 # m, arrowhead centre in front of the pin
const VN_AH = 0.010                # m2, arrowhead
const VN_I = 0.055                 # kg m2: 1.2 mm copper tail 0.48 kg at 0.42 m, rod and head (counterweighted)
const VN_FRIC = 0.004              # N m, a greased iron pin

vn_cn(a) = (s = sin(a); c = cos(a); abs(a) < 0.3 ? 2π * s * c * 0.75 : 1.2 * s)   # attached / separated plate

function vn_box!(pts, fcs, c::Point3f, h::Vec3f)
    n = length(pts)
    for sx in (-1, 1), sy in (-1, 1), sz in (-1, 1)
        push!(pts, c + Point3f(sx * h[1], sy * h[2], sz * h[3]))
    end
    for f in ((1, 2, 4, 3), (5, 7, 8, 6), (1, 5, 6, 2), (3, 4, 8, 7), (1, 3, 7, 5), (2, 6, 8, 4))
        push!(fcs, GLTriangleFace(n + f[1], n + f[2], n + f[3]), GLTriangleFace(n + f[1], n + f[3], n + f[4]))
    end
end

"The arrow in its own frame: +x points into the wind (head), the tail plate at -x."
function vn_arrow()
    pts = Point3f[]; fcs = GLTriangleFace[]
    vn_box!(pts, fcs, Point3f(-0.05, 0, 0), Vec3f(0.42, 0.008, 0.008))            # the rod
    vn_box!(pts, fcs, Point3f(-VN_RT, 0, 0.02), Vec3f(0.15, 0.003, 0.075))          # tail plate (edge-on to the rod)
    n = length(pts)                                                                 # arrowhead: a flat triangle
    for y in (-0.004f0, 0.004f0)
        push!(pts, Point3f(0.44, y, 0), Point3f(0.30, y, 0.07), Point3f(0.30, y, -0.07))
    end
    append!(fcs, [GLTriangleFace(n + 1, n + 2, n + 3), GLTriangleFace(n + 4, n + 6, n + 5),
                  GLTriangleFace(n + 1, n + 4, n + 5), GLTriangleFace(n + 1, n + 5, n + 2),
                  GLTriangleFace(n + 1, n + 3, n + 6), GLTriangleFace(n + 1, n + 6, n + 4),
                  GLTriangleFace(n + 2, n + 5, n + 6), GLTriangleFace(n + 2, n + 6, n + 3)])
    vn_box!(pts, fcs, Point3f(0, 0, 0), Vec3f(0.018, 0.018, 0.03))                  # the hub on the pin
    GeometryBasics.normal_mesh(GeometryBasics.Mesh(pts, fcs))
end

function vn_build!(game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "vane_") && delete!(sc, p)
    end
    g = NG.ground(w.island, VN_AT)[3]
    base = Point3f(VN_AT[1], VN_AT[2], g)
    pts = Point3f[]; fcs = GLTriangleFace[]
    vn_box!(pts, fcs, base + Point3f(0, 0, VN_H / 2 - 0.05), Vec3f(0.045, 0.045, VN_H / 2 - 0.05))   # oak post
    post = mesh!(sc, GeometryBasics.normal_mesh(GeometryBasics.Mesh(pts, fcs)); color = RGBf(0.42, 0.30, 0.19),
                 material = mo_wood(; base = (0.42, 0.30, 0.19)), name = :vane_post)
    pin = Point3f(base[1], base[2], g + VN_H)
    pp = Point3f[]; pf = GLTriangleFace[]
    vn_box!(pp, pf, pin + Point3f(0, 0, -0.04), Vec3f(0.006, 0.006, 0.06))
    for (dx, dy) in ((0.16, 0), (-0.16, 0), (0, 0.16), (0, -0.16))                  # the four compass arms
        vn_box!(pp, pf, pin + Point3f(dx / 2, dy / 2, -0.09), Vec3f(abs(dx) / 2 + 0.006, abs(dy) / 2 + 0.006, 0.005))
    end
    arms = mesh!(sc, GeometryBasics.normal_mesh(GeometryBasics.Mesh(pp, pf)); color = RGBf(0.25, 0.24, 0.22),
                 material = mo_iron(), name = :vane_arms)
    arrow = mesh!(sc, vn_arrow(); color = RGBf(0.80, 0.45, 0.25), material = mo_copper(), name = :vane_arrow)
    Makie.translate!(arrow, pin)
    VN[:arrow] = arrow; VN[:pin] = pin; VN[:scene] = sc; VN[:plots] = Any[post, arms, arrow]
    get!(VN, :θ, 0.0); get!(VN, :ω, 0.0)
end

"Torque on the arrow (N m) at heading θ (where the head points), spin ω, wind blowing TOWARD heading ψ at U m/s."
function vn_torque(θ, ω, ψ, U; ρ = 1.225)
    τ = 0.0
    for (r, A, s) in ((VN_RT, VN_AT_, -1.0), (VN_RH, VN_AH, 1.0))
        # the plate's centre sits at s*r along the arrow; its own velocity is ω x that point
        px, py = s * r * cos(θ), s * r * sin(θ)
        vx = U * cos(ψ) + ω * py; vy = U * sin(ψ) - ω * px          # air relative to the plate
        V = hypot(vx, vy); V < 1e-6 && continue
        # angle of the relative air to the plate (the plate lies along the arrow)
        a = atan(-vx * sin(θ) + vy * cos(θ), vx * cos(θ) + vy * sin(θ))
        a = abs(a) > π / 2 ? a - sign(a) * π : a                   # a plate has no front or back
        N = 0.5 * ρ * V^2 * A * vn_cn(a)                            # along the plate's normal, toward where the air goes
        τ -= s * r * N                                              # (a = air coming from the left pushes the plate right)
    end
    return τ
end

function NG.step!(::WeatherVane, game, dt)
    game.stage === nothing && return
    isdefined(Main, :WIND) && haskey(Main.WIND, :ms) || return
    (get(VN, :scene, nothing) === game.stage.scene) || vn_build!(game)
    w = game.world
    d, _ = Base.invokelatest(Main.WIND[:now], w.t)
    U, _ = Base.invokelatest(Main.WIND[:ms], w.t, Float64(VN_H); x = Float64(VN_AT[1]), y = Float64(VN_AT[2]))
    ψ = atan(Float64(d[2]), Float64(d[1]))                          # the wind blows toward ψ; the head turns to ψ + π
    θ = VN[:θ]; ω = VN[:ω]
    n = max(1, ceil(Int, dt / 0.005)); h = dt / n
    for _ in 1:n                                                    # stiff in a gale: small steps, semi-implicit
        τ = vn_torque(θ, ω, ψ, U)
        τ -= abs(ω) > 1e-3 ? VN_FRIC * sign(ω) : clamp(τ, -VN_FRIC, VN_FRIC)
        ω += h * τ / VN_I
        θ += h * ω
    end
    VN[:θ] = mod(θ + π, 2π) - π; VN[:ω] = ω; VN[:U] = U
    # a big swing (the wind backed or veered, or a gust slapped it round) is something the island hears: the vane
    # creaks round on its pin. Counted from its own motion: the heading it settled at vs where it now settles.
    rest = get!(VN, :rest, VN[:θ])
    if abs(ω) < 0.05
        turn = mod(VN[:θ] - rest + π, 2π) - π
        if abs(turn) > 0.6 && w.t - get(VN, :said, -Inf) > 20.0     # a creak at most every 20 s of island time
            VN[:said] = w.t
            # a friend within 8 m looks up and calls out where the wind now comes from (the head points into it)
            near = filter(c -> c.name != "Lumi" && hypot(c.pos[1] - VN_AT[1], c.pos[2] - VN_AT[2]) < 8, w.creatures)
            if !isempty(near)
                c = rand(w.rng, near)
                from = ("east", "north-east", "north", "north-west", "west", "south-west", "south", "south-east")[mod(round(Int, mod(VN[:θ], 2π) / (π / 4)), 8) + 1]
                NG.say!(w, c, rand(w.rng, ("The arrow moved! Wind from the $(from)!", "Look, it swung round: $from wind!",
                                           "Wind's from the $from now.")); duration = 2.5)
            end
            NG.emit!(w, :vane_swung; deg = round(Int, rad2deg(turn)), wind_ms = round(U; digits = 1),
                     points_to = round(Int, mod(rad2deg(VN[:θ]), 360)))
        end
        VN[:rest] = abs(turn) > 0.6 ? VN[:θ] : rest
    end
    Makie.rotate!(VN[:arrow], Vec3f(0, 0, 1), Float32(VN[:θ]))
    return
end

NG.stop!(::WeatherVane, game) = (for p in get(VN, :plots, Any[]); p.parent === nothing || delete!(p.parent, p); end; delete!(VN, :scene); nothing)
register!(WeatherVane())
