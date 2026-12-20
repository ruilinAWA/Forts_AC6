"""Check the real flight instruments and two independent death streams."""
from pathlib import Path
from PIL import Image
import os,sys
base=Path('tools/check.py').read_text().split('tex={}')[0]
if '--release' in sys.argv:os.chdir('../.build/AC6_main')
exec(base)
with Image.open('media/hud_r_scope.png') as normal,Image.open('media/hud_r_alert_scope.png') as alert:
    assert normal.size==alert.size
    for point in [(72,324),(270,600),(594,621)]:
        assert normal.getpixel(point)==alert.getpixel(point)
    assert alert.getpixel((0,100))[0]>alert.getpixel((0,100))[1]
lua.execute("""
local b,w,d,c,r=AC6Bay,AC6Weapons,AC6Draw,AC6Camera,AC6Radar
local p={score=0}
b.reset(p) w.reset(p)
local s=p.weapons
local function draw(mode,orbit)
    local cam=c.view(p,mode)
    cam.mix=orbit and 1 or 0
    d.begin() c.hud(p,cam,mode) w.hud(p,cam) r.hud(p,cam.alert) d.finish()
    return cam.alert
end
local function shot(client,sortie)
    return {x=p.x+600,y=p.y,z=p.z,dx=-1,dy=0,dz=0,player=true,target=client,sortie=sortie}
end
p.incoming=s.tick+8
assert(not draw(1) and active('hud_w_caution') and not active('hud_alert_warning'))
s.airMissiles={shot(0),shot(0)}
p.highG,p.autoPilot=true,true
for _,mode in ipairs({1,2,3}) do
    assert(draw(mode) and active('hud_alert_warning') and not active('hud_w_caution'))
    assert(active(mode==1 and 'hud_alert_simple' or 'hud_alert_full'))
    assert(active('hud_r_alert_scope') and active('hud_r_alert_destroyed'))
    assert(active('hud_w_alert_mssl') and active('hud_w_alert_ready'))
    assert(active('hud_w_alert_level') and active('hud_w_alert_high_g'))
    assert(not active('hud_r_scope') and not active('hud_w_mssl'))
    if mode~=1 then assert(active('vee').color[1]==255) end
end
s.mode=2
table.remove(s.airMissiles)
s.awaitingRetreat=true
assert(draw(1,true) and active('hud_alert_orbit_retreat') and active('hud_w_alert_xma4'))
s.awaitingRetreat=false
for i=2,3 do
    s.radar=i assert(draw(1) and active('hud_r_alert_mission'))
    for _,o in pairs(controls) do
        if o.show and o.file=='./media/solid.png' and o.size.x>200 and o.size.y>200 then
            error("unexpected map fill")
        end
    end
end
s.radar=1
s.airMissiles={}
p.incoming=nil
assert(not draw(2) and active('hud_full') and active('hud_r_scope') and active('hud_w_xma4'))
assert(not active('hud_alert_warning') and active('vee').color[1]<150)
p.client,p.sortie=2,3
local friend=shot(2,3) friend.ally=true
local ground=shot(2,3) ground.player=false
s.airMissiles={shot(1,3),shot(2,2),friend,ground}
assert(not draw(1))
s.airMissiles[5]=shot(2,3)
assert(draw(1))
local streams={}
local started=0
function Log(s) assert(s:find('playing'),s) end
function StartStream(file,volume)
    started=started+1
    streams[started]={file,volume}
    return started
end
function StopStream(id) streams[id]=nil OnStreamComplete(id,false) end
AC6Settings.fxVolume,AC6Settings.musicVolume=30,80
local e=AC6Crash.event(p.x,p.y,p.z,p.fx,p.fz,true)
AC6Crash.start(e,false)
assert(streams[1][1]=='./media/impact.mp3' and streams[2][1]=='./media/gameover_1.mp3')
assert(math.abs(streams[1][2]-.285)<.001 and math.abs(streams[2][2]-.8)<.001)
AC6Crash.draw(0)
assert(active('crash/fire0') and active('crash/failed') and not active('hud_alert_warning'))
for i=1,65 do AC6Crash.draw(1/60) end
assert(active('crash/smoke0') and not active('crash/wave') and started==2)
StopStream(1) assert(streams[2] and AC6Music.playing())
StopStream(2) assert(started==2 and not AC6Music.playing())
AC6Settings.fxVolume=0
AC6Music.failure()
assert(started==3 and streams[3][1]=='./media/gameover_1.mp3')
AC6Music.startMatch()
assert(not streams[3] and streams[4][1]:find('/music/1.mp3'))
AC6Crash.stop() OnExit()
""")
print('Missile filtering, overlapping threats, radar, camera modes, destruction and simultaneous audio passed')
