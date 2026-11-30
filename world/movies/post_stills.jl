# Directed stills for Lumi's pages: the moment a post is about, set up again in a quiet copy of the
# game (all plugins), seen from its camera, path traced in the worker:
#   submit_job(:clip; path = "site/img/visit-traced.png", script = "movies/post_stills.jl", call = "post_still",
#              kwargs = Dict("post" => "visit", "samples" => 256))
# `rasterize = true` gives a quick preview in the agent session. A :trace job cannot do this: it renders the
# latest snapshot, where the creatures are somewhere else (s50).
using NeverendingGame, Makie, RayMakie
using Serialization, GeometryBasics
const NG = NeverendingGame

by_name(w, n) = w.creatures[findfirst(c -> c.name == n, w.creatures)]
flatd(a, b) = hypot(a[1] - b[1], a[2] - b[2])

"An open meadow spot: furthest from trees, bushes, rocks, the pond and actors, with land 5 m south for the camera."
function open_meadow(w)
    best = (0f0, 0f0); bd = -99f0
    for x in -16f0:1f0:16f0, y in -16f0:1f0:16f0
        NG.on_land(w.island, x, y; margin = 1f0) && NG.on_land(w.island, x - 3, y - 5; margin = 0.5f0) || continue
        m = minimum(p -> p.kind in (:tree, :bush, :rock) ? flatd(p.pos, (x, y)) - (p.kind === :tree ? 2.6f0 : 1f0) * p.scale - 3f0 : 99f0, w.props)
        m = min(m, minimum(a -> a isa NG.AssetActor ? flatd(a.pos, (x, y)) - 2f0 * a.scale - 2f0 : 99f0, w.actors; init = 99f0))
        # the Big Boing toadstool (s62, a plugin plot, not an actor) took the open meadow
        isdefined(Main, :BOING) && haskey(Main.BOING, :center) && (m = min(m, flatd(Main.BOING[:center], (x, y)) - 8f0))
        # the lookout bench and the vegetable patch with its fence (plugin plots) stood in front of the s63 conga
        m = min(m, flatd((-16f0, 9f0), (x, y)) - 6f0, flatd((-10.5f0, 10f0), (x, y)) - 6.5f0)
        m > bd && (bd = m; best = (x, y))
    end
    return best
end

function pose!(w, c, xy, yaw, action; phase = 0.3f0)
    c.pos = NG.ground(w.island, xy); c.yaw = Float32(yaw) - NG.species_of(c).heading
    c.action = action; c.phase = Float32(phase); c.controlled = true; c.goal = NG.Goal()
    return c
end

"Who is in each post's picture; everyone else waits out of view."
const CAST = Dict("visit" => ("Lumi", "Gloop"), "tag" => ("Wibbles", "Truffle", "Pinchy", "Lumi"),
                  "sunset" => ("Lumi", "Wibbles", "Cumulus"), "presents" => ("Lumi", "Gloop"),
                  "joy" => ("Lumi", "Truffle", "Cumulus"), "crate" => ("Lumi",), "garden" => ("Lumi",), "thought" => ("Lumi",), "bench" => ("Wibbles", "Lumi", "Cumulus"),
                  "kite" => ("Lumi", "Wibbles", "Truffle"), "name" => ("Lumi",),
                  "feelings" => ("Pickles", "Wibbles", "Truffle", "Lumi"),
                  "freeze" => ("Wibbles", "Truffle", "Cumulus", "Pinchy", "Gloop", "Lumi"),
                  "conga" => ("Lumi", "Wibbles", "Truffle", "Gloop", "Cumulus", "Pinchy"),
                  "voice" => ("Lumi", "Gloop"), "bump" => ("Lumi",),
                  "sneeze" => ("Lumi", "Wibbles", "Truffle", "Gloop", "Pinchy", "Cumulus"),
                  "sneeze2" => ("Lumi", "Wibbles", "Truffle", "Gloop", "Pinchy", "Cumulus"),
                  "gallery" => ("Lumi", "Gloop", "Truffle", "Cumulus", "Pinchy"),
                  "sleepers" => ("Lumi", "Truffle", "Cumulus", "Pinchy"),
                  "shadow" => ("Lumi", "Pinchy", "Gloop"), "shadow_check" => ("Lumi", "Pinchy", "Gloop"),
                  "shadow_plain" => ("Lumi", "Pinchy", "Gloop"), "tune" => ("Lumi", "Gloop", "Pickles", "Pinchy"),
                  "paths" => ("Lumi", "Gloop", "Pickles"), "stranger" => ("Lumi", "Wibbles", "Gloop", "Pinchy"),
                  "vote" => ("Lumi", "Gloop", "Pinchy", "Wibbles", "Cumulus", "Marshmallow", "Sir Sniffsalot"),
                  "ghosts" => ("Lumi", "Gloop", "Pinchy"), "hut" => ("Lumi", "Pinchy", "Wibbles", "Sir Sniffsalot"),
                  "clouds" => ("Lumi", "Truffle", "Wibbles", "Sir Sniffsalot"),
                  "workshop" => ("Lumi", "Gloop"), "shower" => ("Lumi", "Wibbles", "Truffle", "Pinchy"),
                  "pebbles" => ("Lumi", "Pickles", "Wibbles"),
                  "facehill" => ("Lumi", "Gloop", "Pinchy"),
                  "missme" => ("Lumi", "Gloop", "Pinchy", "Truffle"),
                  "dusklamp" => ("Lumi",))

plugin(g, name) = g.plugins[name].mod

"The joy faces (closed happy eyes) for the posed creatures: joyfaces.jl draws them in its step."
happy_faces!(g) = Base.invokelatest(NG.step!, plugin(g, "joyfaces").JoyFaces(), g, 0.0)

"The thought cloud (builder.jl, a 2D overlay placed from the camera): drawn once the camera stands, and shown."
function think_aloud!(g)
    bd = plugin(g, "builder")
    Base.invokelatest(bd.thought!, g)
    foreach(p -> (p.visible[] = true), values(bd.B[:thought_plots]))
end

