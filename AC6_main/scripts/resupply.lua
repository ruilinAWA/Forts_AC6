-- South return line on the inland battlefields. The approach has its own pilot and clock:
-- the campaign world (including its references and checkpoint) stays put.
local B={}
local F,W,A,C=AC6Flight,AC6Weapons,AC6Airfield,AC6Camera
local min,max,abs=math.min,math.max,math.abs
local dt,limit=1/120,180*120
local wheels=5*F.metresPerFoot
local startZ,aim=A.threshold-3300,A.threshold+180
local slope=(2624*F.metresPerFoot-wheels)/(aim-startZ)
local function clamp(v,d) return min(d,max(-d,v)) end
local function wingman(s)
    local o=s.wingman and s.friends[s.wingman]
    if o and o.health>0 then return o end
end

local function battlefield(p)
    return p.mission==4 and AC6Bartolomeo or AC6Sipli
end
function B.returnLine(p)
    if p.mission==4 then return AC6Bartolomeo.returnLine(p.weapons) end
    return AC6Sipli.returnZ
end
function B.stepLine(p,z,mode)
    if (p.mission~=3 and p.mission~=4) or p.weapons.finale or p.weapons.network or p.service then return false end
    local line=B.returnLine(p)
    local distance=p.z-line
    if distance>3250 then
        p.returnAt=nil
    elseif not p.returnAt and distance>0 and distance<3000 and p.fz<-.15 then
        p.returnAt=p.weapons.tick
    end
    if z<=line or distance>0 then return false end
    B.enter(p,mode)
    return true
end

local function phase(b,id)
    b.phase,b.frames,b.hint,b.hintAt,b.repaint=id,0,nil,nil,true
    b.impact=nil
    b.phaseAt=b.pilot.weapons.tick
    C.reset()
end
local function place(a,z)
    F.reset(a)
    a.altScale,a.gear=F.feetPerMetre,1
    a.x,a.z,a.y,a.speed,a.remainingTicks=0,z,wheels,0,limit
end
local function request(b)
    local a=b.pilot
    place(a,startZ)
    a.approach,a.gear,a.speed=true,0,265
    a.y=F.worldY(2624,a)
    local pitch=-math.atan(slope)
    a.fy,a.fz=math.sin(pitch),math.cos(pitch)
    a.uy,a.uz=a.fz,-a.fy
    a.z=startZ-a.fz*a.speed*F.speedScale*4
    a.y=wheels+(aim-a.z)*slope
    b.mile,b.aligned=nil,nil
    phase(b,"request")
end
local function newPilot(s)
    local a={mission=s.mission or 3,practice=true,atBase=true}
    F.reset(a)
    W.reset(a)
    W.configureDifficulty(a,s.level or 2)
    W.equip(a.weapons,s.slot,s.plane)
    a.gear=0
    return a
end
local function copyStores(a,s)
    a.weapons.gunAmmo=s.gunAmmo
    for i,r in ipairs(s.racks) do
        local t=a.weapons.racks[i]
        t.ammo,t.next=r.ammo,r.next
        for j=1,#r do t[j]=r[j] end
    end
    W.syncMounts(a.weapons)
end

-- Staging belongs to the renderer, never to a checkpoint. Crossing is
-- still legal when the pilot turns sharply or skips the entire lead-in.
local staging
function B.requestCamera(t)
    return .97-.165*t,.13-.044*t,16
end
function B.prepare(p)
    local s=p.weapons
    local d=p.z-B.returnLine(p)
    if d>8500 or s.finale then staging=nil return end
    if d<=0 or d>8000 or p.fz>=0 then return end
    if not staging or staging.mission~=s.mission or staging.plane~=s.plane or staging.slot~=s.slot or staging.level~=s.level then
        local yaw,pitch,distance=B.requestCamera(0)
        staging={mission=s.mission,plane=s.plane,slot=s.slot,level=s.level,pilot=newPilot(s),
            cam={mix=1,sa=math.sin(yaw),ca=math.cos(yaw),sb=math.sin(pitch),
                 cb=math.cos(pitch),filmRange=distance}}
    end
    if not staging.job or staging.mounts~=s.mountMask then
        copyStores(staging.pilot,s)
        staging.job,staging.mounts={},s.mountMask
    end
    AC6Draw.prepareField(staging.job,staging.pilot,staging.cam,B.fieldArt)
