-- Direction pad. A tap is committed on release; a hold is committed once,
-- on the mission clock. Dropping the key table (e.g. pause) cancels a press.
local O={hold=72,duration=20*120,coverDuration=30*120,sectors={"west","north","east","bay"}}
-- A segment is one call. Use hundredths to avoid losing a call when
-- several fractional awards add up to exactly one full segment.
local weights={b52=40,ac130=40,c17=40}
function O.credit(s,victim,ally)
    local amount=weights[victim.model] or 20
    if ally then amount=amount/4 end
    s.charge=math.min(500,math.floor(s.charge*100+.5)+amount)/100
end
function O.matches(o,op)
    if o.zone then return not op or op==0 or op==o.zone end
    return not op or op==0 or o.role=="wing" or (o.sector or o.area)==O.sectors[op]
end

-- Operation selection filters seekers on the two multi-operation maps.
-- Unassigned contacts (notably Garuda 2) remain in the pilot's flight.
function O.inScope(s,o)
    return not s.sipli or not o.zone or s.operation==0 or o.zone==s.operation
end

local function issue(p,k,room,group)
    local s=p.weapons
    local world=room and room.world or s
    if #world.targets==0 or (world.finale and world.finale.phase=='egress') then return end
    local mode=k.pad=="up" and "attack" or "cover"
    local order={mode=mode,owner=p.client,operation=s.operation or 0,started=world.tick,
        target=s.selected and s.selected.id}
    if group then
        local available=false
        for _,o in ipairs(world.friends) do
            if not o.hold and o.kind=="air" and o.role and o.health>0 then available=true break end
        end
        if world.charge<1 or not available then
            s.deniedUntil=s.tick+150
            return
        end
        world.charge=(math.floor(world.charge*100+.5)-100)/100
        s.deniedUntil=nil
        order.expires=world.tick+(mode=="attack" and O.duration or O.coverDuration)
        if mode=="attack" then AC6CombatAI.attackPlan(world,p,order) end
        world.support,world.signal=order,nil
        if room then
            for _,peer in pairs(room.pilots) do peer.weapons.charge=world.charge end
        end
    elseif room then
        -- A human wingman receives a request, never a forced control input.
        order.expires=world.tick+360
        world.signal=order
    elseif s.wingman then
        if world.support then world.support.wingOverride=true end
        s.wing=mode
        s.wingOrder=order
    end
end

function O.input(p,k,key,down,room)
    local s=p.weapons
    if key=="left" or key=="right" then
        if down and #s.targets>0 and not (s.sipli and (s.sipli.sweepTick or s.sipli.regroup)) then
            local delta=key=="left" and -1 or 1
            local count=s.sipli and 4 or #O.sectors+1
            -- ALL (0) is always available, even if all three IDs have cleared.
            repeat
                s.operation=((s.operation or 0)+delta)%count
            until not s.sipli or s.operation==0 or (not s.sipli.zones[s.operation].cleared and not s.sipli.zones[s.operation].failed)
            if s.sipli then AC6Weapons.filterOperation(s) end
        end
    elseif key=="up" or key=="down" then
        if down then
            k.pad,k.pressedAt=key,s.tick
        elseif k.pad==key then
            issue(p,k,room,false)
            k.pad,k.pressedAt=nil,nil
        end
    end
end
function O.step(p,k,room)
    if k.pad and p.weapons.tick-k.pressedAt>=O.hold then
        issue(p,k,room,true)
        k.pad,k.pressedAt=nil,nil
    end
end
AC6Orders=O