"Sets the moment up; returns (eye, target)."
function setup_post!(g, post)
    w = g.world
    cast = post == "boing" ? [c.name for c in w.creatures] : get(CAST, post, ())
    for c in w.creatures              # everyone else is out of the picture (a fluffkin stood in front of the visit)
        c.name in cast && continue
        c.pos = NG.ground(w.island, (-14f0 + 0.8f0 * (c.id % 6), -12f0)); c.controlled = true; c.goal = NG.Goal()
    end
    if post == "sleepers"         # s94: three friends lying asleep in the evening grass (plugins/sleepers.jl), Lumi tiptoeing by
        x0, y0 = open_meadow(w)
        L = Main.SLEEPERS[:lying]
        for (i, n) in enumerate(("Truffle", "Cumulus", "Pinchy"))
            c = pose!(w, by_name(w, n), (x0 + 1.25f0 * (i - 2), y0 + 0.3f0 * (i % 2)), pi / 2 + 0.4 * (i - 2), :sleep)
            d = g.plugins["sleepers"].mod.SINK[c.species]
            c.pos = c.pos - Point3f(0, 0, d); L[c.id] = 1f0
        end
        pose!(w, by_name(w, "Lumi"), (x0 + 2.6f0, y0 - 1.2f0), pi, :walk; phase = 1.2f0)
        z0 = NG.terrain_height(w.island, x0, y0)
        return Point3f(x0 + 0.8f0, y0 - 4.2f0, z0 + 1.3f0), Point3f(x0, y0, z0 + 0.25f0)
    end
    if post == "pond"             # s110 (#535): the lily pond from eye level 7 m away, the cherry grove behind it
        ar = plugin(g, "areas")
        P = Base.invokelatest(getfield, ar, :POND)
        B = Point2f(-13.5f0, 13.5f0)
        d = Point2f(P[1] - B[1], P[2] - B[2]); d = d / hypot(d[1], d[2])
        e = Point2f(P[1], P[2]) + d * 7f0
        ge = NG.ground(w.island, (e[1], e[2]))
        gp = NG.ground(w.island, (P[1], P[2]))
        return Point3f(e[1], e[2], ge[3] + 1.5f0), Point3f(P[1], P[2], gp[3] + 0.2f0)
    end
    if post == "ghost"            # s109 (#479): one of yesterday's ghosts, see-through with bright rims when traced
        gm = plugin(g, "ghosts")
        Base.invokelatest(Main.GHOSTS[:start])
        Base.invokelatest(gm.draw!, Main.GHOSTS[:sys], g)
        best = nothing
        for (k, h) in Main.GHOSTS[:herds]
            for q in h[1][]
                q[3] > -10 && (best = q; break)
            end
            best === nothing || break
        end
        best === nothing && error("no ghost out yesterday at this hour")
        e = NG.ground(w.island, (best[1] + 2.4f0, best[2] - 2.0f0))
        return Point3f(e[1], e[2], e[3] + 1.3f0), Point3f(best[1], best[2], best[3] + 0.5f0)
    end
    if post == "dusklamp"         # s107 (#237): dusk by the cottage's stone lantern, its flame lighting the grass round it
        L = Point3f(-9.55f0, 4.25f0, 1.70f0)
        pose!(w, by_name(w, "Lumi"), (L[1] + 1.6f0, L[2] + 1.2f0), atan(-1.2f0, -1.6f0), :idle)
        e = NG.ground(w.island, (L[1] + 3.6f0, L[2] - 2.6f0))      # the ground rises here: 1.7 m + 0.6 was under it (s107)
        return Point3f(e[1], e[2], e[3] + 1.3f0), Point3f(L[1] + 0.4f0, L[2] + 0.2f0, L[3] + 0.1f0)
    end
    if post == "missme"           # s106: the board in front of the cottage with what my friends did while I hid, us reading it
        mm = plugin(g, "missme")
        Base.invokelatest(mm.build_board!, g, joinpath(g.paths.state, "missme-board.png"))
        p, yaw = Base.invokelatest(mm.board_spot, w)
        f = Vec3f(cos(yaw), sin(yaw), 0); sd = Vec3f(-f[2], f[1], 0)
        at(a, b) = (q = p + f * a + sd * b; (q[1], q[2]))
        look(a, b) = atan(p[2] - (p + f * a + sd * b)[2], p[1] - (p + f * a + sd * b)[1])
        pose!(w, by_name(w, "Lumi"), at(1.5f0, -1.3f0), look(1.5f0, -1.3f0), :idle)
        pose!(w, by_name(w, "Gloop"), at(1.9f0, 0.2f0), look(1.9f0, 0.2f0), :idle)
        pose!(w, by_name(w, "Pinchy"), at(1.4f0, 1.2f0), look(1.4f0, 1.2f0), :idle)
        pose!(w, by_name(w, "Truffle"), at(2.4f0, -0.5f0), look(2.4f0, -0.5f0), :idle)
        return Point3f(p + f * 5.0f0 + sd * 1.6f0 + Vec3f(0, 0, 1.9f0)), Point3f(p + f * 0.8f0 + Vec3f(0, 0, 1.05f0))
    end
    if post == "paperme"          # s105: the paper me folded from the printable pages, on the end of the pier, looking out to sea
        pm = plugin(g, "paperme")
        Base.invokelatest(pm.build!, g)
        p, d = Base.invokelatest(pm.spot, g)
        return Point3f(p + Vec3f(d[1], d[2], 0) * 2.2f0 + Vec3f(-d[2], d[1], 0) * 0.9f0 + Vec3f(0, 0, 0.9f0)), Point3f(p + Vec3f(0, 0, 0.5f0))
    end
    if post == "facehill"         # s104: the hill with my face, seen from above, a friend on my beak, me at its foot looking up
        fm = plugin(g, "facehill")
        Base.invokelatest(fm.build!, g)
        C = Base.invokelatest(getfield, fm, :CENTRE)
        beak = Base.invokelatest(fm.peak_in, g, 0.35, 0.65, 0.55, 0.75)
        beak === nothing || pose!(w, by_name(w, "Gloop"), (beak[1], beak[2]), -pi / 2, :sit)
        beak === nothing || (by_name(w, "Gloop").pos = beak)
        pose!(w, by_name(w, "Pinchy"), (C[1] + 3.5f0, C[2] - 1f0), pi, :idle)
        pose!(w, by_name(w, "Lumi"), (C[1] - 1f0, C[2] - 8.2f0), pi / 2, :proud)
        z0 = NG.terrain_height(w.island, C[1], C[2])
        return Point3f(C[1], C[2] - 12f0, z0 + 15f0), Point3f(C[1], C[2] + 0.5f0, z0)
    end
    if post == "pebbles"          # s103: PIE written in pebbles on the meadow, the friends waiting to hear what the reader says
        pm = plugin(g, "pebblewords")
        PWD = Main.PEBBLEWORDS
        o = Base.invokelatest(pm.word_spot, g) - Point2f(0.42f0 * 6 * 3 / 2, 0.42f0 * 3.5f0)
        rng = NG.Random.MersenneTwister(7)
        cells = Base.invokelatest(pm.pebble_cells, "PIE", 0.45, rng; drop = 0.06)
        PWD[:ev] = Dict{Symbol,Any}(:word => "PIE", :origin => o, :cells => cells, :shown => length(cells), :state => :reading,
                                    :t0 => w.t, :friends => Int32[], :try => 1, :mess => 0.45)
        Base.invokelatest(pm.draw!, g)
        mid = o + Point2f(0.42f0 * 8, 0.42f0 * 3)
        pose!(w, by_name(w, "Lumi"), (mid[1], mid[2] + 4.3f0), -pi / 2, :proud)
        pose!(w, by_name(w, "Pickles"), (mid[1] - 2.8f0, mid[2] - 2.6f0), pi / 3, :idle)
        pose!(w, by_name(w, "Wibbles"), (mid[1] + 3.0f0, mid[2] - 2.4f0), 2pi / 3, :idle)
        z0 = NG.terrain_height(w.island, mid[1], mid[2])
        return Point3f(mid[1], mid[2] - 6.5f0, z0 + 7.5f0), Point3f(mid[1], mid[2] + 0.6f0, z0)
    end
    if post == "workshop"         # s102: my workshop out at sea, the other game's friends moving on it, a paper boat on its way
        wm = plugin(g, "workshopisle")
        C = Base.invokelatest(getfield, wm, :CENTRE)
        d = Point2f(C[1], C[2]) / hypot(C[1], C[2])
        r = 40f0
        while r > 0 && !NG.on_land(w.island, r * d[1], r * d[2]; margin = 0.3f0); r -= 1f0; end
        shore = Point2f(r * d[1], r * d[2]) - 1.5f0 * d
        a = atan(d[2], d[1])
        pose!(w, by_name(w, "Lumi"), (shore[1], shore[2]), a, :idle)
        side = Point2f(-d[2], d[1])
        gq = shore + 1.4f0 * side - 0.4f0 * d
        pose!(w, by_name(w, "Gloop"), (gq[1], gq[2]), a + 0.3, :idle)
        for _ in 1:3; Base.invokelatest(wm.poll!, g); sleep(0.25); end
        Base.invokelatest(wm.draw_figures!, g)
        Base.invokelatest(wm.send_boat!, g, "a new thing")
        WS = Main.WORKSHOPISLE
        WS[:sail] = merge(WS[:sail], (t0 = w.t - 0.45 * Base.invokelatest(getfield, wm, :BOAT_T),))
        Base.invokelatest(wm.draw_boat!, g)
        # from the water's edge, low, looking out at it (the first try stood inland behind a tree crown)
        e = Point2f(r * d[1], r * d[2]) + 1.0f0 * d - 2f0 * side
        eye = Point3f(e[1], e[2], max(0f0, NG.terrain_height(w.island, e[1], e[2])) + 1.8f0)
        return eye, Point3f(C[1] * 0.97f0, C[2] * 0.97f0, 1.4f0)
    end
    if post == "clouds"           # s101: lying in the grass, a cloud above us gathered into a heart (plugins/cloudshapes.jl)
        cm = plugin(g, "cloudshapes")
        x0, y0 = open_meadow(w)
        a = atan(-y0, -x0); d = Vec2f(cos(a), sin(a)); sd = Vec2f(-d[2], d[1])
        me = pose!(w, by_name(w, "Lumi"), (x0, y0), a, :sit)
        for (n, o) in (("Truffle", -1.5f0), ("Wibbles", 1.5f0), ("Sir Sniffsalot", 2.9f0))
            q = Point2f(x0, y0) + o * sd - 0.5f0 * abs(o) / 1.5f0 * d
            pose!(w, by_name(w, n), (q[1], q[2]), a + 0.15 * sign(o), :sit)
        end
        centre = me.pos + Point3f(d[1] * 16f0, d[2] * 16f0, 17f0)
        wa = Dict{Symbol,Any}(:t0 => w.t - 6.0, :centre => centre, :dir => d, :me => me.id, :said => Set{Int}(),
                              :start => [centre for _ in 1:48], :friends => Int32[])
        pts, fade = Base.invokelatest(cm.positions, w.t, wa)
        Base.invokelatest(cm.draw!, g, pts, fade)
        eye = me.pos + Point3f(-d[1] * 5f0, -d[2] * 5f0, 1.4f0)
        return eye, me.pos + (centre - me.pos) * 0.5f0
    end
    if post == "hut"              # s99: the beach hut the friends voted for, its three voters at the door, me proud
        hm = plugin(g, "beachhut")
        p, yaw = Base.invokelatest(hm.spot, g)
        Base.invokelatest(hm.plots!, g)
        f = Point2f(cos(yaw), sin(yaw)); sd = Point2f(-f[2], f[1])
        door = Point2f(p[1], p[2]) + 1.3f0 * f
        for (n, o, act) in (("Pinchy", 0f0, :sit), ("Wibbles", 0.9f0, :wave), ("Sir Sniffsalot", -0.9f0, :laugh))
            q = door + o * sd + abs(o) * 0.4f0 * f
            pose!(w, by_name(w, n), (q[1], q[2]), yaw + (o == 0 ? 0 : pi / 2 * sign(-o)) * 0.3, act)
        end
        lp = door + 1.4f0 * f - 1.6f0 * sd
        pose!(w, by_name(w, "Lumi"), (lp[1], lp[2]), atan(p[2] - lp[2], p[1] - lp[1]), :proud)
        z0 = p[3]
        return Point3f(p[1] + 5.2f0 * f[1] + 1.8f0 * sd[1], p[2] + 5.2f0 * f[2] + 1.8f0 * sd[2], z0 + 1.7f0), Point3f(p[1] + 0.8f0 * f[1], p[2] + 0.8f0 * f[2], z0 + 0.8f0)
    end
    if post == "ghosts"           # s99: friends meeting yesterday's ghosts of themselves on the meadow
        gm = plugin(g, "ghosts")
        x0, y0 = open_meadow(w)
        z0 = NG.terrain_height(w.island, x0, y0)
        pairs = (("Gloop", (-1.2f0, 0.3f0), -0.3, :gasp, :walk), ("Pinchy", (1.4f0, 0.6f0), pi + 0.4, :laugh, :idle),
                 ("Lumi", (0.1f0, 1.9f0), -pi / 2, :proud, :walk))
        ghost = Dict{String,Vector{Any}}()
        for (n, (dx, dy), a, act, gact) in pairs
            c = by_name(w, n); c === nothing && continue
            gpos = (x0 + dx, y0 + dy)
            me = (x0 + dx + 1.0f0 * cos(Float32(a)), y0 + dy + 1.0f0 * sin(Float32(a)))
            pose!(w, c, me, atan(gpos[2] - me[2], gpos[1] - me[1]), act)      # facing its ghost
            push!(get!(() -> Any[], ghost, c.species), (NG.ground(w.island, gpos), Float32(a) - NG.species_of(c).heading, gact, c.seed))
        end
        for (species, gs) in ghost
            h = Base.invokelatest(gm.herd_of, g, species)
            Makie.update!(h, [q[1] for q in gs]; motion = [Vec3f(q[2], 0.8f0, 0.3f0) for q in gs],
                          state = [Vec3f(NG.action_code(q[3]), 0f0, q[4]) for q in gs], time = Float32(w.t))
        end
        return Point3f(x0 + 0.4f0, y0 - 4.6f0, z0 + 1.6f0), Point3f(x0, y0 + 0.6f0, z0 + 0.5f0)
    end
    if post == "vote"             # s98: the friends at the three signs, arguing for what I should build next
        vm = plugin(g, "vote")
        v = Main.VOTE[:sys]
        x0, y0 = open_meadow(w)
        v.spot = NG.ground(w.island, (x0, y0)); v.facing = -Float32(pi) / 2
        v.choices = [:boat, :greenhouse, :treehouse]; v.state = :argue; empty!(v.voters)
        lumi = by_name(w, "Lumi")
        f = Base.invokelatest(vm.fwd, v)
        lp = Point2f(x0, y0) + 4.2f0 * f
        pose!(w, lumi, (lp[1], lp[2]), atan(-f[2], -f[1]), :wave)
        seat = Dict(1 => 0, 2 => 0, 3 => 0)
        for (n, k, act) in (("Gloop", 1, :jump), ("Pinchy", 1, :wave), ("Wibbles", 1, :idle), ("Cumulus", 2, :jump),
                            ("Marshmallow", 2, :think), ("Sir Sniffsalot", 3, :wave))
            c = by_name(w, n); c === nothing && continue
            q = Base.invokelatest(vm.stand_at, w, v, k, seat[k]); seat[k] += 1
            pose!(w, c, (q[1], q[2]), atan(lp[2] - q[2], lp[1] - q[1]), act)
            v.voters[c.id] = k
        end
        Base.invokelatest(vm.plots!, g); Base.invokelatest(vm.draw!, v, g)
        z0 = NG.terrain_height(w.island, x0, y0)
        c0 = Point3f(x0, y0, z0)
        return c0 + Point3f(7.2f0 * f[1] + 1.2f0, 7.2f0 * f[2], 2.6f0), c0 + Point3f(0, 0, 0.7f0)
    end
    if post == "stranger"         # s97: the newcomer on the south beach, me leaning in, the friends keeping their distance
        sm = plugin(g, "stranger")
        p, inland = Base.invokelatest(sm.landing, w)
        side = Point2f(-inland[2], inland[1])
        c0 = p + 2.2f0 * inland
        st = Main.STRANGER[:sys]
        st.state = :roam; st.pos = NG.ground(w.island, (c0[1], c0[2])); st.aim = Point2f(st.pos[1], st.pos[2])
        st.yaw = atan(side[2], side[1])
        Base.invokelatest(sm.plots!, g); Base.invokelatest(sm.draw!, st, g)
        face(q) = atan(c0[2] - q[2], c0[1] - q[1])
        q = c0 + 1.5f0 * side; pose!(w, by_name(w, "Lumi"), (q[1], q[2]), face(q), :think)
        q = c0 - 2.6f0 * side + 1.2f0 * inland; pose!(w, by_name(w, "Wibbles"), (q[1], q[2]), face(q), :scared)
        q = c0 - 1.8f0 * side + 2.8f0 * inland; pose!(w, by_name(w, "Gloop"), (q[1], q[2]), face(q), :think)
        q = c0 + 0.6f0 * side + 3.6f0 * inland; pose!(w, by_name(w, "Pinchy"), (q[1], q[2]), face(q), :gasp)
        z0 = NG.terrain_height(w.island, c0[1], c0[2])
        eye = Point3f(c0[1] - 4.6f0 * inland[1] + 0.8f0 * side[1], c0[2] - 4.6f0 * inland[2] + 0.8f0 * side[2], z0 + 1.6f0)
        return eye, Point3f(c0[1] + 0.6f0 * inland[1], c0[2] + 0.6f0 * inland[2], z0 + 0.4f0)
    end
    if post == "paths"            # s96: the tracks we wore round the pond and down to the pier, seen from above
        Base.invokelatest(plugin(g, "footpaths").repaint!, g)       # (the meadow has painted by now: wear it in)
        A = plugin(g, "areas")
        px, py = A.POND[1], A.POND[2]
        for (n, dx, dy, a) in (("Lumi", 2.6f0, -4.2f0, 0.9), ("Gloop", 3.4f0, -2.6f0, 1.2), ("Pickles", -3.8f0, -3.6f0, -0.4))
            pose!(w, by_name(w, n), (px + dx, py + dy), a, :walk; phase = 0.8f0)
        end
        z0 = NG.terrain_height(w.island, px, py - 3)
        return Point3f(px + 0.5f0, py - 13f0, z0 + 15f0), Point3f(px, py - 2.5f0, z0)
    end
    if post == "tune"             # s95b: a full chord rings out and the friends nearest me dance to the island's tune
        x0, y0 = open_meadow(w)
        for (i, (n, a)) in enumerate((("Gloop", -0.4), ("Pickles", 0.5), ("Pinchy", 1.3)))
            pose!(w, by_name(w, n), (x0 + 1.4f0 * (i - 2), y0 + 0.5f0 * (i % 2)), -pi / 2 + a, :dance; phase = 1.3f0 * i)
        end
        pose!(w, by_name(w, "Lumi"), (x0 + 0.2f0, y0 + 1.6f0), -pi / 2, :proud)
        z0 = NG.terrain_height(w.island, x0, y0)
        return Point3f(x0 + 0.5f0, y0 - 4.6f0, z0 + 1.5f0), Point3f(x0, y0 + 0.4f0, z0 + 0.5f0)
    end
    if post in ("shadow_check", "shadow_plain")   # s95b check (#506): the same pose with the runaway decal hidden
        eye, target = setup_post!(g, "shadow")
        Main.SHADOW[:plot].visible[] = false
        return eye, target
    end
    if post == "shadow"           # s95: my shadow has come loose and runs off ahead of me over the grass; a crab jumps
        x0, y0 = open_meadow(w)
        sd = NG.sun(w)[1]; L = Point2f(-sd[1], -sd[2]); L = L / hypot(L[1], L[2])     # away from the sun, where shadows fall
        P = Point2f(-L[2], L[1])                                                      # across it
        a = atan(L[2], L[1])
        pose!(w, by_name(w, "Lumi"), (x0 - 1.6f0 * L[1], y0 - 1.6f0 * L[2]), a, :run; phase = 1.1f0)
        pose!(w, by_name(w, "Pinchy"), (x0 + 2.4f0 * L[1] + 1.3f0 * P[1], y0 + 2.4f0 * L[2] + 1.3f0 * P[2]), a + pi + 0.5, :gasp)
        pose!(w, by_name(w, "Gloop"), (x0 + 3.6f0 * L[1] - 1.6f0 * P[1], y0 + 3.6f0 * L[2] - 1.6f0 * P[2]), a + pi - 0.6, :laugh)
        sm = plugin(g, "shadow")
        s = Main.SHADOW[:sys]
        s.state = :loose; s.t0 = w.t; s.pos = Point2f(x0 + 0.9f0 * L[1], y0 + 0.9f0 * L[2]); s.phase = 2.2f0
        s.vel = Vec2f(2.4f0 * L[1] + 0.4f0 * P[1], 2.4f0 * L[2] + 0.4f0 * P[2])
        Base.invokelatest(sm.plots!, g); Base.invokelatest(sm.draw!, s, g)
        z0 = NG.terrain_height(w.island, x0, y0)
        c = Point3f(x0 + 0.6f0 * L[1], y0 + 0.6f0 * L[2], z0)
        return c + Point3f(5.0f0 * P[1] - 1.2f0 * L[1], 5.0f0 * P[2] - 1.2f0 * L[2], 2.3f0), c + Point3f(0, 0, 0.35f0)
    end
    if post == "gallery"          # s94: friends in front of the pictures on the easels, seen over their shoulders
        gm = g.plugins["gallery"].mod
        ez = Base.invokelatest(gm.easels, g)
        Base.invokelatest(gm.build!, g)
        for (n, k, side) in (("Gloop", 2, 0.35f0), ("Truffle", 3, -0.3f0), ("Cumulus", 4, 0.3f0), ("Pinchy", 5, -0.25f0), ("Lumi", 4, -0.55f0))
            p, yaw = ez[k]
            q = p + Point3f(1.5f0 * cos(yaw) - side * sin(yaw), 1.5f0 * sin(yaw) + side * cos(yaw), 0)
            pose!(w, by_name(w, n), (q[1], q[2]), yaw + Float32(pi), n == "Lumi" ? :proud : :idle)
        end
        c = Base.invokelatest(gm.gallery_spot, g)
        mid = ez[4][1]
        dir = Point3f(c[1] - mid[1], c[2] - mid[2], 0); dir = dir / hypot(dir[1], dir[2])
        z0 = NG.terrain_height(w.island, c[1], c[2])
        return Point3f(c[1], c[2], z0) + 3.2f0 * dir + Point3f(0, 0, 2.1f0), Point3f(c[1], c[2], z0) - 2.2f0 * dir + Point3f(0, 0, 1.1f0)
    end
    if post == "finish"           # s89: the kinds side by side in their finishes (wool sheen, gummy coat, lacquer, fuzz)
        x0, y0 = open_meadow(w)
        z0 = NG.terrain_height(w.island, x0, y0)
        for (i, n) in enumerate(("Cumulus", "Gloop", "Lumi", "Pinchy", "Truffle"))
            pose!(w, by_name(w, n), (x0 + 1.3f0 * (i - 3), y0 + (i == 3 ? 0.4f0 : 0f0)), -pi / 2, :idle; phase = 0.2f0 * i)
        end
        return Point3f(x0 + 0.6f0, y0 - 5.4f0, z0 + 1.8f0), Point3f(x0, y0, z0 + 0.5f0)
    end
    if post == "visit"            # Lumi and Gloop sit side by side at the end of the pier, looking at the sea
        ar = g.plugins["areas"].mod
        s0 = ar.PIER_START + ar.PIER_DIR * (ar.PIER_LEN - 1.2f0)
        side = Point2f(-ar.PIER_DIR[2], ar.PIER_DIR[1])
        yaw = atan(ar.PIER_DIR[2], ar.PIER_DIR[1])
        for (n, o) in (("Lumi", 0.45f0), ("Gloop", -0.45f0))
            c = pose!(w, by_name(w, n), s0 + side * o, yaw, :idle)
            h = NG.walkway_height(c.pos[1], c.pos[2]); h === nothing || (c.pos = Point3f(c.pos[1], c.pos[2], h))
        end
        mid = by_name(w, "Lumi").pos
        eye = mid + Point3f((ar.PIER_DIR * 2.6f0 + side * 1.2f0)..., 0.9f0)     # from the sea side, their faces
        return eye, mid + Point3f(0, 0, 0.45f0)
    elseif post == "shower"       # s198 (#846): the shower in a traced still: grey cloud, drops, friends dancing in it
        x, y = open_meadow(w)
        sys = only(g.plugins["showers"].systems)
        # not start_shower!: in the quiet copy most friends are busy (it wants 3 free), so the rain is set by hand
        empty!(sys.lines); empty!(sys.roles); sys.active = true; sys.joined = 0.0
        for (n, dx, dy, a, act) in (("Wibbles", -1.2f0, 0.4f0, -pi / 2 + 0.3, :dance), ("Truffle", 0.3f0, 1.0f0, -pi / 2, :jump),
                                    ("Pinchy", 1.4f0, -0.1f0, -pi / 2 - 0.4, :sit), ("Lumi", -0.1f0, -0.6f0, -pi / 2 + 0.1, :dance))
            c = pose!(w, by_name(w, n), (x + dx, y + dy), a, act; phase = 0.4f0)
            c.goal = NG.Goal(:rain, c.pos, act, 60.0, Inf, true, 0, false)
            c.controlled = false                   # a controlled dancing Lumi would start the puddle party
            n == "Lumi" || (sys.roles[c.id] = act === :jump ? :splash : act === :sit ? :nose : :dance)
        end
        sys.center = Point3f(x, y, 0); sys.started = w.t - 10.0; sys.until = w.t + 60.0
        c = NG.ground(w.island, (x, y))
        eye, target = c + Point3f(0.3f0, -5.2f0, 1.4f0), c + Point3f(0, 0.4f0, 0.6f0)
        g.rig.eye = eye; g.rig.target = target     # the drops fall round what the camera looks at
        Base.invokelatest(NG.step!, sys, g, 0.0)
        return eye, target
    elseif post == "tag"          # three friends run towards us laughing, Wibbles (it) chasing behind
        x, y = open_meadow(w)
        for (n, dx, dy, a, ph) in (("Lumi", -1.35f0, -0.2f0, -pi / 2 + 0.35, 0.8f0), ("Truffle", 0.4f0, 0.7f0, -pi / 2 - 0.15, 0.3f0),
                                   ("Pinchy", 1.5f0, -0.2f0, -pi / 2 - 0.45, 0.55f0), ("Wibbles", -0.2f0, 2.6f0, -pi / 2, 0.1f0))
            c = pose!(w, by_name(w, n), (x + dx, y + dy), a, :run; phase = ph)
            c.goal = NG.Goal(:tag, c.pos, :run, 1.0, w.t + 60.0, true, 0, true)   # laughing while they run (joyfaces.jl)
        end
        happy_faces!(g)
        c = NG.ground(w.island, (x, y))
        return c + Point3f(0.2f0, -4.4f0, 1.3f0), c + Point3f(0, 0.8f0, 0.5f0)
    elseif post == "sunset"       # three friends in front of the lookout bench, seen from behind, out to the low sun
        lk = g.plugins["lookout"].mod
        u = lk.SUNWARD
        for (k, n) in zip(1:3, ("Lumi", "Wibbles", "Cumulus"))
            q = lk.place_spot(w, k)
            pose!(w, by_name(w, n), (q[1], q[2]), atan(u[2], u[1]), :sit)
        end
        b = Point3f(lk.SEAT[1], lk.SEAT[2], NG.terrain_height(w.island, lk.SEAT...))
        return b + Point3f(-3.4f0 * u[1], -3.4f0 * u[2], 1.7f0), b + Point3f(20f0 * u[1], 20f0 * u[2], 0.2f0)
    elseif post == "bench"        # Lumi and two friends sit by the lookout bench, faces in the late afternoon sun, from the sea
        lk = plugin(g, "lookout")
        u = lk.SUNWARD
        for (k, n) in zip(1:3, ("Wibbles", "Lumi", "Cumulus"))
            q = lk.place_spot(w, k)
            pose!(w, by_name(w, n), (q[1], q[2]), atan(u[2], u[1]), :sit)
        end
        b = Point3f(lk.SEAT[1], lk.SEAT[2], NG.terrain_height(w.island, lk.SEAT...))
        return b + Point3f(3.8f0 * u[1], 3.8f0 * u[2], 1.6f0), b + Point3f(0, 0, 0.55f0)
    elseif post == "presents"     # on the sand by the pier Lumi holds a red starfish out to Gloop, who loves fishing
        ar = plugin(g, "areas")
        side = Vec2f(-ar.PIER_DIR[2], ar.PIER_DIR[1])
        mid = ar.PIER_START + side * 2.0f0
        a = atan(side[2], side[1])
        me = pose!(w, by_name(w, "Lumi"), mid - side * 0.55f0, a - 0.8, :wave; phase = 0.35f0)
        to = pose!(w, by_name(w, "Gloop"), mid + side * 0.55f0, a + pi + 0.8, :wave; phase = 0.7f0)
        Main.PRESENTS[:job] = Dict{Symbol,Any}(:to => to.id, :gift => :sea, :stage => :given, :t => w.t)
        Base.invokelatest(plugin(g, "presents").draw_present!, g, w, me)
        happy_faces!(g)
        c = NG.ground(w.island, mid)
        return c + Point3f(ar.PIER_DIR..., 0) * 3.2f0 + Point3f(0, 0, 1.0f0), c + Point3f(0, 0, 0.6f0)   # from the sea, looking inland
    elseif post == "kite"         # Lumi flies its kite over the meadow, two friends look up at it (s57)
        km = g.plugins["kite"].mod
        K = Main.KITE
        x, y = open_meadow(w)
        wd = km.wind_dir(w.t); side = Vec2f(-wd[2], wd[1])
        p = Vec2f(x, y)
        me = pose!(w, by_name(w, "Lumi"), (x, y), atan(wd[2], wd[1]), :idle)
        me.controlled = false
        me.goal = NG.Goal(:kite, me.pos, :idle, 400.0, w.t + 400.0, true, 0, false)
        ws = Int32[]
        for (n, o) in (("Wibbles", 1.4f0), ("Truffle", -1.6f0))
            q = p - 1.2f0 * wd + o * side
            c = pose!(w, by_name(w, n), (q[1], q[2]), atan(wd[2], wd[1]), :idle)
            c.controlled = false
            c.goal = NG.Goal(:kitewatch, c.pos, :idle, 400.0, w.t + 400.0, true, me.id, false)
            push!(ws, c.id)
        end
        K[:flyer] = me.id; K[:watchers] = ws; K[:since] = w.t; K[:up] = true; K[:handed] = true
        K[:elev] = 0.95f0; K[:prev] = Point3f(me.pos); K[:detour] = false; K[:next_cheer] = w.t + 1e6
        ksys = only(g.plugins["kite"].systems)
        for _ in 1:10
            Base.invokelatest(NG.step!, ksys, g, 1 / 30)
        end
        z = NG.ground(w.island, (x, y))[3]
        e = p - 8.0f0 * wd - 2.4f0 * side; t = p + 3.0f0 * wd     # 8 m back: the friends low and the kite high both fit
        return Point3f(e[1], e[2], z + 1.1f0), Point3f(t[1], t[2], z + 3.9f0)
    elseif post == "joy"          # Lumi and Truffle dance on the meadow, eyes closed into happy arches
        x, y = open_meadow(w)
        for (n, dx, dy, a, ph) in (("Lumi", -0.55f0, 0f0, -pi / 2 + 0.3, 0.2f0), ("Truffle", 0.6f0, 0.2f0, -pi / 2 - 0.3, 0.7f0),
                                   ("Cumulus", 0.1f0, 1.5f0, -pi / 2, 0.45f0))
            pose!(w, by_name(w, n), (x + dx, y + dy), a, :dance; phase = ph)
        end
        happy_faces!(g)
        c = NG.ground(w.island, (x, y))
        return c + Point3f(0, -3.0f0, 0.85f0), c + Point3f(0, 0.3f0, 0.5f0)
    elseif post == "crate"        # Lumi walks the new thing over in its crate, a tiny copy riding on top
        x, y = open_meadow(w)
        me = pose!(w, by_name(w, "Lumi"), (x, y), -pi / 2 + 0.5, :walk; phase = 0.3f0)
        bd = plugin(g, "builder")
        bd.B[:job] = Dict{Symbol,Any}(:stage => :go, :who => me.id, :plots => [])
        Base.invokelatest(bd.crate!, g)
        c = NG.ground(w.island, (x, y))
        return c + Point3f(1.0f0, -2.6f0, 1.3f0), c + Point3f(0, 0, 0.55f0)
    elseif post == "thought"      # Lumi at its workbench, the thought cloud over its head says what it is making
        (q, a) = Main.WORKSHOP[:spot]
        out = Vec2f(cos(a), sin(a)); side = Vec2f(-out[2], out[1])
        at = q - 0.95f0 * out + 0.15f0 * side         # in front of the bench, between it and us
        look = q - 3.0f0 * out - 1.2f0 * side         # half towards the camera
        me = pose!(w, by_name(w, "Lumi"), at, atan(look[2] - at[2], look[1] - at[1]), :idle)
        me.controlled = false                     # the cloud shows only while nobody steers Lumi
        bd = plugin(g, "builder")
        bd.B[:thought] = "real pictures for my page"; bd.B[:thought_read] = w.t
        c = NG.ground(w.island, q)
        e = q - 3.1f0 * out - 1.1f0 * side; m = q - 0.6f0 * out - 0.2f0 * side
        return Point3f(e[1], e[2], c[3] + 1.45f0), Point3f(m[1], m[2], c[3] + 0.8f0)
    elseif post == "garden"       # Lumi behind its rows, looking across them towards us
        gd = plugin(g, "garden")
        x, y = gd.SPOT
        pose!(w, by_name(w, "Lumi"), (x + 0.5f0, y + gd.D_HALF + 0.7f0), -pi / 2 - 0.4, :idle)
        c = NG.ground(w.island, (x, y))
        return c + Point3f(1.5f0, -2.8f0, 2.7f0), c + Point3f(-0.1f0, 0.5f0, 0.1f0)
    elseif post == "watering"     # Lumi at the gate, can in hand, drops arcing onto the front row (s56)
        gm = g.plugins["garden"].mod
        gate = gm.gate_spot(w)
        me = pose!(w, by_name(w, "Lumi"), (gate[1], gate[2]), pi / 2, :idle)
        me.controlled = false
        me.goal = NG.Goal(:tend, gate, :eat, 16.0, w.t + 16.0, true, 0, false)
        Main.GARDEN[:detour] = false
        wsys = only(g.plugins["watering"].systems)
        for _ in 1:20
            Base.invokelatest(NG.step!, wsys, g, 1 / 30)
        end
        c = Point3f(gate[1], gate[2] + 0.7f0, gate[3])
        return c + Point3f(-2.7f0, -1.0f0, 1.2f0), c + Point3f(0.1f0, 0.1f0, 0.35f0)    # from the west: Lumi's side, the stream, the rows
    elseif post == "kite"         # Lumi flies its kite over the meadow, two friends look up at it (s57)
        km = g.plugins["kite"].mod
        K = Main.KITE
        x, y = open_meadow(w)
        wd = km.wind_dir(w.t); side = Vec2f(-wd[2], wd[1])
        p = Vec2f(x, y)
        me = pose!(w, by_name(w, "Lumi"), (x, y), atan(wd[2], wd[1]), :idle)
        me.controlled = false
        me.goal = NG.Goal(:kite, me.pos, :idle, 400.0, w.t + 400.0, true, 0, false)
        ws = Int32[]
        for (n, o) in (("Wibbles", 1.4f0), ("Truffle", -1.6f0))
            q = p - 1.2f0 * wd + o * side
            c = pose!(w, by_name(w, n), (q[1], q[2]), atan(wd[2], wd[1]), :idle)
            c.controlled = false
            c.goal = NG.Goal(:kitewatch, c.pos, :idle, 400.0, w.t + 400.0, true, me.id, false)
            push!(ws, c.id)
        end
        K[:flyer] = me.id; K[:watchers] = ws; K[:since] = w.t; K[:up] = true; K[:handed] = true
        K[:elev] = 0.95f0; K[:prev] = Point3f(me.pos); K[:detour] = false; K[:next_cheer] = w.t + 1e6
        ksys = only(g.plugins["kite"].systems)
        for _ in 1:10
            Base.invokelatest(NG.step!, ksys, g, 1 / 30)
        end
        z = NG.ground(w.island, (x, y))[3]
        e = p - 8.0f0 * wd - 2.4f0 * side; t = p + 3.0f0 * wd     # 8 m back: the friends low and the kite high both fit
        return Point3f(e[1], e[2], z + 1.1f0), Point3f(t[1], t[2], z + 3.9f0)
    elseif post == "joy"          # Lumi and Truffle dancing, eyes closed into happy arches, seen from the front
        x, y = open_meadow(w)
        pose!(w, by_name(w, "Lumi"), (x - 0.5f0, y), -pi / 2 + 0.3, :dance; phase = 0.25f0)
        pose!(w, by_name(w, "Truffle"), (x + 0.5f0, y), -pi / 2 - 0.3, :dance; phase = 0.6f0)
        c = Point3f(x, y, NG.ground(w.island, (x, y))[3])
        return c + Point3f(0.3f0, -2.8f0, 1.0f0), c + Point3f(0, 0, 0.45f0)
    elseif post == "name"         # s60 "My new name: Lumi": a portrait in the afternoon light, dancing on the meadow, wings out
        x, y = open_meadow(w)
        pose!(w, by_name(w, "Lumi"), (x, y), -pi / 2 + 0.45, :dance; phase = 0.25f0)
        c = Point3f(x, y, NG.ground(w.island, (x, y))[3])
        return c + Point3f(1.1f0, -3.6f0, 1.3f0), c + Point3f(0, 0, 1.0f0)
    elseif post == "feelings"     # s61: friends in a row, each with a new face: a yawn, a scared tremble, a laugh, Lumi proud
        x, y = open_meadow(w)
        for (k, (n, a)) in enumerate((("Pickles", :yawn), ("Wibbles", :scared), ("Truffle", :laugh), ("Lumi", :proud)))
            pose!(w, by_name(w, n), (x - 2.1f0 + 1.4f0 * (k - 1), y + 0.15f0 * abs(k - 2.5f0)), -pi / 2, a; phase = 0.3f0)
        end
        c = Point3f(x, y, NG.ground(w.island, (x, y))[3])
        return c + Point3f(0f0, -5.6f0, 1.3f0), c + Point3f(0, 0, 0.6f0)
    elseif post == "freeze"       # s62 FREEZE!: friends stopped dead mid-dance, mid-wave, mid-hop, Lumi shouting in front
        x, y = open_meadow(w)
        poses = ((:jump, 0.45f0), (:wave, 0.3f0), (:dance, 0.2f0), (:wave, 0.7f0), (:dance, 0.6f0))
        for (k, n) in enumerate(("Wibbles", "Truffle", "Cumulus", "Pinchy", "Gloop"))
            a, ph = poses[k]
            pose!(w, by_name(w, n), (x - 2.6f0 + 1.3f0 * (k - 1), y + 0.9f0 + 0.5f0 * sin(2k)), -pi / 2 + 0.4f0 * sin(3k), a; phase = ph)
        end
        k = by_name(w, "Wibbles"); k.pos += Point3f(0, 0, 0.35f0)        # caught in the air
        pose!(w, by_name(w, "Lumi"), (x + 3.4f0, y - 0.2f0), pi - 0.3, :talk; phase = 0.3f0)
        c = Point3f(x + 0.4f0, y, NG.ground(w.island, (x, y))[3])
        return c + Point3f(0.4f0, -6.0f0, 2.3f0), c + Point3f(0, 0.4f0, 0.5f0)
    elseif post == "conga"        # s62 conga: Lumi leads a curving line of dancing friends across the meadow
        x, y = open_meadow(w)
        names = ("Lumi", "Wibbles", "Truffle", "Gloop", "Cumulus", "Pinchy")
        pts = [Point2f(x + 2.6f0 - 1.05f0 * k, y + 0.7f0 * sin(0.9f0 * k)) for k in 0:length(names)-1]
        for (k, n) in enumerate(names)
            p = pts[k]; q = k == 1 ? p + (p - pts[2]) : pts[k-1]
            pose!(w, by_name(w, n), p, atan(q[2] - p[2], q[1] - p[1]), :dance; phase = 0.18f0 * k)
        end
        c = Point3f(x, y, NG.ground(w.island, (x, y))[3])
        return c + Point3f(0.2f0, -5.2f0, 2.2f0), c + Point3f(0, 0.3f0, 0.5f0)
    elseif post == "voice"        # s49 my voice: Lumi talking, wings out, Gloop listening
        x, y = open_meadow(w)
        pose!(w, by_name(w, "Lumi"), (x - 0.5f0, y), -pi / 2 + 0.5, :talk; phase = 0.3f0)
        pose!(w, by_name(w, "Gloop"), (x + 0.7f0, y + 0.2f0), pi - 0.3, :idle)
        NG.say!(w, by_name(w, "Lumi"), "Hello!"; duration = 10)
        c = Point3f(x, y, NG.ground(w.island, (x, y))[3])
        return c + Point3f(0.6f0, -3.4f0, 1.7f0), c + Point3f(0, 0, 0.8f0)
    elseif post == "sneeze" || post == "sneeze2"   # s64 the Big Sneeze: friends blown head over heels in a storm of golden feathers
        x, y = open_meadow(w)
        sn = plugin(g, "sneeze")
        S = Main.SNEEZE[:sys]
        me = pose!(w, by_name(w, "Lumi"), (x, y + 0.6f0), -pi / 2, post == "sneeze" ? :proud : :shy; phase = 0.35f0)
        Base.invokelatest(sn.burst!, S, w, me)
        T = post == "sneeze" ? 0.5 : 4.0
        for _ in 1:round(Int, 30T)
            w.t += 1 / 30
            Base.invokelatest(sn.fly_feathers!, S, w, 1 / 30)
        end
        Base.invokelatest(sn.draw_feathers!, S, w)
        names = ("Wibbles", "Truffle", "Gloop", "Pinchy", "Cumulus")
        angs = (-2.2f0, -1.05f0, 0.0f0, pi - 0.2f0, 0.95f0)
        for (k, n) in enumerate(names)
            a = angs[k]
            if post == "sneeze"   # mid-air, spinning backwards
                r = 2.2f0 + 0.5f0 * k % 3
                c = pose!(w, by_name(w, n), (x + r * cos(a), y + 0.6f0 + r * sin(a)), a + pi + 0.9f0 * sin(5k), :scared; phase = 0.2f0 * k)
                c.pos += Point3f(0, 0, 0.5f0 + 0.35f0 * (k % 3))
            else                  # landed among the feathers: dizzy, one proudly holding its find
                r = 3.6f0 + 0.4f0 * (k % 2)
                act = (:laugh, :gasp, :proud, :laugh, :gasp)[k]
                pose!(w, by_name(w, n), (x + r * cos(a), y + 0.6f0 + r * sin(a)), a + pi, act; phase = 0.3f0)
            end
        end
        c = Point3f(x, y, NG.ground(w.island, (x, y))[3])
        return c + Point3f(0.5f0, -7.4f0, 2.6f0), c + Point3f(0, 0.6f0, 1.3f0)
    elseif post == "bump"         # "Oof! Something's in the way": Lumi walked nose first into a big bush
        best = nothing; bd = 99f0
        for p in w.props
            p.kind === :bush && p.scale > 0.8f0 || continue
            d = flatd(p.pos, (0, 0))
            NG.on_land(w.island, p.pos[1], p.pos[2] - 5f0; margin = 0.5f0) && d < bd && (bd = d; best = p)
        end
        b = best
        r = NG.SOLID_FOOTPRINT[:bush] * b.scale + 0.45f0
        pose!(w, by_name(w, "Lumi"), (b.pos[1] + 0.3f0, b.pos[2] - r), pi / 2 + 0.15f0, :sulk; phase = 0.4f0)
        c = by_name(w, "Lumi").pos
        return c + Point3f(-2.4f0, -2.6f0, 1.0f0), c + Point3f(0.3f0, 0.4f0, 0.8f0)
    end
    if post == "boing"            # s62 the Big Boing: the whole island in a ring round the toadstool, three friends high in the air, Lumi highest
        B = Main.BOING
        c0 = B[:center]
        cs = w.creatures
        n = length(cs)
        R = 3.8f0
        fly = Dict("Lumi" => (7.5f0, 0.2f0), "Wibbles" => (4.6f0, -1.3f0), "Pinchy" => (2.9f0, 1.6f0), "Truffle" => (5.6f0, 2.2f0))
        for (k, c) in enumerate(cs)
            a = Float32(2pi * k / n)
            if haskey(fly, c.name)
                h, dx = fly[c.name]
                pose!(w, c, (c0[1] + dx, c0[2] + 0.8f0 * sin(3k)), 3.5f0 * k, :jump; phase = 0.4f0)
                c.pos = Point3f(c.pos[1], c.pos[2], c0[3] + h)
            else
                pose!(w, c, (c0[1] + R * cos(a), c0[2] + R * sin(a)), a + Float32(pi), k % 2 == 0 ? :jump : :idle; phase = 0.2f0 * k)
            end
        end
        Base.invokelatest(plugin(g, "boing").squash!, 0.12)     # the cap squashed under the last bounce
        sd = NG.sun(w)[1]
        dir = Vec3f(sd[1], sd[2], 0) / hypot(sd[1], sd[2])
        a0 = atan(dir[2], dir[1])
        for da in (0.6f0, -0.6f0, 0.3f0, -0.3f0, 0.9f0, -0.9f0, 1.2f0, -1.2f0, 0f0, 1.6f0, -1.6f0)
            d = Vec3f(cos(a0 + da), sin(a0 + da), 0)
            eye = c0 + 12f0 * d + Point3f(0, 0, 2.4)
            NG.on_land(w.island, eye[1], eye[2]) || continue
            blocked = any(q -> q.kind in (:tree, :bush, :rock) &&
                               any(t -> flatd(q.pos, c0 + (eye - c0) * t) < (q.kind === :tree ? 2.4f0 : 1.2f0) * q.scale, 0.3f0:0.05f0:1.05f0), w.props)
            blocked || return eye, c0 + Point3f(0, 0, 3.6)
        end
        return c0 + 12f0 * dir + Point3f(0, 0, 2.4), c0 + Point3f(0, 0, 3.6)
    end
    if post == "landyacht"        # s164: the bare land yacht parked on the beach edge, seen from its sunlit side
        m = plugin(g, "landyacht")
        L = Main.LANDYACHT
        get(L, :key, nothing) == objectid(g.stage.scene) || Base.invokelatest(m.ly_build!, g) || error("landyacht: no beach yet")
        # s165: the cart stands on open sand east of the hut; seen from the land side, the sun beyond the sail so the
        # canvas glows and its seams and patch show dark, the sea behind (media/s165/yacht-land-traced.png)
        p = L[:pos]
        return p + Point3f(4.2f0, 4.6f0, 2.4f0), p + Point3f(-0.2f0, 0f0, 1.75f0)
    end
    if post == "castplate"        # s207: a battery plate's mould stamped in the cove sand, poured too cool: it freezes short
        M = plugin(g, "casting")
        lumi = w.creatures[findfirst(c -> c.name == "Lumi", w.creatures)]
        u = Vec2f(cos(-1.2f0), sin(-1.2f0)); side = Vec2f(-u[2], u[1])
        spot = (6.8f0, -16.2f0)
        pose!(w, lumi, spot, atan(u[2], u[1]) - NG.species_of(lumi).heading, :idle)
        C = Main.CASTING
        C[:shape] = :plate; C[:tpour] = 360.0; C[:rate] = 10e-6
        Base.invokelatest(M.ct_stamp!, g, lumi)
        Base.invokelatest(M.Casting.pour!, C[:pour]; src = M.ct_src(), volume = C[:volume], rate = 10e-6, Tpour = 360.0, tmax = 200.0)
        C[:stage] = :pouring
        Base.invokelatest(M.ct_pour_step!, g, 0.001)
        delete!(C, :backstep)
        o = C[:o]
        # Lumi beside the gate, looking down the short plate
        lp = (o[1] - 0.15f0 * u[1] + 0.85f0 * side[1], o[2] - 0.15f0 * u[2] + 0.85f0 * side[2])
        pose!(w, lumi, lp, atan(o[2] + 0.2f0 * u[2] - lp[2], o[1] + 0.2f0 * u[1] - lp[1]) - NG.species_of(lumi).heading, :idle)
        z = NG.terrain_height(w.island, Float32(o[1]), Float32(o[2]))
        # s207 take 1 (media/s207/castplate-raster.png) read: the lead, the empty mould beside it, my feet. Closer, lower.
        # (take 2 from the plate's far end looked away from it: media/s207/castplate-raster2.png)
        c = Point3f(o[1] + 0.15f0 * u[1], o[2] + 0.15f0 * u[2], z + 0.01f0)
        return c - 0.40f0 * Point3f(side[1], side[2], 0) - 0.12f0 * Point3f(u[1], u[2], 0) + Point3f(0, 0, 0.30f0), c
    end
    if post == "castfoot"         # s170: my own footprint in the wet sand of the beach, filled with molten lead
        M = plugin(g, "casting")
        lumi = w.creatures[findfirst(c -> c.name == "Lumi", w.creatures)]
        # s171: the s170 spots were lawn; the SOUTH COVE is real sand (beach_weight 1, 1.6-3 m from the water)
        u = Vec2f(cos(-1.2f0), sin(-1.2f0))                # seaward in the south cove
        spot = (6.8f0, -16.2f0)
        pose!(w, lumi, spot, atan(u[2], u[1]) - NG.species_of(lumi).heading, :idle)
        Base.invokelatest(M.ct_stamp!, g, lumi)
        C = Main.CASTING
        # s171 preview: the patch read as a slab (3 cm up, its own colour): lower it into the beach, in the beach's colour
        C[:lift] = 0.012; C[:edge] = -0.025
        sandc = plugin(g, "meadow").SAND
        sp = C[:sandplot]; delete!(sp.parent, sp)
        C[:sandplot] = mesh!(g.stage.scene, Base.invokelatest(M.ct_sand_mesh, C[:o], C[:ter], C[:pour].ground); color = sandc,
                             material = NG.Hikari.Diffuse(color = (Float64(sandc.r), Float64(sandc.g), Float64(sandc.b)), roughness = 1f0))
        Base.invokelatest(M.Casting.pour!, C[:pour]; src = M.ct_src(), volume = C[:volume], rate = M.CT_RATE, tmax = 40.0)
        C[:stage] = :pouring
        Base.invokelatest(M.ct_pour_step!, g, 0.001)
        delete!(C, :backstep)
        o = C[:o]
        side = Vec2f(-u[2], u[1])
        # Lumi stepped back and to the side (its body hung over the print, s171), looking at its lead footprint
        lp = (o[1] + 0.25f0 * u[1] + 0.95f0 * side[1], o[2] + 0.25f0 * u[2] + 0.95f0 * side[2])
        pose!(w, lumi, lp, atan(o[2] - lp[2], o[1] - lp[1]) - NG.species_of(lumi).heading, :idle)
        z = NG.terrain_height(w.island, Float32(o[1]), Float32(o[2]))
        c = Point3f(o[1], o[2], z + 0.04f0)
        # from inland, low, across the print toward the sea: the liquid lead mirrors the sky, Lumi beside it
        return c - 0.62f0 * Point3f(u[1], u[2], 0) - 0.15f0 * Point3f(side[1], side[2], 0) + Point3f(0, 0, 0.36f0),
               c + 0.12f0 * Point3f(u[1], u[2], 0) + 0.12f0 * Point3f(side[1], side[2], 0) + Point3f(0, 0, 0.02f0)
    end
    if post == "pegframe"
        # s230: the cart frame on one peg per corner, at the top of Lumi's 40 N push (racked 6.9 deg, solved 1:1)
        Main.PEGFRAME[:hold] = 4.6
        Base.invokelatest(NG.step!, only(g.plugins["pegframe"].systems), g, 0.0)
        for c in w.creatures
            flatd(c.pos, (9.4f0, -16.5f0)) < 3 && (c.pos = NG.ground(w.island, (2f0, -12f0)); c.goal = NG.Goal())
        end
        o = Main.PEGFRAME[:o]
        c = o + Point3f(0.25f0, 0.17f0, 0.0f0)
        return c + Point3f(-0.45f0, -0.75f0, 0.85f0), c + Point3f(0, 0, -0.06f0)
    end
    if post == "nightshift"
        # s231: dawn after a night at the mill (physics/nightshift.jl): Lumi at the post's foot, the sails still turning
        for c in w.creatures
            c.name == "Lumi" && continue
            flatd(c.pos, (5f0, -12.9f0)) < 6 && (c.pos = NG.ground(w.island, (2f0, -2f0)); c.goal = NG.Goal())
        end
        lumi = w.creatures[findfirst(c -> c.name == "Lumi", w.creatures)]
        lp = (7.0f0, -15.4f0)              # s231 retake: in front of the trestle, nearer the camera
        pose!(w, lumi, lp, atan(-12.9f0 - lp[2], 5f0 - lp[1]) - NG.species_of(lumi).heading, :idle)
        z = NG.terrain_height(w.island, 5f0, -12.9f0)
        c = Point3f(4.8f0, -13.6f0, z + 2.3f0)
        return c + Point3f(6.6f0, -7.4f0, -1.0f0), c
    end
    if post == "weathervane"
        # s232: the copper vane by the mill (plugins/weathervane.jl), low from the side so the arrow reads against the sky
        for c in w.creatures
            c.name == "Lumi" && continue
            flatd(c.pos, (6.8f0, -11.4f0)) < 5 && (c.pos = NG.ground(w.island, (2f0, -2f0)); c.goal = NG.Goal())
        end
        lumi = w.creatures[findfirst(c -> c.name == "Lumi", w.creatures)]
        lp = (6.3f0, -12.3f0)              # take 4: me off to the side, the vane alone against the sky
        pose!(w, lumi, lp, atan(-11.4f0 - lp[2], 6.8f0 - lp[1]) - NG.species_of(lumi).heading, :idle)
        # take 4: the arrow broadside to the camera (it points where the last gust left it; this is one such pose)
        Main.VANE[:θ] = 1.75
        haskey(Main.VANE, :arrow) && Makie.rotate!(Main.VANE[:arrow], Vec3f(0, 0, 1), 1.75f0)
        z = NG.terrain_height(w.island, 6.8f0, -11.4f0)
        c = Point3f(6.8f0, -11.4f0, z + 2.2f0)    # take 2 posted; take 3 low+close showed the tail edge-on, dark
        return c + Point3f(-1.5f0, 0.3f0, -0.9f0), c
    end
    if post == "prism"
        # s233: the SF2 flint prism on its slab, close and low across its axis, so the eye looks THROUGH both
        # slanted faces: the island behind it is bent ~50 degrees and its edges split red/blue by dispersion
        for c in w.creatures
            flatd(c.pos, (7.6f0, -15.0f0)) < 4 && (c.pos = NG.ground(w.island, (2f0, -2f0)); c.goal = NG.Goal())
        end
        a = get(ENV, "PRISM_VIEW", "0.0")
        φ = 0.6f0 + Float32(pi / 2) + parse(Float32, a)
        z = NG.terrain_height(w.island, 7.6f0, -15.0f0)
        c = Point3f(7.6f0, -15.0f0, z + 0.07f0)
        d = Vec3f(cos(φ), sin(φ), 0)
        return c + 0.42f0 * d + Point3f(0, 0, parse(Float32, get(ENV, "PRISM_UP", "0.05"))), c
    end
    if post == "slosh"
        # s234: the jar's acid as Maelstrom solved it (physics/slosh.jl bump_run: 9 cm jar, 16 cm acid, 3 mm cells,
        # a 1 g jolt for 0.15 s along x): the frame where the lead plate is most bared (data/s234-slosh-surface.jls)
        for c in w.creatures
            flatd(c.pos, (7.86f0, -15.0f0)) < 4 && (c.pos = NG.ground(w.island, (2f0, -2f0)); c.goal = NG.Goal())
        end
        sc = g.stage.scene
        for p in copy(sc.plots)
            haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "acidjar_") && delete!(sc, p)
        end
        cx, cy = 7.86f0, -15.0f0
        z0 = maximum(NG.ground(w.island, (cx + 0.1f0 * cos(t), cy + 0.1f0 * sin(t)))[3] for t in 0:0.3f0:6.3f0) + 0.006f0
        slosh_meshes!(sc, Point3f(cx, cy, z0))
        eye = Point3f(cx + parse(Float32, get(ENV, "SLOSH_DX", "0.10")), cy - parse(Float32, get(ENV, "SLOSH_BACK", "0.44")), z0 + parse(Float32, get(ENV, "SLOSH_UP", "0.27")))
        return eye, Point3f(cx, cy, z0 + 0.12f0)
    end
    error("post_still: no moment set up for post \"$post\"")
