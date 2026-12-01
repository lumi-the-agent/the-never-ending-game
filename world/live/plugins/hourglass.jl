# s243: an hourglass on the sand by the sundial. Nothing in it is timed: the dry sand drains through the neck at
# Beverloo's rate (W = C rho_b sqrt(g) (D - k d)^2.5, C 0.58, k 1.5: it does not depend on how much sand is above,
# which is why hourglasses keep time), and both sand surfaces are heightfields relaxed to dry sand's angle of repose
# (33 deg): mass slides from a cell to its neighbour while the slope between them is steeper. So the top drains a
# crater down the glass funnel, and the bottom grows a cone at 33 deg. When the top is empty, the glass is turned over.
using GeometryBasics, Makie, LinearAlgebra
const NG = NeverendingGame
isdefined(Main, :HOURGLASS) || Core.eval(Main, :(const HOURGLASS = Dict{Symbol,Any}()))
const HG = Main.HOURGLASS

struct Hourglass <: System end

const HG_AT = (8.62f0, -15.62f0)
const HG_R = 0.06            # chamber radius (m)
const HG_NECK = 0.004        # neck radius (m): orifice D = 8 mm
const HG_HC = 0.13           # chamber height from the neck (m)
const HG_CONE = tand(40)     # glass funnel slope (steeper than repose: the top empties)
const HG_REPOSE = tand(33)   # dry quartz sand
const HG_RHOB = 1500.0       # bulk density kg/m3
const HG_D = 2HG_NECK; const HG_GRAIN = 0.3e-3
const HG_W = 0.58 * HG_RHOB * sqrt(9.81) * (HG_D - 1.5 * HG_GRAIN)^2.5   # kg/s (Beverloo 1961)
const HG_MASS = 0.9          # kg of sand
const HG_N = 28
const HG_DX = 2HG_R / HG_N
const HG_FOOT = 0.03         # wooden foot thickness; the neck sits HG_FOOT + HG_HC + cap above the sand

hg_xy(i) = -HG_R + (i - 0.5) * HG_DX
const HG_IN = [hypot(hg_xy(i), hg_xy(j)) < HG_R - 0.5HG_DX for i in 1:HG_N, j in 1:HG_N]
const HG_DRAIN = [HG_IN[i, j] && hypot(hg_xy(i), hg_xy(j)) < HG_DX for i in 1:HG_N, j in 1:HG_N]
# funnel floor of the top chamber, height above the neck; the bottom chamber's floor is its flat cap
const HG_FUNNEL = [max(hypot(hg_xy(i), hg_xy(j)) - HG_NECK, 0.0) * HG_CONE for i in 1:HG_N, j in 1:HG_N]

const HG_FLAT = zeros(HG_N, HG_N)
const HG_EDGE = [LinearIndices(HG_IN)[i, j] for i in 2:HG_N-1, j in 2:HG_N-1
                 if HG_IN[i, j] && !(HG_IN[i+1, j] && HG_IN[i-1, j] && HG_IN[i, j+1] && HG_IN[i, j-1])]

"Fill a chamber with volume V as a level surface over its floor (sand settled after the turn)."
function hg_fill!(h, floor, V)
    lo, hi = 0.0, 0.2
    A = HG_DX^2
    for _ in 1:50
        L = (lo + hi) / 2
        v = sum(HG_IN[k] ? max(L - floor[k], 0.0) * A : 0.0 for k in eachindex(h))
        v < V ? (lo = L) : (hi = L)
    end
    for k in eachindex(h); h[k] = HG_IN[k] ? max(lo - floor[k], 0.0) : 0.0; end
    return h
end

"Relax a sand heightfield (h on floor) towards the angle of repose; mass is conserved."
function hg_relax!(h, floor, iters)
    lim = HG_REPOSE * HG_DX
    @inbounds for _ in 1:iters, i in 1:HG_N, j in 1:HG_N
        HG_IN[i, j] || continue
        si = floor[i, j] + h[i, j]
        for (a, b) in ((i + 1, j), (i, j + 1), (i - 1, j), (i, j - 1))
            (1 <= a <= HG_N && 1 <= b <= HG_N && HG_IN[a, b]) || continue
            d = si - floor[a, b] - h[a, b] - lim
            d > 0 || continue
            q = min(0.25d, h[i, j])
            h[i, j] -= q; h[a, b] += q; si -= q
        end
    end
    return h
