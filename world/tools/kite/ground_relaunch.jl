include("/sim/Programmieren/SimGame/world/physics/kite.jl")
tab = kite_table(); P = KiteParams()
wind(z) = KV3(6.0 * clamp(log(max(z,0.05)/0.03)/log(10/0.03),0,1.3), 0, 0)
for (lab, steer) in (("no steer", 0.0), ("steer hard", 1.0))
    s = kite_start(20.0; elev = 0.0); s.p = KV3(20cosd(70), 20sind(70), 0.3)
    zmax = 0.0
    for i in 1:Int(20/0.002)
        kite_step!(s, P, tab, wind, 0.002; steer = steer, power = 1.0, brake = true)
        zmax = max(zmax, s.p[3])
    end
    println(lab, ": p=", round.(s.p, digits=2), " zmax=", round(zmax,digits=2), " T=", round(s.T,digits=1))
end
