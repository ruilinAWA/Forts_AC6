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
-- Only a campaign requires its own suspended world. The normal active
-- checkpoint remains available in Free Mission and during a field service.
local parked
local fields={"save","saved","mission","startPoint","level","weapon","free",
    "plane","slot","wingPlane","wingSlot"}
function R.reset()
    parked=nil
    for _,key in ipairs(fields) do R[key]=nil end
end
local function park()
    parked={kills=AC6Menu.stats[3],gallery=copy(AC6Gallery.log.kills)}
    for _,key in ipairs(fields) do parked[key]=R[key] end
end
-- A campaign rewind must not undo kills made in intervening free sorties.
-- Add the free-play delta to *both* snapshots once, including weapon types.
local function addDelta(dest,now,before)
    for k,v in pairs(now) do
        if type(v)=="table" then addDelta(dest[k],v,before[k])
        else dest[k]=dest[k]+v-before[k] end
    end
end
local function unpark()
    local function adjust(state)
        if not state or state.restart then return end
        state.kills=state.kills+AC6Menu.stats[3]-parked.kills
        addDelta(state.gallery,AC6Gallery.log.kills,parked.gallery)
    end
    for _,key in ipairs(fields) do R[key]=parked[key] end
    adjust(R.saved)
    if R.save~=R.saved then adjust(R.save) end
    parked=nil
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
    if AC6Menu.free then
        if R.saved and not R.free then park() end
    elseif not AC6Coop.active then
        parked=nil
        local profile=AC6Menu.profile
        profile.mission,profile.level=AC6Menu.mission,AC6Menu.level
    end
    R.clear()
    R.mission=AC6Menu.mission
    R.startPoint=AC6Menu.startPoint
    R.plane=AC6Menu.plane or 1
    R.slot=AC6Menu.slot or 1
    R.level,R.weapon,R.free=AC6Menu.level,AC6Menu.weapon,AC6Menu.free
    R.wingPlane,R.wingSlot=AC6Menu.wingPlane,AC6Menu.wingSlot
end
local function snapshot(p,view)
    -- Rewind kills with the targets. Flight time continues to count the
    -- time actually flown and a checkpoint is not a second launch.
    return {pilot=copy(p),view=view,kills=AC6Menu.stats[3],gallery=copy(AC6Gallery.log.kills),
        wingPlane=AC6Menu.wingPlane,wingSlot=AC6Menu.wingSlot}
end
-- Snapshot at the end of the kill tick, once damage, score and remaining
-- ammo have settled. A retry clones the snapshot, never the crashed world.
function R.advance(p,view)
    local s=p.weapons
    if s.sipli then
        local n=s.sipli.cleared
        -- Save the start of the final assault separately from the last
        -- checkpoint on the approach, including its fresh 20-minute clock.
        local assault=s.sipli.barto and s.sipli.sweepTick
        if assault then n=3 end
        if not s.finale and (assault or not s.sipli.sweepTick) and n>0 and (not R.save or n>R.save.cleared) then
            R.save=snapshot(p,view)
            R.save.cleared=n
        end
    elseif not R.save and R.final(s) then R.save=snapshot(p,view) end
end
function R.leave(p,view,failed)
    if not failed and p.service then
        R.slot,R.wingPlane,R.wingSlot=p.service.slot,p.service.wingPlane,p.service.wingSlot
    end
    if failed then R.saved=R.save or {restart=true}
    else R.saved={pilot=p,view=view,kills=AC6Menu.stats[3],gallery=copy(AC6Gallery.log.kills)} end
end
-- Browsing the briefing, mission directory or loadout never consumes the save.
function R.prepare(free)
    if free==nil then free=R.free end
    if not free and parked then unpark() end
    if not free and (not R.saved or R.free) then
        local profile=AC6Menu.profile
        AC6Menu.mission,AC6Menu.level,AC6Menu.free=profile.mission,profile.level,false
        AC6Menu.startPoint,AC6Menu.weapon=1,1
        return false
    end
    AC6Menu.mission=R.mission or 1
    AC6Menu.startPoint=R.startPoint
    local pilot=R.saved.pilot
    AC6Menu.level,AC6Menu.free=R.level,R.free
    AC6Menu.weapon=pilot and pilot.weapons.mode or R.weapon
    AC6Menu.plane,AC6Menu.slot=R.plane or 1,R.slot
    AC6Menu.wingPlane,AC6Menu.wingSlot=R.wingPlane or 1,R.wingSlot or 1
    return true
end
function R.restore(resume)
    local state=resume and R.saved or R.save
    if not state then return end
    if resume then
        R.weapon=AC6Menu.weapon
        R.plane=AC6Menu.plane or R.plane or 1
        R.slot=AC6Menu.slot or R.slot
        R.wingPlane,R.wingSlot=AC6Menu.wingPlane,AC6Menu.wingSlot
    end
    AC6Menu.mission=R.mission or 1
    AC6Menu.startPoint=R.startPoint
    AC6Menu.level,AC6Menu.weapon,AC6Menu.free=R.level,R.weapon,R.free
    AC6Menu.activeLevel,AC6Menu.activeWeapon=R.level,R.weapon
    AC6Menu.plane,AC6Menu.slot=R.plane or 1,R.slot
    AC6Menu.wingPlane,AC6Menu.wingSlot=R.wingPlane or 1,R.wingSlot or 1
    R.saved=nil
    if state.restart then return end
    AC6Menu.stats[3]=state.kills
    if state.gallery then AC6Gallery.log.kills=copy(state.gallery) end
    local pilot=copy(state.pilot)
    if resume then AC6Weapons.equip(pilot.weapons,R.slot,R.plane) end
    R.plane=pilot.weapons.plane or 1
    AC6Menu.plane=R.plane
    if not AC6Flight.aircraft(pilot).reheat then pilot.afterburner=false end
    AC6Menu.slot=pilot.weapons.slot or 1
    if not resume and pilot.weapons.sipli then
        R.slot,R.wingSlot=AC6Menu.slot,state.wingSlot or R.wingSlot
        R.wingPlane=state.wingPlane or R.wingPlane
        AC6Menu.wingPlane,AC6Menu.wingSlot=R.wingPlane,R.wingSlot
    end
    if resume and pilot.service then
        local b=pilot.service
        b.slot,b.wingPlane,b.wingSlot=R.slot,R.wingPlane or 1,R.wingSlot or 1
        b.hold,b.repaint,b.options,b.mx,b.my=0,true,nil,nil,nil
        AC6Weapons.equip(b.pilot.weapons,b.slot,R.plane)
        if not AC6Flight.aircraft(b.pilot).reheat then b.pilot.afterburner=false end
    end
    if resume or not pilot.weapons.sipli then AC6Menu.configureWing(pilot.weapons) end
    if resume and pilot.weapons.mode~=R.weapon then
        AC6Weapons.press(pilot,{},tostring(R.weapon))
    end
    return pilot,state.view
end
AC6Sortie=R
