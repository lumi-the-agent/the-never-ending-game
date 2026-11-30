# s223: a wind chime on the plank road's edge, the island's first thing that rings by itself. Five copper tubes hang
# from an oak bar; the island's own wind (WIND[:ms], the gust field the grass and the mill use) pushes each tube and
# the clapper's sail by drag (1/2 rho_air Cd D L U^2, Cd 1.2 for a cylinder), gravity pulls them back (physical
# pendulums about their hooks), air and the hooks damp them. The clapper hits a tube only where the two really touch
# (distance between the clapper disc and the tube at the disc's height), bounces off with restitution 0.4, and the
# tube rings at its own lowest free-free bending mode: f = 4.730^2 / (2 pi L^2) sqrt(E I / (rho A)), copper
# E 117 GPa, rho 8960 kg/m3, 16 x 1 mm tube. Nobody picks when it rings: a gust does, or nothing.
using GeometryBasics, Makie, LinearAlgebra
isdefined(Main, :CHIME) || Core.eval(Main, :(const CHIME = Dict{Symbol,Any}()))
const NG = NeverendingGame
const CH = Main.CHIME

const CH_AT = (7.2f0, -16.55f0)              # beside the plank stack, east of it
const CH_BAR = 1.35f0                        # crossbar height above the ground
const CH_LEN = [0.42, 0.38, 0.345, 0.315, 0.28]   # tube lengths (m)
const CH_R = 0.075                           # tubes on a circle round the clapper
const CH_DO = 0.016; const CH_DI = 0.014
const CH_E = 117e9; const CH_RHO = 8960.0; const CH_AIR = 1.2; const CH_CD = 1.2; const CH_G = 9.81
const CH_CL_L = 0.30                         # clapper string: disc 0.30 m below the bar
const CH_CL_R = 0.035; const CH_CL_M = 0.05  # oak disc, radius 3.5 cm, 50 g
const CH_SAIL = (0.10, 0.14); const CH_SAIL_L = 0.55   # the sail below it catches the wind

"Lowest free-free bending frequency of a copper tube of length L (Hz)."
function ch_freq(L)
    I = pi / 64 * (CH_DO^4 - CH_DI^4); A = pi / 4 * (CH_DO^2 - CH_DI^2)
    4.730^2 / (2pi * L^2) * sqrt(CH_E * I / (CH_RHO * A))
end
ch_note(f) = (n = round(Int, 12 * log2(f / 440)) + 57;
              string(("C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B")[mod(n, 12) + 1], div(n, 12)))

struct Chime <: System end

# The tube's sound in every open page: its first three free-free bending modes, frequency ratios (beta_n/beta_1)^2 =
# 1, 2.757, 5.404 (beta = 4.730, 7.853, 10.996), each a decaying sine; higher modes die faster (decay ~ 1/f).
# Loudness from the strike speed and the camera's distance to the chime. Pages: voice.jl's open Bonito sessions.
const CH_RATIOS = (1.0, 2.757, 5.404); const CH_AMPS = (1.0, 0.45, 0.2)
function ch_sound!(game, f, vn)
    isdefined(Main, :VOICE) || return
    ss = filter(s -> isopen(s), get(Main.VOICE, :sessions, Any[]))
    isempty(ss) && return
    d = norm(Vec3f(game.rig.eye) - Vec3f(CH[:c0]))
    vol = Float32(clamp(vn / 0.3, 0.05, 1.0) * 0.35 / (1 + (d / 3)^2))
    vol < 0.005 && return
    fs = [Float32(f * r) for r in CH_RATIOS]
    for s in ss
        NG.Bonito.evaljs(s, NG.Bonito.js"""
            const C = window.lumiChimeCtx || (window.lumiChimeCtx = new (window.AudioContext || window.webkitAudioContext)());
            const t0 = C.currentTime, fs = $(fs), amps = $(collect(CH_AMPS)), vol = $(vol);
            fs.forEach((f, i) => {
                const o = C.createOscillator(), g = C.createGain();
                o.frequency.value = f; o.type = 'sine';
                const tau = 2.5 * 400 / f;                // s: high partials ring shorter
                g.gain.setValueAtTime(0.0001, t0);
                g.gain.exponentialRampToValueAtTime(vol * amps[i], t0 + 0.004);
                g.gain.exponentialRampToValueAtTime(0.0001, t0 + 0.004 + 5 * tau);
                o.connect(g).connect(C.destination); o.start(t0); o.stop(t0 + 0.01 + 5 * tau);
            });
        """)
    end
end

