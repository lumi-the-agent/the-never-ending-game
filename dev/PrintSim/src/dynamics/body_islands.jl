# Independent bodies take independent Newton steps. With one line search and one step cap for the whole
# BodySolver, a body at rest (its incremental potential cannot fall below Float32 noise, so all twelve halvings
# fail and the step becomes 0) vetoes the step of every other body: three planks dropped on sand, the first one
# settled and the two still falling hung in mid air for the rest of the run. Bodies are grouped into islands
# (joined by body-body contacts, joints and motors; static meshes and fixed bodies join nothing) and each island
# backtracks on its own energy and takes its own step fraction.

"Island map for solvers with one shared step (WorldSolver, CCD): every body is in island 1."
struct OneIsland end
@inline island_of(::OneIsland, body) = Int32(1)
@inline island_of(island, body) = (@inbounds Int32(island[body]))

"The body a contact moves: the first of `a`, `b` that is neither static (0) nor fixed, else 0."
@inline function moving_body(model, a, b)
    @inbounds begin
        a != 0 && model.fixed[a] == 0x00 && return Int32(a)
        b != 0 && model.fixed[b] == 0x00 && return Int32(b)
    end
    return Int32(0)
end
@inline contact_island(::OneIsland, model, a, b) = Int32(1)
@inline function contact_island(island, model, a, b)
    m = moving_body(model, a, b)
    return m == 0 ? Int32(0) : island_of(island, m)
end

function island_init!(island, n::Int32)
    i = KI.get_global_id(Int32).x
    i <= n || return nothing
    @inbounds island[i] = UInt32(i)
    return nothing
end

@inline function island_link!(island, model, a, b)
    (a == 0 || b == 0 || a == b) && return nothing
    @inbounds begin
        (model.fixed[a] != 0x00 || model.fixed[b] != 0x00) && return nothing
        la, lb = island[a], island[b]
        m = min(la, lb)
        Atomix.@atomic :monotonic min(island[a], m)
        Atomix.@atomic :monotonic min(island[b], m)
        # Hook the old labels too, so that pointer jumping carries the merge to the rest of both islands.
        Atomix.@atomic :monotonic min(island[la], m)
        Atomix.@atomic :monotonic min(island[lb], m)
    end
    return nothing
end

function island_contacts!(island, model, C, T)
    i = KI.get_global_id(Int32).x
    i <= length(C.point_owner) || return nothing
    @inbounds for slot in 1:SLOTS
        mesh = T.mesh[slot, i]
        mesh == 0 && continue
        island_link!(island, model, model.mesh_body[C.point_owner[i]], model.mesh_body[mesh])
    end
    return nothing
end

function island_joints!(island, model, joints)
    j = KI.get_global_id(Int32).x
    j <= joints.joints || return nothing
    @inbounds island_link!(island, model, joints.a[j], joints.b[j])
    return nothing
end

function island_motors!(island, model, motors)
    j = KI.get_global_id(Int32).x
    j <= motors.motors || return nothing
    @inbounds island_link!(island, model, motors.rotor[j], motors.housing[j])
    return nothing
end

function island_jump!(island, n::Int32)
    i = KI.get_global_id(Int32).x
    i <= n || return nothing
    @inbounds island[i] = min(island[i], island[island[i]])
    return nothing
end

"Label every body with the smallest body id of its island (exact after bodies - 1 rounds)."
function islands!(target, s)
    nb = s.model.bodies
    nb == 0 && return nothing
    points = length(s.colliders.point_owner)
    launch!(target, island_init!, (s.island, Int32(nb)), nb)
    for _ in 1:(nb - 1)
        launch!(target, island_contacts!, (s.island, s.model, s.colliders, s.contacts), points)
        launch!(target, island_joints!, (s.island, s.model, s.joints), s.joints.joints)
        launch!(target, island_motors!, (s.island, s.model, s.motors), s.motors.motors)
        launch!(target, island_jump!, (s.island, Int32(nb)), nb)
    end
    return nothing
end

"Island of an energy entry of `body_energy_values!` (a body, or a contact slot of a collider point); 0: constant."
@inline function energy_island(index, island, model, C, T)
    @inbounds begin
        index <= model.bodies && return island_of(island, index)
        entry = index - Int32(model.bodies)
        point, slot = (entry - Int32(1)) ÷ Int32(SLOTS) + Int32(1), (entry - Int32(1)) % Int32(SLOTS) + Int32(1)
        mesh = T.mesh[slot, point]
        mesh == 0 && return Int32(0)
        return contact_island(island, model, model.mesh_body[C.point_owner[point]], model.mesh_body[mesh])
    end
end

function island_reset_slot!(sums, slot::Int32, n::Int32)
    k = KI.get_global_id(Int32).x
    k <= n || return nothing
    @inbounds sums[Int32(3) * (k - Int32(1)) + slot] = 0
    return nothing