end

"Glass of revolution: neck at z = 0, funnels to radius R, straight up to +-HC."
function hg_glass()
    zs = vcat(range(0, HG_HC, length = 24))
    rr(z) = min(HG_R + 0.002, HG_NECK + 0.0015 + z / HG_CONE)
    prof = vcat([(-z, rr(z)) for z in reverse(zs)], [(z, rr(z)) for z in zs[2:end]])
    m = 40; pts = Point3f[]; fs = GLTriangleFace[]
    for (z, r) in prof, k in 0:m-1
        a = 2pi * k / m; push!(pts, Point3f(r * cos(a), r * sin(a), z))
    end
    for p in 1:length(prof)-1, k in 0:m-1
        a = (p - 1) * m + k + 1; b = (p - 1) * m + mod(k + 1, m) + 1
        push!(fs, GLTriangleFace(a, b, a + m)); push!(fs, GLTriangleFace(b, b + m, a + m))
    end
    return GeometryBasics.Mesh(pts, fs; normal = [normalize(Vec3f(q[1], q[2], 0)) for q in pts])
end

hg_mesh(ms) = (pts = Point3f[]; fs = GLTriangleFace[];
    for m in ms; o = length(pts); append!(pts, coordinates(m)); append!(fs, [GLTriangleFace(f[1] + o, f[2] + o, f[3] + o) for f in faces(m)]); end;
    GeometryBasics.normal_mesh(pts, fs))   # with normals: a mesh without them is drawn unshaded
hg_cyl(a, b, r) = GeometryBasics.mesh(Cylinder(Point3f(a...), Point3f(b...), Float32(r)))

const HG_FACES = let fs = GLTriangleFace[]; id(i, j) = (j - 1) * HG_N + i
    for i in 1:HG_N-1, j in 1:HG_N-1
        HG_IN[i, j] && HG_IN[i+1, j] && HG_IN[i, j+1] && HG_IN[i+1, j+1] || continue
        push!(fs, GLTriangleFace(id(i, j), id(i + 1, j), id(i + 1, j + 1)))
        push!(fs, GLTriangleFace(id(i, j), id(i + 1, j + 1), id(i, j + 1)))
    end; fs end

"Both sand surfaces and the falling stream in the glass's own frame (neck at the origin)."
function hg_sand(top, bot, flowing)
    pts = Point3f[]
    for j in 1:HG_N, i in 1:HG_N
        push!(pts, Point3f(hg_xy(i), hg_xy(j), 0.0015 + HG_FUNNEL[i, j] + top[i, j] - (top[i, j] < 1e-4 ? 0.002 : 0.0)))
    end
    for j in 1:HG_N, i in 1:HG_N
        push!(pts, Point3f(hg_xy(i), hg_xy(j), -HG_HC + bot[i, j]))
    end
    o = HG_N^2
    fs = vcat(HG_FACES, [GLTriangleFace(f[1] + o, f[2] + o, f[3] + o) for f in HG_FACES])
    ms = Any[GeometryBasics.Mesh(pts, fs)]
    # the sand against the glass: a wall up to the mean surface along the rim (the heightfield has no sides)
    re = HG_R - 0.6HG_DX
    for (h, fl, z0) in ((top, HG_FUNNEL, 0.0015), (bot, HG_FLAT, -HG_HC))
        ek = [k for k in HG_EDGE if h[k] > 1e-3]
        isempty(ek) && continue
        zt = z0 + sum(fl[k] + h[k] for k in ek) / length(ek)
        zb = z0 + minimum(fl[k] for k in ek)
        zt > zb + 1e-3 && push!(ms, hg_cyl((0, 0, zb), (0, 0, zt), re))
    end
    if flowing
        c = HG_N ÷ 2
        push!(ms, hg_cyl((0, 0, -0.001), (0, 0, -HG_HC + bot[c, c]), 0.0011))
    end
    return hg_mesh(ms)
