-- Single-player session saves. Preserve references (e.g. a missile and
-- the lock selector pointing to the same enemy) across repeated retries.
local R={}
local function copy(v,memo)
    if type(v)~="table" then return v end
    memo=memo or {}
    if memo[v] then return memo[v] end
    local t={}
    memo[v]=t
    for k,value in pairs(v) do t[copy(k,memo)]=copy(value,memo) end
    return t
end
function R.clear()
    R.save,R.saved=nil,nil
end
function R.final(s)
    -- nextWave sets no additional objectives on the slow route. Practice
    -- also starts with zero remaining, but never has mission objectives.
    return s.objectives>0 and s.remaining==0 and s.awaitingRetreat
end
function R.start()
    R.clear()
    R.mission=AC6Menu.mission
    R.startPoint=AC6Menu.startPoint
    R.slot=AC6Menu.slot or 1
    R.level,R.weapon,R.free=AC6Menu.level,AC6Menu.weapon,AC6Menu.free
    R.wingPlane,R.wingSlot=AC6Menu.wingPlane,AC6Menu.wingSlot
end
local function snapshot(p,view)
    return {pilot=copy(p),view=view,kills=AC6Menu.stats[3]}
end
-- Snapshot at the end of the kill tick, once damage, score and remaining
-- ammo have settled. A retry clones the snapshot, never the crashed world.
function R.advance(p,view)
    local s=p.weapons
    if s.sipli then
        local n=s.sipli.cleared
        if not s.finale and not s.sipli.sweepTick and n>0 and (not R.save or n>R.save.cleared) then
            R.save=snapshot(p,view)
            R.save.cleared=n
        end
    elseif not R.save and R.final(s) then R.save=snapshot(p,view) end
end
function R.leave(p,view,failed)
    if failed then R.saved=R.save or {restart=true}
    else R.saved={pilot=p,view=view,kills=AC6Menu.stats[3]} end
end
-- Browsing the briefing, mission directory or loadout never consumes the save.
function R.prepare()
    AC6Menu.mission=R.mission or 1
    AC6Menu.startPoint=R.startPoint
    local pilot=R.saved.pilot
    AC6Menu.level,AC6Menu.free=R.level,R.free
    AC6Menu.weapon=pilot and pilot.weapons.mode or R.weapon
    AC6Menu.slot=R.slot
    AC6Menu.wingPlane,AC6Menu.wingSlot=R.wingPlane or 1,R.wingSlot or 1
end
function R.restore(resume)
    local state=resume and R.saved or R.save
    if not state then return end
    if resume then
        R.weapon=AC6Menu.weapon
        R.slot=AC6Menu.slot or R.slot
        R.wingPlane,R.wingSlot=AC6Menu.wingPlane,AC6Menu.wingSlot
    end
    AC6Menu.mission=R.mission or 1
    AC6Menu.startPoint=R.startPoint
    AC6Menu.level,AC6Menu.weapon,AC6Menu.free=R.level,R.weapon,R.free
    AC6Menu.activeLevel,AC6Menu.activeWeapon=R.level,R.weapon
    AC6Menu.slot=R.slot
    AC6Menu.wingPlane,AC6Menu.wingSlot=R.wingPlane or 1,R.wingSlot or 1
    R.saved=nil
    if state.restart then return end
    AC6Menu.stats[3]=state.kills
    local pilot=copy(state.pilot)
    if resume then AC6Weapons.equip(pilot.weapons,R.slot) end
    AC6Menu.slot=pilot.weapons.slot or 1
    if resume or not pilot.weapons.sipli then AC6Menu.configureWing(pilot.weapons) end
    if resume and pilot.weapons.mode~=R.weapon then
        AC6Weapons.press(pilot,{},tostring(R.weapon))
    end
    return pilot,state.view
end
AC6Sortie=R
