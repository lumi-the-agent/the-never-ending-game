# s237: a drinking bird on the sand by the cradle: a glass heat engine. Its head's wet felt cools by evaporation
# toward the island air's wet-bulb temperature (Stull 2011 from the air's temperature and humidity); the dichloromethane
# vapour in the cold head has a lower pressure (NIST Antoine) than the warm bulb's, the vapour that condenses there
# (cooling power / latent heat) lets the bulb's vapour push liquid up the neck, mass moves above the pivot, and when its
# moment beats the bulb's the bird tips (a real pendulum, pivot friction). Tipped near level the tube's end leaves
# the liquid in the bulb, the vapours join and the liquid drains back; the beak dips into the glass and wets the felt
# again. Dry air: it drinks fast. Humid: slow. Saturated: it stops. Nothing is timed: the period comes out.
using GeometryBasics, Makie, LinearAlgebra
const NG = NeverendingGame
isdefined(Main, :DRINKBIRD) || Core.eval(Main, :(const DRINKBIRD = Dict{Symbol,Any}()))
const DB = Main.DRINKBIRD

struct DrinkingBird <: System end
push!(NG.BUSY_GOALS, :birdwatch)   # a friend on its way to watch the bird is not taken over by gifts and games

const DB_AT = (9.10f0, -14.72f0)
const DB_PIV = 0.105f0                    # pivot height above the sand
const DB_RH = 0.09; const DB_DB = 0.03     # head centre above the pivot, bulb liquid's centre below it (m)
const DB_MHEAD = 0.008; const DB_MGLASS = 0.025; const DB_MLIQ = 0.008   # kg: head + felt, bulb glass, dichloromethane
const DB_TIP = 0.6                        # rad: standing back up past this, the tube end dips into the bulb's liquid again
const DB_DRINK = 1.22                     # rad: the beak is in the water (and the glass rim stops the head)
const DB_L = 3.3e5                        # J/kg dichloromethane latent heat
const DB_KEV = 0.012                      # W/K: wet felt's evaporative cooling power per K of wet-bulb depression
const DB_TAU = 25.0                       # s: head's thermal time constant
const DB_DAMP = 0.004                     # N m s pivot friction
"Dichloromethane vapour pressure, Pa (NIST Antoine, 233-313 K)."
db_psat(T) = 1e5 * 10^(4.53691 - 1327.016 / (T + 273.15 - 20.474))
"Wet-bulb temperature, C, from air temperature (C) and relative humidity (%) (Stull 2011)."
db_wetbulb(T, RH) = T * atan(0.151977 * sqrt(RH + 8.313659)) + atan(T + RH) - atan(RH - 1.676331) +
                    0.00391838 * RH^1.5 * atan(0.023101 * RH) - 4.686035

Twb_now(T, RH) = db_wetbulb(T, RH)

function db_air(w)
    # the island's air: warmer at midday, more humid at night and in rain (what the world has to offer)
    hr = 24 * NG.day_phase(w)
    T = 21.0 + 5.0 * sin((hr - 9) / 24 * 2pi)
    RH = clamp(60.0 - 15.0 * sin((hr - 9) / 24 * 2pi), 20.0, 99.0)
    return T, RH
end

db_mesh(ms) = (pts = Point3f[]; fs = GLTriangleFace[];
    for m in ms; o = length(pts); append!(pts, coordinates(m)); append!(fs, [GLTriangleFace(f[1] + o, f[2] + o, f[3] + o) for f in faces(m)]); end;
    GeometryBasics.Mesh(pts, fs))
db_cyl(a, b, r) = GeometryBasics.mesh(Cylinder(Point3f(a...), Point3f(b...), Float32(r)))
db_sph(c, r) = GeometryBasics.mesh(Sphere(Point3f(c...), Float32(r)))

"The red liquid in the bird's frame (pivot at the origin, bird faces +x): what is left in the bulb, the column in the neck."
function db_liquid(mup)
    f = clamp(mup / DB_MLIQ, 0.0, 1.0)
    neck = db_cyl((0, 0, -0.045), (0, 0, -0.045 + 0.125 * f + 0.002), 0.0032)
    bulb = db_sph((0, 0, -0.06), 0.022 * cbrt(max(1 - 0.8f, 0.05)))
    return db_mesh([neck, bulb])
end

