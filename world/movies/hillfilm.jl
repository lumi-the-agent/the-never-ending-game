# s236: the hill run cart (plugins/hillrun.jl) driven by its own jars, then braked hard: the three FLIP acids run
# forward off the plates. Driven through HILLRUN[:auto] (the same keys a player presses), camera low beside the jars.
using NeverendingGame, Makie, GeometryBasics
const NG = NeverendingGame

# s239: grass, agaves, flowers and trees are island-wide instanced scatters, so the old cull (small plots only) left
# them growing through the cart. Sink every instance within `half` m of the cart's road (and of the camera's line).
function hf_clear!(sc, pts; half = 1.4f0)
    near(q) = any(((a, b),) -> begin
        d = b .- a; L2 = max(d[1]^2 + d[2]^2, 1f-6)
        t = clamp(((q[1] - a[1]) * d[1] + (q[2] - a[2]) * d[2]) / L2, 0f0, 1f0)
        hypot(q[1] - a[1] - t * d[1], q[2] - a[2] - t * d[2]) < half end, pts)
    for p in copy(sc.plots)
        nm = haskey(p.attributes, :name) ? string(p.attributes[:name][]) : ""
        (startswith(nm, "hillrun_") || nm in ("terrain", "sea", "seabed", "clouds", "cloud_fringe", "rain", "night_stars")) && continue
        p isa MeshScatter || continue
        ps = p[1][]; ps isa AbstractVector{<:Point3} || continue
        any(q -> near(q), ps) || continue
        p[1][] = [near(q) ? q - Point3f(0, 0, 50) : q for q in ps]
    end
end

function hill_film(path; seconds = 9.0, samples = 16, size = (960, 540), rasterize = false, hour = 12.6,
                   on = 0.6, coast = 4.2, brake = 6.6)
    # s236 take 2: the cart at the foot of its 15% slope: it crawls up on its jars (W), the switch opens and it rolls
    # back down gathering speed, then a hard brake at the bottom throws the acid forward up the glass
    at = (8.50f0, -13.50f0); yaw = 1.5f0; f = (cos(yaw), sin(yaw)); nn = (-f[2], f[1])
    mid = (at[1] + 1.2f0 * f[1], at[2] + 1.2f0 * f[2])
    cam_eye = Point3f(mid[1] - 1.9f0 * nn[1], mid[2] - 1.9f0 * nn[2], 0f0)
    setup = function (g)
        w = g.world
        haskey(Main.HILLRUN, :sim) || Base.invokelatest(NG.step_systems!, g, 1 / 30)
        Main.HILLRUN[:pinion] = 8; Main.HILLRUN[:soc] = 0.92
        cam_eye = Point3f(cam_eye[1], cam_eye[2], NG.terrain_height(w.island, cam_eye[1], cam_eye[2]) + 0.75f0)
        hf_clear!(g.stage.scene, [(at .- 0.6f0 .* f, at .+ 3.2f0 .* f), ((cam_eye[1], cam_eye[2]), mid)])
        for c in w.creatures          # nobody on the cart's road
            hypot(c.pos[1] - at[1], c.pos[2] - at[2]) < 6 && (c.pos = NG.ground(w.island, (2f0, -2f0)); c.goal = NG.Goal())
        end
        sc = g.stage.scene
        for p in copy(sc.plots)       # small clutter along the 3 m the cart drives (jar bench, gauges, the lone acid jar)
            nm = haskey(p.attributes, :name) ? string(p.attributes[:name][]) : ""
            startswith(nm, "hillrun_") && continue
            bb = Makie.boundingbox(p); all(isfinite, minimum(bb)) || continue
            maximum(widths(bb)) < 2.5 || continue
            c = (minimum(bb) + maximum(bb)) / 2
            s = clamp((c[1] - at[1]) * f[1] + (c[2] - at[2]) * f[2], -2.5f0, 2.5f0)
            hypot(c[1] - at[1] - s * f[1], c[2] - at[2] - s * f[2]) < 1.2f0 && delete!(sc, p)
        end
    end
    state = Ref(0)
    shot = function (g, rig, t)
        H = Main.HILLRUN; st = H[:st]
        if state[] == 0 && t >= on
            H[:auto] = Set([:w]); state[] = 1
        elseif state[] == 1 && t >= coast
            H[:auto] = Set{Symbol}(); state[] = 2          # aboard, nothing pressed: it rolls back down
        elseif state[] == 2 && t >= brake
            H[:auto] = Set([:s]); state[] = 3
        end
        fx, fy = cos(st.yaw), sin(st.yaw); n = (-fy, fx)
        z = NG.terrain_height(g.world.island, st.P[1], st.P[2])
        rig.mode = :fixed       # s239: a fixed camera 2.6 m beside the slope on the gear side, the whole road in frame
        rig.eye = cam_eye; rig.target = Point3f(st.P[1] * 0.8f0 + mid[1] * 0.2f0, st.P[2] * 0.8f0 + mid[2] * 0.2f0, z + 0.18f0)
        return nothing
    end
    NG.game_clip(path; size, seconds, fps = 30, samples, hour, warmup = 3, setup, shot, rasterize,
                 rig = NG.CameraRig(; mode = :fixed), keep = ((at[1] + 1.5f0 * f[1], at[2] + 1.5f0 * f[2], 0.4f0), 6.0), fade = 0.3)
