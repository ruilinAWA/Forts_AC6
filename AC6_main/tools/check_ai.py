"""Run the live M01 combat loop without Forts or any external media player."""
from pathlib import Path
import os
import sys

base = Path("tools/check.py").read_text().split("tex={}")[0]
if "--release" in sys.argv:
    os.chdir("../.build/AC6_main")
exec(base)
lua.execute("""
local b,w,d=AC6Bay,AC6Weapons,AC6Draw
local p={score=0}
local s,wing
local function start()
    b.reset(p)
    p.score=0
    w.reset(p)
    s=p.weapons
    local n=0
    for _,o in ipairs(s.friends) do
        if o.role=="wing" then n=n+1 wing=o end
    end
    assert(n==1 and wing==s.friends[s.wingman] and wing.callsign=="Garuda2" and wing.name=="SHAMROCK")
end
local function step(k)
    k=k or {}
    assert(not b.step(p,k,1/120))
    w.step(p,k,b)
end
local function relative(o)
    local x,z=o.x-p.x,o.z-p.z
    return x*p.fx+z*p.fz,x*p.rx+z*p.rz
end
local function onWing(tolerance)
    local a,l=relative(wing)
    assert(math.abs(a+210)<(tolerance or 4) and math.abs(l-145)<4 and math.abs(wing.y-p.y-22)<2)
end
start()
onWing()
step()
local headOn,guards=0,0
for _,o in ipairs(s.targets) do
    if o.role then
        if o.sector=="bay" then
            if o.tactic=="headOn" then headOn=headOn+1 end
            assert(not o.focus)
        else
            guards=guards+1
            assert(o.tactic=="engage" and s.friends[o.focus].role=="guard")
        end
    end
end
assert(guards==6 and headOn>=1)
for i=1,4 do assert(s.friends[i].focus and not s.targets[s.friends[i].focus].unmarked) end
local allyFire,redFire,threat,wingFire,blueKill=false,false,false,false,false
local warning,launch,previous
local tail=0
for tick=2,120*50 do
    step()
    -- More friendlies can eliminate the entire attacking flight before 50 s.
    if tick%60==0 then
        for _,o in ipairs(s.targets) do
            if o.health>0 and o.sector==s.interceptor and o.tactic=="six" then
                local forward,side=relative(o)
                if forward< -470 and forward> -1300 and math.abs(side)<300 then tail=tail+1 end
            end
        end
    end
    if p.incoming and not warning then warning=tick end
    for _,a in ipairs(s.airMissiles) do
        if a.ally then
            assert(not s.targets[a.target].unmarked)
            allyFire=true
            if a.source==s.wingman then wingFire=true end
        elseif a.player then
            assert(warning and tick-warning>=96 and s.targets[a.source].sector==s.interceptor)
            launch=launch or tick
            if not previous or previous~=s.nextPass then
                assert(s.nextPass==tick+2160 and (not previous or tick>=previous))
                previous=s.nextPass
            end
            threat=true
        else
            assert(s.friends[a.target].role=="guard")
            redFire=true
        end
    end
    if s.feed[1] and s.feed[1].ally then blueKill=true end
    for i=1,4 do assert(s.friends[i].y<2250) end
    if tick==1920 then assert(p.damage==24) end
end
assert(wingFire and redFire and allyFire and threat and blueKill)
assert(p.score>=200 and p.damage>0 and p.damage<100)
assert(tail>=1)
onWing()
print("Regional engagements, ally damage/credit, head-on merge and pursuit passed",tail,p.damage,p.score)
for _,o in ipairs(s.targets) do
    if o.sector=="bay" and o.health>0 then w.damage(p,o,10,"player") end
end
for i=1,125 do step() end
assert(s.interceptor and s.interceptor~="bay")
for _,o in ipairs(s.targets) do
    if o.health>0 and o.role=="guard" then
        assert((o.tactic=="headOn" or o.tactic=="six")==(o.sector==s.interceptor))
    end
end
start()
for i=1,1920 do
    step({s=i>launch and i<=launch+180})
end
assert(p.damage==0 and p.incoming and p.incoming<s.tick,"evasive break failed")
start()
for i=1,1840 do
    local x,y,z=wing.x,wing.y,wing.z
    step({q=i<310,shift=i<560})
    assert((wing.x-x)^2+(wing.y-y)^2+(wing.z-z)^2<36,"wingman teleported")
end
onWing(16)
local c=AC6Camera.view(p,1)
local x,y,z=wing.x-p.x,wing.y-p.y,wing.z-p.z
local h=math.sqrt(x*x+z*z)
local length=math.sqrt(x*x+y*y+z*z)
c.x,c.y,c.z=p.x,p.y,p.z
c.fx,c.fy,c.fz=x/length,y/length,z/length
c.rx,c.ry,c.rz=z/h,0,-x/h
c.ux,c.uy,c.uz=-y/length*z/h,h/length,y/length*x/h
d.begin() w.world(p,c) w.hud(p,c) AC6Radar.hud(p) d.finish()
assert(active("hud_w_garuda2") and active("hud_w_wingman"))
for _,model in ipairs({"ac130","ah64","f4e","f16"}) do
    local target
    for _,o in ipairs(s.targets) do if o.model==model then target=o break end end
    target.x,target.y,target.z=p.x+450*c.fx,p.y+450*c.fy,p.z+450*c.fz
    s.selected=target
    d.begin() w.hud(p,c) d.finish()
    assert(active("hud_w_"..model))
    assert(w.damage(p,target,12,"ally"))
    d.begin() AC6Radar.hud(p) d.finish()
    assert(active("hud_r_"..model))
end
print("Evasion, flight handoff, wingman station keeping, callsign and contact labels passed")

-- Spawn the real eight-plane flight and let them close without teleporting.
start()
s.friends,s.targets,s.remaining,s.wave,s.awaitingRetreat={},{},0,2,true
s.finale={phase="film"}
AC6Finale.afterFilm(s)
s.finale.time=7199
AC6Finale.step(s,p)
assert(#s.targets==8)
local jet=s.targets[1]
local startX=jet.x
step()
for _,o in ipairs(s.targets) do assert(o.tactic=="pursue") end
for i=1,360 do step() end
assert(jet.x>startX+1000)
local function incoming(dir)
    -- Same target ID, separate contact table as in a co-op view.
    return {target={id=jet.id},x=jet.x-1240,y=jet.y,z=jet.z,
        fx=dir,fy=0,fz=0,kind=1,speed=1450,lit=true}
end
local function think()
    s.tick=s.tick+1
    AC6CombatAI.step(s,b,p)
end
s.shots={incoming(-1)}
for i=1,12 do think() end
assert(jet.tactic=="pursue")
s.shots={incoming(1)}
for i=1,12 do think() end
assert(jet.tactic=="evade")
local vx,vz=jet.vx,jet.vz
s.shots={}
for i=1,120 do think() end
assert(math.abs(vx*jet.vz-vz*jet.vx)>60000)
for i=1,70 do think() end
assert(jet.tactic~="evade" and s.tick<jet.recover)
local fired=false
for i=1,4200 do
    step()
    for _,missile in ipairs(s.airMissiles) do
        if missile.player and s.targets[missile.source].sector=="strigon" then fired=true end
    end
end
assert(fired,"Strigon never attacked the player")
print("Strigon pursuit, closing threat, finite break, recovery and live fire passed")

-- Exercise the actual solo failure transition on an incoming hit.
local stepBefore=w.step
function w.step(p,...) live=p return stepBefore(p,...) end
run(2)
local world=live.weapons
live.damage=96
world.airMissiles={{player=true,source=16,target=0,x=live.x+24,y=live.y,z=live.z,
    ox=live.x+1024,oy=live.y,oz=live.z,
    dx=-1,dy=0,dz=0,speed=510,travel=1000}}
run(2)
assert(live.damage==100 and AC6Crash.active and active("crash/failed"))
OnExit()
print("Lethal AI missile reached the normal single-player crash transition")
""")
