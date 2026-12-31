"""Check campaign progress, free mission suspension, inheritance and destructive new game in memory."""
import os
import sys
from pathlib import Path

fixture=Path('tools/check.py').read_text(encoding="utf8").split('tex={}')[0]
if '--release' in sys.argv:
    os.chdir('../.build/AC6_main')
exec(fixture.replace('AC6Menu.home=function() AC6Music.startMatch() end',''))
lua.execute("""
local M,R,G,H=AC6Menu,AC6Sortie,AC6Gallery,AC6Hangar
local function tap(...)
    for _,k in ipairs({...}) do OnKey(k,true) OnKey(k,false) run(2) end
end
local function menu(rows,selected)
    run(3)
    assert(M.page=='campaign',M.page)
    for i=1,7 do
        local pos
        for j,v in ipairs(rows) do if i==v then pos=j end end
        local row=active('menu/ui/zh/campaign'..i..(i==selected and 'line' or ''))
        if pos then
            assert(row and math.abs(row.pos.y-(199+(pos-1)*68)*AC6Draw.h/1080)<=1,i)
        else
            assert(not row and not active('menu/ui/zh/campaign'..i..'line'),i)
        end
    end
end
local first={2,3,4,5}
local activeRows={1,2,6,3,4,5}
local cleared={2,6,3,4,5}
local function enterMenu()
    M.home(false) run(3) tap('enter')
end
local function unlock()
    H.setCredits(135790)
    H.unlockForMission(4)
    H.inventory[2]={GPB=true}
    H.inventory[1].RCL=true
    H.unlockLivery('Mirage2000-5',2,true)
    M.stats[1],M.stats[2],M.stats[3],M.stats[4],M.stats[5]=17,1,1,4600,7810
    G.log.ticks,G.log.sorties=31100,17
    G.reach(4)
    G.kill({kind='air'},'player',1)
    G.log.missions[3]={score=7810,grade='A'}
    M.profile.records[3][3]={[0]={'A',7810,31070}}
end
local function retained()
    assert(H.credits==135790 and H.inventory[2].GPB and H.inventory[1].RCL)
    assert(H.aircraftState("Mirage2000-5")=="owned" and H.aircraftState("A-10A")=="available")
    assert(H.liveryState("Mirage2000-5",2)=="owned")
    assert(G.log.ticks==31100 and G.log.sorties==17 and G.log.kills.air==1 and G.log.kills.types[1]==1)
    assert(G.count()==4 and G.log.missions[3].score==7810)
    assert(M.profile.records[3][3][0][2]==7810 and M.stats[1]==17 and M.stats[5]==7810)
end
local function clean()
    assert(G.log.sorties==0 and G.log.ticks==0 and G.log.kills.air==0 and G.log.kills.types[1]==0)
    assert(G.count()==1 and not next(G.log.missions) and not next(M.profile.records[3]))
    for _,n in ipairs(M.stats) do assert(n==0) end
    assert(H.credits==0 and H.inventory[1] and not next(H.inventory[1]) and not H.inventory[2])
    assert(H.aircraftState('F-16C')=='owned' and H.aircraftState('A-10A')=='locked')
    assert(H.liveryState('Mirage2000-5',2)=='locked' and H.aircraftState('Mirage2000-5')=='locked')
    assert(not R.save and not R.saved)
end
Load(true) run(5)
tap("enter") menu(first,2) clean()
tap("enter","backspace") menu(first,2)
tap("enter","down","enter")
assert(M.page=='intro' and M.level==3 and M.profile.mission==1 and M.profile.level==3)
tap('enter','space','up','enter') menu(activeRows,1)
tap('down','down') menu(activeRows,6)
tap('down','down') menu(activeRows,5)
tap('down') menu(activeRows,1)
unlock()
-- Browsing new game must not hit reset. Free missions must never advance the story.
tap('down','enter','backspace') menu(activeRows,2) retained()
tap('down','down','enter','enter')
assert(M.page=='map' and M.free)
M.advanceCampaign(4)
assert(M.profile.mission==1 and M.profile.level==3)
tap('backspace','backspace','up','up','up','enter')
assert(M.page=='brief' and M.mission==1 and M.level==3 and not M.free)
M.advanceCampaign(3)
assert(M.profile.mission==4)
Load(false) run(3) retained()
tap('enter') menu(activeRows,1)
tap('enter') assert(M.page=='brief' and M.mission==4 and M.level==3 and not M.free)
tap('space','up','enter') menu(activeRows,1)
M.advanceCampaign(4)
Load(false) run(3) retained()
tap('enter') menu(cleared,2)
-- With Continue hidden, inherit moves to row 2. Test keyboard and mouse mapping.
local x,y=AC6Draw.w/1920*338,AC6Draw.h/1080*295
function GetMousePos() return Vec3(x,y) end
run(2) menu(cleared,6)
tap('mouse left') GetMousePos=nil
assert(M.page=='difficulty' and M.inherit)
tap('up','enter')
assert(M.page=='intro' and M.profile.mission==1 and M.profile.level==1)
retained()
tap('enter','space','up','enter') menu(activeRows,1)
tap('down','down','enter','enter')
assert(M.page=='intro' and M.profile.mission==1 and M.profile.level==2)
retained()
tap('enter','space','up','enter','down','enter')
retained()
tap('enter')
assert(M.page=='intro' and M.profile.mission==1 and not M.inherit)
clean()
Load(false) run(3) clean()
tap('enter') menu(activeRows,1)
print('PASS initial menu, difficulties, mouse, free mission, continue 04, clear, inherit and fresh game')

-- Leave with both an in-flight state and a previous checkpoint in campaign.
-- Play two free missions, then resume and retry the campaign checkpoint.
local function flight(free,point)
    M.mission,M.startPoint,M.free,M.level=3,point,free,2
    local pilot={mission=3,startPoint=point,score=0,remainingTicks=216000}
    AC6Sipli.reset(pilot) AC6Weapons.reset(pilot) M.configure(pilot)
    R.start()
    return pilot
end
local function kill(kind,weapon)
    G.kill({kind=kind},'player',weapon)
    M.stats[3]=M.stats[3]+1
end
local p=flight(false,2)
p.score=200 p.weapons.sipli.cleared=1
kill('air',1)
R.advance(p,3)
p.score=350
kill('ground',0)
R.leave(p,1,false)
for i=1,2 do
    local f=flight(true,1)
    kill('ground',2)
    G.kill({kind='air'},'wing',1)
    if i==1 then R.leave(f,1,false) else R.clear() end
    M.advanceCampaign(3)
    assert(M.profile.mission==3)
end
enterMenu() menu(activeRows,1)
assert(R.prepare(false) and M.mission==3 and M.startPoint==2 and not M.free)
local b,view=R.restore(true)
assert(b.score==350 and view==1 and b.startPoint==2)
assert(M.stats[3]==4 and G.log.kills.ground==3 and G.log.kills.types[2]==2)
local saved,mode=R.restore(false)
assert(mode==3 and saved.score==200 and M.stats[3]==3)
assert(G.log.kills.ground==2 and G.log.kills.air==1 and G.log.kills.wingAir==2)
assert(G.log.kills.types[0]==0 and G.log.kills.types[2]==2 and G.log.sorties==3)
R.leave(saved,mode,true)
flight(true,1) kill('air',1)
assert(R.prepare(false))
b=R.restore(true)
assert(b.score==200 and M.stats[3]==4 and G.log.kills.air==2)
-- Neither kind of new campaign may resurrect a previous live world.
R.leave(b,1,false)
flight(true,1)
enterMenu() tap('down','down','enter','enter')
assert(not R.saved and not R.save and not R.prepare(false) and M.mission==1)
assert(M.stats[3]==4 and G.log.kills.air==2)
OnRestart() run(3)
tap('enter') menu(first,2) clean()
print('PASS independent campaigns, live suspension, checkpoint kill deltas and session reset')
""")
