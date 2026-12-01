# s244: my test wheel on the beach face. It plays back, five times slowed down, a real run from my sand bench
# (tools/dunesand/wheel2d_gpu.jl: Tesserae MPM on the Mantle GPU, an oak wheel loaded with 1500 N/m, motor floored at
# 12 rad/s): it slips, throws a fan of sand behind it and digs itself 8.6 cm in. A replay, not yet live: the sand
# solver is not in the game's environment yet (projects/dunesand.md). Rests 6 s between runs.
using Serialization
const NG = NeverendingGame

struct TestWheel <: System end
const TW = Dict{Symbol,Any}()
const TW_SPOT = (4.0f0, -17.15f0)   # s246: 25 cm in, so the wheel's whole width lies on beachprints' sand field
const TW_SLOW = 5f0
const TW_REST = 6f0

function tw_world(fr, isl; x0, width = 0.12f0, layers = 3, sink = 0.015f0)
    ys = range(TW_SPOT[2] - width / 2, TW_SPOT[2] + width / 2; length = layers)
    [Point3f(x0 + fr.pts[1, i], y + 0.004f0 * sin(97f0 * i + 13y), NG.ground(isl, (x0 + fr.pts[1, i], y))[3] + fr.pts[2, i] - 0.25f0 - sink)
     for y in ys for i in axes(fr.pts, 2)]
end

function NG.start!(::TestWheel, game)
    sc = game.stage.scene
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "testwheel_") && delete!(sc, p)
    end
    D = deserialize(joinpath(game.paths.world, "tools", "dunesand", "plume_plain.jls"))
    # every second frame of the 120/s run is plenty at 5x slow motion and 30 fps
    TW[:frames] = D.frames[1:2:end]; TW[:t] = 0f0; TW[:x0] = TW_SPOT[1] - 0.45f0
    isl = game.world.island
    TW[:pts] = Observable(tw_world(TW[:frames][1], isl; x0 = TW[:x0]))
    R = 0.15f0; width = 0.12f0
    oak = NG.Hikari.Principled(base_color = (0.36f0, 0.21f0, 0.10f0), roughness = 0.55f0)
    iron = NG.Hikari.Metallic(; base_color = (0.32, 0.30, 0.28), roughness = 0.45f0)
    sandm = NG.Hikari.Principled(base_color = (0.82f0, 0.67f0, 0.45f0), roughness = 0.95f0)
    disc = GeometryBasics.mesh(Cylinder(Point3f(0, -width / 2 + 0.004f0, 0), Point3f(0, width / 2 + 0.004f0, 0), R - 0.004f0))
    tyre = GeometryBasics.mesh(Cylinder(Point3f(0, -width / 2, 0), Point3f(0, width / 2, 0), R))
    hub = GeometryBasics.mesh(Cylinder(Point3f(0, -width / 2 - 0.05f0, 0), Point3f(0, width / 2 + 0.05f0, 0), 0.025f0))
    sp1 = GeometryBasics.mesh(Rect3f(Vec3f(-0.012f0, width / 2, -R + 0.02f0), Vec3f(0.024f0, 0.02f0, 2R - 0.04f0)))
    sp2 = GeometryBasics.mesh(Rect3f(Vec3f(-R + 0.02f0, width / 2, -0.012f0), Vec3f(2R - 0.04f0, 0.02f0, 0.024f0)))
    TW[:sand] = meshscatter!(sc, TW[:pts]; markersize = 0.004f0, color = RGBf(0.82, 0.67, 0.45), material = sandm, name = :testwheel_sand)
    TW[:wheel] = Any[mesh!(sc, disc; color = RGBf(0.36, 0.21, 0.10), material = oak, name = :testwheel_disc),
                     mesh!(sc, tyre; color = RGBf(0.32, 0.30, 0.28), material = iron, name = :testwheel_tyre),
                     mesh!(sc, hub; color = RGBf(0.32, 0.30, 0.28), material = iron, name = :testwheel_hub),
                     mesh!(sc, sp1; color = RGBf(0.30, 0.17, 0.08), material = oak, name = :testwheel_spoke1),
                     mesh!(sc, sp2; color = RGBf(0.30, 0.17, 0.08), material = oak, name = :testwheel_spoke2)]
    tw_place!(game)
