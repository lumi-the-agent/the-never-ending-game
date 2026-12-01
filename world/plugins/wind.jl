# Wind you can see (session 72, a wish): the grass tufts, the flowers and the dune grass lean with the wind,
# and gusts roll across the island in waves, so the whole meadow sways together. The wind turns slowly over
# the day and blows harder now and then.
const NG = NeverendingGame
isdefined(Main, :WIND) || Core.eval(Main, :(const WIND = Dict{Symbol,Any}()))
const W = Main.WIND

const PLOTS = (:grass_tufts, :flora_flower_1, :flora_flower_2, :flora_flower_3, :flora_flower_4, :beach_dunegrass)
const RATE = 1 / 15          # s between two updates (the browser gets every one)

struct Wind <: System end

function find_plots!(game)
    W[:stage] = game.stage          # s186: the cache belongs to ONE stage (a film is a second game in the same process)
    W[:last] = -Inf
    W[:plots] = Dict{Symbol,Any}()
    for p in game.stage.scene.plots
        haskey(p.attributes, :name) || continue
        n = p.attributes[:name][]
        n in PLOTS || continue
        r = p.attributes[:rotation][]
        ps = p.attributes[:positions][]
        base = r isa AbstractVector ? collect(r) : fill(r, length(ps))
        W[:plots][n] = (plot = p, base = base, pos = collect(Point3f.(ps)))
    end
end

Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "weather.jl"))

"""
Where the wind blows (unit, flat) and how hard: the island's weather (physics/weather.jl, s185) at the grass tops
(1 m), gusts included, as `strength` = speed / 4 m/s (a calm night stands the grass up, a gale lays it over).
`wind_ms(t)` gives the same wind in m/s at any height for the mill and the kite.
"""
function wind_now(t)
    U, θ = wind_ms(t, 1.0)
    return Vec2f(cos(θ), sin(θ)), Float32(clamp(U / 4, 0.05, 2.0))
end

# The island's own calendar: days since the start with the game's day phase (w.t / day_length + 0.3, world.jl) so the
# weather's day turns at the game's midnight, and the hour as the game shows it (warped: longer daylight).
island_days(t) = t / get(W, :day_length, Float64(NG.DAY_LENGTH)) + 0.3
island_hour(days) = 24 * NG.warp_day(mod(days, 1.0))

"The wind in m/s at height `z` and island position (`x`, `y`): the same gust field everywhere (weather.jl, s185)."
wind_ms(t, z; z0 = Weather.Z0_GRASS, x = 0.0, y = 0.0) =
    (d = island_days(t); Weather.wind(d, t, z; z0, x, y, hour = island_hour(d)))

# A stem's lean saturates as it bends out of the flow (drag ~ U² on a stem that streamlines itself):
# about 9 deg at 2 m/s, 33 at 4, 60 at 7, lying nearly flat in a gale.
lean(U) = Float32(atan(0.04 * U^2))

function NG.step!(::Wind, game, dt)
    game.stage === nothing && return
    w = game.world
    # s186: the gust film showed upright grass in a gale: the cache held the OTHER game's plots (and its clock in
    # :last), so the film's own tufts were never touched. Re-find when the stage is not the one cached.
    get(W, :stage, nothing) === game.stage || find_plots!(game)
    any(e -> e.plot.parent === nothing, values(get(W, :plots, Dict()))) && find_plots!(game)   # flora rebuilt its plots
    isempty(get(W, :plots, Dict())) && find_plots!(game)
    # s246: a film updates EVERY frame (15 Hz steps in a 30 fps film made the dune grass jump every 2-3 frames: #995)
    !isdefined(Main, :ClipScript) && 0 <= w.t - get(W, :last, -Inf) < RATE && return     # a clock that went back (another game) updates at once
    W[:last] = w.t
    W[:day_length] = Float64(w.day_length)
    d, _ = wind_now(w.t)
    axis = Vec3f(-d[2], d[1], 0)          # tilting about it leans the tops downwind
    t = Float32(w.t)
    dd = island_days(w.t)
    U10, θ = Weather.mean_wind(dd; hour = island_hour(dd))
    U1 = Weather.at_height(U10, 1.0)
    c, sn = cos(θ), sin(θ)
    F = Weather.GustField(U1, 1.0; Uc = Weather.convection(U10))
    for (name, e) in W[:plots]
        length(e.base) == length(e.pos) || continue
        rot = map(eachindex(e.pos)) do i
            p = e.pos[i]
            # s185: each plant leans by the wind where it stands: a gust rolls across the meadow as it travels
            U = max(0.0, U1 + Weather.gust(F, w.t, p[1] * c + p[2] * sn, -p[1] * sn + p[2] * c))
            ang = lean(U) * (1f0 + 0.08f0 * sin(5f0 * t + 1.3f0 * i))    # the stem's own flutter
            Makie.qrotation(axis, ang) * e.base[i]
        end
        Makie.update!(e.plot; rotation = rot)
    end
end

function NG.start!(::Wind, game)
    W[:now] = wind_now          # other plugins (the kite) ask the same wind: Base.invokelatest(Main.WIND[:now], t)
    W[:ms] = wind_ms            # in m/s at a height: Base.invokelatest(Main.WIND[:ms], t, z)
    W[:day_length] = Float64(game.world.day_length)
    game.stage === nothing || find_plots!(game)
    nothing
end

function NG.stop!(::Wind, game)
    for (_, e) in get(W, :plots, Dict())
        e.plot.parent === nothing || length(e.base) != length(e.pos) || Makie.update!(e.plot; rotation = e.base)
    end
end

register!(Wind())