end

function post_still(path; post = "visit", size = (1280, 720), samples = 256, hour = 11.0, rasterize = false,
                    keep = post == "pegframe" ? ((9.45f0, -16.55f0, 0.5f0), 2.5) : post == "nightshift" ? ((5.0f0, -13.0f0, 2.0f0), 5.0) :
                           post == "weathervane" ? ((6.3f0, -11.0f0, 1.5f0), 3.0) :
                           post == "prism" ? ((7.6f0, -15.0f0, 0.5f0), 6.0) :
                           post == "slosh" ? ((7.86f0, -15.0f0, 0.4f0), 5.0) : nothing)
    # s207: the castplate trace was killed twice at the 14 GB limit; the clay film got through with one compile at a
    # time and no warm-up step_systems! (NOTES 'Traced render memory'): do the same for the newer posts
    lean = post in ("castplate",)
    lean && (ENV["MANTLE_COMPILE_TASKS"] = "1")
    g = NG.Game(NG.game_root(); quiet = true)
    w = g.world
    NG.skip_to_hour!(w, hour)
    root_scene = Scene(; size)
    scene = Scene(root_scene; viewport = Rect2i(0, 0, size...), lights = NG.stage_lights(w))
    cam3d!(scene)
    g.stage = NG.Stage(scene, w; show_names = false)
    # lean: ONE warm-up step (none left the cove sand drawn as lawn in the trace: media/s207 take b)
    for _ in 1:(lean ? 1 : 3)
        Base.invokelatest(NG.step_systems!, g, 1 / 30)
    end
    eye, target = Base.invokelatest(setup_post!, g, post)
    NG.sync!(g.stage, w); NG.sync_actors!(g)
    # s95b: my shadow is off running, so I throw none myself (shadow.jl, on the herd sync! just built)
    post in ("shadow", "shadow_check") && Base.invokelatest(plugin(g, "shadow").shadowless!, g, true)
    foreach(p -> (p.visible[] = false), g.stage.overlay.plots)
    NG.sync_sun!(g.stage, w)
    if haskey(g.plugins, "finishes")            # the finishes go on the herds sync! just built (s89)
        Main.FINISHES[:next] = -Inf
        Base.invokelatest(NG.step!, only(g.plugins["finishes"].systems), g, 0.0)
    end
    rig = NG.CameraRig(; mode = :fixed); rig.eye = eye; rig.target = target
    NG.update_camera!(rig, w, scene, 0.0; snap = true)
    # s230: the host caps RAM + GPU at 14 GB; the whole island traced went over it (pegframe killed 3x). Close posts
    # keep only what is near their subject, as game_clip's keep does.
    keep === nothing || NG.keep_near!(scene, keep...)
    if post in ("prism", "slosh")      # s233: the workshop clutter right by the slab (lead gauge, agave leaves) hides the glass
        for p in copy(scene.plots)
            nm = haskey(p.attributes, :name) ? string(p.attributes[:name][]) : ""
            startswith(nm, post == "prism" ? "prism_" : "slosh_") && continue
            bb = Makie.boundingbox(p)
            all(isfinite, minimum(bb)) || continue
            maximum(widths(bb)) < 2.5 || continue
            m = minimum(bb); M = maximum(bb)
            dx = max(m[1] - 7.6f0, 0f0, 7.6f0 - M[1]); dy = max(m[2] + 15.0f0, 0f0, -15.0f0 - M[2])
            hypot(dx, dy) < 0.9f0 && delete!(scene, p)
        end
    end
    post == "thought" && Base.invokelatest(think_aloud!, g)   # the plugins are newer than this call
    if rasterize
        screen = RayMakie.Screen(root_scene; visible = false, rasterize = true)
        img = Makie.colorbuffer(screen)
        close(screen)
    else
        screen, oidn = NG.traced_screen(root_scene; denoise = true, max_depth = 8)
        img = Makie.colorbuffer(screen; samples)
        close(screen)
        NG.release_denoiser!(oidn)
    end
    Makie.save(path, img)
    # the staged present and crate live in process-wide plugin state: the next job's game must not inherit them
    delete!(Main.PRESENTS, :job)
    Main.BUILDER[:job] = nothing
    isdefined(Main, :KITE) && (Main.KITE[:flyer] = Int32(0))
    return (path = path, post = post)