end
function B.enter(p,mode)
    local s=p.weapons
    local a=staging and staging.mission==s.mission and staging.plane==s.plane and staging.slot==s.slot and staging.level==s.level and staging.pilot or newPilot(s)
    local job=staging and staging.pilot==a and staging.job
    staging=nil
    a.damage,a.score=p.damage,p.score
    copyStores(a,s)
    local b={pilot=a,mode=mode,elapsed=0,credit=0,shotStart=job and not job.pieces and job.start or nil,
        slot=s.slot,wingPlane=AC6Menu.wingPlane or 1,wingSlot=AC6Menu.wingSlot or 1,
        hasWing=wingman(s)~=nil,row=1,firstPaint=true}
    p.service=b
    AC6Music.pauseField(true)
    AC6Music.weaponState(nil)
    b.hold=AC6Radio.enterField(s)
    request(b)
end

local function options(b)
    local pilot=b.row==2
    local index=pilot and (b.pilot.weapons.plane or 1) or b.wingPlane
    local slot=pilot and b.slot or b.wingSlot
    b.options,b.pick={},1
    for n,w in ipairs(AC6HangarCatalog[index].weapons) do
        if AC6Hangar.owned(index,n) or n==slot then
            local ammo=w.ammo
            if F.types[index] then
                ammo=W.stockRack(2,b.pilot.weapons.level,n,index).ammo
            end
            b.options[#b.options+1]={slot=n,code=w.code,ammo=ammo}
            if n==slot then b.pick=#b.options end
        end
    end
end
local function park(b)
    local a=b.pilot
    place(a,0)
    a.approach,a.runway=nil,true
    b.options,b.row=nil,1
    W.service(a,b.slot)
    phase(b,"service")
end
local function depart(b)
    local a=b.pilot
    place(a,0)
    a.approach,a.runway=nil,true
    phase(b,"departure")
end
local function returnToBattle(p,b)
    local s=p.weapons
    local x,easy=p.x,p.easyFlight
    F.reset(p)
    p.x,p.z=clamp(x,battlefield(p).bounds.east-600),B.returnLine(p)+1800
    p.altScale,p.easyFlight,p.speed=F.feetPerMetre,easy,322
    p.y=max(F.worldY(8202,p),battlefield(p).surface(p.x,p.z)+500)
    W.service(p,b.slot)
    if s.sipli then s.sipli.rejoined=true end
    -- Drop projectiles which were following the departed flight. Other
    -- units' engagements, health and the mission clock were never advanced.
    local function breakLock(list)
        if not list then return end
        for i=#list,1,-1 do
            local a=list[i]
            if a.player or (not a.ally and a.target==s.wingman and s.wingman) then table.remove(list,i) end
        end
    end
    breakLock(s.aaFire)
    breakLock(s.airMissiles)
    breakLock(s.sipli and s.sipli.shells)
    s.enemyMissiles={}
    AC6Menu.slot,AC6Sortie.slot=b.slot,b.slot
    local o=wingman(s)
    if o then
        AC6Menu.wingSlot,AC6Sortie.wingSlot=b.wingSlot,b.wingSlot
        o.specialAmmo=nil
        AC6Menu.configureWing(s)
        AC6CombatAI.formUp(p,o)
        o.engage,o.issued,o.directive,o.breakUntil=nil,nil,nil,nil
        s.wingOrder,s.wing=nil,"cover"
    end
    p.service,p.returnAt=nil,nil
    AC6Radio.leaveField()
    AC6Music.pauseField(false)
    C.reset()
end

local function selectRow(b,name)
    local up=name=="up" or name=="w" or name=="left" or name=="a"
    local down=name=="down" or name=="s" or name=="right" or name=="d"
    local back=name=="mouseright" or name=="backspace"
    local confirm=name=="mouseleft" or name=="enter" or name=="space"
    local n=b.hasWing and 3 or 2
    if up or down then
        local delta=up and -1 or 1
        if b.options then b.pick=(b.pick-1+delta)%#b.options+1
        else b.row=(b.row-1+delta)%n+1 end
    elseif back then
        if b.options then b.options=nil else b.row=1 end
    elseif confirm then
        if b.options then
            local slot=b.options[b.pick].slot
            if b.row==2 then
                b.slot=slot
                W.service(b.pilot,slot)
            else b.wingSlot=slot end
            b.options=nil
        elseif b.row==1 then depart(b)
        else options(b) end
    else return end
    AC6Music.menu(back and "back" or confirm and "confirm" or "select")
    b.repaint=true
end

function B.key(p,name)
    local b=p.service
    if b.phase=="service" then
        if name=="mouseleft" then B.hover(b,true) end
        selectRow(b,name)
        return true
    end
    if name~="space" then return false end
    b.hold=0
    AC6Radio.leaveField()
    if b.phase=="failed" then
        if b.takeoffFailure then depart(b) else request(b) end
    elseif b.phase=="takeoff" or b.phase=="departure" or b.phase=="climb" then
        b.done=true
    else park(b) end
    return true
end

local function failed(b,impact)
    b.takeoffFailure=b.phase=="takeoff"
    phase(b,"failed")
    if impact then
        local a=b.pilot
        b.impact={x=a.x,y=max(1,a.y),z=a.z,bearing=math.atan2(a.fx,a.fz),kind="land",plane=a.weapons.plane}
    end
end
function B.deviation(a)
    return a.y-wheels-max(0,aim-a.z)*slope
end
-- Show where the current nose and angular velocity are taking the plane.
-- Lead the aircraft by two seconds, shortening the look-ahead at the
-- touchdown mark. These offsets never feed back into the flight model.
function B.director(a)
    local dx,dy=a.x,B.deviation(a)
    if not a.runway then
        local lead=min(300,a.speed*F.speedScale*2)
        -- Keep the needle's initial response per pedal deflection even
        -- on aircraft with less rudder authority. No steering assistance.
        local yaw=.57*a.yaw/F.aircraft(a).yawRate
        local fx=a.fx+.16*(a.rx*yaw+a.ux*a.pitch)
        local fy=a.fy+.16*(a.ry*yaw+a.uy*a.pitch)
        local fz=a.fz+.16*(a.rz*yaw+a.uz*a.pitch)
        dx=dx+fx*lead
        local glide=min(lead,max(0,aim-a.z)/max(.1,fz))
        -- Blend to a level reference over the last 80 m. Keep the pitch
        -- cue moving through the flare even past the planned touchdown.
        dy=dy+fy*max(glide,min(lead,80))+slope*fz*glide
    end
    return -clamp(dx*2.8,180),clamp(dy*1.9,175)
end
local function guide(b,a)
    if b.frames<240 or b.hintAt and b.frames-b.hintAt<600 then return end
    local err=B.deviation(a)
    if a.speed>245 and a.z>startZ+700 then b.hint="fast"
    elseif a.speed<166 then b.hint="slow"
    elseif a.x>48 then b.hint="left"
    elseif a.x< -48 then b.hint="right"
    elseif err>75 then b.hint="high"
    elseif err< -75 then b.hint="low"
    elseif not b.mile and a.z>=aim-1609 and a.z<aim-1150 then b.mile,b.hint=true,"mile"
    elseif not b.aligned and a.z>=aim-900 and a.z<aim-350 and abs(err)<35 and abs(a.x)<15 then
        b.aligned,b.hint=true,"aligned"
    else return end
    b.hintAt=b.frames
end
local function flying(b,a,k)
    local landing=b.phase=="approach"
    a.remainingTicks=a.remainingTicks-1
    if a.remainingTicks<=0 then failed(b) return end
    if a.runway then
        F.runway(a,k,dt)
        if abs(a.x)>A.width/2 or a.z>A.finish or a.z<A.threshold then failed(b) return end
        if landing and a.speed<=0 then
            phase(b,"landed")
        elseif a.speed>=F.spec.takeoff and k.s and not k.w and a.fy>0 then
            a.runway,a.rotation=nil,0
        end
        return
    end
    local x,y,z=a.x,a.y,a.z
    F.step(a,k,dt)
    local impact=A.hit(x,y,z,a.x-x,a.y-y,a.z-z,1,1,true)<1
    if impact or abs(a.x)>12000 or abs(a.z)>16000 then
        failed(b,impact)
        return
    end
    if landing then
        if a.y<=wheels then
            -- The wheels must meet the paved strip first. Crossing the
            -- line at 200 ft, or clipping a wing, does not count as landing.
            if abs(a.x)>A.width*.5-1.5 or a.z<A.threshold or a.z>A.finish
                or a.uy<.94 or abs(a.ry)>.24 or a.fz<.92 or a.speed>240
                or (a.trackY or a.fy)*a.speed*F.speedScale< -16 then
                failed(b,true)
                return
            end
            a.y,a.runway=wheels,true
            a.trackX,a.trackY,a.trackZ=nil,nil,nil
        elseif a.y<abs(a.ry)*4.9 then failed(b,true)
        elseif a.z>A.finish+550 then failed(b)
        else guide(b,a) end
    elseif a.y<wheels-.05 or a.y<abs(a.ry)*4.9 then
        failed(b,true)
    elseif F.altitude(a.y,a)>=1300 then
        phase(b,"climb")
    end
end
function B.step(b,k)
    local a=b.pilot
    a.weapons.tick=a.weapons.tick+1
    if b.hold>0 then b.hold=b.hold-1 return end
    b.frames=b.frames+1
    local id,t=b.phase,b.frames
    if id=="request" then
        local f=min(1,max(0,t-12)/303)
        a.gear=f*f*(3-2*f)
        a.z=startZ-a.fz*a.speed*F.speedScale*(480-t)*dt
        a.y=wheels+(aim-a.z)*slope
        if t>=480 then phase(b,"approach") end
    elseif id=="approach" or id=="takeoff" then
        flying(b,a,k)
    elseif id=="failed" and t>=600 then
        if b.takeoffFailure then depart(b) else request(b) end
    elseif id=="landed" and t>=240 then
        park(b)
    elseif id=="departure" and t>=360 then
        phase(b,"takeoff")
    elseif id=="climb" then
        if t==1 then
            -- Keep the fly-out smooth even if the pilot reached the
            -- release altitude in a steep or inverted manoeuvre.
            a.liftAssist,a.rotation=nil,nil
            a.pitch,a.roll,a.yaw=0,0,0
        end
        F.step(a,{},dt)
        if t>=318 then F.retract(a,dt) end
        if t>=840 then b.done=true end
    end
end
function B.update(p,k,delta,mode,overlay)
    local b=p.service
    b.mode=mode
    if not overlay then
        if b.phase=="service" then B.hover(b)
        else
            b.elapsed=b.elapsed+delta
            while b.elapsed+1e-10>=dt and not b.done do
                b.elapsed=b.elapsed-dt
                B.step(b,k)
            end
        end
        if b.done then returnToBattle(p,b) return true end
    end
    b.credit=b.credit+delta
    if not overlay and not b.repaint and b.credit<1/120 then return end
    if not overlay and b.phase=="service" and not b.repaint and b.credit<.1 then return end
    local first=b.firstPaint and not overlay and b.phase=="request"
    local start=first and GetRealTime()
    local capacity=first and AC6Draw.capacity()
    B.render(p,b,b.credit,k,overlay)
    if first then
        b.firstPaint=nil
        Log(string.format("[AC6] M03 return draw=%.2fms staged=%s new=%d binds=%d",
            (GetRealTime()-start)*1000,tostring(b.shotStart~=nil),AC6Draw.capacity()-capacity,AC6Draw.binds))
    end
    b.credit,b.repaint=0,false
end
AC6Resupply=B
