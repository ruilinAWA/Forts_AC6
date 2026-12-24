"""Repeatable simulated sorties with a fixed input and an isolated flight scene."""
from pathlib import Path
import os,sys
base=Path("tools/check.py").read_text(encoding="utf8").split("tex={}")[0]
if "--release" in sys.argv: os.chdir("../.build/AC6_main")
if "--baseline" in sys.argv: os.chdir(sys.argv[sys.argv.index("--baseline")+1])
exec(base)
g.baseline="--baseline" in sys.argv
lua.execute("""
local V,W=AC6Vitoze,AC6Weapons
local clear={shot=function() return 1 end}
local function shot(mode,aspect,range,offset,carrier,model,rise)
    local p={score=0,practice=true}
    V.reset(p) W.reset(p)
    p.runway,p.gear,p.y,p.speed=nil,nil,4000,carrier
    local s=p.weapons
    local a,b=math.rad(aspect),math.rad(offset)
    local speed=model=="b52" and 220 or 265
    local t={model=model,role=model~="b52" and "escort" or nil,id=1,health=4,maxHealth=4,
        kind="air",raidPlane=true,x=range*math.sin(b),y=p.y,z=range*math.cos(b),
        vx=speed*math.sin(a),vy=rise,vz=speed*math.cos(a)}
    s.targets[1],s.mode=t,mode
    for i=1,32 do W.step(p,{},clear) end
    assert(t.locked)
    W.step(p,{launch=mode},clear)
    local m=s.shots[1]
    assert(m and m.target==t)
    local miss=range
    while #s.shots>0 do
        t.x,t.y,t.z=t.x+t.vx/120,t.y+t.vy/120,t.z+t.vz/120
        W.step(p,{},clear)
        miss=math.min(miss,math.sqrt((t.x-m.x)^2+(t.y-m.y)^2+(t.z-m.z)^2))
    end
    return t.health<4,math.floor(miss+.5)
end
for mode=1,2 do
    local total,hits=0,0
    local ranges=mode==1 and {900,1500,2250} or {1500,3000,5800}
    for _,aspect in ipairs({0,45,90,135,180}) do
        local n,h=0,0
        local errors={}
        for _,offset in ipairs({0,-15,15}) do
            for _,carrier in ipairs({340,810}) do
                for _,model in ipairs({"b52","mir"}) do
                    for _,range in ipairs(ranges) do
                        local ok,miss=shot(mode,aspect,range,offset,carrier,model,model=="b52" and 0 or 22)
                        n=n+1
                        if ok then h=h+1 else errors[#errors+1]=tostring(miss) end
                    end
                end
            end
        end
        total,hits=total+n,hits+h
        print(mode,aspect,h,n,table.concat(errors,","):sub(1,56))
        if not baseline then assert(h>=27,aspect) end
    end
    print("Total",mode,hits,total)
    if not baseline then assert(hits>=155 and hits<total) end
end

-- The regular valley update also turns the bombers towards waypoints
-- and lets escort pilots break and climb while a shot is in flight.
for mode=1,2 do
    for _,model in ipairs({"b52","mir"}) do
        local hits,runs,breaks=0,0,0
        for _,heading in ipairs({0,45,90,135,180,225,270,315}) do
            for _,range in ipairs(mode==1 and {1200,1800,2250} or {2000,3400,5500}) do
                local p={score=0}
                V.reset(p) W.reset(p)
                local s=p.weapons
                p.x,p.y,p.z,p.speed=0,4050,24300,630
                p.runway,p.gear=nil,nil
                local t=s.targets[model=="b52" and 1 or 2]
                s.targets,s.mode={t},mode
                s.stations={}
                local a=math.rad(heading)
                local v=model=="b52" and 220 or 240
                t.id,t.x,t.y,t.z=1,p.x,p.y,p.z+range
                t.vx,t.vy,t.vz=v*math.sin(a),0,v*math.cos(a)
                t.homeY,t.ax,t.az=p.y,t.x+t.vx*65,t.z+t.vz*65
                for j=1,32 do W.step(p,{},V) end
                if t.locked then
                    runs=runs+1
                    W.step(p,{launch=mode},V)
                    assert(s.shots[1].target==t)
                    for i=1,W.lifeTicks[mode] do
                        W.step(p,{},V)
                        if #s.shots==0 then break end
                    end
                    if t.health<t.maxHealth then hits=hits+1 end
                    if t.recover then breaks=breaks+1 end
                end
            end
        end
        print("M02",mode,model,hits,runs,breaks)
        assert(runs==24 and (model=="b52" or breaks==24))
        if not baseline then assert(hits>=20) end
    end
end
""")
