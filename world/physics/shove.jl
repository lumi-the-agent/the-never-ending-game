# s197, idea 'Shove it out of its own rut' (project shove): the jar cart runs off the end of its planks into dry sand,
# digs in and stalls; a pusher behind it shoves only as hard as its own hooves can grip the sand.
# A planar vehicle (step 1 of the project; the PrintSim body is 0.12 s a 1 ms step, too slow to play live):
#   - cart: x, v along the track; heave and pitch follow quasi-statically from the four rims' heights.
#   - each rim reads what is under it: a plank (rolling on oak, crr 0.004, no slip) or dry sand (WheelSand: Bekker
#     sinkage under its load, Wong-Reece shear over the contact arc -> drawbar pull DP and soil torque T at its slip).
#     Front rims are towed (zero axle torque: WheelSand.towed). Rear rims are driven by the drum on its belt
#     (cartdrive.jl Drive: commutated drum, leather belt that slips, three Plante jars).
#   - every rim presses its rut into a 1 cm height profile of its wheel line (deepest pass stays; multi-pass
#     compaction of the second rim in the first rim's rut: NOT yet, each pass is as on fresh sand).
#   - pusher: mass m on two hooves (a x b plates) in the same sand: WheelSand.foot gives what the sheared sand holds
#     (Janosi-Hanamoto shear + the Rankine ridge heaped behind the hoof); past Fmax the hooves slide and dig a scuff.
#     On a plank under its hooves the grip is Coulomb mu_hoof W instead.
# The rear-in-sand rim is solved per step from tables of WheelSand.wheel(W, i) over the slip i (the same physics,
# tabulated once: W is fixed by the quasi-static load).
isdefined(Main, :Drive) || include(joinpath(@__DIR__, "cartdrive.jl"))

const SH_M = 23.1                     # the jar cart with its three jars (Downhill.roll, s196)
const SH_G = 9.81
const SH_CRR_PLANK = 0.004            # oak rim on oak plank

"Rim heights over the sand (0 = sand surface): plank tops at 0.02."
on_plank(x, planks) = any(p -> p[1] <= x <= p[2], planks)

function slip_table(s, W; r = CB_R, b = CB_BW, n = 81)
    is = range(-0.6, 0.95; length = n)
    ws = [WheelSand.wheel(s, W, r, b, i) for i in is]
    (; is = collect(is), DP = [w.DP for w in ws], T = [w.T for w in ws], z = [w.z for w in ws])
end
interp(xs, ys, x) = (k = clamp(searchsortedlast(xs, x), 1, length(xs) - 1); t = clamp((x - xs[k]) / (xs[k+1] - xs[k]), 0.0, 1.0); ys[k] + t * (ys[k+1] - ys[k]))

