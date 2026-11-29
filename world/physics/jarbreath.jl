# s210, idea 'The jar gets its breath back' (project jarbreath): the acid a discharging jar uses has to diffuse in
# to where the plate reacts. Under a heavy current the pores starve, the voltage sags (Nernst on the local acid), and
# at rest acid diffuses back: the jar recovers. Nothing here is a Peukert fit; sag and recovery come from Fick.
#
# Geometry, one electrode face (the cell is taken as two alike electrodes in series with the acid between them):
#   [ active layer, depth d, porosity eps, Bruggeman D_eff = D eps^1.5 ] [ free acid, half the plate gap ]
# Reaction (discharge, both plates): one H2SO4 used per 2 electrons at each electrode. The current at depth x is
# shared by c(x) * solid(x) (where both acid and unreacted lead/PbO2 are), so it moves inwards as the face starves.
# Cell EMF: E0 = 2.041 V at c0 (1.2 g/cm3 acid ~ 3370 mol/m3); E = E0 + 2 (RT/2F) ln(c_eff / c0), activity taken as
# concentration (an approximation: the real activity coefficient of H2SO4 rises steeply with c; next: Pitzer data).
# Numbers: D(H2SO4, 25 C, ~5 M) = 1.7e-9 m2/s (Pavlov 2011 ch. 1); porosity 0.5 for both Plante's layer and paste.
module JarBreath

const F = 96485.0; const R = 8.314; const T = 298.0
const C0 = 3370.0          # mol/m3, 1.2 g/cm3 sulphuric acid
const D = 1.7e-9
const E0 = 2.041
const PB_MOL = 11340 / 0.2072   # mol/m3 of solid lead

Base.@kwdef struct Par
    d::Float64 = 5.7e-6     # active layer depth (m): Plante's formed layer from Downhill.jars (s210 measured 5.7 um)
    eps::Float64 = 0.5
    gap::Float64 = 3e-3     # free acid between this face and the middle of the gap (m)
    area::Float64 = 0.03    # m2 of plate (both faces, Downhill.AREA)
    util::Float64 = 0.5     # share of the solid that can react before the sulphate blocks it
    R_acid::Float64 = 0.15  # ohm, the jar's acid and lugs (Downhill.R_ACID)
    nl::Int = 30            # cells in the layer
    ng::Int = 30            # cells in the free acid
end

mutable struct State
    c::Vector{Float64}      # acid, layer cells then free-acid cells (mol per m3 of liquid)
    s::Vector{Float64}      # reactable solid left in each layer cell (mol per m3 of layer)
    t::Float64
end
State(p::Par) = State(fill(C0, p.nl + p.ng), fill(PB_MOL * (1 - p.eps) * p.util, p.nl), 0.0)

held_Ah(p::Par, st::State) = sum(st.s) * p.d / p.nl * p.area * 2F / 3600   # per electrode = per cell

"""
    step!(p, st, I, dt) -> V

Draw `I` amps from the cell for `dt` seconds (I = 0 is rest). Returns the terminal voltage (0 when starved).
"""
function step!(p::Par, st::State, I, dt)
    nl, ng = p.nl, p.ng; hl = p.d / nl; hg = p.gap / ng
    x = vcat(fill(hl, nl), fill(hg, ng))                    # cell widths
    Deff = vcat(fill(D * p.eps^1.5, nl), fill(D, ng))
    phi = vcat(fill(p.eps, nl), fill(1.0, ng))              # liquid share
    # explicit steps under the stability limit
    dtmax = 0.4 * minimum(x .^ 2 ./ Deff)
    n = max(1, ceil(Int, dt / dtmax)); h = dt / n
    V = 0.0
    for _ in 1:n
        w = [max(st.c[i], 0.0) * st.s[i] for i in 1:nl]
        W = sum(w)
        starved = W <= 0
        jvol = starved ? zeros(nl) : (I / (2F) / p.area) .* w ./ W ./ hl   # mol/m3 of layer per s
        flux = zeros(nl + ng + 1)                            # mol/m2/s between cells, + towards the gap
        for i in 1:nl+ng-1
            # series conductance of the two half cells (m/s); pores carry eps of the face's area
            G = 2 / (x[i] / Deff[i] + x[i+1] / Deff[i+1])
            flux[i+1] = -G * (st.c[i+1] - st.c[i]) * (i <= nl ? p.eps : 1.0)
        end
        for i in 1:nl+ng
            src = i <= nl ? -jvol[i] : 0.0
            st.c[i] += h * ((flux[i] - flux[i+1]) / x[i] + src) / phi[i]
        end
        for i in 1:nl
            st.s[i] = max(st.s[i] - h * jvol[i], 0.0)
        end
        ceff = starved ? 0.0 : sum(w .* st.c[1:nl]) / W
        V = (starved || ceff <= 1.0) ? 0.0 : E0 + (R * T / F) * log(ceff / C0) - I * p.R_acid
        st.t += h
    end
    max(V, 0.0)
end

"""
    run(p; I, on, off, cycles, dt) -> (t, V)

The cart's rhythm: pull `I` amps for `on` s, rest `off` s, `cycles` times.
"""
function run(p::Par; I = 3.0, on = 300.0, off = 300.0, cycles = 3, dt = 2.0, Vcut = 1.75)
    st = State(p); ts = Float64[]; Vs = Float64[]; cut = Float64[]
    for _ in 1:cycles
        t1 = st.t + on
        while st.t < t1
            V = step!(p, st, I, dt); push!(ts, st.t); push!(Vs, V)
            V < Vcut && (push!(cut, st.t); break)            # below this the drum stalls: the cart stops
        end
        t2 = st.t + off
        while st.t < t2
            V = step!(p, st, 0.0, dt); push!(ts, st.t); push!(Vs, V)
        end
    end
    (; t = ts, V = Vs, cut, held = held_Ah(p, st), st)
end

end
