"""Exercise banked flight, overhead attacks, HUD coverage and point defence in Lua 5.1."""
from pathlib import Path
exec(Path("tools/check.py").read_text("utf-8").split("snap('launch')")[0])
lua.execute('dofile("tools/weapon_fixture.lua")')
lua.execute("""
local F,W,D=AC6Flight,AC6Weapons,AC6Draw
local function close(a,b,e) assert(math.abs(a-b)<(e or 1e-6),a.." / "..b) end
local function fly(i,bank,k,n)
    local p={weapons={plane=i}}
    F.reset(p)
    p.altScale,p.y=F.feetPerMetre,1600
    p.speed=F.limits(F.altitude(p.y,p),p)
    local c,v=math.cos(math.rad(bank)),math.sin(math.rad(bank))
    p.rx,p.ry,p.ux,p.uy=c,-v,v,c
    for j=1,n or 600 do F.step(p,k or {},1/120) end
    close(p.fx^2+p.fy^2+p.fz^2,1)
    close(p.fx*p.rx+p.fy*p.ry+p.fz*p.rz,0)
    close(p.ux*p.rx+p.uy*p.ry+p.uz*p.rz,0)
    return p
end
local right={}
for i,old in ipairs({.57,.60,.62}) do
    local straight=fly(i,0)
    close(straight.fx,0) close(straight.y,1600)
    local a,b=fly(i,45),fly(i,-45)
    assert(a.x>0 and a.fx>.12 and a.fx<.4 and a.fy<0 and a.y<1590)
    close(a.x,-b.x) close(a.fx,-b.fx) close(a.y,b.y)
    close(a.yaw,0) close(a.pitch,0)
    right[i]=a
    local soft=fly(i,15)
    assert(soft.fx>0 and soft.fx<a.fx and soft.y>a.y)
    local rudder=fly(i,0,{e=true},240)
    assert(rudder.yaw>0 and rudder.yaw<old)
    close(rudder.yaw,F.types[i].yawRate,.0001)
    local inverted=fly(i,180,nil,120)
    assert(inverted.fy<0)
    close(inverted.fx,0)
end
assert(right[2].fx>right[1].fx and right[1].fx>right[3].fx)
assert(right[2].fy>right[1].fy and right[1].fy>right[3].fy)
print("PASS hands-off banks, mirrored turns, level trim, rudder and nose drop per type")

local function pitch(p,degrees)
    local a=math.rad(degrees)
    p.fy,p.fz=math.sin(a),math.cos(a)
    p.uy,p.uz=p.fz,-p.fy
end
local function launch(i,slot,y,x,z,angle,kind)
    local p,s,r=spawn(i,slot,2,y)
    pitch(p,angle)
    -- Deliberately give the carrier an inertial drift unlike its nose.
    p.trackX,p.trackY,p.trackZ=.6,0,.8
    local t=contact(s,x,2,z,kind or "ground",r.profile.damage)
    t.vx=12
    step(p,80)
    assert(t.locked)
    fire(p)
    local a=s.shots[1]
    assert(a.topPath and a.target==t)
    close(a.topPath.rise,p.fy)
    pitch(p,-23)
    return p,s,t,a
end
for _,store in ipairs({{2,1,"ship"},{2,3,"ground"},{3,3,"ground"}}) do
    for _,run in ipairs({{760,450,2350,7},{660,-315,2200,-4},{215,72,275,0}}) do
        local y,x,z,angle=unpack(run)
        local p,s,t,a=launch(store[1],store[2],y,x,z,angle,store[3])
        local front,steep,side=false,false,false
        for tick=1,2400 do
            t.x=t.x+t.vx/120
            step(p,1)
            if #s.shots==0 then break end
            local path=a.topPath
            if not path.bend and not path.dive then
                close(a.fy,math.sin(math.rad(angle)))
                side=side or math.abs(a.fx)>.05
            else
                assert((t.x-a.x)^2+(t.z-a.z)^2<=125^2)
                front=true
                steep=steep or a.fy<-.95
            end
        end
        assert(front and steep and side and t.health==0,s.racks[2].code)
    end
    local p,s,t,a=launch(store[1],store[2],280,10,1750,-17)
    step(p,1100)
    assert(t.health==t.maxHealth and #s.shots==0 and a.z<1100 and a.y<.01)
    p,s,t,a=launch(store[1],store[2],520,30,2000,0)
    local wall={shot=function(x,y,z,dx,dy,dz)
        return (z<850 and z+dz>=850) and (850-z)/dz or 1
    end}
    step(p,900,wall)
    assert(t.health==t.maxHealth and #s.shots==0)
    close(a.z,850)
end
-- A delayed rail measures the aircraft again at its own release time.
do
    local p,s,r=spawn(3,3)
    for j=1,4 do contact(s,(j-2)*155,2,3300) end
    step(p,80)
    assert(#s.salvo==4)
    fire(p)
    for j=2,4 do
        pitch(p,(j-1)*3)
        step(p,r.profile.interval)
        close(s.shots[j].topPath.rise,p.fy)
    end
    close(s.shots[1].topPath.rise,0)
    step(p,1500)
    for _,o in ipairs(s.targets) do assert(o.health==0) end
end
print("PASS three release pitches, moving contacts, terminal descent, wall and ground interception, independent rails")
""")

