# Reviewer s211: drive the sandbox dashboard through FakeInteraction.
# Loaded inside the sandbox game by live_eval; returns a Vector{UITest}.
const N = NeverendingGame
const FI = N.fake_interaction()
const M = N.Makie
const Point3f = N.Point3f
using .FI: MouseTo, LeftClick, LeftDown, LeftUp, KeyPress, KeyDown, KeyUp, Wait, Lazy, Scroll

const OUT = "/sim/Programmieren/SimGame/world/reviews/p0211/play"
mkpath(OUT)
const LOG = String[]
logln(s) = (push!(LOG, string(s)); open(joinpath(OUT, "log.txt"), "a") do io; println(io, s); end)

shot(g, name) = (M.save(joinpath(OUT, name * ".png"), M.colorbuffer(g.screen)); logln("shot $name"))

menuname(g, prefix) = prefix == "Mini game" ? N.ui_elements(g)[1].name : only(filter(e -> startswith(e.name, prefix), N.ui_elements(g))).name

function pick!(g, prefix, option)
    nm = menuname(g, prefix)
    N.interact!(g, [MouseTo(N.ui_pos(g, nm)), LeftClick(), Wait(0.4),
                    Lazy(_ -> MouseTo(N.ui_option_pos(g, nm, option))), LeftClick(), Wait(0.4)])
end

function options(g, prefix)
    nm = menuname(g, prefix)
    N.interact!(g, [MouseTo(N.ui_pos(g, nm)), LeftClick(), Wait(0.4)])
    m = N.ui_find(g, nm).block
    o = string.(m.options[])
    N.interact!(g, [MouseTo(N.ui_pos(g, nm)), LeftClick(), Wait(0.3)])
    m.is_open[] = false
    o
end

hudtext(g) = try
    join(filter(!isempty, [string(t) for t in N.minigame_status_lines(g)]), " / ")
catch
    ""
end

function mk(name, f)
    N.UITest(name, "review", f)
end

const K = M.Keyboard
lumi(g) = N.creature(g.world, "Lumi")
facing(c) = c.yaw + N.species_of(c).heading

"Tank-steer Lumi toward `target` for about `secs` seconds (A/D turn, W forward)."
function steer!(g, target, secs; dt = 0.25)
    t = 0.0
    while t < secs
        c = lumi(g)
        d = Point3f(target) - c.pos
        hypot(d[1], d[2]) < 0.4 && return
        want = atan(d[2], d[1])
        err = mod(want - facing(c) + pi, 2pi) - pi
        evs = Any[]
        if abs(err) > 0.35
            key = err > 0 ? K.a : K.d
            push!(evs, KeyDown(key), Wait(min(abs(err) / 2.2, dt)), KeyUp(key))
        end
        abs(err) < 1.2 && append!(evs, [KeyDown(K.w), Wait(dt), KeyUp(K.w)])
        isempty(evs) && push!(evs, Wait(dt))
        N.interact!(g, evs)
        t += dt
    end
end

function startgame!(g, title)
    pick!(g, "Mini game", title)
    N.interact!(g, [MouseTo(N.ui_pos(g, "Play")), LeftClick(), Wait(1.0)])
    logln("$title: started $(typeof(g.minigame))")
end

function play_targets!(g, tag, title, nexttarget, report; total = 60)
    startgame!(g, title)
    shot(g, "$tag-card")
    N.interact!(g, [KeyPress(K.w), Wait(0.5)])
    t0 = time(); k = 0
    while time() - t0 < total && g.minigame !== nothing
        m = g.minigame
        hasproperty(m, :state) && m.state === :over && break
        tgt = nexttarget(g, m)
        tgt === nothing && break
        steer!(g, tgt, 3.0)
        if time() - t0 > 10k
            k += 1; shot(g, "$tag-$(k)"); logln("$tag t=$(round(time()-t0)) $(report(m))")
        end
    end
    N.interact!(g, [Wait(2.0)])
    shot(g, "$tag-end")
    g.minigame === nothing || logln("$tag end: $(report(g.minigame)) state=$(hasproperty(g.minigame,:state) ? g.minigame.state : :none)")
end

nearest(c, pts) = isempty(pts) ? nothing : pts[argmin([hypot((p - c.pos)[1], (p - c.pos)[2]) for p in pts])]

tests = N.UITest[]

push!(tests, mk("review: berry", g -> play_targets!(g, "berry", "Berry",
    (g, m) -> nearest(lumi(g), [b.pos for b in m.berries if b.taken == 0]),
    m -> "me=$(m.score) rivals=$(m.rival_score) t=$(round(m.t))")))

push!(tests, mk("review: hideseek", g -> play_targets!(g, "hide", "Hide",
    (g, m) -> nearest(lumi(g), [N.creature(g.world, m.hiders[i]).pos for i in eachindex(m.hiders) if !m.found[i]]),
    m -> "found=$(count(m.found))/$(length(m.found)) t=$(round(m.t))")))

push!(tests, mk("review: jumpin", g -> begin
    startgame!(g, "Jump in")
    shot(g, "jump-start")
    walk = [KeyDown(K.w), Wait(3.0), KeyUp(K.w), KeyDown(K.a), Wait(0.7), KeyUp(K.a), KeyDown(K.w), Wait(3.0), KeyUp(K.w)]
    N.interact!(g, walk); shot(g, "jump-walk")
    for (key, nm) in ((K.c, "sing"), (K.l, "stomp"), (K.o, "boomerang"), (K.v, "shadow"), (K.t, "storm"), (K.e, "parade"), (K.h, "pour"), (K.y, "skip"))
        N.interact!(g, [KeyPress(key), Wait(2.5)])
        shot(g, "jump-$nm")
        logln("jump $nm pressed")
    end
    N.interact!(g, [KeyDown(K.d), Wait(1.0), KeyUp(K.d), KeyDown(K.w), Wait(4.0), KeyUp(K.w), KeyPress(K.space), Wait(1.5)])
    shot(g, "jump-end")
end))

tests
