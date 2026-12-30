"""Run from AC6 with Python, lupa and Pillow. No game process or game saves."""
from lupa.lua51 import LuaRuntime
from pathlib import Path
from PIL import Image
import sys,math,tempfile
out=Path(tempfile.gettempdir())/'ac6_check'
out.mkdir(exist_ok=True)
lua=LuaRuntime(unpack_returned_tuples=True)
g=lua.globals()
g.packaged=Path.cwd().parent.name==".build"
lua.execute("""
path='.'
local raw=dofile
function dofile(s)
    -- Test doubles only. A checkout has split package folders, no Steam library.
    -- Validate the resolved Workshop ID before mapping it to the test fixtures.
    if path=="." and s=="./scripts/map_assets.lua" then
        raw(s)
        local resolve = AC6Media
        local prefix = "../../../../../workshop/content/410900/3861990452/"
        function AC6Media(key)
            local file = resolve(key)
            if file:sub(1, #prefix) == prefix then return "../AC6_map/"..file:sub(#prefix + 1) end
            assert(file:sub(1, 8) == "./media/", file)
            return file
        end
        return
    end
    if packaged and path=="." and s:sub(1,15)=="mods/AC6_music/" then return raw("../../"..s:sub(6)) end
    if s:sub(1,5)=="mods/" then return raw("../"..s:sub(6)) end
    if s~='scripts/forts.lua' then return raw(s) end
end
ANCHOR_TOP_LEFT=0 ANCHOR_BOTTOM_RIGHT=6 ANCHOR_CENTER_CENTER=8
function Vec3(x,y,z) return {x=x,y=y,z=z or 0} end
function Colour(r,g,b,a) return {r,g,b,a} end
screenW=1280 screenH=720
controls={} calls=0 serial=0
function AddTextControl(parent,id,text,anchor,pos) controls[id]={parent=parent,anchor=anchor,pos=pos} end
function AddSpriteControl(parent,id,file,anchor,size,pos)
    assert(not controls[id],id)
    serial=serial+1
    controls[id]={serial=serial,file=file,pos=pos,size=size,show=true,parent=parent}
end
function DeleteControl(_,id)
    controls[id]=nil
    for k,c in pairs(controls) do if c.parent==id then DeleteControl(id,k) end end
end
function ControlExists(_,id) return controls[id]~=nil end
function GetControlAbsolutePos()
    if not layoutReady then return Vec3(0,0) end
    return Vec3(screenW-1,screenH-1)
end
function GetControlSize(_,id) return controls[id].size end
function SetControlRelativePos(_,id,v) controls[id].pos=v calls=calls+1 end
function SetControlSize(_,id,v) controls[id].size=v calls=calls+1 end
function SetControlColour(_,id,v) controls[id].color=v calls=calls+1 end
function SetControlSpriteByParent(parent,id,file) assert(controls[id].parent==parent) controls[id].file=file calls=calls+1 end
function ShowControl(_,id,v) controls[id].show=v calls=calls+1 end
function active(file)
    local last
    for _,o in pairs(controls) do
        if o.show and o.file==AC6Media(file)..'.png' and (not last or o.serial>last.serial) then last=o end
    end
    return last
end
function Log(s) if not s:find("loaded") and not s:find("draw=") then error(s) end end
function ShowHUD(v) hud=v end
world=true
function ShowWorld(v) world=v end
function LockControls(v) locked=v end
function IsPaused() return paused end
now=841
function GetRealTime() return now end
layoutReady=true
function GetControlFrame() return frame or 3 end
function SetControlFrame(v) frame=v end
dofile('script.lua')
-- Flight regression fixtures start in the sortie. check_menu exercises the actual front end.
AC6Menu.home=function() AC6Music.startMatch() end
Load(true)
function run(n,dt)
    dt=dt or 1/60
    for i=1,n do now=now+dt OnUpdate(dt) end
    assert(frame==3)
end
run(1)
""")
tex={}
def snap(name):
    im=Image.new('RGB',(g.screenW,g.screenH),'magenta')
    items=[(key,c) for key,c in g.controls.items() if c.show and c.file and c.parent]
    print(name,len(items),'controls')
    for key,c in sorted(items,key=lambda pair:pair[1].serial):
        x,y=int(c.pos.x),int(c.pos.y)
        w,h=int(c.size.x),int(c.size.y)
        assert 0<w<=300000 and 0<h<=300000,(w,h)
        if c.file not in tex:tex[c.file]=Image.open(c.file).convert('RGBA')
        t=tex[c.file]
        if w*h>5000000:
            l,u,r,b=max(0,-x),max(0,-y),min(w,g.screenW-x),min(h,g.screenH-y)
            part=t.resize((r-l,b-u),box=(l*t.width/w,u*t.height/h,r*t.width/w,b*t.height/h))
            x,y=x+l,y+u
        else:part=t.resize((w,h))
        if '/menu/' in c.file or '/radio/' in c.file or '/finale/' in c.file or '/crash/' in c.file or '/vapor' in c.file or '/hud_' in c.file or '/f16/' in c.file or '/mir/' in c.file or '/a10/' in c.file or '/bay/' in c.file:
            from PIL import ImageChops
            part=ImageChops.multiply(part,Image.new('RGBA',part.size,tuple(c.color[i] for i in range(1,5))))
        elif not any('/'+i+'.png' in c.file for i in ['clear','jet','flame','cockpit','sun']):
            a=part.getchannel('A')
            col=tuple(int(c.color[i]) for i in range(1,5))
            part=Image.new('RGBA',part.size,col)
            part.putalpha(a if col[3]==255 else a.point(lambda n: n*col[3]//255))
        im.paste(part,(x,y),part)
    im.thumbnail((960,540))
    im.save(out/(name+'.png'))
snap('launch')
for _,layer in g.AC6Layers.items():
    for i in range(layer[4]+1):
        file=Path("media/f16")/(layer[1]+(str(i) if layer[4] else "")+".png")
        with Image.open(file) as texframe:
            assert texframe.size==(layer[7],layer[8])
            texframe.verify()
assert g.controls['ac6_flight'].anchor==8
def cycle():
    assert g.OnKey('V',True)
    g.OnKey('V',True)
    g.OnKey('V',False)
    g.run(2)
cycle()
snap('cockpit')
cycle()
snap('clean')
assert g.OnKey('Left Shift',True)
g.run(40)
snap('throttle')
assert not g.active('hud_ab')
g.run(65)
snap('afterburner')
assert g.active('hud_ab')
g.OnKey('Left Shift',False)
g.run(2)
assert not g.active('hud_ab')
g.run(18)
snap('release')
release_bar=next(o for _,o in g.controls.items() if o.show and o.serial==g.active('hud_full').serial+3)
assert release_bar.file.endswith('/solid.png') and .09*g.screenH<release_bar.size.y<.13*g.screenH
g.OnKey('Right Ctrl',True)
g.run(60)
snap('brake')
assert not g.active('hud_brk') and not g.active('hud_ab')
brake_bar=next(o for _,o in g.controls.items() if o.show and o.serial==g.active('hud_full').serial+3)
assert brake_bar.file.endswith('/solid.png') and brake_bar.pos.y>=g.AC6Draw.cy-1
assert abs(brake_bar.size.y-.222*g.screenH)<1
g.OnKey('Right Ctrl',False)
g.OnRestart()
g.run(2)
assert not g.active('hud_brk')
assert g.active('hud_simple') and g.active('f16/body')
g.OnKey('D',True)
g.run(25)
snap('roll')
cycle()
snap('bank')
cycle()
cycle()
g.OnKey('D',False)
g.OnKey('S',True)
g.run(50)
snap('climb')
g.OnKey('S',False)
g.OnRestart()
g.run(2)
g.OnKey('W',True)
g.run(34)
snap('dive')
g.OnKey('W',False)
g.OnRestart()
g.run(2)
g.run(420)
snap('pass')
g.run(225)
snap('edge')
g.run(76)
snap('inside')
g.run(160)
snap('exit')
g.OnRestart()
g.run(2)
g.OnKey('S',True)
g.run(104)
snap('loop')
g.OnKey('S',False)
lua.execute("""
local p={}
local flight=AC6Flight
flight.reset(p)
for i=1,120 do flight.step(p,{},1/120) end
assert(math.abs(p.z-175)<1e-5)
local k={d=true}
for i=1,320 do flight.step(p,k,1/120) end
assert(p.rx>.99 and p.fz>.999)
flight.reset(p)
for i=1,820 do flight.step(p,{s=true},1/120) end
assert(p.fz>.99 and math.abs(p.ry)<1e-6)
flight.reset(p)
for i=1,50000 do
    flight.step(p,{s=true,e=i%300<180,d=i%500<250,up=true},1/120)
    assert(math.abs(p.rx*p.fx+p.ry*p.fy+p.rz*p.fz)<1e-5)
    assert(math.abs(p.ux^2+p.uy^2+p.uz^2-1)<1e-5)
    local _,cap=flight.limits(flight.altitude(p.y))
    assert(p.speed>=flight.spec.minimum and p.speed<=cap+.0001)
end
for _,key in ipairs({"f","mouse middle","wheel up","b","alt","delete"}) do
    assert(OnKey(key,true) and OnKey(key,false))
end
assert(not OnKey("Escape",true))
run(1)
assert(locked and not hud and world and next(controls))
OnRestart() run(2)
assert(locked and not hud and world)
mouseX,mouseY=640,360
function GetMousePos() return Vec3(mouseX,mouseY) end
assert(OnKey('c',true))
run(1)
mouseX,mouseY=1210,119
run(30)
assert(AC6Camera.external and not active("hud_orbit") and not active("nose") and active("hud_w_mssl"))
OnKey('c',false) run(22)
assert(not AC6Camera.external and active("nose"))
OnKey('v',true) OnKey('v',false) run(2)
assert(active('cockpit'))
OnKey('c',true) OnKey('j',true) run(30)
assert(not AC6Camera.external and not active("hud_orbit") and active("cockpit") and active("hud_full"))
OnKey('c',false) OnKey('j',false) run(25)
assert(active('cockpit') and active('hud_full'))
-- Switch to the HUD-only view. The cockpit ignores held C.
OnKey("v",true) OnKey("v",false) run(3)
assert(not active("cockpit") and active("hud_full"))
-- Simulate costly native rendering. C should shed draw work without
-- slowing the 120 Hz flight clock or remaining capped after release.
do
    local done,real,flightStep=AC6Draw.finish,GetRealTime,AC6Flight.step
    local drawn,steps,cost=0,0,0
    AC6Draw.finish=function()
        drawn=drawn+1
        cost=.014
        return done()
    end
    GetRealTime=function() local x=cost cost=0 return now+x end
    AC6Flight.step=function(...) steps=steps+1 flightStep(...) end
    OnKey("c",true) OnKey("l",true)
    run(120,1/120)
    assert(drawn>=30 and drawn<=33 and math.abs(steps-120)<=1)
    GetRealTime=real
    OnKey("l",false) OnKey("c",false)
    run(50,1/120)
    assert(active("hud_full") and not active("cockpit"))
    drawn=0
    run(120,1/120)
    assert(drawn==60)
    AC6Draw.finish,AC6Flight.step=done,flightStep
end
paused=true run(60) paused=false
screenW=1024 screenH=768 run(90)
assert(controls.ac6_flight.size.x==1024)
OnRestart() run(5)
OnExit() assert(not next(controls) and not locked)
function GetGameMode() return "Multiplayer" end
Load(true) run(5) assert(active("hud_simple") and active("f16/body"))
OnExit() assert(not next(controls))
function InReplay() return true end
Load(true) run(5) assert(not next(controls))
function InReplay() return false end
function GetGameMode() return "Skirmish" end
Load(true)
-- Reproduce the increasing OnUpdate argument measured on Forts 1.39.
-- Use a straight +Z reference route in this test only.
local savedReset=AC6Bay.reset
AC6Bay.reset=AC6Flight.reset
local step=AC6Flight.step
local actor
AC6Flight.step=function(p,k,dt) step(p,k,dt) actor=p end
local start=now
local drawn=0
local finish=AC6Draw.finish
AC6Draw.finish=function() drawn=drawn+1 return finish() end
screenW,screenH=1067,600
layoutReady=false
OnUpdate(0)
layoutReady=true
for i=1,144*20 do
    now=now+1/144
    OnUpdate(now-start)
    if i%144==0 then
        assert(AC6Draw.w==screenW and AC6Draw.h==screenH)
        assert(math.abs(actor.remainingTicks-(216000-i*120/144))<=1)
        assert(math.abs(actor.z-i/144*175)<2,'straight flight stalled')
        assert(math.abs(drawn-i/144*60)<=2,'scene redraw stalled')
    end
end
print("Increasing clock regression",drawn,"draws in 20 s, distance",actor.z)
local clock=actor.remainingTicks
local z=actor.z
paused=true run(144,1/144) paused=false
assert(actor.z==z and actor.remainingTicks==clock)
now=now+4
OnUpdate(now-start)
assert(actor.z==z)
run(144,1/144)
assert(math.abs(actor.z-z-175)<2)
OnKey("d",true)
run(50,1/144)
OnKey("d",false)
assert(actor.ry<-.4,'roll input after clock recovery')
OnRestart()
run(100,1/144)
assert(actor.ry==0 and actor.z>110,'reset and resume')
AC6Bay.reset=savedReset
AC6Flight.step=step
AC6Draw.finish=finish
run(100,1/24)
run(360,1/60)
OnExit() assert(not next(controls))
""")
print('Flight and lifecycle checks passed')
g.AC6Camera.scene=g.AC6Islands
lua.execute("""
function demoFrame(altitude,mode,boost)
    AC6Draw.create()
    local p={}
    AC6Flight.reset(p)
    p.y=AC6Flight.worldY(altitude)
    p.speed=AC6Flight.limits(altitude)
    local t=-.31
    p.fx,p.fz,p.rx,p.rz=math.sin(t),math.cos(t),math.cos(t),-math.sin(t)
    if boost then
        for i=1,240 do AC6Flight.step(p,{shift=true},1/120) end
    end
    local cam=AC6Camera.view(p,mode)
    AC6Draw.begin()
    AC6Islands.draw(cam,false)
    if mode==1 then AC6Draw.jet(p,cam) end
    AC6Camera.hud(p,cam,mode)
    AC6Draw.finish()
end
screenW=1920 screenH=1080
""")
g.demoFrame(39967,1,False)
assert g.active("hud_stall")
snap("warning")
g.AC6Draw.destroy()
lua.execute("""
local C,D,M=AC6Camera,AC6Draw,AC6Mesh
local p={}
D.create()
function inspect(yaw,elev,keys)
    AC6Flight.reset(p)
    p.y=820
    for i=1,120 do AC6Flight.step(p,keys,1/120) end
    C.reset()
    local normal=C.view(p,1)
    local ca,sb=normal.ca,normal.sb
    mouseX,mouseY=960,540
    C.look({c=true},1/60)
    mouseX=960+math.rad(yaw)*1920/6.6
    mouseY=540-math.rad(elev)*1080/3.55
    for i=1,36 do C.look({c=true},1/60) end
    local cam=C.view(p,1)
    if yaw==0 and elev==0 then
        assert(cam.mix==0 and cam.ca==ca and cam.sb==sb)
    else
        assert(math.abs(cam.ca-math.cos(math.rad(yaw)))<.0001)
        assert(math.abs(cam.sb-math.sin(math.rad(elev)))<.0001)
    end
    D.begin() AC6Islands.draw(cam,false) D.jet(p,cam) C.hud(p,cam,1) D.finish()
end
inspect(0,0,{s=true})
local parts=M.parts
assert(parts.Stabilator1.angle>.35 and parts["Stabilator-1"].angle>.35)
inspect(0,0,{d=true,e=true})
assert(parts.Stabilator1.angle>0 and parts["Stabilator-1"].angle<0)
assert(parts.Flaperon1.angle>.34 and parts["Flaperon-1"].angle<-.34)
assert(parts.Rudder.angle<-.43)
inspect(0,0,{ctrl=true})
for _,s in ipairs({-1,1}) do
    assert(parts["Brake"..s.."_1"].angle>.97 and parts["Brake"..s.."_-1"].angle<-.97)
end
local start=p.z
local maxSlots=0
for i=1,180 do
    C.look({c=true,l=true,i=i<65,k=i>=65},1/60)
    local cam=C.view(p,1)
    D.begin() AC6Islands.draw(cam,false) D.jet(p,cam) C.hud(p,cam,1)
    maxSlots=math.max(maxSlots,D.finish())
    assert(p.z==start and M.visible>30 and M.visible<=#M.orbitFaces+6 and not active("f16/body"))
    for _,v in ipairs(M.orbitPoints) do
        assert(v.u>=0 and v.u<screenW and v.v>=0 and v.v<screenH)
    end
end
mouseX=1919
C.look({c=true},1/60)
for i=1,20 do C.look({c=true},1/60) end
local a=C.view(p,1).sa
for i=1,12 do C.look({c=true},1/60) end
assert(math.abs(C.view(p,1).sa-a)>.001)
C.reset()
AC6Flight.reset(p)
for j=1,2 do
    D.begin() calls=0
    D.jet(p,C.view(p,1)) D.finish()
    if j==2 then assert(calls==0,"stationary mesh was redrawn") end
end
print("Full orbit, swept rudder, flaperons, stabilators, split brakes and cache passed, max slots",maxSlots)
assert(maxSlots<800)
-- Count native-facing control mutations, including texture swaps. Exclude
-- the environment and HUD, warm up the flat pool before each timed path.
for _,kind in ipairs({"pitch","roll","brake","orbit"}) do
    AC6Flight.reset(p) C.reset()
    local keys={}
    if kind=="orbit" then keys={c=true,l=true,i=true} end
    local total,peak=0,0
    for j=-10,180 do
        if kind=="pitch" then p.pitch=.94*math.sin(.07*j)
        elseif kind=="roll" then p.roll=2.45*math.sin(.09*j)
        elseif kind=="brake" then p.throttle=.5*math.sin(.09*j)-.5
        elseif j%55==0 then keys.i=not keys.i keys.k=not keys.i end
        C.look(keys,1/60)
        calls=0
        D.begin() D.jet(p,C.view(p,1)) D.finish()
        if j>0 then
            total=total+calls peak=math.max(peak,calls)
        end
    end
    print("Aircraft mutations",kind,total/180,"peak",peak)
    assert(total>0 and peak<=(kind=="orbit" and 1600 or 12))
end
C.reset()
""")
for a,b,name in [(135,19,'orbit'),(180,10,'nose'),(180,90,'plan'),(45,-29,'under')]:
    g.inspect(a,b,lua.table())
    snap(name)
g.AC6Camera.reset()
g.AC6Draw.destroy()
g.demoFrame(30000,3,True)
assert g.active("hud_ab") and not g.active("hud_stall")
snap("high")
g.AC6Draw.destroy()
lua.execute("""
screenW=1920 screenH=1080
AC6Draw.create()
local p={}
local f,d=AC6Flight,AC6Draw
f.reset(p)
local function simulate(seconds,keys)
    for i=1,math.floor(seconds*120+.5) do f.step(p,keys,1/120) end
end
local function pilot(mode)
    local cam=AC6Camera.view(p,mode)
    d.begin()
    AC6Camera.hud(p,cam,mode)
    d.finish()
    return cam
end
-- Lever response sampled on the same 120 Hz clock as the game.
for _,v in ipairs({.15625,.5,.84375,1}) do
    simulate(.225,{shift=true})
    assert(math.abs(p.throttle-v)<1e-6 and not p.afterburner)
end
simulate(11/120,{shift=true})
assert(not p.afterburner)
simulate(1/120,{shift=true})
assert(p.afterburner)
for i=1,6 do
    simulate(13/120,{})
    local t=i/6
    assert(not p.afterburner and math.abs(p.throttle-(1-t*t*(3-2*t)))<1e-6)
end
simulate(.75,{ctrl=true})
assert(p.throttle==-1)
simulate(.325,{})
assert(math.abs(p.throttle+.5)<1e-6)
simulate(1/120,{shift=true})
assert(p.throttle>-.5 and p.throttle<-.49)
simulate(.65,{shift=true})
local before=p.throttle
simulate(1/120,{ctrl=true})
assert(before>0 and p.throttle<before and p.throttle>before-.01)
for _,row in ipairs({{4350,332,955},{30000,343,1010},{17175,337.5,982.5}}) do
    local height,base,cap=unpack(row)
    f.reset(p)
    p.y=f.worldY(height)
    local b,m=f.limits(f.altitude(p.y))
    assert(math.abs(b-base)<1e-6 and math.abs(m-cap)<1e-6)
    simulate(5,{})
    assert(math.abs(p.speed-base)<1e-6)
    simulate(.9,{shift=true})
    assert(p.throttle==1 and not p.afterburner)
    simulate(.1,{shift=true})
    assert(p.afterburner)
    local function rateAt(speed,key)
        p.speed=speed
        simulate(1/120,key)
        return math.abs(p.speed-speed)*120
    end
    local shift={shift=true}
    local fast=rateAt(cap-200,shift)
    local slower=rateAt(cap-40,shift)
    assert(fast>slower and slower>rateAt(cap-4,shift))
    p.speed=base
    simulate(12,{shift=true})
    assert(math.abs(p.speed-cap)<1e-6)
    simulate(.1,{})
    assert(p.throttle>0 and p.throttle<1 and not p.afterburner and p.speed<cap and p.speed>base)
    simulate(30,{})
    assert(math.abs(p.speed-base)<1e-6)
    simulate(3,{ctrl=true})
    assert(p.speed==f.spec.minimum and p.throttle==-1 and not p.afterburner)
    local ctrl={ctrl=true}
    fast=rateAt(f.spec.minimum+80,ctrl)
    slower=rateAt(f.spec.minimum+30,ctrl)
    assert(fast>slower and slower>rateAt(f.spec.minimum+3,ctrl))
    -- Stalling changes altitude, so recover to the new trim speed.
    simulate(20,{q=true,e=true})
    local trim=f.limits(f.altitude(p.y,p))
    assert(math.abs(p.speed-trim)<1e-6 and math.abs(p.fy)<1e-6)
end
f.reset(p)
p.y=f.worldY(38999)
pilot(3)
assert(not active("hud_stall"))
p.y=f.worldY(39000)
pilot(3)
assert(active("hud_stall"))
p.uy,p.uz,p.fy,p.fz=0,-1,1,0
simulate(3,{shift=true})
assert(math.abs(f.altitude(p.y)-42000)<.001 and p.y<=f.worldY(42000))
p.uy,p.uz,p.fy,p.fz=0,1,-1,0
simulate(1.5,{})
pilot(1)
assert(not active("hud_stall") and f.altitude(p.y)<39000)
for _,mode in ipairs({2,3}) do
    f.reset(p)
    pilot(mode)
    local x0,y0=active("hud_full").pos.x,active("hud_full").pos.y
    local nx,ny=active("vee").pos.x,active("vee").pos.y
    for i=1,180 do
        simulate(1/60,{e=true,d=true,s=true})
        local cam=pilot(mode)
        for _,key in ipairs({"fx","fy","fz","ux","uy","uz","rx","ry","rz"}) do
            assert(p[key]==cam[key])
        end
        assert(active("hud_full").pos.x==x0 and active("hud_full").pos.y==y0)
        assert(active("vee").pos.x==nx and active("vee").pos.y==ny)
    end
end
print("F-16C calibration, power ramps, recovery, altitude limits and both rigid pilot cameras passed")
f.reset(p)
-- Fly through two different finite cloud altitudes. A backwards view
-- and the low-detail path must yield exactly the same local density.
local function density(x,y,z,dir,reduced)
    local q={x=x,y=y,z=z,rx=dir,ry=0,rz=0,ux=0,uy=1,uz=0,fx=0,fy=0,fz=dir}
    AC6Clouds.prepare(q,reduced)
    return AC6Clouds.density
end
for _,point in ipairs({{0,356,2100},{405,1400,1800}}) do
    local x,y,z=unpack(point)
    local middle=density(x,y,z,1,false)
    assert(middle>.8)
    assert(math.abs(middle-density(x,y,z,-1,true))<.001)
    assert(density(x,y,z-710,1,false)<.1 and density(x,y,z+710,1,false)<.1)
end
print("Low and high cloud entry/exit, reverse visibility and reduced detail passed")
for i=0,3 do
    p.fx,p.fz=math.sin(i*math.pi*.5),math.cos(i*math.pi*.5)
    d.begin()
    AC6Camera.hud(p,AC6Camera.view(p,1),1)
    d.finish()
    assert(math.abs(p.heading-i*90)<.1)
    assert(active("hud_simple"))
end
f.reset(p)
for _,size in ipairs({{1067,600},{1280,720},{1920,1080},{1024,768},{2560,1080}}) do
    screenW,screenH=unpack(size)
    d.resize() d.begin() d.jet(p,AC6Camera.view(p,1)) d.finish()
    assert(math.abs(AC6Mesh.burner.u-.5*screenW)<=.5)
    assert(AC6Mesh.burner.v/screenH>.82 and AC6Mesh.burner.v/screenH<.92)
    local function tapes()
        pilot(3)
        local panel=active("hud_full")
        local index=panel.serial-controls.ac6_slot_1.serial+1
        local left,right=controls["ac6_slot_"..(index+1)],controls["ac6_slot_"..(index+2)]
        assert(left.file=="./media/hud_speed"..(math.floor(p.speed/5)%5)..".png")
        assert(right.file=="./media/hud_alt"..(math.floor(f.altitude(p.y)/100)%5)..".png")
        assert(left.size.x==right.size.x and left.size.y==right.size.y and left.size.y%20==0)
        assert(left.pos.x+right.pos.x+left.size.x==2*panel.pos.x+panel.size.x)
        assert(math.abs(left.pos.x-panel.pos.x-panel.size.x*143/880)<=.5)
        assert(math.abs(left.pos.x+left.size.x-panel.pos.x-panel.size.x*173/880)<=.5)
        return {[-1]=left.pos.y,[1]=right.pos.y}
    end
    f.reset(p)
    p.speed=332.5
    local a=tapes()
    assert(a[-1]==a[1])
    p.speed=334.9
    local onlySpeed=tapes()
    assert(onlySpeed[-1]>a[-1] and onlySpeed[1]==a[1])
    p.speed=334.9 p.y=f.worldY(4399)
    local b=tapes()
    assert(b[-1]>a[-1] and b[1]>a[1])
    p.speed=330.1 p.y=f.worldY(4301)
    local c=tapes()
    assert(c[-1]<a[-1] and c[1]<a[1])
    f.reset(p)
end
screenW,screenH=1920,1080
d.resize()
-- Same path into the first pyramid. Camera changes must not affect impact.
local function contact(mode)
    f.reset(p)
    p.x,p.z=-660,800
    for i=1,700 do
        local cam=AC6Camera.view(p,mode)
        local z=p.z
        if AC6Islands.step(p,{},1/120) then
            assert(p.z==0 and p.y==340,"airframe was not reset")
            return i,z
        end
    end
    error("airframe crossed the entire mountain")
end
local hit,zHit=contact(1)
assert(hit==contact(2) and hit==contact(3))
-- Flying away just outside the face: a chase camera behind the tail
-- would enter the mountain, while no point of the airframe touches it.
local boom=false
for z=1690,1800 do
    f.reset(p)
    p.x,p.z=-660,z
    local cam=AC6Camera.view(p,1)
    if cam.arm>0 and cam.arm<.98 and not AC6Islands.step(p,{},1/120) then
        boom=true
        assert(p.z>z)
        break
    end
end
assert(boom,"no safe boom shortening was found")
-- Right wing reaches the sea while the body and first-person eye are clear.
f.reset(p)
p.y=4.8
p.rx,p.ry,p.ux,p.uy=0,-1,1,0
assert(AC6Islands.step(p,{},1/120))
f.reset(p)
p.y=5.3
p.rx,p.ry,p.ux,p.uy=0,-1,1,0
assert(not AC6Islands.step(p,{},1/120))
f.reset(p)
p.pitch,p.yaw=.7,.44
local cam=AC6Camera.view(p,1)
local x,y=AC6Camera.nose(p,cam)
assert(x>d.cx+10 and y<d.cy-10)
local function project(x,y,z)
    local k=d.focal/(x*cam.fx+y*cam.fy+z*cam.fz)
    return d.cx+k*(x*cam.rx+y*cam.ry+z*cam.rz),d.cy-k*(x*cam.ux+y*cam.uy+z*cam.uz)
end
local jetX,jetY=project(p.x-cam.x,p.y-cam.y,p.z-cam.z)
assert(math.abs(jetX-d.cx)<.01 and math.abs(jetY/d.h-.765)<.001)
print("Impact step",hit,"in all views, prior z",zHit,"boom, wing, nose and chase projection passed")
f.reset(p)
local k={d=true}
local sum,peak,updates=0,0,0
local n=1800
local previous=0
for i=1,n do
    if i==400 then k={s=true,d=true,e=true} end
    if i==850 then p.y=100 k={q=true,up=true} end
    if i==1300 then p.y=360 k={w=true,d=true} end
    AC6Islands.step(p,k,1/120)
    AC6Islands.step(p,k,1/120)
    d.begin()
    local mode=(math.floor(i/75)%3)+1
    local cam=AC6Camera.view(p,mode)
    AC6Islands.draw(cam,false)
    local sceneCount=d.count()
    if mode==1 then d.jet(p,cam) elseif mode==2 then d.cockpit(p,cam) end
    AC6Camera.hud(p,cam,mode)
    local used=d.finish()
    assert(active(mode==1 and "hud_simple" or "hud_full"))
    local bg=controls.ac6_slot_1
    assert(bg.file:find("/bay/sea/air") or bg.file=="./media/solid.png")
    assert(bg.pos.x<=0 and bg.pos.y<=0 and bg.pos.x+bg.size.x>=d.w and bg.pos.y+bg.size.y>=d.h)
    local jetStart=sceneCount
    if mode==1 then
        while jetStart<used and not controls["ac6_slot_"..(jetStart+1)].show do
            jetStart=jetStart+1
        end
        assert(jetStart<used and (sceneCount>224 or jetStart<=288))
    end
    local fg=mode==1 and controls["ac6_slot_"..(jetStart+1)] or active("cockpit") or active("vee")
    assert(fg and fg.serial>controls.ac6_slot_1.serial)
    for index=1,used do
        local slot=controls["ac6_slot_"..index]
        local hidden=mode==1 and index>sceneCount and index<=jetStart
        assert(slot.parent=="ac6_flight" and slot.show~=hidden and slot.pos.z==-44)
        if slot.file:find("vapor") then assert(slot.serial<fg.serial or hidden) end
    end
    if mode==1 then
        assert(fg.show and active("f16/body")==fg and not active("cockpit"))
        used=used-(jetStart-sceneCount)
    elseif mode==2 then
        local glass=active('cockpit')
        assert(glass.show and math.abs(glass.pos.x+glass.size.x*.5-d.cx)<=1)
        assert(glass.pos.y+glass.size.y>d.h and math.abs(glass.size.x-1.5*glass.size.y)<2)
    else assert(not active("cockpit")) end
    sum=sum+used
    peak=math.max(used,peak)
    if i%7==0 then
        for id,o in pairs(controls) do
            if o.show and o.file then
                assert(o.size.x>0 and o.size.x<=screenH*3.1 and o.size.y>0 and o.size.y<=screenH*3.1,id)
                assert(o.pos.x==o.pos.x and o.pos.y==o.pos.y)
            end
        end
    end
end
local pool=0
for id in pairs(controls) do pool=pool+1 end
print("Stress test",n,"frames, mean active",math.floor(sum/n),"peak",peak,"pool",pool)
-- Exercise expansion, contraction, and a menu between two spans of scenery.
local ink=Colour(255,255,255,255)
d.begin()
d.finish() -- discard the retained F-16 before testing with a single marker
for _,world in ipairs({143,206,224,225,251,292,327,129,352,20,0,144,214,225,210}) do
    d.begin()
    for i=1,world do d.sprite(1,i,0,1,1,-44,ink) end
    if world==0 then
        d.sprite(1,0,0,1,1,-44,ink)
        assert(d.finish()==1)
    else
        if not d.airspace(true) then
            d.sprite(7,0,0,1,1,-44,ink)
            d.retain()
        end
        local last=d.finish()
        if world==143 or world==206 or world==224 then assert(last==225) end
        assert(last>world and controls['ac6_slot_'..last]==active('jet'))
        for id,o in pairs(controls) do
            local j=tonumber(id:match('^ac6_slot_(%d+)$'))
            if j then assert(o.show==(j<=world or j==last),id) end
        end
    end
end
AC6Draw.destroy()
""")
