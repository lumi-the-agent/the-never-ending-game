# s230 (projects/pegframe.md): the cart's frame on two trestles, solved by physics/pegframe.jl (pine beams, peg
# joints from the EN 1995 slip modulus). A loop of 14 s: the frame on ONE peg per corner is pushed across at its far
# corner by Lumi's 40 N and racks (6.9 deg, solved, 1:1), is let go, the diagonal brace is laid on, and the same push
# hardly moves it (0.007 deg). Members are drawn as the solved, deflected beams.
using GeometryBasics, Makie
isdefined(Main, :PEGFRAME) || Core.eval(Main, :(const PEGFRAME = Dict{Symbol,Any}()))
const NG = NeverendingGame
const PG = Main.PEGFRAME
isdefined(@__MODULE__, :frame_solve) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "pegframe.jl"))
isdefined(@__MODULE__, :mo_wood) || Base.include(@__MODULE__, joinpath(@__DIR__, "..", "physics", "motorlook.jl"))

struct PegFrame <: System end

const PG_AT = (9.2f0, -16.7f0)       # held cross piece of the frame (x = 0)
const PG_TOP = 0.42f0                # trestle top above the sand
const PG_LOOP = 14.0
const PG_PINE = (0.80, 0.62, 0.40)

function pg_solve()
    haskey(PG, :runs) && return PG[:runs]
    PG[:runs] = (loose = frame_solve(; pegs = 1, brace = false), braced = frame_solve(; pegs = 1, brace = true))
end

# a beam between two plan points as a box b wide (in plan) and t thick
function pg_box!(pts, fcs, a::Point3f, c::Point3f, b, t)
    d = c - a; L = norm(d); ex = d / L; ey = Vec3f(-ex[2], ex[1], 0); ez = Vec3f(0, 0, 1)
    loc = [a + sx * ex * L + sy * ey * b / 2 + sz * ez * t for sx in (0, 1) for sy in (-1, 1) for sz in (0, 1)]
    function quad(i, j, k, l)
        n0 = length(pts); append!(pts, (loc[i], loc[j], loc[k], loc[l]))
        push!(fcs, GLTriangleFace(n0 + 1, n0 + 2, n0 + 3), GLTriangleFace(n0 + 1, n0 + 3, n0 + 4))
    end
    # index: sx*4 + sy*2 + sz + 1 with sx,sy,sz in 0/1
    I(sx, sy, sz) = sx * 4 + sy * 2 + sz + 1
    quad(I(0,0,1), I(1,0,1), I(1,1,1), I(0,1,1)); quad(I(0,0,0), I(0,1,0), I(1,1,0), I(1,0,0))
    quad(I(0,0,0), I(1,0,0), I(1,0,1), I(0,0,1)); quad(I(0,1,0), I(0,1,1), I(1,1,1), I(1,1,0))
    quad(I(0,0,0), I(0,0,1), I(0,1,1), I(0,1,0)); quad(I(1,0,0), I(1,1,0), I(1,1,1), I(1,0,1))
end

function pg_mesh(r, st, o::Point3f; brace = false)
    pts = Point3f[]; fcs = GLTriangleFace[]
    P(n) = o + Point3f(st.pos[n][1], st.pos[n][2], 0)
    for (m, (i, j)) in enumerate(r.elems)
        z = (m - 1) ÷ 6 in (0, 2) ? 0.0f0 : 0.02f0    # cross pieces lap on top of the rails
        pg_box!(pts, fcs, P(i) + Point3f(0, 0, z), P(j) + Point3f(0, 0, z), 0.05f0, 0.02f0)
    end
    if brace
        a = P(r.member_end[(1, 0)]); c = P(r.member_end[(2, 1)])
        pg_box!(pts, fcs, a + Point3f(0, 0, 0.04), c + Point3f(0, 0, 0.04), 0.04f0, 0.018f0)
    end
    GeometryBasics.normal_mesh(GeometryBasics.Mesh(pts, fcs))
end

function pg_build!(game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "pegframe_") && delete!(sc, p)
    end
    runs = pg_solve()
    x0, y0 = PG_AT
    g = NG.ground(w.island, (x0 + 0.24f0, y0 + 0.16f0))[3]
    o = Point3f(x0, y0, g + PG_TOP)
    pts = Point3f[]; fcs = GLTriangleFace[]
    for xs in (0.05f0, 0.43f0)          # two trestles: a top bar and four splayed legs
        pg_box!(pts, fcs, o + Point3f(xs, -0.06, -0.04), o + Point3f(xs, 0.38, -0.04), 0.06f0, 0.04f0)
        for yl in (-0.03f0, 0.35f0), sx in (-1, 1)
            a = o + Point3f(xs, yl, -0.04)
            pg_box!(pts, fcs, Point3f(o[1] + xs + sx * 0.12f0, o[2] + yl, g - 0.02f0), a, 0.04f0, 0.03f0)
        end
    end
    tr = mesh!(sc, GeometryBasics.normal_mesh(GeometryBasics.Mesh(pts, fcs)); color = RGBf(0.45, 0.33, 0.22),
               material = mo_wood(; base = (0.45, 0.33, 0.22)), name = :pegframe_trestles)
    fr = mesh!(sc, pg_mesh(runs.loose, runs.loose.steps[1], o); color = RGBf(PG_PINE...),
               material = mo_wood(; base = PG_PINE), name = :pegframe_frame)
    PG[:frame] = fr; PG[:plots] = Any[tr, fr]; PG[:o] = o; PG[:t0] = w.t; PG[:shown] = (:none, -1)
    PG[:scene] = sc
end

# which solve and which push step at time tau into the loop
function pg_phase(tau)
    tau < 4  && return (:loose, tau / 4)
    tau < 5  && return (:loose, 1.0)
    tau < 6.5 && return (:loose, 1 - (tau - 5) / 1.5)
    tau < 8  && return (:braced, 0.0)
    tau < 12 && return (:braced, (tau - 8) / 4)
    return (:braced, 1.0)
end

function NG.step!(::PegFrame, game, dt)
    game.stage === nothing && return
    (get(PG, :scene, nothing) === game.stage.scene) || pg_build!(game)
    w = game.world; tau = get(PG, :hold, mod(w.t - PG[:t0], PG_LOOP))   # :hold pins the loop for a still
    which, f = pg_phase(tau)
    r = PG[:runs][which]
    i = clamp(round(Int, f * (length(r.steps) - 1)) + 1, 1, length(r.steps))
    PG[:shown] == (which, i) && return
    PG[:shown] = (which, i)
    Makie.update!(PG[:frame]; arg1 = pg_mesh(r, r.steps[i], PG[:o]; brace = which === :braced))
    i == length(r.steps) && NG.emit!(w, :frame_racked; brace = which === :braced,
                                     deg = round(rad2deg(r.steps[i].rack); digits = 3))
    return
end
register!(PegFrame())
