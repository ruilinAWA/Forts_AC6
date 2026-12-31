-- The clocks below are relative to a live event, never to a prerecorded
-- playthrough. A call can expire while waiting, but never while speaking.
local R={}
local clips,shared=AC6RadioClips,AC6SipliRadio
local min=math.min
local intro={
    {3.25,"btGhost"},{8.73,"btWest"},{12.47,"btEast"},{16.07,"btSnake"},
    {20.85,"btStart"},{33.22,"btID"}
}
local transition={{.10,"btAssault"},{5.67,"btSweep"}}
local function briefing(q,p,t,play,allowed,list)
    local cue=list[q.index]
    while cue and cue[1]<=t do
        if cue[1]>=q.earliest and allowed(cue[2],p) then
            if not play(q,cue[2],t) then return 0 end
        end
        q.index=q.index+1
        cue=list[q.index]
    end
    return cue and cue[1]-t or math.huge
end
local function operational(list,tag,zone)
    for _,o in ipairs(list) do
        if (not zone or zone==o.zone) and o.health>0 and not o.hold and not o.unmarked and
           (o.callsign==tag or o.model==tag) then return true end
    end
    return false
end

-- key, delay, clip, latest useful age, optional operation and live asset.
-- Success/failure takes priority over the approach to a gate. Do not tell
-- the pilot to go back to a completed or lost sector.
local front={
    {"warlockWin",.25,"btWestWin",16},
    {"quoxWin",.25,"btEastWin",16},
    {"quoxWin",4.82,"btEastReport",19},
    {"snakeWin",.25,"btSnakeWin",14},
    {"snakeWin",5.12,"btSnakeReport",20},
    {"snakeLost",.1,"btSnakeLost",20},
    {"warlockLost",.1,"btWestLost",20},
    {"quoxLost",.1,"btEastLost",20},
    {"snakeHurt",.2,"btSnakeHurt",25,3},
    {"westDeploy",.20,"btWestFirst",20,1},
    {"warlockStart",.2,"btWestFirst",20,1},
    {"warlockStart",5.1,"btWestTask",21,1},
    {"quoxStart",.25,"btEastTask",20,2},
    {"snakeApproach",.2,"btSnakeInbound",18,3,"snake"},
    {"snakeApproach",8.4,"btSnakeTask",26,3,"snake"},
    {"warlockGate",.5,"btWestGate",23,1},
    {"quoxGate",.5,"btEastGate",23,2},
    {"rotors",.4,"btRotors",35,2,"ah64"},
    {"interceptors",.5,"btEnemy",13,3},
    {"warlockMove",.35,"btWestMove",30,1},
    {"quoxMove",.35,"btEastMove",30,2},
    {"quoxFinal",.15,"btEastFinal",12,2},
    {"warlockNear",.25,"btWestNear",16,1},
    {"quoxNear",.25,"btEastNear",18,2},
    {"railHit",.5,"btRailReturn",18,1,"train"},
    {"rotorsLow",.2,"btFewRotors",20,2,"ah64"},
    {"warlockStart",10.4,"btRail",35,1,"train"},
    {"snakeFire",.3,"btSnakeFire",28,3},
    {"trainFire",1,"btRailFire",75,1,"train"},
    {"warlockGate",8,"btRailHold",38,1,"train"},
    {"quoxNear",3.4,"btOpenFire",18,2},
    {"westHit",.5,"btClosing",20,1},
    {"eastHit",1,"btMedic",22,2},
    {"interceptors",14,"btHuntESM",38,3,"snake"},
    {"thirdDown",.3,"btThreeDown",10},
    {"jetFuel",.3,"btFuelLeak",8},
    {"jetCanopy",.4,"btCanopy",8},
    {"warlockStart",24,"btNeedAir",52,1},
    {"warlockStart",34,"btSpacing",53,1},
    {"warlockStart",47,"btScatter",65,1},
    {"warlockNear",4.3,"btESMRed",40,1,"radar4"},
    {"warlockNear",10.3,"btSaker",31,1,"saker"},
    {"warlockGate",18,"btNoSupport",42,1,"radar4"},
    {"warlockMove",9,"btGroundFire",26,1},
    {"quoxStart",20,"btGrenade",41,2},
    {"quoxMove",12,"btCharge",44,2},
    {"quoxMove",32,"btLeft",54,2},
    {"snakeStart",15,"btFollow",35,3},
    {"firstWin",10,"btSupport",25},
    {"firstWin",30,"btHalf",65},
}
local second={
    {"strigon",.7,"btUnknown",14,nil,"su33"},
    {"strigon",5.5,"btStrigon",18,nil,"su33"},
    {"strigon",11.3,"btEmblem",23,nil,"su33"},
    {"strigon",17.7,"btWind",32,nil,"windhover"},
    {"capture",.1,"btCapture",16},
    {"weak",.1,"btWeak",16},
    {"weak",5,"btQuoxPush",21,nil,"quox"},
    {"weakened",.3,"btWeakened",18},
    {"weakened",11,"btStubborn",30},
    {"withdrawal",.5,"btPullOut",23},
    {"gunsReady",.2,"btGuns",28},
    {"strigon",28,"btHold",40},
    {"strigon",48,"btShock",67},
    {"weak",24,"btBullseye",40},
}
local priority={warlockWin=true,quoxWin=true,snakeWin=true,warlockLost=true,
    quoxLost=true,snakeLost=true,strigon=true,snakeHurt=true,rotors=true,
    capture=true,weak=true,weakened=true}
