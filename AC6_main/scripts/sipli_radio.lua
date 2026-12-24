-- Sipli dialogue follows the two successful operations, not a fixed
-- playthrough. The mission clock is authoritative even with audio muted.
local R={}
local clips=AC6RadioClips
local opening={
    {2.8,"spGhost"},{9.86,"spCenter"},{14.61,"spEast"},{19.15,"spWest"},
    {22.12,"spProtect"},{27.75,"spPick"},{34.1,"spOdds"},
    {45.5,"spForces"},{50.35,"spBet"},{57.4,"spSurround"},{67.8,"spID"},
}
local cleared={
    {{.35,"spWarlockWon"},{6.35,"spWarlockSplit"}},
    {{.35,"spQuoxWon"},{9.7,"sipliQuox"}},
    {{.35,"spSteelWon"},{7.1,"spSteelMove"}},
}
local calls={
    {"spBridge","spStop","spAntiAir","spFlak"},
    {"spQuoxCall","spQuoxESM","spQuoxCover","spCoverFire","spQuoxEasy","spQuoxSlow","spTanks"},
    {"spWestCall","spHowitzers","spAntiAir","spFlak","spBird","spHold","spHurry"},
}
function R.regroup(ops)
    return cleared[ops.winners[2]]
end

-- The last return call depends on who survived. Derive the transition
-- from the same list as the HUD, including the decoded tail of the clip.
function R.home(s,wing)
    local list={{2,"sipliClear"}}
    for _,o in ipairs(s.friends) do
        if o.callsign=="windhover" and o.health>0 then
            list[#list+1]={7.7,"sipliBet"}
            break
        end
    end
    if wing then list[#list+1]={#list==2 and 11.1 or 7.7,"sipliHome"} end
    local last=list[#list]
    return list,math.ceil((last[1]+clips[last[2]].length+.12)*120)
end

local function axis(s)
    if s.operation and s.operation~=0 then return s.operation end
    local selected=s.selected
    if selected and selected.health>0 and s.sipli.zones[selected.zone].started then
        return selected.zone
    end
    local best,tick=nil,-1
    for i,a in ipairs(s.sipli.zones) do
        if not a.cleared and a.started and a.started>tick then best,tick=i,a.started end
    end
    return best
end
local function sector(q,s,t,room,play)
    local id=axis(s)
    if not id then return end
    local a=s.sipli.zones[id]
    if a.cleared or not a.started then return end
    local name
    if id==3 and a.left<=a.total/2 and not q.sent.spSteelHalf then name="spSteelHalf"
    elseif id==3 and q.sent.spSteelHalf and not q.sent.spYellow then name="spYellow"
    elseif id==3 and a.left<=6 and not q.sent.spStrike then name="spStrike"
    elseif id==2 and a.left<=5 and not q.sent.spQuoxCharge then name="spQuoxCharge"
    elseif id==1 and a.left<=4 and not q.sent.spWarlockPush then
        q.sent.spWarlockHalf=true
        name="spWarlockPush"
    elseif id==1 and a.left<=a.total/2 and not q.sent.spWarlockHalf then
        name="spWarlockHalf"
    else
        for _,line in ipairs(calls[id]) do
            if not q.sent[line] then name=line break end
        end
    end
    if not name or room<clips[name].length+.3 then return end
    if name=="spQuoxESM" then
        local active=false
        for _,o in ipairs(s.stations) do
            if o.zone==2 and o.health>0 then active=true break end
        end
        if not active then q.sent[name]=true return end
    end
    q.sent[name]=true
    play(q,name,t)
    return true
end

-- Combat calls expire quickly and respect the three-second silence.
function R.combat(q,p,t,room,play)
    local s=p.weapons
    local wing=s.friends[s.wingman]
    local alive=wing and wing.health>0
    local tracked=p.incoming and p.incoming>=s.tick
    if tracked then q.trackedAt=s.tick end
    local function recent(at) return at and s.tick-at<180 end
    local name
    if alive and tracked and t>=q.warning then
        name=q.short and "spRadar" or "spLocked"
    elseif recent(q.trackedAt) and not tracked and t>=q.warning then name="spLost"
    elseif s.lastRack==2 and s.racks[2].ammo==0 and not q.empty and recent(s.lastLaunch) then name="spEmpty"
    elseif alive and recent(s.wingEvaded) then name="spEvade"
    elseif recent(s.lastMissileHit) then name="spHit"
    elseif s.lastRack==1 and recent(s.lastLaunch) then name="spFox"
    elseif s.support and s.support.mode=="attack" and recent(s.support.started) then
        local steel=s.sipli.zones[3]
        name=(steel.supporting or (s.sipli.sweepTick and steel.success)) and "spSteelAck" or "spAcquired"
    elseif s.feed[1] and s.feed[1].ttl>710 and (s.feed[1].model=="mir" or s.feed[1].model=="f4e") then name="spEject"
    end
    if name and clips[name].length+.3<room then
        if name=="spLocked" or name=="spRadar" or name=="spLost" then
            q.short,q.warning=not q.short,t+18
        elseif name=="spEmpty" then q.empty=true end
        play(q,name,t)
        return true
    end
end
function R.front(q,p,t,play,allowed)
    local s=p.weapons
    local ops=s.sipli
    local id=ops.winners[1]
    q.sent=q.sent or {}
    local room=math.huge
    if id then
        local age=(s.tick-ops.zones[id].cleared)/120
        local list=cleared[id]
        local i=q.winIndex or 1
        local cue=list[i]
        if i==3 then cue={13,"spRedirect"}
        elseif i==4 then cue={19.5,"spRequest"} end
        if cue then
            if age>=cue[1] then
                q.winIndex=i+1
                if age-cue[1]<.65 then play(q,cue[2],t) end
            end
            return
        end
    else
        local cue=opening[q.index]
        while cue and t>=cue[1] do
            local name=cue[2]
            q.index=q.index+1
            if t-cue[1]<.65 and allowed(name,p) then play(q,name,t) end
            cue=opening[q.index]
        end
        if cue then room=cue[1]-t end
        if t<40 then return end
    end
    if t<q.quietUntil then return end
    if not R.combat(q,p,t,room,play) then sector(q,s,t,room,play) end
end

function R.sweep(q,p,t,room,play)
    local s=p.weapons
    if t<24 or t<q.quietUntil or s.remaining==0 then return end
    if R.combat(q,p,t,room,play) then return end
    local name
    if s.sipli.halfAt then
        if not q.reply then return end
        if s.remaining<=4 then
            if q.last and not q.hq then name="spHQ" end
        elseif not q.retreat then name="spWithdraw" end
    elseif t>=66.5 and not q.chase then name="spSaker"
    elseif t>=50 and not q.fire then name="spFire" end
    if not name or clips[name].length+.25>room then return end
    if name=="spHQ" then q.hq=true
    elseif name=="spWithdraw" then q.retreat=true
    elseif name=="spSaker" then q.chase=true
    else q.fire=true end
    play(q,name,t)
end
AC6SipliRadio=R
