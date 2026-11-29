# A moving-coil (d'Arsonval) voltmeter for the cart's dash, s212.
# The needle sits on a coil in a magnet's gap: torque N·B·A·i against a hair spring κθ, damped by the
# eddy currents in its aluminium former (B·A)²/R_former and by the coil's own back-EMF through the
# series resistor. Nothing is lerped: the needle has inertia, overshoots if under-damped, and reads what
# the cell (JarBreath.step!) gives through the circuit.
module Meter

Base.@kwdef struct Par
    N::Float64 = 100          # turns on the coil
    B::Float64 = 0.2          # T in the gap (a lodestone-grade magnet would be ~0.05)
    A::Float64 = 1.0e-4       # m2 coil area (1 cm2)
    zero::Float64 = 0.0       # V of a bucking cell in opposition: the dial starts here (suppressed zero)
    full::Float64 = 2.5       # V of span above `zero` at full scale
    sweep::Float64 = pi / 2   # rad from zero to full scale
    J::Float64 = 1.0e-8       # kg m2: coil, former and needle
    R_former::Float64 = 2.0e-3 # ohm, the aluminium former as one shorted turn
end

"Series resistance (coil + multiplier) that gives 1 mA at full scale."
R_total(p::Par) = p.full / 1.0e-3
"Hair spring stiffness (N m/rad) that puts 1 mA at full sweep."
kappa(p::Par) = p.N * p.B * p.A * 1.0e-3 / p.sweep

mutable struct State
    θ::Float64
    ω::Float64
end
State() = State(0.0, 0.0)

"""
    step!(p, st, V, dt) -> θ

The needle under the cell voltage `V` for `dt` s (substeps under its own period). The coil current is
(V - back-EMF)/R; the former's eddy torque is -(B·A)²ω/R_former.
"""
function step!(p::Par, st::State, V, dt)
    k = p.N * p.B * p.A; κ = kappa(p); R = R_total(p)
    ω0 = sqrt(κ / p.J)
    n = max(1, ceil(Int, dt * ω0 / 0.05)); h = dt / n
    for _ in 1:n
        i = (V - p.zero - k * st.ω) / R
        τ = k * i - κ * st.θ - (p.B * p.A)^2 / p.R_former * st.ω
        st.ω += h * τ / p.J                    # semi-implicit Euler: stable for the spring
        st.θ += h * st.ω
        st.θ = clamp(st.θ, -0.05, p.sweep + 0.05)   # the stop pins
    end
    st.θ
end

"Damping ratio of the needle (1 = critical)."
function zeta(p::Par)
    k = p.N * p.B * p.A
    b = (p.B * p.A)^2 / p.R_former + k^2 / R_total(p)
    b / (2 * sqrt(kappa(p) * p.J))
end

"Reading in volts from the needle angle."
reading(p::Par, θ) = p.zero + θ / p.sweep * p.full

end