end

# The line search accepts at 1e-7 of the energy, so the island sums need the precision of a tree: one Float32
# atomic per entry (thousands, in a random order) put noise above that tolerance and rejected every small
# settling step (a plank landed and never tilted onto the sand). Segmented tree in each workgroup: lanes of the
# same island are summed pairwise, only a partial that meets another island's goes out as an atomic.
@inline function island_level!(sums, sv, sk, li, stride, slot)
    @inbounds if li <= stride
        ko = sk[li + stride]
        if ko != 0
            if sk[li] == 0
                sk[li] = ko
                sv[li] = sv[li + stride]
            elseif sk[li] == ko
                sv[li] += sv[li + stride]
            else
                Atomix.@atomic :monotonic sums[Int32(3) * (ko - Int32(1)) + slot] += sv[li + stride]
            end
        end
    end
    return nothing
end

@inline function island_reduce!(sums, k, v, slot)
    li = KI.get_local_id(Int32).x
    sv = KI.localmemory(Float32, Val((256,)))
    sk = KI.localmemory(Int32, Val((256,)))
    @inbounds sv[li] = v
    @inbounds sk[li] = k
    KI.barrier()
    island_level!(sums, sv, sk, li, Int32(128), slot); KI.barrier()
    island_level!(sums, sv, sk, li, Int32(64), slot); KI.barrier()
    island_level!(sums, sv, sk, li, Int32(32), slot); KI.barrier()
    island_level!(sums, sv, sk, li, Int32(16), slot); KI.barrier()
    island_level!(sums, sv, sk, li, Int32(8), slot); KI.barrier()
    island_level!(sums, sv, sk, li, Int32(4), slot); KI.barrier()
    island_level!(sums, sv, sk, li, Int32(2), slot); KI.barrier()
    island_level!(sums, sv, sk, li, Int32(1), slot); KI.barrier()
    @inbounds if li == 1 && sk[1] != 0
        Atomix.@atomic :monotonic sums[Int32(3) * (sk[1] - Int32(1)) + slot] += sv[1]
    end
    return nothing
end

"Launch over cld(count, 256) * 256 lanes: every lane of a group takes part in the tree."
function island_energy_sum!(sums, energy, island, model, C, T, count::Int32, slot::Int32)
    index = KI.get_global_id(Int32).x
    k, v = Int32(0), 0.0f0
    if index <= count
        k = energy_island(index, island, model, C, T)
        k == 0 || (v = @inbounds energy[index][1])
    end
    island_reduce!(sums, k, v, slot)
    return nothing
end

function island_work_sum!(sums, energy, island, n::Int32, slot::Int32)
    i = KI.get_global_id(Int32).x
    k, v = Int32(0), 0.0f0
    if i <= n
        k = island_of(island, (i - Int32(1)) ÷ Int32(4) + Int32(1))
        v = @inbounds energy[i][1]
    end
    island_reduce!(sums, k, v, slot)
    return nothing
end

function island_reset_bound!(bound, n::Int32)
    k = KI.get_global_id(Int32).x
    k <= n || return nothing
    @inbounds bound[k] = reinterpret(UInt32, 1.0f0)
    return nothing
end

"q = base + α_island (trial - base); `trial === q` applies the island step caps in place."
function island_trial_step!(q, base, trial, bound, island, one)
    i = KI.get_global_id(Int32).x
    i <= length(q) || return nothing
    @inbounds begin
        α = reinterpret(Float32, bound[island_of(island, (i - Int32(1)) ÷ Int32(4) + Int32(1))])
        q[i] = moved(base[i], scaled(difference(trial[i], base[i], one[1]), α, one[1]), one[1])
    end
    return nothing
end

const ARMIJO_SLACK = 1.0f-6   # relative energy slack, a few Float32 eps

"Armijo test per island (slot 1: energy at base, 2: at the trial, 3: the work of the base force along the step)."
function island_accept_step!(bound, accepted, sums, island, n::Int32)
    k = KI.get_global_id(Int32).x
    k <= n || return nothing
    @inbounds begin
        island_of(island, k) == k || return nothing
        if accepted[k] == 0
            α = reinterpret(Float32, bound[k])
            o = Int32(3) * (k - Int32(1))
            e1, e2, e3 = sums[o + Int32(1)], sums[o + Int32(2)], sums[o + Int32(3)]
            # s252 (Lumi): the slack was 1e-7 |e1|, under Float32's eps (1.2e-7): an island whose energy is a big
            # barrier sum (a gear pair in mesh) could not show its small real decrease, failed all 12 halvings and
            # was finalized at bound 0 -> no motion -> affine_velocity! deleted its momentum (drum 11.4 -> 0 rad/s).
            limit = e1 - 1.0f-4 * α * max(e3, 0.0f0) + ARMIJO_SLACK * max(abs(e1), 1.0f-20)
            if isfinite(e2) && e2 <= limit
                accepted[k] = 1
            else
                bound[k] = reinterpret(UInt32, α / 2)
            end
        end
    end
    return nothing
