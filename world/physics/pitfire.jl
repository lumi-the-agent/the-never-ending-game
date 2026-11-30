# s227: a pit firing, solved through each pot's wall (project kiln, first link of "the pot decides the current").
# Three green pots stand round a bed of embers. For each pot two wall columns are solved, the side that faces the bed
# and the side away from it: 1D conduction through the 8 mm clay wall (k 0.8 W/mK, rho 1800, c 900), the outer face
# heated by the bed's radiation (a disc of radius PF_R at T_bed, view factor of a disc on its axis seen from d), both
# faces losing to the night by convection (h 10) and radiation to a 260 K sky. Green clay holds 4% water by mass:
# a node cannot pass 373 K until its water has boiled off (latent heat 2.26 MJ/kg). Through-wall thermal stress at
# the surfaces of a plate with a linear gradient: sigma = E alpha dT / (2 (1 - nu)) (Timoshenko & Goodier); the pot
# cracks when it passes dried clay's tensile strength (~2 MPa). The bed's temperature is the fuel the player feeds:
# here a feed schedule (smoulder 700 K, then more wood every PF_FEED s raises it 60 K, to 1100 K).
const PF_SIG = 5.670374e-8
const PF_K, PF_RHO, PF_C = 0.8, 1800.0, 900.0
const PF_WALL, PF_N = 0.008, 12
const PF_R = 0.22                      # m, ember bed radius
const PF_E, PF_ALPHA, PF_NU, PF_STRENGTH = 5e9, 6e-6, 0.2, 2.0e6
const PF_WATER = 0.04                  # kg water per kg clay
const PF_FEED = 600.0

pf_bed(t) = min(1100.0, 700.0 + 60.0 * floor(t / PF_FEED))
pf_view(d) = PF_R^2 / (PF_R^2 + d^2)   # disc on its axis, seen from distance d

"Solve one wall column at distance d from the bed's edge for `secs`; returns (t, Tout, Tin, sigma) sampled every `every` s."
function pf_column(d; secs = 7200.0, dt = 0.05, every = 10.0)
    dx = PF_WALL / (PF_N - 1)
    T = fill(290.0, PF_N); W = fill(PF_WATER * PF_RHO * dx, PF_N)    # kg water per m^2 per node
    m = PF_RHO * PF_C * dx                                            # J/K per m^2 per node
    F = pf_view(d)
    out = NamedTuple{(:t, :Tout, :Tin, :sigma), NTuple{4,Float64}}[]
    t = 0.0; nxt = 0.0
    while t <= secs
        Tb = pf_bed(t)
        q = zeros(PF_N)
        for i in 1:PF_N-1
            f = PF_K * (T[i] - T[i+1]) / dx
            q[i] -= f; q[i+1] += f
        end
        q[1] += F * 0.9 * PF_SIG * (Tb^4 - T[1]^4) + (1 - F) * 0.9 * PF_SIG * (260.0^4 - T[1]^4) + 10.0 * (290.0 - T[1])
        q[end] += 0.9 * PF_SIG * (260.0^4 - T[end]^4) * 0.3 + 5.0 * (290.0 - T[end])   # inside: a closed pot sees itself mostly
        q[1] *= 2; q[end] *= 2                                                          # half-cells at the faces
        for i in 1:PF_N
            dT = q[i] * dt / m
            if W[i] > 0 && T[i] + dT > 373.0                    # boiling: the heat above 373 K goes into the water
                need = (T[i] + dT - 373.0) * m / 2.26e6
                boil = min(W[i], need); W[i] -= boil
                T[i] = 373.0 + (need - boil) * 2.26e6 / m
            else
                T[i] += dT
            end
        end
        if t >= nxt
            push!(out, (t = t, Tout = T[1], Tin = T[end], sigma = PF_E * PF_ALPHA * (T[1] - T[end]) / (2 * (1 - PF_NU))))
            nxt += every
        end
        t += dt
    end
    return out
end

"Three pots at their distances: near side and far side (d + pot diameter). First crack time per pot or nothing."
function pf_solve(; dists = (0.06, 0.25, 0.55), dia = 0.14, kw...)
    map(dists) do d
        near = pf_column(d; kw...); far = pf_column(d + dia; kw...)
        k = findfirst(s -> s.sigma > PF_STRENGTH, near)
        (; d, near, far, crack = k === nothing ? nothing : near[k].t)
    end
end