function NG.start!(::DrinkingBird, game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "drinkbird_") && delete!(sc, p)
    end
    g = NG.ground(w.island, DB_AT)
    piv = Point3f(DB_AT[1], DB_AT[2], g[3] + DB_PIV)
    oak = NG.Hikari.Principled(base_color = (0.42f0, 0.27f0, 0.15f0), roughness = 0.55f0)
    brass = NG.Hikari.Metallic(; base_color = (0.85, 0.66, 0.32), roughness = 0.25f0)
    glassm = NG.Hikari.Glass(; ior = 1.5)
    # the stand: an oak foot, two brass legs to the pivot axle (fixed); a water glass in front of the beak
    stand = db_mesh([GeometryBasics.mesh(Rect3f(Point3f(piv[1] - 0.04, piv[2] - 0.035, g[3]), Vec3f(0.08, 0.07, 0.01))),
                     db_cyl((piv[1], piv[2] - 0.03, g[3] + 0.01), (piv[1], piv[2] - 0.03, piv[3]), 0.002),
                     db_cyl((piv[1], piv[2] + 0.03, g[3] + 0.01), (piv[1], piv[2] + 0.03, piv[3]), 0.002)])
    sp = mesh!(sc, stand; color = RGBf(0.75, 0.6, 0.3), material = brass, name = :drinkbird_stand)
    axle = mesh!(sc, db_cyl((piv[1], piv[2] - 0.031, piv[3]), (piv[1], piv[2] + 0.031, piv[3]), 0.0015);
                 color = RGBf(0.8, 0.65, 0.3), material = brass, name = :drinkbird_axle)
    gx = piv[1] + DB_RH * sin(DB_DRINK) + 0.012
    cup = db_mesh([db_cyl((gx, piv[2], g[3]), (gx, piv[2], g[3] + 0.003), 0.03),
                   GeometryBasics.mesh(Cylinder(Point3f(gx, piv[2], g[3]), Point3f(gx, piv[2], piv[3] + DB_RH * cos(DB_DRINK) - 0.004), 0.03f0))])
    cp = mesh!(sc, cup; color = RGBAf(0.85, 0.95, 0.95, 0.25), transparency = true, material = glassm, name = :drinkbird_cup)
    water = mesh!(sc, db_cyl((gx, piv[2], g[3] + 0.003), (gx, piv[2], piv[3] + DB_RH * cos(DB_DRINK) - 0.012), 0.028);
                  color = RGBAf(0.7, 0.85, 0.9, 0.4), transparency = true, material = NG.Hikari.Glass(; ior = 1.33), name = :drinkbird_water)
    # the bird (its own frame, pivot at 0): glass bulb and neck, red felt head, black hat, beak
    # bulb and neck drawn apart: merged into one mesh (no normals) the bulb drew black over the liquid (s237)
    bp = mesh!(sc, db_cyl((0, 0, -0.045), (0, 0, DB_RH - 0.012), 0.0042); color = RGBAf(0.9, 0.95, 1.0, 0.2), transparency = true,
               material = glassm, name = :drinkbird_glass)
    bulb = mesh!(sc, Sphere(Point3f(0, 0, -0.06), 0.024f0); color = RGBAf(0.9, 0.95, 1.0, 0.15), transparency = true,
                 material = glassm, name = :drinkbird_bulb)
    felt = mesh!(sc, db_sph((0, 0, DB_RH), 0.018); color = RGBf(0.75, 0.08, 0.1),
                 material = NG.Hikari.Principled(base_color = (0.75f0, 0.08f0, 0.1f0), roughness = 0.95f0), name = :drinkbird_felt)
    hat = mesh!(sc, db_mesh([db_cyl((0, 0, DB_RH + 0.014), (0, 0, DB_RH + 0.016), 0.022), db_cyl((0, 0, DB_RH + 0.016), (0, 0, DB_RH + 0.04), 0.013)]);
                color = RGBf(0.05, 0.05, 0.06), material = NG.Hikari.Principled(base_color = (0.05f0, 0.05f0, 0.06f0), roughness = 0.5f0), name = :drinkbird_hat)
    beak = mesh!(sc, GeometryBasics.mesh(Cone(Point3f(0.015, 0, DB_RH), Point3f(0.05, 0, DB_RH - 0.004), 0.006f0));
                 color = RGBf(0.95, 0.8, 0.2), name = :drinkbird_beak)
    liq = mesh!(sc, db_liquid(0.0); color = RGBf(0.85, 0.06, 0.08), material = NG.Hikari.Principled(base_color = (0.85f0, 0.06f0, 0.08f0), roughness = 0.1f0),
                name = :drinkbird_liquid)
    DB[:moving] = Any[bp, bulb, felt, hat, beak, liq]; DB[:liq] = liq
    DB[:plots] = Any[sp, axle, cp, water, bp, bulb, felt, hat, beak, liq]
    DB[:piv] = piv
    T, _ = db_air(w)
    DB[:s] = (θ = 0.0, ω = 0.0, mup = 0.0, Th = T, wet = 1.0, dips = get(get(DB, :s, (dips = 0,)), :dips, 0))
    db_place!()
    return
end

function db_place!()
    s = DB[:s]; piv = DB[:piv]
    q = Makie.qrotation(Vec3f(0, 1, 0), Float32(s.θ))      # tips forward (+x) for θ > 0
    for p in DB[:moving]; Makie.translate!(p, Vec3f(piv...)); Makie.rotate!(p, q); end
    return
end

