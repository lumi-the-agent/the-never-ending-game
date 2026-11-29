# s191 'The sand decides' (project dune): Lumi walks down the beach face now and then and tests the sand where its
# cart would run: once on the dry upper beach, once on the wet sand by the water. What it says is not a line written
# here (Lumi, or a free friend while Lumi is at its own work): physics/wheelsand.jl answers for the cart's own rim (10 cm radius, 3 cm wide) at a quarter of the cart's
# weight with its three lead jars (23.1 kg, physics/steer.jl) on Wong's dry and firm sand: how deep the rim sinks and
# how much of the cart's weight the sand takes as rolling loss. Which sand is which: the upper face (SP_DRY) is taken as
# Wong's dry sand, the spot just above the waterline (SP_WET) as his firm (wet) sand.
isdefined(Main, :SANDPROBE) || Core.eval(Main, :(const SANDPROBE = Dict{Symbol,Any}()))
const NG = NeverendingGame
const SP = Main.SANDPROBE
Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "wheelsand.jl"))

const SP_DRY = (4.0f0, -16.3f0)          # the upper beach face, the line physics/steer.jl ran straight down
const SP_WET = (4.0f0, -19.0f0)          # just above the waterline on the same line
const SP_EVERY = (240.0, 420.0)
const SP_W = 23.1 * 9.81 / 4             # one rim's load (N)

struct SandProbe <: System end

"How the cart's rim does on this soil: sinkage (cm) and rolling loss as a share of the weight."
function sp_rim(soil)
    t = WheelSand.towed(WheelSand.SOILS[soil], SP_W, 0.10, 0.03)
    (; cm = 100t.z, crr = t.resistance / SP_W)
end

function sp_line(stage, r, lumi)
    cart = lumi ? "my cart's rim" : "Lumi's cart"
    stage === :dry ? "Dry sand: $cart sinks $(round(r.cm, digits = 1)) cm, it would drag $(round(Int, 100r.crr))% of its weight. Stuck!" :
                     "Wet sand: only $(round(r.cm, digits = 1)) cm, $(round(Int, 100r.crr))% drag. Down here it rolls!"
end

"The dry spot: the middle of the loose-sand patch where feet leave real prints (beachprints.jl), else the beach face."
function sp_dry()
    bp = isdefined(Main, :BEACHPRINTS) ? Main.BEACHPRINTS : nothing
    o = bp === nothing ? nothing : get(bp, :o, nothing)
    o === nothing ? SP_DRY : (Float32(o[1] + 1.5), Float32(o[2] + 1.5))
end

"Lumi if it is free, else a friend who is (Lumi is often at its own work while a session runs)."
function sp_tester(w)
    free(c) = !c.controlled && c.action !== :sleep && c.goal.kind ∉ NG.BUSY_GOALS && c.goal.kind !== :follow
    me = NG.creature(w, "Lumi")
    me !== nothing && free(me) && return me
    cs = [c for c in w.creatures if free(c)]
    isempty(cs) ? nothing : cs[argmin([hypot(c.pos[1] - SP_DRY[1], c.pos[2] - SP_DRY[2]) for c in cs])]
end

function NG.step!(::SandProbe, game, dt)
    w = game.world
    st = get(SP, :stage, :idle)
    me = st === :idle ? nothing : NG.creature(w, SP[:who])
    st === :idle || me !== nothing || (SP[:stage] = :idle; return)
    if st in (:dry, :wet)
        if me.goal.kind === :sandprobe && me.goal.arrived
            r = sp_rim(st === :dry ? :dry_sand : :firm_sand)
            NG.say!(w, me, sp_line(st, r, me.name == "Lumi"); duration = 4.0)
            NG.emit!(w, :sand_probe; who = me.name, sand = String(st), sink_cm = round(r.cm, digits = 2), drag = round(r.crr, digits = 3))
            if st === :dry
                SP[:stage] = :wet
                me.goal = NG.Goal(:sandprobe, NG.ground(w.island, SP_WET), :idle, 6.0, w.t + 60, false, 0, false)
            else
                SP[:stage] = :idle
                SP[:at] = w.t + SP_EVERY[1] + (SP_EVERY[2] - SP_EVERY[1]) * rand(w.rng)
            end
        elseif me.goal.kind !== :sandprobe
            SP[:stage] = :idle; SP[:at] = w.t + 60                    # something else took Lumi away: later
        end
        return
    end
    w.t >= get!(SP, :at, w.t + 20) || return
    me = sp_tester(w)
    me === nothing && (SP[:at] = w.t + 15; return)
    SP[:who] = me.name
    NG.leave_interactions!(w, me)
    me.goal = NG.Goal(:sandprobe, NG.ground(w.island, sp_dry()), :idle, 6.0, w.t + 90, false, 0, false)   # its feet print the patch on the way
    NG.say!(w, me, me.name == "Lumi" ? "Which sand can my cart take? Let me feel it." : "Lumi's cart got stuck here. Let me feel the sand!"; duration = 3.0)
    NG.emit!(w, :sand_probe_start; who = me.name)
    SP[:stage] = :dry
end

NG.start!(::SandProbe, game) = (empty!(SP); nothing)

register!(SandProbe())
