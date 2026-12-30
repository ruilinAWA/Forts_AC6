-- Forts delivers SendScriptEvent in simulation order, including the sender.
-- Only Update and the replicated input callback advance the room. Screen
-- size, free look, audio and real time stay on the presentation side.
local N={}
local D,W,B=AC6Draw,AC6Weapons,AC6Bay
local max,min,floor=math.max,math.min,math.floor
local clients=32
local controls={"w","s","a","d","q","e","up","down","shift","ctrl","mouseleft"}
local pose={"x","y","z","fx","fy","fz","rx","ry","rz","ux","uy","uz"}
local root=path:gsub("\\","/"):match("([^/]+)/*$")
local scriptName="mods/"..root.."/script.lua"
local localId,serial,lastMask,lastSend,weapon,radar,lastSight
local views,sounds,seen,screenCam,drawFrame,blend,requested
local lead=D.texture("hud_r_lead")
local wing=D.texture("hud_r_wing")
local team=Colour(97,208,255,255)
local gold=Colour(255,224,117,255)
local digits={}
for i=0,9 do digits[i]=D.texture("hud_r_digit"..i) end
local function valid(n,lo,hi)
    return type(n)=="number" and n>=lo and n<=hi and floor(n)==n
end

local function copyPose(to,from)
    for _,k in ipairs(pose) do to[k]=from[k] end
end

-- Contacts carry private seeker state. The physical bodies move only once.
local function refresh(list,bodies,owner)
    for i,b in ipairs(bodies) do
        local v=list[i]
        if not v then
            v={}
            for k,value in pairs(b) do v[k]=value end
            list[i]=v
        end
        v.x,v.y,v.z,v.vx,v.vy,v.vz=b.x,b.y,b.z,b.vx,b.vy,b.vz
        if b.role=="windhover" then copyPose(v,b) end
        if v.kind~=b.kind then
            v.since,v.secondary,v.locked=nil,false,false
            if owner then owner.scan=0 end
        end
        v.kind,v.model=b.kind,b.model
        v.health,v.unmarked,v.turn=b.health,b.unmarked,b.turn
    end
end
local function sync(p,room)
    local s,b=p.weapons,room.world
    s.remaining,s.objectives,s.wave=b.remaining,b.objectives,b.wave
    s.awaitingRetreat=b.awaitingRetreat
    s.charge=b.charge
    s.finale=b.finale
    p.remainingTicks=AC6Finale.clock(b,max(0,216000-b.tick))
    p.score=room.score
    if #s.targets~=#b.targets then s.scan=0 end
    refresh(s.targets,b.targets,s)
    refresh(s.friends,b.friends)
end

local function spawn(room,id,prior)
    local p={client=id,keys={},before={},serial=prior and prior.serial or 0,
        heard=room.frame,sortie=prior and prior.sortie+1 or 1}
    B.reset(p)
    -- Client zero is the lobby host. Other humans, even on different
    -- native sides or sharing a fort, occupy staggered V-formation slots.
    local row=floor((id+1)/2)
    local lateral=(id%2==1 and -1 or 1)*row*66
    p.x=p.x+lateral*p.rx-row*95*p.fx
    p.z=p.z+lateral*p.rz-row*95*p.fz
    p.y=p.y+row*7
    copyPose(p.before,p)
    W.reset(p,room)
    if prior then
        p.rejoin=room.world.tick+480
        if prior.weapons.replay then
            p.weapons.replay=prior.weapons.replay
            -- Do not draw a straight flight across the map after a crash.
            AC6Finale.positionSample(p,true)
        end
        p.impact=prior.impact
        p.weapons.mode=prior.weapons.mode
        p.heard=prior.heard
    end
    sync(p,room)
    room.pilots[id]=p
    return p
end

-- Health changes and wave progression have exactly one owner. Copy only
-- the consequences into each pilot's seeker and colour the personal feed.
function N.damage(room,shooter,id,amount,leader,kind)
    local b=room.world
    local body=b.targets[id]
    if not body or body.health<=0 or amount<=0 then return false end
    local dead=amount>=body.health
    for i=0,clients-1 do
        local p=room.pilots[i]
        if p then
            W.damage(p,p.weapons.targets[id],amount,p==shooter and "player" or "ally",true,kind)
        end
    end
    body.health=max(0,body.health-amount)
    if not dead then return false end
    room.score=room.score+200
    AC6Finale.kill(b,body,not shooter,kind,200,shooter and shooter.client)
    AC6Orders.credit(b,body,not shooter)
    if body.required then
        b.remaining=b.remaining-1
        if b.remaining==0 and not AC6Mission.nextWave(shooter or leader,b) then b.awaitingRetreat=true end
    end
    for i=0,clients-1 do
        local p=room.pilots[i]
        if p then sync(p,room) end
    end
    -- Capture the local flight state of each participant once. The team
    -- clock, score and targets always remain owned by the live room.
    if not room.checkpoint and AC6Sortie.final(b) then
        room.checkpoint={}
        for i=0,clients-1 do
            local p=room.pilots[i]
            if p then
                local saved={gun=p.weapons.gunAmmo,ammo1=p.weapons.racks[1].ammo,ammo2=p.weapons.racks[2].ammo}
                for k,v in pairs(p) do
                    if type(v)=="number" and k~="serial" and k~="heard" and k~="score" and k~="sortie" and k~="remainingTicks" and k~="rejoin" then saved[k]=v end
                end
                room.checkpoint[i]=saved
            end
        end
    end
    return true
