-- M01 combat runs once per 120 Hz world tick. Keep only contact IDs in
-- fire-control state: pilot tables hold their own HUDs and must not be linked
-- into the shared world or a saved missile.
local A={}
local min,max,sqrt,sin,cos,atan2=math.min,math.max,math.sqrt,math.sin,math.cos,math.atan2
local dt=1/120
local function clamp(v,limit) return max(-limit,min(limit,v)) end
local function active(p,tick)
    return p and not p.inMenu and (not p.rejoin or tick>=p.rejoin) and (p.damage or 0)<100
end
local function lead(p,room,tick)
    if room then
        for id=0,31 do
            local pilot=room.pilots[id]
            if active(pilot,tick) then return pilot end
        end
    elseif active(p,tick) then return p end
end
local function velocity(t)
    if t.kind then return t.vx,t.vy or 0,t.vz end
    local k=t.speed*AC6Flight.speedScale
    return (t.trackX or t.fx)*k,(t.trackY or t.fy)*k,(t.trackZ or t.fz)*k
end
local function separation(a,b)
    return (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2
end

-- Use a level lateral axis even when the lead rolls inverted. The fore/aft
-- offset follows the actual flight path, including a climb or a dive.
local function station(p,o)
    local fx,fy,fz=p.trackX or p.fx,p.trackY or p.fy,p.trackZ or p.fz
    local h=sqrt(fx*fx+fz*fz)
    if h>.12 then o.sideX,o.sideZ=fz/h,-fx/h end
    local back,side=o.back or 210,o.lateral or 145
    -- Keep the high flight above the lead, including in a steep climb.
    if o.role=="windhover" then fx,fy,fz=-o.sideZ,0,o.sideX end
    return p.x-back*fx+side*o.sideX,max(40,p.y-back*fy+(o.height or 22)),p.z-back*fz+side*o.sideZ
end
function A.formUp(p,o)
    o.sideX,o.sideZ=p.rx,p.rz
    for _,axis in ipairs({"fx","fy","fz","rx","ry","rz","ux","uy","uz"}) do o[axis]=p[axis] end
    o.x,o.y,o.z=station(p,o)
    o.vx,o.vy,o.vz=velocity(p)
    o.history={}
    for i=1,48 do
        local t=(i-48)*dt
        o.history[i]={o.x+o.vx*t,o.y+o.vy*t,o.z+o.vz*t,o.vx,o.vy,o.vz}
    end
end
local function join(p,s,o)
    o.kind,o.model,o.id="air","f16",#s.friends+1
    A.formUp(p,o)
    s.friends[o.id]=o
    return o
end
function A.addWingman(p,s)
    local sp=AC6HangarCatalog[1].weapons[1]
    local o=join(p,s,{callsign="Garuda2",name="SHAMROCK",role="wing",health=4,
        aircraft=AC6HangarCatalog[1].code,specialWeapon=sp.code,specialAmmo=sp.ammo})
    s.wingman,s.wing=o.id,"cover"
    if s.sipli then
        o.sipli,o.maxHealth=true,o.health
        o.barto=s.sipli.barto
    elseif s.raid or (p.practice and p.mission==2) then
        -- Vitoze: the second aircraft is already lined up ahead of Garuda 1.
        o.x,o.y,o.z=0,AC6Flight.worldY(5,p),170
        o.vx,o.vy,o.vz=0,0,0
        o.altScale,o.gear=p.altScale,1
        o.tactic,o.afterburner,o.bank="takeoff",true,0
    end
end
function A.addWindhover(p,s)
    -- Right echelon in the lead's horizontal heading frame, 90 m per axis.
    for i=1,4 do
        local n=i-1
        join(p,s,{role="windhover",formation=22,slot=i,health=6,aircraft="F-16C",
            callsign="WINDHOVER "..i,name="WINDHOVER",back=660+90*n,lateral=-210+90*n,height=630-20*n})
    end
end
local function observe(o,p,tick)
    -- Keep observing during an attack so return-to-cover uses recent motion.
    local x,y,z=station(p,o)
    local vx,vy,vz=velocity(p)
    o.history=o.history or {}
    local slot=(tick-1)%48+1
    local r=o.history[slot] or {x-vx*.4,y-vy*.4,z-vz*.4,vx,vy,vz}
    o.history[slot]=r
    -- Extrapolate the delayed observation, preserving spacing in level flight.
    o.wantX,o.wantY,o.wantZ=r[1]+r[4]*.4,r[2]+r[5]*.4,r[3]+r[6]*.4
    o.wantVX,o.wantVY,o.wantVZ=r[4],r[5],r[6]
    r[1],r[2],r[3],r[4],r[5],r[6]=x,y,z,vx,vy,vz
end
local function follow(o,scene,tick)
    local vx,vy,vz=o.wantVX,o.wantVY,o.wantVZ
    -- Windhover flies its own wider turns instead of mirroring each jink.
    local pull,damp=1.55,2.45
    if o.role=="windhover" then pull,damp=.45,1.32 end
    o.vx=o.vx+clamp(pull*(o.wantX-vx*dt-o.x)+damp*(vx-o.vx),155)*dt
    o.vy=o.vy+clamp(pull*(o.wantY-vy*dt-o.y)+damp*(vy-o.vy),110)*dt
    o.vz=o.vz+clamp(pull*(o.wantZ-vz*dt-o.z)+damp*(vz-o.vz),155)*dt
    local cap=660^2/(o.vx^2+o.vy^2+o.vz^2+.0001)
    if cap<1 then
        local k=sqrt(cap)
        o.vx,o.vy,o.vz=o.vx*k,o.vy*k,o.vz*k
    end
    o.x,o.y,o.z=o.x+o.vx*dt,o.y+o.vy*dt,o.z+o.vz*dt
    if o.barto then
        local ground=scene.flightFloor(o.x,o.z)+32
        if o.y<ground then o.y,o.vy=ground,max(0,o.vy) end
    elseif o.y<1200 then
        if tick%8==1 or not o.floor then
            o.floor=18+1200*(1-scene.shot(o.x,1200,o.z,0,-1200,0))
        end
        if o.y<o.floor then o.y,o.vy=o.floor,max(0,o.vy) end
    end
end

-- Use the same body axes on attack runs and while following the lead.
local function orient(o)
    local h=max(.01,sqrt(o.vx^2+o.vz^2))
    local speed=max(.01,sqrt(h*h+o.vy^2))
    o.fx,o.fy,o.fz=o.vx/speed,o.vy/speed,o.vz/speed
    o.rx,o.ry,o.rz=o.vz/h,0,-o.vx/h
    o.ux,o.uy,o.uz=o.fy*o.rz,h/speed,-o.fy*o.rx
end

-- Rate-limited changes in heading, forward speed and climb rate.
local function fly(o,dx,dy,dz,wanted,rate)
    local speed=sqrt(o.vx^2+o.vz^2)
    local turn=clamp(atan2(dx*o.vz-dz*o.vx,dx*o.vx+dz*o.vz),(rate or .42)*dt)
    local u,v=sin(turn),cos(turn)
    local scale=1+clamp(wanted-speed,48*dt)/max(.01,speed)
    o.vx,o.vz=(o.vx*v+o.vz*u)*scale,(o.vz*v-o.vx*u)*scale
    local floor
    if o.barto then
        floor=AC6Bartolomeo.flightFloor(o.x+o.vx*3,o.z+o.vz*3)+220
    elseif o.sipli then
        floor=AC6Sipli.height(o.x+o.vx*2,o.z+o.vz*2)+170
    else
        floor=o.z+max(0,o.vz)*4>=4600 and 1180 or 425
    end
    local climb=clamp(max(floor-o.y,dy)*.7,130)
    o.vy=o.vy+clamp(climb-o.vy,70*dt)
    o.x,o.y,o.z=o.x+o.vx*dt,o.y+o.vy*dt,o.z+o.vz*dt
end

local function intercept(o,p)
    local u,v,w=velocity(p)
    local speed=max(1,sqrt(u*u+w*w))
    local fx,fz=u/speed,w/speed
    local x,z=o.x-p.x,o.z-p.z
    local ahead,side=x*fx+z*fz,x*fz-z*fx
    local slot=o.slot
    local flight=o.wingSide or 0
    -- Close from the west before committing to a merge. A second flight
    -- keeps separate stations instead of stacking on the first four.
    if flight~=0 and x*x+z*z>3000^2 then
        o.tactic="pursue"
        local t=min(4,sqrt(x*x+z*z)/640)
        fly(o,u*t-x+flight*fz*340,p.y+v*t-o.y+flight*110,w*t-z-flight*fx*340,640,.54)
        return
    end
    if ahead>900 or (o.tactic=="headOn" and ahead>50) then
        -- An approaching lead gets a merge. Let the flight cross before
        -- bending back onto separate positions behind the lead.
        o.tactic="headOn"
        -- Close the lateral gap first, then fly down the lead's heading.
        local crossing=clamp((flight*130-side)*1.15,330)
        fly(o,-fx*128+fz*crossing,p.y-o.y+v+40*slot,-fz*128-fx*crossing,305)
    else
        o.tactic="six"
        -- Positions vary per attacker, including the opening bay flight.
        local phase=o.id*2.4+o.attackTime*(.38+.055*slot)
        local back=840+310*sin(phase)
        local lateral=(flight~=0 and 450 or 240)*cos(phase)
        local dx,dz=-fx*back+fz*lateral-x,-fz*back-fx*lateral-z
        -- Match the lead's velocity once on station. Slow slightly on
        -- overshoot, instead of reversing heading at the desired range.
        local closing=clamp((-back-ahead)*.55,190)
        local cross=clamp((lateral-side)*.8,270)
        local forward=ahead>=0 and -120 or max(65,speed+closing)
        local vx,vz=forward*fx+cross*fz,forward*fz-cross*fx
        local distance=sqrt(dx*dx+dz*dz)
        local wanted=sqrt(vx*vx+vz*vz)
        if distance>2200 then vx,vz,wanted=dx,dz,speed+190 end
        fly(o,vx,p.y-o.y+v+slot*28,vz,min(590,max(85,wanted)))
    end
end

-- Stagger local searches. Bias toward the same sector, keep a short lock
-- preference and never chase a contact halfway across the map.
local function choose(o,list,wing)
    local best,rank
    for i,t in ipairs(list) do
        if t.kind=="air" and t.health>0 and not t.unmarked and t.role~="wing" then
            local d=separation(o,t)
            if wing then
                if d>3850^2 or (t.x-o.x)*o.vx+(t.z-o.z)*o.vz<0 then d=nil end
            elseif d>11000^2 or (t.x-o.homeX)^2+(t.z-o.homeZ)^2>10500^2 then
                d=nil
            end
            if d then
                if o.sector and t.sector==o.sector then d=d*.35 end
                if o.focus==i then d=d*.70 end
                if t.maxHealth then d=d*(.2+.8*t.health/t.maxHealth) end
                if not rank or d<rank then best,rank=i,d end
            end
        end
    end
    o.focus=best
end
local function defend(o,t,tick,finale)
    local dx,dz=o.homeX-o.x,o.homeZ-o.z
    local edge=AC6Region.clearance(o.x,o.z,finale)<1400
    if edge or dx*dx+dz*dz>9000^2 then o.regroup=tick+720 end
    if o.regroup and o.regroup>tick then
        o.tactic="return"
        fly(o,dx,o.homeY-o.y,dz,244)
    elseif t then
        local distance=sqrt(separation(o,t))
        -- Extend through a close pass before turning back. With identical
        -- turn rates two pilots otherwise orbit nose-to-tail indefinitely.
        if distance<540 and tick>=(o.extend or 0) then
            o.extend=tick+480+(o.id%4)*80
            o.passX,o.passZ=o.vx,o.vz
        end
        if tick<(o.extend or 0) then
            o.tactic="extend"
            fly(o,o.passX,o.homeY-o.y,o.passZ,270)
        else
            o.tactic="engage"
            local time=min(2,distance/540)
            local pass=sin(o.id*2.4)*min(520,distance*.19)
            local dx,dz=t.x-o.x,t.z-o.z
            local side=pass/max(1,distance)
            fly(o,dx+t.vx*time+dz*side,t.y*.8+o.homeY*.2-o.y,dz+t.vz*time-dx*side,220+min(104,distance*.047))
        end
    else
        o.tactic="patrol"
        local a=tick*.00095+o.id*2
        fly(o,dx+1750*cos(a),o.homeY-o.y,dz+1750*sin(a),198)
    end
end

-- Missile SP stores use the special launch envelope and flight time.
-- Bombs, rockets and electronic stores cannot substitute for a guided shot.
local airSP={XMA4=true,XMA6=true,XLAA=true,QAAM=true,SAAM=true,ADMM=true}
local surfaceSP={XAGM=true,LASM=true,ADMM=true}
local function compatible(code,t)
    if t.kind=="air" then return airSP[code] end
    return surfaceSP[code]
end

-- Garuda 2 can ripple XAGM or XMA4 across a sector on a direct order. Reserve
-- the IDs at launch, not at separation. Allied attack keeps one assignment.
local function wingVolley(s,o,t,scene,call)
    local rack=o.guidedRack
    local g=rack.profile
    AC6Weapons.wingMissile(s,o,t.id)
    rack.pending=nil
    local count=min(o.specialAmmo,g.salvo-1)
    if call or count<1 then return end
    local order=s.wingOrder
    local pending={}
    for _,v in ipairs(s.targets) do
        if v~=t and v.health>0 and compatible(g.code,v) and not v.unmarked
            and AC6Orders.matches(v,order and order.operation) then
            local x,y,z=v.x-o.x,v.y-o.y,v.z-o.z
            local d2=x*x+y*y+z*z
            if d2>=240^2 and d2<=g.lock2 and AC6Weapons.inCone(g.code,x*o.fx+y*o.fy+z*o.fz,d2,v.kind=="air",g.cone)
                and scene.shot(o.x,o.y,o.z,x,y,z)>=1 then
                pending[#pending+1]=v.id
                if #pending==count then break end
            end
        end
    end
    if #pending>0 then
        rack.pending,rack.due,rack.issued=pending,s.tick+g.interval,order and order.started
    end
end
local function wingRipple(s,o,order)
    local r=o.guidedRack
    if not r or not r.pending then return end
    if not order or order==s.support or order.mode~="attack" or r.issued~=order.started then
        r.pending=nil
    elseif s.tick>=r.due then
        local t=s.targets[table.remove(r.pending,1)]
        if t and t.health>0 and not t.unmarked and compatible(r.code,t) and AC6Orders.matches(t,order.operation) then
            AC6Weapons.wingMissile(s,o,t.id)
        end
        if #r.pending==0 then r.pending=nil else r.due=s.tick+r.profile.interval end
    end
end

-- AI fire has a launch cone, a real flight time, limited corrections and
-- terrain collision. Player fire and these shots share the same kill path.
local function fire(o,t,s,scene,ally,player,call,attack)
    if s.finale and s.finale.phase=="egress" then return end
    local tick=s.tick
    -- Each paid call starts ready. Neither its first shot nor subsequent
    -- launches wait on (or overwrite) the autonomous fire timer.
    -- Direct ATTACK orders share the wingman's reloads across repeated taps.
    -- A paid attack has its own timers so the first volley is always ready.
    local rack=attack and o.role=="wing" and (call or o)
    if rack then
        if tick<(rack.wingReady or 0) then return end
    elseif call then
        if o.lastCall==call.started and tick<o.nextSupportShot then return end
    elseif tick<(o.nextShot or (player and 660 or 240)+o.id*9)
        or (player and tick<(s.nextPass or 0)) then return end
    local x,y,z=t.x-o.x,t.y-o.y,t.z-o.z
    local d=sqrt(x*x+y*y+z*z)
    local weapons=AC6Weapons
    local sp
    if d<240 then return end
    if d>weapons.ranges[1] then
        if not rack or d>weapons.ranges[2] or (o.specialAmmo or 0)<=0
            or not compatible(o.specialWeapon,t) or tick<(rack.wingSP or 0) then return end
        sp=o.specialWeapon
    elseif rack and tick<(rack.wingMSSL or 0) then return end
    local dot=x*o.vx+y*o.vy+z*o.vz
    local speed=sqrt(o.vx^2+o.vy^2+o.vz^2)
    if rack then
        local g=sp and o.guidedRack and o.guidedRack.profile
        if g and d*d>g.lock2 then return end
        local cone=g and g.code or sp and (sp=="QAAM" and "QAAM" or "XMA4") or "MSSL"
        if dot<=0 or not weapons.inCone(cone,dot/max(.01,speed),d*d,not g or t.kind=="air",g and g.cone) then return end
    elseif dot<.85*d*speed then return end
    if scene.shot(o.x,o.y,o.z,x,y,z)<1 then return end
    if player then
        -- Give the pilot time to break a sustained lock before launch.
        if o.tracked~=tick-1 or o.clientId~=(t.client or 0) then
            o.ready=tick+96
            o.clientId=t.client or 0
        end
        o.tracked=tick
        t.incoming=tick+8
        if o.barto then s.groundLock=o.kind=="ground" end
        if tick<o.ready then return end
    end
    if sp and o.guidedRack then
        wingVolley(s,o,t,scene,call)
        rack.wingReady,rack.wingSP=tick+36,tick+o.guidedRack.delay
        return true
    end
    local a={x=o.x,y=o.y,z=o.z,age=0,speed=320,weapon=sp or "MSSL",
        source=o.id,ally=ally,player=player,target=player and (t.client or 0) or t.id,
        sortie=t.sortie}
    local vx,vy,vz=velocity(t)
    local time=d/910+.23
    x,y,z=x+vx*time,y+vy*time,z+vz*time
    local len=max(1,sqrt(x*x+y*y+z*z))
    a.dx,a.dy,a.dz=x/len,y/len,z/len
    s.airMissiles[#s.airMissiles+1]=a
    if s.sipli and ally and o.kind=="air" and not sp then
        s.allyLaunch=tick
        if s.sipli.barto then s.wingFired=o.role=="wing" end
    end
    local interval=(player and 2460 or o.role=="wing" and 1380 or ally and 720 or 1420)+o.id%5*45
    if rack then
        if sp then
            o.specialAmmo=o.specialAmmo-1
            rack.wingSP=tick+weapons.reloadTicks[2]
        else
            rack.wingMSSL=tick+weapons.reloadTicks[1]
        end
        rack.wingReady=tick+36
    elseif call then
        o.lastCall,o.nextSupportShot=call.started,tick+interval
    else
        o.nextShot=tick+(ally and 2 or 1)*interval
    end
    if player then s.nextPass=tick+2160 end
    return true
end

local function impact(s,p,room,t,a)
    if a.player then
        local hit=a.aa and AC6Weapons.antiAirDamage(t.weapons) or (t.weapons.missileDamage or 24)
        t.damage=min(100,t.damage+hit)
    elseif a.ally then
        if s.sipli and s.sipli.barto and a.source and s.friends[a.source] and s.friends[a.source].callsign=="blizzard" then s.blizzardHit=s.tick end
        if room then AC6Coop.damage(room,nil,t.id,1,p)
        else AC6Weapons.damage(p,t,1,a.source and a.source==s.wingman and "wing" or "ally") end
    else
        t.health=max(0,t.health-1)
        if s.sipli and t.kind=="air" and t.health>0 then s.allyDamaged=s.tick end
        if t.brillante and t.health==0 then t.visible=false end
    end
    if #s.effects<10 then
        s.effects[#s.effects+1]={x=t.x,y=t.y,z=t.z,size=t.health==0 and 70 or a.aa and 8 or 28,age=0}
    end
end
local function advance(a,s,p,room,scene)
    if a.wingGuided then return AC6Weapons.advanceWingMissile(a,s,p,scene,room) end
    if a.store then
        a.age=a.age+1
        return AC6Strike.advance(a,s,p,scene)
    end
    local t
    if a.target then
        if a.player then
            if room then t=room.pilots[a.target] else t=p end
            if not active(t,s.tick) or a.sortie~=t.sortie then t=nil end
        else
            t=(a.ally and s.targets or s.friends)[a.target]
            if t and t.health<=0 then t=nil end
        end
    end
    local special=a.weapon and a.weapon~="MSSL"
    if special and t and not compatible(a.weapon,t) then t=nil end
    a.age=(a.age or 0)+1
    local w=AC6Weapons
    a.speed=w.motor(a.speed,a.ally and w.allyTop or w.enemyAirTop,580,a.age,40)
    local step=a.speed*dt
    local x,y,z,d
    if t then
        x,y,z=t.x-a.x,t.y-a.y,t.z-a.z
        d=sqrt(x*x+y*y+z*z)
        if d>42 and x*a.dx+y*a.dy+z*a.dz<0 then
            if s.sipli and a.ally and s.friends[a.source] and s.friends[a.source].kind=="air" then
                s.allyMissed=s.tick
            end
            t=nil
        end
    end
    -- A missed shot coasts until timeout. Clear its warning and never
    -- reacquire the pilot on a respawn or a reused client ID.
    if not t then
        if s.sipli and not a.ally and not a.player and a.target and a.target==s.wingman then
            s.wingEvaded=s.tick
        end
        a.target=nil
    elseif d>42 then
        local vx,vy,vz=velocity(t)
        local leadTime=min(2,d/a.speed)
        local u,v,w=x+vx*leadTime,y+vy*leadTime,z+vz*leadTime
        local len=max(1,sqrt(u*u+v*v+w*w))
        u,v,w=u/len-a.dx,v/len-a.dy,w/len-a.dz
        local k=min(1,(a.player and .085 or .28)*dt/max(.00001,sqrt(u*u+v*v+w*w)))
        u,v,w=a.dx+k*u,a.dy+k*v,a.dz+k*w
        len=sqrt(u*u+v*v+w*w)
        a.dx,a.dy,a.dz=u/len,v/len,w/len
    end
    local dx,dy,dz=a.dx*step,a.dy*step,a.dz*step
    if scene.shot(a.x,a.y,a.z,dx,dy,dz)<1 then return true end
    if t and d<(a.player and 18 or 36) then
        if scene.shot(a.x,a.y,a.z,x,y,z)>=1 then impact(s,p,room,t,a) end
        return true
    end
    a.x,a.y,a.z=a.x+dx,a.y+dy,a.z+dz
    return a.age>=(special and w.lifeTicks[2] or w.aiLifeTicks)
end

-- A single flight owns pursuit. If lost, one surviving sector flight can
-- take over. Never conscript hidden groups or the two scripted TGT waves.
local function assign(s,p)
    local best,sector
    for _,o in ipairs(s.targets) do
        if o.role=="guard" and not o.member and o.health>0 then
            if o.sector==s.interceptor then return end
            local d=separation(p,o)
            if not best or d<best then best,sector=d,o.sector end
        end
    end
    s.interceptor=sector
end

-- Use target IDs because co-op pilots keep separate copies of contacts.
-- React to closing missiles only. A finite break and recovery window
-- leave the aircraft vulnerable to a follow-up shot.
local function threat(o,shots,tick,ai)
    for _,a in ipairs(shots) do
        if (ai and a.ally and a.target==o.id) or
            (not ai and a.kind~=0 and a.target and a.target.id==o.id and a.lit) then
            local x,y,z=o.x-a.x,o.y-a.y,o.z-a.z
            local d2=x*x+y*y+z*z
            if d2<1650^2 then
                local vx=(a.fx or a.dx)*a.speed-o.vx
                local vy=(a.fy or a.dy)*a.speed-o.vy
                local vz=(a.fz or a.dz)*a.speed-o.vz
                local closing=x*vx+y*vy+z*vz
                if closing>0 and d2<closing*2.4 then
                    local side=(x*vz-z*vx>=0) and 1 or -1
                    o.breakX,o.breakZ=side*vz,-side*vx
                    o.breakY=(o.y<1550 or vy<=0) and 350 or -350
                    o.breakUntil=tick+180
                    o.recover=tick+720
                    return true
                end
            end
        end
    end
end
local function evade(o,s,p,room)
    local tick=s.tick
    if tick>=(o.recover or 0) and (tick+o.id)%12==0 then
        if room then
            for id=0,31 do
                local q=room.pilots[id]
                if active(q,tick) and threat(o,q.weapons.shots,tick) then break end
            end
        else threat(o,p.weapons.shots,tick) end
        if not o.breakUntil then threat(o,s.airMissiles,tick,true) end
    end
    if o.breakUntil and tick<o.breakUntil then
        o.tactic="evade"
        fly(o,o.breakX,o.breakY,o.breakZ,410,.86)
        return true
    end
    o.breakUntil=nil
end
local function update(o,s,p,scene,ally,room)
    if not ally and (o.sector=="strigon" or o.sector==s.interceptor or
            (o.member and not o.focus and p and separation(o,p)<4600^2)) and p then
        o.focus=nil
        o.attackTime=s.tick*dt
        if o.sector=="strigon" and evade(o,s,p,room) then return end
        intercept(o,p)
        fire(o,p,s,scene,false,true)
        return
    end
    local list=ally and s.targets or s.friends
    if not o.search or s.tick>=o.search then
        choose(o,list,false)
        o.search=s.tick+36+(o.id%4)*3
    end
    local t=list[o.focus]
    if t and t.health<=0 then t=nil end
    defend(o,t,s.tick,s.finale)
    if t then fire(o,t,s,scene,ally,false) end
end

local function available(t)
    return t and t.health>0 and not t.unmarked
end

-- A designated contact takes precedence on attack. During cover the
-- escorts screen the pilot from the interceptors, even outside the chosen
-- operation. Never use camera visibility to choose shared AI targets.
local function taskTarget(o,s,p,order)
    local attack=order.mode=="attack"
    local target=s.targets[order.target]
    if attack and available(target) and AC6Orders.matches(target,order.operation) then
        return target
    end
    local best,rank
    for _,t in ipairs(s.targets) do
        if available(t) then
            local same=AC6Orders.matches(t,order.operation)
            local distance=separation(t,p)
            if attack and same or not attack and distance<6300^2 then
                local score=distance+.2*separation(t,o)
                if not attack and t.sector==s.interceptor then score=score*.2 end
                if same then score=score*.6 end
                if not rank or score<rank then rank,best=score,t end
            end
        end
    end
    return best
end

-- Only a removed, hidden, landed or destroyed contact releases its attackers.
-- Camera visibility, lock range and changes of heading do not break an order.
local function attackable(t)
    return available(t) and (t.kind=="air" or t.sipli)
end
local function participating(o,order)
    return o and not o.hold and o.kind=="air" and o.health>0 and (o.role=="guard" or o.role=="windhover"
        or (o.role=="wing" and not order.wingOverride))
end

-- Bind by friendly ID, not by array position. Removing one aircraft must
-- never rotate the rest of the flight onto different enemies.
function A.attackPlan(s,p,order)
    local ids=order.targets or {}
    local assigned=order.assignments or {}
    -- Check the bound aircraft only. No per-frame scan of the batteries,
    -- ships or unassigned targets. Ranking below always uses mission order.
    if order.assignments then
        local ready=#ids>0 or s.tick<(order.retry or 0)
        for id,target in pairs(assigned) do
            if not participating(s.friends[id],order) then
                assigned[id]=nil
                ready=false
            elseif not attackable(s.targets[target]) then
                ready=false
            end
        end
        if ready then return end
    end

    local loads,free={},0
    for _,o in ipairs(s.friends) do
        if participating(o,order) then
            local id=assigned[o.id]
            if id and attackable(s.targets[id]) then
                loads[id]=(loads[id] or 0)+1
            else
                assigned[o.id]=nil
                free=free+1
            end
        end
    end
    for i=#ids,1,-1 do
        if not loads[ids[i]] then table.remove(ids,i) end
    end

    -- Rank only vacant slots, using the issuing pilot's nose at this instant.
    local limit=min(free,4-#ids)
    if limit>0 then
        local picks,scores={},{}
        for _,t in ipairs(s.targets) do
            if not loads[t.id] and attackable(t) and AC6Orders.matches(t,order.operation) then
                local x,y,z=t.x-p.x,t.y-p.y,t.z-p.z
                local distance=sqrt(x*x+y*y+z*z)
                local dot=(x*p.fx+y*p.fy+z*p.fz)/max(1,distance)
                local score=1-dot+.0005*min(1,distance/22000)
                local i=1
                while scores[i] and scores[i]<=score do i=i+1 end
                if i<=limit then
                    for j=min(limit,#picks+1),i+1,-1 do picks[j],scores[j]=picks[j-1],scores[j-1] end
                    picks[i],scores[i]=t.id,score
                end
            end
        end
        for _,id in ipairs(picks) do ids[#ids+1]=id loads[id]=0 end
    end
    if #ids>0 then
        for _,o in ipairs(s.friends) do
            if participating(o,order) and not assigned[o.id] then
                local best=ids[1]
                for i=2,#ids do
                    if loads[ids[i]]<loads[best] then best=ids[i] end
                end
                assigned[o.id]=best
                loads[best]=loads[best]+1
            end
        end
    end
    order.targets,order.assignments=ids,assigned
    order.markCount,order.retry=#ids,s.tick+24
end

local function assist(o,s,p,scene,order)
    local wing=o.role=="wing"
    local escort=o.role=="windhover"
    if wing or escort then observe(o,p,s.tick) end
    if escort and not order then
        o.tactic,o.focus,o.directive,o.issued="formation",nil,nil,nil
        follow(o,scene,s.tick)
        orient(o)
        return
    end
    local attack=order and order.mode=="attack"
    local phase=attack and "attack" or "cover"
    local t=s.targets[o.focus]
    local issued=order and order.started
    if attack and order==s.support then
        o.focus=order.assignments[o.id]
        t=s.targets[o.focus]
        o.directive,o.issued=phase,issued
    elseif o.directive~=phase or o.issued~=issued or not o.search or s.tick>=o.search or (t and not available(t)) then
        if order then
            t=taskTarget(o,s,p,order)
            o.focus=t and t.id
        else
            choose(o,s.targets,true)
            t=s.targets[o.focus]
        end
        o.directive,o.issued=phase,issued
        o.search=s.tick+24+o.id%5
    end
    local strike=wing and attack and t and t.kind~="air" and o.strikeRack
        and (o.specialAmmo>0 or o.burst)
    if strike then
        o.tactic="attack"
        AC6Strike.wingRun(o,t,fly)
    elseif t and attack then
        -- Leave the wing, close on the assigned enemy and make a pass.
        o.tactic="attack"
        local d=sqrt(separation(t,o))
        local leadTime=min(2.5,d/550)
        local offset=(o.id%5-2)*min(70,d*.032)
        local side=sin(o.id*2.4+s.tick*.003)*min(.26,780/max(1,d))
        local dx,dz=t.x-o.x,t.z-o.z
        fly(o,dx+(t.vx or 0)*leadTime+side*dz,t.y+offset-o.y,dz+(t.vz or 0)*leadTime-side*dx,min(515,225+d*.065))
    elseif wing or (escort and (not t or separation(t,p)>=3600^2 or separation(o,p)>=4800^2)) then
        o.tactic="formation"
        follow(o,scene,s.tick)
    else
        -- A separate screen for each supporting pair. Peel toward close
        -- threats, then fall back to the pilot instead of pursuing them.
        o.tactic="cover"
        if t and separation(t,p)<3600^2 and separation(o,p)<4800^2 then
            fly(o,t.x-o.x,t.y-o.y,t.z-o.z,310)
        else
            local side=(o.id%2==0 and 1 or -1)*(360+95*o.id)
            local back=275+140*o.id
            local dx=p.x-o.x+side*p.fz-back*p.fx
            local dz=p.z-o.z-side*p.fx-back*p.fz
            local vx,vy,vz=velocity(p)
            local v=min(600,max(140,sqrt((dx*.5+vx)^2+(dz*.5+vz)^2)))
            fly(o,dx+2*vx,p.y+90+vy-o.y,dz+2*vz,v)
        end
    end
    if wing or escort then orient(o) end
    if wing and o.guidedRack then wingRipple(s,o,order) end
    if wing and o.burst then
        AC6Strike.ripple(o,s,not attack)
        if attack then return end
    end
    if t then
        local call=order==s.support and order
        if strike and AC6Strike.wingFire(o,t,s,scene,call or o) then return end
        if fire(o,t,s,scene,true,false,call,attack) then return end
        -- During a solo attack, keep steering toward the designated target,
        -- but take a clear shot in the same sector while turning to engage.
        -- Allied attack stays on its shared four marked targets.
        if wing and attack and not call and s.tick>=(o.wingReady or 0)
            and s.tick>=(o.opportunity or 0) then
            o.opportunity=s.tick+12
            for _,other in ipairs(s.targets) do
                if other~=t and available(other) and AC6Orders.matches(other,order.operation)
                    and fire(o,other,s,scene,true,false,nil,true) then break end
            end
        end
    end
end
-- Inbound and objective flights keep their route until a local engagement.
-- After the merge each fighter chooses and pursues its own opponent.
local function enterCombat(o,s,p)
    if o.unmarked or (s.tick+o.id)%24~=0 then return end
    -- Detached patrols hold their own sectors until a close encounter.
    if o.relief and s.tick<o.arrival then return end
    local near=o.relief or p and separation(o,p)<(o.patrol and 2500^2 or 4600^2)
    if not near then
        for _,t in ipairs(s.friends) do
            if t.role=="guard" and t.health>0 and separation(o,t)<(o.patrol and 2600^2 or 5500^2) then near=true break end
        end
    end
    if near then
        o.role,o.sector,o.slot="guard",o.area,o.member
        o.homeX,o.homeY,o.homeZ=o.x,o.y,o.z
        o.vy=0
        choose(o,s.friends,false)
        o.nextShot=s.tick+240+o.member*61
    end
end
-- The wingman uses the simulation clock, even if the player holds the
-- brakes. Roll first, build vertical speed, then bank into a level hold.
local function departure(o,s,p,scene)
    -- Record the lead throughout the hold, so the first rejoin sample
    -- uses the current track instead of the initial position on the strip.
    observe(o,p,s.tick)
    local bank=0
    -- End the hold on the very tick Garuda 1's gear finishes retracting.
    if (o.tactic=="climb" or o.tactic=="hold") and not p.runway and not p.gear then
        o.tactic,o.afterburner="rejoin",false
    end
    if o.tactic=="takeoff" then
        o.vz=o.vz+16*AC6Flight.speedScale*dt
        o.z=o.z+o.vz*dt
        if o.vz>=AC6Flight.spec.takeoff*AC6Flight.speedScale then o.tactic="climb" end
    elseif o.tactic=="climb" or o.tactic=="hold" then
        local speed=min(155,sqrt(o.vx^2+o.vz^2)+9*dt)
        if o.y>=230 then
            o.tactic,o.afterburner="hold",false
            bank=math.rad(62)
            local turn=9.81*math.tan(o.bank)/speed
            o.circle=(o.circle or 0)+turn*dt
        end
        local heading=o.circle or 0
        o.vx,o.vz=sin(heading)*speed,cos(heading)*speed
        o.vy=o.vy+clamp(min(39,(950-o.y)*.3)-o.vy,10*dt)
        o.x,o.y,o.z=o.x+o.vx*dt,o.y+o.vy*dt,o.z+o.vz*dt
    else
        local x,y,z=o.wantX-o.x,o.wantY-o.y,o.wantZ-o.z
        -- Ingress keeps a terrain floor. Switch to ground-aware station
        -- keeping on horizontal closure, including a low-flying lead.
        if o.tactic=="rejoin" and x*x+z*z>460^2 then
            fly(o,x,y,z,min(610,p.speed*AC6Flight.speedScale+185),.6)
        else
            o.tactic="formation"
            follow(o,scene,s.tick)
        end
    end
    if o.gear then AC6Flight.retract(o,dt) end
    orient(o)
    o.bank=o.bank+clamp(bank-o.bank,.85*dt)
    if o.bank>0 then
        local u,v=sin(o.bank),cos(o.bank)
        o.rx,o.ux=o.rx*v-o.ux*u,o.ux*v+o.rx*u
        o.ry,o.uy=-o.uy*u,o.uy*v
        o.rz,o.uz=o.rz*v-o.uz*u,o.uz*v+o.rz*u
    end
end

-- Reuse missile guidance, terrain checks, fire control and evasion without
-- assigning capital defence sectors to escorts over the Brillante heights.
function A.sipli(s,scene,p)
    if s.finale then
        -- Keep the flight moving through the return call, without firing.
        for _,o in ipairs(s.friends) do
            if o.health>0 and o.role=="wing" then
                observe(o,p,s.tick)
                follow(o,scene,s.tick)
                orient(o)
            elseif not o.hold and o.health>0 and o.role then
                fly(o,-450,o.homeY-o.y,-1000,225)
                if o.model=="f16" then orient(o) end
            end
        end
        for _,o in ipairs(s.targets) do
            if o.health>0 and o.role then fly(o,280,1350-o.y,1000,240) end
        end
        return
    end
    if s.support and s.support.expires<=s.tick then s.support=nil end
    if s.support and s.support.mode=="attack" then A.attackPlan(s,p,s.support) end
    AC6Operations(s).step(s,p,fly,intercept,evade,fire,assist,orient)
    AC6AntiAir.step(s,scene,p,nil,impact)
    for i=#s.airMissiles,1,-1 do
        if advance(s.airMissiles[i],s,p,nil,scene) then table.remove(s.airMissiles,i) end
    end
end

function A.practice(s,scene,p)
    local wing=s.friends[s.wingman]
    if p.mission==2 then departure(wing,s,p,scene)
    else
        observe(wing,p,s.tick)
        follow(wing,scene,s.tick)
        orient(wing)
    end
end

function A.valley(s,scene,p)
    local wing=s.wingman and s.friends[s.wingman]
    if wing and wing.health>0 then
        if not s.finale and s.wingOrder and (wing.tactic=="formation" or wing.tactic=="attack") then
            assist(wing,s,p,scene,s.wingOrder)
        else departure(wing,s,p,scene) end
    end
    if s.finale then return end
    AC6VitozeRaid.step(s,p,scene,fly,intercept,evade,fire)
    AC6AntiAir.step(s,scene,p,nil,impact)
    for i=#s.airMissiles,1,-1 do
        if advance(s.airMissiles[i],s,p,nil,scene) then table.remove(s.airMissiles,i) end
    end
end

function A.step(s,scene,solo,room)
    local p=lead(solo,room,s.tick)
    if s.support and s.support.expires<=s.tick then s.support=nil end
    if s.signal and s.signal.expires<=s.tick then s.signal=nil end
    local commander=p
    if room and s.support then
        local requester=room.pilots[s.support.owner]
        if active(requester,s.tick) then commander=requester end
    end
    if p and s.tick%120==0 then assign(s,p) end
    for _,o in ipairs(s.targets) do
        if o.health>0 then
            if o.member and not o.role and not o.unmarked then enterCombat(o,s,p) end
            if o.role=="guard" then update(o,s,p,scene,false,room)
            else
                AC6Mission.move(o,s.tick,s)
                if o.base and not (s.finale and s.finale.phase=="egress") then AC6Mission.attack(o,s,scene) end
            end
        end
    end
    local group=commander and s.support
    if group and group.mode=="attack" then A.attackPlan(s,commander,group) end
    for _,o in ipairs(s.friends) do
        if o.kind=="air" and o.health>0 then
            if commander and (o.role=="wing" or o.role=="windhover" or (group and o.role=="guard")) then
                local order=s.support
                if o.role=="wing" and (not order or order.wingOverride) then order=s.wingOrder end
                assist(o,s,commander,scene,order)
            elseif o.role=="guard" then
                if o.directive then o.search,o.focus,o.directive=nil,nil,nil end
                update(o,s,p,scene,true)
            elseif o.role=="wing" then orient(o)
            else AC6Mission.move(o,s.tick,s) end
        end
    end
    AC6AntiAir.step(s,scene,p or solo,room,impact)
    -- An inactive solo pilot still owns the score for allied hits.
    -- advance() separately checks active() for missiles aimed at the pilot.
    for i=#s.airMissiles,1,-1 do
        if advance(s.airMissiles[i],s,p or solo,room,scene) then table.remove(s.airMissiles,i) end
    end
end
AC6CombatAI=A
