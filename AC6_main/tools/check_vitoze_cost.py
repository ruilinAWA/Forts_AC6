"""Count actual control calls in the north-up ESM view and the rotating airport.
Run with --baseline <old AC6 directory> or --release to compare versions.
"""
from pathlib import Path
import argparse
import os

root = Path.cwd()
parser = argparse.ArgumentParser()
parser.add_argument('--baseline', type=Path)
parser.add_argument('--release', action='store_true')
args = parser.parse_args()
exec((root/'tools/check_render.py').read_text(encoding='utf8').split('scene = """')[0])
if args.baseline:
    os.chdir(args.baseline)
exec(fixture.replace('Load(true)', 'changes,swaps=0,0\n'+native+'\nLoad(true)').replace('1280 screenH=720','1067 screenH=600'))
lua.globals().baseline=bool(args.baseline)
lua.execute("""
local D,V,G,C,R=AC6Draw,AC6Vitoze,AC6Brillante,AC6Camera,AC6Radar
local function series(name,mode,disable)
    local p={score=800,remainingTicks=127000}
    V.reset(p) AC6Weapons.reset(p) C.reset() C.scene=V
    p.runway,p.gear,p.y,p.speed=nil,nil,4031,951
    local s=p.weapons
    s.stations[1].health=0
    if disable then s.stations=nil end
    s.radar=mode
    local shown,total,states,rebind,peak=0,0,0,0,0
    local N=151
    for i=1,N do
        p.x,p.z=G.point(246+i*.066,237-i*.053)
        p.heading=47+i*.15
        s.tick=17050+2*i
        D.begin()
        calls,changes,swaps=0,0,0
        local before=serial
        if mode==0 then
            local a,b,r=.46,-.44,i*.026
            local u,v,c,h=math.sin(a),math.cos(a),math.cos(b),math.sin(b)
            local m,n=math.sin(r),math.cos(r)
            p.x,p.y,p.z=-1130,820,i*2-840
            p.rx,p.ry,p.rz=v*n+u*h*m,-c*m,-u*n+v*h*m
            p.fx,p.fy,p.fz=u*c,h,v*c
            p.ux,p.uy,p.uz=v*m-u*h*n,c*n,-u*m-v*h*n
            local cam=C.view(p,1)
            D.landCached(cam,false,nil,s.stations)
            local q,line,stamp= D.landView(cam)
            D.beginGround()
            AC6Airfield.draw(cam,false,q,line,stamp)
            D.endGround() D.landDone()
        else
            R.hud(p,false,3,1/60)
        end
        D.finish()
        if i>1 then
            local sum=calls+changes+swaps+serial-before
            shown=shown+D.worldCount()
            total=total+sum
            states=states+changes
            rebind=rebind+swaps
            peak=math.max(peak,sum)
        end
    end
    local n=N-1
    print(string.format("%s   sprites %.1f   writes %.1f (peak %d)   SetSpriteState %.1f   binds %.1f",
        name,shown/n,total/n,peak,states/n,rebind/n))
    return {states=states/n,sprites=shown/n,writes=total/n,peak=peak,binds=rebind/n}
end
local airport=series("airport",0)
local scope=series("scope  ",1)
local dry=series("map dry",2,true)
local live=series("map ESM",2)
local overview=series("overall",3)
if not baseline then
    -- Keep art present while holding the same moving routes well below
    -- the pre-optimization write counts (1470, 595 and 1348 respectively).
    assert(airport.sprites>100 and airport.writes<750 and airport.binds<100)
    assert(scope.sprites>40 and scope.writes<180 and scope.states<1)
    assert(live.sprites>dry.sprites+20 and live.states<1 and live.binds<20)
    assert(live.writes<200 and live.peak<1200 and overview.writes<5)
end
-- Exercise a cold 1 -> 2 -> 3 -> 1 cycle after a completed briefing.
-- Match a flight over overlapping transmitters as well as the runway.
local function switching()
    local p={score=0,remainingTicks=144000}
    V.reset(p) AC6Weapons.reset(p) C.reset() C.scene=V
    local s=p.weapons
    AC6Settings.instruments=1
    for i=1,180 do
        local before=D.capacity()
        D.prepareVitoze(true)
        assert(D.capacity()-before<=12)
    end
    local initial=serial
    local peak=0
    for i=1,2 do
        if i==2 then
            p.runway,p.gear,p.y,p.speed=nil,nil,4031,951
            p.x,p.z=G.point(246,237)
            s.stations[1].health=0
            C.reset()
        end
        for _,mode in ipairs({1,2,2,3,1,2,3,1}) do
            s.radar=mode
            AC6Weapons.step(p,{},V)
            D.begin()
            local cam=C.view(p,1)
            V.draw(cam,false,p)
            AC6Weapons.world(p,cam)
            D.jet(p,cam)
            C.hud(p,cam,1)
            AC6Weapons.hud(p,cam)
            R.hud(p,cam.alert,cam.scopeLevel,1/60)
            D.finish()
            peak=math.max(peak,D.count())
            assert((active("bay/vitoze/overview")~=nil)==(mode==3))
            assert(serial==initial,mode..' allocated to '..D.count())
        end
    end
    print("Runway and LV.02, no in-flight allocation, peak slots",peak)
end
if not baseline then switching() end
""")
