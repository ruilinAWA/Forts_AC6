"""Exercise both M04 aircraft through the real flight, weapons, HUD and replay loops."""
from pathlib import Path
exec(Path('tools/check.py').read_text('utf-8').split("snap('launch')")[0])
lua.execute('dofile("tools/weapon_fixture.lua")')

lua.execute("""
local W,M,H,D,F=AC6Weapons,AC6Menu,AC6Hangar,AC6Draw,AC6Flight
local function close(x,y,t) assert(math.abs(x-y)<t,tostring(x).." / "..tostring(y)) end
local names={[2]={"LASM","XMA4","GPB","SFFS"},[3]={"RCL","FAEB","XAGM"}}
local count={[2]={15,44,20,12},[3]={25,25,56}}
local stations={LASM=2,XMA4=4,GPB=2,SFFS=2,RCL=1,FAEB=2,XAGM=4}
local function aircraft(index)
    local p,s,r=spawn(index,1)
    for i=1,120 do F.step(p,{d=true},1/120) end
    local roll=p.roll
    assert(roll>0)
    local spec=F.aircraft(p)
    close(roll,spec.rollRate,.005)
    for i=1,1800 do F.step(p,{shift=true},1/120) end
    assert(p.throttle==1 and p.afterburner==(index~=3))
    local _,cap=F.limits(F.altitude(p.y,p),p)
    close(p.speed,cap,.05)
    local cam=AC6Camera.view(p,3)
    D.begin() AC6Camera.hud(p,cam,3) D.finish()
    assert((active('hud_ab')~=nil)==(index~=3))
    D.begin() D.jet(p,{mix=0,ca=1,sa=0,cb=1,sb=0}) D.finish()
    assert((active("flame")~=nil)==(index~=3))
    return roll,cap
end
local base,v1=aircraft(1)
local mir,v2=aircraft(2)
local a10,v3=aircraft(3)
assert(a10<base and mir>base and v2>v1 and v1>v3)
close(math.deg(mir),200,.05)
print("full-stick roll deg/s",math.deg(base),math.deg(mir),math.deg(a10))
for index=2,3 do
    for slot,code in ipairs(names[index]) do
        local p,s,r=spawn(index,slot)
        local std=index==2 and 110 or 200
        assert(s.racks[1].ammo==std and r.ammo==count[index][slot])
        assert(#r==stations[code] and r.code==code and r.profile.code==code)
        for i=1,6 do
            local m=F.mount(p,i)
            assert(m==AC6Airframes[index].mounts[i])
            assert(s.loaded[i]==(i<=2 or i>=5 or #r==4 or code=="RCL"))
        end
        step(p,60)
        local dir=index==2 and "mir/" or "a10/"
        local name=code:lower()
        local panel=code=="XMA4" and "mir_xma4" or code=="RCL" and "a10_rcl" or name
        for mode=2,1,-1 do
            W.press(p,{},tostring(mode))
            step(p,1)
            for _,red in ipairs({false,true}) do
                for _,esm in ipairs({0,1,3}) do
                    local cam=AC6Camera.view(p,3)
                    cam.alert=red
                    s.esm=esm
                    D.begin() W.hud(p,cam) D.finish()
                    local prefix="hud_w_"..(red and "alert_" or "")
                    local path=prefix..(esm>0 and "esm_" or "")..panel..(mode==2 and "_sp" or "_mssl")
                    assert(active(path),path)
                    if mode==2 and code~="XMA4" then
                        assert(active(prefix..name.."_switch"),code)
                        assert(active(prefix..name.."_ready"),code)
                    end
                    local ring=mode==2 and (r.profile.bomb or code=="RCL")
                    assert((active(prefix.."ccip")~=nil)==(ring or false),code)
                end
            end
        end
        W.press(p,{},"2")
        s.esm=0
        local cam={mix=0,ca=1,sa=0,cb=1,sb=0}
        p.gear=1
        D.begin() D.jet(p,cam) D.finish()
        assert(active(dir.."body") and active(dir.."gear32"))
        local store=#r==4 and "store" or name
        assert(active(dir..store.."5") and active(dir..store.."6"))
        assert((active(dir.."store3")~=nil)==(#r==4))
        if code=="RCL" then assert(active("a10/rcl3") and active("a10/rcl4")) end
        fire(p)
        assert(r.ammo==count[index][slot]-1 and #s.shots==1)
        local j=W.station(r,1)
        local a=s.shots[1]
        local mount=F.mount(p,j)
        close(a.x,p.x+mount.x+(code=="RCL" and -.217 or 0),.0001)
        close(a.y,p.y+mount.y+(code=="RCL" and .05 or 0),.0001)
        close(a.z,p.z+mount.z,.0001)
        D.begin() D.jet(p,cam) D.finish()
        assert((active(dir..store..j)~=nil)==(code=="RCL"))
        local normal=AC6Camera.view(p,3)
        normal.alert=false
        D.begin() W.hud(p,normal) D.finish()
        if code~="XMA4" then assert(active("hud_w_"..name.."_dry"),code) end
        -- Rotate gear and controls through both sides, above and below.
        for i=0,15 do
            local angle=i*math.pi/8
            p.yaw=.52*math.sin(angle) p.roll=math.cos(angle) p.pitch=math.sin(angle)
            p.throttle=math.min(0,p.roll)
            p.gear=i/15
            local e=math.cos(angle*3)*.72
            D.begin()
            D.jet(p,{mix=1,sa=math.sin(angle),ca=math.cos(angle),sb=math.sin(e),cb=math.cos(e)})
            D.finish()
            assert(AC6Airframes[index].visible>100)
        end
        W.configureDifficulty(p,5)
        W.service(p,slot)
        assert(s.racks[2].ammo==math.floor(count[index][slot]*.75))
        assert(s.racks[1].ammo==math.floor(std*.75))
        assert(s.racks[2].code==code and s.plane==index)
        assert(#s.shots==0 and not s.burst and not s.solution)
    end
end
-- The cannon's cooldown, muzzle flash and ammunition follow the active type.
for index=1,3 do
    local p,s=spawn(index,1,3)
    local ammo=s.gunAmmo
    local interval=index==3 and 10 or 15
    local c=AC6Camera.view(p,1)
    for i=1,120 do
        step(p,1,nil,{mouseleft=true})
        if i==1 or i==6 then
            -- Hide tracers so the flash is the only spark at the muzzle.
            local shots=s.shots
            s.shots={}
            D.begin() W.world(p,c) D.finish()
            assert((active("hud_w_spark")~=nil)==(i==1),"muzzle "..index.." tick "..i)
            s.shots=shots
        end
        if (i-1)%interval==0 then
            local shot=s.shots[#s.shots]
            local mount=F.aircraft(p).gunMount
            assert(s.gun==interval and shot.kind==0)
            close(shot.y,p.y+mount.y,.001)
            close(shot.z-shot.travel,p.z+mount.z,.001)
            local offset=index==2 and (#s.shots%2==0 and .65 or -.65) or mount.x
            close(shot.x,p.x+offset,.001)
        end
    end
    assert(#s.shots==120/interval and s.gunAmmo==ammo-#s.shots)
end
-- The spent stock belongs to the specific plane, including identically
-- numbered pylons on the other types and shared weapons with a different cap.
do
    local p,s=spawn(2,4)
    s.racks[1].ammo=17
    s.racks[2].ammo=5
    W.equip(s,2,3)
    assert(s.racks[1].ammo==200 and s.racks[2].code=="FAEB")
    s.racks[2].ammo=4
    W.equip(s,3,3)
    W.equip(s,4,2)
    assert(s.racks[1].ammo==17 and s.racks[2].ammo==5 and s.racks[2].code=="SFFS")
    W.equip(s,2,3)
    assert(s.racks[2].ammo==4 and s.racks[2].code=="FAEB")
end
-- A surface seeker must not lock an airborne contact. Select a different
-- weapon after launch and ensure the original shot keeps its own seeker.
for _,row in ipairs({{2,1,"ship",12},{2,1,"ground",12},{2,3,"ground",16},{3,3,"ground",5},{2,2,"air",4}}) do
    for _,alt in ipairs({140,800,1400}) do
        for _,dist in ipairs({1600,2150,4100,5900,7000}) do
            local p,s,r=spawn(row[1],row[2],2,alt)
            local air=row[3]=="air"
            local target=contact(s,100,air and alt or 2,dist,row[3],row[4])
            local other=contact(s,-500,air and 2 or alt,dist,air and "ground" or "air")
            step(p,70)
            assert(not other.locked and not other.secondary)
            if target.inRange then
                assert(target.locked and #s.salvo==1)
                fire(p)
                assert(s.shots[1].target==target)
                W.press(p,{},"tab")
                for i=1,2400 do step(p,1) if #s.shots==0 then break end end
                assert(target.health==0 and other.health==3,r.code.." failed at "..dist.." / "..alt)
            else assert(not target.locked and #s.salvo==0) end
        end
    end
end
-- XAGM commits four different ground contacts. One per rail, no duplicate
-- damage and no fifth launch when the trigger is tapped during the ripple.
do
    local p,s,r=spawn(3,3)
    for i=1,5 do contact(s,(i-3)*190,2,2400) end
    local jet=contact(s,0,800,1600,"air")
    step(p,70)
    assert(#s.salvo==4 and not jet.locked and not jet.secondary)
    fire(p)
    assert(#s.queue==3 and r.ammo==55)
    fire(p)
    step(p,59)
    assert(r.ammo==52 and #s.queue==0 and #s.shots==4)
    local seen={}
    for _,a in ipairs(s.shots) do
        assert(a.target.kind=="ground" and not seen[a.target])
        seen[a.target]=true
    end
    step(p,850)
    local kills=0
    for _,t in ipairs(s.targets) do if t.health==0 then kills=kills+1 end end
    assert(kills==4 and jet.health==3)
end
-- Guided GPB follows motion, breaks off at a ridge, and defaults to CCIP
-- with no tracking solution. An invalidated lock cannot steer toward a new unit.
do
    local p,s,r=spawn(2,3)
    local target=contact(s,0,2,1800,"ground",16)
    target.vx=24
    step(p,70)
    assert(s.solution.target==target and s.solution.ix>50)
    fire(p)
    local a=s.shots[1]
    for i=1,1900 do
        target.x=target.x+target.vx/120
        if i==80 then target.vx=-12 end
        step(p,1)
        if #s.shots==0 then break end
    end
    assert(target.health==0)
    close(a.x,target.x,.3)
    p,s,r=spawn(2,3)
    step(p,1) fire(p)
    assert(not s.shots[1].eta and not s.shots[1].target)
    close(s.shots[1].iz,s.solution.iz,.01)
    p,s,r=spawn(2,3)
    target=contact(s,0,2,1600)
    step(p,70) fire(p)
    a=s.shots[1]
    target.health=0
    local decoy=contact(s,350,2,1700)
    step(p,1500)
    assert(decoy.health==3 and math.abs(a.x)<1)
end
-- A dispenser leaves eleven independently intersecting ground strips.
do
    local p,s,r=spawn(2,4)
    step(p,3)
    local aim=s.solution
    local centre=contact(s,aim.ix,2,aim.iz)
    local ahead=contact(s,aim.ix,2,aim.iz+410,"ground",7)
    local side=contact(s,aim.ix+300,2,aim.iz)
    fire(p)
    local a=s.shots[1]
    assert(a.split>0 and a.split<a.time)
    step(p,math.ceil(a.split*120))
    assert(#s.shots==11 and r.ammo==11 and #s.replay.shots==12)
    for _,b in ipairs(s.shots) do assert(b.fragment and b.time and not b.split) end
    step(p,720)
    assert(#s.shots==0 and centre.health==0 and ahead.health<7 and side.health==3)
end
-- FAEB has one delayed pulse, decreasing damage across its radius.
do
    local p,s,r=spawn(3,2)
    assert(r.profile.radius==3510 and r.profile.damage==5)
    step(p,4)
    local aim=s.solution
    local centre=contact(s,aim.ix,0,aim.iz,"ground",10)
    local middle=contact(s,aim.ix+r.profile.radius*.5,0,aim.iz,"ground",10)
    local outside=contact(s,aim.ix+r.profile.radius+1,0,aim.iz,"ground",10)
    fire(p)
    local a=s.shots[1]
    step(p,math.ceil(a.time*120)+15)
    assert(a.fuse and centre.health==10)
    step(p,1)
    assert(s.effects[#s.effects].fuel and #s.shots==0)
    step(p,100)
    close(centre.health,5,.001)
    close(middle.health,7.5,.001)
    assert(outside.health==10 and #s.effects==0)
end
do
    local p,s,r=spawn(3,1)
    step(p,50) fire(p)
    local firstTick=s.tick
    local order={4,3,6,5,4,3,6,5}
    for j=1,24 do
        if j>1 then
            step(p,23)
            assert(#s.shots==j-1 and r.ammo==24 and s.burst)
            step(p,1)
        end
        local a=s.shots[j]
        local m=F.mount(p,order[math.ceil(j/3)])
        local tube=F.rocketTubes[(j-1)%3+1]
        assert(a.store=="RCL" and a.born==firstTick+(j-1)*24)
        close(a.x,p.x+m.x+tube[1],.0001)
        close(a.y,p.y+m.y+tube[2],.0001)
        close(a.z,p.z+m.z,.0001)
        assert(s.mountMask==63 and r[1]==480)
    end
    assert(#s.shots==24 and not s.burst and r.ammo==24 and #s.replay.shots==24)
    step(p,479)
    assert(r[1]==1)
    fire(p)
    assert(r.ammo==23 and s.burst and s.shots[#s.shots].born==firstTick+1032)
end
print("PASS M04 pilot handling, inventory, 7 SP slots, HUD and air/ground flight paths")
""")
