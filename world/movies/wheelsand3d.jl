# s246: the driven wheel in a THIN 3D STRIP of sand (tools/dunesand/wheel3d_gpu.jl: 294k MPM points on the Mantle GPU,
# 12 rad/s, 180 N, 0.9 s). The sand's top surface is a mesh cut INTO the beach: the island's terrain vertices under the strip
# are sunk, and a patch in the terrain's own colours and material (seamless apron) carries the simulated surface, so the
# rut, the berms beside it and the heap behind are the solver's. Grains above the surface fly as grains.
using NeverendingGame, Makie, Serialization, GeometryBasics
const NG = NeverendingGame

"Top of the sand per (x, y) bin; grains more than `gap` above the bed below them are flying."
function sand_top(X, xs, ys, dxb; gap = 0.03f0)
    nx, ny = length(xs), length(ys)
    cols = [Float32[] for _ in 1:nx, _ in 1:ny]
    for p in X
        i = clamp(floor(Int, p[1] / dxb) + 1, 1, nx); j = clamp(floor(Int, p[2] / dxb) + 1, 1, ny)
        push!(cols[i, j], p[3])
    end
    T = zeros(Float32, nx, ny); fly = Point3f[]
    for j in 1:ny, i in 1:nx
        z = sort!(cols[i, j]; rev = true)
        isempty(z) && continue
        k = 1
        for m in 1:length(z) - 1          # walk down past gaps: those above are in the air
            z[m] - z[m + 1] > gap && (k = m + 1)
        end
        T[i, j] = z[k] + 0.004f0
        for m in 1:k - 1
            push!(fly, Point3f(xs[i] + dxb * (rand(Float32) - 0.5f0), ys[j] + dxb * (rand(Float32) - 0.5f0), z[m]))
        end
    end
    S = copy(T)                            # one 3x3 smoothing pass (a bin is 1.25 cm, grains 6 mm)
    for j in 2:ny - 1, i in 2:nx - 1
        S[i, j] = sum(@view T[i-1:i+1, j-1:j+1]) / 9
    end
    S, fly
end

