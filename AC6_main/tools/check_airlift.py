"""Check M01 airdrops, interception, target handoff and selection flashing."""
import os
import sys
from pathlib import Path

fixture = Path('tools/check.py').read_text().split("tex={}")[0]
if '--release' in sys.argv:
    os.chdir('../.build/AC6_main')
exec(fixture)
lua.execute("""
local B,W,D,R,C=AC6Bay,AC6Weapons,AC6Draw,AC6Radar,AC6Coop
local p={score=0}
local s
local function reset()
    B.reset(p) W.reset(p) s=p.weapons
end
local function advance(tick)
    while s.tick<tick do W.step(p,{},B) end
end
reset()
local initial=#s.targets+4 -- first scheduled relief before the drop
local firstLoad=initial+1
local transports={}
for _,o in ipairs(s.targets) do
    if o.model=="c17" then transports[#transports+1]=o.id end
end
assert(#transports==8)
local first,second=transports[1],transports[2]
advance(79*120-1)
assert(#s.targets==initial)
advance(79*120)
local a=s.targets[firstLoad]
assert(a and a.model=="abn" and a.kind=="air" and a.carrier==first)
assert(s.targets[first].cargo==0 and a.y>1300 and a.vy<0)
local altitude=a.y
advance(92*120)
assert(#s.targets==initial+5 and a.y<altitude and a.y>1000)
advance(115*120)
assert(#s.targets==initial+8 and s.objectives==15)
local groups,loaded={},{}
for _,o in ipairs(s.targets) do
    groups[o.formation]=true
    if o.carrier then
        assert(not loaded[o.carrier]) loaded[o.carrier]=true
        assert(not o.required and o.kind=="air" and o.model=="abn" and o.health>0)
        local g=s.friends[o.station]
        assert(g.kind=="base" and B.isLand(o.landingX,o.landingZ))
        assert((o.landingX-g.x)^2+(o.landingZ-g.z)^2<1300^2)
    end
end
for j=1,35 do assert(groups[j],j) end
local groundHealth=s.friends[10].health
advance(180*120)
local fired=false
for i=firstLoad,initial+8 do
    local o=s.targets[i]
    assert(o.model=="ifv" and o.kind=="ground" and o.vy==0 and B.isLand(o.x,o.z))
    if o.health>0 and o.base then fired=true end
end
assert(fired and s.friends[10].health<groundHealth)
print("35 initial enemy formations, 8 single-load transports, river-safe landing and assault passed")

reset()
assert(W.damage(p,s.targets[second],4,"player"))
advance(79*120+1)
assert(W.damage(p,s.targets[first],4,"player"))
local a=s.targets[firstLoad]
assert(a.health==2 and a.carrier==first)
W.respawn(p) s=p.weapons
assert(s.targets[firstLoad].y==a.y and s.targets[first].cargo==0)
assert(W.damage(p,s.targets[firstLoad],2,"player"))
advance(110*120)
assert(#s.targets==initial+7 and s.targets[firstLoad].health==0)
for i=firstLoad+1,initial+7 do assert(s.targets[i].carrier>second) end
assert(s.objectives==15 and s.summary.pilots.solo.tally.abn.n==1)
print("Kills before/after release, parachute interception, scoring and respawn passed")

reset()
-- Drive an airborne vehicle through the actual touchdown while XMA4
-- holds it as primary. A queued secondary must not fire at a landed IFV.
local x,z=p.x+p.fx*1800,p.z+p.fz*1800
local vehicle={id=1,model="abn",kind="air",carrier=1,station=1,x=x,y=p.y,z=z,
    landingX=x,landingZ=z,floorY=5,vx=0,vy=-23,vz=0,maxHealth=2,health=2}
s.friends,s.targets,s.wingman,s.mode={},{vehicle},nil,2
advance(40)
assert(s.selected==vehicle and vehicle.locked and s.salvo[1]==vehicle)
local function marker(name)
    D.begin() W.hud(p,AC6Camera.view(p,3)) D.finish()
    assert(active("hud_w_"..name),name)
end
marker("special")
W.step(p,{launch=2},B)
assert(s.shots[1].target==vehicle)
vehicle.floorY=vehicle.y-.001
s.queue[1]={slot=2,target=vehicle,due=s.tick+1}
local ammo=s.racks[2].ammo
W.step(p,{},B)
assert(vehicle.kind=="ground" and not s.selected and not vehicle.locked and #s.salvo==0)
assert(not s.shots[1].target and #s.queue==0 and s.racks[2].ammo==ammo)
marker("blocked")
s.designate,s.cycles,s.scan=1,1,0
W.step(p,{},B)
assert(not s.selected)
W.press(p,{},"1")
W.step(p,{},B)
marker("ground")
advance(s.tick+32)
assert(s.selected==vehicle and vehicle.locked)
marker("ground_lock")
W.press(p,{},"2")
W.step(p,{},B)
assert(not s.selected and not vehicle.locked)
marker("blocked")
reset()
local t=s.targets[first]
s.friends,s.targets,s.wingman={}, {t}, nil
t.id,t.x,t.y,t.z,t.vx,t.vz=1,p.x+p.fx*800,p.y,p.z+p.fz*800,0,0
local function map(mode,tick)
    s.radar,s.tick=mode,tick
    D.begin() R.hud(p) D.finish()
    local clear,lit=0,0
    for _,c in pairs(controls) do
        if c.show and c.file and c.file:find("hud_r_jet") then
            if c.color[4]==0 then clear=clear+1 else lit=lit+1 end
        end
    end
    return lit,clear
end
assert(t.unmarked and R.threat(p)==3 and map(1,3599)==1)
W.step(p,{},B)
assert(s.selected==t and t.visible and R.threat(p)==2 and map(1,3600)==2)
for i=2,4 do
    s.targets[i]={id=i,model="mir",kind="air",health=3,
        x=t.x+i*52,z=t.z,y=t.y,vx=0,vz=0}
end
s.mode=2 s.scan=0
advance(3660)
assert(#s.salvo==4 and s.selected.locked and s.salvo[4].secondary)
for mode=1,3 do
    assert(map(mode,3660)==5)
    local lit,clear=map(mode,3690)
    assert(lit==4 and clear==1)
    assert(map(mode,3720)==5)
end
-- Losing lock must not end the blink. Even a stale lock on another
-- contact cannot blink. Identify the selected jet by its distinct heading.
s.selected.locked=false
s.targets[2].locked=true
for mode=1,3 do
    for _,weapon in ipairs({1,2}) do
        s.mode=weapon
        for i=1,4 do
            s.selected=s.targets[i]
            s.selected.locked=false
            s.selected.vx,s.selected.vz=100,0
            local lit,clear=map(mode,3750)
            assert(lit==4 and clear==1)
            local dark
            for _,c in pairs(controls) do
                if c.show and c.file and c.file:find("hud_r_jet") and c.color[4]==0 then dark=c end
            end
            local angle=mode==1 and 90-p.heading or 90
            local dir=math.floor(angle/10+.5)%36
            assert(dark.file:find("hud_r_jet"..dir..".png",1,true))
            assert(map(mode,3780)==5)
            s.selected.vx,s.selected.vz=0,0
        end
    end
end
s.selected=nil
assert(map(1,3810)==5)
print("30 second reveal and selected-only flashing before and after lock on all three maps")

function GetGameMode() return 'Multiplayer' end
function GetLocalClientIndex() return 0 end
function SendScriptEvent() end
C.start(true)
for i=0,1 do AC6FlightInput(i,1,0,1,0,0,0) end
local room=data.ac6Flight
local world=room.world
firstLoad=#world.targets+1
local plane=world.targets[first]
plane.release,plane.unmarked=1,false
C.update(1)
assert(#world.targets==firstLoad and plane.cargo==0)
local load=world.targets[firstLoad]
load.y=load.floorY+.01
for i=0,1 do
    local o=room.pilots[i].weapons.targets[firstLoad]
    assert(o~=load and o.model=="abn" and o.kind=="air")
end
C.update(2)
for i=0,1 do
    local o=room.pilots[i].weapons.targets[firstLoad]
    assert(o.model=="ifv" and o.kind=="ground" and o.y==load.y)
end
assert(C.damage(room,room.pilots[0],firstLoad,2,nil,1))
assert(not C.damage(room,room.pilots[1],firstLoad,2,nil,1))
assert(room.score==200 and world.remaining==15)
print("Shared release, landing, both private views and one-time credit passed")
""")