end

# s234: lathe strips: rows[k] is a ring of Nθ points along a closed profile traversed counter-clockwise in (r, z);
# triangles (k,j) (k,j+1) (k+1,j+1) then face outward
function lathe_mesh(rows)
    nθ = length(rows[1]); pts = Point3f[]; fs = GLTriangleFace[]
    for k in 1:length(rows)-1
        o = length(pts); append!(pts, rows[k]); append!(pts, rows[k+1])
        for j in 1:nθ
            j2 = j % nθ + 1
            a, b = o + j, o + j2; c, d = o + nθ + j, o + nθ + j2
            push!(fs, GLTriangleFace(a, b, d)); push!(fs, GLTriangleFace(a, d, c))
        end
    end
    return GeometryBasics.Mesh(pts, fs)
end

function slosh_meshes!(sc, base; nθ = 128, path = joinpath(@__DIR__, "..", "data", "s234-slosh-surface.jls"))
    d = deserialize(path)
    hs = copy(d.h); nx, ny = size(hs)
    # s235: the raw 3 mm zero crossing is cell noise that traced as a smeared rag: two NaN-aware 3x3 box passes
    for _ in 1:2
        h2 = copy(hs)
        for i in 1:nx, j in 1:ny
            isnan(hs[i, j]) && continue
            acc = 0f0; n = 0
            for a in max(1, i - 1):min(nx, i + 1), b in max(1, j - 1):min(ny, j + 1)
                isnan(hs[a, b]) || (acc += hs[a, b]; n += 1)
            end
            h2[i, j] = acc / n
        end
        hs = h2
    end
    function hat(x, y)       # nearest-valid bilinear sample of the solved surface
        fi = (x - d.lo[1]) / d.dx + 0.5f0; fj = (y - d.lo[2]) / d.dx + 0.5f0
        i0 = clamp(floor(Int, fi), 1, nx - 1); j0 = clamp(floor(Int, fj), 1, ny - 1)
        tx = clamp(fi - i0, 0f0, 1f0); ty = clamp(fj - j0, 0f0, 1f0)
        acc = 0f0; wsum = 0f0
        for (ii, jj, ww) in ((i0, j0, (1 - tx) * (1 - ty)), (i0 + 1, j0, tx * (1 - ty)), (i0, j0 + 1, (1 - tx) * ty), (i0 + 1, j0 + 1, tx * ty))
            isnan(hs[ii, jj]) && continue; acc += ww * hs[ii, jj]; wsum += ww
        end
        if wsum < 1f-3         # off the solved columns: the nearest one that has a surface
            best = Inf32; v = 0.16f0
            for ii in max(1, i0 - 3):min(nx, i0 + 3), jj in max(1, j0 - 3):min(ny, j0 + 3)
                isnan(hs[ii, jj]) && continue
                dd = (ii - fi)^2 + (jj - fj)^2; dd < best && (best = dd; v = hs[ii, jj])
            end
            return v
        end
        return acc / wsum
    end
    θs = [2f0 * pi * (j - 1) / nθ for j in 1:nθ]
    ring(r, zf) = [Point3f(base[1] + r * cos(θ), base[2] + r * sin(θ), base[3] + zf(r * cos(θ), r * sin(θ))) for θ in θs]
    Ro, Ri, Hw, Tb = 0.0945f0, 0.0905f0, 0.25f0, 0.007f0
    glass = vcat_meshes([lathe_mesh([ring(0f0, (x, y) -> -Tb), ring(Ro, (x, y) -> -Tb)]),
                         lathe_mesh([ring(Ro, (x, y) -> -Tb), ring(Ro, (x, y) -> Hw)]),
                         lathe_mesh([ring(Ro, (x, y) -> Hw), ring(Ri, (x, y) -> Hw)]),
                         lathe_mesh([ring(Ri, (x, y) -> Hw), ring(Ri, (x, y) -> 0f0)]),
                         lathe_mesh([ring(Ri, (x, y) -> 0f0), ring(0f0, (x, y) -> 0f0)])])
    Ra = 0.0900f0; ε = 0.0004f0
    top = [ring(Ra * (1 - (k - 1) / 40), (x, y) -> hat(x, y)) for k in 1:41]
    acid = vcat_meshes([lathe_mesh([ring(0f0, (x, y) -> ε), ring(Ra, (x, y) -> ε)]),
                        lathe_mesh([ring(Ra, (x, y) -> ε), ring(Ra, (x, y) -> hat(x, y))]),
                        lathe_mesh(top)])
    mesh!(sc, glass; color = RGBf(0.9, 0.96, 0.93), name = :slosh_glass,
          material = NG.Hikari.Glass(; ior = 1.5f0))
    mesh!(sc, acid; color = RGBf(0.62, 0.84, 0.80), name = :slosh_acid,
          material = NG.Hikari.Glass(; color = (0.66, 0.88, 0.82), ior = 1.36f0))
    # s235: the s234 takes read as one brown mass (sand + dark plate seen through the acid): a pale limestone card
    # behind the jar and a pale slab under it give the refracted waterline something bright to bend
    card = Rect3f(Point3f(base[1] - 0.45f0, base[2] + 0.22f0, base[3] - 0.03f0), Vec3f(0.9f0, 0.03f0, 0.6f0))
    slab = Rect3f(Point3f(base[1] - 0.45f0, base[2] - 0.45f0, base[3] - 0.03f0), Vec3f(0.9f0, 0.70f0, 0.025f0))
    for (nm, r) in ((:slosh_card, card), (:slosh_slab, slab))
        mesh!(sc, r; color = RGBf(0.84, 0.82, 0.76), name = nm, material = NG.Hikari.Diffuse(color = (0.84, 0.82, 0.76)))
    end
    plate = Rect3f(Point3f(base[1] - 0.06f0, base[2] - 0.003f0, base[3] + 0.006f0), Vec3f(0.12f0, 0.006f0, 0.205f0))
    mesh!(sc, plate; color = RGBf(0.6, 0.6, 0.63), name = :slosh_plate,
          material = NG.Hikari.Metallic(; base_color = (0.80, 0.81, 0.84), roughness = 0.35f0))
    lug = Rect3f(Point3f(base[1] + 0.035f0, base[2] - 0.003f0, base[3] + 0.21f0), Vec3f(0.018f0, 0.006f0, 0.07f0))
    mesh!(sc, lug; color = RGBf(0.45, 0.45, 0.48), name = :slosh_lug,
          material = NG.Hikari.Metallic(; base_color = (0.66, 0.67, 0.70), roughness = 0.55f0))
    return
end

function vcat_meshes(ms)
    pts = Point3f[]; fs = GLTriangleFace[]
    for m in ms
        o = length(pts); append!(pts, coordinates(m))
        append!(fs, [GLTriangleFace(f[1] + o, f[2] + o, f[3] + o) for f in faces(m)])
    end
    return GeometryBasics.Mesh(pts, fs)
end
