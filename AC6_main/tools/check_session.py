"""Offline checks for flight-only matches, launches and post-wave HUD."""
from pathlib import Path

exec(Path('tools/check.py').read_text().split("tex={}")[0])
assert {f.stem for f in Path("media/weapons").glob("*.mp3")} == {
    "mssl","xma4","ugb","rcl","gun","lock","tracked","inbound1","inbound2","inbound3"}
lua.execute("""
local humans,actions,teams,pending={true,false},{},{}
function EnableKey(name,value) actions[name]=value end
function IsHumanOnSide(side) return humans[side] end
function ScheduleCall(delay,callback) pending=callback end
function GetDeviceCountSide(side) return 4 end
function GetDeviceIdSide(side,i) return side+math.floor(i/2)*100 end
function GetDeviceTeamIdActual(id) return id end
function ExecuteInScript(file,id,code)
    if file=="scripts/music.lua" then assert(id==1 and code=="PauseMusic(0)") return end
    assert(file=="ai/ai.lua")
    local flags={HumanAssist=id==102}
    local runBot=assert(loadstring(code))
    setfenv(runBot,{data=flags})()
    teams[id]=flags
end
OnRestart()
assert(locked and not actions.PanUp and not actions.FireWeapon and not actions.DeleteNode)
assert(actions.ToggleDebugMode==false)
assert(teams[2].Disable and teams[2].DisableCommander and not teams[102].Disable and not teams[1])
teams={} pending()
assert(teams[2].Disable)
-- D was still down when the pilot pulled up during a high-G roll.
local step,pilot=AC6Weapons.step
function AC6Weapons.step(p,...) pilot=p step(p,...) end
run(3)
local tick=pilot.weapons.tick
assert(OnKey("left shift",true) and OnKey("d",true))
run(3)
assert(OnKey("left control",true) and OnKey("s",true))
run(8)
assert(actions.ToggleDebugMode==false and pilot.highG and pilot.pitch>0)
for _,key in ipairs({"d","s","left control","left shift"}) do assert(OnKey(key,false)) end
run(3)
assert(not pilot.highG and pilot.weapons.tick>tick)
AC6Weapons.step=step
assert(OnKey("F",true) and OnKey("F",false) and locked)
assert(not OnKey("escape",true))
OnExit()
assert(not locked and actions.PanUp and actions.FireWeapon and actions.DeleteNode and not OnKey("f",true))
assert(actions.ToggleDebugMode==true)
teams={} pending() assert(not next(teams))
humans={true,true}
OnRestart() pending() assert(not next(teams))
humans={false,true}
OnRestart() assert(teams[1].Disable and teams[101].Disable and not teams[2])
teams={}
function InReplay() return true end
OnRestart() run(2) assert(not locked and not next(teams))
function InReplay() return false end
dofile("tools/training.lua")
OnRestart() run(3)
local w,p=AC6Weapons,{score=0}
AC6Bay.reset(p) w.reset(p)
local s=p.weapons
local fx,stopped={},{}
function StartStream(file,volume)
    fx[#fx+1]=file
    return #fx
end
function StopStream(id) stopped[id]=true end
local function advance(n,keys)
    for i=1,n do w.step(p,keys or {},AC6Bay) end
end
advance(50)
assert(s.selected.locked and #fx==0)
advance(1,{tap=true})
assert(s.gunAmmo==799 and #fx==0)
advance(1,{launch=1}) advance(1,{launch=1}) advance(1,{launch=1})
assert(#fx==2 and fx[1]=="./media/weapons/mssl.mp3" and fx[2]==fx[1])
s.mode,s.scan=2,0 -- isolate launch sounds from the switch cue
advance(37)
assert(#s.salvo==4 and #fx==2)
advance(1,{launch=2})
assert(#fx==3)
advance(19) assert(#fx==3)
advance(1) assert(#fx==4)
advance(20) assert(#fx==5)
advance(19) assert(#fx==5)
advance(1) assert(#fx==6 and not next(stopped))
for i=3,6 do assert(fx[i]=="./media/weapons/xma4.mp3") end
OnStreamComplete(3,false)
AC6Music.stop()
for i=1,6 do assert((not stopped[i])==(i==3)) end
local A=AC6Music
local paused={}
function PauseStream(id,value) paused[id]=value end
local q={score=0}
AC6Bay.reset(q) w.reset(q)
local t=q.weapons
local function fireFrames(n,down)
    for i=1,n do
        w.step(q,{mouseleft=down},AC6Bay)
        A.weaponState(t)
    end
end
fireFrames(50,false)
assert(#fx==7 and fx[7]=="./media/weapons/lock.mp3")
fireFrames(35,true)
assert(#fx==8 and fx[8]=="./media/weapons/gun.mp3")
A.pauseFlight(true) assert(paused[7] and paused[8])
A.pauseFlight(false) assert(not paused[7] and not paused[8])
OnStreamComplete(8,false) fireFrames(1,true)
assert(#fx==9 and fx[9]==fx[8])
fireFrames(16,false)
assert(stopped[9] and not stopped[7])
t.selected.locked=false
A.weaponState(t) assert(stopped[7])
t.gunAmmo=0
fireFrames(1,true) assert(#fx==9)
AC6Settings.fxVolume=0
t.gun=15 t.selected.locked=true A.weaponState(t)
assert(#fx==9)
AC6Settings.fxVolume=70
A.weaponState(t) assert(#fx==11)
A.stop() assert(stopped[10] and stopped[11])
for _,o in ipairs(s.targets) do if o.required then w.damage(p,o,4,"player") end end
assert(p.score==400 and s.awaitingRetreat)
for i,v in ipairs({"simple","full","full","simple"}) do
    AC6Draw.begin()
    if i==4 then AC6Camera.look({c=true,j=true},.08,1) end
    local cam=AC6Camera.view(p,i==4 and 1 or i)
    if i==4 then assert(AC6Camera.external and cam.mix>0) end
    AC6Camera.hud(p,cam,i==4 and 1 or i)
    w.hud(p,cam) AC6Radar.hud(p)
    AC6Draw.finish()
    assert(active("hud_"..v.."_retreat") and not active("hud_"..v))
    assert(not active("hud_w_clear") and not active("hud_r_destroyed"))
end
OnExit()
print("AI sides, controls, local gun/lock streams, six launch streams and retreat HUD passed")
""")
