"""M02 solo flight through actual Forts callbacks and the shared Lua test harness."""
from pathlib import Path
import os, sys
base=Path('tools/check.py').read_text().split("snap('launch')")[0]
base=base.replace('AC6Menu.home=function() AC6Music.startMatch() end','')
if '--release' in sys.argv: os.chdir('../.build/AC6_main')
exec(base)
preview='--preview' in sys.argv
lua.execute("""
local step=AC6Weapons.step
function AC6Weapons.step(a,k,scene) p=a step(a,k,scene) end
function tap(...)
    for _,k in ipairs({...}) do OnKey(k,true) OnKey(k,false) run(2) end
end
M,V=AC6Menu,AC6Vitoze
-- A forward stick postpones automatic rotation without disabling the
-- throttle. Release it, then take over immediately with all three axes.
do
    local t={}
    -- At the same speed, only the final gear tick changes stall physics.
    for _,speed in ipairs({169,170,180,199,200}) do
        V.reset(t)
        t.runway,t.y,t.speed=nil,90,speed
        t.gearTime=1.64
        AC6Flight.step(t,{},0)
        assert(t.gear and t.stalled==(speed<170))
        AC6Flight.step(t,{},1/120)
        assert(t.gear and t.stalled==(speed<170))
        AC6Flight.step(t,{},1/120)
        assert(not t.gear and t.stalled==(t.speed<200))
        assert((t.sink>0)==t.stalled)
    end
    V.reset(t)
    t.speed,t.throttle=169,1
    for i=1,48 do assert(not V.step(t,{w=true,shift=true},1/120)) end
    assert(t.runway and t.speed>170 and math.abs(t.fy)<1e-8)
    assert(not V.step(t,{shift=true},1/120))
    assert(t.liftAssist and not t.runway)
    for i=1,10 do assert(not V.step(t,{e=true,a=true,s=true},1/120)) end
    assert(t.rotation and not t.liftAssist and t.fx>0 and t.ry>0 and t.fy>0)
    V.reset(t)
    t.x,t.z,t.speed=-224,880,90
    for i=1,8 do if V.step(t,{},1/120) then t.hit=true break end end
    assert(t.hit and not t.rotation)
end
run(5)
tap('enter','down','enter','up','up','enter','d')
assert(M.page=='map' and M.row==2 and active('menu/ui/zh/takeoff'))
tap('enter')
function practiceLoadout()
    assert(M.page=='hangar' and M.level==6)
    tap('enter','enter') assert(M.page=='wingplane')
    tap('enter','enter') assert(M.standby and active('menu/m02/zh/standby'))
    tap('enter') run(105,1/30)
    assert(AC6Departure.ready)
    tap('enter')
end
practiceLoadout()
run(6)
function checkSolo()
    assert(not M.page and p.mission==2 and AC6Camera.scene==V)
    local s=p.weapons
    assert(s.solo and #s.targets==0 and #s.friends==1 and s.friends[s.wingman].role=="wing")
    assert(s.objectives==0 and not s.finale and not s.support and not s.signal)
    assert(#s.airMissiles==0 and not AC6Sortie.save and not AC6Crash.active)
end
checkSolo()
assert(p.runway and p.x==0 and p.z==0 and p.speed==0 and p.heading==0)
OnKey('ctrl',true) OnKey('q',true) OnKey('s',true) OnKey('d',true)
run(28,1/30)
local joints=AC6Mesh.parts
assert(p.runway and p.speed==0 and p.z==0 and p.ry==0 and p.fy==0)
assert(joints.Rudder.angle>.41 and joints["Stabilator1"].angle>.5)
assert(joints["Flaperon-1"].angle<-.4 and joints.Brake1_1.angle>.9)
OnKey('ctrl',false) OnKey('q',false) OnKey('s',false) OnKey('d',false)
run(24,1/30)
assert(joints.Brake1_1.angle==0 and math.abs(joints.Rudder.angle)<.01)
assert(p.remainingTicks<=144000 and p.remainingTicks>143650)
assert(not active('hud_stall') and not active('hud_w_caution'))
assert(V.isLand(0,0) and not V.isLand(AC6Brillante.point(302,554)))
assert(V.shot(0,50,0,0,-60,0)>.82 and V.shot(0,50,0,0,-60,0)<.84)
assert(V.shot(-224,50,893,0,-50,0)<.13)
assert(V.shot(-224,50,893,0,0,500)==1)
local x,z=AC6Brillante.point(0,35)
assert(V.shot(x,3000,z,0,-3000,0)<.9)
assert(math.abs(V.clearance(0,0)-52*V.overview.span/516)<.01)
""")
if preview: snap('vitoze-runway')
lua.execute("""
tap('up','down','v')
AC6Settings.instruments=2
for r=1,3 do p.weapons.radar=r run(4) end
tap('v','v')
checkSolo()
OnKey('shift',true) run(90,1/30) OnKey('shift',false)
assert(p.speed>30 and p.z>20)
OnKey('q',true) run(6,1/30) OnKey('q',false)
assert(p.runway and p.x<0 and p.fx<0 and p.heading>350)
local before=p.fx
OnKey('d',true) run(4,1/30) OnKey('d',false)
assert(p.runway and p.fx>before)
OnKey('ctrl',true) run(60,1/30) OnKey('ctrl',false)
assert(p.speed==0 and p.runway)
local z=p.z
tap('enter','down','down','down','enter')
assert(M.page=='map' and M.row==2 and M.level==6 and AC6Sortie.saved)
tap('backspace','backspace','up','up','enter')
checkSolo()
assert(p.z==z and p.runway)
tap('enter','down','down','enter')
assert(p.runway and p.z==0)
assert(active('f16/gear32') and not active('f16/gear_down'))
tap('v')
local panel,gear=active('hud_full'),active('f16/gear_down')
assert(panel and gear and gear.size.x<panel.size.x*.13)
assert(gear.pos.y>panel.pos.y+panel.size.y*497/530)
assert(math.abs(gear.pos.x-panel.pos.x-panel.size.x*173/880)<2)
OnKey('shift',true) run(375,1/30)
assert(p.speed>167 and p.speed<170 and p.runway and math.abs(p.y-1.524)<1e-6)
for i=1,6 do run(1,1/30) if not p.runway then break end end
assert(p.rotation and p.speed>=170 and p.speed<173 and not p.stalled)
assert(AC6Flight.stallSpeed(p)==170 and not active('hud_stall'))
run(105,1/30)
assert(p.gear and p.gear>0 and p.gear<1 and active("f16/gear_up"))
tap("v")
assert(active("f16/gear_up"))
tap("v")
assert(p.gear and not active("f16/gear_up"))
run(60,1/30) OnKey('shift',false)
assert(p.y>50 and not p.runway and not p.rotation and not p.gear)
assert(AC6Flight.stallSpeed(p)==200 and not active('f16/gear_up'))
run(370,1/30)
assert(p.weapons.tick>3600)
checkSolo()
p.x,p.y,p.z=-1130,820,-840
local a,b=math.rad(26),math.rad(-25)
local u,v,c,s=math.sin(a),math.cos(a),math.cos(b),math.sin(b)
p.rx,p.ry,p.rz=v,0,-u
p.fx,p.fy,p.fz=u*c,s,v*c
p.ux,p.uy,p.uz=-u*s,c,-v*s
p.trackX,p.trackY,p.trackZ=nil,nil,nil
p.speed=340
run(3)
""")
if preview: snap('vitoze-field')
lua.execute("""
p.x,p.y,p.z=-224,27,893
run(4)
assert(AC6Crash.active and AC6Crash.eventData.kind=='land')
run(225)
tap('enter')
checkSolo()
assert(p.z==0 and p.runway)
p.remainingTicks=2 run(4)
assert(M.page=='main' and not AC6Sortie.saved)
tap('enter','down','enter','up','up','enter')
assert(M.page=='map' and M.level==6)
function GetMousePos() return Vec3(274*screenW/1920,343*screenH/1080) end
run(2) tap('mouse left') GetMousePos=nil
practiceLoadout()
checkSolo()
assert(p.weapons.level==6)
OnKey('s',true) OnKey('shift',true)
for i=1,480 do
    run(1,1/30)
    if not p.runway then break end
end
OnKey('s',false) OnKey('shift',false)
assert(p.rotation and p.speed>=170 and p.speed<173 and p.fy>.08)
local pitch=p.fy
OnKey('w',true) OnKey('q',true) OnKey('d',true)
run(7,1/30)
OnKey('w',false) OnKey('q',false) OnKey('d',false)
assert(p.rotation and p.fy<pitch and p.fx<0 and p.ry<0 and not p.liftAssist)
checkSolo()
p.remainingTicks=1 run(3)
tap('enter','down','enter','enter','enter')
assert(M.page=='intro' and M.mission==1)
run(245) tap('space','enter','enter','enter','enter','enter')
assert(M.standby)
tap('enter') run(310) tap('enter')
assert(not M.page and p.mission==1 and p.weapons.objectives>0 and AC6Camera.scene==AC6Bay)
print("M02 takeoff, brakes, chart, cockpit, practice wingman, collisions, restart, resume, timeout and mouse passed")
""")
