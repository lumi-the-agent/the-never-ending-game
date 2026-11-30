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

# s228: what the fire does to the clay itself. Two first-order Arrhenius reactions per wall node, integrated with the
# temperature: (1) dehydroxylation of kaolinite to metakaolin (~450-650 C, Ea ~170 kJ/mol; Ptacek et al. 2010 give
# 150-250): below it the "pot" is dried mud and slakes back to mud in brine, after it the clay is ceramic. (2) early
# sintering (glassy necks between grains from ~800 C, Ea ~300 kJ/mol): it closes pores. Porosity = 0.36 green,
# minus 0.04 on dehydroxylation (shrink), minus 0.14 x sintering. A pot holds brine only when every node of its
# wall (inner face of the far side is the coldest) passed dehydroxylation (x > 0.95).
const PF_RG = 8.314
const PF_DH = (Ea = 170e3, T50 = 820.0, tau = 600.0)    # rate 1/tau at T50 K
const PF_SN = (Ea = 300e3, T50 = 1150.0, tau = 3600.0)
pf_rate(r, T) = exp(-r.Ea / PF_RG * (1 / T - 1 / r.T50)) / r.tau
pf_porosity(x, s) = 0.36 - 0.04x - 0.14s
# s229: the clay grows stronger as it fires. Heating puts the cooler inner face in tension, so the wall cracks when the
# stress passes the strength of the INNER face's clay: dried clay ~2 MPa, low-fired (metakaolin) earthenware taken as
# ~6 MPa tensile (MOR of bisque ~10-15 MPa; tensile about half). Assumed values, linear in the dehydroxylated fraction.
# OFF by default (gain = 0) until the gain is sourced: with 4e6 the near pot no longer cracks (s229 trials, kiln.md).
pf_strength(xin, gain) = PF_STRENGTH + gain * xin

"Solve one wall column at distance d from the bed's edge for `secs`; returns (t, Tout, Tin, sigma, xmin, smean) sampled every `every` s."
# s229: `bury_at` (s): from then on the pot sits IN the embers: its outer face sees only the bed (F = 1) and takes
# contact/convection heat from the packed glowing fuel around it (h ~ 25 W/m^2K, packed-bed wall coefficients are
# 10-50). Set it at 0 and a cold green pot goes straight in; later, and it warms beside the fire first.
const PF_HBED = 25.0
function pf_column(d; secs = 7200.0, dt = 0.05, every = 10.0, bury_at = Inf, gain = 0.0)
    dx = PF_WALL / (PF_N - 1)
    T = fill(290.0, PF_N); W = fill(PF_WATER * PF_RHO * dx, PF_N)    # kg water per m^2 per node
    m = PF_RHO * PF_C * dx                                            # J/K per m^2 per node
    dist = d isa Function ? d : Returns(d)              # s229: d(t) lets a pot be stepped in towards the bed
    X = zeros(PF_N); S = zeros(PF_N)                                  # dehydroxylated, sintered fractions
    out = NamedTuple{(:t, :Tout, :Tin, :sigma, :xmin, :smean, :xout, :strength), NTuple{8,Float64}}[]
    t = 0.0; nxt = 0.0
    while t <= secs
        Tb = pf_bed(t); F = pf_view(dist(t))
        q = zeros(PF_N)
        for i in 1:PF_N-1
            f = PF_K * (T[i] - T[i+1]) / dx
            q[i] -= f; q[i+1] += f
        end
        q[1] += t >= bury_at ? 0.9 * PF_SIG * (Tb^4 - T[1]^4) + PF_HBED * (Tb - T[1]) :
                F * 0.9 * PF_SIG * (Tb^4 - T[1]^4) + (1 - F) * 0.9 * PF_SIG * (260.0^4 - T[1]^4) + 10.0 * (290.0 - T[1])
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
            X[i] += (1 - X[i]) * (1 - exp(-pf_rate(PF_DH, T[i]) * dt))
            S[i] += (1 - S[i]) * (1 - exp(-pf_rate(PF_SN, T[i]) * dt))
        end
        if t >= nxt
            push!(out, (t = t, Tout = T[1], Tin = T[end], sigma = PF_E * PF_ALPHA * (T[1] - T[end]) / (2 * (1 - PF_NU)),
                        xmin = minimum(X), smean = sum(S) / PF_N, xout = X[1], strength = pf_strength(X[end], gain)))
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
        k = findfirst(s -> s.sigma > s.strength, near)
        x = min(near[end].xmin, far[end].xmin); sm = (near[end].smean + far[end].smean) / 2
        (; d, near, far, crack = k === nothing ? nothing : near[k].t, x, porosity = pf_porosity(x, sm), ceramic = x > 0.95)
    end
end