lua.execute("""
local W,D=AC6Weapons,AC6Draw
local function markers(p,tag,alpha)
    local c=AC6Camera.view(p,3)
    D.begin() W.hud(p,c) D.finish()
    local n=0
    for _,v in pairs(controls) do
        if v.show and v.file==AC6Media("hud_w_"..tag)..".png" then
            if alpha then assert(v.color[4]>=alpha) end
            n=n+1
        end
    end
    return n
end
D.resize()
for j=1,3 do
    local p={score=0,mission=3,startPoint=j}
    AC6Sipli.reset(p) W.reset(p) W.configureDifficulty(p,2)
    p.remainingTicks=216000
    step(p,16,AC6Sipli)
    local s=p.weapons
    local ground,centre=0,0
    for _,o in ipairs(s.targets) do
        assert(o.visible and not o.unmarked)
        if o.kind=="ground" then ground=ground+1 end
        if o.zone==1 then centre=centre+1 end
    end
    assert(ground==100 and centre==45)
    assert(markers(p,"ground")==ground)
end
do
    local p,s=spawn(3,3)
    for j=1,4 do contact(s,290*(j-2),2,5800).formation=1 end
    local reserve=contact(s,-650,2,4600)
    reserve.unmarked=true
    local far=contact(s,1000,2,34000)
    local wall={shot=function() return .3 end}
    step(p,90,wall)
    assert(markers(p,"ground")==4 and #s.salvo==0)
    assert(not reserve.visible and not far.visible)
    for i=1,4 do
        local o=s.targets[i]
        assert(o.visible and not o.physical and not o.locked and not o.secondary)
    end
    step(p,90)
    assert(markers(p,"ground_sp",225)==4 and #s.salvo==4)
    -- Every readout stays pinned to its own lock, even with four overlapping locks.
    for j=1,4 do
        local t=s.targets[j]
        t.x,t.z=(j-2)*18,5710+j*52
        t.required=true
    end
    step(p,90)
    for _,size in ipairs({{1024,768},{1280,720},{1920,1080},{2560,1440}}) do
        screenW,screenH=unpack(size)
        D.resize()
        local k=math.min(screenW/1580,screenH/1080)
        local draw,boxes,n=D.sprite,{},0
        D.sprite=function(id,x,y,w,h,...)
            if id>=220 and id<=229 and h==math.floor(22*k+.5) then
                if n%5==0 then boxes[#boxes+1]={x=x,y=y} end
                n=n+1
            end
            return draw(id,x,y,w,h,...)
        end
        assert(markers(p,"ground_sp",225)==4)
        D.sprite=draw
        assert(n==20 and #boxes==4)
        local order={s.selected}
        for _,o in ipairs(s.salvo) do if o.secondary then order[#order+1]=o end end
        for j,v in ipairs(boxes) do
            local o=order[j]
            -- The least significant digit is painted first, 4 places to the right.
            assert(v.x==math.floor(o.hx+(18+4*14)*k+.5) and v.y==math.floor(o.hy-40*k+.5),j)
        end
    end
    step(p,10,wall)
    assert(markers(p,"ground")==4 and #s.salvo==0)
end
assert(not AC6Radar.optics)
print("PASS all three Sipli spawns, complete ground HUD, occluded units, four bright XAGM locks and disabled pod")
""")

