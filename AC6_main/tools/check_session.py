"""Offline checks for flight-only matches, launches and post-wave HUD."""
from pathlib import Path

exec(Path('tools/check.py').read_text().split("tex={}")[0])
assert {f.name for f in Path("media").glob("fx_*.mp3")} == {"fx_mssl.mp3","fx_xma4.mp3"}
lua.execute("""
local humans,actions,teams,pending={true,false},{},{}
function EnableKey(name,value) actions[name]=value end
function IsHumanOnSide(side) return humans[side] end
function ScheduleCall(delay,callback) pending=callback end
function GetDeviceCountSide(side) return 4 end
function GetDeviceIdSide(side,i) return side+math.floor(i/2)*100 end
function GetDeviceTeamIdActual(id) return id end
function ExecuteInScript(file,id,code)
    assert(file=="ai/ai.lua")
    local flags={HumanAssist=id==102}
    local runBot=assert(loadstring(code))
    setfenv(runBot,{data=flags})()
    teams[id]=flags
end
OnRestart()
assert(locked and not actions.PanUp and not actions.FireWeapon and not actions.DeleteNode)
assert(teams[2].Disable and teams[2].DisableCommander and not teams[102].Disable and not teams[1])
teams={} pending()
assert(teams[2].Disable)
run(3)
assert(OnKey("F",true) and OnKey("F",false) and locked)
assert(not OnKey("escape",true))
OnExit()
assert(not locked and actions.PanUp and actions.FireWeapon and actions.DeleteNode and not OnKey("f",true))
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
assert(#fx==2 and fx[1]=="./media/fx_mssl.mp3" and fx[2]==fx[1])
s.mode=2
advance(36)
assert(#s.salvo==4 and #fx==2)
advance(1,{launch=2})
assert(#fx==3)
advance(35) assert(#fx==5)
advance(1) assert(#fx==6 and not next(stopped))
for i=3,6 do assert(fx[i]=="./media/fx_xma4.mp3") end
OnStreamComplete(3,false)
AC6Music.stop()
for i=1,6 do assert((not stopped[i])==(i==3)) end
for _,o in ipairs(s.targets) do if o.required then w.damage(p,o,4,"player") end end
assert(p.score==400 and s.awaitingRetreat)
for i,v in ipairs({"simple","full","full","orbit"}) do
    AC6Draw.begin()
    local cam=AC6Camera.view(p,i==4 and 1 or i)
    cam.mix=i==4 and 1 or 0
    AC6Camera.hud(p,cam,i==4 and 1 or i)
    w.hud(p,cam) AC6Radar.hud(p)
    AC6Draw.finish()
    assert(active("hud_"..v.."_retreat") and not active("hud_"..v))
    assert(not active("hud_w_clear") and not active("hud_r_destroyed"))
end
OnExit()
print("AI sides, control ownership, silent gun/locks, six launch streams and retreat HUD passed")
""")
