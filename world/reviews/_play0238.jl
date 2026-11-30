# Perfectionist review s232: play every mini game through interact!, and every camera mode.
# Loaded into the sandbox with live_eval; runs as a TestRun task so interact!/wait_frames work.
module Review0238a
using NeverendingGame
const NG = NeverendingGame
using Makie
using Makie: Keyboard
const FI = NG.fake_interaction()
using .FI: MouseTo, LeftClick, Wait, Lazy, KeyPress, KeyDown, KeyUp

const OUT = "/sim/Programmieren/SimGame/world/reviews/play0238"
const LOG = String[]
note(s) = (push!(LOG, string(round(time(); digits = 1), "  ", s)); nothing)
shot(g, name) = (mkpath(OUT); p = joinpath(OUT, name * ".png"); Makie.save(p, Makie.colorbuffer(g.screen)); note("shot $p"); p)

click(g, name) = NG.interact!(g, [MouseTo(NG.ui_pos(g, name)), LeftClick(), Wait(0.3)])
function choose(g, menuname, option)
    NG.interact!(g, [MouseTo(NG.ui_pos(g, menuname)), LeftClick(), Wait(0.4),
                     Lazy(_ -> MouseTo(NG.ui_option_pos(g, menuname, option))), LeftClick(), Wait(0.4)])
end
menu_name(menu) = menu.selection[] === nothing ? string(menu.prompt[]) : string(menu.selection[])
hold(g, k, s) = NG.interact!(g, [KeyDown(k), Wait(s), KeyUp(k), Wait(0.1)])
press(g, k) = NG.interact!(g, [KeyPress(k; duration = 0.15), Wait(0.3)])

function texts_of(g)   # every visible text plot of the dashboard figure, to read HUDs and cards
    out = String[]
    plots = Any[]
    walk(sc) = (for p in sc.plots; p isa Makie.Text && push!(plots, p); end; foreach(walk, sc.children))
    walk(g.dash.fig.scene)
    for p in plots
        try
            v = p.visible[]
            v || continue
            t = p[1][]
            t isa AbstractString && !isempty(strip(t)) && length(t) < 400 && push!(out, t)
        catch
        end
    end
    out
end
hud(g) = filter(t -> occursin(r"(?i)score|caught|found|berr|time|level|best|press|W / S|R to|E |seconds|left", t), texts_of(g))

function lumi(g) NG.creature(g.world, "Lumi") end

function play_minigame(g, option, tag; drive)
    note("=== $option")
    choose(g, menu_name(g.dash.play_menu), option)
    click(g, "Play")
    m = g.minigame
    note("started: $(typeof(m))  state $(hasproperty(m, :state) ? m.state : "-")")
    NG.wait_frames(g, 15)
    shot(g, "$tag-1-start")
    note("hud at start: $(hud(g))")
    drive(g, m)
    note("after play: state $(hasproperty(m, :state) ? m.state : "-") score $(hasproperty(m, :score) ? m.score : "-")")
    note("hud after: $(hud(g))")
    shot(g, "$tag-4-after")
    g.minigame === nothing || click(g, "Stop")
    NG.wait_frames(g, 10)
end

# a person playing: hold W and steer with A/D in bursts, ~45 s, a shot in the middle
function wander!(g, m, tag; seconds = 45)
    t0 = time(); n = 0
    p0 = lumi(g).pos
    while time() - t0 < seconds
        n += 1
        hold(g, Keyboard.w, 2.0)
        hold(g, isodd(n) ? Keyboard.a : Keyboard.d, 0.4)
        n == 6 && (shot(g, "$tag-2-mid"); note("hud mid: $(hud(g))"))
        n == 10 && shot(g, "$tag-3-mid")
    end
    note("Lumi walked $(round(sqrt(sum(abs2, lumi(g).pos - p0)); digits = 1)) m in $(round(time() - t0)) s")
end


