"""Exercise M02 voice triggers, language selection and fly-out without Forts."""
from pathlib import Path
import os, sys
base = Path("tools/check.py").read_text().split("tex={}")[0]
if "--release" in sys.argv:
    os.chdir("../.build/AC6_main")
exec(base)
lua.execute("""
local H,D,S,V,W=AC6Radio,AC6Draw,AC6Settings,AC6Vitoze,AC6Weapons
local names,played,cam={},{},{mix=0}
local p={score=0}
local function reset(practice)
    H.reset()
    p.practice=practice
    V.reset(p) W.reset(p)
    return p.weapons
end
local s=reset(false)
S.subtitles,S.fxVolume=2,70
local interrupted
local function hud()
    D.begin() H.hud(p,cam) D.finish()
    assert(not interrupted,interrupted)
end
local function frame(t)
    s.tick=math.floor(120*t+.5)
    hud()
end
local function progress(t)
    while s.tick<120*t do frame(math.min(t,s.tick/120+.25)) end
end
function StartStream(file)
    local name=file:match("/radio/(%w+).mp3")
    if name then
        local last=names[#names]
        if last and last.world==s and not s.finale and last.untilTick>s.tick then
            interrupted=last.name.." interrupted by "..name
        end
        names[#names+1]={world=s,name=name,untilTick=s.tick+120*AC6RadioClips[name].length}
        played[name]=(played[name] or 0)+1
    end
    return #names
end
function StopStream() end
local function check(name)
    assert(names[#names].name==name,name.." vs "..names[#names].name)
    assert(active("radio/zh_"..name.."1"),name)
end
frame(0) progress(3) check("vclear")
progress(7) check("vridge")
assert(active("radio/motion/vwatch1"))
S.subtitles=4 hud() assert(active("radio/ru_vridge1"))
S.subtitles=3 hud() assert(active("radio/en_vridge1"))
S.subtitles=5 hud() assert(not active("radio/en_vridge1"))
S.subtitles=2
progress(12) check("vhere")
progress(21) assert(not played.vlift)
s.stations[1].health=0
p.runway=nil p.gear=.03
progress(22) assert(not played.vlift)
p.gear=nil progress(22.25) check("vlift")
progress(29) s.esm=2 progress(29.25) check("vsupport")
s.esm=0 progress(30) s.esm=1
progress(97)
for _,key in ipairs({"vlift","vsupport","vorders","vfight","vlast","vradar",
    "vwhere","vassist","vsmoke","vfront","vfind","vdata","vcivils","vprotect","vground",
    "vpilots","vsurrender"}) do
    assert(played[key]==1,key)
end
local function wave(index,time,line)
    progress(time-.25) s.wave=index frame(time)
    if line then check(line) end
end
wave(1,108,"vwave")
-- Two rapid kills during a call, only the current total may be read out.
s.remaining=9 progress(109)
s.remaining=8 progress(115.5) assert(not played.vtwo)
progress(115.75) check("vtwo")
assert(not played.vdown)
wave(2,140,"vmany")
assert(played.vdefeat and played.vbroadcast and played.vcapital)
wave(3,172,"vmore")
assert(played.vgames and played.vlies and played.vmine)
progress(193)
for i,key in ipairs({"vnice","vfour","vfive","vsix","vseven","veight","vnine"}) do
    s.remaining=8-i
    progress(s.tick/120+.25)
    check(key)
    progress(s.tick/120+(key=="vfive" and 8 or 7))
    if key=="vfive" then
        check("vholdline")
        progress(s.tick/120+6)
    end
end
wave(4,252)
assert(played.vmore==1 and played.vwave==1 and played.vmany==1)
s.selected={locked=true} progress(253) check("vlock")
progress(260) s.lastLaunch,s.lastRack=s.tick,2 progress(260.25) assert(not played.vfox)
progress(261) s.lastLaunch,s.lastRack=s.tick,2 progress(261.25) check("vfox")
progress(269.25) s.lastLaunch,s.lastRack=s.tick,1 progress(269.5) check("vlaunch")
progress(277.5) W.damage(p,s.targets[2],1,"player",false,2)
progress(277.75) check("vhit")
progress(285.75) p.incoming=s.tick+120 progress(286) check("vtracked")
progress(305) s.lastLaunch,s.lastRack=s.tick,2
progress(305.25) check("vfox")
s.targets[2].attack=true
s.targets[2].x,s.targets[2].y,s.targets[2].z=p.x,p.y,p.z-1250
progress(313) assert(not played.vtail and played.vright==1)
-- The enemy is free to speak. Wait until their call and the normal
-- silence end as well as the Garuda 1 report interval.
progress(316.5) check("vtail")
-- A short threat that leaves before the next gap must not be announced.
s.targets[2].attack=false progress(335) s.lastLaunch,s.lastRack=s.tick,1 progress(335.25) check("vlaunch")
s.targets[2].attack=true progress(337) s.targets[2].attack=false progress(341) assert(played.vtail==1)
local count=#names
frame(370) hud() assert(#names==count)
s.remaining=0
AC6Finale.step(s,p)
local f=s.finale
assert(f.exitTicks==f.exitLeft and f.exitTicks>120*AC6RadioClips.vhome.length)
for i=1,f.exitTicks do
    AC6Finale.step(s,p)
    if i%12==0 then hud() end
    if i==36 then check("vhome") end
    if i==2520 then assert(active("radio/zh_vhome8")) end
    if i==3000 then assert(active("radio/zh_vhome9")) end
end
assert(played.vhome==1 and f.phase=="clear")
count=#names
s=reset(true)
frame(0) progress(120) assert(#names==count)
s=reset(false)
frame(0) progress(3) check("vclear")
frame(56) progress(64)
assert(played.vsmoke==1 and played.vfront==1)
-- A short first interception uses the alternate formation call.
s=reset(false)
s.remaining=9
frame(107) wave(1,108,"vformation")
s=reset(false)
frame(248)
local lead,escort=s.targets[1],s.targets[2]
lead.ax,lead.az=lead.x,lead.z
progress(261) check("vcity")
progress(289) check("vbombing")
progress(300) W.damage(p,lead,1,"player",false,0)
progress(300.25) check("vunderfire")
progress(309)
escort.breakUntil=s.tick+180
progress(310) check("vbreak")
p.runway=nil
escort.attack=true
escort.x,escort.y,escort.z=p.x,p.y,p.z-1200
progress(311) assert(played.vtail==1)
progress(315) check("vtail")
progress(319) check("vright")
progress(322) escort.attack=false
progress(325) check("vshake")
assert(played.vholdline==1)
print("M02 ATC, takeoff, ESM, waves, kill priority, tactical calls, fly-out, resume and free flight passed")
""")
