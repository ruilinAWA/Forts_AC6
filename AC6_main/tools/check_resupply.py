"""Mission 03 return line, local ATC, landing/launch, eye look and victory flight.
Run from AC6_main with Python and lupa.lua51. No live game or saved profile is touched.
"""
from pathlib import Path

import os, sys
fixture = Path("tools/check.py").read_text(encoding="utf8").split("snap('launch')")[0]
if '--release' in sys.argv:
    os.chdir('../.build/AC6_main')
exec(fixture)

lua.execute("""
local M=AC6Menu
-- A fresh Forts game clears the previous campaign before the first paint.
OnRestart()
M.mission,M.view,M.level=3,2,2
AC6Sortie.start()
local org=AC6Weapons.step
function AC6Weapons.step(pilot,keys,scene,room)
    p=pilot
    return org(pilot,keys,scene,room)
end
AC6Settings.locale="zh"
AC6Settings.subtitles=2
function tap(...)
    for _,v in ipairs({...}) do assert(OnKey(v,true)) OnKey(v,false) run(2) end
end
run(4)
P,B,W=AC6Sipli,AC6Resupply,AC6Weapons
s=p.weapons
assert(s.sipli)
W.configureDifficulty(p,2)
M.configureWing(s)
function south(distance)
  p.z=P.returnZ+distance
  p.x,p.y=415,1930
  p.fz,p.rx,p.fx,p.rz,p.fy,p.ry,p.ux,p.uz,p.uy=-1,-1,0,0,0,0,0,0,1
  p.trackX,p.trackY,p.trackZ=nil,nil,nil
  p.speed=950
end

local F,C,R,D=AC6Flight,AC6Camera,AC6Radar,AC6Draw
local abs=math.abs
local function eq(x,y) assert(abs(x-y)<1e-4, tostring(x).." ~= "..tostring(y)) end
local modeClip,voiceCount
local gunAudio,lockAudio=0,0
local voices={}
function StartStream(file)
    if file:find("/weapons/gun.mp3",1,true) then gunAudio=gunAudio+1 end
    if file:find("/weapons/lock.mp3",1,true) then lockAudio=lockAudio+1 end
    local call=file:match("/radio/(%w+)%.mp3")
    voiceCount=(voiceCount or 100)+1
    if call then
        modeClip=call
        voices[call]=(voices[call] or 0)+1
    end
    return voiceCount
end

-- The wire aircraft stays in screen space, in contrast with the
-- boresight which goes out of the viewport when the pilot turns around.
local function lookTest(view,up)
    local a={}
    P.reset(a) W.reset(a)
    local ax,ay,az=a.x+2.8*a.fx+.8*a.ux,a.y+2.8*a.fy+.8*a.uy,a.z+2.8*a.fz+.8*a.uz
    C.reset()
    local k={c=true,i=up,k=not up}
    for i=1,(up and 150 or 40) do C.look(k,1/120,view) end
    for i=1,50 do C.look({c=true},1/120,view) end
    local c=C.view(a,view)
    assert(c.head==(view==3) and not c.chase and c.cockpit==(view==2) and not C.external)
    eq(c.x,ax) eq(c.y,ay) eq(c.z,az)
    local edges=0
    local sprite=D.sprite
    D.sprite=function(kind,x,y,w,h,z,col,...)
        if z==-66 and col and col[1]==71 and col[2]==255 then edges=edges+1 end
        return sprite(kind,x,y,w,h,z,col,...)
    end
    D.begin() D.airspace() C.hud(a,c,view,view==2 and D.cockpit)
    W.hud(a,c) R.hud(a,false,nil,.01) D.finish()
    D.sprite=sprite
    assert(edges==(view==3 and 5 or 0) and not active("hud_orbit"))
    assert(active("hud_w_mssl") and active("hud_r_jet0"))
    if view==2 then
        eq(c.fy,a.fy) eq(c.fx,a.fx) eq(c.fz,a.fz)
        assert(active("cockpit") and active("hud_full"))
    elseif up then assert(c.fy>.999 and not c.hudX and not active("hud_full"))
    else assert(c.fy<-.47 and c.hudY<0 and active("hud_full")) end
    for i=1,70 do C.look({},1/120,view) end
    c=C.view(a,view)
    assert(not c.head and not c.chase and c.cockpit==(view==2))
    eq(c.fy,a.fy)
end
for v=2,3 do lookTest(v,false) lookTest(v,true) end
C.reset()
OnKey("c",true) OnKey("i",true) run(75)
assert(active("cockpit") and not active("hud_orbit") and active("hud_full"))
OnKey("i",false) OnKey("c",false) run(24)
assert(active("cockpit") and active("hud_full"))

-- Check the north-up chart, the pilot-centred inset and the rotating scope.
eq((P.returnZ-P.bounds.south)*516/P.overview.span,18)
for _,m in ipairs({{0,0,0,P.overview.span},{0,P.returnZ+1200,0,P.medium},
    {1000,P.returnZ+350,2.55,9600},{0,P.returnZ,math.pi*.5,1200}}) do
    local n=0
    R.perimeter(nil,258,258,m[1],m[2],math.cos(m[3]),math.sin(m[3]),516/m[4],516,false,
        function(_,x,y,w,h,col)
            if col[1]==106 and col[2]==255 then
                assert(x>=-2 and y>=-2 and x+w<=518 and y+h<=518)
                if m[2]==0 then eq(y,440) end
                n=n+1
            end
        end,m[3]~=0,P)
    assert(n>=7)
end
local invalid={mission=2,weapons={}}
-- Brillante's original west ramp and the return field's east ramp have
-- separate world-space tower positions, including swept camera tests.
for _,east in ipairs({true,false}) do
    local x=east and 224 or -224
    assert(AC6Airfield.hit(x,30,810,0,0,140,1,1,east)<1)
    assert(AC6Airfield.hit(-x,30,810,0,0,140,1,1,east)==1)
end
assert(not B.stepLine(invalid,0,1))
assert(not B.stepLine({mission=3,weapons={finale={phase="egress"}}},0,1))
assert(not B.stepLine({mission=3,weapons={network=true}},0,1))
local inv=AC6Hangar.inventory[1]
inv.UGB,inv.RCL=nil,nil
p.score,p.damage=5280,65
s.racks[1].ammo,s.racks[2].ammo,s.gunAmmo=14,0,21
s.racks[1][1],s.racks[1][2]=480,360
W.syncMounts(s)
local wing=s.friends[s.wingman]
wing.specialAmmo=0
AC6Radio.reset()
local track,pausedMusic,stopped
local originalLog=Log
function Log(text) if not text:find("playing") then originalLog(text) end end
function PauseStream(id,value)
    if id==track then pausedMusic=value end
end
function StopStream(id)
    if id==track then stopped=true end
end
assert(AC6Music.startMatch(3))
track=voiceCount
south(2400) run(3)
assert(not pausedMusic and p.returnAt and active("menu/resupply/return") and active("radio/zh_baseNear"))
assert(voices.baseNear==1)
south(.3) run(4)
local b=p.service
assert(pausedMusic and not stopped)
assert(b and b.phase=="request" and b.hold>0 and voices.baseNear==1 and not voices.baseRequest)
local a=b.pilot
local function advance(ticks,keys)
    for i=1,ticks do B.step(b,keys or {}) end
end
local function paint()
    B.render(p,b,1/60,{},false)
end
local time,tick,log,points,ops,target=p.remainingTicks,s.tick,AC6Gallery.log.ticks,p.score,s.sipli,s.targets[1]
local tx,tz=target.x,target.z
assert(a~=p and a.damage==65 and a.weapons.racks[1].ammo==14)
local hang=b.hold
tap("enter") run(7) assert(M.page=="pause" and b.hold==hang)
tap("enter") assert(not M.page)
advance(b.hold+2) paint()
assert(voices.baseRequest==1 and active("radio/zh_baseRequest"))
advance(480-b.frames)
paint()
assert(a.gear==1 and a.speed==265 and b.phase=="approach" and a.remainingTicks==21600)
eq(F.altitude(a.y,a),2624)
assert(active("f16/gear_down") and active("menu/resupply/skip"))
-- Centre on the slope, then move both bars on the first simulation tick.
local dx,dy=B.director(a)
eq(dx,0) eq(dy,0)
local fy=a.fy
advance(1,{s=true,e=true})
dx,dy=B.director(a)
assert(dx< -4 and dy>4 and a.fy>fy)
a.x,a.y=400,2200
dx,dy=B.director(a) assert(dx==-180 and dy==175)
a.x,a.y=-400,200
dx,dy=B.director(a) assert(dx==180 and dy==-175)
b.mode=1 paint()
local wheels,tail=active("f16/gear32"),active("f16/body")
assert(wheels and tail and wheels.serial<tail.serial and not active("f16/gear_down"))
assert(wheels.pos.y+wheels.size.y>tail.pos.y+tail.size.y)
b.mode=2
-- An off-pavement arrival retries final, never a campaign death.
advance(12)
a.x,a.y,a.z=94,F.worldY(5,a),300
advance(1) paint()
assert(b.phase=="failed" and active("menu/resupply/failed") and voices.baseFailed==1)
assert(b.impact and active("crash/fire0") and not active("crash/failed"))
assert(p.damage==65 and s.gunAmmo==21 and not AC6Crash.active)
advance(600) paint()
assert(b.phase=="request" and a.x==0 and a.z<AC6Airfield.threshold and voices.baseRequest==2)
advance(480)
-- Timeout is also local. A manual skip of the failure starts another approach.
a.remainingTicks=1
advance(1) assert(b.phase=="failed" and not b.impact)
tap("space") assert(b.phase=="request")
advance(480-b.frames)
-- No trim, forced pitch or automatic flare, even very close to the runway.
local slope=a.fy
while a.y>9 do
    advance(1)
    assert(a.speed==265 and b.phase=="approach")
    eq(a.fy,slope)
end
advance(40) assert(b.phase=="failed" and pausedMusic)
B.key(p,"space") advance(480)
local rolled=false
for i=1,8400 do
    local brake=a.runway or a.speed>185
    local pull=not a.runway and a.y<17 and a.fy+.12*a.pitch<-.085
    B.step(b,{ctrl=brake,s=pull})
    if b.hintAt and (b.frames==b.hintAt or b.frames==b.hintAt+380) then paint() end
    if a.runway then rolled=true end
    if b.phase~="approach" then break end
end
paint()
assert(rolled and b.phase=="landed" and a.speed==0 and a.z<AC6Airfield.finish)
assert(voices.baseMile==1 and voices.baseAligned==1 and voices.baseLanded==1)
advance(239) assert(b.phase=="landed" and b.replay==nil)
advance(1) paint()
assert(b.phase=="service" and active("menu/resupply/zh/menu") and pausedMusic)
local function greyLayer(onTop)
    local layer
    for _,c in pairs(controls) do
        if c.show and c.color and c.color[1]==c.color[2] and c.color[1]==c.color[3]
            and c.color[4]>70 and c.color[4]<190 and c.size.x==D.w and c.size.y==D.h then
            layer=c
        end
    end
    assert(layer and layer.serial<onTop.serial and layer.serial>active("hud_w_mssl").serial)
end
greyLayer(active("menu/resupply/zh/menu"))
assert(a.damage==0 and a.weapons.racks[1].ammo==99)
assert(p.remainingTicks==time and p.score==points and s.tick==tick and AC6Gallery.log.ticks==log)
assert(ops==s.sipli and target==s.targets[1] and target.x==tx and target.z==tz)
assert(not AC6Sortie.save)
-- Inventory, keyboard, mouse, localized art and back all address the
-- same column. Enter on the service page must not pop the pause menu.
tap("down","enter")
assert(b.options and #b.options==1 and b.options[1].code=="XMA4")
tap("right","mouse right") assert(not b.options and b.row==2 and b.slot==1)
inv.UGB,inv.RCL=true,true
tap("enter","right")
assert(#b.options==3 and b.options[b.pick].code=="UGB" and b.options[b.pick].ammo==30)
for _,lang in ipairs({"en","ru","zh"}) do
    AC6Settings.locale=lang
    paint()
    assert(active("menu/resupply/"..lang.."/UGB"))
    assert(active("menu/hangar_ui/iconUGB"))
    greyLayer(active("menu/hangar_ui/iconUGB"))
end
tap("mouse left") assert(b.slot==2 and b.pilot.weapons.racks[2].code=="UGB")
tap("down","enter","left","enter")
assert(b.wingSlot==3 and b.row==3 and not b.options)
-- Mission menu suspension keeps the replacement loadouts. Changing one
-- in preflight also changes the aircraft that will leave the airfield.
AC6Sortie.leave(p,2,false)
AC6Sortie.prepare()
assert(M.slot==2 and M.wingSlot==3)
local resumed,view=AC6Sortie.restore(true)
assert(view==2 and resumed.service.phase=="service" and resumed.service.slot==2)
assert(resumed.service.wingSlot==3 and resumed.service.pilot.weapons.racks[2].code=="UGB")
AC6Sortie.leave(resumed,2,false)
AC6Sortie.prepare()
M.slot,M.wingSlot=3,2
resumed=AC6Sortie.restore(true)
assert(resumed.service.slot==3 and resumed.service.wingSlot==2)
assert(resumed.service.pilot.weapons.racks[2].code=="RCL")
assert(b.slot==2 and b.wingSlot==3)
-- One click on the first row departs. No shot must leak from this click.
function GetMousePos() return Vec3(screenW*.38,screenH*200/1080) end
run(2) assert(active("menu/cursor"))
tap("mouse left") GetMousePos=nil
assert(b.phase=="departure" and voices.baseDeparture==1)
advance(360-b.frames) paint()
assert(b.phase=="takeoff" and a.runway and a.speed==0 and a.gear==1 and a.remainingTicks==21600)
assert(active("menu/resupply/takeoff"))
advance(42,{shift=true,d=true})
assert(a.speed>0 and a.x>0 and a.roll>0)
a.x=42 advance(1)
assert(b.phase=="failed" and b.takeoffFailure)
advance(600)
assert(b.phase=="departure" and b.slot==2 and b.wingSlot==3)
advance(360)
while a.speed<182 do B.step(b,{shift=true}) end
assert(a.runway and a.fy==0 and not a.liftAssist)
advance(1,{shift=true,s=true})
assert(not a.runway and a.fy>0 and not a.liftAssist)
a.x=13000 advance(1)
assert(b.phase=="failed" and b.takeoffFailure and pausedMusic)
advance(960)
local liftoff
for i=1,7000 do
    B.step(b,{shift=true,s=a.runway or a.fy+.12*a.pitch<.14})
    if not a.runway and not liftoff then liftoff=a.speed end
    if b.phase~="takeoff" then break end
end
assert(liftoff>=170 and liftoff<171 and b.phase=="climb" and F.altitude(a.y,a)>=1300)
assert(a.gear==1 and a.speed>liftoff and a.speed<=310)
local unpowered=a.speed
advance(220) paint() assert(a.gear==1)
eq(a.speed,unpowered)
advance(150) paint()
assert(a.gear>0 and a.gear<1 and voices.baseClimb==1)
advance(220)
assert(not a.gear)
advance(250)
assert(b.done and p.remainingTicks==time and s.tick==tick)
run(1)
assert(pausedMusic==false and not stopped)
assert(p.service==nil and p.weapons==s and s.sipli==ops and s.targets[1]==target)
assert(p.x==415 and p.z==P.returnZ+1800 and p.speed==322 and p.fz==1 and not p.gear)
eq(F.altitude(p.y,p),8202)
assert(p.damage==0 and s.gunAmmo==W.gunCapacity and s.racks[1].ammo==99)
assert(s.slot==2 and s.racks[2].code=="UGB" and s.racks[2].ammo==30)
assert(s.racks[1][1]==0 and s.racks[1][2]==0 and not s.burst and not s.solution and #s.shots==0)
assert(s.friends[s.wingman]==wing and wing.specialAmmo==20 and wing.specialWeapon=="RCL")
assert(wing.z<p.z and wing.z>p.z-400 and wing.y>p.y and C.scene==P)
assert(AC6Sortie.slot==2 and AC6Sortie.wingSlot==3)
run(8) assert(p.remainingTicks<time and s.tick>tick and not p.service)
-- It is a line crossing, not a once-per-battle trigger. The second
-- service starts on the same (later) operational checkpoint.
assert(AC6SipliOps.skip(s,p,1))
run(3) assert(AC6Sortie.save and AC6Sortie.save.cleared==1)
assert(ops.track[#ops.track].cut and not ops.rejoined)
local cp=AC6Sortie.save
W.configureDifficulty(p,5)
s.racks[1].ammo,s.gunAmmo,p.damage=2,7,84
south(1) run(6)
assert(p.service and AC6Sortie.save==cp and pausedMusic)
b=p.service
tap("space","s","enter","right")
assert(b.options[b.pick].code=="RCL" and b.options[b.pick].ammo==15)
tap("enter","down","enter","right","enter","down","enter","space")
run(3)
assert(not p.service and p.damage==0 and s.slot==3 and s.gunAmmo==math.floor(.75*W.gunCapacity))
assert(pausedMusic==false and not stopped)
assert(s.racks[1].ammo==74 and s.racks[2].ammo==15 and wing.specialWeapon=="XMA4")
assert(s.sipli==ops and s.sipli.cleared==1 and AC6Sortie.save==cp)
local prior=AC6Sortie.restore(false)
assert(prior.weapons.slot==2 and M.slot==2 and M.wingSlot==3 and prior.weapons.sipli.cleared==1)
assert(prior.weapons.friends[prior.weapons.wingman].specialWeapon=="RCL")
-- The second phase and practice both permit a base visit. A lost wingman
-- is never resurrected by the pilot's repair.
AC6SipliOps.skip(s,p,4)
local sweep=s.sipli.sweepTick
wing.health=0
south(1) run(5)
assert(p.service and not p.service.hasWing)
tap("space","up")
assert(p.service.row==2)
tap("down","enter","space")
run(2)
assert(not p.service and wing.health==0 and s.sipli.sweepTick==sweep)
local q={mission=3,practice=true}
P.reset(q) W.reset(q) W.configureDifficulty(q,6)
q.z=P.returnZ
assert(B.stepLine(q,q.z+1,3))
B.key(q,"space") B.key(q,"enter") B.key(q,"space")
B.update(q,{},0,3)
assert(not q.service and q.weapons.level==6 and not q.weapons.sipli)
print("South return line, ATC, landing, retry, loadouts, relaunch, checkpoint, practice and free look passed")

-- A real end-of-mission input cycle through OnKey and UpdateScreen.
assert(AC6SipliOps.skip(s,p,5)) run(5)
local credit=p.score
local g,m,sp=s.gunAmmo,s.racks[1].ammo,s.racks[2].ammo
assert(s.finale.phase=="egress")
tap("1","mouse left","mouse right","tab","mouse right")
run(3)
assert(s.gunAmmo<g and s.racks[1].ammo==m-1 and s.racks[2].ammo<sp)
assert(s.finale.phase=="egress" and p.score==credit and not AC6Debrief.phase)

-- Playable fly-out in every mission. Use the actual weapon selector,
-- launch inputs and integrator, not a dummy projectile in the HUD.
local endFlight=AC6Finale
for mission,scene in ipairs({AC6Bay,AC6Vitoze,P}) do
    for slot=1,3 do
        local p={mission=mission,score=721,remainingTicks=78000}
        scene.reset(p)
        W.reset(p) W.configureDifficulty(p,3)
        local s=p.weapons
        W.equip(s,slot)
        p.runway,p.gear,p.y=nil,nil,1100
        p.fx,p.fy,p.fz,p.ux,p.uy,p.uz,p.rx,p.ry,p.rz=0,0,1,0,1,0,1,0,0
        if mission==3 then AC6SipliOps.skip(s,p,4) end
        if mission==1 then p.x,p.z=endFlight.west-10,0 end
        W.step(p,{launch=1},scene)
        local airborne=s.shots[1]
        assert(airborne and airborne.kind==1)
        if mission==1 then
            s.remaining,s.awaitingRetreat=0,true
            s.finale={phase="escape",time=0,zones={},left=500}
        else s.remaining=0 end
        endFlight.step(s,p)
        assert(s.finale.phase=="egress" and s.shots[1]==airborne)
        local score,gun,report,stock=p.score,s.gunAmmo,s.finale.score,s.racks[2].ammo
        local k={}
        W.press(p,k,"mouseleft") W.press(p,k,"mouseright")
        W.step(p,k,scene)
        assert(s.racks[1].ammo==97 and s.gunAmmo==gun-1 and airborne.age>0)
        AC6Music.weaponState(nil)
        local beforeGun,beforeLock,selected=gunAudio,lockAudio,s.selected
        s.selected={locked=true}
        AC6Music.weaponState(s)
        assert(gunAudio==beforeGun+1 and lockAudio==beforeLock+1)
        s.selected=selected
        AC6Music.weaponState(nil)
        W.press(p,k,"tab") W.press(p,k,"mouseright")
        W.step(p,k,scene)
        assert(s.mode==2 and s.racks[2].ammo<stock)
        if slot==2 then assert(s.solution and s.solution.time) end
        for i=1,100 do W.step(p,{},scene) end
        local o={id=1,health=1,points=700,kind="air",model="f4e"}
        s.targets={o}
        assert(W.damage(p,o,1,"player",false,1) and o.health==0)
        assert(p.score==score and s.finale.score==report and s.remaining==0)
    end
end
print("All three missions preserve gun, MSSL, XMA4, UGB prediction and RCL during the fly-out")
""")

