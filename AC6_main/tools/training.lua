-- Deterministic range fixture for short-distance input, HUD and collision tests.
function AC6Mission.spawn(p)
    p.x,p.y,p.z=-3370,335,-446
    return math.rad(84)
end
function AC6Mission.deploy(p,s,previous)
    for i,f in ipairs({{0,0,820,true},{-206,119,1110,false},
                       {202,108,1190,true},{-395,-205,1490,false}}) do
        local o={id=i,kind="air",required=f[4],health=3,model=f[4] and "b52" or "mir"}
        o.maxHealth=o.model=="b52" and 4 or 3
        o.health=o.maxHealth
        o.x=p.x+f[1]*p.rx+f[3]*p.fx
        o.y=p.y+f[2]
        o.z=p.z+f[1]*p.rz+f[3]*p.fz
        o.vx,o.vz=p.fx*46,p.fz*46
        if previous then o.health=previous.targets[i].health end
        if o.required then
            s.objectives=s.objectives+1
            if o.health>0 then s.remaining=s.remaining+1 end
        end
        s.targets[i]=o
    end
end
