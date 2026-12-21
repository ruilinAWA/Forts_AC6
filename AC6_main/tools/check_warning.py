"""Check local threat selection, scope graphics and warning stream lifetime."""
from pathlib import Path
import os, sys
from radio_media import measure

base=Path("tools/check.py").read_text().split("tex={}")[0]
if "--release" in sys.argv:
    os.chdir("../.build/AC6_main")
exec(base)
lua.execute("""
local D,A,C,R=AC6Draw,AC6Music,AC6Camera,AC6Radar
local p={score=0,client=2,sortie=4}
AC6Bay.reset(p)
AC6Weapons.reset(p)
local s=p.weapons
local ox,oz=p.x,p.z
p.fx,p.fz,p.heading=0,1,0
local enemy={health=1,x=ox,z=oz+1601,kind="air"}
s.targets,s.friends,s.selected={enemy},{},nil
local files,playing,paused,vol={},{},{},{}
function StartStream(file,gain)
    local id=#files+1
    files[id],playing[id],vol[id]=file,true,gain
    return id
end
function StopStream(id)
    assert(playing[id])
    playing[id]=nil
    OnStreamComplete(id,false)
end
function PauseStream(id,state) paused[id]=state end
function AdjustStreamVolume(id,dt,v) vol[id]=v end
AC6Settings.fxMode,AC6Settings.fxVolume=1,70
local function frame(zoom,tone,expected)
    local cam=C.view(p,1)
    D.begin() C.hud(p,cam,1) R.hud(p,cam.alert,cam.scopeLevel) D.finish()
    assert(cam.scopeLevel==zoom and cam.missileLevel==tone)
    assert(cam.missileAlert==(tone~=nil))
    if s.radar==1 then
        assert(zoom==2 or zoom==3)
        local suffix=zoom==2 and "" or "_wide"
        assert(active((cam.alert and "hud_r_alert_scope" or "hud_r_scope")..suffix))
    end
    A.weaponState(s,cam.missileLevel,p.incoming)
    if not expected then assert(not next(playing)) return end
    local id=next(playing)
    assert(id and not next(playing,id) and files[id]=="./media/weapons/"..expected..".mp3")
    return id
end
frame(3)
enemy.z=oz+1600 frame(2)
enemy.kind="ground" frame(3)
enemy.kind="air" enemy.stealthBit=1 frame(3)
enemy.lastSeen=s.tick frame(2)
enemy.lastSeen=s.tick-AC6Weapons.trackTicks frame(3)
enemy.health=0
p.incoming=s.tick+8
local lock=frame(3,nil,"tracked")
assert(frame(3,nil,"tracked")==lock)
local a={x=ox,z=oz-1700,y=p.y,player=true,dx=0,dz=1,target=2,sortie=4}
s.airMissiles={a}
local distant=frame(3,3,"inbound3")
assert(not playing[lock])
p.incoming=nil
a.z=oz-1600
local middle=frame(2,2,"inbound2")
assert(not playing[distant])
a.z=oz-601 assert(frame(2,2,"inbound2")==middle)
a.z=oz-600
local urgent=frame(2,1,"inbound1")
assert(not playing[middle])
a.z=oz+450 assert(frame(2,1,"inbound1")==urgent)
local rear={x=ox,z=oz-510,y=p.y,player=true,dx=0,dz=1,target=2,sortie=4}
s.airMissiles[2]=rear
assert(frame(2,1,"inbound1")==urgent)
a.z=oz+2000
for m=2,3 do
    s.radar=m
    assert(frame(2,1,"inbound1")==urgent)
end
s.radar=1
A.pauseFlight(true) assert(paused[urgent])
A.pauseFlight(false) assert(not paused[urgent])
AC6Settings.fxVolume=32 A.apply("fxVolume") assert(vol[urgent]==.32)
rear.target=1 frame(3,3,"inbound3")
rear.target=2 rear.sortie=3 frame(3,3,"inbound3")
rear.sortie=4 rear.ally=true frame(3,3,"inbound3")
rear.ally=false rear.player=false frame(3,3,"inbound3")
a.z=oz-602
local id=frame(2,2,"inbound2")
playing[id]=nil OnStreamComplete(id,false)
assert(frame(2,2,"inbound2")~=id)
AC6Settings.fxVolume=0 frame(2,2)
AC6Settings.fxVolume=70 frame(2,2,"inbound2")
s.airMissiles={} frame(3)
p.incoming=s.tick-1 frame(3)
p.incoming=s.tick+8 frame(3,nil,"tracked")
A.stop() assert(not next(playing))
-- Follow one fixed missile marker during a zoom, independently of the
-- aircraft that triggers it. Check both directions and mid-zoom reversal.
s.shots={{kind=1,x=ox+1200,z=oz,fx=0,fz=1}}
enemy.stealthBit,enemy.health,enemy.z=nil,1,oz+1700
local function marker(dt)
    local zoom=R.threat(p)
    D.begin() R.hud(p,false,zoom,dt) D.finish()
    local o=assert(active("hud_r_missile0"))
    return o.pos.x
end
local far=marker(nil)
enemy.z=oz+1400
local before=far
for i=1,60 do
    local x=marker(1/60)
    assert(x>=before and x-before<=4)
    if i==12 then
        assert(active("hud_r_range") and x>far)
        assert(marker(0)==x)
    end
    before=x
end
assert(active("hud_r_scope") and not active("hud_r_range"))
local close=before
assert(close-far>40)
enemy.z=oz+1700
for i=1,57 do assert(marker(1/30)==close) end
for i=1,90 do assert(marker(0)==close) end
enemy.z=oz+1600 assert(marker(1/30)==close)
enemy.z=oz+1601
for i=1,60 do assert(marker(1/30)==close) end
for i=1,30 do
    local x=marker(1/30)
    assert(x<=before and before-x<=7)
    before=x
end
assert(before==far and active("hud_r_scope_wide"))
enemy.z=oz+1400
for i=1,6 do marker(1/30) end
local midway=marker(0)
assert(midway>far and midway<close)
enemy.z=oz+1700
assert(marker(1/60)>=midway)
for i=2,120 do marker(1/60) end
assert(marker(0)==close)
for i=1,60 do marker(1/60) end
assert(marker(0)==far)
""")
for key,expected in (("tracked",-25),("inbound1",-21),("inbound2",-23.5),("inbound3",-25.5)):
    level,peak=measure("-i",Path("media/weapons")/(key+".mp3"))
    assert abs(level-expected)<.6 and peak<-2,(key,level,peak)
print("Two smooth scope scales, reversals, three inbound tones, track filtering, priority, audio and pause passed")