# The drawing path is checked above. Sweep simulation timing separately
# without allocating a native HUD for every frame of a two-minute flight.
lua.execute("""
local B,P,W=AC6Resupply,AC6Sipli,AC6Weapons
local draw=B.render
local n,maxDelta,baseline=0,0,nil
local rates={15,24,29,60,90,144,180,240}
local terms={XMA4={40,36,30},UGB={30,27,22},RCL={20,18,15}}
local codes={"XMA4","UGB","RCL"}
AC6Hangar.inventory[1].UGB=true AC6Hangar.inventory[1].RCL=true
AC6Menu.wingPlane,AC6Menu.wingSlot=1,1
B.render=function() end
-- Apply the same manual stick/throttle sequence on simulation ticks to
-- isolate rendering cadence from the pilot's reaction time.
local integrate=B.step
function B.step(visit,k)
    local a=visit.pilot
    if visit.phase=="approach" then
        k={ctrl=a.runway or a.speed>185,s=not a.runway and a.y<17 and a.fy+.12*a.pitch<-.085}
    elseif visit.phase=="takeoff" then
        k={shift=true,s=a.runway or a.fy+.12*a.pitch<.14}
    end
    integrate(visit,k)
    assert(visit.phase~="replay")
end
for level=1,6 do
    for slot=1,3 do
        for _,hz in ipairs(rates) do
            local q={mission=3,practice=level==6}
            P.reset(q) W.reset(q) W.configureDifficulty(q,level)
            local v=q.weapons
            W.equip(v,slot)
            v.racks[1].ammo,v.racks[2].ammo,v.gunAmmo=0,0,0
            W.syncMounts(v)
            q.score,q.damage,q.remainingTicks=1840,84,190244
            q.z=P.returnZ-.01
            assert(B.stepLine(q,q.z+1,1))
            local visit=q.service
            local t=0
            local gear=false
            local shift={shift=true}
            local idle={}
            local dt=1/hz
            local landed,climb=false,false
            while q.service and t<165 do
                if visit.phase=="service" then
                    assert(landed)
                    B.key(q,"enter")
                end
                local k=visit.phase=="takeoff" and shift or idle
                B.update(q,k,dt,1,false)
                if visit.phase=="landed" then landed=true end
                if visit.phase=="climb" then
                    climb=true
                    gear=gear or not visit.pilot.gear
                end
                t=t+dt
                assert(visit.phase~="failed",tostring(level).."/"..hz.."/"..slot)
            end
            local scale=(level==4 and 2 or level==5 and 3 or 1)
            assert(not q.service and landed and climb and gear)
            assert(q.damage==0 and q.remainingTicks==190244 and q.score==1840)
            assert(v.racks[1].ammo==({99,89,74})[scale])
            assert(v.gunAmmo==({800,720,600})[scale])
            assert(v.racks[2].ammo==terms[codes[slot]][scale] and v.racks[2].code==codes[slot])
            assert(q.speed==322 and q.fz==1 and math.abs(q.z-P.returnZ-1800)<1e-5)
            assert(not v.camera and v.gun==0)
            n=n+1
            if not baseline then baseline=t end
            maxDelta=math.max(maxDelta,math.abs(t-baseline))
        end
    end
end
B.render=draw
B.step=integrate
print(n,"service cycles at 15-240 simulated frames/s: 6 modes x 3 loadouts. First elapsed and maximum delta (s)",baseline,maxDelta)
assert(maxDelta<.18)
""")
