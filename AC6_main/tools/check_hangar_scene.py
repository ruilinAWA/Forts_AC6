"""Test the static F-16 gallery in the actual Lua callbacks, without launching Forts."""
import os
from pathlib import Path
import sys
from PIL import Image

base=Path('tools/check.py').read_text().split('tex={}')[0]
base=base.replace('AC6Menu.home=function() AC6Music.startMatch() end','')
if '--release' in sys.argv:os.chdir('../.build/AC6_main')
exec(base)
lua.execute("""
local M,H=AC6Menu,AC6Hangar
local function tap(...)
    for _,key in ipairs({...}) do OnKey(key,true) OnKey(key,false) run(2) end
end
local function image(id) return active("menu/hangar_f16/"..id) end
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
tap("enter") run(30)
assert(M.page=="store" and image('aircraft') and locked and not image('screen'))
local writes=calls
run(750)
assert(calls==writes and opened==0 and locks==0)
print("Static hangar",AC6Draw.count(),"slots, 750 idle callbacks,",calls-writes,"writes")
tap("tab") assert(H.page==2 and image("aircraft"))
screenW,screenH=2560,1080 run(2)
local c=image('aircraft')
assert(c.pos.x==320 and c.pos.y==0 and c.size.x==1920 and c.size.y==1080)
screenW,screenH=1440,1080 run(2)
assert(c.pos.y==135 and c.size.x==1440 and c.size.y==810)
screenW,screenH=1920,1080 run(2)
paused=true run(40) paused=false run(2)
tap("enter","enter")
assert(H.slot==2 and image('UGB') and not image('aircraft'))
tap("left") assert(image("XMA4") and not image("UGB"))
tap("left") assert(image("RCL") and not image("XMA4"))
tap("b","s")
assert(active("menu/hangar_ui/zh/unknown") and not active("menu/hangar_ui/plan2") and not image("aircraft"))
tap("w") run(1000,1/1000)
assert(image("aircraft") and not image('overlay') and not image('stores'))
tap("b") assert(M.page=="prep" and locked and locks==0 and opened==0)
OnExit()
assert(not locked and not next(controls))
""")
folder=Path('media/menu/hangar_f16')
assert {p.name for p in folder.iterdir()}=={'aircraft.png','XMA4.png','UGB.png','RCL.png','formation.png','solo.png'}
for path in folder.iterdir():
    with Image.open(path) as im:
        assert im.size==(1920,1080) and im.mode=='RGB',path
        im.verify()
print("Six 1080p stills, no movie/player calls or input lock changes; aspect ratios and cleanup passed")
