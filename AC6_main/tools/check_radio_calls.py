"""Local HUD and speech integration, in 120 Hz mission ticks. Run from AC6."""
from pathlib import Path

exec(Path("tools/check.py").read_text("utf8").split("tex={}")[0])
lua.execute("""
local W,R,D=AC6Weapons,AC6Radio,AC6Draw
local s,p,cam,calls,played
function StartStream(file)
    local name=file:match("/radio/(%w+).mp3")
    if name then
        played[name]=(played[name] or 0)+1
        calls[#calls+1]={name,s.tick}
    end
    return #calls+1
end
local function reset(scene)
    R.reset()
    p,cam,calls,played={score=0,mission=scene,startPoint=1},{},{},{}
    if scene==1 then AC6Bay.reset(p)
    elseif scene==2 then AC6Vitoze.reset(p)
    else AC6Sipli.reset(p) end
    W.reset(p)
    s=p.weapons
    s.selected=nil
    AC6Settings.subtitles=2
    AC6Settings.fxVolume=70
end
local function at(tick)
    assert(tick>=s.tick)
    s.tick=tick
    for i=1,2 do D.begin() R.hud(p,cam) D.finish() end
end
local function untilTick(stop)
    while s.tick<stop do at(math.min(stop,s.tick+12)) end
end
local function check(name)
    local last=calls[#calls]
    assert(last and last[1]==name, name.." vs "..(last and last[1] or "-").." at "..s.tick)
    assert(active("radio/zh_"..name.."1"), name)
end
local function fire(tick,rack)
    s.lastLaunch,s.lastRack=tick,rack or 1
    at(tick)
end

-- The first eight seconds count even before the first scripted call.
reset(1)
at(0)
fire(120)
assert(#calls==0 and not active("radio/zh_foxtwo1"))
untilTick(360) check("alert")
untilTick(960) check("ghost")
-- Enemy chatter is not part of the player's cooldown.
reset(1)
at(0)
s.shots={{target={kind="air"}}}
fire(36) check("breakaway")

-- A gap in drawing must not discard the cooldown. Neither does a change
-- in map size, re-entering ESM, or a lock acquired in the blocked window.
reset(3)
at(12000) fire(12001) check("spFox")
s.esm=1 at(12601)
s.lastMissileHit=12958
at(12960)
assert(#calls==1 and not active("radio/zh_spESM1"))
at(12961) check("spESM")
assert(calls[2][2]-calls[1][2]==960)
s.esm=2 untilTick(13410)
s.esm=0 at(13412)
s.esm=1 at(13413)
s.esm=0 at(13500)
fire(13920) untilTick(13924)
assert(#calls==2)
fire(13925,2) check("vfox")
s.esm=1 at(14475)
s.allyLaunch=14550 at(14550) check("spAllyFox")
untilTick(15080) check("spESM")
assert(played.spESM==2 and played.spAllyFox==1)
s.esm=2 untilTick(16300)
assert(played.spESM==2)
s.selected={locked=true,kind="air",health=2}
at(16301) check("spLock")
s.selected=nil
untilTick(17261)
s.feed={{ttl=840,model="apc"}}
at(17262) check("spArmour")
s.feed={}
untilTick(18222)
s.feed={{ttl=840,model="howitzer"}}
at(18223) check("spGround")
s.feed={}
untilTick(19183)
s.feed={{ttl=840,model="container"}}
at(19184) check("spFacility")
s.feed={}
untilTick(20144)
s.feed={{ttl=840,model="mir"}}
at(20145) check("spDown")
s.feed={}
untilTick(21105)
cam.missileAlert=true at(21106) check("spEvadeOne")
cam.missileAlert=false
-- The timer is driven by the dispatch, even with effects volume at zero.
reset(3)
AC6Settings.fxVolume=0
at(18000) fire(18001)
assert(active("radio/zh_spFox1") and #calls==0)
AC6Settings.fxVolume=70
s.esm=1 untilTick(18960) assert(#calls==0)
at(18961) check("spESM")
-- Losing and rebuilding the HUD may clear a caption but must not
-- manufacture a new eight-second allowance in the same sortie.
local count=s.objectives
s.objectives=0 at(18962)
s.objectives=count at(18963)
fire(19681)
assert(played.spFox==nil and not active("radio/zh_spFox1"))
at(19921)
assert(played.spFox==nil)
fire(19922) check("spFox")
-- A newly started flight has its own interval.
reset(2)
at(24000)
s.esm=1 at(24001) check("vsupport")
s.esm=0 at(24501) fire(24960)
at(24961) assert(#calls==1)
fire(24962) check("vlaunch")
s.esm=1 untilTick(25921) assert(#calls==2)
at(25922) check("vsupport")

-- Exercise the B -> A route, two distinct action areas, and the
-- acknowledgements of formations that advance to the second phase.
reset(3)
s.operation=2
s.sipli.zones[2].started=1200
untilTick(150*120)
assert(played.spSerac==1 and played.spNoAA==1)
s.sipli.zones[2].left=5
untilTick(171*120)
assert(played.spQuoxCharge==1 and played.spBravo==1)
s.sipli.zones[2].left=s.sipli.zones[2].total
assert(AC6SipliOps.skip(s,p,2))
s.operation=1
local zone=s.sipli.zones[1]
zone.started=s.tick
untilTick(232*120)
assert(played.spQuoxRedirect==1 and played.spQuoxReady==1 and played.spWarlockAttack==1)
zone.left=zone.total/2
untilTick(254*120)
assert(played.spWarlockHalf==1 and played.spOutgunned==1)
zone.left=4
untilTick(275*120)
assert(played.spWarlockPush==1 and played.spTankFinish==1)
zone.left=zone.total
assert(AC6SipliOps.skip(s,p,1))
untilTick(288*120)
assert(played.spWarlockWon==1 and played.spWarlockSplit==1)
untilTick(289*120)
AC6SipliOps.progress(s,p)
assert(s.sipli.sweepTick)
s.racks[1].ammo=40
untilTick(360*120)
assert(played.spSupply==1 and played.spCease==1)
s.support={started=s.tick,mode="attack"}
untilTick(379*120)
assert(played.spWarlockAck==1 and played.spAvAck==1 and played.spSeracAck==1 and not played.spSteelAck)
-- Each airframe radio event is independent of a personal message.
reset(3)
at(12000)
s.allyDamaged=12001 at(12001) check("spEngine")
s.allyMissed=12601 at(12601) check("spMiss")
s.allyLaunch=13201 at(13201) check("spAllyFox")
assert(#calls==3)
-- In the A-first route, the operation-specific follow-up is not the
-- Quox order, and no eastern attack is announced on behalf of Quox.
reset(3)
s.operation=1
s.sipli.zones[1].started=1
untilTick(145*120)
assert(played.spStubborn==1 and not played.spQuoxReady)
reset(3)
s.operation=2
s.sipli.zones[2].started=1
untilTick(175*120)
assert(played.spResist==1 and played.spQuoxESM==1)
print("Garuda 1 launch/ESM/lock/kill timing, independent ally calls, B-A dialogue and sweep acknowledgements passed")
""")
