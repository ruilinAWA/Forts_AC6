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
    {{.35,"spWarlockWon"},{7.1,"spWarlockSplit"}},
    {{.35,"spQuoxWon"},{9.7,"sipliQuox"}},
    {{.35,"spSteelWon"},{7.1,"spSteelMove"}},
}
local calls={
    {"spBridge","spStop","spAntiAir","spFlak","spStubborn"},
    {"spQuoxCall","spQuoxESM","spQuoxCover","spSerac","spNoAA","spCoverFire","spQuoxEasy","spQuoxSlow","spTanks","spResist"},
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
local function active(list,key)
    for _,o in ipairs(list) do
        if o.health>0 and not o.hold and (o.callsign==key or o.model==key) then return true end
    end
    return false
end
local function sector(q,s,t,room,play)
    local id=axis(s)
    if not id then return end
    local a=s.sipli.zones[id]
    if a.cleared or not a.started then return end
    local name
    local east=s.sipli.zones[2]
    if id==3 and a.left<=a.total/2 and not q.sent.spSteelHalf then name="spSteelHalf"
    elseif id==3 and q.sent.spSteelHalf and not q.sent.spYellow then name="spYellow"
    elseif id==3 and a.left<=6 and not q.sent.spStrike then name="spStrike"
    elseif id==2 and a.left<=5 and not q.sent.spQuoxCharge then name="spQuoxCharge"
    elseif id==2 and q.sent.spQuoxCharge and not q.sent.spBravo and active(s.friends,"avalanche") then
        name="spBravo"
    elseif id==1 and a.left<=4 and not q.sent.spWarlockPush then
        q.sent.spWarlockHalf=true
        name="spWarlockPush"
    elseif id==1 and a.left<=a.total/2 and not q.sent.spWarlockHalf then
        name="spWarlockHalf"
    elseif id==1 and q.sent.spWarlockPush and not q.sent.spTankFinish then
        name="spTankFinish"
    elseif id==1 and q.sent.spWarlockHalf and not q.sent.spWarlockPush and not q.sent.spOutgunned then
        name="spOutgunned"
    elseif id==1 and not q.sent.spWarlockAttack and east.success and s.tick-east.cleared>=36*120
        and active(s.friends,"quox") then
        name=q.sent.spQuoxReady and "spWarlockAttack" or "spQuoxReady"
    else
        for _,line in ipairs(calls[id]) do
            if not q.sent[line] then name=line break end
        end
    end
    if not name or room<clips[name].length+.3 then return end
    if name=="spSerac" and not active(s.targets,"ah64") then
        q.sent.spSerac,q.sent.spNoAA=true,true
        return
    elseif name=="spNoAA" and not active(s.friends,"avalanche") then
        q.sent[name]=true
        return
    elseif name=="spQuoxESM" then
        local available=false
        for _,o in ipairs(s.stations) do
            if o.zone==2 and o.health>0 then available=true break end
        end
        if not available then q.sent[name]=true return end
    end
    q.sent[name]=true
    play(q,name,t)
    return true
end

local armour={apc=true,tank=true,ifv=true}
local facility={container=true,tent=true,storage=true,tower=true,sub=true}
local function report(model)
    if armour[model] then return "spArmour" end
    if facility[model] then return "spFacility" end
    if model=="mir" or model=="f4e" then return "spDown" end
    if model=="ah64" then return "chopper" end
    return "spGround"
end
-- Sample contact geometry only while the channel is free. The angular
-- check distinguishes a real pursuer from an aircraft off either wing.
local function behind(q,p)
    local s=p.weapons
    if s.tick<(q.lookAgain or 0) then return end
    q.lookAgain=s.tick+60
    for _,o in ipairs(s.targets) do
        if o.kind=="air" and not o.rotor and not o.unmarked and o.health>0 then
            local x,y,z=o.x-p.x,o.y-p.y,o.z-p.z
            local d=x*x+y*y+z*z
            local dot=x*p.fx+y*p.fy+z*p.fz
            if d<3500^2 and dot<0 and dot*dot>d*.72 then return true end
        end
    end
end
local function watch(q,p)
    local s=p.weapons
    local locked=s.selected and s.selected.locked and s.selected
    if locked and locked~=q.locked then q.acquired=s.tick end
    q.locked=locked
    local tracked=p.incoming and p.incoming>=s.tick
    if tracked then q.trackedAt=s.tick end
    q.tracked=tracked
end
R.watch=watch
local function recent(now,at,after)
    return at and at>=(after or 0) and now>=at and now-at<180
end
local function personal(q,p,t,alive)
    local s=p.weapons
    local tick,after=s.tick,q.channel.next
    if t>=q.warning then
        if q.missileAlert and active(s.friends,"windhover") then return "spEvadeOne" end
        if alive and q.tracked then return q.short and "spRadar" or "spLocked" end
    end
    if q.channel.entry then return "spESM" end
    local fresh=recent(tick,s.lastLaunch,after)
    if fresh and s.lastRack==2 and s.racks[2].ammo==0 and not q.empty then return "spEmpty" end
    local killed=s.feed[1]
    if killed and not killed.ally and killed.ttl>710 and tick-(840-killed.ttl)>=after then
        return report(killed.model)
    end
    if recent(tick,s.lastMissileHit,after) then return "spHit" end
    if fresh then
        if s.lastRack==1 then return "spFox" end
        if s.racks[2].code=="XMA4" then return "vfox" end
    end
    if q.locked and recent(tick,q.acquired,after) then return "spLock" end
    local o=s.selected
    if t>=q.nextGuns and o and o.health>0 and o.kind=="air" and o.visible and s.gunAmmo>0 then
        local x,y,z=o.x-p.x,o.y-p.y,o.z-p.z
        if x*x+y*y+z*z<=1000^2 and x*p.fx+y*p.fy+z*p.fz>0 then return "spGuns" end
    end
    if t>=q.warning and behind(q,p) then return "spSix" end
end

-- A paid attack can receive several replies. Only formations still
-- active on this route can acknowledge the order.
local function acknowledge(q,s)
    local order=s.support
    if not order or order.mode~="attack" or s.tick-order.started>=20*120 then return end
    if order.started~=q.request then
        local zones=s.sipli.zones
        q.request,q.replies=order.started,{}
        if s.sipli.barto then
            if active(s.friends,"avalanche") then q.replies[1]="btAck"
            elseif zones[1].success and active(s.friends,"warlock") then q.replies[1]="spWarlockAck"
            else q.replies[1]="spAcquired" end
            return q.replies[1]
        end
        if zones[1].success and active(s.friends,"warlock") then
            q.replies[#q.replies+1]="spWarlockAck"
        end
        if (zones[3].supporting or zones[3].success) and active(s.friends,"steel") then
            q.replies[#q.replies+1]="spSteelAck"
        end
        if active(s.friends,"avalanche") then q.replies[#q.replies+1]="spAvAck" end
        q.replies[#q.replies+1]=zones[2].success and "spSeracAck" or "spAcquired"
    end
    return q.replies[1]
end
-- Friendly launches, enemy chatter and support acknowledgements do not
-- use Garuda 1's combat timer. They still respect dialogue and silence.
function R.combat(q,p,t,room,play)
    local s=p.weapons
    local wing=s.friends[s.wingman]
    local alive=wing and wing.health>0
    local reply=acknowledge(q,s)
    local name=q.ready and personal(q,p,t,alive)
    if not name then
        if reply then name=reply
        elseif s.sipli.barto and recent(s.tick,s.blizzardHit) then name="btBlizzard"
        elseif recent(s.tick,q.trackedAt) and not q.tracked and t>=q.warning then name="spLost"
        elseif alive and recent(s.tick,s.wingEvaded) then name="spEvade"
        elseif recent(s.tick,s.allyDamaged) and not q.engine then name="spEngine"
        elseif recent(s.tick,s.allyMissed) and t>=(q.nextMiss or 0) then name="spMiss"
        elseif recent(s.tick,s.allyLaunch) and t>=(q.nextAlly or 0) then name="spAllyFox"
        elseif s.feed[1] and s.feed[1].ttl>710 and (s.feed[1].model=="mir" or s.feed[1].model=="f4e") then name="spEject" end
    end
    local line=name
    if s.sipli.barto then line=AC6FortressRadio.tactical(name,s,alive,q.ready) end
    if line and clips[line].length+.3<room then
        if not play(q,line,t) then return end
        if reply and name==reply then table.remove(q.replies,1)
        elseif name=="spLocked" or name=="spRadar" or name=="spLost" or name=="spSix" or name=="spEvadeOne" then
            q.short,q.warning=not q.short,t+18
        elseif name=="spGuns" then q.nextGuns=t+26
        elseif name=="spEngine" then q.engine=true
        elseif name=="spAllyFox" then q.nextAlly=t+35
        elseif name=="spMiss" then q.nextMiss=t+45
        elseif name=="spEmpty" then q.empty=true end
        return true
    end
end
function R.front(q,p,t,play,allowed)
    watch(q,p)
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
        if i==3 then cue={13.5,id==2 and "spQuoxRedirect" or "spRedirect"}
        elseif i==4 then cue={19.5,"spRequest"} end
        if cue then
            if age>=cue[1] and (t-age+cue[1]<q.earliest or play(q,cue[2],t)) then
                q.winIndex=i+1
            end
            return
        end
    else
        local cue=opening[q.index]
        while cue and t>=cue[1] do
            local name=cue[2]
            if cue[1]>=q.earliest and allowed(name,p) and not play(q,name,t) then return end
            q.index=q.index+1
            cue=opening[q.index]
        end
        if cue then room=cue[1]-t end
        if t<40 then return end
    end
    if t<q.quietUntil then return end
    if not R.combat(q,p,t,room,play) then sector(q,s,t,room,play) end
end

function R.sweep(q,p,t,room,play)
    watch(q,p)
    local s=p.weapons
    if t<24 or t<q.quietUntil or s.remaining==0 then return end
    if R.combat(q,p,t,room,play) then return end
    local name
    if s.sipli.halfAt then
        if not q.reply then return end
        if s.remaining<=4 and q.last then
            if not q.hq then name="spHQ"
            elseif not q.reform then name="spReform" end
        elseif not q.hurry then name="spHurryBack"
        elseif not q.retreat then name="spWithdraw" end
    elseif t>=35 and not q.chase then name="spSaker"
    elseif t>=41 and not q.supply and (s.racks[1].ammo<50 or s.racks[2].ammo<s.racks[2].capacity) then name="spSupply"
    elseif t>=50 and not q.fire then name="spFire"
    elseif t>=55 and not q.cease then name="spCease" end
    if not name or clips[name].length+.25>room then return end
    if name=="spHQ" then q.hq=true
    elseif name=="spHurryBack" then q.hurry=true
    elseif name=="spReform" then q.reform=true
    elseif name=="spSupply" then q.supply=true
    elseif name=="spCease" then q.cease=true
    elseif name=="spWithdraw" then q.retreat=true
    elseif name=="spSaker" then q.chase=true
    else q.fire=true end
    play(q,name,t)
end
AC6SipliRadio=R