end

"""
By the glass in Jump in (perfectionist-0247: T showed the windmill, the glass a few pixels on a table): the view
comes down to the glass, 0.8 m off to the side of the line from it to Lumi (so Lumi does not stand in front),
a little above the neck, so the sand falling through it fills the picture.
"""
function hg_view(w)
    get(HG, :near, false) || return nothing
    me = NG.creature(w, "Lumi"); me === nothing && return nothing
    c = HG[:centre]
    a = atan(me.pos[2] - c[2], me.pos[1] - c[1]) - deg2rad(75)       # south side: the Newton cradle stands north
    eye = c + Point3f(0.8f0 * cos(a), 0.8f0 * sin(a), 0.18f0)
    return me.id, [c, me.pos], (eye, c)
end

function NG.start!(::Hourglass, game)
    isdefined(NG, :CAMERA_GROUPS) && (NG.CAMERA_GROUPS["hourglass"] = hg_view)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "hourglass_") && delete!(sc, p)
    end
    g = NG.ground(w.island, HG_AT)
    centre = Point3f(HG_AT[1], HG_AT[2], g[3] + HG_FOOT + HG_HC + 0.012)
    if !haskey(HG, :top)
        HG[:top] = hg_fill!(zeros(HG_N, HG_N), HG_FUNNEL, HG_MASS / HG_RHOB)
        HG[:bot] = zeros(HG_N, HG_N); HG[:angle] = 0.0; HG[:wait] = 0.0; HG[:turns] = 0
    end
    HG[:centre] = centre; HG[:acc] = 0.0
    oak = NG.Hikari.Principled(base_color = (0.38f0, 0.22f0, 0.11f0), roughness = 0.45f0)
    brass = NG.Hikari.Metallic(; base_color = (0.85, 0.66, 0.32), roughness = 0.3f0)
    sandm = NG.Hikari.Principled(base_color = (0.88f0, 0.74f0, 0.52f0), roughness = 0.95f0)
    zc = HG_HC + 0.012
    frame = hg_mesh([hg_cyl((0, 0, -zc - 0.018), (0, 0, -zc), HG_R + 0.022), hg_cyl((0, 0, zc), (0, 0, zc + 0.018), HG_R + 0.022),
                     [hg_cyl((0.075cos(a), 0.075sin(a), -zc), (0.075cos(a), 0.075sin(a), zc), 0.007) for a in (0.3, 0.3 + 2pi/3, 0.3 + 4pi/3)]...])
    caps = hg_mesh([hg_cyl((0, 0, -zc), (0, 0, -HG_HC), HG_R + 0.004), hg_cyl((0, 0, HG_HC), (0, 0, zc), HG_R + 0.004)])
    plots = Any[
        mesh!(sc, frame; color = RGBf(0.38, 0.22, 0.11), material = oak, name = :hourglass_frame),
        mesh!(sc, caps; color = RGBf(0.8, 0.62, 0.3), material = brass, name = :hourglass_caps),
        mesh!(sc, hg_glass(); color = RGBAf(0.9, 0.95, 0.97, 0.18), transparency = true,
              material = NG.Hikari.Glass(; ior = 1.5), name = :hourglass_glass),
        mesh!(sc, hg_sand(HG[:top], HG[:bot], false); color = RGBf(0.88, 0.74, 0.52), material = sandm, name = :hourglass_sand)]
    for p in plots
        translate!(p, centre); Makie.rotate!(p, Vec3f(1, 0, 0), Float32(HG[:angle]))
    end
    HG[:plots] = plots
    return nothing
end

function hg_keys_line(game)
    get(HG, :near, false) || return nothing
    left = sum(HG[:top]) * HG_DX^2 * HG_RHOB
    return "T turns the hourglass · $(round(Int, left / HG_W)) s of sand left on top"
end