lua.execute("""
local A,W=AC6AntiAir,AC6Weapons
local clear={shot=function() return 1 end}
local blocked={shot=function() return 0 end}
local function gun(name)
    return {id=1,x=0,y=0,z=0,kind="ground",health=2,model=name}
end
local function jet(y)
    return {id=1,x=0,y=y,z=0,kind="air",health=5,model="f4e",
            fx=0,fy=0,fz=1,speed=0,damage=0}
end
local function count(height,scene,model,ally,span)
    local t,o=jet(height),gun(model)
    local s={sipli={},tick=0,targets=ally and {t} or {o},friends=ally and {o} or {}}
    local hits,fired,shots=0,0,{}
    local function hit(b,p,room,v,a)
        assert(v==t and a.aa and a.ally==ally)
        hits=hits+1
    end
    local prev
    for i=1,span do
        s.tick=i
        A.step(s,scene,not ally and t or nil,nil,hit)
        if o.aaLeft~=prev and (o.aaLeft or o.aaNext>s.tick+36) then
            fired=fired+1
            if fired<=7 then shots[fired]=i end
        end
        prev=o.aaLeft
    end
    if fired>=7 then
        for j=2,6 do assert(shots[j]-shots[j-1]==12) end
        assert(shots[7]-shots[1]==372*(ally and 2 or 1))
    end
    return fired,hits
end
local n,h=count(500,clear,"aaa",false,36000)
local n2,h2=count(500,clear,"aaa",true,36000)
assert(n>500 and h>0 and h/n<.10 and h2>0)
assert(math.abs(n-2*n2)<7)
assert(count(1800,clear,"aaa",false,120)==6)
assert(count(2000,clear,"aaa",false,120)==0)
assert(count(500,blocked,"gunpost",false,120)==0)
assert(count(500,clear,"tank",false,120)==0)
for _,name in ipairs({"aamg","gun","aaa","gunpost"}) do
    assert(count(500,clear,name,true,120)==6)
end
-- Rounds retain their original direction after the aircraft evades.
local t,o=jet(400),gun("aaa")
local s={sipli={},tick=4,targets={o},friends={}}
local function miss() error("unexpected hit") end
A.step(s,clear,t,nil,miss)
local a=s.aaFire[1]
local x,y,z,dx,dy,dz=a.x,a.y,a.z,a.dx,a.dy,a.dz
t.x=600
s.tick=5
A.step(s,clear,t,nil,miss)
assert(a.x==x+dx and a.y==y+dy and a.z==z+dz)
o.health=0
for j=6,240 do s.tick=j A.step(s,clear,t,nil,miss) end
assert(#s.aaFire==0)
o.health,o.aaNext,o.hold=1,0,true
for j=241,360 do s.tick=j A.step(s,clear,t,nil,miss) end
assert(#s.aaFire==0)
o.hold=nil t.service={}
s.tick=364 A.step(s,clear,t,nil,miss)
assert(#s.aaFire==0)
-- Real third/fourth mission batteries. Park over one gun, hold other
-- formations, and inspect actual pilot health changes through CombatAI.
for _,m in ipairs({3,4}) do
    local scene=m==3 and AC6Sipli or AC6Bartolomeo
    for level,damage in ipairs({2,2,4,7,8}) do
        local p={score=0,startPoint=1,mission=m}
        scene.reset(p) W.reset(p) W.configureDifficulty(p,level)
        local s=p.weapons
        assert(W.antiAirDamage(s)==damage)
        p.remainingTicks=216000
        local gun
        for _,o in ipairs(s.targets) do
            if not gun and o.model=="aaa" then gun=o else o.hold=true end
        end
        for _,f in ipairs(s.friends) do f.hold=true end
        p.x,p.y,p.z,p.speed=gun.x,gun.y+250,gun.z,0
        for j=1,3600 do
            W.step(p,{},scene)
            if p.damage>0 then break end
        end
        assert(p.damage==damage,"mission "..m..", level "..level..": "..p.damage)
    end
end
print("PASS unguided AA bursts, side cadence, terrain, ceasefire, service and live damage on five difficulty levels")
""")
