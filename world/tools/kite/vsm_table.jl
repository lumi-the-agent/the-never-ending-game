# s247: aerodynamic table of the island's kite from VortexStepMethod.jl (OpenSourceAWE): the TU Delft V3 LEI kite
# with its CFD section polars, solved over angle of attack and sideslip. Coefficients are non-dimensional, so the
# island's small kite (same shape, scaled) uses them with its own area. Writes physics/data/kite_vsm.jls.
using VortexStepMethod, Serialization

function vsm_kite_table(; alphas = -6:1:24, betas = -12:3:12, va = 12.0,
                    out = joinpath(@__DIR__, "..", "..", "physics", "data", "kite_vsm.jls"))
    pd = pkgdir(VortexStepMethod)
    s = VSMSettings(joinpath(pd, "data", "TUDELFT_V3_KITE", "vsm_settings.yaml"); data_prefix = false)
    s.wings[1].geometry_file = joinpath(pd, s.wings[1].geometry_file)
    w = Wing(s); refine!(w); b = BodyAerodynamics([w]); VortexStepMethod.reinit!(b)
    sv = Solver(s); sv.reference_point .= [0.422646, 0.0, 9.3667]
    na, nb = length(alphas), length(betas)
    CL = zeros(na, nb); CD = zeros(na, nb); CS = zeros(na, nb)
    for (j, β) in enumerate(betas), (i, α) in enumerate(alphas)
        set_va!(b, va .* [cosd(α) * cosd(β), sind(β), sind(α) * cosd(β)])
        r = VortexStepMethod.solve(sv, b)
        CL[i, j] = r["cl"]; CD[i, j] = r["cd"]; CS[i, j] = r["cs"]
    end
    mkpath(dirname(out))
    t = (; alphas = collect(Float64, alphas), betas = collect(Float64, betas), CL, CD, CS,
         area = 19.75, span = 8.3, source = "VortexStepMethod $(pkgversion(VortexStepMethod)), TUDELFT_V3_KITE, CFD polars")
    serialize(out, t)
    return t
end