function wheelsand3d_film(path; hour = 17.0, slow = 5.0, samples = 16, size = (960, 540), rasterize = false,
                          spot = (4.0f0, -17.4f0), eye = (-0.85f0, -0.55f0, 0.95f0), fps = 12, apron = 0.65f0, dxs = 0.01f0,
                          data = "/sim/Programmieren/SimGame/world/media/dunesand/wheel3d_w12.jls")
    D = deserialize(data); F = D.frames; R = D.R; depth = Float32(D.depth); b = D.b
    x0 = spot[1] - D.len / 2; y0 = spot[2] - D.wid / 2            # strip origin in the world
    isl = Ref{Any}(nothing)
    gz(x, y) = NG.ground(isl[], (x, y))[3] + 0.01f0      # 1 cm proud: the coarse terrain must not poke through the patch
    dxb = Float32(D.h)
    bxs = range(dxb / 2; step = dxb, length = ceil(Int, D.len / dxb)); bys = range(dxb / 2; step = dxb, length = ceil(Int, D.wid / dxb))
    # the patch: strip + apron, 1 cm vertices
    pxs = range(x0 - apron, x0 + D.len + apron; step = dxs); pys = range(y0 - apron, y0 + D.wid + apron; step = dxs)
    nx, ny = length(pxs), length(pys)
    idx(i, j) = (j - 1) * nx + i
    faces = GLTriangleFace[]
    for j in 1:ny - 1, i in 1:nx - 1
        push!(faces, GLTriangleFace(idx(i, j), idx(i + 1, j), idx(i + 1, j + 1)))
        push!(faces, GLTriangleFace(idx(i, j), idx(i + 1, j + 1), idx(i, j + 1)))
    end
    G = Ref{Matrix{Float32}}(); C0 = Ref{Vector{RGBf}}()
    function surf(fr)
        S, fly = sand_top(fr.x, bxs, bys, dxb)
        pts = Vector{Point3f}(undef, nx * ny); cols = similar(C0[])
        for j in 1:ny, i in 1:nx
            x = pxs[i]; y = pys[j]; z = G[][i, j]; dz = 0f0
            u = (x - x0) / dxb + 0.5f0; v = (y - y0) / dxb + 0.5f0      # bilinear in the bin grid
            if 1 ≤ u ≤ length(bxs) && 1 ≤ v ≤ length(bys)
                i0 = min(floor(Int, u), length(bxs) - 1); j0 = min(floor(Int, v), length(bys) - 1); a = u - i0; c = v - j0
                top = (1 - a) * (1 - c) * S[i0, j0] + a * (1 - c) * S[i0 + 1, j0] + (1 - a) * c * S[i0, j0 + 1] + a * c * S[i0 + 1, j0 + 1]
                dz = top - depth - 0.004f0
            end
            ex = max(x0 - x, x - x0 - D.len, 0f0); ey = max(y0 - y, y - y0 - D.wid, 0f0)   # distance out of the strip
            fade = clamp(1f0 - max(ex, ey) / (0.6f0 * apron), 0f0, 1f0)          # the apron sinks under the beach: no rectangle
            pts[idx(i, j)] = Point3f(x, y, z + dz - 0.022f0 * (1f0 - fade))
            k = clamp(1f0 - 6f0 * abs(dz), 0.78f0, 1f0)              # turned-up sand is the damp, darker sand from below
            cols[idx(i, j)] = C0[][idx(i, j)] * k
        end
        fl = [Point3f(x0 + p[1], y0 + p[2], gz(x0 + p[1], y0 + p[2]) + p[3] - depth) for p in fly]
        GeometryBasics.mesh(pts, faces; normal = GeometryBasics.normals(pts, faces)), cols, fl
    end
    patch = Observable{Any}(nothing); pcol = Observable(RGBf[]); fpts = Observable(Point3f[])
    oak = NG.Hikari.Principled(base_color = (0.36f0, 0.21f0, 0.10f0), roughness = 0.55f0)
    iron = NG.Hikari.Metallic(; base_color = (0.55, 0.53, 0.50), roughness = 0.35f0)
    sandm = NG.Hikari.Principled(base_color = (0.82f0, 0.67f0, 0.45f0), roughness = 0.95f0)
    disc = GeometryBasics.normal_mesh(Cylinder(Point3f(0, -b / 2 - 0.004f0, 0), Point3f(0, b / 2 + 0.004f0, 0), R - 0.012f0))
    tyre = GeometryBasics.normal_mesh(Cylinder(Point3f(0, -b / 2, 0), Point3f(0, b / 2, 0), R))
    hub = GeometryBasics.normal_mesh(Cylinder(Point3f(0, -b / 2 - 0.05f0, 0), Point3f(0, b / 2 + 0.05f0, 0), 0.025f0))
    spokes = [GeometryBasics.normal_mesh(Rect3f(Vec3f(-0.012f0, -b / 2 - 0.022f0, -R + 0.02f0), Vec3f(0.024f0, 0.02f0, 2R - 0.04f0))),
              GeometryBasics.normal_mesh(Rect3f(Vec3f(-R + 0.02f0, -b / 2 - 0.022f0, -0.012f0), Vec3f(2R - 0.04f0, 0.02f0, 0.024f0)))]
    wheelplots = Any[]; last = Ref(0); recolour = Ref{Any}(nothing); coloured = Ref(false)
    function place!(g, t)
        s = clamp(t / slow, 0f0, F[end].t)
        k = clamp(round(Int, s * (length(F) - 1) / F[end].t) + 1, 1, length(F)); fr = F[k]
        if k != last[]
            m, cols, fl = surf(fr); patch[] = m; pcol[] = cols; fpts[] = fl; last[] = k
        end
        wx = x0 + fr.xc[1]
        c = Point3f(wx, spot[2], gz(wx, spot[2]) + fr.xc[2] - depth)
        for p in wheelplots
            Makie.rotate!(p, Vec3f(0, 1, 0), fr.θ); Makie.translate!(p, c)
        end
        c
    end
    setup = function (g)
        is = g.world.island; isl[] = is
        G[] = [gz(x, y) for x in pxs, y in pys]
        sc = g.stage.scene
        # sink the island's own terrain vertices under the strip, so the rut can go below the beach
        tp = sc.plots[findfirst(p -> haskey(p.attributes, :name) && p.attributes[:name][] === :terrain, sc.plots)]
        tc = tp.color[]; n = 220; ext = 2.2f0 * is.radius; dd = 2ext / (n - 1)     # the terrain's own vertex colours, bilinear
        function tcol(x, y)
            u = (x + ext) / dd + 1; v = (y + ext) / dd + 1; i = floor(Int, u); j = floor(Int, v); a = Float32(u - i); c = Float32(v - j)
            k(i, j) = RGBf(tc[(j - 1) * n + i])
            (1 - a) * (1 - c) * k(i, j) + a * (1 - c) * k(i + 1, j) + (1 - a) * c * k(i, j + 1) + a * c * k(i + 1, j + 1)
        end
        C0[] = vec([tcol(x, y) for x in pxs, y in pys])
        # s246: the terrain's vertex colours read back GREEN here (the cove's sand is meadow.jl's SAND): use that colour
        sandc = isdefined(Main, :SAND) ? RGBf(Main.SAND) : RGBf(0.86f0, 0.75f0, 0.56f0)
        @info "rut patch colour" sandc tcol(spot...)
        C0[] = fill(sandc, nx * ny)
        recolour[] = function ()
            for p in sc.plots                                                # the testwheel plugin's replay stands on this spot: hide it
                haskey(p.attributes, :name) && startswith(String(p.attributes[:name][]), "testwheel") && (p.visible[] = false)
            end
        end
        tm = tp[1][]
        # s246: sunk out to one terrain cell (0.48 m) round the strip: with 5 cm, the triangles rising from the sunk vertices
        # to the next ones crossed the strip and poked up through the 7 cm rut as pale ovals (critic: 'holes, light leaks')
        mg = 0.45f0
        tpts = [(x0 - mg < p[1] < x0 + D.len + mg && y0 - mg < p[2] < y0 + D.wid + mg) ? p - Point3f(0, 0, 0.3f0) : p
                for p in GeometryBasics.coordinates(tm)]
        tp[1][] = GeometryBasics.Mesh(tpts, GeometryBasics.faces(tm); normal = GeometryBasics.normals(tm))
        last[] = 0; place!(g, 0f0)
        mesh!(sc, patch; color = pcol, material = NG.Hikari.Diffuse(color = (1, 1, 1)), name = :rut_patch)
        meshscatter!(sc, fpts; markersize = 0.0028f0, color = RGBf(0.80, 0.65, 0.44), material = sandm, name = :wheel_spray)
        push!(wheelplots, mesh!(sc, disc; color = RGBf(0.36, 0.21, 0.10), material = oak, name = :wheel_disc))
        push!(wheelplots, mesh!(sc, tyre; color = RGBf(0.55, 0.53, 0.50), material = iron, name = :wheel_tyre))
        push!(wheelplots, mesh!(sc, hub; color = RGBf(0.55, 0.53, 0.50), material = iron, name = :wheel_hub))
        for (j, m) in enumerate(spokes)
            push!(wheelplots, mesh!(sc, m; color = RGBf(0.30, 0.17, 0.08), material = oak, name = Symbol(:wheel_spoke, j)))
        end
        place!(g, 0f0)
        nothing
    end
    rig = NG.CameraRig(); rig.mode = :fixed
    shot = function (g, rig, t)
        coloured[] || (recolour[](); last[] = 0; coloured[] = true)
        place!(g, Float32(t))
        mid = Point3f(spot[1] + 0.05f0, spot[2], gz(spot[1], spot[2]) + 0.02f0)
        rig.eye = mid + Point3f(eye...); rig.target = mid
        nothing
    end
    NG.game_clip(path; size, seconds = slow * F[end].t + 1.0, fps, samples, hour, warmup = 3, rig, rasterize, setup, shot,
                 fade = 0.3, keep = ((spot[1], spot[2], 1.0f0), 1.5))
end
