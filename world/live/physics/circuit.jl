# A circuit from what touches what (s189, projects/circuit.md 'Wire the jars yourself').
# Unknowns: the voltage of every node but ground (node 1) and the current of every branch. Equations: Kirchhoff's
# current law at each node, and each branch's own voltage law V_a - V_b = u(I) (I flows a -> b inside the branch).
# Newton on all of them together, so a nonlinear cell (Butler-Volmer overpotential), a motor's back-EMF or a plain
# cord are all just branches, and any wiring works: series, parallel, a jar clipped backwards, a short.
module Circuit

using LinearAlgebra

abstract type Branch end

"A cord or any ohmic part: u = R I."
struct Resistor <: Branch
    a::Int; b::Int; R::Float64
end
u(r::Resistor, I) = (r.R * I, r.R)

"""
A cell with its + post at `a`: open-circuit `E`, acid resistance `R`, and the two plates' overpotentials as
Butler-Volmer `eta = b asinh(I / (2 i0)) / ln 10` (zero at rest, Tafel at high current, right sign both ways).
I > 0 discharges (current leaves the + post through the outside), I < 0 charges.
"""
struct Cell <: Branch
    a::Int; b::Int; E::Float64; R::Float64; tafel::Float64; i0::Float64
end
function u(c::Cell, I)
    # discharging, current runs inside the cell from - (b) to + (a): the discharge current is -I in this branch's
    # a -> b sense, and V_a - V_b = E - R Id - eta(Id) with Id = -I; eta is odd, so u = E + R I + eta(I)
    x = I / (2c.i0)
    eta = c.tafel * asinh(x) / log(10)
    deta = c.tafel / log(10) / sqrt(1 + x^2) / (2c.i0)
    return (c.E + c.R * I + eta, c.R + deta)
end

isdefined(Main, :Plante) || Base.include(@__MODULE__, joinpath(@__DIR__, "plante.jl"))
const PL = isdefined(Main, :Plante) ? Main.Plante : Plante

"""
A formed lead jar (plante.jl's own two plates), + post at `a`: its voltage law is plante's, each plate's Butler-Volmer
overpotential on its REMAINING active surface (discharging: PbO2 on the positive, spongy lead on the negative;
charging: the sulphate on both), so a jar running empty sags by itself and a full one refuses charge.
"""
struct Jar <: Branch
    a::Int; b::Int; pos::Any; neg::Any; area::Float64; R::Float64
end
Jar(a, b, pos, neg; area = 0.03, R = 0.15) = Jar(a, b, pos, neg, area, R)
function u(c::Jar, I)
    k = PL.Kin()
    Id = -I; j = Id / c.area                       # discharge current (A) and density (A/m2)
    p, n = c.pos, c.neg
    ap = PL.A_V * p.d * (Id >= 0 ? p.x : p.s)
    an = PL.A_V * n.d * (Id >= 0 ? max(0.0, 1 - n.x - n.s) : n.s)
    ap = max(ap, 1e-9); an = max(an, 1e-9)
    xs = j / (2k.i0_s * ap); xn = j / (2k.i0_n * an)
    V = (k.E_s - k.b_s * asinh(xs) / log(10)) - (k.E_n + k.b_n * asinh(xn) / log(10)) - Id * c.R
    dVdj = -(k.b_s / log(10) / sqrt(1 + xs^2) / (2k.i0_s * ap) + k.b_n / log(10) / sqrt(1 + xn^2) / (2k.i0_n * an))
    return (V, -(dVdj / c.area - c.R))            # dV/dI = -dV/dId
end

"After a solve: every jar that discharged moves its plates on by plante.jl's discharge! (charging: next step)."
function advance!(bs, I, dt)
    for (j, br) in enumerate(bs)
        br isa Jar && -I[j] > 0 && PL.discharge!(br.pos, br.neg, -I[j], dt; area = br.area, R_acid = br.R)
    end
end

"A motor (or dynamo) between a and b: back-EMF `ke w` and its winding R: u = ke w + R I (I a -> b drives it)."
mutable struct Motor <: Branch
    a::Int; b::Int; ke::Float64; R::Float64; ω::Float64
end
u(m::Motor, I) = (m.ke * m.ω + m.R * I, m.R)

"""
    solve(nnodes, branches; I0, iters = 40, tol = 1e-10) -> (V, I)

Node 1 is ground. Returns node voltages (V[1] = 0) and branch currents (a -> b through each branch).
"""
function solve(nn::Int, bs::Vector{<:Branch}; I0 = zeros(length(bs)), V0 = zeros(nn), iters = 40, tol = 1e-10)
    nb = length(bs)
    nv = nn - 1                              # unknown voltages: nodes 2..nn
    x = vcat(V0[2:end], I0)
    J = zeros(nv + nb, nv + nb); F = zeros(nv + nb)
    V(x, k) = k == 1 ? 0.0 : x[k-1]
    for it in 1:iters
        fill!(J, 0); fill!(F, 0)
        for (j, br) in enumerate(bs)
            Ij = x[nv+j]
            # KCL: current leaves node a, enters node b
            br.a > 1 && (F[br.a-1] -= Ij; J[br.a-1, nv+j] -= 1)
            br.b > 1 && (F[br.b-1] += Ij; J[br.b-1, nv+j] += 1)
            uu, du = u(br, Ij)
            r = nv + j
            F[r] = V(x, br.a) - V(x, br.b) - uu
            br.a > 1 && (J[r, br.a-1] += 1)
            br.b > 1 && (J[r, br.b-1] -= 1)
            J[r, nv+j] -= du
        end
        dx = J \ F
        x .-= dx
        maximum(abs, dx) < tol && break
    end
    return vcat(0.0, x[1:nv]), x[nv+1:end]
end

end