end
function N.canRestore()
    local room=data.ac6Flight
    return room.checkpoint and room.checkpoint[localId]
end

function N.start(fresh)
    N.active=false
    local multi=(GetGameMode and GetGameMode()=="Multiplayer") or Multiplayer==true
    if not multi or not (GetLocalClientIndex and SendScriptEvent) then return end
    data=data or {}
    if fresh or not data.ac6Flight then
        local origin={}
        B.reset(origin)
        W.createWorld(origin)
        data.ac6Flight={world=origin.weapons,pilots={},frame=-1,score=0,phase=0}
    end
    localId=GetLocalClientIndex()
    local me=data.ac6Flight.pilots[localId]
    serial,lastMask,lastSend=me and me.serial or 0,-1,-1
    lastSight=0
    weapon,radar=me and me.weapons.mode or 1,1
    views,sounds,seen,screenCam,drawFrame,blend,requested={},{},{},nil,-1,0,nil
    N.active=true
end
function N.stop()
    N.active=false
    views,sounds,seen,screenCam=nil,nil,nil,nil
end

local function depart(room,id)
    room.pilots[id]=nil
    local f=room.world.finale
    if f and (f.phase=="egress" or f.phase=="clear" or f.phase=="timeout") and not next(room.pilots) then
        local origin={}
        B.reset(origin)
        W.createWorld(origin)
        room.world,room.score,room.checkpoint=origin.weapons,0,nil
    end
end