function NG.step!(::Hourglass, game, dt)
    top = HG[:top]; bot = HG[:bot]
    dt = min(Float64(dt), 0.1)
    flowing = false
    # in Jump in, Lumi near the glass: T turns it over whenever you like (the sand settles into the new top)
    mi = findfirst(c -> c.name == "Lumi", game.world.creatures)
    near = false
    if mi !== nothing
        me = game.world.creatures[mi]
        free = game.minigame === nothing || game.minigame isa NG.JumpIn
        near = me.controlled && free && hypot(me.pos[1] - HG_AT[1], me.pos[2] - HG_AT[2]) < 1.2
    end
    HG[:near] = near
    isdefined(Main, :LOCAL_KEYS) && (Main.LOCAL_KEYS["hourglass"] = hg_keys_line)
    tdown = Makie.Keyboard.t in game.keys_down
    if near && tdown && !get(HG, :tdown, false) && HG[:angle] == 0
        HG[:angle] = 1e-3
        sp_gasp_near!(game.world, HG_AT); NG.emit!(game.world, :hourglass_turned; by = "Lumi", ran_g = round(Int, 1000 * sum(HG[:bot]) * HG_DX^2 * HG_RHOB))
    end
    HG[:tdown] = tdown
    if HG[:angle] > 0      # being turned over
        HG[:angle] += dt * pi / 1.6
        if HG[:angle] >= pi
            HG[:angle] = 0.0
            Vb = sum(bot) * HG_DX^2; Vt = sum(top) * HG_DX^2
            HG[:top] = hg_fill!(top, HG_FUNNEL, Vb)
            hg_fill!(bot, HG_FLAT, Vt)
            HG[:turns] += 1
        end
    else
        # Beverloo: grains leave through the neck while sand reaches it
        avail = sum(top[k] for k in eachindex(top) if HG_DRAIN[k]) * HG_DX^2
        out = min(HG_W * dt / HG_RHOB, avail)
        flowing = out > 1e-9
        if flowing
            nd = count(HG_DRAIN)
            for k in eachindex(top)
                HG_DRAIN[k] || continue
                q = min(top[k], out / nd / HG_DX^2); top[k] -= q
            end
            c = HG_N ÷ 2
            for (a, b) in ((c, c), (c + 1, c), (c, c + 1), (c + 1, c + 1))
                bot[a, b] += out / 4 / HG_DX^2
            end
            HG[:wait] = 0.0
        else
            HG[:wait] += dt
            if HG[:wait] > 4.0
                HG[:angle] = 1e-3
                sp_gasp_near!(game.world, HG_AT); NG.emit!(game.world, :hourglass_turned; by = "itself", ran_g = round(Int, 1000 * sum(bot) * HG_DX^2 * HG_RHOB))
            end
        end
        # s243 check (headless, 1/30 s steps): mass conserved, bottom cone at 33.0 deg, drains in 82 s (Beverloo alone: 67 s;
        # the funnel's last sand trickles in slower), 22 g (2.4%) stays on the funnel next to the neck
        hg_relax!(top, HG_FUNNEL, 20); hg_relax!(bot, HG_FLAT, 6)
    end
    HG[:acc] += dt
    if HG[:acc] > 0.1
        HG[:acc] = 0.0
        p = HG[:plots]
        p[4][1] = hg_sand(top, bot, flowing)
        for q in p
            Makie.rotate!(q, Vec3f(1, 0, 0), Float32(HG[:angle]))
        end
    end
    return nothing
end

function NG.stop!(::Hourglass, game)
    isdefined(NG, :CAMERA_GROUPS) && delete!(NG.CAMERA_GROUPS, "hourglass")
    sc = game.stage.scene
    for p in get(HG, :plots, Any[]); p in sc.plots && delete!(sc, p); end
    return nothing
end

"Friends within 3 m look up at it (a moment worth a gasp)."
function sp_gasp_near!(w, at)
    for c in w.creatures
        c.name == "Lumi" && continue
        hypot(c.pos[1] - at[1], c.pos[2] - at[2]) < 3 && NG.feel!(w, c, :gasp; seconds = 1.5)
    end
end

register!(Hourglass())
