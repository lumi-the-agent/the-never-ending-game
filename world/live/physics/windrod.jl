# Winding copper onto an iron pole piece, turn by turn (s224, projects/fieldcoil.md).
# The wire is a 3D chain of nodes (XPBD, Macklin 2016, the hotrod.jl way extended to 3D): inextensible segments,
# bending between neighbouring segments (compliance from E I of copper), its own weight, contact with the iron core
# (a cylinder along x, radius Rc, between two cheeks) and with ITSELF (every node a sphere of the wire's radius:
# turns cannot pass through each other, so they stack, cross and slip). The core turns (the player's wing on the
# crank); the wire comes off a guide point the hand moves along the core (the traverse). Nothing counts turns by
# hand: `turns(w)` is the winding number of the nodes lying on the core about its axis, `length_on(w)` their real
# length, so R = rho L / A and the coil's ampere-turns come from where the wire really lies.
#   w = WindRod.Wire(; r = 0.4e-3); WindRod.wind!(w, θdot, guide_x; seconds)
module WindRod

const G = 9.81
const RHO_CU = 1.72e-8          # Ohm m
const DENS = 8960.0
const E_CU = 117e9              # annealed copper

mutable struct Wire
    p::Vector{NTuple{3,Float64}}     # nodes in the CORE's frame (x along the axis)
    v::Vector{NTuple{3,Float64}}
    l::Float64                       # segment rest length
    r::Float64                       # wire radius
    Rc::Float64                      # core radius
    xmin::Float64; xmax::Float64     # cheeks
    θ::Float64                       # core angle turned so far
    anchor::Int                      # node pinned to the core (the wire's start, tied on)
end

"The wire starts tied at the core's surface at x = xmin + r and runs straight out (−z, down to the spool) `n` nodes."
function Wire(; r = 0.4e-3, Rc = 0.012, xmin = -0.015, xmax = 0.015, n = 30, l = 1.2e-3)
    x0 = xmin + r; p = [(x0, 0.0, -(Rc + r) - (i - 1) * l) for i in 1:n]   # hangs straight down from the tie
    p[1] = (x0, 0.0, -(Rc + r))
    Wire(p, [(0.0, 0.0, 0.0) for _ in p], l, r, Rc, xmin, xmax, 0.0, 1)
end

@inline add(a, b) = (a[1] + b[1], a[2] + b[2], a[3] + b[3])
@inline sub(a, b) = (a[1] - b[1], a[2] - b[2], a[3] - b[3])
@inline mul(a, s) = (a[1] * s, a[2] * s, a[3] * s)
@inline nrm(a) = sqrt(a[1]^2 + a[2]^2 + a[3]^2)

rot(p, a) = (p[1], p[2] * cos(a) - p[3] * sin(a), p[2] * sin(a) + p[3] * cos(a))