function cart_play(g)
    note("=== Hill run cart by hand")
    H = Main.HILLRUN; M = g.plugins["hillrun"].mod
    g.minigame isa NG.JumpIn || (g.dash.play_menu.i_selected[] = 0; NG.wait_frames(g, 3); click(g, "Play"))
    NG.wait_frames(g, 10)
    st = H[:st]; L = lumi(g)
    note("cart st before: $(st)  wet: $(get(H, :wet, "-"))  pinion $(get(H, :pinion, "-"))")
    L.pos = NG.ground(g.world.island, (st.P[1] - 0.6f0 * sin(st.yaw), st.P[2] + 0.6f0 * cos(st.yaw)))
    NG.wait_frames(g, 10); shot(g, "cart-0-beside")
    press(g, Keyboard.e); NG.wait_frames(g, 15); note("aboard $(get(H, :aboard, "-"))"); shot(g, "cart-1-aboard")
    d0 = H[:st].d
    NG.interact!(g, [KeyDown(Keyboard.w), Wait(1.5)]); shot(g, "cart-2-w"); NG.interact!(g, [Wait(2.5), KeyUp(Keyboard.w)])
    note("after W 4s: d $(H[:st].d - d0) v $(H[:st].v)"); shot(g, "cart-3-w4")
    hold(g, Keyboard.s, 1.0); note("after S: v $(H[:st].v)"); shot(g, "cart-4-s")
    press(g, Keyboard.p); NG.wait_frames(g, 20); note("pinion now $(get(H, :pinion, "-"))"); shot(g, "cart-5-p")
    d0 = H[:st].d; hold(g, Keyboard.w, 3.0); note("second W: d $(H[:st].d - d0) v $(H[:st].v)"); shot(g, "cart-6-w2")
    hold(g, Keyboard.s, 1.5)
    for k in (Keyboard.a, Keyboard.d); hold(g, k, 1.0); end
    hold(g, Keyboard.w, 2.0); shot(g, "cart-7-steer"); note("after steer: $(H[:st])")
    press(g, Keyboard.space); NG.wait_frames(g, 10)
    note("keys: $(sort(collect(string.(keys(H))))[1:min(end,60)])")
end

function run_review(g; cams = false)
    note("daytime $(g.world.t)")
    note("menu options: $(try string(g.dash.play_menu.options[]) catch e; string(e) end)")
    # ---- camera modes through the camera menu, 3 shots 3 s apart each
    cam = [e.name for e in NG.ui_elements(g)]
    note("ui elements with Camera: $cam")
    for mode in (cams ? ("Camera: orbit", "Camera: free", "Camera: follow") : ())
        try
            cur = only(filter(n -> startswith(n, "Camera"), [e.name for e in NG.ui_elements(g)]))
            choose(g, cur, mode)
            note("camera now $(g.rig.mode)")
            for k in 1:3
                NG.wait_seconds(g, 3)
                shot(g, "cam-$(replace(mode, "Camera: " => ""))-$k")
            end
        catch e
            note("camera $mode failed: $(sprint(showerror, e))"[1:min(end, 400)])
        end
    end
    # ---- mini games
    play_minigame(g, "Firefly catch (WASD)", "firefly"; drive = (g, m) -> wander!(g, m, "firefly"))
    play_minigame(g, "Hide and seek (WASD)", "hideseek"; drive = (g, m) -> begin
        wander!(g, m, "hideseek"; seconds = 40)
        press(g, Keyboard.e); NG.wait_frames(g, 10); note("after E: $(hud(g))")
    end)
    play_minigame(g, "Berry race (WASD)", "berry"; drive = (g, m) -> wander!(g, m, "berry"))
    # ---- Jump in: the free play, its verbs
    try; cart_play(g); catch e; note("cart ERROR: "*first(sprint(showerror, e), 1500)); end
    g.minigame === nothing || click(g, "Stop"); NG.wait_frames(g, 10)
    note("=== Jump in")
    g.dash.play_menu.i_selected[] = 0
    NG.wait_frames(g, 3)
    click(g, "Play")
    note("jump in: $(typeof(g.minigame))")
    NG.wait_frames(g, 15); shot(g, "jumpin-1-start"); note("hud: $(hud(g))")
    hold(g, Keyboard.w, 3.0); shot(g, "jumpin-2-walk")
    press(g, Keyboard.e); NG.wait_frames(g, 20); shot(g, "jumpin-3-E"); note("after E: $(texts_of(g)[1:min(end, 25)])")
    for k in (Keyboard._6, Keyboard._7, Keyboard._8)
        hold(g, k, 1.5)
    end
    shot(g, "jumpin-4-678"); note("after 6/7/8: $(hud(g))")
    hold(g, Keyboard.space, 0.3); NG.wait_frames(g, 10); shot(g, "jumpin-5-space")
    wander!(g, g.minigame, "jumpin"; seconds = 40)
    g.minigame === nothing || click(g, "Stop")
    note("done")
end

function start!(g)
    t = NG.UITest("review 0238 play", "review", g -> begin
        try
            run_review(g; cams = true)
        catch e
            note("ERROR: " * first(sprint(showerror, e, catch_backtrace()), 3000))
        finally
            mkpath(OUT); write(joinpath(OUT, "log.txt"), join(LOG, "\n"))
        end
    end)
    run = NG.TestRun([t], Dict{String,Any}[], 0, Base.Threads.Condition(), "", time(), 600.0, nothing)
    g.tests = run
    run.task = @async begin
        run.current = t.name; run.test_started = time()
        g.minigame === nothing || NG.stop_minigame!(g)
        Base.invokelatest(t.f, g)
        run.current = ""
    end
    "started"
end
end
