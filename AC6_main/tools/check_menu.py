"""Exercise actual menu input, stream routing and both impact sequences."""
from pathlib import Path
import sys,os,subprocess
base=Path('tools/check.py').read_text().split('tex={}')[0]
base=base.replace('AC6Menu.home=function() AC6Music.startMatch() end','')
if '--release' in sys.argv:os.chdir('../.build/AC6_main')
exec(base)
lua.execute("""
local M,C=AC6Menu,AC6Crash
local current,id,impactAt=nil,0,nil
local ui,events=nil,{}
local prompt,question,prompts=nil,nil,0
function StartStream(file,gain)
    local name=file:match("/media/menu/(%a+)%.mp3$")
    if name and name:match("^wing") then
        assert(not prompt and gain>0 and gain<=1)
        prompts=prompts+1
        prompt,question=20000+prompts,name
        return prompt
    end
    if name then
        events[#events+1]={name=name,gain=gain,overlap=ui~=nil}
        ui=10000+#events
        return ui
    end
    if file:find("/m01/line") then return 9000 end
    if file=='./media/impact.mp3' then
        assert(not current and not impactAt)
        impactAt=now
        return 9001
    end
    assert(not current and gain>=0 and gain<=1)
    current=file id=id+1 return id
end
function StopStream(n)
    if n==prompt then prompt,question=nil,nil OnStreamComplete(n,false)
    elseif n==ui then ui=nil OnStreamComplete(n,false)
    elseif n==9001 then impactAt=nil OnStreamComplete(n,false)
    elseif n==id then current=nil OnStreamComplete(n,false) end
end
function Log(s) if not s:find('playing') and not s:find('loaded') and not s:find('draw=') then error(s) end end
local step=AC6Weapons.step
function AC6Weapons.step(p,k,scene) pilot=p step(p,k,scene) end
local function tap(...)
    for _,k in ipairs({...}) do OnKey(k,true) OnKey(k,false) run(2) end
end
Load(true) run(6)
assert(M.page=='main' and not pilot and active("menu/ui/zh/main1line") and current:find("/music/42.mp3"))
local function inactive(row)
    local page,selected=M.page,M.row
    function GetMousePos() return Vec3(280*screenW/1920,(231+68*(row-1))*screenH/1080) end
    run(1) tap('mouse left') GetMousePos=nil
    assert(M.page==page and M.row==selected)
end
inactive(5) inactive(6)
assert(not active("menu/ui/zh/main5") and not active("menu/ui/zh/main6"))
assert(#events==0)
tap('up') assert(M.row==4 and events[1].name=='select')
tap('enter') assert(M.page=='stats' and events[2].name=='confirm')
tap('b') assert(events[3].name=='back')
tap('down') assert(M.page=='main' and M.row==1)
tap('enter') inactive(3)
tap('enter','up','up')
assert(M.page=='difficulty' and not M.free and M.row==5)
inactive(6)
tap('down') assert(M.row==1)
tap('b','up','enter')
assert(M.page=='gallery' and M.row==3)
for _,i in ipairs({1,2,5,6}) do inactive(i) end
tap('enter') assert(M.page=='results')
tap('b','down','enter') assert(M.page=='battle' and M.row==1)
tap('mouse right','down') assert(M.page=='gallery' and M.row==7)
tap('b','down','b')
tap('a','up','enter','up','enter')
assert(M.page=='player' and M.row==1)
assert(active('menu/ui/zh/musicbuttons'))
local function pressAt(x,y)
    function GetMousePos() return Vec3(x*screenW/1920,y*screenH/1080) end
    run(2) tap('mouse left') GetMousePos=nil
end
pressAt(1150,1000) run(18) assert(current:find('/music/1.mp3'))
pressAt(1610,1000) assert(not current)
pressAt(1390,1000) assert(M.page=='gallery')
tap('enter','mouse right') assert(M.page=='gallery')
tap('enter')
tap("a") assert(M.row==31 and not current)
tap("w") assert(M.row==40)
tap("d") assert(M.row==10)
tap("s") assert(M.row==1)
tap("left","up","right","down") assert(M.row==1)
tap("enter","x") run(20) assert(not current and not M.status)
tap("enter","backspace") run(22)
assert(M.page=='gallery' and current:find('/music/42.mp3'))
tap('enter')
tap("enter","down","enter") run(10) assert(not current)
run(5) assert(current:find('/music/2.mp3'))
tap('x')
for i=1,40 do
    M.row=i tap('enter')
    assert(not current and not M.status)
    assert(active('menu/ui/zh/bgm'..i) and active('menu/ui/zh/song'..i))
    run(12) assert(not current)
    run(3)
    if i>=39 then assert(current=='./media/gameover_'..(i-38)..'.mp3')
    else
        local file=i<=22 and i or i==23 and 41 or i==24 and 42 or i==38 and 43 or i+1
        assert(current:find('/music/'..file..'.mp3'),current)
    end
    assert(not M.status and not active('menu/val17') and not active('menu/val18'))
    tap('x') assert(not current and not M.status)
end
M.row=39 tap("enter","b") run(24)
assert(M.page=='gallery' and current:find('/music/42.mp3'))
tap('enter')
M.row=23 tap("enter")
paused=true run(30) paused=false assert(not current)
run(17) assert(current:find('/music/41.mp3'))
tap("x")
-- Simulate a subscribed pack that predates the locally installed menu tracks.
local original=dofile
function dofile(name)
    if name=="mods/3858208257/catalog.lua" then
        AC6MusicTracks={["01A"]="music/1.mp3"}
    else return original(name) end
end
local prior=AC6Music
dofile("scripts/audio.lua")
assert(AC6Music.play("01A") and current=="mods/3858208257/music/1.mp3")
for i,k in ipairs({"CAMPAIGN_MENU1","CAMPAIGN_MENU2","PRACTICE"}) do
    assert(AC6Music.play(k) and current=="mods/AC6_music/music/"..(40+i)..".mp3")
end
AC6Music.stop()
AC6Music=prior dofile=original
tap('b','b','up') assert(M.page=='campaign' and M.row==2)
tap('enter','up','up') assert(M.page=='difficulty' and M.free and M.row==6)
tap('enter','enter','enter','space')
assert(M.page=='prep' and M.level==6)
inactive(4)
tap('down','down','down') assert(M.row==5)
tap('up') assert(M.row==3)
tap('up','up','enter','enter','enter')
assert(M.page=='wingplane' and AC6Hangar.wing and active('menu/hangar_ui/zh/wing'))
assert(question=="wingplane" and prompts==1)
-- Future campaign inventory can provide an alternative to the starter pair.
assert(AC6Hangar.unlockAircraft('F/A-18F'))
AC6Hangar.inventory[5]={}
tap('down') assert(M.row==5)
tap('s') assert(M.row==1)
assert(question=="wingplane" and prompts==1)
tap('w','enter')
assert(question=="wingweapon" and prompts==2)
tap('enter')
assert(question=="wingready" and prompts==3)
assert(M.standby and M.wingPlane==5 and active('menu/hangar_ui/shortSAAM'))
local hangarTrack=id
tap('enter') run(82)
assert(not prompt)
assert(events[#events].name=="garuda" and ui and current:find('music/31.mp3') and id==hangarTrack)
assert(M.page=="departure" and not pilot and AC6HangarScene.wing==5 and AC6HangarScene.wingWeapon=="SAAM")
assert(active("menu/hangar_ui/zh/standby") and not active("menu/hangar_ui/zh/deploy_buttons"))
tap("space","b","enter","mouse left") run(220)
assert(M.page=="departure" and not pilot and active("menu/m01/departure_card"))
assert(active("menu/m01/zh/sortie_practice") and active("menu/m01/zh/sortie_level6"))
assert(events[#events].name=="reveal" and not current)
tap("enter") run(3)
assert(events[#events].name=="confirm" and current:find("music/1.mp3"))
assert(not M.page and #pilot.weapons.targets==0 and pilot.remainingTicks<216000)
local log=AC6Gallery.log
assert(log.sorties==1 and log.ticks==pilot.weapons.tick)
local wing=pilot.weapons.friends[pilot.weapons.wingman]
assert(wing and wing.model=='f18' and wing.specialWeapon=='SAAM' and wing.specialAmmo==18)
wing.specialAmmo=7
AC6Sortie.leave(pilot,1,false)
local resumed=AC6Sortie.restore(true)
local restored=resumed.weapons.friends[resumed.weapons.wingman]
assert(restored~=wing and restored.specialWeapon=="SAAM" and restored.specialAmmo==7)
AC6Hangar.inventory[5]=nil
local clock=pilot.remainingTicks
tap('backspace') run(80)
assert(M.paused and pilot.remainingTicks==clock)
local frozen=log.ticks
run(30)
assert(log.ticks==frozen and log.sorties==1)
tap('enter') assert(not M.page and pilot.remainingTicks<clock)
assert(log.ticks>frozen and log.sorties==1)
Load(true) run(4)
tap('down','down','enter','enter','enter') assert(AC6Settings.pitch==2)
tap('enter','b','up','enter') assert(M.page=="audio")
tap('down','a') assert(AC6Settings.musicVolume==69)
tap('d') assert(AC6Settings.musicVolume==70)
tap('b','b','up','up','enter','down','enter','enter')
assert(M.page=='map' and current:find('music/41.mp3'))
tap('a') assert(M.page=='map' and M.row==15)
tap('d') assert(M.page=='map' and M.row==1)
tap('mouse right') assert(M.page=='difficulty')
tap('space','backspace') assert(M.page=='difficulty')
tap('enter','d','d','d','space') assert(M.page=='intro' and M.mission==4)
tap('backspace') assert(M.page=='map' and M.row==4)
pressAt(223,341) assert(M.page=='intro')
tap('backspace') assert(M.page=='map' and M.row==1)
tap("right") assert(M.page=="map" and M.row==2)
tap("right","enter") assert(M.page=="intro" and M.mission==3)
tap("backspace") assert(M.page=="map" and M.row==3)
tap("right","enter") assert(M.page=="intro" and M.mission==4)
for _,lang in ipairs({"en","ru","zh"}) do
    AC6Settings.locale=lang
    run(2)
    local card=active("menu/m04/"..lang.."/intro")
    assert(card and not active("menu/base") and card.pos.x==0 and card.pos.y==0)
    assert(card.size.x==screenW and card.size.y==screenH)
end
tap("backspace") assert(M.page=="map" and M.row==4)
for i=5,15 do tap("right","enter") assert(M.page=="map" and M.row==i and M.status==13) end
tap('right','enter') run(242)
assert(M.page=='brief')
tap('space') assert(M.page=='prep' and current:find('music/41.mp3')) tap('enter')
local H=AC6Hangar
local function live(k)
    local scene=AC6HangarScene
    assert(not active("menu/hangar_f16/"..k) and active("menu/hangar_ui/falloff"))
    if k=="aircraft" then return scene.phase=="aircraft" and scene.lead==1 and active("menu/hangar_ui/zh/choose") end
    if k=="formation" then return scene.phase=="ready" and scene.wing and active("menu/hangar_ui/zh/wingLabel") end
    return scene.phase=="weapon" and (scene.which and scene.wingWeapon or scene.leadWeapon)==k
end
assert(M.page=="hangar" and live("aircraft") and current:find("music/31.mp3"))
assert(not active("menu/hangar") and not active("menu/hangar_ui/zh/action1"))
local song=id
tap('tab') assert(H.page==2)
for _,key in ipairs({'down','w','up','s'}) do
    tap(key)
    assert(M.page=="hangar" and M.row==1 and H.page==2 and live("aircraft") and not H.dialog)
end
tap('down','enter')
assert(M.page=='loadout' and live('XMA4') and not active('menu/ui/zh/loadout_head'))
for _,key in ipairs({'d','right','left','a','s','up','w','down'}) do
    tap(key) assert(M.row==1 and H.slot==1 and live('XMA4') and not H.notice)
end
H.inventory[1].RCL=true
tap('d') assert(M.row==3 and live('RCL'))
tap('left') assert(M.row==1 and live('XMA4'))
H.inventory[1].RCL=nil
tap('a','a','tab') assert(M.row==1 and live('XMA4') and H.page==2)
tap('mouse right') assert(M.page=='hangar' and live('aircraft') and M.row==1)
local function click(x,y)
    function GetMousePos() return Vec3(x*screenW/1920,y*screenH/1080) end
    run(2) tap('mouse left') GetMousePos=nil
end
click(1530,80) assert(M.page=='hangar' and not H.dialog)
assert(H.unlockAircraft('F-22A'))
-- An old cursor or a sold optional weapon must not bypass the inventory check.
H.enter(14) assert(H.index==1 and not H.slot)
H.enter(1,3,true) assert(H.index==1 and H.slot==1)
H.enter(1)
H.pointer(1550,713,false) assert(H.index==1)
click(1550,713)
tap('tab')
assert(M.page=='hangar' and H.index==1 and H.page==2 and not H.dialog)
assert(live('aircraft') and active('menu/hangar_ui/row1') and not active('menu/hangar_ui/row14'))
assert(not active('menu/hangar_ui/plan14') and not active('menu/hangar_ui/zh/desc14_1'))
click(1580,226) assert(M.page=='loadout' and live('XMA4'))
H.pointer(318,450,false) assert(H.slot==1)
click(318,450) assert(M.page=='loadout' and live('XMA4') and not H.notice)
click(428,450) assert(M.page=='loadout' and H.slot==1 and not M.standby)
click(193,450) assert(M.page=='wingplane' and H.index==1 and H.wing)
click(1550,713) assert(M.page=='wingplane' and H.index==1 and not active('menu/hangar_ui/row14'))
click(1580,226) assert(M.page=='wingloadout' and active('menu/hangar_ui/zh/wing'))
click(318,450) assert(not M.standby and live('XMA4') and not H.notice)
click(193,450) assert(M.standby and live('formation') and not active('menu/ui/zh/confirm'))
assert(active("menu/hangar_ui/zh/deploy_question") and active("menu/ui/zh/buttons"))
tap("mouse right") assert(not M.standby and M.page=='wingloadout' and live('XMA4'))
assert(events[#events].name=="back")
tap('b') assert(M.page=='wingplane')
tap('backspace') assert(M.page=='loadout' and live('XMA4') and song==id)
tap('b','b') assert(M.page=='prep' and current:find('music/41.mp3'))
tap('enter')
click(1280,1005) assert(M.page=='loadout' and live('XMA4'))
click(1280,1005) assert(M.page=='wingplane' and current:find('music/31.mp3'))
tap('enter','enter')
assert(M.standby and live('formation') and current:find('music/31.mp3'))
tap('down','tab') assert(M.standby and H.slot==1)
assert(active("menu/hangar_ui/zh/deploy_question"))
hangarTrack=id
click(1600,1005) run(12)
assert(current:find('music/31.mp3') and id==hangarTrack)
assert(active("menu/hangar_ui/zh/deploy_order") and not active("menu/hangar_ui/zh/deploy_question"))
assert(events[#events].name=="garuda" and ui)
local launches=0
for _,event in ipairs(events) do
    assert(not event.overlap and event.gain>0 and event.gain<=1)
    if event.name=="garuda" then launches=launches+1 end
end
assert(launches==2 and M.page=="departure")
run(310)
assert(AC6Departure.ready and M.page=="departure" and not current)
click(1660,1005) run(12)
print("Keyboard and mouse cues, isolated UI audio and two confirmed sorties passed")
assert(not M.page and pilot.weapons.mode==1 and pilot.weapons.racks[2].ammo==40)
assert(current:find('music/1.mp3'))
assert(pilot.weapons.friends[pilot.weapons.wingman].model=='f16')
local terrain=AC6Bay.isLand
for i,kind in ipairs({'sea','land'}) do
    AC6Bay.isLand=function() return i==2 end
    pilot.y=-10
    run(3)
    AC6Bay.isLand=terrain
    assert(C.active and impactAt and current=='./media/gameover_1.mp3' and active('crash/failed'))
    assert(C.eventData.kind==kind and active('crash/fire0') and not active('crash/'..kind..'0'))
    StopStream(9001)
    assert(current=='./media/gameover_1.mp3')
    local t,ammo=pilot.remainingTicks,pilot.weapons.gunAmmo
    tap('space','mouseleft') run(8) assert(C.t<.85)
    paused=true run(80) paused=false assert(C.t<.85)
    run(225)
    assert(pilot.remainingTicks==t and pilot.weapons.gunAmmo==ammo and active('crash/retry'))
    if i==1 then
        tap('enter')
        assert(not C.active and pilot.score==0 and pilot.weapons.gunAmmo==800)
    else
        tap('down','enter') assert(M.page=='prep' and not C.active and not M.paused)
    end
end
AC6Bay.isLand=terrain
assert(M.stats[2]==2)
screenW,screenH=1024,768
tap('up')
function GetMousePos() return Vec3(233,420) end
run(3) tap("mouse left") assert(M.page=="campaign")
GetMousePos=nil
assert(AC6Sortie.saved.restart)
tap('enter') assert(M.page=='brief' and M.free)
tap('space','enter','enter','enter','enter','enter','enter')
run(310) tap('enter')
assert(not M.page and not AC6Sortie.saved and pilot.damage==0 and pilot.weapons.mode==1)
OnExit() assert(not locked and not current and not next(controls))
for k,c in pairs(controls) do assert(false,k) end
function textures()
    for i=1,32 do
        local k,v=debug.getupvalue(AC6Draw.sprite,i)
        if k=="images" then return v end
    end
end
""")
for _,file in g.textures().items():assert Path(file).is_file(),file
for name in ['impact','gameover_1','gameover_2']:
    subprocess.run([os.environ.get('FFMPEG','ffmpeg'),'-v','error','-i',f'media/{name}.mp3','-f','null','-'],check=True)
print('Menu restrictions, free flight, map, hangar, weapons, pause, impacts, retry/exit and 40 stream routes passed')
