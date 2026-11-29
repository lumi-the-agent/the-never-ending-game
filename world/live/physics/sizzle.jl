# The sizzle of hot lead on damp sand (s209, plugins/leadfreeze.jl): the heat that goes into the sand
# (Casting's contact flux of a semi-infinite solid, q = e (T - T0) / sqrt(pi t), damp sand e = 1200) boils the
# sand's water; the steam leaves as bubbles through the wet layer, and each bubble rings as it forms and pops at its
# Minnaert frequency f = 3.26 m/s / r (r from 0.3 to 2 mm: 1.6 to 11 kHz). Bubble count per second = steam mass rate /
# one bubble's steam mass; the loudness follows sqrt(count) (incoherent pops). Nothing but that heat flux shapes it:
# a hiss that is loudest at the first touch and dies as 1/sqrt(t).
module Sizzle
using Random

const SR = 44100

function sizzle_wav(path; seconds = 4.0, T = 360.0, T0 = 15.0, e = 1200.0, A = 0.0144, wetfrac = 0.15, seed = 1)
    rng = MersenneTwister(seed)
    n = round(Int, seconds * SR); buf = zeros(n)
    hfg = 2.26e6 + 4186 * (100 - T0)                 # J/kg to heat and boil the water
    rho_v = 0.6                                       # steam kg/m3
    cap = 6000.0                                      # synthesised pops per second at most
    t = 0.02
    while t < seconds
        q = e * (T - T0) / sqrt(pi * t)               # W/m2 into the sand
        mdot = wetfrac * q * A / hfg                  # kg/s of steam (part of the heat boils water)
        rate = mdot / (rho_v * 4 / 3 * pi * (1e-3)^3) # 1 mm bubbles per second
        r_synth = min(rate, cap)
        gain = sqrt(rate / r_synth) / sqrt(cap)
        t += -log(rand(rng)) / r_synth
        r = 3e-4 * (2e-3 / 3e-4)^rand(rng)            # log-uniform 0.3..2 mm
        f = 3.26 / r; tau = 12 / f                    # rings ~12 cycles
        a = gain * r / 1e-3
        i0 = round(Int, t * SR)
        for k in 0:round(Int, 5tau * SR)
            i = i0 + k; i > n && break
            s = k / SR
            buf[i] += a * sin(2pi * f * s) * exp(-s / tau)
        end
    end
    buf ./= max(maximum(abs, buf) / 0.8, 1e-9)
    open(path, "w") do io
        write(io, "RIFF", UInt32(36 + 2n), "WAVE", "fmt ", UInt32(16), UInt16(1), UInt16(1), UInt32(SR), UInt32(2SR),
              UInt16(2), UInt16(16), "data", UInt32(2n))
        for x in buf; write(io, round(Int16, clamp(x, -1, 1) * 32000)); end
    end
    path
end

end