end

# s238: the pinion choice. Same jars, same slope: the 16-tooth pinion (7.5:1) stalls and the motor just warms,
# the switch opens, the pinion is swapped for the 8-tooth one (15:1) and the cart crawls up. Camera on the gear side.
function pinion_film(path; seconds = 12.0, samples = 24, size = (960, 540), rasterize = false, hour = 17.0,
                     on1 = 0.5, off1 = 4.5, swap = 5.5, on2 = 6.5)
    at = (8.50f0, -13.50f0); yaw = 1.5f0; f = (cos(yaw), sin(yaw))
    setup = function (g)
        w = g.world
        haskey(Main.HILLRUN, :sim) || Base.invokelatest(NG.step_systems!, g, 1 / 30)
        H = Main.HILLRUN; H[:pinion] = 16; H[:soc] = 0.75; H[:Ta] = 26.0; H[:Tf] = 26.0
        for c in w.creatures
            hypot(c.pos[1] - at[1], c.pos[2] - at[2]) < 6 && (c.pos = NG.ground(w.island, (2f0, -2f0)); c.goal = NG.Goal())
        end
        sc = g.stage.scene
        for p in copy(sc.plots)
            nm = haskey(p.attributes, :name) ? string(p.attributes[:name][]) : ""
            startswith(nm, "hillrun_") && continue
            bb = Makie.boundingbox(p); all(isfinite, minimum(bb)) || continue
            maximum(widths(bb)) < 3.0 || continue      # s238: the hill take had a big plant in front of the jars
            c = (minimum(bb) + maximum(bb)) / 2
            s = clamp((c[1] - at[1]) * f[1] + (c[2] - at[2]) * f[2], -2.5f0, 3.5f0)
            hypot(c[1] - at[1] - s * f[1], c[2] - at[2] - s * f[2]) < 2.0f0 && delete!(sc, p)
        end
    end
    state = Ref(0)
    shot = function (g, rig, t)
        H = Main.HILLRUN; st = H[:st]
        if state[] == 0 && t >= on1
            H[:auto] = Set([:w]); state[] = 1
        elseif state[] == 1 && t >= off1
            H[:auto] = Set([:s]); state[] = 2            # brake on, switch open
        elseif state[] == 2 && t >= swap
            H[:pinion] = 8; state[] = 3
        elseif state[] == 3 && t >= on2
            H[:auto] = Set([:w]); state[] = 4
        end
        fx, fy = cos(st.yaw), sin(st.yaw); n = (-fy, fx)
        z = NG.terrain_height(g.world.island, st.P[1], st.P[2])
        rig.mode = :fixed       # low on the gear side, behind the rear axle, riding along
        rig.eye = Point3f(st.P[1] - 1.0f0 * n[1] - 0.55f0 * fx, st.P[2] - 1.0f0 * n[2] - 0.55f0 * fy, z + 0.42f0)
        rig.target = Point3f(st.P[1] - 0.10f0 * fx - 0.15f0 * n[1], st.P[2] - 0.10f0 * fy - 0.15f0 * n[2], z + 0.18f0)
        return nothing
    end
    NG.game_clip(path; size, seconds, fps = 30, samples, hour, warmup = 3, setup, shot, rasterize,
                 rig = NG.CameraRig(; mode = :fixed), keep = ((at[1] + 1.5f0 * f[1], at[2] + 1.5f0 * f[2], 0.4f0), 6.0), fade = 0.3)
end
