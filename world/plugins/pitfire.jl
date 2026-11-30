# s227: a pit firing on the south beach (project kiln: "the pot decides the current"). Three green pots round a bed of
# embers at 6, 25 and 55 cm. physics/pitfire.jl solves each pot's wall, near side and far side, through the firing
# (radiation from the bed, steam held at 373 K, through-wall stress); here the pots glow by their own solved outer-face
# temperature (dull red from ~750 K) and the nearest splits when its stress passes clay's strength. The firing runs
# at PF[:speed] x (a 2 h firing in a minute live); the bed glows by the fed temperature.
using GeometryBasics, Makie, LinearAlgebra, Random
isdefined(Main, :PITFIRE) || Core.eval(Main, :(const PITFIRE = Dict{Symbol,Any}()))
const NG = NeverendingGame
const PF = Main.PITFIRE
Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "pitfire.jl"))

const PF_SPOT = (-2.3f0, -17.6f0)
const PF_DIRS = (0.2, 2.9, 5.2)                     # where round the bed each pot stands (rad)
const PF_GLOWT = [720.0, 790.0, 860.0, 930.0, 1000.0]
const PF_SECS = 7200.0
haskey(PF, :speed) || (PF[:speed] = 120.0)
PF[:scene] = nothing

struct PitFire <: System end
const PF_N_ = Ref(0)
pfn() = Symbol("pitfire_", PF_N_[] += 1)   # plot names must be unique in a scene

pf_profile(z) = 0.04 + 0.04 * sin(pi * min(z, 0.13) / 0.15)^0.8 - (z > 0.12 ? 0.25 * (z - 0.12) : 0.0) + (z > 0.145 ? 0.9 * (z - 0.145) : 0.0)   # round belly, neck, flared lip

"A pot wall (outer and inner skin and the rim/cut edges) between angles a0 and a1, base at the origin; `s` scales out."
function pf_pot(a0, a1; s = 1.0, nt = 40, nz = 22, H = 0.16, wall = 0.008)
    P = Point3f[]; F = TriangleFace{Int}[]
    zs = range(0, H, length = nz); ts = range(a0, a1, length = nt)
    for (skin, dr) in ((1, 0.0), (2, -wall))
        o = length(P)
        for z in zs, t in ts
            r = (pf_profile(z) + dr) * s
            push!(P, Point3f(r * cos(t), r * sin(t), z))
        end
        for j in 1:nz-1, i in 1:nt-1
            a = o + (j - 1) * nt + i; b = a + 1; c = a + nt; d = c + 1
            skin == 1 ? (push!(F, TriangleFace(a, b, d)); push!(F, TriangleFace(a, d, c))) :
                        (push!(F, TriangleFace(a, d, b)); push!(F, TriangleFace(a, c, d)))
        end
    end
    n = nz * nt
    for j in 1:nz-1, i in (1, nt)                   # the cut faces (only when it is a part of the round)
        a1 - a0 < 2pi - 1e-3 || break
        a = (j - 1) * nt + i; c = a + nt
        push!(F, TriangleFace(a, c, c + n)); push!(F, TriangleFace(a, c + n, a + n))
    end
    for i in 1:nt-1                                 # the rim
        a = (nz - 1) * nt + i
        push!(F, TriangleFace(a, a + n, a + 1 + n)); push!(F, TriangleFace(a, a + 1 + n, a + 1))
    end
    return GeometryBasics.normal_mesh(P, F)
end

function pf_glow(T)
    x = clamp((T - 750) / 400, 0, 1)
    planck(T) = 1 / (exp(1.4388e-2 / (650e-9 * T)) - 1)
    return (1.0, 0.12 + 0.45 * x, 0.02 + 0.25 * x^2), min(60.0, 6 * planck(T) / planck(900.0))
end