end

function island_finalize_step!(bound, accepted, island, n::Int32)
    k = KI.get_global_id(Int32).x
    k <= n || return nothing
    @inbounds island_of(island, k) == k && accepted[k] == 0 && (bound[k] = reinterpret(UInt32, 0.0f0))
    return nothing
end

function island_energy!(target, s, state, dt, slot)
    nb = Int32(max(s.model.bodies, 1))
    count = s.model.bodies + s.contacts.incidence.entries
    launch!(target, body_energy_values!, (s.energy, state, s.inertia, s.anchor, s.model, s.colliders, s.contacts,
        s.load_force, s.load_torque, s.joints, s.joint_rows, s.motors, s.motor_state, s.one, dt, s.roughness), count)
    launch!(target, island_reset_slot!, (s.island_energy, slot, nb), nb)
    launch!(target, island_energy_sum!, (s.island_energy, s.energy, s.island, s.model, s.colliders, s.contacts, Int32(count), slot), cld(count, 256) * 256)
    return nothing
end

"Backtracking on each island's incremental potential; an island whose energy cannot fall keeps its base pose."
function island_line_search!(target, s, state, dt)
    n = 4s.model.bodies
    nb = Int32(max(s.model.bodies, 1))
    points = length(s.colliders.point_owner)
    launch!(target, copy_into!, (s.trial, state.q), n)
    launch!(target, body_energy_work!, (s.energy, s.base_force, s.trial, s.base, Int32(n)), n)
    launch!(target, island_reset_slot!, (s.island_energy, Int32(3), nb), nb)
    launch!(target, island_work_sum!, (s.island_energy, s.energy, s.island, Int32(n), Int32(3)), cld(n, 256) * 256)
    launch!(target, zero!, (s.accepted,), nb)
    launch!(target, island_reset_bound!, (s.step_bound, nb), nb)
    for _ in 1:12
        launch!(target, island_trial_step!, (state.q, s.base, s.trial, s.step_bound, s.island, s.one), n)
        launch!(target, affine_surface!, (s.colliders, state, s.model, s.one), points)
        island_energy!(target, s, state, dt, Int32(2))
        launch!(target, island_accept_step!, (s.step_bound, s.accepted, s.island_energy, s.island, nb), nb)
    end
    launch!(target, island_finalize_step!, (s.step_bound, s.accepted, s.island, nb), nb)
    launch!(target, island_trial_step!, (state.q, s.base, s.trial, s.step_bound, s.island, s.one), n)
    return nothing
end

