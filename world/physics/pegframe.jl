# The cart's frame, pegged (s230, projects/pegframe.md).
# A plane frame in plan: two pine side rails and two cross pieces (and optionally a diagonal brace), lying flat
# on the trestles. Members are Euler-Bernoulli beams (3 dof/node: u, v, theta), each member keeps its OWN end
# rotation at a joint; the joint couples the two rotations by a rotational spring made from its pegs:
#   slip modulus of one dowel, one shear plane (EN 1995-1-1 tab. 7.1): K_ser = rho_m^1.5 d / 23   [N/mm, rho kg/m3, d mm]
#   a peg group resists rotation by k_rot = K_ser * sum r_i^2 about the group's centre.
# One peg has r = 0: the joint is a hinge held only by the friction of the lap (ASSUMED k_fric below), so a frame
# on single pegs racks; two pegs or a brace make it stiff. Peg load: M / (n r) for a group, checked against the
# embedment strength f_h,0,k = 0.082 (1 - 0.01 d) rho_k  [N/mm2] times d times the member thickness (mode-I bound).
# The brace is a pinned truss member, pegged at both ends (axial spring = n K_ser in series with EA/L).
# Linear statics (small rotations, valid to about 0.1 rad); the push is stepped so the replay shows it growing.
using LinearAlgebra

const PF_PINE = (E = 9.0e9, rho = 500.0, rho_k = 380.0)
const PF_KFRIC = 40.0          # N m / rad, lap friction of a one-peg joint (ASSUMED, order of a hand-tight lap)

kser(d; rho = PF_PINE.rho) = rho^1.5 * (d * 1e3) / 23 * 1e3        # N/m
fpeg(d, t; rho_k = PF_PINE.rho_k) = 0.082 * (1 - 0.01 * d * 1e3) * rho_k * 1e6 * d * t   # N

"""
    frame_solve(; W, H, b, t, pegs, d, s, brace, P, steps)
Rails along x (length W), cross pieces along y (H), section b x t (wide face flat, bending in plan about the
t-axis: I = t b^3 / 12). `pegs` per corner (1 or 2, spaced `s`), `brace`: diagonal from (0,0) to (W,H).
The cross piece at x = 0 is held on the trestle (pinned); Lumi pushes the far corner (W,H) along +y with force P,
racking the rectangle about the held end. Returns per step the node positions,
the racking angle, and the worst peg force against its strength.
"""
function frame_solve(; W = 0.48, H = 0.32, b = 0.05, t = 0.02, pegs = 1, d = 0.012, s = 0.03, brace = false,
                     P = 40.0, steps = 30, nseg = 6)
    E = PF_PINE.E; A = b * t; I = t * b^3 / 12
    nodes = NTuple{2,Float64}[]; elems = Tuple{Int,Int}[]
    corner = [(0.0, 0.0), (W, 0.0), (W, H), (0.0, H)]
    # each member its own nodes; corners are duplicated per member
    member_end = Dict{Tuple{Int,Int},Int}()     # (member, end) -> node
    for m in 1:4
        a = corner[m]; c = corner[mod1(m + 1, 4)]
        first = length(nodes) + 1
        for k in 0:nseg
            push!(nodes, (a[1] + (c[1] - a[1]) * k / nseg, a[2] + (c[2] - a[2]) * k / nseg))
        end
        for k in 0:nseg-1; push!(elems, (first + k, first + k + 1)); end
        member_end[(m, 0)] = first; member_end[(m, 1)] = first + nseg
    end
    nn = length(nodes); K = zeros(3nn, 3nn)
    dof(n) = (3n - 2, 3n - 1, 3n)
    for (i, j) in elems
        x1, y1 = nodes[i]; x2, y2 = nodes[j]; L = hypot(x2 - x1, y2 - y1); c = (x2 - x1) / L; sn = (y2 - y1) / L
        k = [E*A/L 0 0 -E*A/L 0 0; 0 12E*I/L^3 6E*I/L^2 0 -12E*I/L^3 6E*I/L^2; 0 6E*I/L^2 4E*I/L 0 -6E*I/L^2 2E*I/L;
             -E*A/L 0 0 E*A/L 0 0; 0 -12E*I/L^3 -6E*I/L^2 0 12E*I/L^3 -6E*I/L^2; 0 6E*I/L^2 2E*I/L 0 -6E*I/L^2 4E*I/L]
        T = zeros(6, 6); R = [c sn 0; -sn c 0; 0 0 1]; T[1:3, 1:3] = R; T[4:6, 4:6] = R
        ix = [dof(i)..., dof(j)...]; K[ix, ix] .+= T' * k * T
    end
    ks = kser(d)
    krot = pegs == 1 ? PF_KFRIC : ks * pegs * (s / 2)^2 + PF_KFRIC
    big = 1e4 * ks
    joints = Tuple{Int,Int}[]
    for m in 1:4
        p = member_end[(m, 1)]; q = member_end[(mod1(m + 1, 4), 0)]; push!(joints, (p, q))
        for (a, kk) in ((1, big), (2, big), (3, krot))      # translations tied by the pegs' shear (stiff), rotation by krot
            ia = dof(p)[a]; ib = dof(q)[a]
            K[ia, ia] += kk; K[ib, ib] += kk; K[ia, ib] -= kk; K[ib, ia] -= kk
        end
    end
    if brace
        p = member_end[(1, 0)]; q = member_end[(2, 1)]      # (0,0) -> (W,H)
        L = hypot(W, H); c = W / L; sn = H / L
        kax = 1 / (1 / (E * A / L) + 2 / (pegs * ks))       # brace body in series with its pegs at both ends
        g = [-c, -sn, c, sn]; ix = [dof(p)[1], dof(p)[2], dof(q)[1], dof(q)[2]]
        K[ix, ix] .+= kax .* (g * g')
    end
    # held: both corners of the cross piece at x = 0 (member 4 runs (0,H)->(0,0)): pin translations
    fixed = Int[]
    for n in 1:nn
        if nodes[n][1] < 1e-9
            push!(fixed, dof(n)[1], dof(n)[2])
        end
    end
    free = setdiff(1:3nn, fixed)
    pushnode = member_end[(2, 1)]                           # corner (W,H), pushed along +y
    out = []
    for st in 0:steps
        f = zeros(3nn); f[dof(pushnode)[2]] = P * st / steps     # push across the frame at the far corner
        u = zeros(3nn); u[free] = K[free, free] \ f[free]
        pos = [(nodes[n][1] + u[3n-2], nodes[n][2] + u[3n-1]) for n in 1:nn]
        rack = atan(u[dof(member_end[(2, 0)])[2]], W)           # far end of the side rail swings: frame angle
        mj = maximum(abs(krot * (u[dof(p)[3]] - u[dof(q)[3]])) for (p, q) in joints)
        fp = pegs == 1 ? 0.0 : mj / (pegs * s / 2)
        push!(out, (; pos, rack, mj, fpeg = fp))
    end
    (; nodes, elems, member_end, steps = out, krot, kser = ks, fstrength = fpeg(d, t), W, H, brace, pegs)
end
