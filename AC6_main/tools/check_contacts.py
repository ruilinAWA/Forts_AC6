"""Mission 01 sight memory, movement, deployment and Nimbus targeting."""
from pathlib import Path
import os, sys
base=Path('tools/check.py').read_text().split("snap('launch')")[0]
if '--release' in sys.argv: os.chdir('../.build/AC6_main')
exec(base)
lua.execute("""
local W,F,D,B=AC6Weapons,AC6Finale,AC6Draw,AC6Bay
local p={score=0}
B.reset(p)
W.reset(p)
local s=p.weapons
local wing=s.friends[s.wingman]
local v=wing.vx
local function follow()
    p.x=p.x+p.fx*p.speed*AC6Flight.speedScale/120
    p.z=p.z+p.fz*p.speed*AC6Flight.speedScale/120
    W.step(p,{},B)
end
p.speed=p.speed+230
for i=1,48 do follow() assert(math.abs(wing.vx-v)<.001) end
follow()
assert(wing.vx>v and wing.vx-v<1.4)
local patrols={}
for _,o in ipairs(s.friends) do
    if o.role=="guard" then patrols[o.sector]=(patrols[o.sector] or 0)+1 end
end
for _,area in ipairs({"west","east","north","bay"}) do assert(patrols[area]==3) end
local t=s.targets[19]
t.x,t.y,t.z=p.x,p.y,p.z+2000
t.unmarked=false
for i=1,25 do follow() end
assert(t.role=="guard" and t.tactic and t.tactic~="formation")
s.remaining,s.wave,s.awaitingRetreat=0,2,true
s.finale={phase="film"}
F.afterFilm(s)
for _,time in ipairs({34,70}) do
    s.finale.time=time*120-1
    F.step(s,p)
    local g=s.finale.zones[1]
    local ally=s.friends[g.patrol]
    assert(ally.role=="guard" and ally.sector==(time==34 and "west" or "east"))
    assert(g.x==ally.x+6.5*ally.vx and g.z==ally.z+6.5*ally.vz)
end

local function camera(dir)
    return {x=p.x,y=p.y,z=p.z,fx=0,fy=0,fz=dir,rx=dir,ry=0,rz=0,ux=0,uy=1,uz=0}
end
local function radar(mode)
    D.begin()
    s.radar=mode
    AC6Radar.hud(p)
    D.finish()
    for _,o in pairs(controls) do
        if o.show and o.file and o.file:find("hud_r_jet") and o.color[1]==47 and o.color[2]==240 then
            return o.color[4]
        end
    end
end
for mode=1,2 do
    B.reset(p)
    W.reset(p)
    s=p.weapons
    s.remaining,s.wave,s.awaitingRetreat=0,2,true
    s.finale={phase="film"}
    F.afterFilm(s)
    s.finale.time=7199
    F.step(s,p)
    local a,b=s.targets[#s.targets-7],s.targets[#s.targets-6]
    assert(a.stealthBit==1 and b.stealthBit==2)
    s.mode,s.targets,s.friends,s.selected=mode,{a,b},{},nil
    s.finale.zones={}
    p.fx,p.fy,p.fz,p.rx,p.ry,p.rz,p.ux,p.uy,p.uz=0,0,1,1,0,0,0,1,0
    for i,o in ipairs(s.targets) do
        o.id,o.role,o.vx,o.vy,o.vz=i,nil,0,0,0
        o.x,o.y,o.z=p.x,p.y,p.z+900
    end
    b.x,b.health=p.x+400,0
    local function run(n) for i=1,n do W.step(p,{},B) end end
    s.camera=camera(-1)
    run(10)
    assert(not a.lastSeen and not s.selected and not a.ahead and a.physical)
    for i=1,3 do assert(not radar(i)) end
    s.camera=camera(1)
    run(70)
    assert(s.selected==a and a.locked and radar(1)==255)
    s.camera=camera(-1)
    run(300)
    for i=1,3 do assert(radar(i)==128) end
    assert(s.selected==a and a.locked)
    s.camera=camera(1)
    run(1)
    assert(radar(1)==255)
    s.camera=camera(-1)
    b.health,b.stealthBit=5,nil
    run(599)
    assert(a.locked and s.selected==a)
    run(1)
    assert(not a.lastSeen and not a.locked and not a.secondary and not a.visible and s.selected==b)
    run(65)
    assert(b.locked and #s.salvo==1 and s.salvo[1]==b)
end
""")
print("Wing delay, independent flights, patrol strikes, 3 radar modes, re-sighting and MSSL/XMA4 transfer at tick 600 passed")