# BodySolver had no CCD filter, while contact_step_bound leaves closing contacts uncapped "because the CCD filter
# keeps every trial collision free". A body corner still outside the contact band (gap >= RANGE σ) could pass
# through a static triangle in one trial step: on the next contact search its gap was negative, the barrier Inf,
# the island's energy Inf at every base, and no step was ever accepted again (s183: a plank landing on sand froze in
# mid tilt, its island-mates froze with it, a fast plank dove 22 cm into the sand). This caps each island's step so
# a body point that would reach a static triangle stops inside the band (gap ≈ RANGE σ / 2) instead; the next
# Newton iteration then holds it with the barrier. Static and fixed targets only: body-body and edge-edge tunnelling
# are not covered (WorldSolver's swept CCD covers them, but with one bound for all bodies).
function body_ccd_bound!(bound, q, base, model, C, one, σ::Float32, island)
    i = KI.get_global_id(Int32).x
    i <= length(C.point_owner) || return nothing
    @inbounds begin
        own = C.point_owner[i]
        body = model.mesh_body[own]
        model.dynamic_mesh[own] == 0x02 && return nothing
        if body == 0 || model.fixed[body] != 0x00
            # A static point (a sand vertex) that a moving body's face would sweep over: a plank's flat bottom has
            # corners only at its ends, and the sand's 4 cm grid pokes through it between them.
            p0 = C.points[i]
            band = RANGE * σ
            for mesh in Int32(1):Int32(C.meshes)
                other = model.mesh_body[mesh]
                (mesh == own || C.excluded[own, mesh] != 0 || model.dynamic_mesh[mesh] == 0x02) && continue
                (other != 0 && other != body && model.fixed[other] == 0x00) || continue
                cap = body_pair_ccd(q, base, model, C, one, mesh, other, p0, p0, 0.0f0, band, 0.5f0 * band)
                cap < 1.0f0 && (Atomix.@atomic :monotonic min(bound[island_of(island, other)], reinterpret(UInt32, max(cap, 0.0f0))))
            end
            return nothing
        end
        u = model.coordinates[i]
        p0 = C.points[i]
        p1 = affine_point(q, body, u, one[1])
        travel = norm(approximate(p1) - approximate(p0))
        band = RANGE * σ
        # A point that hardly moves can still be swept by another moving body (s195: a cart's deck edge stood still
        # while a tipping jar's base swung down through it; the early return skipped that pair, 23 edge vertices
        # ended inside the base, the barrier went Inf and the island froze). Only static targets need own travel.
        still = travel <= 0.25f0 * band
        target = 0.5f0 * band
        cap = 1.0f0
        for mesh in Int32(1):Int32(C.meshes)
            other = model.mesh_body[mesh]
            (mesh == own || C.excluded[own, mesh] != 0 || model.dynamic_mesh[mesh] == 0x02) && continue
            other == body && continue
            if other != 0 && model.fixed[other] == 0x00
                # The sweeping body may be in another island: cap its step too, not only this point's body's.
                pc = body_pair_ccd(q, base, model, C, one, mesh, other, p0, p1, travel, band, target)
                pc < 1.0f0 && (Atomix.@atomic :monotonic min(bound[island_of(island, other)], reinterpret(UInt32, max(pc, 0.0f0))))
                cap = min(cap, pc)
                continue
            end
            still && continue
            box_distance2(approximate(p1), C.lo[C.root[mesh]], C.hi[C.root[mesh]]) > (travel + band)^2 && continue
            t1, _, t2, _ = near_triangles(C, mesh, p1, travel + band)
            for candidate in Int32(1):Int32(2)
                t = ifelse(candidate == 1, t1, t2)
                t == 0 && continue
                g0, _, _ = body_gap(C, t, p0, one[1])
                g0 >= band || continue          # already in the band: the barrier holds it
                g1, _, _ = body_gap(C, t, p1, one[1])
                g1 < target || continue
                α = (g0 - target) / (g0 - g1)
                # The signed distance along the segment is not linear near edges: back off until it really is clear.
                for _ in 1:10
                    pα = lerp_position(p0, p1, α, one[1])
                    g, _, _ = body_gap(C, t, pα, one[1])
                    g >= 0.25f0 * target && break
                    α *= 0.5f0
                end
                cap = min(cap, α)
            end
        end
        cap < 1.0f0 && (Atomix.@atomic :monotonic min(bound[island_of(island, body)], reinterpret(UInt32, max(cap, 0.0f0))))
    end
    return nothing
end

"Step fraction at which point p0 -> p1 of one body comes within `target` of a triangle of the moving body `other`
(both affine, so the point and the triangle's corners move linearly in the fraction). It caps the island of the
point's body. The other body's island is capped when its own points are checked against this body's triangles
(closed meshes), and by the min of the two when they share an island."
@inline lerp_position(x0, x1, α, one) = moved(x0, scaled(difference(x1, x0, one), α, one), one)

@inline function body_pair_ccd(q, base, model, C, one, mesh, other, p0, p1, travel, band, target)
    @inbounds begin
        o = Int32(4) * (other - Int32(1))
        reach = travel + band
        for column in Int32(1):Int32(4)
            reach += norm(approximate(q[o + column]) - approximate(base[o + column]))
        end
        box_distance2(approximate(p0), C.lo[C.root[mesh]], C.hi[C.root[mesh]]) > reach^2 && return 1.0f0
        t1, _, t2, _ = near_triangles(C, mesh, p0, reach)
        cap = 1.0f0
        for candidate in Int32(1):Int32(2)
            t = ifelse(candidate == 1, t1, t2)
            t == 0 && continue
            f = C.faces[t]
            a0, b0, c0 = C.points[f[1]], C.points[f[2]], C.points[f[3]]
            a1 = affine_point(q, other, model.coordinates[f[1]], one[1])
            b1 = affine_point(q, other, model.coordinates[f[2]], one[1])
            c1 = affine_point(q, other, model.coordinates[f[3]], one[1])
            g0, _, _ = triangle_gap(p0, a0, b0, c0, 0.0f0, 1.0f0, one[1])
            g0 >= band || continue
            g1, _, _ = triangle_gap(p1, a1, b1, c1, 0.0f0, 1.0f0, one[1])
            g1 < target || continue
            α = (g0 - target) / (g0 - g1)
            for _ in 1:10
                g, _, _ = triangle_gap(lerp_position(p0, p1, α, one[1]), lerp_position(a0, a1, α, one[1]),
                    lerp_position(b0, b1, α, one[1]), lerp_position(c0, c1, α, one[1]), 0.0f0, 1.0f0, one[1])
                g >= 0.25f0 * target && break
                α *= 0.5f0
            end
            cap = min(cap, α)
        end
        return cap
    end
end