local function relevant(s,a,key,tag,id)
    if not a.sweepTick then
        if a.complete and not priority[key] then return false end
        if id then
            local zone=a.zones[id]
            if zone.cleared or zone.failed then return false end
            if zone.gate and (key=="warlockNear" or key=="quoxNear" or tag=="btWestFirst" or key=="westHit") then return false end
            if key=="snakeApproach" and a.zones[3].left==0 then return false end
            if key=="trainFire" and not zone.started then return false end
        end
    else
        if a.events.capture and (key=="weak" or key=="weakened" or key=="withdrawal") then return false end
        if a.events.weak and key=="weakened" then return false end
        if tag=="btWind" and not operational(s.targets,"su33") then return false end
    end
    return true
end
local foes={train=true,radar4=true,su33=true,ah64=true}
local function events(q,p,t,room,play,allowed,list)
    local s=p.weapons
    local a=s.sipli
    for i=1,#list do
        local row=list[i]
        local key,tag=row[1],row[3]
        local at=a.events[key]
        if at and not q.sent[tag] then
            local age=(s.tick-at)/120
            local due=row[2]-age
            if age>row[4] or t+due<q.earliest then q.sent[tag]=true
            elseif due>0 then room=min(room,due)
            elseif (priority[key] or t>=q.quietUntil) and relevant(s,a,key,tag,row[5]) then
                local m=row[6]
                if not allowed(tag,p) or m and not operational(foes[m] and s.targets or s.friends,m,row[5]) then
                    q.sent[tag]=true
                elseif priority[key] or room>clips[tag].length+.2 then
                    if play(q,tag,t) then q.sent[tag]=true end
                    return 0
                end
            end
        end
    end
    return room
end
function R.step(q,p,t,play,allowed)
    local s=p.weapons
    local a=s.sipli
    shared.watch(q,p)
    if q.name then return end
    q.sent=q.sent or {}
    -- A fast completion or a console jump supersedes unspoken orders.
    local room=math.huge
    if a.sweepTick then
        room=briefing(q,p,t,play,allowed,transition)
        if not a.strigonAt then room=min(room,12.5-t) end
    elseif not a.complete then
        room=briefing(q,p,t,play,allowed,intro)
        if t<25.5 then return end
    end
    if q.name then return end
    room=events(q,p,t,room,play,allowed,a.sweepTick and second or front)
    if room<=0 or q.name or t<q.quietUntil or a.complete and not a.sweepTick then return end
    shared.combat(q,p,t,room,play)
end

-- Allow the briefing centre to take over only after the final speaker.
-- If the player has intercepted both aces there is no Strigon reply.
function R.home(s)
    local a=s.sipli
    local list={{6.7,"btVictory"}}
    if operational(s.friends,"saker") then list[#list+1]={11.26,"btThanks"} end
    if a.strigonAt and operational(s.targets,"su33") then list[#list+1]={17.32,"btRetreat"} end
    local last=list[#list]
    return list,math.ceil((last[1]+clips[last[2]].length+1)*120)
end
-- Reuse the same threat and weapons sensors as the previous mission.
-- The dispatcher still owns the shared eight-second Garuda 1 cooldown.
local kill={f14="btAir",f18="btAir",mir="btAir",f4e="btAir",f16="btAir",su33="btAir",sam="btSAM",aaa="btAA",
    tank="btVehicle",vehicle="btVehicle",ifv="btVehicle",apc="btVehicle",howitzer="btVehicle",
    launcher="btVehicle",train="btVehicle",watch="btFacility",water="btFacility",gate="btFacility",
    bridge="btFacility",radar4="btFacility",radome="btFacility",tunnel="btFacility",flak="btAA",barracks="btFacility",armory="btFacility",container="btFacility",
    antenna="btFacility",tent="btFacility"}
local alternate={spLock="btLock",spFox="btFox",spESM="btESM",spMiss="btMiss",
    spLost="btLostLock",spEvade="btShaken",spHit="btTargetHit",vfox="btFoxThree"}
function R.tactical(name,s,alive,ready)
    if alive then
        if name=="spSix" then return "btTail" end
        if name=="spLocked" or name=="spRadar" then return s.groundLock and "btGroundLock" or "btTracked" end
        if name=="spEvadeOne" and s.groundLock then return "btEvade" end
    end
    if name=="spEvadeOne" then return "btIncoming" end
    if name=="spAllyFox" then
        if s.wingFired and alive then return "btWing" end
        return (s.allyLaunch or 0)%2==0 and "btPairFox" or "btAllyFox"
    end
    if name=="spMiss" and (s.allyMissed or 0)%2==0 then return "btNearMiss" end
    if name=="spLock" and s.selected and s.selected.kind=="ground" then return "btRadarLock" end
    if ready and not name and s.evadedAt and s.tick-s.evadedAt<115 then return "btEvasion" end
    if name=="spArmour" or name=="spDown" or name=="spGround" or name=="spFacility" then
        return kill[s.feed[1].model] or "btGround"
    end
    if ready and not name and s.lastLaunch and s.lastRack==2 and s.tick-s.lastLaunch<115 then
        local code=s.racks[2].code
        if code=="FAEB" then return "btFAEB" end
        if code=="RCL" then return s.sipli.sweepTick and "btRocketsShort" or "btRockets" end
    end
    return alternate[name] or name
end
AC6FortressRadio=R
