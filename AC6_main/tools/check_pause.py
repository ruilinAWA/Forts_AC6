"""Exercise the only mission 01 checkpoint via the live menu and combat code."""
from pathlib import Path
import os, sys
base=Path('tools/check.py').read_text().split('tex={}')[0]
base=base.replace('AC6Menu.home=function() AC6Music.startMatch() end','')
if '--release' in sys.argv: os.chdir('../.build/AC6_main')
exec(base)
lua.execute("""
local M,R,W=AC6Menu,AC6Sortie,AC6Weapons
local step=W.step
function W.step(p,k,scene) pilot=p step(p,k,scene) end
local function tap(...)
    for _,k in ipairs({...}) do OnKey(k,true) OnKey(k,false) run(2) end
end
local function finishDeparture()
    local saved=R.saved
    assert(M.page=='departure' and not AC6Departure.ready)
    run(310)
    assert(AC6Departure.ready and M.page=='departure' and R.saved==saved)
    tap('enter')
end
local function disabled()
    local t=pilot.remainingTicks
    tap('enter','down','enter')
    assert(M.page=='pause' and not R.save and M.row==2 and t==pilot.remainingTicks)
    tap('up','enter')
    assert(not M.page)
end
Load(true) run(4)
tap('mouse left')
assert(M.page=='campaign' and active('menu/ui/zh/campaign2line'))
tap('mouse right') assert(M.page=='main')
for i=1,4 do tap('enter') end
tap('space','enter','enter','enter')
assert(M.standby and active('menu/hangar_ui/zh/solo') and not AC6HangarScene.wing and not active('menu/hangar_ui/zh/standby'))
tap('enter') finishDeparture()
run(4)
assert(pilot and not M.page and not R.save and pilot.weapons.mode==1)
assert(pilot.weapons.friends[pilot.weapons.wingman])
disabled()
tap('enter','up','enter')
assert(M.page=='options' and M.paused)
tap('b','b') assert(not M.page)
pilot.score=760
tap('1') assert(pilot.weapons.mode==1)
pilot.weapons.gunAmmo=597
local t,x,z=pilot.remainingTicks,pilot.x,pilot.z
tap('enter')
function GetMousePos() return Vec3(475*screenW/1920,385*screenH/1080) end
run(2) tap('mouse left') GetMousePos=nil
assert(M.page=='prep' and M.row==1 and M.mission==1 and not M.paused and R.saved.pilot==pilot)
assert(active('menu/ui/zh/prephead2'))
tap('up','enter')
assert(M.page=='campaign' and active('menu/ui/zh/campaign1line') and not R.save)
local pending=R.saved
tap('down','down') assert(M.row==3 and active('menu/ui/zh/campaign6line'))
tap('down') assert(M.row==4 and active('menu/ui/zh/campaign3line'))
tap('down') assert(M.row==6 and active('menu/ui/zh/campaign5line'))
tap('down','enter') assert(M.page=='brief' and R.saved==pending)
tap('space') assert(M.page=='prep' and M.row==1 and R.saved==pending)
tap('enter','enter','down') assert(M.page=='loadout' and M.row==1 and not M.standby and R.saved==pending)
tap('up','enter') assert(M.page=='loadout' and M.standby and M.weapon==1 and R.saved==pending)
assert(active('menu/hangar_ui/zh/solo') and not AC6HangarScene.wing and not active('menu/hangar_ui/zh/standby'))
tap('b','b','b','b','mouse right','backspace','left')
assert(M.page=='prep' and M.row==1 and R.saved==pending)
assert(active('menu/ui/zh/accept') and not active('menu/ui/zh/buttons'))
tap('up','enter') assert(M.page=='campaign' and R.saved==pending)
tap('enter') assert(M.page=='brief' and M.weapon==1)
tap('space','down','down','enter') assert(M.page=='brief')
tap('space') assert(M.page=='prep' and M.row==3)
tap('up','up','enter') assert(M.page=='hangar')
tap('enter') assert(M.page=='loadout')
tap('enter') assert(M.page=='loadout' and M.standby and R.saved==pending)
assert(pilot.remainingTicks==t and pilot.x==x and pilot.z==z)
tap('enter') finishDeparture() run(4)
assert(not M.page and pilot.remainingTicks<=t and pilot.remainingTicks>t-20 and not R.save)
assert(not R.saved and M.stats[1]==1 and pilot.score==760 and pilot.weapons.gunAmmo==597)
assert(pilot.weapons.mode==1 and math.abs(pilot.x-x)<40 and math.abs(pilot.z-z)<40)
tap('2') assert(pilot.weapons.mode==2)
local initial=#pilot.weapons.targets
for wave,last in ipairs({initial,initial+4,initial+8}) do
    local s=pilot.weapons
    for i=1,last do
        local o=s.targets[i]
        if o.required and o.health>0 then
            if s.remaining==1 then disabled() end
            assert(W.damage(pilot,o,10,'player'))
        end
    end
    run(2)
    if wave<3 then assert(not R.save and s.wave==wave and s.remaining==4) end
end
local saved=R.save
assert(saved and R.final(saved.pilot.weapons))
-- After a crash, continuation must keep the checkpoint intact for later retries.
pilot.damage=100
run(235)
assert(AC6Crash.active)
tap('down','enter')
assert(M.page=='prep' and M.mission==1 and R.saved==saved)
tap('up','enter','enter')
assert(M.page=='brief' and R.saved==saved and R.save==saved)
tap('space','enter','enter')
assert(M.page=='loadout' and M.row==1)
tap('enter','enter') finishDeparture()
assert(not M.page and R.save==saved and not R.saved)
assert(R.final(pilot.weapons) and pilot.weapons.mode==2 and saved.pilot.weapons.mode==2)
assert(pilot.score==saved.pilot.score and pilot.damage==saved.pilot.damage)
for i=1,2 do
    pilot.score=1 pilot.weapons.gunAmmo=1 pilot.x=pilot.x+300
    pilot.weapons.targets[initial+8].health=3
    run(8)
    tap('return','down','enter') run(2)
    assert(not M.page and R.save==saved and pilot~=saved.pilot)
    assert(pilot.weapons.targets[initial+8].health==0 and pilot.score==saved.pilot.score)
    assert(math.abs(pilot.x-saved.pilot.x)<40 and pilot.weapons.gunAmmo==saved.pilot.weapons.gunAmmo)
    assert(math.abs(pilot.remainingTicks-saved.pilot.remainingTicks)<20 and R.final(pilot.weapons))
end
tap('enter','down','down','enter') run(3)
assert(not R.save and pilot.score==0 and pilot.weapons.remaining>0)
-- Cancel continuation, then choose New Game. It must not resume the old pilot.
pilot.score=1234
tap('enter','down','down','down','enter','up','enter','enter','space','b')
assert(M.page=='prep' and R.saved and R.saved.pilot.score==1234)
function GetMousePos() return Vec3(310*screenW/1920,639*screenH/1080) end
tap('mouse left') GetMousePos=nil
assert(M.page=='campaign' and R.saved and R.saved.pilot.score==1234)
tap('down','enter','enter','enter','space','enter','enter','enter','enter')
finishDeparture()
assert(not M.page and not R.saved and pilot.score==0 and pilot.weapons.gunAmmo==800)
OnExit()
""")
print('Menu, pause, continue, only one final-wave save, repeated restore and fresh restart OK')
