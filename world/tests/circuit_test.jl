# physics/circuit.jl: any wiring of cells, cords and a motor solves by Kirchhoff + each branch's own law (s189).
using Test
isdefined(Main, :Circuit) || include(joinpath(@__DIR__, "..", "physics", "circuit.jl"))
const C = Main.Circuit
cell(a, b) = C.Cell(a, b, 2.05, 0.15, 0.12, 0.02)      # a formed lead jar: + post at a
load(a, b) = C.Resistor(a, b, 2.0)

@testset "circuit wirings" begin
    _, I1 = C.solve(2, C.Branch[cell(2, 1), load(2, 1)])
    # the load's current satisfies E = I (R_load + R_acid) + eta(I)
    @test 2.05 ≈ I1[2] * 2.15 + 0.12 * asinh(I1[2] / 0.04) / log(10) atol = 1e-8
    _, Is = C.solve(3, C.Branch[cell(3, 2), cell(2, 1), load(3, 1)])
    @test 1.7I1[2] < Is[3] < 2I1[2]                       # series: nearly twice the current through the same load
    _, Ip = C.solve(2, C.Branch[cell(2, 1), cell(2, 1), load(2, 1)])
    @test Ip[1] ≈ Ip[2] && Ip[3] > I1[2]                  # parallel: shared, a little more than one jar
    _, Ir = C.solve(3, C.Branch[cell(2, 3), cell(2, 1), load(3, 1)])
    @test all(abs.(Ir) .< 1e-9)                           # two in series, one backwards: they cancel
    _, Ib = C.solve(2, C.Branch[cell(2, 1), cell(1, 2), load(2, 1)])
    @test Ib[1] < -10 && Ib[2] < -10 && abs(Ib[3]) < 1e-9 # parallel, one backwards: a short loop, the load dead
    V3, I3 = C.solve(4, C.Branch[cell(2, 1), cell(2, 3), cell(4, 3), load(4, 1)])
    @test I3[2] > 0 && V3[2] - V3[3] > 2.05               # the reversed middle jar is CHARGED backwards (fizzes)
    m = C.Motor(3, 1, 0.0105, 0.9, 0.0)
    _, Im0 = C.solve(3, C.Branch[cell(3, 2), cell(2, 1), m]); m.ω = 150.0
    _, Im1 = C.solve(3, C.Branch[cell(3, 2), cell(2, 1), m])
    @test Im0[3] > Im1[3] > 0                             # back-EMF: a spinning motor draws less
end
