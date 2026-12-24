"""Replay northern M02 bomber passes. Count Forts calls per pass, not synthetic FPS."""
from pathlib import Path
import os, sys
root=Path.cwd()
exec((root/'tools/check_render.py').read_text(encoding='utf8').split('scene = """')[0])
if '--baseline' in sys.argv: os.chdir(sys.argv[sys.argv.index('--baseline')+1])
exec(fixture.replace('Load(true)','changes,swaps=0,0\n'+native+'\nLoad(true)').replace('1280 screenH=720','1067 screenH=600'))
lua.globals().baseline='--baseline' in sys.argv
lua.execute("""
local D,V,C,W,R=AC6Draw,AC6Vitoze,AC6Camera,AC6Weapons,AC6Radar
local function test(name,n,roll,pitch,map)
    local p={score=800,remainingTicks=112000}
    V.reset(p) W.reset(p) C.reset() C.scene=V
    local s=p.weapons
    s.targets,s.radar={},map
    p.runway,p.gear,p.speed,p.x,p.y,p.z=nil,nil,920,2200,4010,52800
    for j=1,n do
        s.targets[j]={id=j,kind="air",model="b52",raidPlane=true,required=true,health=4,maxHealth=4,
            visible=true,physical=true,vx=100,vy=0,vz=-190}
    end
    local N=181
    local stats={}
    for i=0,N do
        local r,a,b=i*roll,math.pi-.24,pitch+.072*math.sin(i*.029)
        local u,v,c,h=math.sin(a),math.cos(a),math.cos(b),math.sin(b)
        local m,k=math.sin(r),math.cos(r)
        p.rx,p.ry,p.rz=v*k+u*h*m,-c*m,-u*k+v*h*m
        p.fx,p.fy,p.fz=u*c,h,v*c
        p.ux,p.uy,p.uz=v*m-u*h*k,c*k,-u*m-v*h*k
        p.z=p.z-7
        for j,o in ipairs(s.targets) do
            local d=2720-14.5*i+(j-1)*188
            local side=math.floor(j/2)*(j%2==0 and 372 or -372)
            o.x=p.x+p.fx*d+v*side
            o.y=p.y+p.fy*d+45*(j-1)
            o.z=p.z+p.fz*d-u*side
            o.vx=160*math.sin(i*.011+j*.27)
            o.vz=-math.sqrt(220^2-o.vx^2)
        end
        s.tick=24000+2*i
        local function reset() calls,changes,swaps=0,0,0 end
        local function record(layer)
            local a=stats[layer] or {calls=0,states=0,binds=0,peak=0}
            if i>1 then
                a.calls=a.calls+calls+changes
                a.states=a.states+changes
                a.binds=a.binds+swaps
                a.peak=math.max(a.peak,changes+swaps)
            end
            stats[layer]=a
            reset()
        end
        D.begin()
        local cam=C.view(p,1)
        reset()
        V.draw(cam,false,p)
        record("terrain")
        local before=D.worldCount()
        W.world(p,cam)
        if n>0 and not baseline then assert(D.worldCount()>before,i) end
        record("air")
        D.jet(p,cam)
        C.hud(p,cam,1)
        W.hud(p,cam)
        record("HUD")
        R.hud(p,cam.alert,cam.scopeLevel,1/60)
        record("radar")
        D.finish()
    end
    for _,layer in ipairs({"terrain","air","HUD","radar"}) do
        local a=stats[layer]
        print(string.format("%s %s: %.1f writes, %.1f states, %.1f binds, peak %d changes",
            name,layer,a.calls/(N-1),a.states/(N-1),a.binds/(N-1),a.peak))
    end
    if not baseline then
        assert(stats.air.states==0, name)
        assert(stats.air.binds/(N-1)<18 and stats.air.calls/(N-1)<115,name)
    end
    return stats
end
local single=test("single",1,0,-.05,1)
local group=test("four",4,.026,-.45,2)
local bank=test("steep",4,.03,-.93,1)
""")
