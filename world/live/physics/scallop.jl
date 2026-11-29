# One scallop valve as a mesh (s203 free part, projects/electroplate.md): the critic's retake wants ONE shell on its cord
# in the blue jar, not a heap. A fan of `nrib` radial ribs from the hinge, cupped, with two ears at the hinge, given a
# real wall thickness (top and bottom skins stitched at the rim) so it renders as a solid and voxelises as one.
# Units: metres. Hinge at the origin, the fan opens along +y, the cup bulges to +z (outside of the valve).
module Scallop

using GeometryBasics, LinearAlgebra

"""
    mesh(; R = 0.06, half = deg2rad(52), nrib = 17, depth = 0.012, rib = 0.0018, t = 0.0012, nr = 48, nt = 160)

Points and triangle faces of one valve, radius `R` hinge to rim, fan half-angle `half`, `nrib` ribs of height `rib`
at the rim, cup `depth`, wall `t`. Returns (ps, faces, top) with `top[i]` true for the outer (convex) skin.
"""
function mesh(; R = 0.06, half = deg2rad(52), nrib = 17, depth = 0.012, rib = 0.0018, t = 0.0012, nr = 48, nt = 160,
              ear = 0.16)
    # mid-surface z(r, θ): a dome highest a third of the way out, ribs growing from the hinge
    function surf(s, u)                          # s in [0,1] (hinge -> rim), u in [-1,1] across the fan
        θ = u * half
        r = R * s
        x, y = r * sin(θ), r * cos(θ)
        dome = depth * sin(pi * s^0.8) * (1 - 0.35 * s) * cos(u * pi / 2)^0.6
        ribs = rib * s^0.7 * cos(pi * nrib * (u + 1) / 2)^2      # nrib crests across the fan
        Point3(x, y, dome + ribs)
    end
    grid = [surf(i / nr, j / nt * 2 - 1) for i in 0:nr, j in 0:nt]
    # the ears: a flat wing either side of the hinge, out to ear*R
    ps = Point3{Float64}[]; faces = TriangleFace{Int}[]; top = Bool[]
    # normals of the mid surface by finite differences, then two skins at ±t/2
    nrm = similar(grid, Vec3{Float64})
    for i in 0:nr, j in 0:nt
        a = grid[min(i + 1, nr) + 1, j + 1] - grid[max(i - 1, 0) + 1, j + 1]
        b = grid[i + 1, min(j + 1, nt) + 1] - grid[i + 1, max(j - 1, 0) + 1]
        n = cross(Vec3{Float64}(b...), Vec3{Float64}(a...))
        nn = norm(n)
        nrm[i + 1, j + 1] = nn < 1e-12 ? Vec3(0.0, 0.0, 1.0) : n / nn
        nrm[i + 1, j + 1][3] < 0 && (nrm[i + 1, j + 1] = -nrm[i + 1, j + 1])
    end
    W = (nr + 1) * (nt + 1)
    id(i, j, skin) = skin * W + i * (nt + 1) + j + 1
    for skin in 0:1, i in 0:nr, j in 0:nt
        sgn = skin == 0 ? 0.5 : -0.5
        push!(ps, Point3{Float64}((grid[i + 1, j + 1] + sgn * t * nrm[i + 1, j + 1])...))
        push!(top, skin == 0)
    end
    for i in 0:(nr - 1), j in 0:(nt - 1)
        a, b, c, d = id(i, j, 0), id(i + 1, j, 0), id(i + 1, j + 1, 0), id(i, j + 1, 0)
        push!(faces, TriangleFace(a, b, c), TriangleFace(a, c, d))
        a, b, c, d = id(i, j, 1), id(i + 1, j, 1), id(i + 1, j + 1, 1), id(i, j + 1, 1)
        push!(faces, TriangleFace(a, c, b), TriangleFace(a, d, c))
    end
    # stitch the rim (i = nr) and the two straight sides (j = 0, j = nt)
    for j in 0:(nt - 1)
        a, b, c, d = id(nr, j, 0), id(nr, j + 1, 0), id(nr, j + 1, 1), id(nr, j, 1)
        push!(faces, TriangleFace(a, c, b), TriangleFace(a, d, c))
    end
    for i in 0:(nr - 1), (j, flip) in ((0, true), (nt, false))
        a, b, c, d = id(i, j, 0), id(i + 1, j, 0), id(i + 1, j, 1), id(i, j, 1)
        flip ? push!(faces, TriangleFace(a, b, c), TriangleFace(a, c, d)) :
               push!(faces, TriangleFace(a, c, b), TriangleFace(a, d, c))
    end
    # the two ears: flat triangles off the hinge at ±(half + 0.35), sized ear*R, as thin plates
    for sgn in (-1, 1)
        θa = sgn * half; θb = sgn * (half + 0.9)
        e = ear * R
        p0 = Point3(0.0, 0.0, 0.0); p1 = Point3(e * sin(θa), e * cos(θa), 0.0)
        p2 = Point3(1.3 * e * sin(θb), 1.3 * e * cos(θb), 0.0)
        base = length(ps)
        for p in (p0, p1, p2); push!(ps, p + Point3(0, 0, t / 2)); push!(top, true); end
        for p in (p0, p1, p2); push!(ps, p - Point3(0, 0, t / 2)); push!(top, false); end
        push!(faces, TriangleFace(base + 1, base + 2, base + 3), TriangleFace(base + 4, base + 6, base + 5))
    end
    # s203: the skins and stitches above wind inward (cross(dr, du) = -z on the outer skin): flip them all so the
    # normals face out (the ears' windings differ by side; they are tiny plates)
    faces = [TriangleFace(f[1], f[3], f[2]) for f in faces]
    return ps, faces, top
end

end