end

function tw_place!(game)
    F = TW[:frames]; isl = game.world.island
    s = clamp(TW[:t] / TW_SLOW, 0f0, F[end].t)
    fr = F[clamp(round(Int, s * 60) + 1, 1, length(F))]
    TW[:pts][] = tw_world(fr, isl; x0 = TW[:x0])
    c = Point3f(TW[:x0] + fr.xc[1], TW_SPOT[2], NG.ground(isl, (TW[:x0] + fr.xc[1], TW_SPOT[2]))[3] + fr.xc[2] - 0.25f0 - 0.015f0)
    for p in TW[:wheel]
        Makie.rotate!(p, Vec3f(0, 1, 0), 12f0 * fr.t); Makie.translate!(p, c)
    end
    tw_rut!(game, TW[:x0] + fr.xc[1], fr.xc[2] - 0.25f0 - 0.15f0)
end

# s246: the rut remembers. The rim's lowest point (from the solved run) is pressed into the beach's own sand field
# (beachprints.jl: the field the friends' feet sink into), so the groove stays after the wheel has gone, slumps at
# its sides, and the next run's sand is drawn over it. Only where the rim is below the bed.
function tw_rut!(game, cx, sink)
    isdefined(Main, :BEACHPRINTS) || return
    bp = Main.BEACHPRINTS
    (haskey(bp, :f) && haskey(bp, :o)) || return
    sink < -0.005f0 || return
    get(TW, :last_rut, -Inf32) + 0.02f0 > cx && return       # one press every 2 cm of travel
    TW[:last_rut] = cx
    f = bp[:f]; o = bp[:o]; nx, ny = size(f.h); dx = Float32(f.dx)
    U = fill(Inf32, nx, ny); pressed = false
    for j in 1:ny, i in 1:nx
        x = o[1] + (i - 0.5f0) * dx; y = o[2] + (j - 0.5f0) * dx
        (abs(x - cx) < 0.07f0 && abs(y - TW_SPOT[2]) < 0.06f0) || continue
        U[i, j] = sink; pressed = true
    end
    pressed || return
    parentmodule(typeof(f)).press!(f, U; bulb = 0.12)     # beachprints.jl's own SandField module
    fill!(f.under, Inf32)
    bp[:settle] = 6
    NG.emit!(game.world, :rut_pressed; at_cm = round(Int, 100 * (cx - TW[:x0])), depth_mm = round(Int, -1000 * sink))
end

function NG.step!(::TestWheel, game, dt)
    haskey(TW, :frames) || return
    run_end = TW_SLOW * TW[:frames][end].t
    before = TW[:t]
    TW[:t] += Float32(dt)
    if before < run_end ≤ TW[:t]                       # the wheel has dug in: say what the sand did, friends close by gasp
        fr = TW[:frames][end]
        for c in game.world.creatures
            c.name == "Lumi" && continue
            hypot(c.pos[1] - TW_SPOT[1], c.pos[2] - TW_SPOT[2]) < 3 && NG.feel!(game.world, c, :gasp; seconds = 1.5)
        end
        NG.emit!(game.world, :testwheel_dug; sink_cm = round(100 * (0.25f0 + 0.15f0 - fr.xc[2]); digits = 1),
                 rolled_cm = round(Int, 100 * (fr.xc[1] - TW[:frames][1].xc[1])))
    end
    TW[:t] > run_end + TW_REST && (TW[:t] = 0f0; TW[:last_rut] = -Inf32)
    TW[:t] ≤ TW_SLOW * TW[:frames][end].t + 1f0/30 && tw_place!(game)
end

function NG.stop!(::TestWheel, game)
    sc = game.stage.scene
    for p in vcat(Any[get(TW, :sand, nothing)], get(TW, :wheel, Any[]))
        p !== nothing && p in sc.plots && delete!(sc, p)
    end
    empty!(TW)
end

register!(TestWheel())
