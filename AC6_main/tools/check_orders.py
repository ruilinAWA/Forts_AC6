"""Flight D-pad and formation orders through the actual Lua callbacks."""
from pathlib import Path
import sys
import os

base = Path("tools/check.py").read_text().split("tex={}")[0]
if "--release" in sys.argv:
    os.chdir("../.build/AC6_main")
exec(base)
lua.execute("""
local w,b,d=AC6Weapons,AC6Bay,AC6Draw
local step=w.step
function w.step(p,k,...) actor=p step(p,k,...) end
local function key(name,down)
    assert(OnKey(name,down))
end
local function tap(name)
    key(name,true) key(name,false) run(2)
end
run(5)
local p=actor
local s=p.weapons
local wing=s.friends[s.wingman]
local heading=p.heading
local original=s.selected
assert(s.operation==0 and s.wing=="cover" and active("hud_r_mission"))
key("Left Arrow",true)
key("Left Arrow",true)
run(6)
assert(s.operation==4 and active("hud_r_op4"))
key("Left Arrow",false)
for op=0,4 do
    tap("Right Arrow")
    assert(s.operation==op)
end
tap("arrowright") tap("D-pad Right")
assert(s.operation==1 and active("hud_r_op1") and s.selected==original)
assert(p.roll==0 and math.abs(p.heading-heading)<.001)
tap("Up Arrow")
assert(s.wing=="attack" and active("hud_r_attack") and wing.tactic=="attack")
local t=s.targets[wing.focus]
assert(AC6Orders.matches(t,1) and not t.unmarked)
local before=(wing.x-t.x)^2+(wing.z-t.z)^2
run(210)
assert((wing.x-t.x)^2+(wing.z-t.z)^2<before)
tap("Down Arrow")
assert(s.wing=="cover" and wing.tactic=="formation" and active("hud_r_cover"))
assert(p.command==0 and p.throttle==0)
key("UP",true) run(40) key("UP",false) run(2)
assert(not s.support and s.charge==0 and s.wing=="cover" and active("hud_r_no_support"))
s.charge=3
key("up",true) run(6)
tap("enter") assert(AC6Menu.paused)
key("up",false)
tap("enter") run(40)
assert(not s.support and s.charge==3 and s.wing=="cover")
key("Up",true) run(33)
assert(not s.support and s.charge==3 and p.command==0)
key("Up",true) run(7)
assert(s.support and s.charge==2 and active("hud_r_all_attack"))
for _,o in ipairs(s.friends) do
    if o.kind=="air" and o.health>0 then
        assert(o.tactic=="attack" and AC6Orders.matches(s.targets[o.focus],1))
    end
end
run(45)
key("Up",false) run(2)
assert(s.charge==2 and s.wing=="cover" and s.support.mode=="attack")
tap("down")
assert(wing.tactic=="formation" and s.support.mode=="attack" and active("hud_r_cover"))
key("down",true) run(42) key("down",false)
assert(s.charge==1 and s.support.mode=="cover" and active("hud_r_all_cover"))
assert(p.command==0 and p.roll==0)
for _,o in ipairs(s.friends) do
    if o.role=="guard" and o.health>0 then assert(o.tactic=="cover") end
end
local untilTick=s.support.expires
while s.tick<untilTick do
    assert(not b.step(p,{},1/120))
    step(p,{},b)
end
assert(not s.support and s.wing=="cover" and wing.tactic=="formation")
local back=(p.x-wing.x)*p.fx+(p.z-wing.z)*p.fz
local side=(wing.x-p.x)*p.rx+(wing.z-p.z)*p.rz
assert(math.abs(back-210)<4 and math.abs(side-145)<4)
print("Operation cycle, selected-sector attack, short cover, interrupted hold and regroup passed")
-- Exactly one activation at the threshold, including a press across 120 Hz ticks.
local q={score=0}
b.reset(q) w.reset(q)
q.weapons.charge=1
local k={}
AC6Orders.input(q,k,"up",true)
for i=1,AC6Orders.hold-1 do step(q,k,b) end
assert(not q.weapons.support and q.weapons.charge==1)
step(q,k,b)
assert(q.weapons.support and q.weapons.charge==0)
AC6Orders.input(q,k,"up",false)
assert(q.weapons.wing=="cover" and q.weapons.support.mode=="attack")
local group=q.weapons.support
assert(group.expires-group.started==2400)
local count=0
local tri=d.tri
d.tri=function(...) count=count+1 return tri(...) end
local function render(external)
    count=0
    AC6Camera.reset()
    AC6Camera.look({c=external},.25,1)
    d.begin() w.hud(q,AC6Camera.view(q,1)) d.finish()
    assert(AC6Camera.external==external)
    return count
end
local normal=render(false)
local freelook=render(true)
assert(normal>=5 and freelook==normal,"support arrows must survive free look")
d.tri=tri
AC6Camera.reset()
-- Six ordinary contacts, including a designated one behind the pilot.
local lead={score=0}
b.reset(lead) w.reset(lead)
local team=lead.weapons
team.targets={}
for i=1,6 do
    local side=(i-3)*250
    local distance=i==6 and -900 or 2400
    team.targets[i]={id=i,model="f4e",kind="air",health=100,maxHealth=100,
        x=lead.x+lead.fx*distance+lead.rx*side,y=lead.y,z=lead.z+lead.fz*distance+lead.rz*side,
        vx=0,vy=0,vz=0}
end
local escorts={}
for _,o in ipairs(team.friends) do
    if o.role=="windhover" then
        local back=(lead.x-o.x)*lead.fx+(lead.z-o.z)*lead.fz
        assert(o.model=="f16" and back>=599.99 and back<=1000.01)
        assert(math.abs(o.y-lead.y-o.height)<.001 and o.height>=500 and o.height<=700)
        escorts[#escorts+1]=o
    end
end
assert(#escorts==4)
for i=2,4 do
    local a,b=escorts[i-1],escorts[i]
    local dx,dz=b.x-a.x,b.z-a.z
    assert(math.abs(dx*lead.fx+dz*lead.fz+90)<.01)
    assert(math.abs(dx*lead.rx+dz*lead.rz-90)<.01)
    assert(math.abs(b.y-a.y+20)<.01)
end
local keys={}
local function advance(n)
    for i=1,n do step(lead,keys,b) end
end
local function arrows()
    d.begin() w.hud(lead,AC6Camera.view(lead,3)) d.finish()
    local n=0
    for _,o in pairs(controls) do
        if o.show and o.file=="./media/hud_w_assigned.png" then n=n+1 end
    end
    return n
end
team.selected=team.targets[3]
AC6Orders.input(lead,keys,"up",true) AC6Orders.input(lead,keys,"up",false)
advance(1)
assert(team.friends[team.wingman].focus==3 and arrows()==1)
for _,o in ipairs(escorts) do assert(o.tactic=="formation" and not o.focus) end
team.selected,team.charge=team.targets[6],1
for _,o in ipairs(team.friends) do o.nextShot=999999 end
AC6Orders.input(lead,keys,"up",true)
advance(72)
AC6Orders.input(lead,keys,"up",false)
assert(team.support and arrows()==4)
assert(team.support.targets[1]==3,"aim must beat the selected aircraft behind the lead")
-- Swing away and move the primary. Even the individual attackers must
-- stay with their first contact, not rotate when an ally goes down.
local original={}
for _,o in ipairs(team.friends) do
    if o.kind=="air" then original[o.id]=o.focus end
end
local function unchanged(except)
    for _,o in ipairs(team.friends) do
        if o.kind=="air" and o.health>0 and original[o.id]~=except then
            assert(o.focus==original[o.id],"live assignment changed")
        end
    end
end
local aim=team.targets[3]
aim.x,aim.y,aim.z=lead.x+lead.fx*12000,lead.y,lead.z+lead.fz*12000
team.support.target=1
advance(24)
assert(team.support.targets[1]==3)
local fx,fz=lead.fx,lead.fz
local right=team.targets[5]
local dx,dz=right.x-lead.x,right.z-lead.z
local len=math.sqrt(dx^2+dz^2)
lead.fx,lead.fz=dx/len,dz/len
advance(24)
assert(team.support.targets[1]==3,"turning stole an existing assignment")
unchanged()
lead.fx,lead.fz=fx,fz
aim.x,aim.z=lead.x+fx*2400,lead.z+fz*2400
advance(24)
local endTick=team.support.expires
local counts={}
for _,o in ipairs(team.friends) do
    if o.kind=="air" then
        assert(o.tactic=="attack" and o.focus and o.focus~=6)
        counts[o.focus]=(counts[o.focus] or 0)+1
    end
end
local n=0
for _,count in pairs(counts) do assert(count>=3) n=n+1 end
assert(n==4)
team.friends[1].health=0
advance(1)
unchanged()
local lost=team.support.targets[2]
team.targets[lost].health=0
advance(1)
unchanged(lost)
assert(#team.support.targets==4)
for _,o in ipairs(team.friends) do
    if o.kind=="air" and o.health>0 then
        assert(o.focus~=lost and o.focus~=6)
        original[o.id]=o.focus
    end
end
local gone=team.support.targets[1]
team.targets[gone].unmarked=true
advance(1)
unchanged(gone)
for _,o in ipairs(escorts) do assert(o.focus~=gone) end
team.targets[gone].unmarked=false
for i=2,6 do team.targets[i].health=0 end
advance(1)
assert(arrows()==1)
for _,o in ipairs(escorts) do assert(o.focus==1) end
advance(endTick-team.tick-1)
assert(team.support and team.tick==endTick-1)
advance(1)
assert(not team.support)
local fired=false
for _,o in ipairs(escorts) do
    if o.nextSupportShot then fired=true end
    assert(o.nextShot==999999)
end
assert(fired,"Windhover waited on autonomous cooldown")
for _,o in ipairs(escorts) do assert(o.tactic=="formation" and not o.focus) end
print("Four Windhover slots, four forward arrows, shared focus and 20 s expiry passed")
-- Check the real replicated hold against both private HUD copies.
function GetGameMode() return "Multiplayer" end
function GetLocalClientIndex() return 0 end
function SendScriptEvent() end
local C=AC6Coop
C.start(true)
for i=0,1 do AC6FlightInput(i,1,0,1,0,0,0) end
local room=data.ac6Flight
room.world.charge=1
AC6FlightInput(1,2,64,1,0,0,0)
for frame=1,18 do C.update(frame) end
AC6FlightInput(1,3,0,1,0,0,0)
local call=room.world.support
assert(call and call.owner==1 and call.expires-call.started==2400 and #call.targets==4)
assert(room.world.charge==0 and call.markCount==4)
local num=0
for i,o in ipairs(room.world.friends) do
    if o.role=="windhover" then
        num=num+1
        assert(o.tactic=="attack" and o.focus)
        for id=0,1 do
            local v=room.pilots[id].weapons.friends[i]
            assert(v~=o and v.fx==o.fx and v.uz==o.uz and v.role=="windhover")
        end
    end
end
assert(num==4)
local view=C.view(0,1)
assert(view.weapons.support==call)
-- Look in different directions. Only the issuing pilot steers the shared plan.
local owner=room.pilots[1]
local other=room.pilots[0]
owner.fx,owner.fy,owner.fz=1,0,0
other.fx,other.fy,other.fz=-1,0,0
local targets={}
for i=1,6 do
    targets[i]={id=i,kind="air",model="mir",health=3,maxHealth=3,vx=0,vy=0,vz=0,
        x=owner.x+(i<=3 and -3000 or 3000),y=owner.y,z=owner.z+(i%3)*300}
end
room.world.targets=targets
-- Trigger a new paid call with the synthetic targets already in place.
room.world.charge=1
local k={}
AC6Orders.input(owner,k,"up",true,room)
owner.weapons.tick=owner.weapons.tick+AC6Orders.hold
AC6Orders.step(owner,k,room)
call=room.world.support
assert(call.targets[1]==6 and call.owner==1)
owner.fx=-1
room.world.tick=room.world.tick+60
AC6CombatAI.step(room.world,b,nil,room)
assert(call.targets[1]==6)
print("Replicated support, commander and Windhover orientation passed")
OnExit()
print("72-tick threshold, shared charge rules, arrow-only flight input and wing bearing passed")
""")
