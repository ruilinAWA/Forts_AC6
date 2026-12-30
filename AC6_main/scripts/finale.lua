-- Mission 01 after the last required target. All times below are 120 Hz
-- world ticks. The cutscene is a separate clock, never part of flight time.
local bounds=AC6Region.bounds
local F={west=bounds.west-500,extension=4800,exitTicks=1800,holdTicks=960,
    filmTicks=6656,escapeTicks=36000,strigonTick=60*120}
local max,min,floor=math.max,math.min,math.floor
-- M01/M02 record the actual pilot, never camera coordinates. The history
-- belongs to this pilot's weapons state so checkpoint copies also rewind it.
function F.positionSample(p,cut)
    local s=p.weapons
    local r=s.replay
    if not r then return end
    local a=r.frames
    local frame={s.tick,p.x,p.y,p.z}
    if cut then frame.cut=true end
    if #a>0 and a[#a][1]==s.tick then
        frame.cut=frame.cut or a[#a].cut
        a[#a]=frame
    else a[#a+1]=frame end
    r.next=s.tick+120
end

-- A cannon round travels straight. One tracer per burst interval is
-- sufficient; keep each missile's own curved path, including unguided shots.
function F.shotStart(s,a)
    a.path=nil
    local r=s.replay
    if not r or r.closed or (a.kind==0 and r.gun and s.tick<r.gun) then return end
    if a.kind==0 then r.gun=s.tick+60 end
    local shot={s.tick,a.x,a.y,a.z,kind=a.kind}
    r.shots[#r.shots+1]=shot
    a.path=shot
end
function F.shotSample(s,a,hit)
    local shot=a.path
    local n=#shot
    shot[n+1],shot[n+2],shot[n+3],shot[n+4]=s.tick,a.x,a.y,a.z
    if hit then shot.hit=true end
end

-- Stop the report at victory, not the gun, racks or airborne rounds.
-- In M01/M02 the old targets leave the world at the same time.
function F.finishReplay(p,keepTargets)
    local s=p.weapons
    s.aaFire=nil
    if s.replay then
        if s.replay.frames then F.positionSample(p) end
        s.replay.closed=true
    end
    for _,a in ipairs(s.shots) do
        if a.path and a.path[#a.path-3]<s.tick then F.shotSample(s,a,false) end
        a.path=nil
        if not keepTargets then a.target=nil end
    end
    if keepTargets then return end
    for _,q in ipairs(s.queue) do q.target=nil end
end

-- Kill totals are independent of the visual replay.
local function pilotStats()
    return {own=0,points=0,tally={},types={[0]=0,0,0}}
end
-- The battle and its read-only report use identical classification rules.
local function credit(pilot,model,kind,points)
    pilot.own=pilot.own+1
    pilot.points=pilot.points+points
    if kind==3 then pilot.types[3]=(pilot.types[3] or 0)+1
    elseif pilot.types[kind] then pilot.types[kind]=pilot.types[kind]+1 end
    local row=pilot.tally[model] or {n=0,value=0}
    row.n,row.value=row.n+1,row.value+points
    pilot.tally[model]=row
end
-- Record only the lethal hit. AI contributes to the denominator, never to
-- a pilot's list. The shared world calls this once, not once per seeker.
function F.kill(s,o,ally,kind,points,client)
    local a=s.summary
    if not a then
        a={total=0,pilots={}}
        s.summary=a
    end
    a.total=a.total+1
    local model=s.sipli and o.kind=="ground" and "grounds" or o.model
    if s.sipli and o.mixedHit then kind=3 end
    local events=s.replay and s.replay.events
    if events and not s.replay.closed then
        events[#events+1]={tick=s.tick,model=model,kind=kind,points=points,ally=ally}
    end
    if ally then return end
    local key=client or "solo"
    local pilot=a.pilots[key] or pilotStats()
    a.pilots[key]=pilot
    credit(pilot,model,kind,points)
    if s.sipli then
        local totals=s.sipli.points
        totals[o.zone]=totals[o.zone]+points
    end
end
function F.replayStats(events,now,a)
    if not a or now<a.tick then
        a=pilotStats()
        a.count,a.team=0,0
    end
    a.tick=now
    local e=events[a.count+1]
    while e and e.tick<=now do
        if e.ally then a.team=a.team+1
        else credit(a,e.model,e.kind,e.points) end
        a.count=a.count+1
        e=events[a.count+1]
    end
    return a
end
function F.results(s,client)
    local a=s.summary
    local pilot=a and a.pilots[client or "solo"] or pilotStats()
    return {own=pilot.own,team=(a and a.total or 0)-pilot.own,
        points=pilot.points,tally=pilot.tally,types=pilot.types}
end

-- Ground stations and ships share the friendly list with aircraft.
-- Compact both the world and the private views in their original order.
local function clearSurface(s)
    s.aaFire=nil
    local wing=s.wingman and s.friends[s.wingman]
    local air={}
    s.wingman=nil
    for _,o in ipairs(s.friends) do
        if o.kind=="air" then
            o.focus,o.search=nil,nil
            o.id=#air+1
            air[o.id]=o
            if o==wing then s.wingman=o.id end
        end
    end
    s.friends=air
end
local function leaveBattle(p)
    F.finishReplay(p)
    local s=p.weapons
    p.incoming=nil
    s.notice,s.feed=0,{}
    s.targets,s.salvo,s.candidates={},{},{}
    s.selected,s.designate,s.manual,s.cycles,s.scan=nil,nil,false,0,0
    s.wingOrder,s.support,s.signal=nil,nil,nil
end
function F.lead(room)
    for i=0,31 do
        local p=room.pilots[i]
        if p and not p.inMenu and (not p.rejoin or room.world.tick>=p.rejoin) then return p end
    end
end
local function strigon(s,p)
    -- Two flights of four coming from the west. Stagger the first pass.
    local x,z=p.x-8500,p.z
    for i=1,8 do
        local slot=(i-1)%4
        local id=#s.targets+1
        local a=x-slot*255-(i>4 and 750 or 0)
        local b=z+(i>4 and -1 or 1)*(190+slot*320)
        local y=max(1450,min(5600,p.y))+120*(i%3)
        s.targets[id]={id=id,kind="air",model="su33",role="guard",sector="strigon",
            area="west",slot=slot+1,wingSide=i>4 and -1 or 1,stealthBit=2^(i-1),required=false,health=5,maxHealth=5,
            x=a,y=y,z=b,vx=370,vy=0,vz=0,homeX=a,homeY=y,homeZ=b,nextShot=s.tick+540+i*42}
    end
    s.interceptor,s.scan="strigon",0
end
-- The larger disks span about 19% of the 4 km close scope in the
-- reference footage. Distances here are world metres, not HUD feet.
F.radius,F.warningTicks,F.smokeTicks=380,660,456
local approach=780
-- Launch time in seconds and lateral offset in metres. Entries sharing
-- a time are independent salvos, each with its own moving aim point.
-- A pair of circles in the footage is about 3.3 diameters apart. Bracket
-- the flight path instead of putting one centre on the pilot every time.
local schedule={{0,0},{15,-1100},{15,1450},{34,0,sector="west"},{49,900},{49,-1650},{70,0,sector="east"},{88,0,bay=true}}
local interval,count=66,6
local duration=(count-1)*interval
function F.centre(g,time)
    -- Freeze the path on launch. The centre moves 25 m per detonation.
    local t=min(1,max(0,(time-g.at)/duration))
    return g.x+t*g.dx,g.y,g.z+t*g.dz
end
local function wave(s,p,f,entry,paired)
    local side=entry[2]
    local n=f.round
    local u,v=p.fz,-p.fx
    local len=math.sqrt(u*u+v*v)
    if len<.001 then u,v=1,0 else u,v=u/len,v/len end
    -- First salvo already inbound after the cutscene. Offset the second
    -- train by half a beat so both sequences remain audible.
    local first=f.time+(n==1 and F.warningTicks or approach)+(paired and interval/2 or 0)
    local travel=p.speed*AC6Flight.speedScale*(first-f.time)/120
    local drift=(side<0 or (side==0 and n%2==0)) and -125 or 125
    local g={x=p.x+p.fx*travel+side*u,y=max(500,p.y+p.fy*travel),z=p.z+p.fz*travel+side*v,
        dx=u*drift,dz=v*drift,at=first,shots={}}
    if entry.sector then
        -- Predict one live patrol's position once. Never steer after launch.
        local target
        for _,o in ipairs(s.friends) do
            if o.role=="guard" and o.health>0 then
                target=target or o
                if o.sector==entry.sector then target=o break end
            end
        end
        if target then
            local t=(first-f.time)/120
            g.x,g.y,g.z=target.x+target.vx*t,max(500,target.y+(target.vy or 0)*t),target.z+target.vz*t
            g.patrol=target.id
        end
    elseif entry.bay then
        -- Area strike above the bridge, independent of the pilot's position.
        g.x,g.y,g.z=AC6Mission.centreX,1450,AC6Mission.centreZ
        g.dx,g.dz=-125,0
    end
    for j=1,count do
        local at=first+(j-1)*interval
        local x,y,z=F.centre(g,at)
        local fan=(j-3.5)*32
        -- Preserve the timed detonation point and fan direction at the new speed.
        local vx,vy,vz=-1020+fan,-335,-1570-fan
        local k=AC6Weapons.enemyTop/math.sqrt(vx*vx+vy*vy+vz*vz)
        g.shots[j]={x=x,y=y,z=z,at=at,launch=at-approach,
            vx=vx*k,vy=vy*k,vz=vz*k,seed=(n-1)*count+j}
    end
    f.zones[#f.zones+1]=g
end
-- Shared by the camera and every radar mode. A nil position means the
-- missile has not launched yet or has already released its payload.
function F.position(a,time)
    if time<a.launch or time>=a.at then return end
    local t=(time-a.at)/120
    return a.x+t*a.vx,a.y+t*a.vy,a.z+t*a.vz
end
function F.warningRadius(age)
    if age < -F.warningTicks or age>duration then return end
    return F.radius*min(1,.14+(age+F.warningTicks)/96)
end
function F.warningCircle(g,time)
    local radius=F.warningRadius(time-g.at)
    if not radius then return end
    local x,_,z=F.centre(g,time)
    return radius,x,z
end
-- The HUD tracks the radar footprint at every altitude. Damage stays spherical.
function F.insideWarning(f,x,z)
    if not f or f.phase~="nimbus" then return false end
    for _,g in ipairs(f.zones) do
        local r,cx,cz=F.warningCircle(g,f.time)
        if r and (x-cx)^2+(z-cz)^2<=r*r then return true end
    end
    return false
end
local function shock(o,a,pilot)
    local dx,dy,dz=o.x-a.x,o.y-a.y,o.z-a.z
    if dx*dx+dy*dy+dz*dz>F.radius*F.radius then return end
    if pilot then
        o.damage=min(100,o.damage+(o.weapons.missileDamage or 24))
    elseif o.role~="wing" then o.health=0 end
end
local function bombard(s,p,room,f)
    -- Advance past skipped launches when jumping ahead in the sandbox.
    while f.round<#schedule do
        local entry=schedule[f.round+1]
        local due=max(1,entry[1]*120)
        if f.time<due then break end
        f.round=f.round+1
        if f.time==due then wave(s,p,f,entry,f.round>1 and schedule[f.round-1][1]==entry[1]) end
    end
    for i=#f.zones,1,-1 do
        local g=f.zones[i]
        local age=f.time-g.at
        if age>=0 and age<=duration and age%interval==0 then
            local a=g.shots[1+age/interval]
            if room then
                for id=0,31 do
                    local q=room.pilots[id]
                    if q and not q.inMenu and (not q.rejoin or s.tick>=q.rejoin) then shock(q,a,true) end
                end
            else shock(p,a,true) end
            for _,o in ipairs(s.friends) do shock(o,a) end
            for _,o in ipairs(s.targets) do
                if o.model~="su33" and o.health>0 then shock(o,a) end
            end
            f.burstTick=f.time
            s.scan=0
        elseif age>=duration+F.smokeTicks then table.remove(f.zones,i) end
    end
end
function F.afterFilm(s)
    local f=s.finale
    if not f or f.phase~="film" then return end
    f.phase,f.time,f.round,f.zones,f.burstTick="nimbus",0,0,{},nil
end
function F.frozen(s)
    local f=s.finale
    return f and (f.phase=="film" or f.phase=="clear" or f.phase=="timeout")
end
function F.clock(s,normal)
    local f=s.finale
    return f and f.left or normal
end
function F.step(s,p,room)
    local f=s.finale
    if f and f.phase=="egress" then
        f.exitLeft=f.exitLeft-1
        if f.exitLeft<=0 then f.phase="clear" end
        return
    end
    if not p or s.objectives==0 or F.frozen(s) then return end
    if s.sipli then AC6Operations(s).progress(s,p) return end
    if s.raid then
        if s.remaining==0 then AC6VitozeRaid.finish(s,p) end
        return
    end
    if not AC6Sortie.final(s) then return end
    if not f then f={phase="hold",time=0,zones={}} s.finale=f end
    f.time=f.time+1
    if f.phase=="hold" then
        if f.time>=F.holdTicks then f.phase,f.time="film",0 end
        return
    end
    if f.phase=="nimbus" then
        bombard(s,p,room,f)
        -- One simulation event for the formation and its AWACS call. The
        -- shared world must advance even on a muted client or a skipped frame.
        if f.time>=F.strigonTick and not f.strigonAt then
            f.strigonAt=f.time
            strigon(s,p)
        end
        if f.time>=102*120 then
            f.phase,f.left,f.zones="escape",F.escapeTicks,{}
        end
    elseif f.phase=="escape" then f.left=f.left-1 end
    if f.phase=="escape" then
        -- The crossing line and both collision limits change on the same tick.
        f.westLimit,f.northLimit=bounds.west-F.extension,bounds.north+F.extension
        f.returnX=F.west
        if p.x<=f.returnX and AC6Region.inside(p.x,p.z,f) and p.damage<100 then
            f.phase,f.exitLeft="egress",F.exitTicks
            -- Despawn, never damage. No extra kills, score or support charge.
            s.targets,s.airMissiles,s.enemyMissiles={},{},{}
            s.interceptor,s.signal,s.support=nil,nil,nil
            clearSurface(s)
            if room then
                f.damageByClient={}
                for id,pilot in pairs(room.pilots) do
                    f.damageByClient[id]=pilot.damage
                    clearSurface(pilot.weapons)
                    leaveBattle(pilot)
                end
            else leaveBattle(p) end
            f.damage=p.damage
            local wing=s.wingman and s.friends[s.wingman]
            if wing and wing.health then f.wing=wing.health>0 end
            f.score=room and room.score or p.score
            f.endTick=s.tick
        elseif f.left<=0 then f.phase="timeout" end
    end
end
AC6Finale=F
