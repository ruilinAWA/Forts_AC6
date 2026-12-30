"""Exercise sortie setup, terrain contacts and live missile hits at 120 Hz."""
from pathlib import Path
import os,sys
base=Path('tools/check.py').read_text().split('tex={}')[0]
if '--release' in sys.argv:os.chdir('../.build/AC6_main')
exec(base)
lua.execute("""
local w,b,m,f=AC6Weapons,AC6Bay,AC6Menu,AC6Flight
local sky={shot=function() return 1 end}
local function start(level)
    local p={score=0}
    b.reset(p)
    w.reset(p)
    m.level,m.weapon=level,1
    m.configure(p)
    return p,p.weapons
end
local function clear(s)
    s.friends,s.targets,s.wingman,s.selected={},{},nil,nil
end
for level,row in ipairs({{24,800,99,40},{24,800,99,40},{46,800,99,40},{82,720,89,36},{100,600,74,30}}) do
    local p,s=start(level)
    local function stock()
        assert(s.gunAmmo==row[2] and s.racks[1].ammo==row[3] and s.racks[2].ammo==row[4])
        assert(s.racks[1].delay==(level==5 and 600 or 480))
        assert(s.racks[2].delay==(level==5 and 1200 or 960))
    end
    stock()
    for _,o in ipairs(s.targets) do
        if o.model=="b52" then assert(o.health==4) end
    end
    AC6Mission.nextWave(p,s)
    assert(s.targets[#s.targets].health==3)
    w.respawn(p)
    s=p.weapons
    stock()
    clear(s)
    for mode=1,2 do
        w.step(p,{launch=mode},sky)
        local r=s.racks[mode]
        assert(r.ammo==row[2+mode]-1 and r[1]==r.delay)
        for i=1,r.delay-1 do w.step(p,{},sky) end
        assert(r[1]==1 and not s.loaded[w.station(r,1)])
        w.step(p,{},sky)
        assert(r[1]==0 and s.loaded[w.station(r,1)])
    end
    w.step(p,{tap=true},sky)
    assert(s.gun==15 and s.gunAmmo==row[2]-(level<=2 and 0 or 1))
    AC6Sortie.start()
    s.wave,s.remaining,s.awaitingRetreat=2,0,true
    AC6Sortie.advance(p,1)
    local saved=AC6Sortie.restore(false)
    assert(saved.weapons.level==level and saved.weapons.racks[2].ammo==row[4]-1)
    assert(saved.weapons.racks[1].delay==s.racks[1].delay and saved.easyFlight==p.easyFlight)
    s.gunAmmo,s.gun=0,0
    w.step(p,{tap=true},sky)
    assert((s.gun>0)==(level<=2))
    local n=0
    repeat
        s.airMissiles={{player=true,target=0,source=2,x=p.x+5,y=p.y,z=p.z,
            ox=p.x+405,oy=p.y,oz=p.z,dx=-1,dy=0,dz=0,speed=500,travel=400}}
        w.step(p,{},sky)
        n=n+1
        assert(p.damage==math.min(n*row[1],100))
    until p.damage>=100
    print("Level",level,"hits to destroy",n)
end
for level=1,2 do
    local p,s=start(level)
    p.speed=108
    for i=1,35 do f.step(p,{ctrl=true},1/120) end
    assert(p.stalled==(level==2) and (p.sink>0)==(level==2))
    assert((p.fy<-.1)==(level==2))
    AC6Draw.begin() AC6Camera.hud(p,AC6Camera.view(p,3),3) AC6Draw.finish()
    assert((active("hud_stall")~=nil)==(level==2))
    if level==1 then
        for i=1,40 do f.step(p,{s=true,ctrl=true},1/120) end
        assert(p.fy>.15)
    end
    for _,pt in ipairs({{3800,0,-300},{3800,0,7700},{4880,564,13400}}) do
        p,s=start(level)
        p.x,p.y,p.z=pt[1],pt[2]+12,pt[3]
        p.fx,p.fy,p.fz,p.rx,p.ry,p.rz,p.ux,p.uy,p.uz=0,-.8,.6,1,0,0,0,.6,.8
        p.score,p.damage=1000,24
        local hit=false
        for i=1,90 do
            hit=b.step(p,{},1/120)
            if hit then break end
        end
        assert(hit==(level==2))
        if not hit then
            assert(p.fy>0 and p.y>pt[2]+12 and p.trackY>0)
            assert(p.weapons==s and p.score==1000 and p.damage==29)
            assert(math.abs(p.fx*p.rx+p.fy*p.ry+p.fz*p.rz)<1e-6)
        end
    end
end
local p=start(1)
for i=1,600 do
    f.step(p,{ctrl=true},1/120)
    assert(p.speed>=220)
end
assert(p.speed==220 and p.command==0 and p.throttle==0)
f.step(p,{},1/120)
assert(p.speed>220)
p.speed=214
f.step(p,{ctrl=true},1/120)
assert(p.speed>=214 and p.command==0)
p.x,p.y,p.z,p.damage=3800,1,-300,95
assert(b.step(p,{},1/120) and p.damage==100)
p=start(1)
p.x,p.y,p.z=1700,90,0
assert(b.step(p,{},1/120),"bridges remain solid")
for _,trial in ipairs({{1,1000,20},{1,1500,20},{2,1000,10},{2,1500,15},{2,2000,20}}) do
    local mode,metres,angle=trial[1],trial[2],math.rad(trial[3])
    local p,s=start(2)
    f.reset(p)
    clear(s)
    s.mode=mode
    local o={id=1,kind="air",model="f16",health=3,maxHealth=3,
        x=metres*math.sin(angle),y=p.y,z=metres*math.cos(angle),vx=0,vy=0,vz=0}
    s.targets={o}
    for i=1,40 do w.step(p,{},sky) end
    w.step(p,{launch=mode},sky)
    assert(s.shots[1].target==o)
    for i=1,1200 do
        w.step(p,{},sky)
        if #s.shots==0 then break end
    end
    assert(o.health==0,"missed off-axis target")
end
print("All five presets, checkpoints, reloads, stall, bounce and off-axis tests passed")
""")
