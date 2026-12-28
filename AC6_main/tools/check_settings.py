"""Check local settings and translatable layers against the live menu router."""
from pathlib import Path
import os,sys
base=Path('tools/check.py').read_text().split('tex={}')[0]
base=base.replace('AC6Menu.home=function() AC6Music.startMatch() end','')
if '--release' in sys.argv:os.chdir('../.build/AC6_main')
exec(base)
lua.execute("""
local S,M,A=AC6Settings,AC6Menu,AC6Music
local streams,id,adjust={},0,0
function Log(s) if not s:find("playing") and not s:find("loaded") and not s:find("draw=") then error(s) end end
function StartStream(f,v)
    assert(v>=0 and v<=1)
    if f:match("/media/menu/%a+%.mp3$") then
        streams[9002]={file=f,gain=v,mode="ui"}
        return 9002
    end
    id=id+1 streams[id]={file=f,gain=v,mode="stream"} return id
end
function StartMusic(f,loop,random)
    id=id+1 streams[id]={file=f,mode="music"} return id
end
function StopStream(n) streams[n]=nil OnStreamComplete(n,false) end
function AdjustStreamVolume(n,t,v) assert(streams[n]) streams[n].gain=v adjust=adjust+1 end
local function tap(...)
    for _,k in ipairs({...}) do OnKey(k,true) OnKey(k,false) run(2) end
end
local stock={}
function ExecuteInScript(file,team,code)
    if file=="scripts/music.lua" then
        assert(team==1)
        stock[#stock+1]=code
    end
end
function Language() return "Russian" end
OnRestart() run(2)
assert(stock[1]=="PauseMusic(0)")
assert(S.locale=="ru" and S.language==1 and S.subtitles==1)
assert(S.musicMode==1 and S.fxMode==1 and S.musicVolume==70 and S.fxVolume==70)
assert(streams[id].file:find("/music/42.mp3") and math.abs(streams[id].gain-.7)<.0001)
assert(streams[id].mode=="stream")
assert(S.caption({en="a",ru="b"})=="b")
tap("down","down","enter","enter")
assert(M.page=="controller")
tap("enter","down","enter","down","enter")
assert(S.pitch==2 and S.camera==2 and S.axes==2)
for k,v in pairs({q="a",a="q",e="d",d="e",w="s",s="w"}) do assert(S.flightKey(k)==v) end
tap("b","down","enter","up","enter")
local voice,sub=S.dialogue()
assert(voice=="en" and not sub and not S.caption({en="a"}))
tap("enter","down","enter","down","enter","down","down","enter")
assert(S.language==3 and S.locale=="en" and S.caption({en="a",ru="b"})=="a")
tap("down","enter")
assert(M.page=="display" and M.row==1 and S.display==1 and S.instruments==1 and S.fortsMusic==1)
tap("d","down")
assert(S.display==2 and active("menu/ui/en/display2h") and active("menu/ui/en/instrumentsvalue1"))
tap("enter")
assert(S.instruments==2 and active("menu/ui/en/instrumentsvalue2"))
tap("a","b")
assert(S.instruments==1 and M.page=="options")
tap("down","enter","down")
assert(M.page=="audio" and M.row==2)
local serial=id
tap("down","down","down")
assert(M.row==5 and active("menu/ui/en/fortsMusicvalue1"))
tap("d")
assert(S.fortsMusic==2 and stock[#stock]=="ResumeMusic(0)" and id==serial)
tap("a","up","up","up")
assert(M.row==2 and S.fortsMusic==1 and stock[#stock]=="PauseMusic(0)" and id==serial)
OnKey("a",true) run(55) OnKey("a",false)
local level=S.musicVolume
assert(level<60 and level>35 and adjust>10 and id==serial and streams[id].gain==level*.01)
run(40) assert(S.musicVolume==level)
OnKey("d",true) run(185) OnKey("d",false)
assert(S.musicVolume==100 and streams[id].gain==1)
tap("up","enter")
assert(S.musicMode==2 and streams[id].mode=="music")
tap("down","a")
assert(S.musicVolume==100)
tap("up","enter","down","down","down","a")
assert(S.musicMode==1 and streams[id].mode=="stream" and S.fxVolume==69)
A.launch(1,1) assert(math.abs(streams[id].gain-.76*.69)<.0001)
tap("up","enter")
assert(S.fxMode==2 and streams[id].gain==.76)
tap("enter") assert(S.fxMode==1)
OnKey("down",true) OnKey("down",false)
OnKey("a",true) run(190) OnKey("a",false)
assert(S.fxVolume==0 and (not streams[9002] or streams[9002].gain==0))
serial=id A.launch(1,2) assert(id==serial)
tap("b","b") assert(not streams[9002])
-- Check actual mouse inversion in the chase camera, including both axes.
local c,p=AC6Camera,{}
AC6Bay.reset(p)
local function orbit(setting)
    S.camera=setting c.reset()
    local x,y=200,200
    function GetMousePos() return Vec3(x,y) end
    c.look({c=true},.25)
    x,y=305,255 c.look({c=true},.25)
    local v=c.view(p,1)
    return v.sa,v.sb
end
local x,y=orbit(1)
local u,v=orbit(2)
assert(x*u<0 and y*v<0)
GetMousePos=nil
S.language=1
for _,n in ipairs({"schinese","English","russian"}) do
    function Language() return n end
    OnRestart() run(2)
    local lang=({schinese="zh",English="en",russian="ru"})[n]
    assert(S.locale==lang)
    for k,size in pairs({main=4,options=5,controller=3,language=4,display=2,audio=5,subtitles=5,
        prep=7,campaign=4,difficulty=6,gallery=7,map=15,hangar=15,loadout=3,brief=1,intro=1,
        stats=1,online=1,player=40}) do
        for r=1,size do
            M.page,M.row,M.time,M.paused=k,r,.4,true
            if k=="hangar" then AC6Hangar.enter(r)
            elseif k=="loadout" then AC6Hangar.enter(1,r) end
            run(1)
            if k=="player" then
                assert(active("menu/ui/"..lang.."/bgm"..r) and active("menu/ui/"..lang.."/musicbuttons"))
            end
        end
    end
    M.plane,M.slot,M.wingPlane,M.wingSlot=1,1,1,1
    M.page,M.standby,M.free='wingloadout',true,true
    run(2)
    assert(active("menu/hangar_ui/"..lang.."/deploy_question") and active("menu/ui/"..lang.."/buttons"))
    assert(active("menu/hangar_ui/"..lang.."/standby") and AC6HangarScene.wing==1 and active("menu/hangar_ui/"..lang.."/wingLabel"))
    M.page,M.free='loadout',false
    run(2)
    assert(active("menu/hangar_ui/"..lang.."/solo") and not AC6HangarScene.wing and active("menu/hangar_ui/"..lang.."/leadLabel"))
    assert(not active("menu/hangar_ui/"..lang.."/standby") and not active("menu/hangar_ui/"..lang.."/wingLabel"))
    M.standby=false
end
function textures()
    for i=1,32 do
        local k,v=debug.getupvalue(AC6Draw.sprite,i)
        if k=="images" then return v end
    end
end
OnExit()
assert(stock[#stock]=="ResumeMusic(0)")
local total=#stock
Cleanup()
assert(#stock==total)
""")
for i,name in g.textures().items():assert Path(name).is_file(),(i,name)
print('Auto locale, menus in 3 languages, captions, remaps, two-axis mouse inversion, linked/independent audio and hold repeat passed')