-- Bounded integer payloads. No coordinates, damage or score are accepted.
function AC6FlightInput(id,seq,mask,mode,launch,tap,target,operation,sight)
    -- Late designations from the crossing frame must not discard flight input.
    if N.active and data.ac6Flight.world.finale and data.ac6Flight.world.finale.phase=="egress" then
        target,operation,sight=0,0,0
    end
    if sight==nil then sight=0 end
    if operation==nil then operation=0 end
    if not N.active or not valid(id,0,clients-1) or not valid(seq,1,2147483647)
        or not valid(operation,0,2) or not valid(sight,0,255)
        or not valid(mask,0,2052) or not valid(mode,1,2) or not valid(launch,0,2)
        or not valid(tap,0,1) or not valid(target,0,#data.ac6Flight.world.targets) then return end
    local room=data.ac6Flight
    local p=room.pilots[id]
    if p and seq<=p.serial then return end
    if mask==2051 then depart(room,id) return end
    if mask==2052 then
        if p and p==AC6Finale.lead(room) then
            p.serial,p.heard=seq,room.frame
            AC6Finale.afterFilm(room.world)
        end
        return
    end
    if not p then p=spawn(room,id) end
    p.serial,p.heard=seq,room.frame
    if p.rejoin and room.world.tick<p.rejoin then return end
    if mask==2048 then p.inMenu=true p.keys={} return end
    if mask==2049 or mask==2050 then
        local point=room.checkpoint and room.checkpoint[id]
        if mask==2050 and not point then return end
        local old=p
        p=spawn(room,id)
        p.sortie,p.serial=old.sortie+1,seq
        p.weapons.mode=mode
        if mask==2050 then
            for k,v in pairs(point) do
                if k~="gun" and k~="ammo1" and k~="ammo2" then p[k]=v end
            end
            p.weapons.gunAmmo=point.gun
            p.weapons.racks[1].ammo,p.weapons.racks[2].ammo=point.ammo1,point.ammo2
            W.syncMounts(p.weapons)
            copyPose(p.before,p)
        end
        return
    end
    p.inMenu=nil
    p.weapons.sightMask=sight
    local k=p.keys
    for _,key in ipairs(controls) do
        local down=mask%2==1
        if (key=="up" or key=="down") and down~=(k[key]==true) then
            AC6Orders.input(p,k,key,down,room)
        end
        k[key]=down
        mask=floor(mask/2)
    end
    if operation~=0 then AC6Orders.input(p,k,operation==1 and "left" or "right",true,room) end
    if p.weapons.mode~=mode then W.press(p,k,tostring(mode)) end
    if target>0 then p.weapons.designate=target p.weapons.scan=0 end
    if launch~=0 then k.launch=launch end
    if tap==1 then k.tap=true end
end

-- Newer Forts versions report departures. The heartbeat timeout also
-- works on older builds and releases stuck controls before removing a plane.
function OnClientLeft(id)
    if N.active and valid(id,0,clients-1) then depart(data.ac6Flight,id) end
end
function OnClientChangedTeam(id,from,to)
    if type(to)=="number" and to<=0 then OnClientLeft(id) end
end
local function step(room)
    local b=room.world
    if AC6Finale.frozen(b) then
        if b.finale.phase=="film" then
            b.finale.time=b.finale.time+1
            if b.finale.time>=AC6Finale.filmTicks then AC6Finale.afterFilm(b) end
        end
        return
    end
    b.tick=b.tick+1
    W.advanceMission(b,B,nil,room)
    -- Fixed iteration order also resolves simultaneous lethal hits.
    for i=0,clients-1 do
        local p=room.pilots[i]
        if p then
            local x,y,z,fx,fz=p.x,p.y,p.z,p.fx,p.fz
            if p.inMenu or (p.rejoin and b.tick<p.rejoin) then
                sync(p,room)
                p.weapons.tick=b.tick
            elseif p.damage>=100 or B.step(p,p.keys,1/120) then
                p.impact=AC6Crash.event(x,y,z,fx,fz,p.damage>=100)
                spawn(room,i,p)
            else
                sync(p,room)
                if b.tick==b.revealTick then p.weapons.scan=0 end
                W.step(p,p.keys,B,room)
            end
        end
    end
    AC6Finale.step(b,AC6Finale.lead(room),room)
    if b.finale then
        for i=0,clients-1 do
            local p=room.pilots[i]
            if p then
                p.weapons.finale=b.finale
                -- Finale.step runs after the regular contact refresh.
                if b.finale.phase=="nimbus" and b.finale.strigonAt==b.finale.time then
                    refresh(p.weapons.targets,b.targets)
                    p.weapons.scan=0
                end
                p.remainingTicks=AC6Finale.clock(b,p.remainingTicks)
            end
        end
    end
end
function N.update(frame)
    if not N.active or type(frame)~="number" or frame<0 then return end
    local room=data.ac6Flight
    if frame<=room.frame then return end
    room.frame=frame
    for i=0,clients-1 do
        local p=room.pilots[i]
        if p then
            copyPose(p.before,p)
            local age=frame-p.heard
            if age>125 then depart(room,i)
            elseif age>=50 then p.keys={} end
        end
    end
    -- 25 Forts frames/s -> 120 flight ticks/s without a local clock.
    room.phase=room.phase+120
    while room.phase>=25 do
        room.phase=room.phase-25
        step(room)
    end
end

-- Resolve X in the sender's view, then send a target ID, never screen pixels.
local function pick()
    local p=data.ac6Flight.pilots[localId]
    local c=screenCam
    if not p or not c then return 0 end
    local s=p.weapons
    local current=requested or (s.selected and s.selected.id)
    local best,dist,fallback,nearest
    for _,o in ipairs(s.targets) do
        if o.visible and o.health>0 and o.id~=current and W.eligible(o,s.mode) then
            local x,y,z=o.x-c.x,o.y-c.y,o.z-c.z
            local d=x*c.fx+y*c.fy+z*c.fz
            if d>1 then
                local u=D.focal*(x*c.rx+y*c.ry+z*c.rz)/d
                local v=D.cy-D.h*.5-D.focal*(x*c.ux+y*c.uy+z*c.uz)/d
                if math.abs(u)<=D.w*.5 and math.abs(v)<=D.h*.5 then
                    local r=u*u+v*v
                    if not nearest or r<nearest then fallback,nearest=o.id,r end
                    if not seen[o.id] and (not dist or r<dist) then best,dist=o.id,r end
                end
            end
        end
    end
    if not best then best=fallback seen={} end
    if best then
        if current then seen[current]=true end
        seen[best]=true
        requested=best
    end
    return best or 0
end
local function held(keys)
    local mask=0
    for i,key in ipairs(controls) do
        if keys[key] then mask=mask+2^(i-1) end
    end
    if not keys.shift and (keys.leftshift or keys.rightshift or keys.lshift or keys.rshift) then mask=mask+256 end
    if not keys.ctrl and (keys.control or keys.leftcontrol or keys.rightcontrol or keys.lctrl or keys.rctrl) then mask=mask+512 end
    return mask
end
local menuMasks={pause=2048,restart=2049,checkpoint=2050,exit=2051,skip=2052}
function N.send(keys,pressed)
    if not N.active then return end
    if lastSend<0 or not valid(localId,0,clients-1) then localId=GetLocalClientIndex() end
    if not valid(localId,0,clients-1) then return end
    if GetLocalTeamId then
        local teamId=GetLocalTeamId()
        if not teamId or teamId<=0 or teamId==TEAM_OBS then return end
    end
    local room=data.ac6Flight
    local p=room.pilots[localId]
    local mask=menuMasks[pressed] or held(keys)
    if pressed=="r" then radar=radar%3+1 return end
    local change=pressed=="tab" or pressed=="1" or pressed=="2"
    if change then
        local mode=pressed=="tab" and 3-weapon or tonumber(pressed)
        if mode~=weapon then weapon=mode AC6Music.switchWeapon(mode) end
    end
    local launch=(pressed=="mouseright" or pressed=="space") and weapon or 0
    local tap=pressed=="mouseleft" and 1 or 0
    local target=pressed=="x" and pick() or 0
    local operation=pressed=="left" and 1 or pressed=="right" and 2 or 0
    local sight=p and mask<2048 and W.sightMask(p.weapons,screenCam) or 0
    if sight==lastSight and mask<=2048 and not change and operation==0 and launch==0 and tap==0 and target==0 and mask==lastMask
        and room.frame-lastSend<15 then return end
    serial=max(serial,p and p.serial or 0)+1
    local args=string.format("%d,%d,%d,%d,%d,%d,%d,%d,%d",localId,serial,mask,weapon,launch,tap,target,operation,sight)
    local ok,result=pcall(SendScriptEvent,"AC6FlightInput",args,scriptName,true)
    if ok and result~=false then lastMask,lastSend,lastSight=mask,room.frame,sight
    elseif lastSend<0 then Log("[AC6] Failed to send flight input") lastSend=room.frame end
end
function N.camera(cam) screenCam=cam end
local fadedGold=Colour(255,224,117,128)
local fadedTeam=Colour(97,208,255,128)
function N.label(id,x,y,k,faded)
    local color=id==0 and gold or team
    if faded then color=id==0 and fadedGold or fadedTeam end
    local w=(id==0 and 75 or 68)*k
    D.sprite(id==0 and lead or wing,floor(x-w*.5-14*k),floor(y-12*k),floor(w),floor(24*k),-70,color)
    for n=0,1 do
        D.sprite(digits[floor((id+1)/10^n)%10],floor(x+w*.5-(n+1)*13*k+16*k),floor(y-11*k),
            floor(13*k),floor(23*k),-70,color)
    end
end

-- Interpolate only display copies. Local HUD bookkeeping cannot change
-- synchronized controls, lock choices or flight trajectories.
function N.view(dt,factor)
    local room=data.ac6Flight
    local me=room.pilots[localId]
    if not me then return end
    if drawFrame~=room.frame then blend=0 drawFrame=room.frame end
    local t=type(factor)=='number' and max(0,min(1,factor)) or blend
    blend=min(1,blend+dt*25)
    for i=0,clients-1 do
        local p=room.pilots[i]
        if p then
            local v=views[i] or {weapons={},squad={}}
            views[i]=v
            for key,value in pairs(p) do if key~="weapons" then v[key]=value end end
            for _,key in ipairs(pose) do v[key]=p.before[key]+(p[key]-p.before[key])*t end
            v.vx,v.vz=v.fx,v.fz
            v.rejoin,v.incoming=p.rejoin,p.incoming
            if i==localId then
                local s=v.weapons
                for key in pairs(s) do s[key]=nil end
                for key,value in pairs(p.weapons) do s[key]=value end
                s.radar=radar
                s.enemyMissiles=room.world.enemyMissiles
                s.airMissiles=room.world.airMissiles
                s.aaFire=room.world.aaFire
                s.sharedEffects=room.world.effects
                s.support,s.signal=room.world.support,room.world.signal
                if s.selected and s.selected.id==requested then requested=nil end
                for slot,at in pairs(s.launches) do
                    if sounds[slot]~=at then
                        if s.tick-at<24 then AC6Music.launch(slot<=2 and 1 or 2,slot<=2 and slot or slot-2) end
                        sounds[slot]=at
                    end
                end
            else v.weapons=p.weapons end
        end
    end
    local v=views[localId]
    local n=0
    for i=0,clients-1 do
        if room.pilots[i] and not room.pilots[i].inMenu and i~=localId and (not views[i].rejoin or room.world.tick>=views[i].rejoin) then
            local o=views[i]
            local x,y,z=o.x-v.x,o.y-v.y,o.z-v.z
            o.visible=x*x+y*y+z*z<20000^2 and B.shot(v.x,v.y,v.z,x,y,z)>=1
            n=n+1 v.squad[n]=o
        end
    end
    for i=#v.squad,n+1,-1 do v.squad[i]=nil end
    return v
end
AC6Coop=N
