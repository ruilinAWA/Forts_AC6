"""M01 deployment is gated by a static hangar voice cue, then by a fresh confirmation."""
import os
from pathlib import Path
import subprocess
import sys
from PIL import Image

fixture = Path('tools/check.py').read_text().split('tex={}')[0]
fixture = fixture.replace('AC6Menu.home=function() AC6Music.startMatch() end', '')
if '--release' in sys.argv:
    os.chdir('../.build/AC6_main')
# LuaPlus rejects a bare L as the departure table name. Lupa accepts it.
compiler = Path(os.environ.get('LUAPLUSC', 'LuaPlusC.exe'))
if compiler.is_file():
    subprocess.run([str(compiler), '-p', 'scripts/departure.lua', 'scripts/menu.lua'], check=True)
exec(fixture)
lua.execute("""
local M,Departure,S=AC6Menu,AC6Departure,AC6Settings
local movies=0
local voices,streams,muted={},{},{}
local flights=0
local hangarTrack
local step=AC6Weapons.step
function AC6Weapons.step(p,k,scene) flights=flights+1 step(p,k,scene) end
function Log(s) if s:find("lua:") then error(s) end end
function StartStream(file,volume)
    local id=#voices+1
    voices[id]=file streams[id]=volume
    return id
end
function PauseStream(id,value) muted[id]=value end
function StopStream(id) streams[id]=nil OnStreamComplete(id,false) end
function PlayMovie() movies=movies+1 return false end
function GetMovieTime() return 0 end
function EndMovie() movies=movies+1 end
local function tap(k)
    assert(OnKey(k,true)) OnKey(k,false) run(2)
end
local function prepare()
    Load(true) run(3)
    for _,k in ipairs({"enter","enter","enter","enter","space","enter","enter","enter"}) do tap(k) end
    assert(M.standby and active("menu/hangar_ui/zh/deploy_buttons"))
    local prompt=active("menu/hangar_ui/zh/deploy_question")
    assert(prompt and active("menu/ui/zh/buttons") and not active("menu/hangar_ui/zh/deploy_order"))
    local x,y=prompt.pos.x,prompt.pos.y
    local aircraft=active("menu/hangar_f16/solo")
    hangarTrack=nil
    for id in pairs(streams) do
        if voices[id]:find("music/31.mp3",1,true) then hangarTrack=id end
    end
    assert(hangarTrack)
    local before=movies
    tap("enter")
    assert(M.page=="departure" and not Departure.ready and locked)
    assert(aircraft and active("menu/hangar_f16/solo")==aircraft)
    assert(active("menu/hangar_ui/zh/solo") and not active("menu/hangar_ui/zh/deploy_buttons"))
    local order=active("menu/hangar_ui/zh/deploy_order")
    assert(order and order.pos.x==x and order.pos.y==y)
    assert(not active("menu/hangar_ui/zh/deploy_question") and not active("menu/ui/zh/buttons"))
    assert(movies==before and streams[hangarTrack])
    return before
end
screenW,screenH=2560,1080
local initial=prepare()
local voice=#voices
assert(voices[voice]:find("menu/garuda.mp3",1,true) and math.abs(streams[voice]-.7)<.001)
tap("enter") tap("mouseleft") tap("space") tap("b")
paused=true run(360)
assert(muted[voice] and muted[hangarTrack] and not Departure.ready)
paused=false run(109)
assert(not muted[voice] and not muted[hangarTrack] and #voices==voice and not Departure.ready)
assert(active("menu/hangar_f16/solo") and not active("menu/m01/departure_card"))
OnKey("enter",true) run(8)
assert(not Departure.ready and streams[voice] and active("menu/hangar_ui/zh/deploy_order"))
assert(streams[hangarTrack])
streams[voice]=nil OnStreamComplete(voice,false) run(1)
assert(not streams[hangarTrack])
assert(#voices==voice+1 and voices[#voices]:find("menu/reveal.mp3",1,true))
assert(Departure.ready and locked and movies==initial)
local card=active("menu/m01/departure_card")
assert(card and card.pos.x==320 and card.size.y==1080 and active("menu/ui/zh/accept"))
assert(not active("menu/hangar_ui/zh/deploy_order"))
assert(not active("menu/m01/screen") and not active("menu/hangar_f16/solo"))
OnKey("enter",true) run(400)
assert(flights==0 and M.stats[1]==0 and M.page=="departure")
OnKey("enter",false) tap("a") run(3)
assert(flights>0 and M.stats[1]==1 and not M.page)
print("Static loadout, Garuda call, pause, fresh confirmation and mission clock passed")

S.fxVolume=0
initial=prepare()
local serial=#voices
run(105)
assert(not Departure.ready and #voices==serial and streams[hangarTrack])
run(24)
assert(Departure.ready and movies==initial and #voices==serial and not streams[hangarTrack])
for _,lang in ipairs({"zh","en","ru"}) do
    S.locale=lang
    for n=1,6 do
        M.level=n M.free=n==6 run(2)
        if lang~="zh" or n~=2 then assert(active("menu/m01/"..lang.."/sortie_level"..n)) end
        if n==6 then assert(active("menu/m01/"..lang.."/sortie_practice")) end
    end
end
S.locale="zh" S.fxVolume=70
initial=prepare()
OnExit()
assert(movies==initial and not next(controls) and not next(streams))
print("Muted deployment, three locales, six difficulties and cleanup passed")
""")
root = Path(g.AC6Media('menu/m01/departure_card')).parent
with Image.open(root/'departure_card.png') as im:
    assert im.size == (1920,1080)
    im.verify()
for name in ['media/menu/garuda.mp3','media/menu/reveal.mp3']:
    subprocess.run([os.environ.get('FFMPEG','ffmpeg'), '-v', 'error', '-nostdin', '-xerror', '-i',
                    str(name), '-f', 'null', '-'], check=True)
print("Mission confirmation card and both audio cues decoded")