"""
    shove(; planks, seconds, dt, gear, drain, push, m_push, hoof, mu_hoof, plank_under) -> (; log, rut)

`push(t, state)` is the force the pusher TRIES to give (N); it gets what its hooves hold.
`plank_under(t)`: whether a plank lies under the pusher's hooves.
"""
function shove(; planks = [(-0.6, 1.0)], seconds = 12.0, dt = 1e-3, gear = 10.0, drain = 0.0, x0 = 0.0,
               push = (t, st) -> 0.0, m_push = 30.0, hoof = (0.06, 0.06), mu_hoof = 0.5, plank_under = t -> false,
               soil = WheelSand.SOILS[:dry_sand], every = 1 / 30)
    W = SH_M * SH_G / 4
    front = WheelSand.towed(soil, W, CB_R, CB_BW)
    rear = slip_table(soil, W)
    D = Drive(; gear, drain)
    Jw = CB_MWHEEL * CB_R^2 / 2
    x, v, ωr, φf, φr = x0, 0.0, 0.0, 0.0, 0.0
    rut = Dict(:x => collect(-1.0:0.01:6.0)); rut[:z] = zeros(length(rut[:x]))
    press!(xw, z) = (k = clamp(round(Int, (xw + 1.0) / 0.01) + 1, 1, length(rut[:x])); rut[:z][k] = max(rut[:z][k], z))
    log = NamedTuple[]; t = 0.0; next = 0.0; scuff = 0.0
    Wp = m_push * SH_G / 2
    hoofmax_sand = 2 * WheelSand.foot(soil, Wp, hoof..., Inf).Fmax
    while t < seconds - 1e-9
        xf, xr = x + CB_BASE / 2, x - CB_BASE / 2
        pf, pr = on_plank(xf, planks), on_plank(xr, planks)
        # the drum: the belt's pull at the axle for the axle's speed (one step of cartdrive's coupling)
        st = D.st; belt = D.belt; st.on = D.on; st.E = D.V
        nsub = 5; h = dt / nsub; Fs = 0.0; Is = 0.0
        for _ in 1:nsub
            rate = belt.r_p * st.ω / belt.gear - belt.r_a * ωr
            F = belt.k * belt.δ + belt.c * rate
            if abs(F) > D.Fmax
                F = sign(F) * D.Fmax; belt.δ = F / belt.k; belt.slipping = true
            else
                belt.slipping = false; belt.δ += rate * h
            end
            Downhill.Motor.step!(st, D.b, h; τload = F * belt.r_p / (belt.gear * (F > 0 ? belt.eta : 1 / belt.eta)))
            Fs += F; Is += st.on ? st.I : 0.0
        end
        Fb = Fs / nsub; I = Is / nsub
        D.V, _, _ = Downhill.jar_step!(D.js, I, dt)
        τ = Fb * belt.r_a                                     # on the rear axle (both rims)
        # the pusher: what its hooves hold
        want = push(t, (; x, v))
        under = plank_under(t)
        hold = under ? 2 * mu_hoof * Wp : hoofmax_sand
        Fp = min(want, hold); sliding = want > hold + 1e-9
        sliding && !under && (scuff += abs(want - hold) * dt / 200)   # how far the hooves dig back (cm-scale tally)
        # front rims: towed
        Rf = pf ? 2 * SH_CRR_PLANK * W : 2 * front.resistance
        zf = pf ? -0.02 : front.z
        if pr
            # rear on plank: rolls without slip, the axle and the cart move together
            Rr = 2 * SH_CRR_PLANK * W
            Meff = SH_M + 4 * Jw / CB_R^2
            a = (τ / CB_R - Rr - sign(v) * Rf + Fp) / Meff
            # a cart at rest on a plank does not roll back against its own resistance
            (v == 0 && abs(τ / CB_R + Fp) <= Rr + Rf) && (a = 0.0)
            v += a * dt; v < 0 && (v = 0.0); ωr = v / CB_R; zr = -0.02; ir = 0.0
        else
            # rear in sand: slip from the axle's and the cart's own speeds
            ur = ωr * CB_R
            ir = abs(ur) < 1e-6 && abs(v) < 1e-6 ? 0.0 : clamp((ur - v) / max(abs(ur), abs(v), 1e-3), -0.6, 0.95)
            DPr = 2 * interp(rear.is, rear.DP, ir); Tr = 2 * interp(rear.is, rear.T, ir)
            zr = interp(rear.is, rear.z, ir)
            # the soil's torque opposes the turning; the drum drives it (2 rims on one axle)
            αr = (τ - Tr * (ωr == 0 && τ <= Tr ? 0.0 : 1.0)) / (2Jw)
            ωr = max(ωr + αr * dt, 0.0)
            Fx = DPr - (v > 1e-4 || DPr + Fp > Rf ? Rf : 0.0) + Fp
            v = max(v + Fx / SH_M * dt, 0.0)
        end
        x += v * dt; φr += ωr * dt; φf += v / CB_R * dt
        pf || press!(xf, zf); pr || press!(xr, zr)
        if t >= next - 1e-9
            hf, hr = CB_R - zf, CB_R - zr                           # axle heights over the sand
            push!(log, (; t, x, v, ωr, φf, φr, hf, hr, pitch = atan(hr - hf, CB_BASE), I, V = D.V, Fb, slip = belt.slipping,
                        ir, Fp, want, hold, sliding, under, scuff, held = held_mAh(D), pf, pr))
            next += every
        end
        t += dt
    end
    (; log, rut, front, hoofmax_sand, plank_hold = 2 * mu_hoof * Wp)
end

Ry(θ) = [cos(θ) 0 sin(θ); 0 1 0; -sin(θ) 0 cos(θ)]

"""
    shove_poses(R; planks) -> (; poses, planks, log)

The planar run as movies/cartbody_still.jl reads a PrintSim run: body 1 the frame, 2-5 the wheels FL FR RL RR, 6-8 the
jars riding the frame; pose 1 is the solve's rest pose (axle middle 0.065 over the sand) so every body is drawn
relative to it.
"""
function shove_poses(R; planks = [(-0.6, 1.0)])
    C0 = [0.0, 0.0, 0.065]
    hub(b) = [(b <= 3 ? 1 : -1) * CB_BASE / 2, (iseven(b) ? 1 : -1) * CB_TRACK / 2, 0.0]
    poses = [[(-1.0, C0 .+ (b in 2:5 ? hub(b) : zeros(3)), Matrix(1.0LinearAlgebra.I, 3, 3))] for b in 1:8]
    for l in R.log
        A = Ry(l.pitch); c = [l.x, 0.0, (l.hf + l.hr) / 2]
        for b in (1, 6, 7, 8); push!(poses[b], (l.t, copy(c), A)); end
        for b in 2:5
            push!(poses[b], (l.t, c + A * hub(b), A * Ry(b <= 3 ? l.φf : l.φr)))
        end
    end
    (; poses, planks = [(p[1], p[2], y, 0.0, 0.0) for p in planks for y in (-CB_TRACK / 2, CB_TRACK / 2)], log = R.log)
end
