"""Live hangar inspections through Forts' input, menu and native sprite emulators."""
from pathlib import Path
from PIL import Image
from functools import lru_cache

exec(Path('tools/check_render.py').read_text(encoding='utf8').split('scene = """')[0])
base = fixture.replace('AC6Menu.home=function() AC6Music.startMatch() end','')
base = base.replace('Load(true)', 'swaps=0 changes=0\n'+native+'\nLoad(true)')
exec(base)
@lru_cache(None)
def mask(path):
    with Image.open(path) as im:
        return im.convert('RGBA').getchannel('A')

def opaque(path,u,v):
    a=mask(path)
    return a.getpixel((int(a.width*u),int(a.height*v)))>128

g.opaquePixel=opaque
lua.execute("""
local M,H,L,D=AC6Menu,AC6Hangar,AC6HangarScene,AC6Draw
local function tap(...)
    for _,key in ipairs({...}) do OnKey(key,true) OnKey(key,false) run(2) end
end
local originalLog=Log
function Log(msg) if not msg:find("playing") then originalLog(msg) end end
Load(true) run(5)
tap("enter","enter","enter","enter","space","down")
assert(M.page=="prep")
local opened,locks=0,0
function PlayMovie() opened=opened+1 return false end
function GetMovieTime() return 0 end
function EndMovie() opened=opened+1 end
function PauseMovie() opened=opened+1 end
function LockControls(v) locked=v locks=locks+1 end
local function piece(i)
    local front,prepared=controls["ac6_piece_"..i],controls["ac6_launch_"..i]
    if prepared and prepared.show then
        assert(not front or not front.show)
        return prepared
    end
    return front or prepared
end
local function inspect()
    local n,geometry=0,0
    local r=math.min(screenW/1920,screenH/1080)
    local x,y=(screenW-1920*r)/2,(screenH-1080*r)/2
    -- The final two opaque bars cover the full bleed of glows and beams.
    if x>.01 or y>.01 then
        local l,h=piece(D.count()-1),piece(D.count())
        assert(l.show and h.show and l.file:find("/solid.png") and h.file==l.file)
        assert(l.color[4]==255 and l.color==h.color and l.pos.x==0 and l.pos.y==0)
        if x>.01 then
            assert(l.size.x==x and h.size.x==x and h.pos.x==screenW-x and l.size.y==screenH and h.size.y==screenH)
        else
            assert(l.size.y==y and h.size.y==y and h.pos.y==screenH-y and l.size.x==screenW and h.size.x==screenW)
        end
    end
    local prev=nil
    for i=1,D.capacity() do
        local c=piece(i)
        local group=tonumber(c.parent:match("^ac6_bay_(%d+)$"))
        assert(group and (not prev or group<=prev and group>=prev-1))
        assert(i<=96 or c.parent~=piece(i-96).parent,"oversized native batch at "..i)
        prev=group
        local parent=controls[c.parent]
        assert(parent.parent=="" and parent.anchor==8 and parent.pos.x==0 and parent.pos.y==0)
        assert(parent.size.x==screenW and parent.size.y==screenH)
        if c.show then
            assert(i<=D.count() and c.file and c.color and c.size.x>0 and c.size.y>0)
            assert(not c.file:find("/hangar_f16/") and not c.file:find("/hangar_ui/base"))
            assert(not c.file:find("/hangar_ui/plan") and not c.file:find("/hangar_ui/profile"))
            if not c.file:find("/menu/") then
                geometry=geometry+1
                assert(c.pos.x<screenW and c.pos.x+c.size.x>0 and c.pos.y<screenH and c.pos.y+c.size.y>0)
            end
            n=n+1
        end
    end
    -- Every visible native sprite must be in that ordered list. A warm
    -- group must never paint over the preview or leave old siblings up.
    local visible=0
    for id,c in pairs(controls) do
        if c.file and c.show and id~="ac6_corner" then
            visible=visible+1
            assert(c.parent:match("^ac6_bay_"))
        end
    end
    assert(visible==n)
    assert(geometry>260 and n==D.worldCount(),n.." vs "..D.worldCount())
    return geometry
end
-- Compare the retained native slots with a direct submit, including
-- source file, order, colour, position and size. Ignore unused slots.
local function frameCommands()
    local list={}
    for i=1,D.capacity() do
        local c=piece(i)
        if c.show then
            local p,s,v=c.pos,c.size,c.color
            list[#list+1]=table.concat({c.file,p.x,p.y,s.x,s.y,v[1],v[2],v[3],v[4]},"|")
        end
    end
    return table.concat(list,";")
end
local function compareDirect()
    local a,b,optimized=D.beginBay,D.endBay,frameCommands()
    D.beginBay,D.endBay=function() end,function() end
    L.revision=L.revision+1
    M.draw(0,{},true)
    D.beginBay,D.endBay=a,b
    assert(frameCommands()==optimized,"order or material mismatch in "..L.phase)
    L.revision=L.revision+1
    M.draw(0,{},true)
    assert(frameCommands()==optimized,"rebind mismatch in "..L.phase)
end
tap("enter") run(20)
assert(M.page=="store" and L.phase=="aircraft" and L.lead==1 and not L.wing)
assert(active("menu/hangar_ui/zh/balance") and locked)
local yaw=L.yaw
local geometry=inspect()
local writes=calls
run(600)
assert(L.yaw==yaw and geometry>800 and calls==writes)
for i=1,100 do M.draw(0,{},true) end
assert(calls==writes and opened==0 and locks==0)
tap("tab") assert(H.page==2 and L.phase=="aircraft")
tap("x","q","8","4","2","6")
assert(L.yaw==yaw and H.page==2 and not H.slot and not H.dialog and M.page=="store")
assert(not active("menu/hangar_ui/zh/review") and active("menu/hangar_ui/zh/camera"))
local height=L.height
tap("NumPad 8") assert(L.height>height)
tap("num_2") assert(math.abs(L.height-height)<.001)
tap("KP4") local left=L.yaw
tap("Keypad6") assert(L.yaw~=left and math.cos(L.yaw-yaw)>.9999)
OnKey("Numpad 6",true) OnKey("Numpad 2",true) run(24)
OnKey("Numpad 6",false) OnKey("Numpad 2",false) run(1)
assert(L.height<height-1 and math.cos(L.yaw-yaw)<.97)
local stopped=L.yaw
writes=calls run(120)
assert(L.yaw==stopped and writes==calls)
-- An unsubmitted fraction of a turn must not advance on paused renders.
M.draw(1/120,{bay6=true})
M.draw(0,{},true)
assert(L.yaw==stopped)
M.draw(1/120,{})
assert(L.yaw~=stopped)
stopped=L.yaw
OnKey("numpad4",true) OnKey("numpad6",true) run(5)
OnKey("numpad4",false) OnKey("numpad6",false)
assert(L.yaw==stopped and H.index==1)
screenW,screenH=2560,1080 run(2)
local c=active("menu/hangar_ui/zh/aircraft")
assert(c.pos.x==468 and c.pos.y==44 and c.size.x==1290)
inspect()
for j=1,60 do M.draw(1/9,{bay6=true}) inspect() end
screenW,screenH=1440,1080 run(2)
c=active("menu/hangar_ui/zh/aircraft")
assert(c.pos.y==168 and c.size.x==967.5)
inspect()
for j=1,60 do M.draw(1/9,{bay4=true}) inspect() end
screenW,screenH=1920,1080 run(2)
paused=true run(2)
local z=L.yaw
run(40) assert(L.yaw==z)
paused=false run(2)
tap("enter","enter")
assert(H.slot==2 and L.leadWeapon=="UGB" and L.phase=="weapon")
local x=L.yaw
tap("x","q") assert(L.yaw==x and H.slot==2 and M.page=="store")
OnKey("numpad2",true) run(125) OnKey("numpad2",false)
assert(L.height>=.8 and L.height<1 and H.slot==2)
tap("left") assert(L.leadWeapon=="XMA4")
tap("left") assert(L.leadWeapon=="RCL")
compareDirect()
tap("b","s")
assert(active("menu/hangar_ui/zh/unknown") and not L.lead)
tap("w") run(1000,1/1000)
assert(L.lead==1 and not L.wing and L.phase=="aircraft")
tap("b") assert(M.page=="prep" and locked and locks==0 and opened==0)
assert(not controls.ac6_bay_0001 and not controls.ac6_piece_1 and controls.ac6_slot_1.show)
tap("up") M.free=true
H.inventory[1].UGB,H.inventory[1].RCL=true,true
tap("enter") run(15)
assert(M.page=="hangar" and L.lead==1 and L.wing==1 and not L.which)
assert(not active("menu/hangar_ui/zh/balance") and active("menu/hangar_ui/zh/choose"))
tap("v")
assert(H.inspect and not active("menu/hangar_ui/zh/choose") and not active("menu/hangar_ui/row1"))
local angle=L.yaw
tap("x","q") assert(L.yaw==angle and H.inspect)
tap("numpad6") assert(L.yaw~=angle and H.inspect)
tap("mouseleft")
assert(M.page=="hangar" and not H.inspect and active("menu/hangar_ui/zh/choose"))
L.reset() run(2)
-- The second model must project to a different physical location even if
-- the pilot and wingman both fly a Falcon. Do not touch the flight mesh.
local a,b=AC6HangarGeometry.pixel(0,2,0)
local u,v=AC6HangarGeometry.pixel(21,2,0)
assert(math.abs(b-v)>100)
local n=L.yaw
function GetMousePos() return Vec3(475,1001) end
tap("mouseleft") GetMousePos=nil
assert(L.yaw==n and M.page=="hangar" and M.row==1 and not H.inspect)
for i=2,15 do assert(not active("menu/hangar_ui/row"..i)) end
assert(active("menu/hangar_ui/dash") and active("menu/hangar_ui/paint_locked"))
tap("enter","right","enter")
assert(M.page=="wingplane" and L.which and L.leadWeapon=="UGB")
tap("enter","left")
assert(L.wingWeapon=="RCL" and L.leadWeapon=="UGB")
tap("enter")
assert(M.standby and L.phase=="ready" and L.wingWeapon=="RCL" and L.leadWeapon=="UGB")
assert(active("menu/hangar_ui/zh/deploy_question") and not active("menu/hangar_ui/zh/camera"))
local ready=L.height
tap("numpad8") assert(M.standby and L.height>ready)
inspect()
compareDirect()
tap("b","b","b","b")
assert(M.page=="hangar" and not L.which)
local peak=0
for k=1,144 do
    M.draw(1/21.6,{bay6=true})
    peak=math.max(peak,inspect())
    if k%12==0 then compareDirect() end
end
assert(opened==0 and locks==0)
print("Full orbit: peak visible geometry",peak,"slots reserved",D.capacity())
tap("b")
assert(M.page=="prep" and not active("menu/hangar_ui/falloff") and not active("menu/hangar_ui/zh/choose"))
-- The removed shortcuts are inert on both pilots' loadout screens.
tap("enter","enter","right","tab")
assert(M.page=="loadout" and H.slot==2 and H.page==2)
tap("q","x")
assert(M.page=="loadout" and H.slot==2 and H.page==2 and not M.standby)
tap("enter","enter","left","q","x")
assert(M.page=="wingloadout" and H.wing and M.slot==2 and H.slot==3)
local y=L.height tap("num2")
assert(L.height<y and M.slot==2 and H.slot==3)
tap("enter") assert(M.standby)
local before=frameCommands()
for i=1,70 do M.draw(1/60,{}) end
assert(before==frameCommands() and controls.ac6_launch_480 and not controls.ac6_launch_480.show)
inspect()
local idleCalls=calls
for i=1,60 do M.draw(1/60,{}) end
assert(idleCalls==calls)
tap("enter")
assert(M.page=="departure" and L.phase=="departure" and L.wing==1)
assert(D.bayPrepared>1500)
assert(L.leadWeapon=="UGB" and L.wingWeapon=="RCL" and L.openFraction==0)
local last,swaps=0,0
for i=1,176 do
    M.draw(1/60,{bay8=true,bay4=true})
    assert(L.openFraction>=last and L.height<1 and L.yaw>0 and L.yaw<math.pi/2)
    if i<40 then assert(L.openFraction==0) end
    last=L.openFraction
    swaps=swaps+D.binds
    inspect()
end
assert(last>.93 and swaps<176*100)
assert(opened==0 and locks==0)
print("Hangar door shot: mean sprite changes",swaps/176)
for i=1,40 do M.draw(1/60,{}) end
assert(AC6Departure.ready and not controls.ac6_bay_0001 and not controls.ac6_piece_1)
assert(not controls.ac6_launch_480 and controls.ac6_slot_1.show)
-- Probe the actual masks in front-to-back order at the main wheel centre.
-- A low camera sees rubber. Above it, the stabilizer must cover the same
-- wheel on both sides of the narrow/broad painter-order transition.
do
    local G,range=AC6HangarGeometry,{}
    for _,wing in ipairs({false,true}) do
        for _,height in ipairs({6.6,1.4}) do
            for _,angle in ipairs({84,86,88,90,92,94,96}) do
                local yaw,x=math.rad(angle),wing and 21 or 0
                D.begin(true)
                G.camera(x-16.7*math.cos(yaw),height,-16.7*math.sin(yaw),yaw,
                    math.atan((height-2.02)/16.7),1690,1010,540)
                D.beginBay()
                AC6HangarAircraft.draw(1,"XMA4",x,0,wing,false)
                D.endBay(range)
                D.finish()
                local u,v=G.pixel(x+(angle<90 and -1.21 or 1.21),2.02-1.675,-1.12)
                local top,rubber
                for j=D.count(),1,-1 do
                    local c=piece(j)
                    if c.show then
                        local a,b=(u-c.pos.x)/c.size.x,(v-c.pos.y)/c.size.y
                        if a>=0 and a<1 and b>=0 and b<1 and opaquePixel(c.file,a,b) then
                            top=top or c.color[1]
                            if c.color[1]==13 then rubber=true end
                        end
                    end
                end
                assert(rubber and (height<2 and top==13 or height>2 and (top==78 or top==64)),angle)
            end
        end
    end
end
-- The twin-engine meshes have more fans and nacelles than the starter.
-- Sweep all four pairings and check the retained batches against direct submission.
M.free=true
M.missionMenu(2,false)
H.unlockForMission(4)
H.inventory[2]={XMA4=true,GPB=true,SFFS=true}
H.inventory[3]={FAEB=true,XAGM=true}
tap("enter")
assert(M.page=="hangar")
for _,k in ipairs({{2,2},{2,3},{3,2},{3,3}}) do
    local p,w=k[1],k[2]
    local maxgeo=0
    M.plane,M.wingPlane,M.slot,M.wingSlot=p,w,2,2
    H.enter(p)
    L.reset()
    M.draw(.01,{})
    assert(L.lead==p and L.wing==w)
    for i=1,48 do
        M.draw(6.6666667/48,{bay6=true})
        maxgeo=math.max(maxgeo,inspect())
        if i%12==0 then compareDirect() end
    end
    M.standby=true
    for i=1,8 do M.draw(.02,{}) end
    maxgeo=math.max(maxgeo,inspect())
    compareDirect()
    M.standby=false
    print("Airframes",p,w,"max geometry",maxgeo,"capacity",D.capacity())
end
OnExit()
assert(not locked and not next(controls))
""")
for folder in ('hangar_ui','m02','m03'):
    for lang in ('zh','en','ru'):
        for page in ('choose','aircraft','weapons','standby','unknown'):
            with Image.open(Path('media/menu')/folder/lang/(page+'.png')) as im:
                assert im.mode=='RGBA' and im.size==(1290,118)
                assert im.getbbox()[0]>0 and im.getbbox()[2]<im.width
print('Live hangar, loadout, two-ship staging, camera, freeze, clipping and cleanup passed')