function ch_build!(game)
    sc = game.stage.scene; w = game.world
    for p in copy(sc.plots)
        haskey(p.attributes, :name) && startswith(string(p.attributes[:name][]), "chime_") && delete!(sc, p)
    end
    g = NG.ground(w.island, CH_AT)[3]
    x0, y0 = CH_AT
    oak = NG.Hikari.Principled(base_color = (0.42, 0.28, 0.16), roughness = 0.75)
    cu = NG.Hikari.Conductor(ior = (0.27f0, 0.68f0, 1.22f0), extinction = (3.6f0, 2.6f0, 2.3f0), roughness = 0.18f0)
    wood(r, nm) = mesh!(sc, GeometryBasics.normal_mesh(r); color = RGBf(0.42, 0.28, 0.16), material = oak, name = nm)
    # two posts and the bar, the tubes hang from the bar's middle
    wood(Rect3f(Vec3f(x0 - 0.33f0, y0 - 0.025f0, g - 0.05f0), Vec3f(0.05f0, 0.05f0, CH_BAR + 0.1f0)), :chime_post1)
    wood(Rect3f(Vec3f(x0 + 0.28f0, y0 - 0.025f0, g - 0.05f0), Vec3f(0.05f0, 0.05f0, CH_BAR + 0.1f0)), :chime_post2)
    wood(Rect3f(Vec3f(x0 - 0.36f0, y0 - 0.03f0, g + CH_BAR), Vec3f(0.72f0, 0.06f0, 0.05f0)), :chime_bar)
    # the ring the tubes hang from, under the bar
    mesh!(sc, GeometryBasics.normal_mesh(Cylinder(Point3f(x0, y0, g + CH_BAR - 0.015f0), Point3f(x0, y0, g + CH_BAR), Float32(CH_R + 0.02)));
          color = RGBf(0.42, 0.28, 0.16), material = oak, name = :chime_ring)
    tubes = Any[]; piv = Point3f[]
    for (k, L) in enumerate(CH_LEN)
        a = 2pi * (k - 1) / length(CH_LEN)
        p0 = Point3f(x0 + CH_R * cos(a), y0 + CH_R * sin(a), g + CH_BAR - 0.02f0)
        m = mesh!(sc, GeometryBasics.normal_mesh(Cylinder(Point3f(0, 0, -0.03f0), Point3f(0, 0, -0.03f0 - Float32(L)), Float32(CH_DO / 2)));
                  color = RGBf(0.85, 0.48, 0.28), material = cu, name = Symbol("chime_tube", k))
        Makie.translate!(m, Vec3f(p0...)); push!(tubes, m); push!(piv, p0)
    end
    cl = mesh!(sc, GeometryBasics.normal_mesh(Cylinder(Point3f(0, 0, -Float32(CH_CL_L)), Point3f(0, 0, -Float32(CH_CL_L) - 0.012f0), Float32(CH_CL_R)));
               color = RGBf(0.50, 0.34, 0.20), material = oak, name = :chime_clapper)
    sail = mesh!(sc, GeometryBasics.normal_mesh(Rect3f(Vec3f(-CH_SAIL[1] / 2, -0.002, -CH_SAIL_L - CH_SAIL[2]), Vec3f(CH_SAIL[1], 0.004, CH_SAIL[2])));
                 color = RGBf(0.50, 0.34, 0.20), material = oak, name = :chime_sail)
    cord = mesh!(sc, GeometryBasics.normal_mesh(Cylinder(Point3f(0, 0, 0), Point3f(0, 0, -Float32(CH_SAIL_L)), 0.0015f0));
                 color = RGBf(0.75, 0.70, 0.58), name = :chime_cord)
    c0 = Point3f(x0, y0, g + CH_BAR - 0.02f0)
    for p in (cl, sail, cord); Makie.translate!(p, Vec3f(c0...)); end
    CH[:tubes] = tubes; CH[:piv] = piv; CH[:c0] = c0; CH[:clap] = (cl, sail, cord)
    n = length(CH_LEN)
    CH[:φ] = zeros(n, 2); CH[:ω] = zeros(n, 2); CH[:φc] = zeros(2); CH[:ωc] = zeros(2)
    CH[:freq] = ch_freq.(CH_LEN); CH[:last] = fill(-Inf, n); CH[:rings] = 0
    CH[:scene] = sc
end

"Pendulum step: (φ, ω) per axis under gravity torque, wind torque and damping."
function ch_swing!(φ, ω, Ip, mgl, τw, ζ, h)
    for a in 1:2
        α = (-mgl * sin(φ[a]) + τw[a] * cos(φ[a])) / Ip - ζ * ω[a]
        ω[a] += α * h; φ[a] += ω[a] * h
    end