function NG.step!(::DrinkingBird, game, dt)
    haskey(DB, :s) || return
    w = game.world; s = DB[:s]
    # every 3-5 game minutes a free friend walks over to sit and watch it drink
    haskey(DB, :visit_at) || (DB[:visit_at] = w.t + 45)
    if w.t >= DB[:visit_at]
        DB[:visit_at] = w.t + 180 + 120 * rand(w.rng)
        cs = [c for c in w.creatures if c.name != "Lumi" && !c.controlled && c.action !== :sleep &&
              c.goal.kind ∉ NG.BUSY_GOALS && c.goal.kind !== :follow]
        if !isempty(cs)
            c = cs[rand(w.rng, 1:length(cs))]
            NG.leave_interactions!(w, c)
            spot = NG.ground(w.island, (DB_AT[1] - 0.15f0, DB_AT[2] - 0.6f0))
            c.goal = NG.Goal(:birdwatch, spot, :idle, 60.0, w.t + 90, false, 0, false)
            NG.say!(w, c, rand(w.rng, ("Is the glass bird thirsty again?", "I'm going to watch the bird drink.", "Bet I can see it dip!")); duration = 2.5)
        end
    end
    Ta, RH = db_air(w)
    θ, ω, mup, Th, wet = s.θ, s.ω, s.mup, s.Th, s.wet
    h = 1 / 240; n = round(Int, min(dt, 0.1) / h)
    dipped = false
    for _ in 1:n
        # the head: cooled toward the wet bulb while the felt is wet, warmed by the air
        Twb = db_wetbulb(Ta, RH)
        Pcool = wet > 0 ? DB_KEV * (Ta - Twb) : 0.0
        Th += h * ((Ta - Th) / DB_TAU - (wet > 0 ? (Ta - Twb) / DB_TAU * 1.6 : 0.0))
        Th = clamp(Th, Twb, Ta)
        wet = max(wet - h * Pcool / 2.4e6 / 0.0004, 0.0)        # 0.4 g water in the felt, 2.4 MJ/kg
        ΔP = db_psat(Ta) - db_psat(Th)
        open = get(DB, :open, false)
        open = θ >= DB_DRINK - 1e-3 ? true : (θ < DB_TIP ? false : open)   # the tube end is out of the bulb's liquid from the dip until it stands up again
        DB[:open] = open
        if !open
            # vapour condensing in the cold head (heat pulled out / latent heat) frees volume the warm bulb's vapour
            # fills by pushing liquid up the neck, while the pressure difference can still hold the column
            ρv = db_psat(Th) * 0.0849 / (8.314 * (Th + 273.15))
            q = (Ta - Th) * 6.0e-3 / DB_L                          # kg/s condensed: head-to-air conductance 6 mW/K
            room = ΔP / (1326 * 9.81) > 0.125 * clamp(mup / DB_MLIQ, 0, 1)
            room && (mup = min(mup + h * q / ρv * 1326 * 0.5, DB_MLIQ))
        else
            mup = max(mup - h * mup / 0.6, 0.0)                    # the vapours join: the liquid drains back in ~0.6 s
            Th += h * (Ta - Th) / 3.0                              # and warm vapour floods the head
        end
        mh = DB_MHEAD + mup; mb = DB_MGLASS + DB_MLIQ - mup
        I = mh * DB_RH^2 + mb * DB_DB^2 + 2e-5
        τ = 9.81 * (mh * DB_RH - mb * DB_DB) * sin(θ) + 9.81 * mh * 0.004 * cos(θ) - DB_DAMP * ω
        ω += h * τ / I; θ += h * ω
        if θ > DB_DRINK                                            # beak in the water, head on the glass rim
            θ = DB_DRINK; ω = -0.15 * ω; wet = 1.0; dipped = true
        elseif θ < -0.25
            θ = -0.25; ω = -0.3 * ω
        end
    end
    if dipped && w.t - get(DB, :last_dip, -Inf) > 3
        DB[:last_dip] = w.t
        NG.emit!(w, :bird_drinks; who = "drinking bird", T = round(Ta, digits = 1), RH = round(RH), head = round(Th, digits = 1))
        # a friend standing by (the cradle's visitors are a metre off) notices the dip
        near = [c for c in w.creatures if !c.controlled && c.action !== :sleep && hypot(c.pos[1] - DB_AT[1], c.pos[2] - DB_AT[2]) < 1.6]
        if !isempty(near) && w.t - get(DB, :said, -Inf) > 40
            DB[:said] = w.t; c = near[rand(w.rng, 1:length(near))]
            NG.say!(w, c, rand(w.rng, ("It drank again! Nobody even touched it.", "Thirsty little bird.",
                                       "How does it know when to drink?", "It's sweating from its head, Lumi said.",
                                       Ta - Twb_now(Ta, RH) > 6 ? "Dry air today, it's drinking fast!" : "It's slow today. Too muggy?")); duration = 3.5)
            NG.emit!(w, :bird_watched; who = c.name)
        end
    end
    DB[:s] = (θ = θ, ω = ω, mup = mup, Th = Th, wet = wet, dips = s.dips + dipped)
    abs(mup - get(DB, :drawn, -1.0)) > 1e-5 && (DB[:liq][1] = db_liquid(mup); DB[:drawn] = mup)
    db_place!()
    return
end

NG.stop!(::DrinkingBird, game) = (for p in get(DB, :plots, Any[]); p.parent === nothing || delete!(p.parent, p); end; nothing)
register!(DrinkingBird())
