"""Check range overrides, live radar borders and non-objective flights in M01."""
import os
import sys
from pathlib import Path

fixture = Path("tools/check.py").read_text().split("tex={}")[0]
if "--release" in sys.argv:
    os.chdir("../.build/AC6_main")
exec(fixture)
lua.execute("""
local B,W,D,R,G=AC6Bay,AC6Weapons,AC6Draw,AC6Radar,AC6Region
local p={score=0}
B.reset(p) W.reset(p)
local s,b=p.weapons,G.bounds
s.targets,s.friends={},{}
local function render(level,dt,alert)
    D.begin()
    R.hud(p,alert,level,dt)
    -- The kill feed header is outside the scope and follows the map.
    local last=controls["ac6_slot_"..(D.finish()-1)]
    assert(last.show)
    return last
end
-- All four boundaries are drawn last, even if a contact or missile
-- would otherwise sit on the same pixels. Test both range thresholds.
for _,edge in ipairs({{b.west,0,1,0},{b.east,0,-1,0},{0,b.south,0,1},{0,b.north,0,-1}}) do
    local function at(d)
        p.x,p.z,p.heading=edge[1]+edge[3]*d,edge[2]+edge[4]*d,0
    end
    at(4801)
    local jet={kind="air",health=3,x=p.x,z=p.z,vx=10,vz=1}
    s.targets={jet}
    assert(R.threat(p)==2)
    render(2)
    assert(active("hud_r_scope"))
    at(4800)
    local a={player=true,target=0,sortie=p.sortie,dx=1,dz=0,x=p.x+250,z=p.z}
    s.airMissiles={a}
    local zoom,tone=R.threat(p)
    assert(zoom==3 and tone==1)
    local line=render(zoom,1/60,true)
    assert(active("hud_r_alert_scope_wide") and line.color==D.warningInk)
    assert(line.file=="./media/solid.png" and math.min(line.size.x,line.size.y)==2)
    s.airMissiles={}
    at(2400)
    jet.x,jet.z=p.x,p.z
    assert(R.threat(p)==3)
    line=render(2,1/60)
    assert(line.color[1]==117 and line.color[4]==255)
    local chart=active("hud_r_scope_wide")
    local radius=chart.size.x/2
    local u=line.pos.x-chart.pos.x-radius
    local v=line.pos.y-chart.pos.y-radius
    assert(math.abs(u*edge[3]-v*edge[4]+(radius-2)/2)<=1)
    s.targets={}
    at(1600)
    assert(R.threat(p)==2)
    for j=1,65 do
        local c=render(2,1/60)
        assert(c.color[1]==117,"lost border during zoom")
    end
    assert(active("hud_r_scope"))
    at(1601)
    assert(R.threat(p)==3)
    render(3,1/60)
    assert(active("hud_r_range"),"boundary waited for the threat hold")
    at(800)
    p.heading=37
    line=render(2)
    assert(line.file:find("/bay/rail"),"rotating line lost")
    for mode=2,3 do
        s.radar=mode
        line=render(2)
        assert(line.color[1]==63 and line.color[4]==162)
    end
    s.radar=1
end
-- Sweep a corner. Each clipped straight segment costs one draw, even
-- when both edges span the full small map at an oblique heading.
for i=0,359 do
    local n=0
    local angle=math.rad(i)
    R.perimeter(nil,144,144,b.west+600,b.north-650,math.cos(angle),math.sin(angle),
        284/3200,288,false,function(_,x,y,w,h)
            assert(x>=0 and y>=0 and x+w<=288 and y+h<=288)
            n=n+1
        end,true)
    assert(n==2)
end
s.finale={westLimit=b.west-4800,northLimit=b.north+4800}
p.x,p.z=b.west,b.north
assert(R.threat(p)==3 and G.clearance(p.x,p.z,s.finale)==4800)
p.z=b.north+3200
assert(R.threat(p)==2)
print("Real-time chart edges, zoom priority, close missile tone and 360 corner headings passed")

local M=AC6Mission
local interval=M.reliefSeconds*120
assert(interval==7200)
local function deplete(world,n)
    for _,o in ipairs(world.targets) do
        o.unmarked=false
        if o.model~="c17" and not o.carrier then
            if n==0 then o.health=0 else n=n-1 end
        end
    end
end
B.reset(p) W.reset(p)
s=p.weapons
local count=#s.targets
s.tick=interval-1
W.step(p,{},B)
assert(#s.targets==count+4,"missed scheduled reinforcement")
B.reset(p) W.reset(p)
s=p.weapons
s.remaining=9
deplete(s,12)
-- Three sectors hold four aircraft each. The empty west needs both pairs.
for i=1,12 do
    local t=s.targets[i]
    local pos=({{304,121},{422,221},{240,300}})[1+(i-1)%3]
    t.x,t.z=M.centreX+(pos[1]-258)*64,M.centreZ+(258-pos[2])*64
end
-- Empty surviving C-17s still count as transports, never as fighters.
for _,o in ipairs(s.targets) do if o.model=="c17" then o.cargo=0 end end
s.tick=interval*2-2
W.step(p,{},B)
assert(#s.targets==count)
W.respawn(p)
s=p.weapons
W.step(p,{},B)
assert(#s.targets==count+4 and s.remaining==9 and s.objectives==15 and s.wave==0)
local function checkPair(world,start)
    local first=world.targets[start]
    local second=world.targets[start+1]
    assert(first.formation==second.formation and first.member==1 and second.member==2)
    for i=start,start+1 do
        local o=world.targets[i]
        assert(o.id==i and o.required==false and not o.unmarked and not o.wave)
        assert(o.vx<0 and o.x>b.east-1000 and G.inside(o.x,o.z))
    end
end
checkPair(s,count+1) checkPair(s,count+3)
assert(s.targets[count+1].formation~=s.targets[count+3].formation)
assert(s.targets[count+1].vz<0 and s.targets[count+3].vz>0)
for i=count+1,count+4 do
    local o=s.targets[i]
    assert(o.area=="west" and o.arrival>s.tick)
    local time=(o.arrival-s.tick)/120
    assert(math.abs(o.x+time*o.vx-(M.centreX+(144-258)*64))<315)
end
local x=s.targets[count+1].x
s.tick=interval*3-1
W.step(p,{},B)
assert(#s.targets==count+8 and s.targets[count+1].x<x)
assert(W.damage(p,s.targets[count+1],4,"player") and s.remaining==9)
deplete(s,9)
s.tick=interval*4-1
W.step(p,{},B)
assert(#s.targets==count+12 and s.wave==0)
s.remaining,s.awaitingRetreat=0,true
s.tick=interval*5-1
W.step(p,{},B)
assert(#s.targets==count+12)
print("Least populated sector, eastern pairs, respawn, repeated checks and objective isolation passed")

function GetGameMode() return "Multiplayer" end
function GetLocalClientIndex() return 0 end
function SendScriptEvent() end
AC6Coop.start(true)
for i=0,1 do AC6FlightInput(i,1,0,1,0,0,0) end
local room=data.ac6Flight
deplete(room.world,11)
room.world.tick=interval-1
for i=0,1 do room.pilots[i].weapons.tick=interval-1 end
AC6Coop.update(1)
assert(#room.world.targets==count+4)
for i=0,1 do
    local v=room.pilots[i].weapons
    assert(#v.targets==count+4 and v.targets[count+1]~=room.world.targets[count+1])
    checkPair(v,count+1) checkPair(v,count+3)
end
print("Two pilots share one reinforcement event")
""")