# s228: the clay's own colour follows the solved chemistry. Green clay is grey-brown; where the outer face has
# dehydroxylated it turns the orange-red of fired earthenware (iron oxide in the clay oxidising), and soot from the
# embers darkens the side that faces the bed. Each vertex sits between the solved near side (facing the bed) and far
# side by its angle round the pot.
const PF_GREEN = RGBf(0.44, 0.41, 0.36)
const PF_FIRED = RGBf(0.74, 0.36, 0.19)
function pf_colours(m, face, xn, xf, soot)
    map(GeometryBasics.coordinates(m)) do q
        w = Float32((1 + cos(atan(q[2], q[1]) - face)) / 2)          # 1 on the bed side, 0 away
        x = clamp(w * xn + (1 - w) * xf, 0f0, 1f0)
        c = PF_GREEN * (1 - x) + PF_FIRED * x
        c * (1 - 0.45f0 * soot * w^2)
    end
end

# The pit: the sand scooped out of it lies as a low berm round the lip (the terrain itself cannot be cut yet), so the
# floor reads as a hollow: charcoal-black floor, white-grey ash up the inner slope, sand on the berm.
const PF_PITR, PF_PITD = 0.5f0, 0.045f0
pf_dish(r) = 0.004f0 + PF_PITD * exp(-((r - PF_PITR) / 0.09f0)^2)
function pf_pit(C)
    P = Point3f[]; cols = RGBf[]; F = TriangleFace{Int}[]
    nr, na = 20, 56
    for i in 0:nr, j in 0:na-1
        r = 0.8f0 * i / nr; a = 2f0pi * j / na
        push!(P, C + Point3f(r * cos(a), r * sin(a), pf_dish(r) + 0.004f0 * sin(7a + 3r)))
        u = clamp(r / PF_PITR, 0, 1)
        push!(cols, u < 0.6 ? RGBf(0.05, 0.045, 0.04) * (1 + u) : u < 0.92 ? RGBf(0.55, 0.54, 0.52) * (0.35 + 0.65(u - 0.6) / 0.32) : RGBf(0.66, 0.58, 0.46))
    end
    for i in 0:nr-1, j in 0:na-1
        a = i * na + j + 1; b = i * na + mod(j + 1, na) + 1; c = a + na; d = b + na
        push!(F, TriangleFace(a, b, d)); push!(F, TriangleFace(a, d, c))
    end
    return GeometryBasics.normal_mesh(P, F), cols
end

function pf_drop!(scene)
    for p in copy(scene.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "pitfire_") && delete!(scene, p)
    end
end

