"""Sandbox-only hotkey, native Lua dispatch, rack profiles and per-mission shortcuts."""
import os,sys
from pathlib import Path
base=Path('tools/check.py').read_text().split("snap('launch')")[0]
base=base.replace('AC6Menu.home=function() AC6Music.startMatch() end','')
# Forts permits dofile only during script initialization, never inside
# Load(), OnRestart() or an input callback. Keep the restriction on reload.
base=base.replace("dofile('script.lua')", """dofile('script.lua')
function dofile(file) error("runtime dofile: "..file) end""")
if '--release' in sys.argv: os.chdir('../.build/AC6_main')
exec(base)
g.snapshot=snap
for code in range(33,127):
    with Image.open(f'media/console/g{code}.png') as glyph:
        assert glyph.getbbox() and glyph.size==(20,40)
lua.execute("""
local W=AC6Weapons
local log=Log
local panels=0
local dismissed=0
function Log(message)
    if message:find("Sandbox console HUD") then panels=panels+1
    elseif message:find("Sandbox console dismissed:") and message:find("paint failure") then dismissed=dismissed+1
    elseif not message:find('playing RESULT') then log(message) end
end
local old=W.step
function W.step(p,k,scene) pilot=p old(p,k,scene) end
function GetGameMode() return game end
function tap(key) OnKey(key,true) OnKey(key,false) end
function toggle()
    OnKey('Left Control',true) OnKey('Right Shift',true) OnKey('DIK_LMENU',true)
    tap('DIK_INSERT')
    OnKey('Left Control',false) OnKey('Right Shift',false) OnKey('DIK_LMENU',false)
    run(2)
end
function typein(s)
    for i=1,#s do tap(s:sub(i,i)) end
end
-- Inspect the actual HUD sprites, including their order relative to the scene.
local function terminal()
    local rows,first,lastScene={},math.huge,0
    for _,c in pairs(controls) do
        if c.show and c.file and (c.parent=='ac6_flight' or c.parent:match('^ac6_bay_')) then
            local code=c.file:match('/console/g(%d+)%.png')
            if code then
                assert(c.pos.z==-44)
                first=math.min(first,c.serial)
                local y,x=c.pos.y,math.floor((c.pos.x-14)/c.size.x)
                rows[y]=rows[y] or {}
                rows[y][x]=string.char(tonumber(code))
            else lastScene=math.max(lastScene,c.serial) end
        end
    end
    assert(lastScene<first)
    local result={}
    for y,chars in pairs(rows) do
        local text=''
        for i=1,86 do text=text..(chars[i] or ' ') end
        result[#result+1]={y=y,text=text:gsub(' +$','')}
    end
    table.sort(result,function(a,b) return a.y<b.y end)
    if #result==0 then return nil end
    assert(result[1].text:find('SANDBOX') and result[#result].text:find('^> '))
    return result[#result-1].text
end
function last() return assert(terminal()) end
function cmd(s)
    typein(s) tap('return') run(2)
    if AC6Console.open then assert(not last():find('! ',1,true),last()) end
end
for _,m in ipairs({'Skirmish','Multiplayer','MapEditor','Campaign','Replay','QuickBattle'}) do
    game=m Load(true) run(2) toggle()
    assert(not AC6Console and not controls.ac6_dev)
end
game='Sandbox' Multiplayer=true Load(true) run(2) toggle()
assert(not AC6Console)
Multiplayer=false Load(true) run(2)
local C=AC6Console
assert(C and not C.open)
tap('Insert') run(2) assert(not C.open)
toggle() assert(C.open and terminal() and AC6Menu.page=='main' and panels==1)
local H=AC6Hangar
cmd('money') assert(last()=='Money = 0')
-- Exercise key names from both the main keyboard and the number pad.
typein("money ") OnKey("DIK_LSHIFT",true) tap("DIK_EQUALS") OnKey("DIK_LSHIFT",false)
typein("50") tap("return") run(2)
assert(H.credits==50)
for _,key in ipairs({"DIK_MINUS","NumPad +","Keypad Minus","DIK_ADD","DIK_SUBTRACT"}) do
    typein("money ") tap(key) tap("DIK_NUMPAD5") tap("DIK_NUMPAD0") tap("DIK_NUMPADENTER") run(2)
    assert(H.credits==((key=="NumPad +" or key=="DIK_ADD") and 50 or 0),key)
end
cmd('money +5000') assert(last()=='Money = 5000' and H.credits==5000)
cmd('money - 1200') assert(H.credits==3800)
cmd('show money') assert(last()=='Money = 3800')
for _,bad in ipairs({'money 1.5','money -','money +-12','money 3e2','money 99999999999','money 9999999999'}) do
    typein(bad) tap('enter') run(2)
    assert(last():find('! ') and H.credits==3800,last())
end
cmd('money -9999') assert(H.credits==0)
cmd('money 7000')
assert(H.aircraftState("Mirage2000-5")=="locked" and H.aircraftState("A-10A")=="locked")
cmd('unlock mirage')
assert(H.aircraftState("Mirage2000-5")=="available" and H.aircraftState("A-10A")=="locked")
cmd('unlock 4')
cmd('unlock a10')
assert(H.aircraftState("A-10A")=="available" and H.credits==7000 and not H.inventory[2] and not H.inventory[3])
for i=4,15 do assert(H.aircraftState(H.planes[i].code)=="locked") end
cmd('mssl ammo 900')
cmd('xma4 lock 40000')
cmd('xma4.lifetime=16')
local priorKills=AC6Menu.stats[3]
cmd('skip')
assert(not C.open and AC6Debrief.phase=='film' and AC6Sortie.save)
tap('enter') run(4)
local s=pilot.weapons
assert(s.wave==2 and s.remaining==0 and s.finale.phase=='nimbus' and pilot.score==0)
assert(not s.summary and s.charge==0 and AC6Menu.stats[3]==priorKills)
assert(s.racks[1].ammo==900 and s.racks[2].profile.lock==40000 and s.racks[2].profile.lifetime==16*120)
local cp=AC6Sortie.save
assert(cp.pilot.weapons.finale.phase=='hold')
local tick=s.tick
screenW,screenH=1067,600
tap('Ctrl+Shift+Alt+Ins') run(2)
assert(C.open and terminal())
assert(H.credits==7000)
cmd('money -1000')
assert(H.credits==6000 and pilot.score==0 and s.tick==tick)
snapshot('console')
local count=calls
run(30) assert(calls==count and tick==s.tick)
cmd('mssl ammo 0')
assert(s.racks[1].ammo==0 and not s.loaded[1] and not s.loaded[2])
cmd('mssl ammo 2')
assert(s.loaded[1] and s.loaded[2])
cmd('xma4 ammo 2')
assert(s.loaded[3] and s.loaded[4] and not s.loaded[5] and not s.loaded[6])
cmd('lua mssl.ammo=mssl.ammo+40; xma4.damage=17; p.damage=3')
assert(pilot.damage==3 and s.racks[1].ammo==42 and s.racks[2].profile.damage==17)
cmd('=mssl.ammo') assert(last():match('42$'))
cmd('xma4 angle 360')
cmd('xma4 locktime 0')
cmd('xma4 reload 0')
cmd('xma4 interval 0')
cmd('xma4 accel 1500')
typein('xma4 speed 1501') tap('enter') run(2)
assert(last():find('! ') and s.racks[2].profile.speed==1500)
cmd('xma4 speed 1400')
cmd('xma4 ignite 0')
cmd('xma4 ramp 0')
cmd('xma4 full 0')
cmd('xma4 turn 1.1')
cmd('xma4 lateral 900')
cmd('xma4 radius 20')
cmd('xma4 unlimited 1')
cmd('mssl lockrange 50000')
cmd('mssl lifetime 2.5')
cmd('mssl locktime 0')
cmd('show mssl')
typein('mssl ammo -1') tap('enter') run(2)
assert(last():find('! ') and s.racks[1].ammo==42)
tap('up') tap('home') tap('end') tap('backspace') tap('backspace')
tap('Numpad3') tap('enter') run(2)
assert(s.racks[1].ammo==3)
typein('lua mssl.ammo=19; xma4.salvo=7') tap('enter') run(2)
assert(last():find('! ') and s.racks[1].ammo==3)
assert(tick==s.tick and #s.shots==0 and not pilot.highG and not AC6Menu.page)

-- Forts compilation path, no loadstring exposed. Probe must succeed locally.
local compile=loadstring
loadstring=nil
local probes=0
function ExecuteInScript(file,team,code)
    if file~='./script.lua' then assert(code:find('if AC6LocalCompiler')) return end
    probes=probes+1
    assert(compile(code))()
end
cmd('lua mssl.ammo=5; return mssl.ammo')
assert(last():match('5$') and probes==2 and not AC6LocalCompiler)
typein('lua for !') tap('enter') run(2)
assert(last():find('! ') and not AC6LocalCompiler)
cmd('lua print(2+2); return 81')
assert(last():match('81$'))
assert(cp.pilot.weapons.racks[1].ammo==900)
tap('escape') run(2)
assert(not C.open and not terminal() and s.tick>tick)
local draw=AC6Draw.sprite
local painted=0
AC6Draw.sprite=function(...)
    painted=painted+1
    if painted==24 then error("paint failure") end
    return draw(...)
end
local before=s.tick
toggle()
AC6Draw.sprite=draw
run(3)
assert(not C.open and dismissed==1 and not terminal() and s.tick>before)
-- Exercise actual acquisition, lifetime and launch, not just displayed values.
local sky={shot=function() return 1 end}
local advance=W.advanceMission
W.advanceMission=function() end
s.targets={} s.selected=nil s.friends={} s.scan=0 s.mode=1 s.queue={}
for i=1,4 do
    local d=3500+i*10
    s.targets[i]={id=i,x=pilot.x+pilot.fx*d,y=pilot.y,z=pilot.z+pilot.fz*d,kind='air',
        model='mir',vx=0,vy=0,vz=0,health=3,maxHealth=3}
end
old(pilot,{launch=1},sky)
local a=s.shots[1]
assert(a.target and a.lifetime==300)
local saved=a.profile
toggle() cmd('mssl lifetime 11')
assert(a.profile==saved and a.profile.lifetime==300 and s.racks[1].profile.lifetime==1320)
toggle()
s.mode=2
old(pilot,{launch=2},sky)
assert(#s.shots==5 and #s.queue==0 and s.racks[2].ammo==4 and s.loaded[4] and s.loaded[5])
assert(s.shots[3].target and s.shots[3].top==1400 and s.shots[3].lit)
old(pilot,{},sky) assert(s.shots[3].authority==1)
W.advanceMission=advance
toggle()
cmd('xma4 ammo 0') assert(not s.loaded[3] and s.racks[2].profile.unlimited==0)
cmd('xma4 capacity 123') cmd('refill xma4') assert(s.racks[2].ammo==123)
cmd('reset all') assert(s.racks[2].profile.lifetime==1800 and s.racks[2].ammo==40)
-- One console salvo must fit two passes over the installed triple banks.
for _,data in ipairs({{1,3,12},{3,1,24}}) do
    local plane,slot,limit=unpack(data)
    W.equip(s,slot,plane)
    cmd('rcl salvo 3')
    assert(s.racks[2].profile.salvo==3)
    cmd('rcl salvo '..limit)
    typein('rcl salvo '..(limit+1)) tap('enter') run(2)
    assert(last():find('! ') and s.racks[2].profile.salvo==limit)
    cmd('rcl salvo 1')
    cmd('reset sp')
    assert(s.racks[2].profile.salvo==limit and s.racks[2].delay==480)
end
W.equip(s,1,1)
assert(s.racks[2].code=='XMA4' and s.racks[2].ammo==40)
cmd('skip 4') run(4)
assert(pilot.weapons.interceptor=='strigon' and AC6Sortie.save==cp)
toggle() cmd('skip 5') run(4)
assert(pilot.weapons.finale.phase=='escape' and pilot.remainingTicks>35980)
assert(#pilot.weapons.targets==43+8+8 and AC6Sortie.save==cp)
tap('enter') run(2) tap('down') tap('enter') run(3)
assert(pilot.weapons.finale.phase=='hold' and pilot.weapons.racks[1].ammo==900)
assert(H.credits==6000)
toggle() cmd('skip 3') run(4)
assert(pilot.weapons.finale.phase=='nimbus' and #pilot.weapons.finale.zones==1)
assert(#pilot.weapons.finale.zones[1].shots==6)
toggle() cmd('skip 1') run(4)
assert(pilot.weapons.finale.phase=='hold')
toggle() cmd('skip 6') run(4)
assert(pilot.x-AC6Finale.west<600 and pilot.fx<-.99)
-- Previously the 20 skipped objectives plus seven AI kills yielded 74%
-- player credit and 5400 points without firing a shot.
s=pilot.weapons
assert(not s.summary and pilot.score==0)
local n=0
for _,o in ipairs(s.targets) do
    if not o.required and o.health>0 and n<7 then
        assert(W.damage(pilot,o,o.health,'ally'))
        n=n+1
    end
end
assert(n==7)
run(226)
assert(not AC6Debrief.phase and pilot.weapons.finale.phase=='egress')
s.finale.exitLeft=3
run(6)
local e=AC6Debrief
assert(e.phase=='report' and e.stats.own==0 and e.stats.team==7 and #e.rows==0)
assert(e.stats.points==0 and e.f.score==1400 and e.stats.share==0 and not next(e.stats.weapons))
snapshot('no_kills')
OnRestart() run(3)
assert(AC6Console and not AC6Console.open)
toggle() assert(AC6Console.open and terminal())
OnRestart() run(3)
assert(AC6Console and not AC6Console.open and not terminal())
toggle() assert(AC6Console.open and terminal())
-- Enter distinct edits while browsing two missions. Switching the
-- preview must neither lose the first batch nor apply it to the other.
local M=AC6Menu
M.mission=1
cmd('mssl ammo 506')
toggle()
M.missionMenu(2,false) run(2) toggle()
cmd('mssl ammo 271')
toggle()
M.missionMenu(1,false) run(2) toggle()
cmd('mssl ammo') assert(last():match('506$'),last())
typein("skip 7") tap("enter") run(2)
assert(AC6Console.open and last():find("! ") and M.page=="prep")
cmd("skip 2") run(3)
assert(AC6Debrief.phase=="film" and AC6Sortie.save)
tap("enter") run(4)
assert(pilot.mission==1 and pilot.weapons.racks[1].ammo==506)
tap("enter") run(2)
for i=1,3 do tap("down") run(2) end
tap("enter") run(3)
assert(M.page=="prep")
M.missionMenu(2,false) run(2) toggle()
cmd("mssl ammo") assert(last():match("271$"),last())
typein("skip 2") tap("enter") run(2)
assert(AC6Console.open and M.page=="prep" and last():find("! "))
cmd("skip 1") run(4)
s=pilot.weapons
assert(pilot.mission==2 and s.racks[1].ammo==271 and s.finale.vitoze)
assert(not AC6Sortie.save and not s.summary and #s.targets==0 and s.remaining==0)
-- Restart normally in 02. Let several bomber waves enter and collect
-- a real kill before skipping. The command must preserve pilot and score.
tap("enter") run(2) tap("down") tap("down") tap("enter") run(4)
s=pilot.weapons
assert(pilot.mission==2 and not s.finale and s.remaining==10 and s.racks[1].ammo~=271)
s.tick=140*120
run(3)
assert(#s.targets==23)
local first=s.targets[1]
assert(W.damage(pilot,first,10,"player",false,1))
local targets,kills=s.targets,M.stats[3]
toggle()
typein("skip line") tap("enter") run(2)
assert(AC6Console.open and last():find("! ") and s.remaining==9 and s.targets==targets)
cmd("skip") run(5)
assert(not AC6Console.open and pilot.mission==2 and s==pilot.weapons and s.finale.vitoze)
assert(pilot.score==800 and M.stats[3]==kills and s.finale.score==2800)
for _,o in ipairs(targets) do assert(not o.required or o.health==0) end
assert(s.remaining==0 and #s.targets==0 and #s.shots==0 and not s.selected)
s.tick=252*120
run(55)
assert(#s.targets==0 and s.finale.phase=="egress" and active("finale/clear"))
tap("space") run(48,1/30)
assert(AC6Debrief.phase=="report" and AC6Debrief.stats.own==1)
-- Sipli shortcuts act on one existing sortie. No jump earns a kill,
-- spends ammunition or repopulates the camps after the sweep starts.
OnRestart() run(4)
M.free=true -- Free Mission posts its result on the map, without the campaign message.
M.missionMenu(3,false) run(3) toggle()
typein("skip") tap("enter") run(2)
assert(AC6Console.open and last():find("clear A") and M.page=="prep", tostring(M.page).." "..tostring(terminal()))
typein("skip 6") tap("enter") run(2)
assert(AC6Console.open and M.page=="prep")
local prior=M.stats[3]
for i=1,3 do
    if i>1 then toggle() end
    cmd("skip "..i) run(3)
    if i==1 then s=pilot.weapons end
    assert(not AC6Console.open and pilot.weapons==s and pilot.mission==3)
    assert(s.sipli.cleared==i and not s.sipli.sweepTick)
    for _,t in ipairs(s.targets) do assert((t.health==0)==(t.zone<=i)) end
    assert(M.stats[3]==prior and not s.summary and pilot.score==0)
end
toggle() cmd("skip 4") run(3)
assert(pilot.weapons==s and s.sipli.sweepTick and s.remaining==16 and s.operation==0)
assert(pilot.remainingTicks<=144000 and pilot.remainingTicks>143940 and active("finale/update"))
local camps=s.targets
assert(W.damage(pilot,camps[1],10,"player",false,1))
toggle() cmd("skip 4") run(2)
assert(s.targets==camps and s.remaining==15 and pilot.score==300)
toggle() typein("skip 2") tap("enter") run(2)
assert(AC6Console.open and last():find("unavailable") and s.remaining==15)
toggle()
tap("right") run(3)
assert(s.operation==0 and active("hud_r_mission") and not active("hud_r_sipli0"))
tap("enter") run(3)
assert(M.page=="pause" and active("menu/m03/zh/objective4"))
tap("enter") run(3)
for _,o in ipairs(camps) do if o.required then W.damage(pilot,o,20,"player",false,1) end end
run(6)
assert(s.finale.sipli and s.finale.phase=="egress" and active("finale/clear"))
tap("space") run(45,1/30)
assert(AC6Debrief.mission==3 and AC6Debrief.phase=="report" and active("finale/zhsipli"))
assert(AC6Debrief.stats.own==16 and AC6Debrief.stats.points==3900 and s.finale.score==9100)
run(30,1/30)
assert(active("finale/zhsreport0"))
tap("mouse left") run(2)
assert(active("finale/zhsreport1"))
tap("space") run(2)
assert(active("finale/zhsreport4"))
tap("enter") run(3)
assert(M.page=="map" and M.row==3 and not AC6Debrief.phase and active("finale/zhstats_sipli"))
-- skip 5 removes the optional escorts too. No new kills, points or
-- supply are granted. Cross a map boundary during the final transmission.
M.missionMenu(3,false) run(3)
toggle() cmd("skip 1") run(3)
toggle() cmd("skip 3") run(3)
toggle() cmd("skip 4") run(3)
s=pilot.weapons
local old=s.targets
assert(not W.damage(pilot,old[1],1,"player",false,0))
assert(W.damage(pilot,old[1],9,"player",false,1))
assert(W.damage(pilot,old[2],9,"ally"))
assert(W.damage(pilot,old[3],9,"player",false,2))
local kills=M.stats[3]
local value=pilot.score
local tracks={}
local previousStart,serial=StartStream,0
function StartStream(file,level)
    local key=file:match("/finale/(sreport%d)%.mp3") or file:match("/radio/(sipli%w+)%.mp3")
    if key then tracks[#tracks+1]=key end
    serial=serial+1
    return serial
end
toggle() cmd("skip 5") run(3)
assert(pilot.weapons==s and #s.targets==0 and s.remaining==0 and s.finale.phase=="egress")
for _,o in ipairs(old) do assert(o.health==0) end
assert(M.stats[3]==kills and pilot.score==value and s.summary.total==3)
local f=s.finale
assert(f.score==5650 and not s.selected and not s.support and #s.shots==0 and #s.airMissiles==0)
pilot.y=0 pilot.z=AC6Sipli.bounds.north
run(580,1/30)
assert(not AC6Crash.active and f.phase=="egress" and active("radio/zh_sipliHome3"))
run(29,1/30)
local E=AC6Debrief
assert(E.phase=="report" and not AC6Sortie.save and E.stats.own==2 and E.stats.team==1)
assert(E.ranks[1] and not E.ranks[2] and E.ranks[3] and E.ranks[4])
assert(E.stats.combo==50 and E.stats.weapons[2]==50 and E.stats.share==67)
assert(E.stats.tally.grounds.n==2 and E.stats.tally.grounds.value==450)
run(845,1/30)
assert(E.done and E.line==5 and active("finale/zhsreport4"))
assert(table.concat(tracks," ")=="sipliClear sipliBet sipliHome sreport0 sreport1 sreport2 sreport3 sreport4",table.concat(tracks," "))
StartStream=previousStart
tap("enter") run(3)
assert(M.page=="map" and M.row==3 and not E.phase)
-- A direct jump in Campaign continues from Sipli to Bartolomeo.
M.free=false
M.missionMenu(3,false) run(3) toggle() cmd("skip 5") run(3)
s=pilot.weapons
assert(s.finale.sipli and s.finale.phase=="egress" and #s.targets==0 and not s.summary and s.remaining==0)
assert(not M.free)
tap("space") run(45,1/30)
assert(E.phase=="report" and active("finale/zhcampaign"))
tap("space") run(2)
tap("enter") run(3)
assert(not E.phase and M.page=="brief" and M.mission==4)
tap("space") run(3)
assert(M.page=="prep" and not M.free)
toggle() cmd("skip 4") run(3)
local b=pilot.weapons
assert(b.sipli.barto and b.sipli.sweepTick and b.remaining==30)
toggle() cmd("skip 5") run(3)
assert(b.finale.barto and b.finale.bonus==6500)
tap("space") run(45,1/30)
assert(E.phase=="report" and active("finale/zhbarto"))
tap("space") run(2)
tap("enter") run(3)
if E.phase=="licenses" then tap("enter") run(3) end
assert(E.phase=="thanks" and active("finale/zhthanks"))
-- The shop uses grouped bay controls. Its live balance must be editable
-- here as well as in flight, without replaying purchases or granting stock.
OnRestart() run(4)
M.missionMenu(1,false) run(3)
for _,key in ipairs({"down","enter","enter","enter"}) do tap(key) run(3) end
assert(M.page=="store" and H.slot==2 and not H.inventory[1].UGB)
toggle() cmd("money -99999999") toggle()
tap("enter") run(2)
assert(H.credits==0 and H.notice=="funds")
toggle() cmd("money +3900") toggle()
assert(not H.notice and H.credits==3900 and not H.inventory[1].UGB)
tap("enter") run(2) assert(H.dialog=="confirm")
toggle() cmd("money -1") toggle()
tap("enter") run(2)
assert(H.credits==3899 and not H.inventory[1].UGB and H.notice=="funds")
toggle() cmd("money +1") toggle()
tap("enter") run(2) tap("enter") run(2)
assert(H.credits==0 and H.inventory[1].UGB and H.notice=="bought")
game='Skirmish' OnRestart() run(2)
assert(not AC6Console and not terminal() and not AC6LocalCompiler)
""")
print("Sandbox gate, hotkey, commands, Lua compiler, profile isolation, launches, all jumps and retry passed")
