-- Shared flat-range fixture. Keep the real inventory, loadout and launch path.
local W,M,H=AC6Weapons,AC6Menu,AC6Hangar
local flat={shot=function(x,y,z,dx,dy,dz)
    if y<=0 then return 0 end
    if -dy>y then return -y/dy end
    return 1
end}
function spawn(index,slot,level,alt)
    local p={score=0,practice=true}
    AC6Sipli.reset(p)
    p.x,p.y,p.z,p.speed=0,alt or 800,0,710
    W.reset(p)
    M.plane,M.slot,M.mission,M.weapon,M.level=index,slot,3,1,level or 2
    M.configure(p)
    local s=p.weapons
    s.replay={frames={},shots={},next=100000}
    assert(s.plane==index and s.mode==1 and s.racks[1].code=="MSSL")
    assert(s.racks[2].code==H.planes[index].weapons[slot].code)
    W.press(p,{},"tab")
    return p,s,s.racks[2]
end
function contact(s,x,y,z,kind,hp)
    local o={x=x,y=y,z=z,kind=kind or "ground",id=#s.targets+1,health=hp or 3,maxHealth=hp or 3,points=150,model=kind=="ship" and "ship" or kind=="air" and "f4e" or "tank"}
    s.targets[o.id]=o
    return o
end
function step(p,n,scene,keys)
    for i=1,n do W.step(p,keys or {},scene or flat) end
end
function fire(p,scene)
    local keys={}
    W.press(p,keys,"mouseright")
    W.step(p,keys,scene or flat)
    assert(not keys.launch)
end