end

swing_rot(φ) = Makie.qrotation(Vec3f(1, 0, 0), Float32(φ[2])) * Makie.qrotation(Vec3f(0, 1, 0), Float32(-φ[1]))

function NG.step!(::Chime, game, dt)
    game.stage === nothing && return
    (get(CH, :scene, nothing) === game.stage.scene) || ch_build!(game)
    w = game.world
    isdefined(Main, :WIND) && haskey(Main.WIND, :ms) || return
    c0 = CH[:c0]
    U, θ = Base.invokelatest(Main.WIND[:ms], w.t, Float64(c0[3]); x = Float64(c0[1]), y = Float64(c0[2]))
    u = (U * cos(θ), U * sin(θ))
    q(v) = 0.5 * CH_AIR * v * abs(v)                       # dynamic pressure with its sign
    n = length(CH_LEN); φ = CH[:φ]; ω = CH[:ω]; φc = CH[:φc]; ωc = CH[:ωc]
    Ic = CH_CL_M * CH_CL_L^2 + 0.03 * CH_SAIL_L^2           # disc + a 30 g sail (point masses)
    mglc = CH_G * (CH_CL_M * CH_CL_L + 0.03 * CH_SAIL_L)
    Asail = CH_SAIL[1] * CH_SAIL[2]
    nsub = max(1, ceil(Int, dt / 0.002)); h = dt / nsub
    for _ in 1:nsub
        for k in 1:n
            L = CH_LEN[k]; m = CH_RHO * pi / 4 * (CH_DO^2 - CH_DI^2) * L
            τ = (CH_CD * CH_DO * L * q(u[1]) * L / 2, CH_CD * CH_DO * L * q(u[2]) * L / 2)
            φk = view(φ, k, :); ωk = view(ω, k, :)
            ch_swing!(φk, ωk, m * L^2 / 3, m * CH_G * L / 2, τ, 0.6, h)
        end
        τc = (1.17 * Asail * q(u[1]) * CH_SAIL_L, 1.17 * Asail * q(u[2]) * CH_SAIL_L)   # flat plate Cd 1.17
        ch_swing!(φc, ωc, Ic, mglc, τc, 0.8, h)
        # contact: the clapper disc against each tube at the disc's depth
        pc = CH_CL_L .* (sin(φc[1]), sin(φc[2]))
        for k in 1:n
            a = 2pi * (k - 1) / n; L = CH_LEN[k]
            d = min(CH_CL_L - 0.03, L)                       # depth on the tube level with the disc
            pt = (CH_R * cos(a) + d * sin(φ[k, 1]), CH_R * sin(a) + d * sin(φ[k, 2]))
            r = (pt[1] - pc[1], pt[2] - pc[2]); dist = hypot(r...)
            if dist < CH_CL_R + CH_DO / 2
                nrm = r ./ dist
                vc = CH_CL_L .* (ωc[1] * cos(φc[1]), ωc[2] * cos(φc[2]))
                vt = d .* (ω[k, 1] * cos(φ[k, 1]), ω[k, 2] * cos(φ[k, 2]))
                vn = (vc[1] - vt[1]) * nrm[1] + (vc[2] - vt[2]) * nrm[2]   # closing speed
                if vn > 0
                    mt = CH_RHO * pi / 4 * (CH_DO^2 - CH_DI^2) * L
                    mc_eff = Ic / CH_CL_L^2; mt_eff = mt * L^2 / 3 / d^2
                    J = (1 + 0.4) * vn / (1 / mc_eff + 1 / mt_eff)          # impulse along the normal
                    for a2 in 1:2
                        ωc[a2] -= J / mc_eff * nrm[a2] / CH_CL_L
                        ω[k, a2] += J / mt_eff * nrm[a2] / d
                    end
                    if vn > 0.03 && w.t - CH[:last][k] > 0.15
                        CH[:last][k] = w.t; CH[:rings] += 1
                        NG.emit!(w, :chime_rang; tube = k, hz = round(Int, CH[:freq][k]), note = ch_note(CH[:freq][k]),
                                 speed = round(vn; digits = 2))
                        ch_sound!(game, CH[:freq][k], vn)
                    end
                end
            end
        end
    end
    for k in 1:n
        m = CH[:tubes][k]
        Makie.rotate!(m, swing_rot(φ[k, :])); Makie.translate!(m, Vec3f(CH[:piv][k]...))
    end
    for p in CH[:clap]
        Makie.rotate!(p, swing_rot(φc))
    end
    CH[:U] = U
    return nothing
end

register!(Chime())