"""
    wind!(w, ω, guide_x; seconds, dt, iters, tension)

Turn the core at `ω` rad/s for `seconds` while the hand holds the free end at `guide_x` along the axis, a little
tension pulling it towards the spool. In the core's frame the core stands still and the world (gravity, the guide)
turns at −ω: the tied end and the wire lying on the core ride with it, the rest is pulled on.
"""
function wind!(w::Wire, ω, guide_x; seconds = 0.1, dt = 2e-4, iters = 8, hold = 0.02, slip = 0.01, damping = 4.0)
    fed = 0.0
    m = DENS * pi * w.r^2 * w.l
    Ib = pi * w.r^4 / 4; αb = w.l / (E_CU * Ib)          # bending compliance (rad^2 per N m... per joint)
    gd = 2w.r                                             # self contact distance
    cell = gd; grid = Dict{NTuple{3,Int},Vector{Int}}()
    for _ in 1:round(Int, seconds / dt)
        w.θ += ω * dt
        g = rot((0.0, 0.0, -G), -w.θ)                     # gravity seen from the turning core
        guide = rot((guide_x, 0.0, -(w.Rc + hold)), -w.θ) # the hand pinches the wire `hold` below the core
        q = copy(w.p); n = length(q)
        for i in 1:n
            i == w.anchor && continue
            v = mul(w.v[i], max(0.0, 1 - damping * dt))
            f = mul(g, m)
            v = add(v, mul(f, dt / m))
            q[i] = add(w.p[i], mul(v, dt))
        end
        q[n] = guide                                      # the hand's end is where the hand is
        empty!(grid)
        for i in 1:n
            k = (floor(Int, q[i][1] / cell), floor(Int, q[i][2] / cell), floor(Int, q[i][3] / cell))
            push!(get!(grid, k, Int[]), i)
        end
        for _ in 1:iters
            for i in 1:n-1                                  # segment lengths
                d = sub(q[i+1], q[i]); L = nrm(d); L < 1e-12 && continue
                c = (L - w.l) / L
                if i + 1 == n                                # the hand does not give: the wire comes to it
                    q[i] = add(q[i], mul(d, c))
                elseif i == w.anchor
                    q[i+1] = sub(q[i+1], mul(d, c))
                else
                    q[i] = add(q[i], mul(d, 0.5c)); q[i+1] = sub(q[i+1], mul(d, 0.5c))
                end
            end
            for i in 2:n-2                                  # bending: pull the middle node towards its neighbours' mean
                i == w.anchor && continue
                mid = mul(add(q[i-1], q[i+1]), 0.5); s = 1 / (1 + αb * 1e3)
                q[i] = add(q[i], mul(sub(mid, q[i]), 0.25 * s))
            end
            for i in 1:n-1                                  # the core and its cheeks
                i == w.anchor && continue
                x, y, z = q[i]; rr = hypot(y, z)
                if x > w.xmin && x < w.xmax && rr < w.Rc + w.r
                    s = (w.Rc + w.r) / max(rr, 1e-9); q[i] = (x, y * s, z * s)
                elseif rr < w.Rc + 0.006 && x <= w.xmin + w.r && x > w.xmin - 0.004
                    q[i] = (w.xmin + w.r, y, z)
                elseif rr < w.Rc + 0.006 && x >= w.xmax - w.r && x < w.xmax + 0.004
                    q[i] = (w.xmax - w.r, y, z)
                end
            end
            for i in 1:n                                    # turns cannot pass through each other
                k = (floor(Int, q[i][1] / cell), floor(Int, q[i][2] / cell), floor(Int, q[i][3] / cell))
                for a in -1:1, b in -1:1, c in -1:1
                    for j in get(grid, (k[1] + a, k[2] + b, k[3] + c), Int[])
                        j <= i + 1 && continue
                        d = sub(q[j], q[i]); L = nrm(d)
                        (L >= gd || L < 1e-12) && continue
                        c2 = (gd - L) / L
                        (i == w.anchor || i == n) || (q[i] = sub(q[i], mul(d, 0.5c2)))
                        (j == w.anchor || j == n) || (q[j] = add(q[j], mul(d, 0.5c2)))
                    end
                end
            end
        end
        for i in 1:n
            w.v[i] = mul(sub(q[i], w.p[i]), 1 / dt)
        end
        w.p = q
        # the spool pays out: XPBD leaves the chain stretched by what pulls on it; when the free span is stretched by
        # more than `slip` (the hand's grip), one more segment slides through the fingers
        span = sum(nrm(sub(w.p[i+1], w.p[i])) for i in max(1, n - 12):n-1)
        # and never faster than the turning core can take it up (its surface speed over 3 layers, plus 50%)
        fed += dt
        if span > (n - max(1, n - 12)) * w.l * (1 + slip) && fed >= w.l / (1.5 * abs(ω) * (w.Rc + 6w.r))
            fed = 0.0
            n < 20_000 || error("WindRod: the wire ran away ($n nodes)")
            mid = add(w.p[n-1], mul(sub(w.p[n], w.p[n-1]), w.l / nrm(sub(w.p[n], w.p[n-1]))))
            insert!(w.p, n, mid); insert!(w.v, n, w.v[n-1])
        end
    end
    return w
end

"Nodes lying on the core (within 3 wire layers of its surface, between the cheeks)."
oncore(w::Wire) = [i for (i, p) in enumerate(w.p) if w.xmin - 1e-4 <= p[1] <= w.xmax + 1e-4 && hypot(p[2], p[3]) < w.Rc + 7w.r]

"Winding number about the core's axis of the wire lying on it (signed turns), from the nodes' own angles."
function turns(w::Wire)
    idx = oncore(w); isempty(idx) && return 0.0
    last = maximum(idx); a = 0.0
    for i in 1:last-1
        a1 = atan(w.p[i][3], w.p[i][2]); a2 = atan(w.p[i+1][3], w.p[i+1][2])
        da = a2 - a1; da > pi && (da -= 2pi); da < -pi && (da += 2pi)
        a += da
    end
    return abs(a) / 2pi
end

length_on(w::Wire) = (idx = oncore(w); isempty(idx) ? 0.0 : (maximum(idx) - 1) * w.l)
resistance(w::Wire) = RHO_CU * length_on(w) / (pi * w.r^2)
"Layers: the radial spread of the wound wire in wire diameters."
layers(w::Wire) = (idx = oncore(w); isempty(idx) ? 0 : round(Int, (maximum(hypot(w.p[i][2], w.p[i][3]) for i in idx) - w.Rc) / (2w.r) + 0.5))

end