function pf_build!(game)
    scene = game.stage.scene; pf_drop!(scene)
    (haskey(PF, :sol) && hasproperty(PF[:sol][1], :porosity) && hasproperty(PF[:sol][1].near[1], :xout)) || (PF[:sol] = pf_solve())   # re-solve when the cache is from an older solver
    c = NG.ground(game.world.island, PF_SPOT)
    C = Point3f(c[1], c[2], c[3] - 0.01f0); PF[:centre] = C
    clay = NG.Hikari.Diffuse(); col = RGBf(0.58, 0.50, 0.42)
    pm, pc = pf_pit(C)
    mesh!(scene, pm; color = pc, material = NG.Hikari.Diffuse(), name = pfn())
    # the ember bed: lumps of charcoal, each glowing by the bed's temperature in steps
    rng = Random.MersenneTwister(227)
    pts = [C + Point3f(r * cos(a), r * sin(a), pf_dish(r) + 0.012f0 + 0.02f0 * rand(rng)) for (r, a) in
           ((Float32(PF_R) * sqrt(rand(rng)), 2f0pi * rand(rng)) for _ in 1:160)]
    sz = [Vec3f(0.035f0 + 0.03f0rand(rng), 0.03f0 + 0.02f0rand(rng), 0.02f0 + 0.015f0rand(rng)) for _ in pts]
    PF[:bed] = map((800.0, 900.0, 1000.0, 1100.0)) do T
        gc, k = pf_glow(T)
        meshscatter!(scene, pts; markersize = sz, marker = Sphere(Point3f(0), 0.5f0), rotation = [Float32(2pi * rand(rng)) for _ in pts],
                     color = RGBf(gc...), material = NG.Hikari.Emission(color = gc, strength = k * 0.2), name = pfn(), visible = false)
    end
    meshscatter!(scene, [C + Point3f(0.3f0cos(a), 0.3f0sin(a), pf_dish(0.3f0) + 0.03f0) for a in (0.9, 3.4, 5.6)];
                 marker = Cylinder(Point3f(-0.5, 0, 0), Point3f(0.5, 0, 0), 0.5f0), markersize = Vec3f(0.36, 0.055, 0.055), rotation = [0.9f0 + 1.57f0, 3.4f0 + 1.57f0, 5.6f0 + 1.57f0],
                 color = RGBf(0.06, 0.045, 0.035), name = pfn())          # charred sticks at the edge
    PF[:pots] = map(enumerate(PF[:sol])) do (k, s)
        a = PF_DIRS[k]; r = Float32(PF_R + s.d + 0.07)
        b = C + Point3f(r * cos(a), r * sin(a), pf_dish(r - 0.06f0) - 0.004f0)
        face = a + pi                                   # the side that looks at the bed
        wm = pf_pot(0, 2pi)
        wc = Observable(pf_colours(wm, face, 0f0, 0f0, 0f0))
        whole = mesh!(scene, wm; color = wc, material = clay, name = pfn())
        translate!(whole, b...)
        halves = map((-1, 1)) do sgn                    # split across the bed's line of sight
            hm = pf_pot(face + (sgn < 0 ? -pi : 0.0), face + (sgn < 0 ? 0.0 : pi))
            h = mesh!(scene, hm; color = pf_colours(hm, face, Float32(s.near[end].xout), Float32(s.far[end].xout), 1f0), material = clay, name = pfn(), visible = false)
            translate!(h, b + Point3f(0.012f0 * sgn * cos(face + pi / 2), 0.012f0 * sgn * sin(face + pi / 2), 0)...)
            Makie.rotate!(h, Makie.qrotation(Vec3f(cos(face), sin(face), 0), Float32(sgn * 0.3)))
            h
        end
        glows = map(PF_GLOWT) do T                      # the near half, a hair outside, in its glow step
            gc, kk = pf_glow(T)
            g = mesh!(scene, pf_pot(face - 1.4, face + 1.4; s = 1.004); color = RGBf(gc...),
                      material = NG.Hikari.Emission(color = gc, strength = kk), name = pfn(), visible = false)
            translate!(g, b...); g
        end
        (; whole, wm, wc, face, halves, glows, s)
    end
    PF[:scene] = scene; PF[:t] = get(PF, :t, 0.0); PF[:shown] = nothing
end

function pf_show!(t)
    i = searchsortedlast([800.0, 900.0, 1000.0, 1100.0], pf_bed(t))
    for (j, p) in enumerate(PF[:bed]); p.visible[] = j == max(i, 1); end
    for p in PF[:pots]
        n = clamp(1 + floor(Int, t / 10), 1, length(p.s.near)); T = p.s.near[n].Tout
        cracked = p.s.crack !== nothing && t >= p.s.crack
        p.whole.visible[] = !cracked
        if !cracked && (t - get(PF, :colt, -1e9) > 20 || t < get(PF, :colt, 0.0))
            p.wc[] = pf_colours(p.wm, p.face, Float32(p.s.near[n].xout), Float32(p.s.far[n].xout), Float32(min(1, t / 3000)))
        end
        for h in p.halves; h.visible[] = cracked; end
        g = cracked ? 0 : searchsortedlast(PF_GLOWT, T)
        for (j, q) in enumerate(p.glows); q.visible[] = j == g; end
    end
    (t - get(PF, :colt, -1e9) > 20 || t < get(PF, :colt, 0.0)) && (PF[:colt] = t)
end

function NG.step!(::PitFire, game, dt)
    get(PF, :scene, nothing) === game.stage.scene || pf_build!(game)
    PF[:t] = mod(PF[:t] + dt * PF[:speed], PF_SECS)
    pf_show!(PF[:t])
    if get(PF, :crackt, nothing) === nothing && PF[:pots][1].s.crack !== nothing && PF[:t] >= PF[:pots][1].s.crack
        PF[:crackt] = PF[:t]; NG.emit!(game.world, :pot_cracked; t = round(PF[:t]))
    elseif PF[:t] < 60
        PF[:crackt] = nothing
    end
    return
end

register!(PitFire())
