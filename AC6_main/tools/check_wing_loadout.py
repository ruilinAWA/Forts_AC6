"""Shared hangar inventory, wingman presets and actual allied SP fire."""
from pathlib import Path
import os
import sys

base = Path("tools/check.py").read_text(encoding="utf8").split("tex={}")[0]
if "--release" in sys.argv:
    os.chdir("../.build/AC6_main")
exec(base)
lua.execute("""
local M,H,W,R=AC6Menu,AC6Hangar,AC6Weapons,AC6Sortie
local maps={AC6Bay,AC6Vitoze,AC6Sipli}
local function keys(...)
    for _,k in ipairs({...}) do M.key(k) end
end
local function setup(mission,free)
    M.free,M.level=free,2
    M.missionMenu(mission,false)
    assert(M.page=="prep")
    keys("enter","enter")
    assert(M.page=="loadout" and not H.wing)
end
local function deploy(mission)
    local p={score=0,mission=mission,startPoint=1}
    maps[mission].reset(p)
    W.reset(p)
    M.configure(p)
    R.start()
    return p,p.weapons,p.weapons.friends[p.weapons.wingman]
end
-- A pilot with no purchases cannot equip a locked plane or store on either jet.
setup(2,false)
keys("d","enter","down")
assert(M.page=="wingplane" and H.index==1)
keys("enter","d")
assert(M.page=="wingloadout" and H.slot==1)
keys("b","b")
assert(M.page=="loadout" and H.slot==1 and not H.wing)
H.inventory[1].UGB=true
H.inventory[1].RCL=true
assert(H.unlockAircraft("F/A-18F"))
H.inventory[5]={XAGM=true}
for _,free in ipairs({false,true}) do
    for mission=1,3 do
        setup(mission,free)
        keys("d","enter")
        assert(M.slot==2)
        if free or mission>1 then
            assert(M.page=="wingplane" and H.wing)
            keys("down","enter","d")
            assert(M.page=="wingloadout" and H.index==5 and H.slot==3)
            keys("enter")
            assert(M.standby and M.wingPlane==5 and M.wingSlot==3)
            M.draw(.016)
            assert(active("menu/hangar_ui/short5") and active("menu/hangar_ui/shortXAGM"))
            assert(active("menu/hangar_ui/short1") and active("menu/hangar_ui/shortUGB"))
            keys("mouseright","b")
            assert(M.page=="wingplane" and H.index==5 and M.slot==2)
            keys("enter","enter")
            local p,s,o=deploy(mission)
            assert(o.aircraft=="F/A-18F" and o.model=="f18" and o.specialWeapon=="XAGM" and o.specialAmmo==32)
            assert(s.racks[2].code=="UGB")
            o.specialAmmo=11
            R.leave(p,1,false)
            M.wingPlane,M.wingSlot=1,1
            R.prepare()
            local restored=R.restore(true).weapons
            local copy=restored.friends[restored.wingman]
            assert(M.wingPlane==5 and M.wingSlot==3 and copy.specialWeapon=="XAGM" and copy.specialAmmo==11)
        else
            assert(M.page=="loadout" and M.standby and M.wingPlane==1 and M.wingSlot==1)
        end
    end
end
print("Campaign and free missions, shared ownership, separate loadouts, back and continue passed")

-- Use the actual Sipli terrain and ally updates, with a stationary target
-- and no other shooters in range. Neither shot may enter the player replay.
local function order(p)
    local k={}
    AC6Orders.input(p,k,"up",true)
    AC6Orders.input(p,k,"up",false)
end
do
    setup(2,false)
    keys("enter","down","enter","enter")
    local p,s,o=deploy(2)
    assert(o.tactic=="takeoff" and o.specialWeapon=="SAAM")
    local t=s.targets[1]
    s.selected=t
    order(p)
    AC6CombatAI.valley(s,AC6Vitoze,p)
    assert(o.tactic=="takeoff" and #s.airMissiles==0)
    o.tactic,o.gear="formation",nil
    o.x,o.y,o.z=t.x,t.y,t.z-4600
    o.vx,o.vy,o.vz=0,0,310
    s.tick=1
    AC6CombatAI.valley(s,AC6Vitoze,p)
    assert(o.tactic=="attack" and o.specialAmmo==17 and s.airMissiles[1].weapon=="SAAM")
    print("Vitoze keeps takeoff priority, then fires wingman's selected AA missile")
end
for slot=2,3 do
    setup(3,false)
    keys("enter","enter",slot==2 and "d" or "a","enter")
    local p,s,o=deploy(3)
    local code=slot==2 and "UGB" or "RCL"
    assert(o.specialWeapon==code and s.racks[2].code=="XMA4")
    for _,a in ipairs(s.friends) do if a~=o then a.hold=true end end
    local t
    for _,a in ipairs(s.targets) do
        a.hold=true
        if not t and a.kind=="ground" then t=a end
    end
    s.selected=t
    s.replay={frames={},shots={}}
    t.health,t.maxHealth=3,3
    o.wingMSSL=math.huge -- isolate SP impacts from standard missiles
    o.x,o.y,o.z=t.x,t.y+500,t.z-6000
    o.vx,o.vy,o.vz=0,0,320
    local shots,ammo,kills=0,o.specialAmmo,M.stats[3]
    local wingKills=AC6Gallery.log.kills.wingGround
    local resumed=false
    order(p)
    for tick=1,3000 do
        s.tick=tick
        AC6CombatAI.sipli(s,AC6Sipli,p)
        for _,a in ipairs(s.airMissiles) do
            if a.store and a.age==1 then
                assert(a.ally and a.store==code and a.source==o.id and not a.target)
                shots=shots+1
                if shots==1 then
                    AC6Draw.begin() s.radar=3 AC6Radar.hud(p) AC6Draw.finish()
                    local blue=false
                    for _,c in pairs(controls) do
                        if c.show and c.file and c.file:find("/hud_r_missile") and c.color[3]>c.color[2] then blue=true end
                    end
                    assert(blue)
                end
            end
        end
        if shots==1 and not resumed then
            -- Resume during the bomb's fall or between the first two
            -- rockets, with neither a refill nor a second burst debit.
            R.leave(p,1,false)
            R.prepare()
            p=R.restore(true)
            s=p.weapons
            o,t=s.friends[s.wingman],s.targets[t.id]
            assert(o.specialAmmo==ammo-1 and o.strikeRack.ammo==ammo-1)
            assert((slot==2 and not o.burst) or (slot==3 and o.burst.index==2))
            resumed=true
        end
        if shots>0 and not o.burst and t.health==0 then break end
    end
    print(code,shots,"allied rounds, target health",t.health)
    assert(resumed and shots==(slot==2 and 1 or 12) and o.specialAmmo==ammo-1)
    assert(t.health==0 and #s.replay.shots==0 and #s.shots==0 and M.stats[3]==kills and s.racks[2].ammo==40)
    assert(AC6Gallery.log.kills.wingGround>wingKills)
end
""")
