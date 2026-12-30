-- Continuous 3D free-look silhouette. Preserve hinge axes and outline,
-- collapse thin plates to two-sided faces and remove their internal ribs.
local M=AC6Mesh
M.orbitMesh(function(bind,v,tri,q,loft)
    bind("Hull")
    loft(6,{
        {-6.44,-.08,.7,.82,.75},
        {-2.2,0,.94,1.12,1,4},
        {2.55,.064,.72,.84,.73,1},
        {5.35,.012,.505,.53,.49,2},
        {7.73,-.154,.001,.001,.001,3}
    },0)
    bind("Hull","canopy")
    loft(6,{{1.25,.69,.055,.14,.06},{2.59,.66,.398,.62,.18,7},
        {3.89,.57,.41,.716,.16,7},{4.86,.45,.124,.095,.07,7}},0)
    bind("Hull","intake")
    loft(4,{{-2.85,-.44,.22,.15,.37},{2.84,-.674,.83,.42,.71,1}},0,6)
    bind("Hull","nozzle")
    loft(8,{{-7.25,-.08,.48,.48,.48},{-6.36,-.08,.705,.709,.709,{5,8}}},0,9)
    M.burner=v(0,-.08,-7.26)
    bind("Hull","fin")
    q(4,v(0,.62,-1.44),v(0,1.14,-3.02),v(0,1.14,-5.95),v(0,.62,-6.09),true)
    q(1,v(0,1.02,-2.91),v(0,3.34,-5.08),v(0,3.34,-5.97),v(0,1.02,-5.2),true)
    M.beacon=v(0,3.39,-6.32)
    tri(3,M.beacon,v(0,3.3,-4.96),v(0,3.23,-6.27),true)
    q(3,v(-.105,.56,-5.97),v(.105,.56,-5.97),v(.043,3.33,-6.27),v(-.043,3.33,-6.27),true)
    bind("Rudder","fin")
    q(4,v(0,1.14,-5.16),v(0,3.25,-5.88),v(0,3.25,-6.28),v(0,1.14,-6.07),true)
    for s=-1,1,2 do
        local function p(x,y,z) return v(s*x,y,z) end
        bind("Hull","wing")
        local a,b,c,d=p(.44,.08,4.04),p(1.14,.09,1.57),p(1.16,.05,-3.13),p(.42,.07,-6.29)
        q(1,a,b,c,d,true)
        tri(4,c,p(1.08,.025,-5.95),d,true)
        local e,f=p(4.83,.03,-1.46),p(4.83,.03,-2.51)
        q(1,b,e,f,p(1.12,.05,-2.41),true)
        q(4,p(1.11,-.063,-2.45),p(4.82,-.012,-2.5),f,p(1.12,.052,-2.41),true)
        q(13,p(4.44,.05,-1.17),p(4.61,.05,-1.31),p(4.61,.05,-2.5),p(4.44,.05,-2.5),true)
        M.lights[s]=p(4.78,.11,-2.36)
        bind("Flaperon"..s,"flap")
        q(4,p(1.14,.05,-2.37),p(4.78,.03,-2.48),p(4.78,.03,-3.11),p(1.14,.05,-3.14),true)
        bind("Stabilator"..s,"tail")
        q(1,p(1,-.084,-3.87),p(3.16,-.27,-5.76),p(3.1,-.27,-6.87),p(1,-.084,-7.035),true)
        for j=-1,1,2 do
            bind("Brake"..s.."_"..j,"brake")
            local a,b=.012+j*.074,.012+j*.016
            q(4,p(.702,a,-5.875),p(1.097,a,-5.875),p(1.07,b,-6.895),p(.73,b,-6.895),true)
        end
        bind("Hull","tail")
        tri(3,p(.62,-1.41,-4.75),p(.62,-.48,-4.5),p(.62,-.48,-2.14),true)
        for i=1,3 do
            bind("Hull",i==1 and "rail" or "store")
            local slot=2*i-(s<0 and 1 or 0)
            local mount=M.mounts[slot]
            local x,y,z=s*mount.x,mount.y,mount.z
            -- The axial stores use a camera-facing strip in the sorted list.
            local a,b=p(x,y,z-1.47),p(x,y,z+1.49)
            M.stores[#M.stores+1]={a,b,section=i==1 and "rail" or "store",
                mount=slot,id=2000+#M.stores}
            if i>1 then tri(3,p(x,y,z),p(x,-.02,z-.55),p(x,-.02,z+.63),true)
            else q(3,p(4.56,.03,z-.51),p(4.78,.03,z-.51),p(4.78,.03,z+.68),p(4.56,.03,z+.68),true) end
        end
    end
    M.rocketBanks(M,v,5)
end)
